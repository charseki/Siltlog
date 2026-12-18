import SwiftUI

struct StatsView: View {
    @EnvironmentObject var app: AppState
    @State private var range = 7

    private var stats: [DayStat] {
        app.dayStats(days: range)
    }

    private var last7Practiced: Int {
        app.dayStats(days: 7).reduce(0) { $0 + $1.practiced }
    }

    private var last7Correct: Int {
        app.dayStats(days: 7).reduce(0) { $0 + $1.correct }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text("学习统计")
                        .font(.largeTitle.bold())
                    Spacer()
                    Picker("", selection: $range) {
                        Text("近 7 天").tag(7)
                        Text("近 30 天").tag(30)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 180)
                }

                HStack(spacing: 12) {
                    StatCard(title: "词条总数", value: "\(app.totalWords)", systemImage: "books.vertical", color: .blue)
                    StatCard(title: "已掌握", value: "\(count(mastery: .mastered))", systemImage: "checkmark.seal", color: .green)
                    StatCard(title: "学习中", value: "\(count(mastery: .learning))", systemImage: "hourglass", color: .orange)
                    StatCard(title: "错词本", value: "\(app.wrongBookWords().count)", systemImage: "exclamationmark.triangle", color: .red)
                }

                HStack(spacing: 12) {
                    StatCard(
                        title: "近 7 天做题",
                        value: "\(last7Practiced)",
                        systemImage: "pencil.and.outline",
                        color: .purple
                    )
                    StatCard(
                        title: "近 7 天正确率",
                        value: last7Practiced == 0 ? "—" : "\(last7Correct * 100 / last7Practiced)%",
                        systemImage: "target",
                        color: .teal
                    )
                    StatCard(
                        title: "今日已复习",
                        value: "\(todayPracticed)",
                        systemImage: "calendar",
                        color: .pink
                    )
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("做题趋势（\(range) 天）")
                        .font(.headline)
                    TrendChart(stats: stats)
                        .frame(height: 220)
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.2)))
            }
            .padding(24)
        }
    }

    private func count(mastery: Mastery) -> Int {
        app.data.words.filter { !$0.archived && $0.mastery == mastery }.count
    }

    private var todayPracticed: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let next = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        return app.data.records.filter { $0.date >= today && $0.date < next }.count
    }
}

private struct StatCard: View {
    let title: String
    let value: String
    let systemImage: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(color)
                .frame(width: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.title2.bold())
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.2)))
    }
}

private struct TrendChart: View {
    let stats: [DayStat]

    private var maxPracticed: Int {
        max(stats.map { $0.practiced }.max() ?? 0, 1)
    }

    var body: some View {
        GeometryReader { geo in
            let plotWidth = geo.size.width - 36
            let plotHeight = geo.size.height - 24
            let step = stats.isEmpty ? 0 : plotWidth / CGFloat(stats.count)

            ZStack(alignment: .topLeading) {
                // 网格线
                ForEach(0..<4, id: \.self) { i in
                    let y = plotHeight * CGFloat(i) / 3
                    Path { path in
                        path.move(to: CGPoint(x: 36, y: y))
                        path.addLine(to: CGPoint(x: geo.size.width, y: y))
                    }
                    .stroke(Color.gray.opacity(0.15), lineWidth: 1)
                }

                // 柱状图
                ForEach(stats.indices, id: \.self) { i in
                    let height = plotHeight * CGFloat(stats[i].practiced) / CGFloat(maxPracticed)
                    let x = 36 + step * CGFloat(i) + step * 0.18
                    let width = max(step * 0.64, 4)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(stats[i].practiced == 0 ? Color.gray.opacity(0.15) : Color.accentColor.opacity(0.75))
                        .frame(width: width, height: max(height, 2))
                        .offset(x: x, y: plotHeight - max(height, 2))
                }

                // 正确率折线
                Path { path in
                    for i in stats.indices {
                        let x = 36 + step * CGFloat(i) + step / 2
                        let y = plotHeight - plotHeight * CGFloat(stats[i].accuracy)
                        if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                        else { path.addLine(to: CGPoint(x: x, y: y)) }
                    }
                }
                .stroke(Color.green, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

                // 正确率端点
                ForEach(stats.indices, id: \.self) { i in
                    let x = 36 + step * CGFloat(i) + step / 2
                    let y = plotHeight - plotHeight * CGFloat(stats[i].accuracy)
                    Circle()
                        .fill(.green)
                        .frame(width: 4, height: 4)
                        .offset(x: x - 2, y: y - 2)
                }
            }
            .overlay(alignment: .bottomLeading) {
                HStack(spacing: 8) {
                    legendDot(.accentColor, "做题数")
                    legendDot(.green, "正确率")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .offset(y: 2)
            }
        }
    }

    private func legendDot(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text)
        }
    }
}
