import Foundation

/// 每个应用独立记录首次接入前的值和上次写入的值。
struct Record: Codable, Equatable {
    static let following = "system"

    var baseline: Fields
    /// 本次写入前的值，只用来识别中断的写入。
    var previous: Fields?
    var written: Fields
    var group: String?
    /// 0.4 可以把应用固定为 light 或 dark，现在只写 system。更旧的记录没有这一项。
    var appearance: String?
    var isPending = false
    var writtenAt: Date?

    var theme: ThemeGroup? { choice?.theme }
    var choice: Choice? { group.map { Choice(group: $0, appearance: appearance ?? Self.following) } }

    /// 现值是否仍由 Tintara 掌握。写入中断时，每个字段都应是写入前或写入后的值。
    func owns(_ current: Fields) -> Bool {
        if current == written { return true }
        guard isPending, let previous else { return false }
        return Set(current.keys).union(previous.keys).union(written.keys)
            .allSatisfy { current[$0] == previous[$0] || current[$0] == written[$0] }
    }
}

/// 存进记录的主题选择。
struct Choice: Codable, Equatable {
    var group: String
    /// 含义同 Record.appearance。
    var appearance = Record.following

    var theme: ThemeGroup? { ThemeGroup.all.first { $0.id == group } }
}

/// 一次切换之前各应用的值，按 recordKey 存放。
struct Change: Codable, Equatable {
    var before: [String: Fields] = [:]
    /// 那次切换之前的选择。旧记录没有这一项。
    var selection: Choice?
    /// 那次切换之前各应用自己的选择，按 recordKey 存放。各应用的主题可以不同。0.4 的记录没有这一项。
    var choices: [String: Choice]?
    /// 撤销失败过一次，再失败就放弃，以免挡住更早的记录。
    var isRetry = false
}

struct Journal: Codable, Equatable {
    var records: [String: Record] = [:]
    var history: [Change]? = []
    /// 最近一次成功的选择。旧记录没有这一项。
    var selection: Choice?
    /// 旧格式：最近一次切换涉及的应用。
    var lastChange: [String]?
}

public enum Outcome: Equatable, Sendable {
    case written, unchanged, conflict, nothing
    case failed(String)
}

public final class Engine {
    public let adapters: [any Adapter]
    private let sandbox: Sandbox
    private var journal: Journal
    private static let file = "state/journal.json"
    private static let historyLimit = 10

    public init(sandbox: Sandbox, adapters: [any Adapter]) throws {
        self.sandbox = sandbox
        self.adapters = adapters
        journal = try sandbox.read(Self.file).map { try JSONDecoder().decode(Journal.self, from: $0) } ?? Journal()
        upgrade()
    }

    /// 旧记录补上后来新增的字段，并把单级撤销转成历史。读不到现值时保持原样，下次启动再试。
    private func upgrade() {
        for adapter in adapters {
            let key = adapter.recordKey
            if var record = journal.records[key] {
                record.baseline = adapter.migrated(record.baseline)
                record.previous = record.previous.map(adapter.migrated)
                record.written = adapter.migrated(record.written)
                journal.records[key] = record
            }
            journal.history = journal.history?.map { change in
                var change = change
                change.before[key] = change.before[key].map(adapter.migrated)
                return change
            }
        }
        for adapter in adapters {
            guard var record = journal.records[adapter.recordKey], record.appearance == nil, let now = try? adapter.read() else { continue }
            for key in adapter.addedKeys where record.written[key] == nil {
                record.baseline[key] = now[key]
                record.written[key] = now[key]
                record.previous?[key] = now[key]
            }
            record.appearance = Record.following
            journal.records[adapter.recordKey] = record
        }
        defer { fillChoices() }
        guard journal.history == nil else { return }
        var change = Change()
        for adapter in adapters where journal.lastChange?.contains(adapter.id) == true {
            guard let record = journal.records[adapter.recordKey], !record.isPending, let previous = record.previous else { continue }
            if adapter.canReturn(to: previous) { change.before[adapter.recordKey] = previous }
        }
        journal.history = change.before.isEmpty ? [] : [change]
        journal.lastChange = nil
    }

