import SwiftUI
import TintaraCore

/// 新版 SDK 的 @State 是宏，只装命令行工具时无法编译，所以选择状态放在模型里。
@MainActor
final class PreviewModel: ObservableObject {
    @Published var selection = ThemeGroup.reading.id
    var group: ThemeGroup { ThemeGroup.all.first { $0.id == selection } ?? .reading }
}

struct PreviewView: View {
    @ObservedObject var model: PreviewModel
    let apply: (ThemeGroup) -> Void

    private var group: ThemeGroup { model.group }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker(L.themes, selection: $model.selection) {
                ForEach(ThemeGroup.all) { Text($0.name).tag($0.id) }
            }
            .pickerStyle(.segmented)
            .frame(width: 360)
            HStack(spacing: 12) {
                Sample(palette: group.light, look: L.light)
                Sample(palette: group.dark, look: L.dark)
            }
            HStack {
                Text(L.previewText).foregroundStyle(.secondary)
                Spacer()
                Button(L.applyPreview) { apply(group) }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 720)
    }
}

private struct Sample: View {
    let palette: Palette
    let look: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(look) · \(palette.name)").font(.headline)
            Text(L.sample).lineSpacing(5)
            Text(L.sampleLink).underline().foregroundStyle(Color(hex: palette.accent))
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: "func greet(name: String) {")
                Text(verbatim: "-   print(\"Hello\")")
                Text(verbatim: "+   print(\"Hello, \\(name)\")").foregroundStyle(Color(hex: palette.accent))
                Text(verbatim: "}")
            }
            .font(.system(size: 13, design: .monospaced))
        }
        .foregroundStyle(Color(hex: palette.ink))
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: palette.surface), in: RoundedRectangle(cornerRadius: 8))
    }
}

extension Color {
    init(hex: String) {
        let value = Int(hex.dropFirst(), radix: 16) ?? 0
        self.init(
            .sRGB, red: Double(value >> 16 & 255) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
    }
}
