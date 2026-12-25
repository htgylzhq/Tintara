import Foundation

/// 受管字段。缺少某个键表示配置里原本没有它。
public typealias Fields = [String: String]

public enum Status: Equatable, Sendable {
    case notManaged
    /// 已写入，但没有画面证据。文字说明下一步。
    case saved(String)
    /// 已生成文件，目标应用尚未加载。
    case generated(String)
    /// 有会话回报已绘制。没有回报的会话不计入。
    case drawn(sessions: Int, note: String)
    case conflict
    /// 上次写入没有完成，现值仍是 Tintara 写入前后的值，可以继续切换或恢复。
    case interrupted
    case failed(String)
}

public protocol Adapter: Sendable {
    var id: String { get }
    var name: String { get }
    func target(for selection: Selection) throws -> Fields
    func read() throws -> Fields
    /// 从 expected 改成 fields 需要的文件改动，按写入顺序。现值已不是 expected 时抛出 changedMeanwhile。只计算，不写入。
    func edits(to fields: Fields, from expected: Fields) throws -> [Edit]
    /// writtenAt 是 Tintara 最近一次真正写入的时间，从未改动过则为 nil。
    func status(writtenAt: Date?) -> Status
    /// 恢复记录的键，默认就是 id。
    var recordKey: String { get }
    /// 后来才开始管理的字段。旧记录里没有它们，读到的现值视为原值。
    var addedKeys: [String] { get }
    /// 现值不是 Tintara 上次写入的样子时，确认可以接管，不行就抛出原因。written 是上次写入的值，首次接入时为 nil。
    func admit(_ current: Fields, written: Fields?) throws
    /// 把旧版本存下的字段换成现在的格式。
    func migrated(_ fields: Fields) -> Fields
    /// 能否写回这组旧值。
    func canReturn(to fields: Fields) -> Bool
}

public extension Adapter {
    var recordKey: String { id }
    var addedKeys: [String] { [] }
    func admit(_: Fields, written _: Fields?) throws {}
    func migrated(_ fields: Fields) -> Fields { fields }
    func canReturn(to _: Fields) -> Bool { true }
    func target(for group: ThemeGroup) throws -> Fields { try target(for: Selection(group)) }
}

public enum AdapterError: Error, Equatable {
    case changedMeanwhile
    case invalid(String)
    case unavailable(String)
}
