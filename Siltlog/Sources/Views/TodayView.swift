import SwiftUI

struct TodayView: View {
    @EnvironmentObject var app: AppState

    private var due: [Word] {
        app.dueWords()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("今日复盘")
                .font(.largeTitle.bold())

            if due.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 44))
                        .foregroundStyle(.green)
                    Text("今天没有待复习的词")
                        .font(.title3)
                    Text("去词库录入新词，或等待到期词条自动出现。")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(spacing: 12) {
                    PracticeCard(
                        title: "看词选义",
                        subtitle: "给英文选中文释义",
                        count: due.count,
                        systemImage: "text.book.closed"
                    ) {
                        AppDelegate.shared?.openPractice(words: due, mode: .choiceWordToMeaning)
                    }
                    PracticeCard(
                        title: "看义选词",
                        subtitle: "给中文选英文单词",
                        count: due.count,
                        systemImage: "character.book.closed"
                    ) {
                        AppDelegate.shared?.openPractice(words: due, mode: .choiceMeaningToWord)
                    }
                    PracticeCard(
                        title: "拼写填空",
                        subtitle: "看释义写出单词",
                        count: due.count,
                        systemImage: "pencil.line"
                    ) {
                        AppDelegate.shared?.openPractice(words: due, mode: .fill)
                    }
                }

                Text("待复习词条（按到期时间排序）")
                    .font(.headline)
                    .padding(.top, 8)

                List(due.prefix(100)) { word in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(word.term).font(.headline)
                            Text(word.definition).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(word.mastery.rawValue)
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(masteryColor(word.mastery).opacity(0.15))
                            .foregroundStyle(masteryColor(word.mastery))
                            .clipShape(Capsule())
                    }
                }
                .listStyle(.inset)
            }
        }
        .padding(24)
    }
}

struct PracticeCard: View {
    let title: String
    let subtitle: String
    let count: Int
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
                Text("\(count) 个词")
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.accentColor.opacity(0.15))
                    .foregroundStyle(Color.accentColor)
                    .clipShape(Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.2)))
        }
        .buttonStyle(.plain)
    }
}

func masteryColor(_ mastery: Mastery) -> Color {
    switch mastery {
    case .new: return .blue
    case .learning: return .orange
    case .mastered: return .green
    }
}
