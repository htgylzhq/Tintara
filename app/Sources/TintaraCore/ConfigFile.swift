import Foundation

/// 用户的真实配置文件。保留链接和权限，写入前确认内容没有变过。
struct ConfigFile {
    let url: URL
    /// 测试用：在每次写入之前插入一步，模拟别人恰好在此刻改动文件。
    @TaskLocal static var beforeWrite: (@Sendable (URL) -> Void)?

    /// 文件不存在时返回 nil。文件或所在文件夹没有读取权限时抛出错误，不当作不存在。
    func text() throws -> String? {
        let data: Data
        do { data = try Data(contentsOf: url) } catch CocoaError.fileReadNoSuchFile { return nil }
        guard let text = String(data: data, encoding: .utf8) else { throw AdapterError.invalid(L.notUTF8) }
        return text
    }

    /// 内容仍为 old 时换成 new，nil 表示文件不存在。
    func replace(_ old: String?, with new: String?) throws {
        Self.beforeWrite?(url)
        let files = FileManager.default
        // 配置可能是指向 dotfiles 的链接，写入目标而不是替换链接。
        let target = url.resolvingSymlinksInPath()
        // 原子替换只看目录权限，要自己尊重文件的只读标记。
        guard !files.fileExists(atPath: target.path) || files.isWritableFile(atPath: target.path) else {
            throw AdapterError.unavailable(L.readOnly(target.lastPathComponent))
        }
        try files.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        let mode = try? files.attributesOfItem(atPath: target.path)[.posixPermissions]
        guard try text() == old else { throw AdapterError.changedMeanwhile }
        guard let new else {
            if old != nil { try files.removeItem(at: url) }
            return
        }
        try Data(new.utf8).write(to: target, options: .atomic)
        try files.setAttributes([.posixPermissions: mode ?? 0o600], ofItemAtPath: target.path)
    }
}
