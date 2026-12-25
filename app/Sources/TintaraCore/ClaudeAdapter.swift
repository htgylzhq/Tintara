import Foundation

/// 写入意图文件，由会话内的桥接模组接收并回报。
public struct ClaudeAdapter: Adapter {
    public let id = "claude"
    public let name = "Claude Code"
    let sandbox: Sandbox

    struct Intent: Codable {
        var format = 1
        var version: Int
        var theme: String
        var large: Bool
        /// 只在强制明暗时写出，旧版模组不认识这个键。
        var mode: String?

        var fields: Fields {
            // none 表示已恢复，等同于没有接入。
            guard theme != "none" else { return [:] }
            var fields = ["theme": theme]
            fields["mode"] = mode
            return fields
        }
    }

    struct Receipt: Decodable {
        struct Entry: Decodable {
            let state: String
            let version: Int?
        }
        let session: String
        let log: [Entry]
    }

    public init(sandbox: Sandbox) { self.sandbox = sandbox }

    public func target(for selection: Selection) -> Fields {
        var fields = ["theme": selection.group.id]
        if selection.appearance != .system { fields["mode"] = selection.appearance.rawValue }
        return fields
    }

    private func intent() throws -> Intent? {
        try sandbox.read("claude/intent.json").map {
            do { return try JSONDecoder().decode(Intent.self, from: $0) } catch { throw AdapterError.invalid(L.unclearFile) }
        }
    }

    public func read() throws -> Fields { try intent()?.fields ?? [:] }

    public func edits(to fields: Fields, from expected: Fields) throws -> [Edit] {
        let file = ConfigFile(url: try sandbox.url("claude/intent.json")), old = try file.text(), current = try intent()
        guard (current?.fields ?? [:]) == expected else { throw AdapterError.changedMeanwhile }
        // 版本必须递增，撤销也算一次新的切换。时间戳可避免文件被删后版本倒退。
        let version = max((current?.version ?? 0) + 1, Int(Date().timeIntervalSince1970 * 1000))
        let next = Intent(version: version, theme: fields["theme"] ?? "none", large: current?.large ?? false, mode: fields["mode"])
        return [Edit(file: file, old: old, new: String(decoding: try JSONEncoder().encode(next), as: UTF8.self))]
    }

    public func status(writtenAt _: Date?) -> Status {
        guard let version = try? intent()?.version, let folder = try? sandbox.url("claude/receipts/x").deletingLastPathComponent()
        else { return .saved(L.waitingForSessions) }
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        let states = files.filter { $0.pathExtension == "json" }.compactMap { file -> String? in
            guard let data = try? Data(contentsOf: file), let receipt = try? JSONDecoder().decode(Receipt.self, from: data) else { return nil }
            return receipt.log.last { $0.version == version && $0.state != "stale-version" }?.state
        }
        let drawn = states.count { $0 == "drawn" }
        let refused = states.count { $0 == "denied" || $0 == "error" }
        let waiting = states.count - drawn - refused
        let note = L.list([refused > 0 ? L.refused(refused) : nil, waiting > 0 ? L.waiting(waiting) : nil].compactMap { $0 })
        if drawn > 0 { return .drawn(sessions: drawn, note: note) }
        return .saved(note.isEmpty ? L.waitingForSessions : note)
    }
}
