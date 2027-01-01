import Cocoa
/// the visible hand: every action goes through here, so nothing changes without the arrow being there
enum Hand {
    static let fifo = NSTemporaryDirectory() + "mac-pilot"
    static var pipe: Int32 = -1
    static let store = UserDefaults(suiteName: "mac-pilot")!
    /// where the last command left the arrow
    static var at = CGPoint(x: store.double(forKey: "x"), y: store.double(forKey: "y"))
    static var pace: Double { let v = store.double(forKey: "pace"); return v == 0 ? 1 : v }

    static func send(_ line: String) {
        if pipe < 0 { connect() }
        let b = Array((line + "\n").utf8)
        _ = write(pipe, b, b.count)
    }
    static func connect() {
        signal(SIGPIPE, SIG_IGN)
        mkfifo(fifo, 0o600)
        // opening without blocking only works while the overlay is reading
        pipe = open(fifo, O_WRONLY | O_NONBLOCK)
        if pipe >= 0 { return }
        let p = Process()
        p.executableURL = Bundle.main.executableURL
        p.arguments = ["overlay"]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try? p.run()
        until(3) { pipe = open(fifo, O_WRONLY | O_NONBLOCK); return pipe >= 0 }
        if pipe < 0 { print("error: the arrow did not start"); exit(1) }
    }
    /// long enough for the eye to follow, longer for longer trips
    static func fly(_ p: CGPoint, _ say: String? = nil) {
        if let say { send("say \(say)") }
        let d = hypot(p.x - at.x, p.y - at.y)
        let ms = d < 2 ? 0 : (200 + min(d * 0.35, 300)) * pace
        send("go \(p.x) \(p.y) \(ms)")
        at = p
        usleep(UInt32(ms * 1000))
    }
    static func press(_ e: AXUIElement, _ say: String? = nil) {
        fly(middle(e), say)
        send("tap")
        act(e)
    }
    /// some controls ignore accessibility, such as track header buttons, so borrow the real pointer for one click and put it back
    static func touch(_ e: AXUIElement, _ say: String? = nil) {
        App.front()
        let p = middle(e)
        fly(p, say)
        var under: AXUIElement?, owner: pid_t = 0, box: AXUIElement?
        AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(p.x), Float(p.y), &under)
        if let u = under {
            AXUIElementGetPid(u, &owner)
            box = role(u) == "Window" ? u : (attr(u, "AXWindow") as! AXUIElement?)
        }
        guard owner == App.pid, box.map({ b in CFEqual(b, (attr(e, "AXWindow") ?? b) as! AXUIElement) }) ?? true else { fail("\(say ?? "that button") is covered by another window") }
        send("tap")
        let back = CGEvent(source: nil)!.location
        for t in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
            let c = CGEvent(mouseEventSource: CGEventSource(stateID: .hidSystemState), mouseType: t, mouseCursorPosition: p, mouseButton: .left)!
            c.setIntegerValueField(.mouseEventClickState, value: 1)
            c.post(tap: .cghidEventTap)
            usleep(12000)
        }
        CGWarpMouseCursorPosition(back)
    }
    /// is this app the one on top at that point of the screen
    static func shows(_ pid: pid_t, _ p: CGPoint) -> Bool {
        let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        for w in all {
            guard let owner = w[kCGWindowOwnerPID as String] as? pid_t, let layer = w[kCGWindowLayer as String] as? Int,
                  let b = w[kCGWindowBounds as String] as? NSDictionary, let box = CGRect(dictionaryRepresentation: b), box.contains(p) else { continue }
            if owner == pid { return true }
            // panels other apps float above everything are mostly clear, so only ordinary windows cover
            if layer == 0 { return false }
        }
        return NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
    }
    /// between commands the arrow waits where it last acted; done sends it away
    static func rest() {
        guard pipe >= 0 else { return }
        store.set(at.x, forKey: "x")
        store.set(at.y, forKey: "y")
        send("rest")
    }
}
