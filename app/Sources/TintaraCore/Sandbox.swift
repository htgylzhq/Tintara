import Foundation

/// 原型只允许写入带标记文件的沙盒目录，不接受任何真实配置路径。
public struct Sandbox: Sendable {
    public static let marker = ".tintara-sandbox"
    public let root: URL

    public enum Failure: Error { case notSandbox, escapes }

    public init(root: URL) throws {
        let resolved = root.resolvingSymlinksInPath()
        guard FileManager.default.fileExists(atPath: resolved.appending(path: Self.marker).path) else {
            throw Failure.notSandbox
        }
        self.root = resolved
    }

    public static func create(at root: URL) throws -> Sandbox {
        let files = FileManager.default
        if !files.fileExists(atPath: root.path) {
            try files.createDirectory(at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try Data().write(to: root.appending(path: marker))
        }
        return try Sandbox(root: root)
    }

    public func url(_ path: String) throws -> URL {
        let url = root.appending(path: path)
        let parent = url.deletingLastPathComponent()
        guard !path.split(separator: "/").contains("..") else { throw Failure.escapes }
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        guard (parent.resolvingSymlinksInPath().path + "/").hasPrefix(root.path + "/") else { throw Failure.escapes }
        return url
    }

    func read(_ path: String) throws -> Data? {
        let url = try url(path)
        return FileManager.default.fileExists(atPath: url.path) ? try Data(contentsOf: url) : nil
    }

    func write(_ data: Data, to path: String) throws {
        let url = try url(path)
        try data.write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
