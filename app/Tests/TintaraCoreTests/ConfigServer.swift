import Foundation
@testable import TintaraCore

let codexExecutable = URL(
    filePath: "/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex")

/// 官方配置服务，只在临时目录里核对适配器写出的文件。
final class ConfigServer {
    private let process = Process()
    private let input = Pipe()
    private let output = Pipe()
    private var buffer = Data()
    private var nextID = 0

    init(executable: URL, home: URL) throws {
        guard FileManager.default.isExecutableFile(atPath: executable.path) else {
            throw AdapterError.unavailable("未找到 Codex 配置服务")
        }
        process.executableURL = executable
        process.arguments = ["app-server"]
        process.currentDirectoryURL = home
        process.environment = ["HOME": home.path, "CODEX_HOME": home.path, "PATH": "/usr/bin:/bin", "TMPDIR": home.path]
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        do {
            _ = try call("initialize", ["clientInfo": ["name": "tintara", "version": "0.1"]])
            try send(["method": "initialized", "params": [String: Any]()])
        } catch {
            stop()
            throw error
        }
    }

    func stop() {
        process.terminate()
        process.waitUntilExit()
    }

    private func send(_ message: [String: Any]) throws {
        try input.fileHandleForWriting.write(contentsOf: JSONSerialization.data(withJSONObject: message) + Data("\n".utf8))
    }

    func call(_ method: String, _ params: [String: Any]) throws -> [String: Any] {
        nextID += 1
        try send(["id": nextID, "method": method, "params": params])
        let deadline = Date(timeIntervalSinceNow: 5)
        while let line = try nextLine(before: deadline) {
            guard let reply = try JSONSerialization.jsonObject(with: line) as? [String: Any], reply["id"] as? Int == nextID else { continue }
            if let error = reply["error"] as? [String: Any] {
                throw AdapterError.invalid("Codex 配置服务拒绝（\(error["code"] ?? "未知")）")
            }
            return reply["result"] as? [String: Any] ?? [:]
        }
        throw AdapterError.unavailable("Codex 配置服务没有响应")
    }

    private func nextLine(before deadline: Date) throws -> Data? {
        let handle = output.fileHandleForReading
        while true {
            if let end = buffer.firstIndex(of: 10) {
                let line = buffer[buffer.startIndex..<end]
                buffer = Data(buffer[(end + 1)...])
                return Data(line)
            }
            var poll = pollfd(fd: handle.fileDescriptor, events: Int16(POLLIN), revents: 0)
            let wait = Int32(max(0, deadline.timeIntervalSinceNow * 1000))
            guard wait > 0, Darwin.poll(&poll, 1, wait) > 0 else { return nil }
            let chunk = handle.availableData
            guard !chunk.isEmpty else { return nil }
            buffer.append(chunk)
        }
    }
}
