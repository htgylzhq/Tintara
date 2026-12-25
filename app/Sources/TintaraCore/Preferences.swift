import Foundation

/// 用户偏好，存放在数据目录里，隔离实例不会影响正式实例。
public struct Preferences: Codable, Equatable, Sendable {
    /// nil 表示还没有做过首次设置，此时不写任何应用。
    public var enabledApps: [String]?

    private static let file = "state/preferences.json"

    public init(enabledApps: [String]? = nil) { self.enabledApps = enabledApps }

    public static func load(from sandbox: Sandbox) throws -> Preferences {
        try sandbox.read(file).map { try JSONDecoder().decode(Preferences.self, from: $0) } ?? Preferences()
    }

    public func save(to sandbox: Sandbox) throws { try sandbox.write(JSONEncoder().encode(self), to: Self.file) }
}