    /// 0.4 的历史只有全局选择。应用在某次切换前的选择，就是上一次涉及它的切换所选的，也就是再下一次切换之前的全局选择。
    private func fillChoices() {
        let old = history
        history = old.enumerated().map { index, change in
            guard change.choices == nil else { return change }
            var change = change
            change.choices = [:]
            // 与原值相同说明那时还没有接入。
            for (key, before) in change.before where before != journal.records[key]?.baseline {
                let last = old[..<index].lastIndex { $0.before[key] != nil }
                change.choices?[key] = old[last.map { $0 + 1 } ?? index].selection
            }
            return change
        }
    }

    private var history: [Change] {
        get { journal.history ?? [] }
        set { journal.history = Array(newValue.suffix(Self.historyLimit)) }
    }

    /// 还能撤销的次数。
    public var undoCount: Int { history.count }
    /// 已有接入记录的应用。
    public var managed: Set<String> { Set(adapters.filter { journal.records[$0.recordKey] != nil }.map(\.id)) }
    public var canRestore: Bool { adapters.contains { journal.records[$0.recordKey] != nil } }

    /// 最近一次成功切换到的主题，与应用顺序无关。已没有应用使用它时，取其余应用中最近写入的。
    public var current: ThemeGroup? {
        let used = adapters.compactMap { journal.records[$0.recordKey] }
            .sorted { ($0.writtenAt ?? .distantPast) > ($1.writtenAt ?? .distantPast) }
            .compactMap(\.theme)
        return journal.selection?.theme.flatMap { used.contains($0) ? $0 : nil } ?? used.first
    }

    /// 旧版固定了明暗、还没有改为跟随系统的应用。撤销到旧版的切换时也会重新出现。
    public var pinned: [String: Appearance] {
        adapters.reduce(into: [:]) { $0[$1.id] = journal.records[$1.recordKey]?.appearance.flatMap(Appearance.init) }
    }

    public func status(of adapter: any Adapter) -> Status {
        guard let record = journal.records[adapter.recordKey] else { return .notManaged }
        do {
            let current = try adapter.read()
            if current == record.written { return adapter.status(writtenAt: record.writtenAt) }
            return record.owns(current) ? .interrupted : .conflict
        } catch {
            return .failed(Self.describe(error))
        }
    }

    /// force 只用于用户明确选择「重新同步」时。
    public func apply(_ group: ThemeGroup, to ids: Set<String>, force: Bool = false) -> [String: Outcome] {
        switchThemes(ids, selection: Choice(group: group.id), force: force) { _ in group }
    }

    /// 让旧版固定过明暗的应用改为跟随 macOS，各自的主题不变。
    public func follow(_ ids: Set<String>) -> [String: Outcome] {
        let ids = ids.intersection(pinned.keys)
        guard !ids.isEmpty else { return [:] }
        return switchThemes(ids, selection: journal.selection.map { Choice(group: $0.group) }) { journal.records[$0.recordKey]?.theme }
    }

    private func switchThemes(
        _ ids: Set<String>, selection: Choice?, force: Bool = false, theme: (any Adapter) -> ThemeGroup?
    ) -> [String: Outcome] {
        var change = Change(selection: journal.selection, choices: [:])
        return run(ids) { adapter in
            guard let group = theme(adapter) else { return .nothing }
            let current = try adapter.read()
            let record = journal.records[adapter.recordKey]
            let isOwned = record?.owns(current) ?? false
            if record != nil, !isOwned, !force { return .conflict }
            if !isOwned { try adapter.admit(current, written: record?.written) }
            let outcome = try commit(Choice(group: group.id), try adapter.target(for: group), baseline: record?.baseline ?? current, from: current, adapter)
            // 中断后的现值可能只写了一半，撤销应回到那次写入之前。
            let interrupted = record.flatMap { $0.isPending && $0.owns(current) ? $0.previous : nil }
            let before = interrupted ?? current
            if outcome == .written, adapter.canReturn(to: before) {
                if !change.before.isEmpty { history.removeLast() }
                change.before[adapter.recordKey] = before
                // 中断的那次还没有改动全局选择。
                change.choices?[adapter.recordKey] = interrupted == nil ? record?.choice : change.selection
                history.append(change)
            }
            journal.selection = selection
            return outcome
        }
    }

