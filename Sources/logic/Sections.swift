import Foundation
/// named stretches of a song, kept in sections/ under the project's own name
enum Sections {
    static var file: String {
        let d = URL(fileURLWithPath: Mixer.folder).deletingLastPathComponent().path + "/sections"
        try? FileManager.default.createDirectory(atPath: d, withIntermediateDirectories: true)
        return d + "/" + URL(fileURLWithPath: Logic.project).deletingPathExtension().lastPathComponent + ".json"
    }
    static func all() -> [String: [Double]] {
        FileManager.default.contents(atPath: file).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: [Double]] } ?? [:]
    }
    static func add(_ n: String, _ from: Double, _ to: Double) {
        guard from >= 1, to > from else { fail("a section needs a first bar and a later last bar") }
        var d = all()
        d[n] = [from, to]
        try! JSONSerialization.data(withJSONObject: d, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: file))
        print("\(n): bars \(Int(from)) to \(Int(to))")
    }
    static func find(_ n: String) -> (Double, Double) {
        let s = match(n, all().map { ($0.key, $0.value) }, { $0.0 }, "section")
        return (s.1[0], s.1[1])
    }
    static func bar(_ t: String) -> Double { Double(t) ?? find(t).0 }
}
