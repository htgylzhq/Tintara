import Foundation

/// 按行定位一张标准表，只读写其中的单行值。遇到其他写法一律拒绝，不猜测。
struct TOMLTable {
    private let path: String
    private var lines: [String]
    /// 哪些行是多行数组或内联表的后续行，与 lines 一一对应。这些行里的内容不是表头，也不是键。
    private var isInner: [Bool]
    private var header: Int?

    var text: String { lines.joined(separator: "\n") }

    /// path 是 `desktop` 或 `appearance.themes` 这样的完整表名。
    init(_ text: String, path: String) throws {
        self.path = path
        lines = text.components(separatedBy: "\n")
        let parts = path.components(separatedBy: ".")
        let unclear = AdapterError.invalid(L.unclearFile)
        // 多行字符串里可能有看似表头的内容。
        guard !text.contains("\"\"\""), !text.contains("\'\'\'") else { throw unclear }
        isInner = try Self.innerLines(lines)
        for (index, line) in lines.enumerated() where !isInner[index] {
            let line = line.trimmingCharacters(in: .whitespaces.union(.newlines))
            if line.hasPrefix("[") {
                guard !line.hasPrefix("[\(parts[0])") || line.contains("]") else { throw unclear }
                let name = line.drop { $0 == "[" }.prefix { $0 != "]" }.filter { !"\"\' \t".contains($0) }
                guard name == path else { continue }
                // 只认标准写法，带引号、空格或表数组的都不碰。
                guard header == nil, line.hasPrefix("[\(path)]") else { throw unclear }
                header = index
            } else if let key = line.firstMatch(of: /^["']?([A-Za-z0-9_-]+)["']?\s*[.=]/)?.1, parts.contains(String(key)) {
                // 同一张表也可能用内联或点号写法定义。
                throw unclear
            }
        }
    }

    private var body: Range<Int> {
        guard let header else { return 0..<0 }
        let start = header + 1
        let end = lines.indices[start...].first { !isInner[$0] && lines[$0].drop(while: \.isWhitespace).hasPrefix("[") } ?? lines.count
        return start..<end
    }

    /// 括号没有配对或字符串没有结束时视为格式不明。
    private static func innerLines(_ lines: [String]) throws -> [Bool] {
        var depth = 0
        let result = try lines.map { line in
            let isInner = depth > 0
            var quote: Character?, isEscaped = false
            for character in line {
                if let open = quote {
                    if isEscaped { isEscaped = false } else if character == "\\", open == "\"" { isEscaped = true } else if character == open { quote = nil }
                    continue
                }
                if character == "#" { break }
                if "\"\'".contains(character) { quote = character }
                if "{[".contains(character) { depth += 1 }
                if "}]".contains(character) { depth -= 1 }
            }
            guard quote == nil, depth >= 0 else { throw AdapterError.invalid(L.unclearFile) }
            return isInner
        }
        guard depth == 0 else { throw AdapterError.invalid(L.unclearFile) }
        return result
    }

    private mutating func insert(_ line: String, at index: Int) {
        lines.insert(line, at: index)
        isInner.insert(false, at: index)
    }

    private mutating func remove(at index: Int) {
        lines.remove(at: index)
        isInner.remove(at: index)
    }

    /// 单行的任意值，用于内联表和布尔值。
    func rawValue(_ key: String) throws -> String? { try find(key, isRaw: true).map { String(lines[$0.index][$0.value]) } }

    mutating func setRaw(_ key: String, to value: String?) throws { try set(key, raw: value, isRaw: true) }

    private func find(_ key: String, isRaw: Bool = false) throws -> (index: Int, value: Range<String.Index>)? {
        var found: (Int, Range<String.Index>)?
        for index in body where !isInner[index] {
            guard let match = lines[index].firstMatch(of: /^\s*["']?([A-Za-z0-9_-]+)["']?\s*[.=]/), match.1 == key else { continue }
            if isRaw {
                guard found == nil, let raw = lines[index].wholeMatch(of: /\s*[A-Za-z0-9_-]+\s*=\s*(\S(?:.*\S)?)\s*/)?.1, Self.isComplete(raw) else {
                    throw AdapterError.invalid(L.unsupported(key))
                }
                found = (index, raw.startIndex..<raw.endIndex)
                continue
            }
            guard found == nil, let strict = lines[index].wholeMatch(of: /\s*[A-Za-z0-9_-]+\s*=\s*"([^"\\]*)"\s*(?:#.*)?/) else {
                throw AdapterError.invalid(L.unsupported(key))
            }
            found = (index, strict.1.startIndex..<strict.1.endIndex)
        }
        return found
    }

    /// 括号在本行内配对，且没有行尾注释。
    private static func isComplete(_ raw: Substring) -> Bool {
        var depth = 0
        for character in raw {
            if character == "#" { return false }
            if "{[".contains(character) { depth += 1 }
            if "}]".contains(character) { depth -= 1 }
        }
        return depth == 0
    }

    func value(_ key: String) throws -> String? { try find(key).map { String(lines[$0.index][$0.value]) } }

    /// nil 表示移除该键；表因此变空时一并移除表头。
    mutating func set(_ key: String, to value: String?) throws { try set(key, raw: value, isRaw: false) }

    private mutating func set(_ key: String, raw value: String?, isRaw: Bool) throws {
        if let found = try find(key, isRaw: isRaw) {
            if let value { lines[found.index].replaceSubrange(found.value, with: value) } else { remove(at: found.index) }
        } else if let value {
            if header == nil {
                // 文件以换行结尾时最后一项是空串，表头插在它前面。
                let end = lines.last == "" ? lines.count - 1 : lines.count
                insert("[\(path)]", at: end)
                if lines.last != "" { insert("", at: lines.count) }
                header = end
            }
            let indent = lines[header!].prefix(while: \.isWhitespace)
            insert("\(indent)\(key) = " + (isRaw ? value : "\"\(value)\""), at: header! + 1)
        }
        if value == nil, let header, lines[body].allSatisfy({ $0.allSatisfy(\.isWhitespace) }) {
            remove(at: header)
            self.header = nil
        }
    }
}
