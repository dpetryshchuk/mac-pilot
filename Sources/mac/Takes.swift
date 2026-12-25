import AVFoundation
/// recordings on disk: reads levels straight from the files, without touching Logic
enum Takes {
    static var folder: String { Logic.project + "/Media/Audio Files" }
    static func files(_ track: String) -> [URL] {
        let all = (try? FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: folder), includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        let when = { (u: URL) in (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast }
        return all.filter { $0.lastPathComponent.lowercased().hasPrefix(track.lowercased() + " #") }.sorted { when($0) < when($1) }
    }
    static func dB(_ x: Float) -> Double { 20 * log10(Double(max(x, 1e-6))) }
    /// loudest sample of each 5 ms
    static func envelope(_ u: URL) -> [Double] {
        guard let f = try? AVAudioFile(forReading: u), f.length > 0,
              let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)), (try? f.read(into: b)) != nil else { return [] }
        let n = Int(b.frameLength), hop = Int(f.processingFormat.sampleRate / 200), ch = Int(f.processingFormat.channelCount)
        return stride(from: 0, to: n - hop, by: hop).map { i in
            var m: Float = 0
            for c in 0..<ch { let p = b.floatChannelData![c]; for j in i..<i + hop { m = max(m, abs(p[j])) } }
            return dB(m)
        }
    }
    static func report(_ what: String) {
        let list = what.hasPrefix("/") ? [URL(fileURLWithPath: what)] : files(Logic.track(what).name)
        if list.isEmpty { fail("no recordings for \(what)") }
        for u in list {
            let e = envelope(u), sung = e.filter { $0 > -40 }.sorted()
            if sung.count < 200 { print("\(u.lastPathComponent): almost nothing sung"); continue }
            let q = { (k: Double) in sung[Int(k * Double(sung.count - 1))] }
            let top = q(1), note = top > -0.3 ? "  CLIPPED" : top > -3 ? "  very hot, turn the input down" : top < -18 ? "  quiet, turn the input up" : ""
            print(String(format: "%@: %.0fs sung, usual %.0f dB, loud %.0f dB, top %.1f dB%@", u.lastPathComponent, Double(sung.count) / 200, q(0.5), q(0.9), top, note))
        }
    }
}
