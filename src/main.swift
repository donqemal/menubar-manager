import AppKit
import ApplicationServices
import SwiftUI

final class App: NSObject, NSApplicationDelegate {
    let toggle = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    var assertion: NSObject?
    var hidden = false

    func applicationDidFinishLaunching(_ n: Notification) {
        // Renamed from Toolbar Manager: carry over its settings (incl. learned ids, so no relearn flicker).
        let d = UserDefaults.standard, me = Bundle.main.bundleIdentifier ?? ""
        if d.persistentDomain(forName: me) == nil, let old = d.persistentDomain(forName: "local.toolbar-manager") {
            d.setPersistentDomain(old, forName: me)
        }
        toggle.autosaveName = "toggle"
        toggle.button?.target = self
        toggle.button?.action = #selector(clicked)
        toggle.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        updateIcon()
        // Close the panel on any click outside it (other apps, desktop).
        NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.closeMenu()
        }
        // ...and on Esc while it is open (local monitor: the panel is key, so the keyDown comes to us).
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard e.keyCode == 53, let self, self.panelWindow.isVisible else { return e } // 53 = Esc
            self.closeMenu()
            return nil
        }
        // ...and when another app comes forward (⌘-Tab, the coffee link opening the browser).
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification,
                                                          object: nil, queue: .main) { [weak self] n in
            let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            if app?.processIdentifier != ProcessInfo.processInfo.processIdentifier { self?.closeMenu() }
        }
    }

    @objc func clicked() {
        let e = NSApp.currentEvent
        if e?.type == .rightMouseUp || e?.modifierFlags.contains(.control) == true { return showMenu() }
        hidden.toggle()
        updateIcon()
        // Let the new icon draw first; the Accessibility scan blocks the main thread for a moment.
        DispatchQueue.main.async { self.hidden ? self.hideLeftItems() : self.showAll() }
    }

    // macOS 27 ejects over-wide status items, so the length trick is dead. Instead use the private
    // MenuBarClientCore "assessment mode" allow-list (same as Hidden Bar 1.11+): macOS hides every
    // status item whose app or system-item id is not listed. Needs Accessibility and /Applications.
    // shortcut: private API, any macOS update can break it; then hiding fails and is logged.
    func hideLeftItems() {
        guard AXIsProcessTrusted() else {
            failHide("Accessibility permission missing.")
            return explainAccessibility()
        }
        let items = menuItems()
        let ids = knownSystemItemIDs.merging(
            UserDefaults.standard.dictionary(forKey: "systemItemIDs3") as? [String: Int] ?? [:]) { $1 }
        let mode = UserDefaults.standard.string(forKey: "mode") ?? "left"
        log("mode \(mode); items: \(items.map { "\($0.key)@\(Int($0.x)),\(Int($0.y))" })")
        // Our own item found over AX too: on macOS 27 our button's window frame is not where the icon is drawn.
        guard let me = items.first(where: { $0.bundle == Bundle.main.bundleIdentifier })
        else { return failHide("own icon not found over Accessibility") }
        let kept = items.filter { item in
            guard item.bundle != me.bundle, abs(item.y - me.y) < 40 else { return false } // same display's bar only
            // Key is "bundle/AX identifier or description", e.g. ".../com.apple.menuextra.clock".
            let name = item.key.split(separator: "/").last.map { $0.lowercased().replacingOccurrences(of: " ", with: "") } ?? ""
            switch mode {
            case "all": return false
            case "clock": return name.contains("clock")
            default: return item.x > me.x
            }
        }
        // Only icons that stay visible need an id: everything not allowed is hidden anyway. So the
        // flickering relearn runs only when a new system icon has to stay, not for every new icon.
        if kept.contains(where: { $0.system && ids[$0.key] == nil }) {
            return calibrate { self.hidden ? self.hideLeftItems() : () }
        }
        let bundles = Set(kept.filter { !$0.system }.map(\.bundle)).union([Bundle.main.bundleIdentifier ?? ""])
        let systemIDs = Set(kept.compactMap { ids[$0.key] }.filter { $0 >= 0 })
        log("keeping \(kept.map(\.key)) -> bundles \(bundles.sorted()) system ids \(systemIDs.sorted())")
        restrict(Array(systemIDs), Array(bundles)) { a in
            if self.hidden { self.assertion = a } else { a?.perform(NSSelectorFromString("invalidate")) }
        }
    }

    // Measured on macOS 27.2 by calibrate(); built in so the usual items need no flicker-y relearn.
    let knownSystemItemIDs = ["com.apple.menuextra.battery": 0, "com.apple.menuextra.clock": 2,
                              "com.apple.menuextra.sound": 5, "com.apple.menuextra.wifi": 6,
                              "com.apple.menuextra.controlcenter": 8]

    // macOS only exposes system items (battery, Wi-Fi...) as unnamed ids 0..<64. Learn which id is
    // which Accessibility item: round 0 allows none (finds items macOS never hides), round b+1 allows
    // ids with bit b set; an item's id is the bits of the rounds it stayed visible in. ~5s of flicker.
    func calibrate(_ done: @escaping () -> Void) {
        let all = Set(menuItems().filter(\.system).map(\.key))
        var rounds: [[Int]] = [[]] + (0..<6).map { b in (0..<64).filter { $0 >> b & 1 == 1 } }
        var seen: [Set<String>] = []
        func next() {
            guard !rounds.isEmpty else {
                var ids = UserDefaults.standard.dictionary(forKey: "systemItemIDs3") as? [String: Int] ?? [:]
                for key in all {
                    ids[key] = seen[0].contains(key) ? -1 // never hidden, nothing to allow
                        : (0..<6).reduce(0) { $0 | (seen[$1 + 1].contains(key) ? 1 << $1 : 0) }
                }
                self.log("learned system item ids \(ids)")
                UserDefaults.standard.set(ids, forKey: "systemItemIDs3")
                return done()
            }
            restrict(rounds.removeFirst(), [Bundle.main.bundleIdentifier ?? ""]) { a in
                guard let a else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { // hidden items leave AX only after reflow
                    seen.append(Set(self.menuItems().filter(\.system).map(\.key)))
                    a.perform(NSSelectorFromString("invalidate"))
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: next)
                }
            }
        }
        next()
    }

    func restrict(_ systemItems: [Int], _ bundles: [String], _ done: @escaping (NSObject?) -> Void) {
        guard dlopen("/System/Library/PrivateFrameworks/MenuBarClientCore.framework/MenuBarClientCore", RTLD_NOW) != nil,
              let configClass = NSClassFromString("MBAssessmentModeConfiguration") as? NSObject.Type,
              let assertionClass = NSClassFromString("MBAssessmentModeAssertion") as? NSObject.Type
        else { return failHide("MenuBarClientCore not found on this macOS.") }
        let initSel = NSSelectorFromString("initWithAllowedSystemItems:allowedBundleIdentifiers:")
        let activateSel = NSSelectorFromString("activateWithConfiguration:completionHandler:")
        guard configClass.instancesRespond(to: initSel), assertionClass.instancesRespond(to: activateSel)
        else { return failHide("MenuBarClientCore API changed.") }

        typealias Init = @convention(c) (AnyObject, Selector, NSArray, NSArray) -> AnyObject?
        typealias Activate = @convention(c) (AnyObject, Selector, AnyObject, @escaping @convention(block) (NSError?) -> Void) -> Void
        guard let config = unsafeBitCast(configClass.instanceMethod(for: initSel), to: Init.self)(
            configClass.perform(NSSelectorFromString("alloc")).takeUnretainedValue(), initSel,
            systemItems as NSArray, bundles as NSArray)
        else { return failHide("Could not create configuration.") }
        let a = assertionClass.init()
        unsafeBitCast(assertionClass.instanceMethod(for: activateSel), to: Activate.self)(a, activateSel, config) { error in
            DispatchQueue.main.async {
                if let error { self.failHide(error.localizedDescription); return done(nil) }
                done(a)
            }
        }
    }

    func showAll() {
        assertion?.perform(NSSelectorFromString("invalidate"))
        assertion = nil
    }

    // Our own explanation first, then straight to the right Settings pane (instead of the bare system prompt).
    var permissionWindow: NSWindow?

    func explainAccessibility() {
        if let w = permissionWindow, w.isVisible { return focus(w) }
        // Own window instead of NSAlert, whose stacked buttons can't be made full width.
        let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.isReleasedWhenClosed = false
        w.level = .floating // stays above other apps' windows even if macOS refuses to activate us
        for b in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] { w.standardWindowButton(b)?.isHidden = true }
        w.contentView = NSHostingView(rootView: PermissionView(
            open: {
                w.close()
                // shortcut: an AX request usually lists the app in Settings so the user only flips its switch; if not, they add it with +.
                var ignored: CFTypeRef?
                AXUIElementCopyAttributeValue(AXUIElementCreateSystemWide(), kAXFocusedApplicationAttribute as CFString, &ignored)
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            },
            later: { w.close() }))
        w.setContentSize(w.contentView!.fittingSize) // a .zero window does not grow to its SwiftUI content by itself
        w.center()
        permissionWindow = w
        focus(w)
    }

    // Plain NSApp.activate() is only a request on macOS 14+, often denied to a menu bar app,
    // which left the window behind others and "Open Settings" not reacting to Return.
    func focus(_ w: NSWindow) {
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
        w.orderFrontRegardless()
    }

    func failHide(_ why: String) {
        hidden = false
        updateIcon()
        log("hiding failed: \(why)")
    }

    // Every menu bar item (ours included) read over Accessibility; only valid while nothing is hidden.
    // macOS 27 system extras are owned by MenuBarAgent / Control Center and carry their id
    // (com.apple.menuextra.clock...) on the item's first child.
    func menuItems() -> [(bundle: String, key: String, x: CGFloat, y: CGFloat, system: Bool)] {
        @Sendable func str(_ e: AXUIElement, _ a: String) -> String? {
            var v: CFTypeRef?
            return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v as? String : nil
        }
        typealias Item = (bundle: String, key: String, x: CGFloat, y: CGFloat, system: Bool)
        let apps = NSWorkspace.shared.runningApplications.compactMap { app -> (String, pid_t)? in
            guard let id = app.bundleIdentifier, !["xpc", "appex"].contains(app.bundleURL?.pathExtension ?? "") else { return nil }
            return (id, app.processIdentifier)
        }
        // ~60 apps asked one by one took over a second; in parallel it is about the slowest single app.
        var found = [[Item]](repeating: [], count: apps.count)
        found.withUnsafeMutableBufferPointer { out in
            DispatchQueue.concurrentPerform(iterations: apps.count) { out[$0] = itemsOf(apps[$0].0, apps[$0].1) }
        }
        return found.flatMap { $0 }

        func itemsOf(_ id: String, _ pid: pid_t) -> [Item] {
            let ax = AXUIElementCreateApplication(pid)
            // Responsive apps answer in ~25ms; suspended helpers (WebKit...) never do and would set the pace.
            // shortcut: an app busier than 0.15s is skipped for this click, so its icon counts as hidden; raise if icons get missed.
            AXUIElementSetMessagingTimeout(ax, 0.15)
            var bar: CFTypeRef?, kids: CFTypeRef?
            guard AXUIElementCopyAttributeValue(ax, "AXExtrasMenuBar" as CFString, &bar) == .success,
                  AXUIElementCopyAttributeValue(bar as! AXUIElement, kAXChildrenAttribute as CFString, &kids) == .success
            else { return [] }
            return (kids as? [AXUIElement] ?? []).enumerated().compactMap { i, item in
                var v: CFTypeRef?
                var p = CGPoint.zero
                guard AXUIElementCopyAttributeValue(item, kAXPositionAttribute as CFString, &v) == .success,
                      AXValueGetValue(v as! AXValue, .cgPoint, &p) else { return nil }
                var sub: CFTypeRef?
                AXUIElementCopyAttributeValue(item, kAXChildrenAttribute as CFString, &sub)
                let name = str(item, kAXIdentifierAttribute) ?? (sub as? [AXUIElement])?.first.flatMap { str($0, kAXIdentifierAttribute) }
                    ?? "#\(i)" // shortcut: unnamed items keyed by index, a reorder forces a relearn.
                if name.contains("overflow") { return nil } // macOS's own « indicator, not a real item
                // Only these two own the id-addressed system extras; other Apple agents hide by bundle id.
                let system = ["com.apple.MenuBarAgent", "com.apple.controlcenter"].contains(id)
                return (id, system ? name : id + "/" + name, p.x, p.y, system)
            }
        }
    }

    func log(_ s: String) {
        let url = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Logs/MenubarManager.log")
        let line = Data("\(Date()) \(s)\n".utf8)
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(line); try? h.close() }
        else { try? line.write(to: url) }
    }

    static let symbols = ["circle", "square", "triangle", "diamond", "hexagon",
                          "heart", "star", "moon", "bolt", "seal", "drop", "flame",
                          "cloud", "leaf", "bell", "bookmark", "tag", "flag", "sun.max",
                          "pawprint", "crown", "ladybug", "tortoise", "fish", "bird",
                          "lightbulb", "gamecontroller", "music.note.house"]

    func updateIcon() {
        let symbol = UserDefaults.standard.string(forKey: "symbol") ?? "circle"
        let filled = switch UserDefaults.standard.string(forKey: "iconStyle") ?? "filledHidden" {
            case "outlineHidden": !hidden
            case "filled": true
            case "outline": false
            default: hidden // filled while hidden, so the state is visible at a glance
        }
        toggle.button?.image = NSImage(systemSymbolName: filled ? symbol + ".fill" : symbol, accessibilityDescription: nil)
        toggle.button?.setAccessibilityLabel(hidden ? "Show menu bar icons" : "Hide menu bar icons")
    }

    // Own panel instead of NSPopover: on macOS 27 NSPopover flips a tall popover above the status
    // item, over the menu bar, cutting its top off. Here we place it ourselves, right under the icon.
    let panelWindow: NSPanel = {
        let p = KeyPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.level = .popUpMenu
        return p
    }()

    func showMenu() {
        if panelWindow.isVisible { return closeMenu() }
        guard let icon = toggle.button?.window?.frame,
              let screen = toggle.button?.window?.screen ?? NSScreen.main else { return }
        let panel = Panel(
            modeChanged: { [weak self] in
                // Re-apply right away if currently hidden; positions must be read from an unrestricted bar.
                guard let self, self.hidden else { return }
                self.showAll()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { if self.hidden { self.hideLeftItems() } }
            },
            symbolChanged: { [weak self] in self?.updateIcon() })
        let width: CGFloat = 400
        let ideal = NSHostingView(rootView: panel).fittingSize.height
        let top = min(icon.minY, screen.visibleFrame.maxY) - 2
        let height = min(ideal, top - screen.visibleFrame.minY - 10) // scroll if it would run into the Dock
        let x = min(max(icon.midX - width / 2, screen.visibleFrame.minX + 8), screen.visibleFrame.maxX - width - 8)
        let arrowX = icon.midX - x // where the arrow tip sits, in panel coordinates
        panelWindow.contentView = NSHostingView(rootView: Chrome(arrowX: arrowX, width: width, height: height) { panel })
        panelWindow.alphaValue = 1
        panelWindow.setFrame(NSRect(x: x, y: top - height - Bubble.arrow, width: width, height: height + Bubble.arrow), display: true)
        panelWindow.makeKeyAndOrderFront(nil)
    }

    func closeMenu() {
        guard panelWindow.isVisible else { return }
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.12; panelWindow.animator().alphaValue = 0 },
                                             completionHandler: { self.panelWindow.orderOut(nil) })
    }
}

