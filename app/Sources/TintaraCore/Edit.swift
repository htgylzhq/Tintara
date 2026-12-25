import Foundation

/// 对一份文件的改动。只有真正写成功、而且整份内容至今没变的文件才算我们写的，不从字段的值推断。
public struct Edit {
    let file: ConfigFile
    let old: String?
    let new: String?
    /// 写完后等应用载入的时间。
    var settle: TimeInterval = 0
}

/// 写到一半失败，又没能全部撤回。
struct Unreverted: Error {
    let cause: any Error
}

extension [Edit] {
    /// 依次写入，再用 check 核对。失败时撤回已写入的文件，抛出原来的错误；撤回不了则抛出 Unreverted。
    func commit(check: () throws -> Void = {}) throws {
        var done: [Edit] = []
        do {
            for edit in self {
                try edit.file.replace(edit.old, with: edit.new)
                done.append(edit)
                if edit.settle > 0 { Thread.sleep(forTimeInterval: edit.settle) }
            }
            try check()
        } catch {
            // 别人在我们写完之后改过的不碰。
            for edit in done.reversed() where edit.mayRemain { try? edit.file.replace(edit.new, with: edit.old) }
            if done.contains(where: \.mayRemain) { throw Unreverted(cause: error) }
            throw error
        }
    }
}

private extension Edit {
    /// 文件里仍是我们写的内容。读不了时无从确认，也当作还在。
    var mayRemain: Bool {
        guard old != new else { return false }
        do { return try file.text() == new } catch { return true }
    }
}
