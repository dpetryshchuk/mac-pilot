import Cocoa
/// the running Logic: its windows, control bar, tracks and menus
enum Logic {
    static let ids = ["com.apple.logic10", "com.apple.mobilelogic"]
    static let app: NSRunningApplication = NSWorkspace.shared.runningApplications.first { ids.contains($0.bundleIdentifier ?? "") } ?? { fail("Logic is not open") }()
    static let root = AXUIElementCreateApplication(app.processIdentifier)
    static var windows: [AXUIElement] { (attr(root, "AXWindows") as? [AXUIElement]) ?? [] }
    static let main: AXUIElement = windows.first { text($0, "AXTitle").hasSuffix("Tracks") } ?? { fail("no project window is open") }()
    static let bar: AXUIElement = children(main).first { role($0) == "Toolbar" } ?? { fail("no control bar") }()
    static let buttons: [String: AXUIElement] = {
        var d = [String: AXUIElement]()
        for e in everything(bar) { let n = desc(e); if !n.isEmpty, d[n] == nil { d[n] = e } }
        return d
    }()
    static func button(_ n: String) -> AXUIElement { buttons[n] ?? { fail("no \(n) in the control bar") }() }
    static func isOn(_ n: String) -> Bool { value(button(n)) == "1" }
    static var recording: Bool { isOn("Record") }
    /// project folder on disk
    static var project: String { URL(string: (attr(main, "AXDocument") as? String) ?? "")?.path ?? "" }

    /// never change anything while a take is being recorded
    static func hold() {
        guard recording else { return }
        print("waiting for the take to end")
        if !until(110, { !recording }) { fail("still recording, nothing changed") }
    }
    static func toggle(_ n: String, _ want: Bool?) {
        let e = button(n), was = value(e)
        if let want, (was == "1") == want { print("\(n) already \(want ? "on" : "off")"); return }
        Hand.press(e, n)
        until(0.6) { value(e) != was }
        print("\(n): \(was == "1" ? "on" : "off") -> \(value(e) == "1" ? "on" : "off")")
    }
    static func stop() {
        guard isOn("Play") || recording else { print("already stopped"); return }
        // Stop takes the place of Go to Beginning only while Logic runs, so look for it now
        let b = first(bar, where: { desc($0).hasPrefix("Stop") }) ?? button("Play")
        Hand.press(b, "Stop")
        until(1) { !isOn("Play") }
        print("stopped")
    }
    static var position: (Double, Double) { (number(value(button("bar"))), number(value(button("beat")))) }
    static func jump(_ target: Double) {
        let e = button("bar")
        Hand.fly(middle(e), "Bar \(Int(target))")
        Hand.send("tap")
        for _ in 0..<400 where number(value(e)) != target {
            AXUIElementSetAttributeValue(e, "AXValue" as CFString, NSNumber(value: target))
            usleep(8000)
        }
        print("at bar \(value(e))")
    }

    // tracks
    static func tracks() -> [(name: String, e: AXUIElement)] {
        guard let h = first(main, where: { desc($0) == "Tracks header" }) else { fail("no track headers in view") }
        // every open take lane repeats its track's header
        var seen = Set<String>()
        return children(h).filter { role($0) == "LayoutItem" && seen.insert(desc($0)).inserted }.map { e in
            let d = desc(e)
            let name = d.firstIndex(of: "“").flatMap { a in d.lastIndex(of: "”").map { String(d[d.index(after: a)..<$0]) } } ?? d
            return (name, e)
        }
    }
    static func track(_ n: String) -> (name: String, e: AXUIElement) { match(n, tracks(), { $0.name }, "track") }
    /// an armed track's light blinks, so one dark reading does not mean it is off
    static func lit(_ e: AXUIElement) -> Bool { until(desc(e) == "Record Enable" ? 1.7 : 0) { value(e) == "1" } }
    static func listTracks() {
        let boxes = ["Mute", "Solo", "Record Enable", "Input Monitoring"]
        let all = tracks().map { t in (t.name, children(t.e).filter { boxes.contains(desc($0)) }) }
        let lights = all.flatMap { $0.1 }.filter { desc($0) == "Record Enable" }
        var armed = [AXUIElement]()
        until(1.7) { armed = lights.filter { value($0) == "1" }; return !armed.isEmpty }
        for (n, b) in all {
            let on = b.filter { e in desc(e) == "Record Enable" ? armed.contains { CFEqual($0, e) } : value(e) == "1" }.map(desc)
            print(on.isEmpty ? n : "\(n): \(on.joined(separator: ", "))")
        }
    }
    static func trackSwitch(_ n: String, _ box: String, _ want: Bool?) {
        let t = track(n)
        guard let e = children(t.e).first(where: { desc($0) == box }) else { fail("\(t.name) has no \(box)") }
        let was = lit(e)
        if let want, was == want { print("\(t.name) \(box) already \(want ? "on" : "off")"); return }
        Hand.touch(e, "\(t.name): \(box)")
        if box == "Record Enable" { usleep(150000) } else { until(0.6) { (value(e) == "1") != was } }
        print("\(t.name) \(box): \(was ? "on" : "off") -> \(lit(e) ? "on" : "off")")
    }