final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true } // so ⌘Q and clicks work without activating the app
}

struct Panel: View {
    let modeChanged: () -> Void
    let symbolChanged: () -> Void
    @AppStorage("mode") var mode = "left"
    @AppStorage("symbol") var symbol = "circle"
    @AppStorage("iconStyle") var iconStyle = "filledHidden"
    @State var appeared = false
    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"

    static let modes = [
        ("left", "Icons left of the icon", "Hide only the icons placed left of the toolbar icon.", "arrow.left.to.line"),
        ("all", "Everything", "Hide every icon, including the clock.", "eye.slash"),
        ("clock", "Everything except clock", "Keep only the clock and date visible.", "clock"),
    ]

    // Short tab title, full name as tooltip; "/" reads "when hidden / when shown".
    // Last field: preview, filled or not per state.
    static let iconStyles = [
        ("filledHidden", "Filled/Outline", "Icon filled/outline", [true, false]),
        ("outlineHidden", "Outline/Filled", "Icon outline/filled", [false, true]),
        ("filled", "Filled", "Icon always filled", [true]),
        ("outline", "Outline", "Icon always outlined", [false]),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Menubar Manager").font(.title3.bold())
                    Text("Version \(version)").font(.callout).foregroundStyle(.secondary)
                }
            }
            .stagger(0, appeared)

            section("When hidden, hide", 1) {
                ForEach(Self.modes, id: \.0) { id, title, detail, icon in
                    Button { mode = id; modeChanged() } label: {
                        row(icon, title, detail, selected: mode == id, minHeight: 64) // equal height: fits 2 lines
                    }
                    .buttonStyle(Hover())
                }
            }

            section("Icon style", 2) {
                // Tab row styled like the icon tiles below (a native segmented control can't take Hover).
                HStack(spacing: 6) {
                    ForEach(Self.iconStyles, id: \.0) { id, title, help, preview in
                        Button { iconStyle = id; symbolChanged() } label: {
                            VStack(spacing: 4) {
                                Text(title).font(.system(size: 13))
                                HStack(spacing: 4) {
                                    ForEach(preview.indices, id: \.self) { i in
                                        if i > 0 { Text("/").foregroundStyle(.secondary) }
                                        Image(systemName: preview[i] ? symbol + ".fill" : symbol)
                                    }
                                }
                                .font(.system(size: 14))
                                .accessibilityHidden(true) // the title already says it
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 10)
                                .fill(id == iconStyle ? Color.accentColor.opacity(0.2) : Color.primary.opacity(0.05)))
                            .foregroundStyle(id == iconStyle ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                        }
                        .buttonStyle(Hover(grow: true))
                        .help(help)
                        .accessibilityAddTraits(id == iconStyle ? .isSelected : [])
                    }
                }
            }

            section("Icon", 3) {
                // Fixed 7 columns: 28 icons stay 4 full rows at any panel width.
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                    ForEach(App.symbols, id: \.self) { s in
                        Button { symbol = s; symbolChanged() } label: {
                            Image(systemName: s).font(.system(size: 18))
                                .frame(width: 36, height: 36)
                                .background(RoundedRectangle(cornerRadius: 10)
                                    .fill(s == symbol ? Color.accentColor.opacity(0.2) : Color.primary.opacity(0.05)))
                                .foregroundStyle(s == symbol ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                        }
                        .buttonStyle(Hover(grow: true))
                        .help(s.capitalized)
                        .accessibilityLabel(s)
                    }
                }
                .frame(maxWidth: .infinity)
            }

            section("About", 4) {
                row("lock.shield", "Everything is local", "No login, no network, no tracking.")
                row("hand.raised", "Accessibility", "Needed to see where icons sit in the menu bar.")
            }

            Divider().stagger(5, appeared)
            HStack {
                Text("Developed with ♥ by donqe").font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button { NSApp.terminate(nil) } label: {
                    Label("Quit", systemImage: "power").padding(.horizontal, 8).padding(.vertical, 4)
                }
                    .buttonStyle(Hover())
                    .keyboardShortcut("q")
            }
            .stagger(5, appeared)
            Button { NSWorkspace.shared.open(URL(string: "https://buymeacoffee.com/donqe")!) } label: {
                Label("Buy me a coffee", systemImage: "cup.and.saucer.fill")
                    .font(.callout.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.yellow.opacity(0.25)))
            }
            .buttonStyle(Hover())
            .help("https://buymeacoffee.com/donqe")
            .stagger(6, appeared)
        }
        .padding(20)
        .frame(width: 400)
        .onAppear { appeared = true }
    }

    func section<C: View>(_ title: String, _ order: Int, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased()).font(.caption.weight(.semibold)).foregroundStyle(.secondary).tracking(1)
            content()
        }
        .stagger(order, appeared)
    }

    func row(_ icon: String, _ title: String, _ detail: String, selected: Bool = false, minHeight: CGFloat = 0) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 18)).foregroundStyle(.tint).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint) }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .frame(minHeight: minHeight)
        .background(RoundedRectangle(cornerRadius: 10).fill(selected ? Color.accentColor.opacity(0.12) : .clear))
        .contentShape(Rectangle())
    }
}

