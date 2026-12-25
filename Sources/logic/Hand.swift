import Cocoa
/// the visible hand: every action goes through here, so nothing in Logic changes without the arrow being there
enum Hand {
    static let fifo = NSTemporaryDirectory() + "logic-pilot"
    static let home = CGPoint(x: (NSScreen.screens.first?.frame.width ?? 1728) / 2 - 8, y: 40)
    static var pipe: Int32 = -1
    static var at = home
    static let store = UserDefaults(suiteName: "logic-pilot")!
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
    /// flight time grows with distance, so short hops are near instant
    static func fly(_ p: CGPoint, _ say: String? = nil) {
        if let say { send("say \(say)") }
        let d = hypot(p.x - at.x, p.y - at.y)
        let ms = d < 2 ? 0 : (70 + min(d * 0.09, 110)) * pace
        send("go \(p.x) \(p.y) \(ms)")
        at = p
        usleep(UInt32(ms * 1000))
    }
    static func press(_ e: AXUIElement, _ say: String? = nil) {
        fly(middle(e), say)
        send("tap")
        act(e)
    }
    /// track header buttons ignore accessibility, so borrow the real pointer for one click and put it back
    static func touch(_ e: AXUIElement, _ say: String? = nil) {
        if !Logic.app.isActive { Logic.app.activate(); until(1) { Logic.app.isActive } }
        let p = middle(e)
        fly(p, say)
        var under: AXUIElement?, owner: pid_t = 0, box: AXUIElement?
        AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(p.x), Float(p.y), &under)
        if let u = under {
            AXUIElementGetPid(u, &owner)
            box = role(u) == "Window" ? u : (attr(u, "AXWindow") as! AXUIElement?)
        }
        guard owner == Logic.app.processIdentifier, box.map({ CFEqual($0, Logic.main) }) ?? true else { fail("\(say ?? "that button") is covered by another window") }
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
    static func rest() { if pipe >= 0 { fly(home); send("say") } }
}
