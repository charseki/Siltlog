import Foundation
import AVFoundation

// MARK: - 口音

enum PronunciationAccent: String, CaseIterable, Identifiable {
    case american
    case british

    static let defaultsKey = "pronunciationAccent"

    var id: String { rawValue }

    var displayName: String {
        self == .british ? "英式" : "美式"
    }

    var languageCode: String {
        self == .british ? "en-GB" : "en-US"
    }

    /// 有道词典发音接口：type=1 为英式，type=2 为美式。
    var youdaoType: Int {
        self == .british ? 1 : 2
    }

    static var preferred: PronunciationAccent {
        PronunciationAccent(rawValue: UserDefaults.standard.string(forKey: defaultsKey) ?? "") ?? .american
    }
}

// MARK: - 发音播放器

/// 单词发音：优先使用在线词典的真人英 / 美音并在本地缓存，联网失败时退回系统语音合成，保证离线可用。
final class Pronouncer: NSObject, ObservableObject {
    static let shared = Pronouncer()

    /// 当前正在播放的 "口音|单词" 键，用于播放按钮高亮。
    @Published private(set) var speakingKey: String?

    private var player: AVAudioPlayer?
    private let synthesizer = AVSpeechSynthesizer()
    private var currentUtterance: AVSpeechUtterance?
    private var currentToken = UUID()
    private let cacheDirectory: URL
    private let session: URLSession

    private override init() {
        let fm = FileManager.default
        let caches = fm.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? fm.temporaryDirectory
        cacheDirectory = caches.appendingPathComponent("Siltlog/Pronunciation", isDirectory: true)
        try? fm.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 6
        config.timeoutIntervalForResource = 10
        session = URLSession(configuration: config)

        super.init()
        synthesizer.delegate = self
    }

    // MARK: - 播放控制

    static func key(for text: String, accent: PronunciationAccent) -> String {
        "\(accent.rawValue)|\(text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())"
    }

    func isSpeaking(_ text: String, accent: PronunciationAccent) -> Bool {
        speakingKey == Self.key(for: text, accent: accent)
    }

    func speak(_ rawText: String, accent: PronunciationAccent) {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        let token = UUID()
        currentToken = token
        let key = Self.key(for: text, accent: accent)
        stopPlayback()
        speakingKey = key

        let cached = cacheFile(for: text, accent: accent)
        if let data = try? Data(contentsOf: cached), Self.looksLikeAudio(data) {
            play(data: data, text: text, accent: accent, key: key, token: token)
            return
        }

        let session = self.session
        Task.detached(priority: .userInitiated) {
            let data = await Self.fetchAudio(session: session, text: text, accent: accent)
            if let data {
                try? data.write(to: cached, options: .atomic)
            }
            await MainActor.run { [weak self] in
                guard let self, self.currentToken == token else { return }
                if let data {
                    self.play(data: data, text: text, accent: accent, key: key, token: token)
                } else {
                    self.synthesize(text: text, accent: accent, key: key)
                }
            }
        }
    }

    func stop() {
        currentToken = UUID()
        stopPlayback()
        speakingKey = nil
    }

    private func stopPlayback() {
        player?.stop()
        player = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        currentUtterance = nil
    }

    // MARK: - 真人发音

    private func play(data: Data, text: String, accent: PronunciationAccent, key: String, token: UUID) {
        do {
            let player = try AVAudioPlayer(data: data)
            player.delegate = self
            player.prepareToPlay()
            self.player = player
            if !player.play() {
                self.player = nil
                synthesize(text: text, accent: accent, key: key)
            }
        } catch {
            synthesize(text: text, accent: accent, key: key)
        }
    }

    private static func fetchAudio(session: URLSession, text: String, accent: PronunciationAccent) async -> Data? {
        var components = URLComponents(string: "https://dict.youdao.com/dictvoice")
        components?.queryItems = [
            URLQueryItem(name: "audio", value: text),
            URLQueryItem(name: "type", value: String(accent.youdaoType))
        ]
        guard let url = components?.url else { return nil }
        guard let (data, response) = try? await session.data(from: url) else { return nil }
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
        return looksLikeAudio(data) ? data : nil
    }

    private static func looksLikeAudio(_ data: Data) -> Bool {
        guard data.count > 256 else { return false }
        if data.prefix(3) == Data([0x49, 0x44, 0x33]) { return true } // "ID3"
        return data.first == 0xFF
    }

    private func cacheFile(for text: String, accent: PronunciationAccent) -> URL {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let slug = String(normalized.unicodeScalars.map { scalar in
            CharacterSet.alphanumerics.contains(scalar) ? String(scalar) : "_"
        }.joined().prefix(48))
        var hash: UInt64 = 5381
        for byte in normalized.utf8 {
            hash = (hash &* 33) &+ UInt64(byte)
        }
        return cacheDirectory.appendingPathComponent("\(accent.rawValue)_\(String(hash, radix: 16))_\(slug).mp3")
    }

    // MARK: - 离线语音合成兜底

    private func synthesize(text: String, accent: PronunciationAccent, key: String) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: accent.languageCode)
            ?? AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = 0.45
        currentUtterance = utterance
        speakingKey = key
        synthesizer.stopSpeaking(at: .immediate)
        synthesizer.speak(utterance)
    }
}

// MARK: - 播放回调

extension Pronouncer: AVAudioPlayerDelegate {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.player === player else { return }
            self.player = nil
            self.speakingKey = nil
        }
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.player === player else { return }
            self.player = nil
            self.speakingKey = nil
        }
    }
}

extension Pronouncer: AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.currentUtterance === utterance else { return }
            self.currentUtterance = nil
            self.speakingKey = nil
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.currentUtterance === utterance else { return }
            self.currentUtterance = nil
            self.speakingKey = nil
        }
    }
}