// Hover highlight + press feedback for the panel's buttons; `grow` slightly enlarges icon tiles.
struct Hover: ButtonStyle {
    var grow = false
    func makeBody(configuration: Configuration) -> some View { HoverBody(configuration: configuration, grow: grow) }

    struct HoverBody: View {
        let configuration: Configuration
        let grow: Bool
        @State var hovering = false
        var body: some View {
            configuration.label
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(hovering ? 0.08 : 0)))
                .scaleEffect(configuration.isPressed ? 0.95 : grow && hovering ? 1.08 : 1)
                .animation(.easeOut(duration: 0.12), value: hovering)
                .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
                .onHover { inside in
                    guard inside != hovering else { return }
                    hovering = inside
                    inside ? NSCursor.pointingHand.push() : NSCursor.pop()
                }
                .onDisappear { if hovering { NSCursor.pop() } } // panel closed under the pointer
        }
    }
}

// Panel outline: rounded rect with a small arrow on top pointing at the menu bar icon.
struct Bubble: Shape {
    static let arrow: CGFloat = 12
    var arrowX: CGFloat
    func path(in r: CGRect) -> Path {
        let top = r.minY + Self.arrow, radius: CGFloat = 14, half: CGFloat = 13
        let x = min(max(arrowX, r.minX + radius + half), r.maxX - radius - half) // keep it off the corners
        var p = Path()
        // One outline (no seam under the arrow), clockwise from the arrow's left foot.
        p.move(to: CGPoint(x: x - half, y: top))
        p.addCurve(to: CGPoint(x: x, y: r.minY), control1: CGPoint(x: x - half / 2, y: top), control2: CGPoint(x: x - 3, y: r.minY))
        p.addCurve(to: CGPoint(x: x + half, y: top), control1: CGPoint(x: x + 3, y: r.minY), control2: CGPoint(x: x + half / 2, y: top))
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: top), tangent2End: CGPoint(x: r.maxX, y: r.maxY), radius: radius)
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY), radius: radius)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: top), radius: radius)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: top), tangent2End: CGPoint(x: x - half, y: top), radius: radius)
        p.closeSubpath()
        return p
    }
}

