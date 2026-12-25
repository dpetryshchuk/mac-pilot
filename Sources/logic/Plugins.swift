import Cocoa
/// plugin windows: opened only when a knob needs one, reused by the next step, and left as the user had them
enum Plugins {
    static var now: (key: String, window: AXUIElement, wasOpen: Bool)?

    static func slot(_ s: AXUIElement, _ raw: String) -> (name: String, e: AXUIElement, on: Bool) {
        var q = raw, nth = 1
        if let h = q.range(of: "#", options: .backwards), let n = Int(q[h.upperBound...]) { nth = n; q = String(q[..<h.lowerBound]) }
        // slots shorten long names, so "Pitch Correction" also finds PitchCor
        let squash = { (t: String) in t.lowercased().filter { $0 != " " } }
        let hit = Mixer.slots(s).filter { squash($0.name).hasPrefix(squash(q)) || (squash($0.name).count > 5 && squash(q).hasPrefix(squash($0.name))) }
        if nth < 1 || nth > hit.count { fail("\(desc(s)) has \(hit.count) \(q)") }
        if hit.count > 1, !raw.contains("#") { fail("\(desc(s)) has \(hit.count) \(q), say \(q)#1 for the top one") }
        return hit[nth - 1]
    }
    static func open(_ n: String, _ plug: String) -> AXUIElement {
        let s = Mixer.strip(n), key = desc(s) + "|" + plug.lowercased()
        if let c = now, c.key == key, Logic.windows.contains(where: { CFEqual($0, c.window) }) { return c.window }
        close()
        let p = slot(s, plug)
        guard let b = children(p.e).first(where: { desc($0) == "open" }) else { fail("\(p.name) cannot be opened") }
        var wasOpen = false
        for _ in 0..<2 {
            let before = Logic.windows
            var fresh: AXUIElement?
            Hand.press(b, "\(desc(s)): \(p.name)")
            until(3) {
                let w = Logic.windows
                if w.count < before.count { wasOpen = true; return true }
                fresh = w.first { x in !before.contains { CFEqual($0, x) } }
                return fresh != nil
            }
            if let w = fresh {
                until(0.5) { !knobs(w).isEmpty }
                now = (key, w, wasOpen)
                return w
            }
            // the slot toggles, so an already open window has just closed: press again
        }
        fail("\(p.name) did not open")
    }
    static func close() {
        guard let c = now else { return }
        now = nil
        if !c.wasOpen, let b = everything(c.window, 3).first(where: { desc($0) == "close" }) { Hand.press(b); usleep(20000) }
    }
    static func knobs(_ w: AXUIElement) -> [(name: String, e: AXUIElement)] {
        everything(w).compactMap { e in
            let r = role(e)
            var a: CFArray?
            if r == "Button" { AXUIElementCopyActionNames(e, &a) }
            let turns = r == "Slider" || (r == "Button" && ((a as? [String])?.contains("AXIncrement") ?? false))
            return turns && !shown(e).isEmpty ? (Logic.label(e), e) : nil
        }
    }
    static func list(_ n: String, _ plug: String) {
        for (i, k) in knobs(open(n, plug)).enumerated() { print("  #\(i + 1) \(k.name.isEmpty ? "(no name)" : k.name): \(shown(k.e))") }
    }
    static func set(_ n: String, _ plug: String, _ knob: String, _ a: ArraySlice<String>) {
        let w = open(n, plug), all = knobs(w)
        let k: (name: String, e: AXUIElement)
        if knob.hasPrefix("#"), let i = Int(knob.dropFirst()) {
            guard i >= 1, i <= all.count else { fail("only \(all.count) knobs") }
            k = all[i - 1]
        }
        else { k = match(knob, all.filter { !$0.name.isEmpty }, { $0.name }, "knob") }
        let was = shown(k.e)
        // Compressor shows its threshold in percent of a -50 to 0 dB dial
        let dB = plug.lowercased().hasPrefix("comp") && k.name == "Threshold" && a.last?.lowercased().hasSuffix("db") == true
        var t: Double
        if dB {
            let v = number(a.last!)
            t = a.first == "by" ? number(was) + v * 2 : (v + 50) * 2
        } else { t = Mixer.goal(k.e, a) }
        t = (t * 1000).rounded() / 1000
        let p = middle(k.e), up = t > number(was)
        Hand.fly(p, "\(k.name) → \(a.joined(separator: " "))")
        Hand.send("tap")
        Hand.fly(CGPoint(x: p.x, y: p.y + (up ? -22 : 22)))
        role(k.e) == "Slider" ? turn(k.e, t) : step(k.e, t)
        print("\(desc(Mixer.strip(n))) \(plug) \(k.name): \(was) -> \(shown(k.e))")
    }
    /// raw and displayed numbers can differ, so try the number itself, then search between the ends
    static func turn(_ e: AXUIElement, _ t: Double) {
        let near = { abs(number(shown(e)) - t) <= max(0.5, abs(t) * 0.01) }
        if near(), abs(number(shown(e)) - t) < 0.01 { return }
        settle(e, t)
        if near() { return }
        var lo = number(text(e, "AXMinValue")), hi = number(text(e, "AXMaxValue"))
        if lo.isNaN || hi.isNaN { return }
        for _ in 0..<16 {
            let m = (lo + hi) / 2
            settle(e, m)
            if near() { return }
            if number(shown(e)) < t { lo = m } else { hi = m }
        }
    }
    static func settle(_ e: AXUIElement, _ raw: Double) {
        for _ in 0..<300 {
            let v = value(e)
            if abs(number(v) - raw) < 0.01 { return }
            AXUIElementSetAttributeValue(e, "AXValue" as CFString, NSNumber(value: raw))
            if !until(0.12, { value(e) != v }) { return }
        }
    }
    static func step(_ e: AXUIElement, _ t: Double) {
        let up = number(shown(e)) < t
        for _ in 0..<400 {
            let v = number(shown(e))
            if up ? v >= t : v <= t { return }
            act(e, up ? "AXIncrement" : "AXDecrement")
            if !until(0.4, { number(shown(e)) != v }) { return }
        }
    }
    static func power(_ n: String, _ plug: String, _ want: Bool) {
        let s = Mixer.strip(n), p = slot(s, plug)
        if p.on == want { print("\(p.name) already \(want ? "on" : "off")"); return }
        Hand.press(children(p.e).first { desc($0) == "bypass" }!, "\(p.name) \(want ? "on" : "off")")
        until(0.6) { slot(s, plug).on == want }
        print("\(desc(s)) \(p.name): \(slot(s, plug).on ? "on" : "off")")
    }
}