    public func undo() -> [String: Outcome] {
        guard let change = history.popLast() else { return [:] }
        let involved = adapters.filter { change.before[$0.recordKey] != nil }
        let results = run(Set(involved.map(\.id))) { adapter in
            guard let record = journal.records[adapter.recordKey], let before = change.before[adapter.recordKey] else { return .nothing }
            let current = try adapter.read()
            guard record.owns(current) else { return .conflict }
            // 旧版写的值和现在不同，对不上时沿用当时记下的选择。
            let match = try ThemeGroup.all.first { try adapter.target(for: $0) == before }.map { Choice(group: $0.id) }
            let outcome = try commit(match ?? change.choices?[adapter.recordKey], before, baseline: record.baseline, from: current, adapter)
            journal.selection = change.selection
            return outcome
        }
        let failed = involved.filter { if case .failed = results[$0.id] { true } else { false } }.map(\.recordKey)
        if !failed.isEmpty, !change.isRetry {
            history.append(Change(before: change.before.filter { failed.contains($0.key) }, selection: change.selection, choices: change.choices, isRetry: true))
            try? save()
        }
        return results
    }

    /// 恢复首次接入前的值，成功后停止管理该应用。
    public func restore(_ ids: Set<String>) -> [String: Outcome] {
        run(ids) { adapter in
            guard let record = journal.records[adapter.recordKey] else { return .nothing }
            let current = try adapter.read()
            guard record.owns(current) else { return .conflict }
            let outcome = try commit(nil, record.baseline, baseline: record.baseline, from: current, adapter)
            journal.records[adapter.recordKey] = nil
            history = history.compactMap { change in
                var change = change
                change.before[adapter.recordKey] = nil
                return change.before.isEmpty ? nil : change
            }
            return outcome
        }
    }

    private func commit(
        _ choice: Choice?, _ target: Fields, baseline: Fields, from current: Fields, _ adapter: any Adapter
    ) throws -> Outcome {
        let old = journal.records[adapter.recordKey]
        var next = Record(
            baseline: baseline, written: target, group: choice?.group, appearance: choice?.appearance ?? Record.following)
        guard current != target else {
            next.writtenAt = old?.writtenAt
            journal.records[adapter.recordKey] = next
            return .unchanged
        }
        // 先记账再写入，中途崩溃也能找回原值。
        next.previous = current
        next.isPending = true
        next.writtenAt = Date()
        journal.records[adapter.recordKey] = next
        try save()
        do {
            try adapter.edits(to: target, from: current).commit {
                guard try adapter.read() == target else { throw AdapterError.invalid(L.readBackDiffers) }
            }
        } catch let error as Unreverted {
            // 保留记录，以便之后恢复原值。
            throw error.cause
        } catch {
            journal.records[adapter.recordKey] = old
            throw error
        }
        next.isPending = false
        next.writtenAt = Date()
        journal.records[adapter.recordKey] = next
        return .written
    }

    private func run(_ ids: Set<String>, _ body: (any Adapter) throws -> Outcome) -> [String: Outcome] {
        var results: [String: Outcome] = [:]
        for adapter in adapters where ids.contains(adapter.id) {
            do { results[adapter.id] = try body(adapter) } catch AdapterError.changedMeanwhile {
                results[adapter.id] = .conflict
            } catch { results[adapter.id] = .failed(Self.describe(error)) }
        }
        let changed = results.filter { $0.value == .written }.map(\.key).sorted()
        do { try save() } catch {
            for id in changed { results[id] = .failed(L.recordNotSaved(Self.describe(error))) }
        }
        return results
    }

    private func save() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try sandbox.write(encoder.encode(journal), to: Self.file)
    }

    static func describe(_ error: Error) -> String {
        switch error {
        case AdapterError.invalid(let text), AdapterError.unavailable(let text): text
        default: error.localizedDescription
        }
    }
}
