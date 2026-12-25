import Foundation

/// 在带注释和尾逗号的 JSON 中定位一个顶层键，只改它的值，其余字节不动。
struct JSONCObject {
    private let bytes: [UInt8]
    private let bodyStart: Int
    private let value: Range<Int>?
    private let key: String

    init(_ text: String, key: String) throws {
        // 先确认整份文件合法，格式不明时不猜测。
        guard (try? Self.parse(text)) != nil else { throw AdapterError.invalid(L.unclearFile) }
        var scanner = Scanner(bytes: Array(text.utf8))
        try scanner.skipTrivia()
        try scanner.expect(UInt8(ascii: "{"))
        let start = scanner.index
        var found: [Range<Int>] = []
        while true {
            try scanner.skipTrivia(andCommas: true)
            if scanner.current == UInt8(ascii: "}") { break }
            let keyRange = try scanner.string()
            try scanner.skipTrivia()
            try scanner.expect(UInt8(ascii: ":"))
            try scanner.skipTrivia()
            let begin = scanner.index
            try scanner.skipValue()
            let name = String(decoding: scanner.bytes[keyRange], as: UTF8.self)
            if name == "\"\(key)\"" { found.append(begin..<scanner.index) }
        }
        guard found.count <= 1 else { throw AdapterError.invalid(L.duplicated(key)) }
        bytes = scanner.bytes
        bodyStart = start
        value = found.first
        self.key = key
    }

    var rawValue: String? { value.map { String(decoding: bytes[$0], as: UTF8.self) } }

    private func insertion(_ raw: String) -> [UInt8] { Array("\n  \"\(key)\": \(raw),".utf8) }

    /// nil 表示移除本工具插入的键。
    func replacing(with raw: String?) throws -> String {
        var result = bytes
        if let raw {
            if let value { result.replaceSubrange(value, with: Array(raw.utf8)) } else { result.insert(contentsOf: insertion(raw), at: bodyStart) }
        } else if let rawValue {
            let inserted = insertion(rawValue)
            guard bytes[bodyStart...].starts(with: inserted) else { throw AdapterError.invalid(L.cannotRemove(key)) }
            result.removeSubrange(bodyStart..<(bodyStart + inserted.count))
        }
        let text = String(decoding: result, as: UTF8.self)
        // 除目标键外，解析结果必须完全相同。
        var before = try Self.parse(String(decoding: bytes, as: UTF8.self)), after = try Self.parse(text)
        before[key] = nil
        after[key] = nil
        guard NSDictionary(dictionary: before).isEqual(to: after) else { throw AdapterError.invalid(L.wouldAffectOthers) }
        return text
    }

    private static func parse(_ text: String) throws -> [String: Any] {
        guard let object = try JSONSerialization.jsonObject(with: Data(text.utf8), options: .json5Allowed) as? [String: Any] else {
            throw AdapterError.invalid(L.notObject)
        }
        return object
    }
}

private struct Scanner {
    let bytes: [UInt8]
    var index = 0

    init(bytes: [UInt8]) { self.bytes = bytes }

    var current: UInt8? { index < bytes.count ? bytes[index] : nil }
    private var next: UInt8? { index + 1 < bytes.count ? bytes[index + 1] : nil }
    private var failure: AdapterError { .invalid(L.unclearFile) }

    mutating func expect(_ byte: UInt8) throws {
        guard current == byte else { throw failure }
        index += 1
    }

    mutating func skipTrivia(andCommas: Bool = false) throws {
        while let byte = current {
            if byte == 32 || (9...13).contains(byte) || (andCommas && byte == UInt8(ascii: ",")) {
                index += 1
            } else if byte == UInt8(ascii: "/"), next == UInt8(ascii: "/") {
                while let byte = current, byte != 10 { _ = byte; index += 1 }
            } else if byte == UInt8(ascii: "/"), next == UInt8(ascii: "*") {
                index += 2
                while current != UInt8(ascii: "*") || next != UInt8(ascii: "/") {
                    guard current != nil else { throw failure }
                    index += 1
                }
                index += 2
            } else {
                return
            }
        }
    }

    mutating func string() throws -> Range<Int> {
        let start = index
        try expect(UInt8(ascii: "\""))
        while let byte = current {
            index += byte == UInt8(ascii: "\\") ? 2 : 1
            if byte == UInt8(ascii: "\"") { return start..<index }
        }
        throw failure
    }

    mutating func skipValue() throws {
        var depth = 0
        repeat {
            if depth > 0 { try skipTrivia(andCommas: true) }
            guard let byte = current else { throw failure }
            switch byte {
            case UInt8(ascii: "\""): _ = try string()
            case UInt8(ascii: "{"), UInt8(ascii: "["): depth += 1; index += 1
            case UInt8(ascii: "}"), UInt8(ascii: "]"):
                guard depth > 0 else { throw failure }
                depth -= 1
                index += 1
            case UInt8(ascii: ":") where depth > 0: index += 1
            default:
                let start = index
                while let byte = current, !Array(",]}:/\" \t\r\n".utf8).contains(byte) { _ = byte; index += 1 }
                guard index > start else { throw failure }
            }
        } while depth > 0
    }
}
