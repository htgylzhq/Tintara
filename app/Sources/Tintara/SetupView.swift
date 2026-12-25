import SwiftUI
import TintaraCore

@MainActor
final class SetupModel: ObservableObject {
    struct Row: Identifiable {
        let info: AppInfo
        let version, obstacle: String?
        var id: String { info.id }
    }

    let rows: [Row]
    /// 首次设置时为 nil。
    let connected: Set<String>?
    @Published var chosen: Set<String>
    /// 提交后各应用的结果。
    @Published var results: [String: String] = [:]

    init(rows: [Row], connected: Set<String>?) {
        self.rows = rows
        self.connected = connected
        chosen = connected ?? Set(rows.filter { $0.obstacle == nil }.map(\.id))
    }

    static func detect(connected: Set<String>?) -> SetupModel {
        SetupModel(rows: AppInfo.all.map { Row(info: $0, version: $0.version(), obstacle: $0.obstacle()) }, connected: connected)
    }
}

struct SetupView: View {
    @ObservedObject var model: SetupModel
    let submit: (Set<String>) -> Void
    let close: () -> Void

    private var isFirst: Bool { model.connected == nil }
    private var isDone: Bool { !model.results.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(isDone ? L.doneTitle : isFirst ? L.setupTitle : L.manageTitle).font(.title2.bold())
            Text(isDone ? L.doneText : isFirst
                ? L.setupText
                : L.manageText)
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            ForEach(model.rows) { row in
                if !isDone {
                    line(row)
                } else if let result = model.results[row.id] {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.info.name).font(.headline)
                        Text(result).font(.callout)
                    }
                }
            }
            HStack {
                Spacer()
                if !isDone {
                    Button(isFirst ? L.later : L.cancel, action: close).keyboardShortcut(.cancelAction)
                    Button(isFirst ? L.connect : L.save) { submit(model.chosen) }
                        .keyboardShortcut(.defaultAction).disabled(isFirst && model.chosen.isEmpty)
                } else {
                    Button(L.done, action: close).keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(20).frame(width: 520)
    }

    private func line(_ row: SetupModel.Row) -> some View {
        Toggle(isOn: Binding(
            get: { model.chosen.contains(row.id) },
            set: { if $0 { model.chosen.insert(row.id) } else { model.chosen.remove(row.id) } }
        )) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(row.info.name).font(.headline)
                    Text(row.obstacle ?? row.version ?? "").font(.caption).foregroundStyle(.secondary)
                }
                Text(L.changes(row.info.changes)).font(.callout).foregroundStyle(.secondary)
                Text(row.info.effect).font(.callout).foregroundStyle(.secondary)
            }
            // 放不下时换行，不截断。
            .fixedSize(horizontal: false, vertical: true)
        }
        .toggleStyle(.checkbox)
        // 已接入的应用即使被卸载，也要能取消。
        .disabled(row.obstacle != nil && !model.chosen.contains(row.id))
    }
}
