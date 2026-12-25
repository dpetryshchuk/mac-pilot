import Cocoa
/// channel strips: faders, pan, sends, plugin slots and meters
enum Mixer {
    static func area() -> AXUIElement {
        func look() -> AXUIElement? {
            children(Logic.main).first { desc($0) == "Mixer" && role($0) == "Group" }
                .flatMap { first($0, where: { role($0) == "LayoutArea" && desc($0) == "Mixer" }) }
        }
        if let a = look() { return a }
        Logic.toggle("Mixer", true)
        var a: AXUIElement?
        until(2) { a = look(); return a != nil }
        return a ?? { fail("the Mixer did not open") }()
    }
    static let strips: [AXUIElement] = {
        let a = area()
        let all = { children(a).filter { role($0) == "LayoutItem" } }
        // slots scrolled out of view have no names, so scroll the strips to the top
        let nameless = { all().prefix(2).contains { children($0).contains { role($0) == "Group" && desc($0) == "audio plug-in" } } }
        if nameless() { scrollTop(a, nameless) }
        return all()
    }()
    static func scrollTop(_ a: AXUIElement, _ nameless: () -> Bool) {
        guard let s = children(a).first else { return }
        let p = CGPoint(x: frame(s).midX, y: frame(Logic.main).maxY - 60)
        Hand.fly(p, "Scroll mixer up")
        for _ in 0..<12 where nameless() {
            let e = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: 10, wheel2: 0, wheel3: 0)!
            e.location = p
            e.postToPid(Logic.app.processIdentifier)
            usleep(60000)
        }
        if nameless() { fail("scroll the Mixer up so the plugin slots show") }
    }
    static func strip(_ n: String) -> AXUIElement { match(n, strips, desc, "strip") }
    static func part(_ s: AXUIElement, _ r: String, _ d: String) -> AXUIElement? { children(s).first { role($0) == r && desc($0) == d } }

    /// top to bottom, as the strip shows them
    static func slots(_ s: AXUIElement) -> [(name: String, e: AXUIElement, on: Bool)] {
        children(s).filter { g in role(g) == "Group" && children(g).contains { desc($0) == "open" } }
            .map { g in (desc(g), g, children(g).first { desc($0) == "bypass" }.map { value($0) != "1" } ?? true) }.reversed()
    }
    static func sends(_ s: AXUIElement) -> [(bus: String, knob: AXUIElement)] {
        let k = children(s)
        let buses = k.filter { role($0) == "Group" && desc($0).hasPrefix("Bus ") }.map(desc)
        return Array(zip(buses, k.filter { role($0) == "Slider" && desc($0) == "send knob" })).map { ($0, $1) }.reversed()
    }
    /// "Bus 2", "2", or what the bus feeds: reverb, delay, widener, or the effect's own name
    static func bus(_ n: String) -> String {
        if n.hasPrefix("Bus ") { return n }
        if Int(n) != nil { return "Bus \(n)" }
        let words = ["reverb": ["verb", "space designer"], "delay": ["tape d", "echo", "stereo d", "delay des"], "echo": ["tape d", "echo", "stereo d", "delay des"],
                     "widener": ["smple", "sample d", "spread"], "width": ["smple", "sample d", "spread"]][n.lowercased()] ?? [n.lowercased()]
        for s in strips where desc(s).hasPrefix("Aux") && slots(s).contains(where: { p in words.contains { p.name.lowercased().contains($0) } }) {
            if let b = children(s).first(where: { desc($0).hasPrefix("Bus ") && role($0) != "Group" }) { return desc(b) }
        }
        fail("no bus feeds a \(n)")
    }

    /// Logic moves a control part way per write, so write toward the target until the display reaches it
    static func push(_ e: AXUIElement, to t: Double, slack: Double) {
        let up = number(shown(e)) < t, edge = up ? 2.0e9 : 0.0
        for _ in 0..<500 {
            let v = number(shown(e))
            if up ? v >= t - slack : v <= t + slack { return }
            AXUIElementSetAttributeValue(e, "AXValue" as CFString, NSNumber(value: edge))
            if !until(0.4, { number(shown(e)) != v }) { return }
        }
    }
    /// "-9", or "by 2" for a change from where it is
    static func goal(_ e: AXUIElement, _ a: ArraySlice<String>) -> Double {
        let by = a.first == "by"
        guard let v = a.dropFirst(by ? 1 : 0).first.map(number), !v.isNaN else { fail("needs a number, or: by NUMBER") }
        return by ? number(shown(e)) + v : v
    }
    static func move(_ e: AXUIElement, _ name: String, _ a: ArraySlice<String>, slack: Double) {
        let t = goal(e, a), was = shown(e)
        Hand.fly(middle(e), "\(name) \(was) → \(t.formatted())")
        Hand.send("tap")
        push(e, to: t, slack: slack)
        if let k = children(e).first(where: { role($0) == "ValueIndicator" }) { Hand.fly(middle(k)) }
        print("\(name): \(was) -> \(shown(e))")
    }
    static func fader(_ n: String, _ a: ArraySlice<String>) {
        let s = strip(n)
        move(part(s, "Slider", "volume fader")!, "\(desc(s)) volume", a, slack: 0.05)
    }
    static func pan(_ n: String, _ a: ArraySlice<String>) {
        let s = strip(n)
        guard let e = part(s, "Slider", "pan") else { fail("\(desc(s)) has no pan") }
        move(e, "\(desc(s)) pan", a, slack: 0.5)
    }
    static func send(_ n: String, _ to: String, _ a: ArraySlice<String>) {
        let s = strip(n), b = bus(to)
        guard let k = sends(s).first(where: { $0.bus == b }) else { fail("\(desc(s)) has no send to \(b)") }
        move(k.knob, "\(desc(s)) \(to.lowercased()) send", a, slack: 0.5)
    }
    static func peak(_ s: AXUIElement) -> Double? {
        children(s).first { desc($0) == "peak level meter" }.flatMap { let v = number(text($0, "AXTitle").replacingOccurrences(of: "peak level meter", with: "")); return v.isNaN ? nil : v }
    }
    static func show(_ only: String?) {
        for s in only.map({ [strip($0)] }) ?? strips {
            let level = part(s, "Slider", "volume fader").map(shown) ?? ""
            let p = peak(s).map { "  peak \($0)\($0 > 0 ? "  TOO LOUD" : "")" } ?? ""
            print("\(desc(s))  \(level)\(p)")
            let w = sends(s).map { "\($0.bus) \(shown($0.knob))" }
            if !w.isEmpty { print("   sends: " + w.joined(separator: ", ")) }
            let l = slots(s).map { $0.name + ($0.on ? "" : " (off)") }
            if !l.isEmpty { print("   chain: " + l.joined(separator: " > ")) }
        }
    }

    /// plays the bars once and reads how much the strip's first compressor turns down
    static func reduction(_ n: String, _ from: Double, _ to: Double) {
        let s = strip(n)
        guard let m = part(s, "Button", "gain reduction meter") else { fail("\(desc(s)) has no gain reduction meter") }
        Logic.stop()
        Logic.jump(from)
        Hand.press(Logic.button("Play"), "Measure \(desc(s))")
        Hand.fly(middle(m))
        var v = [Double]()
        let end = Date().addingTimeInterval(90)
        until(3) { Logic.isOn("Play") }
        while Date() < end, Logic.position.0 < to, Logic.isOn("Play") {
            let d = abs(number(value(m).components(separatedBy: ",").last ?? ""))
            if !d.isNaN { v.append(d) }
            usleep(20000)
        }
        Logic.stop()
        let busy = v.filter { $0 > 0.2 }.sorted()
        if busy.isEmpty { print("\(desc(s)): never compressing in bars \(Int(from)) to \(Int(to))"); return }
        print(String(format: "%@: usual %.1f dB, loud notes %.1f dB, most %.1f dB", desc(s), busy[busy.count / 2], busy[Int(Double(busy.count - 1) * 0.9)], busy.last!))
    }

    // saved mixes
    static var folder: String {
        let d = Bundle.main.executableURL!.resolvingSymlinksInPath().deletingLastPathComponent().deletingLastPathComponent().path + "/snapshots"
        try? FileManager.default.createDirectory(atPath: d, withIntermediateDirectories: true)
        return d
    }
    static func levels() -> [String: Double] {
        var d = [String: Double]()
        for s in strips {
            if let f = part(s, "Slider", "volume fader") { d["\(desc(s))|fader"] = number(shown(f)) }
            for k in sends(s) { d["\(desc(s))|\(k.bus)"] = number(shown(k.knob)) }
        }
        return d.filter { !$0.value.isNaN }
    }
    static func snapshot(_ n: String) {
        let d = levels()
        try! JSONSerialization.data(withJSONObject: d, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: "\(folder)/\(n).json"))
        print("saved mix \(n): \(d.count) levels")
    }
    static func restore(_ n: String) {
        guard let raw = FileManager.default.contents(atPath: "\(folder)/\(n).json"),
              let want = try? JSONSerialization.jsonObject(with: raw) as? [String: Double] else { fail("no saved mix \(n)") }
        let now = levels()
        var moved = 0
        for (k, v) in want.sorted(by: { $0.key < $1.key }) {
            guard let c = now[k], abs(c - v) > 0.55 || (k.hasSuffix("|fader") && abs(c - v) > 0.05) else { continue }
            let p = k.components(separatedBy: "|")
            p[1] == "fader" ? fader(p[0], ["\(v)"]) : send(p[0], p[1], ["\(v)"])
            moved += 1
        }
        print("restored \(n): \(moved) changed")
    }
}
