import Cocoa
/// thin layer over macOS accessibility: read, find and press controls

func fail(_ m: String) -> Never {
    Hand.rest()
    print("error: " + m)
    exit(1)
}

func attr(_ e: AXUIElement, _ k: String) -> AnyObject? {
    var v: AnyObject?
    AXUIElementCopyAttributeValue(e, k as CFString, &v)
    return v
}
func tidy(_ s: String) -> String { s.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ") }
func text(_ e: AXUIElement, _ k: String) -> String {
    guard let v = attr(e, k), CFGetTypeID(v) != AXValueGetTypeID() else { return "" }
    return tidy("\(v)")
}
func role(_ e: AXUIElement) -> String { String(text(e, "AXRole").dropFirst(2)) }
func desc(_ e: AXUIElement) -> String { text(e, "AXDescription") }
func value(_ e: AXUIElement) -> String { text(e, "AXValue") }
/// what the control displays, such as "-4.0 dB"
func shown(_ e: AXUIElement) -> String { let t = text(e, "AXValueDescription"); return t.isEmpty ? value(e) : t }
func number(_ s: String) -> Double { Double(s.replacingOccurrences(of: "−", with: "-").filter { "0123456789.-".contains($0) }) ?? .nan }

func frame(_ e: AXUIElement) -> CGRect {
    var p = CGPoint.zero, z = CGSize.zero
    if let v = attr(e, "AXPosition") { AXValueGetValue(v as! AXValue, .cgPoint, &p) }
    if let v = attr(e, "AXSize") { AXValueGetValue(v as! AXValue, .cgSize, &z) }
    return CGRect(origin: p, size: z)
}
func middle(_ e: AXUIElement) -> CGPoint { let f = frame(e); return CGPoint(x: f.midX, y: f.midY) }

/// Logic can pile thousands of dead splitters under one track header, so only both ends of a huge node are read
func children(_ e: AXUIElement) -> [AXUIElement] {
    var n: CFIndex = 0
    let counted = AXUIElementGetAttributeValueCount(e, "AXChildren" as CFString, &n) == .success
    // Chromium cannot count, so an uncounted or empty answer is read whole
    if !counted || n == 0 { return (attr(e, "AXChildren") as? [AXUIElement]) ?? [] }
    let read = { (from: CFIndex, count: CFIndex) -> [AXUIElement] in
        var got: CFArray?
        AXUIElementCopyAttributeValues(e, "AXChildren" as CFString, from, count, &got)
        return (got as? [AXUIElement]) ?? []
    }
    return n > 400 ? read(0, 40) + read(n - 40, 40) : read(0, n)
}
func first(_ e: AXUIElement, _ depth: Int = 14, where f: (AXUIElement) -> Bool) -> AXUIElement? {
    if f(e) { return e }
    if depth == 0 { return nil }
    for c in children(e) { if let r = first(c, depth - 1, where: f) { return r } }
    return nil
}
func everything(_ e: AXUIElement, _ depth: Int = 16) -> [AXUIElement] {
    [e] + (depth == 0 ? [] : children(e).flatMap { everything($0, depth - 1) })
}
@discardableResult func act(_ e: AXUIElement, _ a: String = "AXPress") -> Bool { AXUIElementPerformAction(e, a as CFString) == .success }

/// waits for a condition, checking every few milliseconds
@discardableResult func until(_ secs: Double, _ ok: () -> Bool) -> Bool {
    let end = Date().addingTimeInterval(secs)
    while Date() < end { if ok() { return true }; usleep(4000) }
    return ok()
}
