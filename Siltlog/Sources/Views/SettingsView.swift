import SwiftUI
import AppKit
import Carbon.HIToolbox

struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @AppStorage(PronunciationAccent.defaultsKey) private var accentRaw = PronunciationAccent.american.rawValue

    @State private var draftHotkeys = HotkeyConfig()
    @State private var draftInitialized = false
    @State private var recordingAction: HotkeyAction?
    @State private var keyMonitor: Any?
    @State private var hotkeyMessage: String?
    @State private var hotkeyMessageIsError = false

    private var settingsBinding: Binding<Settings> {
        Binding(
            get: { app.data.settings },
            set: { newValue in
                app.data.settings = newValue
                app.save()
                AppDelegate.shared?.syncHotkey()
                app.ensureDailyPick()
            }
        )
    }

    private var hotkeysChanged: Bool {
        draftHotkeys != app.data.settings.hotkeys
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

                    ForEach(HotkeyAction.allCases) { action in
                        HStack {
                            Text(action.title)
                            Spacer()
                            Button {
                                toggleRecording(action)
                            } label: {
                                Text(recordingAction == action
                                     ? "请按下新快捷键…"
                                     : draftHotkeys[action].displayString)
                                    .font(.system(.body, design: .monospaced))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(
                                        RoundedRectangle(cornerRadius: 5)
                                            .fill(recordingAction == action
                                                  ? Color.accentColor.opacity(0.2)
                                                  : Color.gray.opacity(0.15))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 5)
                                            .stroke(recordingAction == action ? Color.accentColor : Color.clear)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack {
                        if let hotkeyMessage {
                            Text(hotkeyMessage)
                                .font(.caption)
                                .foregroundStyle(hotkeyMessageIsError ? Color.red : Color.green)
                        }
                        Spacer()
                        Button("保存快捷键") {
                            saveHotkeys()
                        }
                        .disabled(!hotkeysChanged || recordingAction != nil)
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
        .onAppear {
            if !draftInitialized {
                draftHotkeys = app.data.settings.hotkeys
                draftInitialized = true
            }
            installKeyMonitor()
        }
        .onDisappear {
            removeKeyMonitor()
        }
    }

    // MARK: - 快捷键录制

    private func toggleRecording(_ action: HotkeyAction) {
        if recordingAction == action {
            recordingAction = nil
            AppDelegate.shared?.setHotkeysSuspended(false)
        } else {
            recordingAction = action
            hotkeyMessage = nil
            AppDelegate.shared?.setHotkeysSuspended(true)
        }
    }

    private func stopRecording() {
        recordingAction = nil
        AppDelegate.shared?.setHotkeysSuspended(false)
    }

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard let action = recordingAction else { return event }

            // 单独按 Esc 取消录制
            if event.keyCode == UInt16(kVK_Escape),
               event.modifierFlags.intersection([.command, .option, .control]).isEmpty {
                stopRecording()
                return nil
            }

            let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
            guard flags.contains(.command) || flags.contains(.option) || flags.contains(.control) else {
                hotkeyMessage = "快捷键需包含 ⌘ / ⌥ / ⌃"
                hotkeyMessageIsError = true
                return nil
            }

            draftHotkeys[action] = HotkeyBinding(
                keyCode: UInt32(event.keyCode),
                modifiers: HotkeyBinding.carbonModifiers(from: flags)
            )
            stopRecording()
            hotkeyMessage = nil
            hotkeyMessageIsError = false
            return nil
        }
    }

    private func removeKeyMonitor() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
        if recordingAction != nil {
            stopRecording()
        }
    }

    // MARK: - 保存快捷键

    private func saveHotkeys() {
        let conflicts = draftHotkeys.conflicts()
        if let first = conflicts.first {
            hotkeyMessage = "「\(first.0.title)」与「\(first.1.title)」快捷键冲突"
            hotkeyMessageIsError = true
            return
        }
        let missing = HotkeyAction.allCases.filter { !draftHotkeys[$0].hasRequiredModifier }
        if let first = missing.first {
            hotkeyMessage = "「\(first.title)」快捷键需包含 ⌘ / ⌥ / ⌃"
            hotkeyMessageIsError = true
            return
        }

        app.data.settings.hotkeys = draftHotkeys
        app.save()
        AppDelegate.shared?.syncHotkey()

        let failures = AppDelegate.shared?.hotkeyFailures ?? []
        if failures.isEmpty {
            hotkeyMessage = "已保存"
            hotkeyMessageIsError = false
        } else {
            let names = failures.map { $0.title }.joined(separator: "、")
            hotkeyMessage = "已保存，但 \(names) 注册失败（可能被系统或其他应用占用）"
            hotkeyMessageIsError = true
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