// Frosted bubble around the panel; pops out of the arrow tip with a spring when shown.
struct Chrome<Content: View>: View {
    let arrowX: CGFloat
    let width: CGFloat
    let height: CGFloat
    @ViewBuilder let content: Content
    @State var shown = false
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        ScrollView { content }
            .scrollBounceBehavior(.basedOnSize)
            .frame(width: width, height: height)
            .padding(.top, Bubble.arrow)
            .background(.regularMaterial, in: Bubble(arrowX: arrowX))
            .clipShape(Bubble(arrowX: arrowX))
            .overlay(Bubble(arrowX: arrowX).stroke(.separator, lineWidth: 0.5))
            .scaleEffect(shown || reduceMotion ? 1 : 0.85, anchor: UnitPoint(x: arrowX / width, y: 0))
            .opacity(shown ? 1 : 0)
            .onAppear { withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) { shown = true } }
    }
}

extension View {
    // Content rises in one section after another as the panel opens.
    func stagger(_ order: Int, _ appeared: Bool) -> some View {
        opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 10)
            .animation(.spring(response: 0.4, dampingFraction: 0.8).delay(0.05 + Double(order) * 0.045), value: appeared)
    }
}

struct PermissionView: View {
    let open: () -> Void
    let later: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 64, height: 64)
            Text("Allow Accessibility access").font(.headline)
            Text("Menubar Manager needs Accessibility to see which icons sit left or right of its icon "
                 + "in the menu bar, so it knows which ones to hide.")
            Text("Turn on Menubar Manager in the list that opens next, then click the icon again.")
            VStack(spacing: 8) {
                Button(action: open) { Text("Open Settings").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                Button(action: later) { Text("Not Now").frame(maxWidth: .infinity) }
                    .keyboardShortcut(.cancelAction)
            }
            .controlSize(.large)
            .padding(.top, 8)
        }
        .font(.callout)
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
        .frame(width: 300)
    }
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
