import SwiftUI

struct QuickEntryView: View {
    @EnvironmentObject var app: AppState
    let onDone: () -> Void

    @State private var term = ""
    @State private var definition = ""
    @State private var example = ""
    @State private var tagsText = ""
    @State private var lookupTask: Task<Void, Never>?
    @State private var autoFilledDefinition = ""

    private var canSave: Bool {
        !term.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !definition.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "plus.circle.fill")
                    .foregroundStyle(.blue)
                Text("快速录入")
                    .font(.headline)
                Spacer()
                Button {
                    onDone()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless)
            }

            HStack(spacing: 6) {
                TextField("单词（英文）", text: $term)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 16))
                PronunciationButton(text: term)
            }

            TextField("释义（中文）", text: $definition)
                .textFieldStyle(.roundedBorder)

            TextField("例句（可选）", text: $example)
                .textFieldStyle(.roundedBorder)

            TextField("标签（可选，逗号分隔）", text: $tagsText)
                .textFieldStyle(.roundedBorder)

            HStack {
                Text("按 ⌘↵ 保存")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("保存") { save() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
            }
        }
        .padding(16)
        .frame(width: 340)
        .onChange(of: term) { newValue in
            scheduleLookup(for: newValue)
        }
        .onDisappear {
            lookupTask?.cancel()
            Pronouncer.shared.stop()
        }
    }

    private func scheduleLookup(for raw: String) {
        lookupTask?.cancel()
        let word = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        // 清空输入时，若释义是自动带出的则一并清空
        if word.isEmpty {
            if definition == autoFilledDefinition {
                definition = ""
                autoFilledDefinition = ""
            }
            return
        }

        // 仅对英文单词 / 短语查询
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ'- ")
        if word.rangeOfCharacter(from: allowed.inverted) != nil {
            return
        }

        lookupTask = Task { [word] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            if Task.isCancelled { return }
            guard let meaning = await Self.lookupMeaning(for: word) else { return }
            if Task.isCancelled { return }
            await MainActor.run {
                let current = definition.trimmingCharacters(in: .whitespacesAndNewlines)
                // 不覆盖用户自己输入或修改过的释义
                if current.isEmpty || definition == autoFilledDefinition {
                    definition = meaning
                    autoFilledDefinition = meaning
                }
            }
        }
    }

    private static func lookupMeaning(for word: String) async -> String? {
        if let meaning = await lookupYoudao(word), !meaning.isEmpty {
            return meaning
        }
        return await lookupMyMemory(word)
    }

    private static func lookupYoudao(_ word: String) async -> String? {
        var comps = URLComponents(string: "https://dict.youdao.com/suggest")
        comps?.queryItems = [
            URLQueryItem(name: "q", value: word),
            URLQueryItem(name: "num", value: "1"),
            URLQueryItem(name: "doctype", value: "json")
        ]
        guard let url = comps?.url else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 6
        guard let (data, _) = try? await URLSession.shared.data(for: request) else { return nil }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let payload = json["data"] as? [String: Any],
              let entries = payload["entries"] as? [[String: Any]],
              let explain = entries.first?["explain"] as? String else {
            return nil
        }
        return explain.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func lookupMyMemory(_ word: String) async -> String? {
        var comps = URLComponents(string: "https://api.mymemory.translated.net/get")
        comps?.queryItems = [
            URLQueryItem(name: "q", value: word),
            URLQueryItem(name: "langpair", value: "en|zh-CN")
        ]
        guard let url = comps?.url else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 6
        guard let (data, _) = try? await URLSession.shared.data(for: request) else { return nil }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let payload = json["responseData"] as? [String: Any],
              let translated = payload["translatedText"] as? String else {
            return nil
        }
        let text = translated.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    private func save() {
        let tags = tagsText
            .split(whereSeparator: { $0 == "," || $0 == "，" })
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        app.addWord(term: term, definition: definition, example: example, tags: tags)
        onDone()
    }
}
