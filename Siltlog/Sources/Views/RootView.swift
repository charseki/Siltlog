import SwiftUI

struct RootView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 180)
            Divider()
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 880, minHeight: 560)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Siltlog")
                .font(.headline)
                .padding(.horizontal, 14)
                .padding(.top, 16)
                .padding(.bottom, 8)

            Text("沉淀你的词汇")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
                .padding(.bottom, 12)

            ForEach(RootSection.allCases) { section in
                Button {
                    app.selectedSection = section
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: section.systemImage)
                            .frame(width: 18)
                        Text(section.rawValue)
                        Spacer()
                    }
                    .padding(.vertical, 7)
                    .padding(.horizontal, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 7)
                            .fill(app.selectedSection == section ? Color.accentColor.opacity(0.16) : Color.clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            Spacer()

            VStack(alignment: .leading, spacing: 6) {
                Text("词条 \(app.totalWords)")
                Text("每日复盘 \(app.dailyWords().count)")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(14)
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch app.selectedSection {
        case .today:
            TodayView()
        case .library:
            LibraryView()
        case .wrongBook:
            WrongBookView()
        case .stats:
            StatsView()
        case .settings:
            SettingsView()
        }
    }
}
