import SwiftUI
import AppKit

struct AboutView: View {
    private var version: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.1"
    }

    var body: some View {
        VStack(spacing: 8) {
            if let icon = NSApp.applicationIconImage {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 88, height: 88)
            } else {
                Image(systemName: "character.book.closed")
                    .font(.system(size: 64))
                    .foregroundStyle(Color.accentColor)
            }

            Text("Siltlog")
                .font(.title2.bold())

            Text("Version \(version)")
                .font(.callout)
                .foregroundStyle(.secondary)

            Text("沉淀你的词汇")
                .font(.caption)
                .foregroundStyle(.secondary)

            Text("© 2026 Charseki.Chen")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
        }
        .frame(width: 300, height: 240)
    }
}
