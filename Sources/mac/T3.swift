import Foundation
/// T3 Code chats, through its own `t3` command
enum T3 {
    struct Chat: Decodable, Identifiable, Hashable {
        let threadId, title, status, updatedAt: String
        let providerInstanceId, model: String?
        let settled: Bool
        let parentThreadId: String?
        var id: String { threadId }
    }
    struct Answer: Decodable { let threadId: String; let reply, error: String? }
    static let home = FileManager.default.homeDirectoryForCurrentUser.path
    static let binary = [home + "/.t3/bin/t3", home + "/.local/bin/t3"].first { FileManager.default.isExecutableFile(atPath: $0) }
    /// the folder whose chats are offered; set with: mac chat FOLDER
    static var project: String? { Hand.store.string(forKey: "t3.project") }

    static func run(_ args: [String], _ input: String? = nil) -> (out: String, error: String, code: Int32) {
        guard let binary else { return ("", "T3 Code's t3 command is not installed", 1) }
        let p = Process(), out = Pipe(), err = Pipe(), give = Pipe()
        p.executableURL = URL(fileURLWithPath: binary)
        p.arguments = args
        // a chat that started the arrow must not leak into the chats it messages
        p.environment = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("T3CODE_") }
        p.standardOutput = out
        p.standardError = err
        p.standardInput = give
        do { try p.run() } catch { return ("", "t3 did not start", 1) }
        if let input { give.fileHandleForWriting.write(Data(input.utf8)) }
        try? give.fileHandleForWriting.close()
        var bad = Data()
        let both = DispatchGroup()
        DispatchQueue.global().async(group: both) { bad = err.fileHandleForReading.readDataToEndOfFile() }
        let good = out.fileHandleForReading.readDataToEndOfFile()
        both.wait()
        p.waitUntilExit()
        let clean = { (d: Data) in String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) }
        return (clean(good), clean(bad), p.terminationStatus)
    }
    /// open chats, latest first
    static func chats() -> (list: [Chat], error: String?) {
        guard let project else { return ([], "Choose a project first: mac chat FOLDER") }
        let r = run(["thread", "list", "--project", project, "--json"])
        guard r.code == 0, let all = try? JSONDecoder().decode([Chat].self, from: Data(r.out.utf8)) else { return ([], r.error.isEmpty ? "T3 Code did not answer. Is it open?" : r.error) }
        return (all.filter { !$0.settled && $0.parentThreadId == nil }.sorted { $0.updatedAt > $1.updatedAt }, nil)
    }
}
