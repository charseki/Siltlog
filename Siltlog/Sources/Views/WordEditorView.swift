import SwiftUI

struct WordEditorView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss

    let word: Word?

    @State private var term: String
    @State private var definition: String
    @State private var example: String
    @State private var note: String
    @State private var tagsText: String

    init(word: Word?) {
        self.word = word
        _term = State(initialValue: word?.term ?? "")
        _definition = State(initialValue: word?.definition ?? "")
        _example = State(initialValue: word?.example ?? "")
        _note = State(initialValue: word?.note ?? "")
        _tagsText = State(initialValue: word?.tags.joined(separator: ", ") ?? "")
    }

    private var canSave: Bool {
        !term.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !definition.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(word == nil ? "新增词条" : "编辑词条")
                    .font(.title2.bold())
                Spacer()
            }
            .padding(20)

            Divider()

            Form {
                Section("必填") {
                    TextField("单词（英文）", text: $term)
                    TextField("释义（中文）", text: $definition)
                }
                Section("可选") {
                    TextField("例句", text: $example)
                    TextField("笔记", text: $note)
                    TextField("标签（用逗号分隔）", text: $tagsText)
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                if word != nil {
                    Button("删除词条", role: .destructive) {
                        if let word = word {
                            app.deleteWord(id: word.id)
                            dismiss()
                        }
                    }
                }
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("保存") { save() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSave)
            }
            .padding(16)
        }
        .frame(width: 460, height: 420)
    }

    private func save() {
        let tags = tagsText
            .split(whereSeparator: { $0 == "," || $0 == "，" })
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if let word = word {
            app.updateWord(word, term: term, definition: definition, example: example, note: note, tags: tags)
        } else {
            app.addWord(term: term, definition: definition, example: example, note: note, tags: tags)
        }
        dismiss()
    }
}
