import SwiftUI
import AppKit

struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @AppStorage(PronunciationAccent.defaultsKey) private var accentRaw = PronunciationAccent.american.rawValue

    private var settingsBinding: Binding<Settings> {
        Binding(
            get: { app.data.settings },
            set: { newValue in
                app.data.settings = newValue
                app.save()
                AppDelegate.shared?.syncHotkey()
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("设置")
                    .font(.largeTitle.bold())

                settingsCard("练习") {
                    Picker("选择题默认题量", selection: settingsBinding.questionCount) {
                        Text("5 题").tag(5)
                        Text("10 题").tag(10)
                        Text("20 题").tag(20)
                        Text("50 题").tag(50)
                        Text("全部").tag(0)
                    }

                    Stepper(value: settingsBinding.wrongBookThreshold, in: 1...10) {
                        Text("连续答对 \(app.data.settings.wrongBookThreshold) 次移出错词本")
                    }

                    Picker("填空题提示方式", selection: settingsBinding.fillHintMode) {
                        ForEach(FillHintMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                }

                settingsCard("快捷键") {
                    Toggle("启用全局快捷键", isOn: settingsBinding.hotkeyEnabled)
                    HStack {
                        Text("快速录入")
                        Spacer()
                        Text("⌘⇧L")
                            .font(.system(.body, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.gray.opacity(0.15))
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                    }
                }

                settingsCard("发音") {
                    Picker("默认发音", selection: $accentRaw) {
                        Text("美式").tag(PronunciationAccent.american.rawValue)
                        Text("英式").tag(PronunciationAccent.british.rawValue)
                    }
                    .pickerStyle(.segmented)
                }

                settingsCard("数据") {
                    HStack {
                        Text("存储位置")
                        Spacer()
                        Text(app.storeURL.path)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([app.storeURL])
                        } label: {
                            Image(systemName: "folder")
                        }
                        .help("在访达中显示")
                    }
                    Text("所有数据仅保存在本机，完全离线，不会上传。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(24)
        }
    }

    private func settingsCard(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.headline)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.2)))
    }
}
