// HussButton — a floating 🎤 that shows only while the Claude app is in front.
//  • Click: mute / unmute.  Drag: move it.  Right-click: menu.
//  • Pulses while the huss sound is playing.
//  • Chat tab: watches the Claude window for its "stop" button (shown while a
//    reply is being written) and plays the sound when it appears. Needs
//    Accessibility permission. The Code tab uses Claude Code hooks instead.
//  • `HussButton --dump` prints the buttons it can see in the Claude window,
//    to tune the names in ~/.claude/huss/chat-labels.
import AppKit
import ApplicationServices

let claudeID = "com.anthropic.claudefordesktop"
let dir = NSHomeDirectory() + "/.claude/huss"
let offFile = dir + "/off"
let pidFile = dir + "/loop.pid"
let script = dir + "/huss.sh"
let defaultLabels = ["stop response", "stop generating", "stop streaming", "stop"]

func isMuted() -> Bool { FileManager.default.fileExists(atPath: offFile) }
func isPlaying() -> Bool { FileManager.default.fileExists(atPath: pidFile) }

func run(_ arg: String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: script)
    p.arguments = [arg]
    try? p.run(); p.waitUntilExit()
}

func stopLabels() -> [String] {
    guard let text = try? String(contentsOfFile: dir + "/chat-labels", encoding: .utf8) else { return defaultLabels }
    let lines = text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        .filter { !$0.isEmpty && !$0.hasPrefix("#") }
    return lines.isEmpty ? defaultLabels : lines
}

// MARK: - Reading the Claude window

func attr(_ el: AXUIElement, _ name: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(el, name as CFString, &v) == .success ? v : nil
}

func claudeApp() -> AXUIElement? {
    guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: claudeID).first else { return nil }
    let el = AXUIElementCreateApplication(app.processIdentifier)
    // Electron only builds its accessibility tree when asked.
    AXUIElementSetAttributeValue(el, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    return el
}

func buttonText(_ el: AXUIElement) -> String {
    [kAXTitleAttribute, kAXDescriptionAttribute, kAXHelpAttribute]
        .compactMap { attr(el, $0 as String) as? String }
        .joined(separator: " | ")
}

/// Walks the tree, calling `visit` on each button. Stops when `visit` returns true.
@discardableResult
func walkButtons(_ el: AXUIElement, depth: Int = 0, budget: inout Int, _ visit: (String) -> Bool) -> Bool {
    budget -= 1
    if budget <= 0 || depth > 60 { return false }
    if (attr(el, kAXRoleAttribute) as? String) == (kAXButtonRole as String), visit(buttonText(el)) { return true }
    for child in (attr(el, kAXChildrenAttribute) as? [AXUIElement]) ?? [] {
        if walkButtons(child, depth: depth + 1, budget: &budget, visit) { return true }
    }
    return false
}

func claudeIsReplying() -> Bool {
    guard AXIsProcessTrusted(), let app = claudeApp() else { return false }
    let labels = stopLabels()
    var budget = 6000
    for win in (attr(app, kAXWindowsAttribute) as? [AXUIElement]) ?? [] {
        let hit = walkButtons(win, budget: &budget) { text in
            let parts = text.lowercased().split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            return parts.contains { p in labels.contains(p) }
        }
        if hit { return true }
    }
    return false
}

if CommandLine.arguments.contains("--dump") {
    guard AXIsProcessTrusted() else { print("No Accessibility permission yet."); exit(1) }
    guard let app = claudeApp() else { print("Claude is not running."); exit(1) }
    var budget = 20000
    for win in (attr(app, kAXWindowsAttribute) as? [AXUIElement]) ?? [] {
        walkButtons(win, budget: &budget) { t in if !t.isEmpty { print(t) }; return false }
    }
    exit(0)
}

// MARK: - The floating icon

