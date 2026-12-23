import SwiftUI

struct TodayView: View {
    @EnvironmentObject var app: AppState

    private var daily: [Word] {
        app.dailyWords()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("每日复盘")
                .font(.largeTitle.bold())

            if daily.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 44))
                        .foregroundStyle(.green)
                    Text("词库里还没有可复盘的词")
                        .font(.title3)
                    Text("去词库录入新词后再来复盘。")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(spacing: 12) {
                    PracticeCard(
                        title: "看词选义",
                        subtitle: "给英文选中文释义",
                        count: daily.count,
                        systemImage: "text.book.closed"
                    ) {
                        AppDelegate.shared?.openPractice(words: daily, mode: .choiceWordToMeaning)
                    }
                    PracticeCard(
                        title: "看义选词",
                        subtitle: "给中文选英文单词",
                        count: daily.count,
                        systemImage: "character.book.closed"
                    ) {
                        AppDelegate.shared?.openPractice(words: daily, mode: .choiceMeaningToWord)
                    }
                    PracticeCard(
                        title: "拼写填空",
                        subtitle: "看释义写出单词",
                        count: daily.count,
                        systemImage: "pencil.line"
                    ) {
                        AppDelegate.shared?.openPractice(words: daily, mode: .fill)
                    }
                }

                Text("今日词条（错词优先，避开昨日）")
                    .font(.headline)
                    .padding(.top, 8)

                List(daily) { word in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(word.term).font(.headline)
                            Text(word.definition).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if word.inWrongBook || word.wrongCount > 0 {
                            Text("错 \(word.wrongCount)")
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.red.opacity(0.12))
                                .foregroundStyle(Color.red)
                                .clipShape(Capsule())
                        }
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
        .onAppear {
            app.ensureDailyPick()
        }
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