    // menus
    /// the last step may be the user's own, so undo only the one that was named
    static func undo(_ step: String) {
        if !app.isActive { app.activate(); until(1) { app.isActive } }
        let edit = children(attr(root, "AXMenuBar") as! AXUIElement).first { text($0, "AXTitle") == "Edit" } ?? { fail("no Edit menu") }()
        // the title is only brought up to date while the menu is open
        AXUIElementSetMessagingTimeout(edit, 0.15)
        Hand.press(edit, "Undo \(step)?")
        usleep(250000)
        let item = children(edit).first.flatMap { children($0).first }
        let title = item.map { text($0, "AXTitle") } ?? ""
        guard let item, title.hasPrefix("Undo"), !step.isEmpty, title.localizedCaseInsensitiveContains(step) else {
            children(edit).first.map { _ = act($0, "AXCancel") }
            fail("the last step is \"\(title)\", nothing undone")
        }
        Hand.fly(middle(item))
        Hand.send("tap")
        act(item)
        print("\(title): done")
    }
    static func findMenu(_ q: String) {
        func walk(_ e: AXUIElement, _ path: String) {
            for c in children(e) {
                if role(c) == "Menu" { walk(c, path); continue }
                let n = text(c, "AXTitle")
                if n.isEmpty || n == "Apple" { continue }
                let full = path.isEmpty ? n : path + " > " + n
                if n.localizedCaseInsensitiveContains(q) { print(full) }
                walk(c, full)
            }
        }
        walk(attr(root, "AXMenuBar") as! AXUIElement, "")
    }
    static func menu(_ path: String) {
        let parts = path.components(separatedBy: ">").map(tidy)
        if parts.count == 2, parts[1].lowercased() != "undo history", ["undo", "redo"].contains(where: { parts[1].lowercased().hasPrefix($0) }) { fail("use: undo \"STEP\"") }
        var chain = [AXUIElement](), at = attr(root, "AXMenuBar") as! AXUIElement
        for p in parts {
            var k = children(at)
            if let m = k.first, role(m) == "Menu" { k = children(m) }
            guard let hit = k.first(where: { text($0, "AXTitle").caseInsensitiveCompare(p) == .orderedSame })
                ?? k.first(where: { text($0, "AXTitle").localizedCaseInsensitiveContains(p) }) else { fail("no menu item \(p)") }
            chain.append(hit)
            at = hit
        }
        let leaf = chain.last!, name = text(leaf, "AXTitle")
        if (attr(leaf, "AXEnabled") as? Bool) == false { fail("\(name) is greyed out right now") }
        // the menu bar only shows Logic's menus while Logic is in front
        if app.isActive {
            let top = chain[0]
            AXUIElementSetMessagingTimeout(top, 0.15)
            Hand.press(top, parts.joined(separator: " > "))
            until(0.5) { frame(chain[1]).width > 1 && frame(chain[1]).minY > 0 }
            Hand.fly(middle(chain[1]))
            Hand.send("tap")
            if chain.count == 2 { AXUIElementSetMessagingTimeout(leaf, 1); act(leaf) }
            else { children(top).first.map { _ = act($0, "AXCancel") }; usleep(60000); act(leaf) }
        } else {
            Hand.fly(CGPoint(x: frame(main).midX, y: 70), parts.joined(separator: " > "))
            act(leaf)
        }
        print("menu \(name): sent")
    }

    // any control by name, in any Logic window
    struct Item { let e: AXUIElement; let role, name, value, window: String; let mid: CGPoint }
    static func items() -> [Item] {
        let quiet: Set<String> = ["Group", "SplitGroup", "ScrollArea", "Splitter", "Window", "Toolbar", "List", "LayoutArea"]
        return windows.flatMap { w in
            everything(w).compactMap { e in
                let r = role(e), n = label(e), f = frame(e)
                return n.isEmpty || quiet.contains(r) || f.width < 2 ? nil : Item(e: e, role: r, name: n, value: value(e), window: text(w, "AXTitle"), mid: CGPoint(x: f.midX, y: f.midY))
            }
        }
    }
    /// description, title, or the "Ratio" of a help text that opens "Ratio knob and field."
    static func label(_ e: AXUIElement) -> String {
        for k in ["AXDescription", "AXTitle"] { let t = text(e, k); if !t.isEmpty { return t } }
        let h = text(e, "AXHelp")
        for w in [" knob", " slider", " button", " pop-up"] { if let r = h.range(of: w), h.distance(from: h.startIndex, to: r.lowerBound) < 40 { return String(h[..<r.lowerBound]) } }
        return ""
    }
    static func click(_ raw: String) {
        var q = raw, nth: Int?
        if let h = q.range(of: "#", options: .backwards), let n = Int(q[h.upperBound...]) { nth = n; q = String(q[..<h.lowerBound]) }
        let all = items()
        var hit = all.filter { $0.name.caseInsensitiveCompare(q) == .orderedSame }
        if hit.isEmpty { hit = all.filter { $0.name.localizedCaseInsensitiveContains(q) } }
        if hit.isEmpty { fail("nothing called \(q)") }
        if hit.count > 1, nth == nil {
            fail("\(hit.count) controls match, add #N:\n" + hit.prefix(15).enumerated().map { "  #\($0 + 1) \($1.role) \($1.name) \($1.value) (\($1.window.suffix(24)))" }.joined(separator: "\n"))
        }
        guard let i = nth.map({ $0 >= 1 && $0 <= hit.count ? hit[$0 - 1] : nil }) ?? hit.first else { fail("only \(hit.count) matches") }
        Hand.press(i.e, i.name)
        until(0.25) { value(i.e) != i.value }
        print("click \(i.name): \(i.value) -> \(value(i.e))")
    }
}

/// exact name first, then a part of it; two partial matches is an error, never a guess
func match<T>(_ n: String, _ all: [T], _ name: (T) -> String, _ kind: String) -> T {
    if let e = all.first(where: { name($0).caseInsensitiveCompare(n) == .orderedSame }) { return e }
    let part = all.filter { name($0).localizedCaseInsensitiveContains(n) }
    if part.count == 1 { return part[0] }
    fail("\(part.isEmpty ? "no" : "more than one") \(kind) matches \(n): \((part.isEmpty ? all : part).map(name).joined(separator: ", "))")
}
