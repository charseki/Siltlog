import SwiftUI

struct WrongBookView: View {
    @EnvironmentObject var app: AppState

    private var words: [Word] {
        app.wrongBookWords()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("错词本")
                .font(.largeTitle.bold())

            if words.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.seal")
                        .font(.system(size: 40))
                        .foregroundStyle(.green)
                    Text("错词本为空")
                        .font(.title3)
                    Text("答错的词会自动进入这里，答对后自动移出。")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(spacing: 12) {
                    practiceButton("看词选义", "text.book.closed") {
                        AppDelegate.shared?.openPractice(words: words, mode: .choiceWordToMeaning)
                    }
                    practiceButton("看义选词", "character.book.closed") {
                        AppDelegate.shared?.openPractice(words: words, mode: .choiceMeaningToWord)
                    }
                    practiceButton("拼写填空", "pencil.line") {
                        AppDelegate.shared?.openPractice(words: words, mode: .fill)
                    }
                }

                Text("连续答对 \(app.data.settings.wrongBookThreshold) 次将自动移出")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                List(words) { word in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(word.term).font(.headline)
                            Text(word.definition).foregroundStyle(.secondary)
                            if !word.example.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                Text("例句：\(word.example)")
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if !word.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                Text("笔记：\(word.note)")
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer()
                        ProgressView(value: Double(min(word.consecutiveCorrect, app.data.settings.wrongBookThreshold)),
                                     total: Double(max(app.data.settings.wrongBookThreshold, 1)))
                            .frame(width: 120)
                        Text("\(word.consecutiveCorrect)/\(app.data.settings.wrongBookThreshold)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(width: 32)
                        Button("移出") {
                            removeFromWrongBook(word)
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.vertical, 4)
                }
                .listStyle(.inset)
            }
        }
        .padding(24)
    }

    private func practiceButton(_ title: String, _ image: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: image)
        }
        .buttonStyle(.bordered)
    }

    private func removeFromWrongBook(_ word: Word) {
        guard let index = app.data.words.firstIndex(where: { $0.id == word.id }) else { return }
        app.data.words[index].inWrongBook = false
        app.data.words[index].consecutiveCorrect = 0
        app.save()
    }
}
