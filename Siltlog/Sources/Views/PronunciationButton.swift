import SwiftUI

/// 小喇叭发音按钮：左键播放当前口音（默认美式），右键菜单切换英式 / 美式并立即播放。
struct PronunciationButton: View {
    let text: String

    @AppStorage(PronunciationAccent.defaultsKey) private var accentRaw = PronunciationAccent.american.rawValue
    @ObservedObject private var pronouncer = Pronouncer.shared

    private var accent: PronunciationAccent {
        PronunciationAccent(rawValue: accentRaw) ?? .american
    }

    private var trimmed: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSpeaking: Bool {
        !trimmed.isEmpty && pronouncer.isSpeaking(trimmed, accent: accent)
    }

    var body: some View {
        Button {
            pronouncer.speak(trimmed, accent: accent)
        } label: {
            Image(systemName: isSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2")
                .imageScale(.small)
                .foregroundStyle(isSpeaking ? Color.accentColor : Color.secondary)
        }
        .buttonStyle(.borderless)
        .disabled(trimmed.isEmpty)
        .help("发音：点击播放\(accent.displayName)发音，右键切换英式 / 美式")
        .contextMenu {
            Button("美式发音") {
                accentRaw = PronunciationAccent.american.rawValue
                pronouncer.speak(trimmed, accent: .american)
            }
            Button("英式发音") {
                accentRaw = PronunciationAccent.british.rawValue
                pronouncer.speak(trimmed, accent: .british)
            }
        }
    }
}
