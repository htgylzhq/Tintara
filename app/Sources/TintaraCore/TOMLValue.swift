/// 单行的 TOML 值，只用来比较两种写法是不是同一个意思。
indirect enum TOMLValue: Equatable {
    case string(String)
    /// 布尔、数字等不带引号的值。
    case bare(String)
    case array([TOMLValue])
    case table([String: TOMLValue])

    /// 不认识的写法返回 nil。
    init?(_ text: String) {
        var parser = Parser(rest: text[...])
        guard let value = parser.value() else { return nil }
        parser.skipSpace()
        guard parser.rest.isEmpty else { return nil }
        self = value
    }

    func mapStrings(_ transform: (String) -> String) -> TOMLValue {
        switch self {
        case .string(let text): .string(transform(text))
        case .bare: self
        case .array(let items): .array(items.map { $0.mapStrings(transform) })
        case .table(let fields): .table(fields.mapValues { $0.mapStrings(transform) })
        }
    }

    private struct Parser {
        var rest: Substring

        mutating func skipSpace() { rest = rest.drop(while: \.isWhitespace) }

        private mutating func take(_ character: Character) -> Bool {
            skipSpace()
            guard rest.first == character else { return false }
            rest.removeFirst()
            return true
        }

        mutating func value() -> TOMLValue? {
            skipSpace()
            if let text = quoted() { return .string(text) }
            if take("{") {
                var fields: [String: TOMLValue] = [:]
                while !take("}") {
                    if !fields.isEmpty, !take(",") { return nil }
                    if take("}") { break }
                    skipSpace()
                    guard let key = quoted() ?? word(), take("="), let value = value(), fields.updateValue(value, forKey: key) == nil else { return nil }
                }
                return .table(fields)
            }
            if take("[") {
                var items: [TOMLValue] = []
                while !take("]") {
                    if !items.isEmpty, !take(",") { return nil }
                    if take("]") { break }
                    guard let value = value() else { return nil }
                    items.append(value)
                }
                return .array(items)
            }
            return word().map(TOMLValue.bare)
        }

        /// 含转义的字符串不处理。
        private mutating func quoted() -> String? {
            guard let quote = rest.first, quote == "\"" || quote == "\'" else { return nil }
            let body = rest.dropFirst().prefix { $0 != quote }
            guard body.endIndex < rest.endIndex, quote == "\'" || !body.contains("\\") else { return nil }
            rest = rest[rest.index(after: body.endIndex)...]
            return String(body)
        }

        private mutating func word() -> String? {
            let word = rest.prefix { $0.isLetter || $0.isNumber || "_-+.:".contains($0) }
            rest = rest[word.endIndex...]
            return word.isEmpty ? nil : String(word)
        }
    }
}