final class IconView: NSView {
    var onClick: () -> Void = {}
    var onMenu: (NSEvent) -> Void = { _ in }
    private var downAt = NSPoint.zero
    private var dragged = false
    private var pulsing = false
    private let label = NSTextField(labelWithString: "")

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = frame.width / 2
        layer?.backgroundColor = NSColor(white: 0.12, alpha: 0.85).cgColor
        layer?.borderColor = NSColor(white: 1, alpha: 0.18).cgColor
        layer?.borderWidth = 1
        label.font = .systemFont(ofSize: 22)
        label.alignment = .center
        label.frame = NSRect(x: 0, y: (frame.height - 30) / 2, width: frame.width, height: 30)
        addSubview(label)
        toolTip = "huss: click to mute or unmute, drag to move, right-click for more"
        refresh()
    }
    required init?(coder: NSCoder) { fatalError() }

    func refresh() {
        let muted = isMuted()
        label.stringValue = muted ? "🔇" : "🎤"
        alphaValue = muted ? 0.55 : 1
        let playing = isPlaying() && !muted
        guard playing != pulsing, let layer = layer else { return }
        pulsing = playing
        if playing {
            let a = CABasicAnimation(keyPath: "borderColor")
            a.fromValue = NSColor(white: 1, alpha: 0.18).cgColor
            a.toValue = NSColor.systemOrange.cgColor
            a.duration = 0.35; a.autoreverses = true; a.repeatCount = .infinity
            layer.borderWidth = 2
            layer.add(a, forKey: "pulse")
        } else {
            layer.removeAnimation(forKey: "pulse")
            layer.borderWidth = 1
        }
    }

    override func mouseDown(with e: NSEvent) { downAt = NSEvent.mouseLocation; dragged = false }
    override func mouseDragged(with e: NSEvent) {
        guard let w = window else { return }
        let now = NSEvent.mouseLocation
        let dx = now.x - downAt.x, dy = now.y - downAt.y
        if abs(dx) + abs(dy) > 3 { dragged = true }
        if dragged {
            w.setFrameOrigin(NSPoint(x: w.frame.origin.x + dx, y: w.frame.origin.y + dy))
            downAt = now
        }
    }
    override func mouseUp(with e: NSEvent) {
        if dragged, let w = window {
            UserDefaults.standard.set(NSStringFromPoint(w.frame.origin), forKey: "origin")
        } else { onClick() }
    }
    override func rightMouseDown(with e: NSEvent) { onMenu(e) }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
}

final class App: NSObject, NSApplicationDelegate {
    var panel: NSPanel!
    var icon: IconView!
    var wasReplying = false

    func applicationDidFinishLaunching(_ n: Notification) {
        let size: CGFloat = 44
        var origin = NSPoint(x: (NSScreen.main?.visibleFrame.maxX ?? 800) - 80, y: 120)
        if let s = UserDefaults.standard.string(forKey: "origin") { origin = NSPointFromString(s) }
        panel = NSPanel(contentRect: NSRect(origin: origin, size: NSSize(width: size, height: size)),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        icon = IconView(frame: NSRect(x: 0, y: 0, width: size, height: size))
        icon.onClick = { [weak self] in self?.toggle() }
        icon.onMenu = { [weak self] e in self?.showMenu(e) }
        panel.contentView = icon

        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(appChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        updateVisibility()

        // Ask once for Accessibility so the Chat tab can be watched.
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)

        Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in self?.icon.refresh() }
        Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in self?.watchChat() }
    }

    func watchChat() {
        let replying = claudeIsReplying()
        if replying && !wasReplying { run("poke") }
        wasReplying = replying
    }

    @objc func appChanged() { updateVisibility() }

    func updateVisibility() {
        if NSWorkspace.shared.frontmostApplication?.bundleIdentifier == claudeID {
            panel.orderFrontRegardless()
        } else {
            panel.orderOut(nil)
        }
    }

    func toggle() { run(isMuted() ? "unmute" : "mute"); icon.refresh() }

    func showMenu(_ e: NSEvent) {
        let m = NSMenu()
        m.addItem(withTitle: isMuted() ? "Unmute huss" : "Mute huss", action: #selector(menuToggle), keyEquivalent: "").target = self
        m.addItem(withTitle: "Play it now", action: #selector(menuPlay), keyEquivalent: "").target = self
        let ax = m.addItem(withTitle: AXIsProcessTrusted() ? "Chat tab: on" : "Chat tab: needs Accessibility permission…",
                           action: #selector(openAX), keyEquivalent: "")
        ax.target = self
        m.addItem(.separator())
        m.addItem(withTitle: "Quit huss", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        NSMenu.popUpContextMenu(m, with: e, for: icon)
    }
    @objc func menuToggle() { toggle() }
    @objc func menuPlay() { run("start") }
    @objc func openAX() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = App()
app.delegate = delegate
app.run()
