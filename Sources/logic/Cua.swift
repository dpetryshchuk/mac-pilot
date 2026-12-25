import Cocoa
/// Cua Driver: pictures of Logic's windows, and clicks and drags on things Logic gives no name
enum Cua {
    static let binary: String? = {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let path = (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").map { String($0) + "/cua-driver" }
        return ([home + "/.local/bin/cua-driver"] + path).first { FileManager.default.isExecutableFile(atPath: $0) }
    }()
    static let pid = Int(Logic.app.processIdentifier)

    static func shell(_ args: [String]) -> (String, Int32) {
        guard let binary else { fail("Cua Driver is not installed, see https://cua.ai/docs/cua-driver") }
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: binary)
        p.arguments = args
        p.standardOutput = out
        p.standardError = out
        do { try p.run() } catch { fail("Cua Driver did not start") }
        let d = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (String(decoding: d, as: UTF8.self), p.terminationStatus)
    }
    @discardableResult static func call(_ tool: String, _ args: [String: Any]) -> [String: Any] {
        var a = args
        if a["session"] == nil { a["session"] = "logic-pro" }
        let json = String(decoding: try! JSONSerialization.data(withJSONObject: a), as: UTF8.self)
        let (out, code) = shell(["call", tool, json])
        let d = (try? JSONSerialization.jsonObject(with: Data(out.utf8)) as? [String: Any]) ?? [:]
        if code != 0 || d["ok"] as? Bool == false || d["isError"] as? Bool == true { fail("Cua Driver \(tool): \(tidy(out).prefix(400))") }
        return d
    }
    /// one arrow on screen is enough, and ours stays above plugin windows
    static let quiet: Void = { call("set_agent_cursor", ["enabled": false]) }()

    // the last picture, so later steps can point into it
    static let note = URL(fileURLWithPath: NSTemporaryDirectory() + "logic-pilot-look.json")
    static func bounds(_ id: Int) -> CGRect? {
        let all = CGWindowListCopyWindowInfo([.optionIncludingWindow], CGWindowID(id)) as? [[String: Any]] ?? []
        guard let w = all.first, w[kCGWindowOwnerPID as String] as? Int == pid, let b = w[kCGWindowBounds as String] else { return nil }
        return CGRect(dictionaryRepresentation: b as! CFDictionary)
    }
    static func id(_ w: AXUIElement) -> Int {
        let f = frame(w)
        let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        for i in all where i[kCGWindowOwnerPID as String] as? Int == pid {
            guard let n = i[kCGWindowNumber as String] as? Int, let b = bounds(n) else { continue }
            if abs(b.minX - f.minX) + abs(b.minY - f.minY) + abs(b.width - f.width) + abs(b.height - f.height) < 4 { return n }
        }
        fail("that window is not on screen")
    }
    static func look(_ title: String?) {
        let w = title.map { match($0, Logic.windows, { text($0, "AXTitle") }, "window") } ?? Logic.main
        let n = id(w), file = NSTemporaryDirectory() + "logic-pilot-look.png"
        try? FileManager.default.removeItem(atPath: file)
        let d = call("get_window_state", ["pid": pid, "window_id": n, "include_accessibility_tree": false, "screenshot_out_file": file])
        guard FileManager.default.fileExists(atPath: file), let i = NSImageRep(contentsOfFile: file) else { fail("no picture: \(d["screenshot_error"] ?? "check Screen Recording permission")") }
        try? JSONSerialization.data(withJSONObject: ["id": n, "w": i.pixelsWide, "h": i.pixelsHigh]).write(to: note)
        print("picture \(file) \(i.pixelsWide)x\(i.pixelsHigh) of \(text(w, "AXTitle"))")
    }
    static func seen() -> (id: Int, w: Double, h: Double, box: CGRect) {
        guard let raw = try? Data(contentsOf: note), let d = try? JSONSerialization.jsonObject(with: raw) as? [String: Int],
              let n = d["id"], let w = d["w"], let h = d["h"], let b = bounds(n) else { fail("look at the window first: logic look") }
        return (n, Double(w), Double(h), b)
    }
    static func points(_ a: [String]) -> (p: [Double], extra: [String: Any], label: String) {
        let front = a.last == "front"
        let p = (front ? Array(a.dropLast()) : a).map { Double($0) ?? .nan }
        if p.contains(where: \.isNaN) { fail("X and Y are numbers from the picture") }
        return (p, front ? ["delivery_mode": "foreground"] : [:], front ? " in front" : "")
    }
    static func tap(_ a: [String]) {
        let s = seen(), q = points(a)
        guard q.p.count == 2, q.p[0] >= 0, q.p[1] >= 0, q.p[0] < s.w, q.p[1] < s.h else { fail("tap needs X Y inside the \(Int(s.w))x\(Int(s.h)) picture") }
        quiet
        Hand.fly(CGPoint(x: s.box.minX + q.p[0] * s.box.width / s.w, y: s.box.minY + q.p[1] * s.box.height / s.h), "Click")
        Hand.send("tap")
        call("click", ["pid": pid, "window_id": s.id, "x": q.p[0], "y": q.p[1]].merging(q.extra) { $1 })
        print("clicked \(Int(q.p[0])),\(Int(q.p[1]))\(q.label)")
    }
    static func drag(_ a: [String]) {
        let s = seen(), q = points(a)
        guard q.p.count == 4 else { fail("drag needs X Y X Y") }
        for (i, v) in q.p.enumerated() where v < 0 || v >= (i % 2 == 0 ? s.w : s.h) { fail("drag goes outside the \(Int(s.w))x\(Int(s.h)) picture") }
        quiet
        let at = { (x: Double, y: Double) in CGPoint(x: s.box.minX + x * s.box.width / s.w, y: s.box.minY + y * s.box.height / s.h) }
        Hand.fly(at(q.p[0], q.p[1]), "Drag")
        Hand.send("tap")
        let end = at(q.p[2], q.p[3]), ms = 300
        Hand.send("go \(end.x) \(end.y) \(ms)")
        Hand.at = end
        call("drag", ["pid": pid, "window_id": s.id, "from_x": q.p[0], "from_y": q.p[1], "to_x": q.p[2], "to_y": q.p[3], "duration_ms": ms].merging(q.extra) { $1 })
        print("dragged \(a.joined(separator: " "))")
    }
    /// any other Cua Driver tool, aimed at Logic
    static func raw(_ tool: String, _ json: String) {
        guard var a = (try? JSONSerialization.jsonObject(with: Data(json.utf8))) as? [String: Any] else { fail("the words after \(tool) must be one JSON object") }
        if a["pid"] == nil { a["pid"] = pid }
        quiet
        let d = call(tool, a)
        print(String(decoding: (try? JSONSerialization.data(withJSONObject: d, options: [.prettyPrinted, .sortedKeys])) ?? Data(), as: UTF8.self))
    }
    static func doctor() {
        let open = NSWorkspace.shared.runningApplications.contains { Logic.ids.contains($0.bundleIdentifier ?? "") }
        print("Logic Pro: \(open ? "open" : "not open")")
        print("Accessibility for this app: \(AXIsProcessTrusted() ? "on" : "off, turn it on in System Settings, Privacy & Security")")
        guard binary != nil else { print("Cua Driver: not installed, so look, tap, drag and cua will not work"); return }
        print("Cua Driver: \(tidy(shell(["--version"]).0))")
        print(shell(["permissions", "status"]).0.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
