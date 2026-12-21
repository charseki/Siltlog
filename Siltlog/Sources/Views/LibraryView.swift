import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct EditorTarget: Identifiable {
    let id = UUID()
    let word: Word?
}

private enum StatusFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case new = "新词"
    case learning = "学习中"
    case mastered = "已掌握"
    case archived = "已归档"

    var id: String { rawValue }
}

private enum SortOption: String, CaseIterable, Identifiable {
    case newest = "添加时间（新→旧）"
    case oldest = "添加时间（旧→新）"
    case alphabetical = "字母序"
    case wrongCount = "错误次数"
    case due = "到期时间"

    var id: String { rawValue }
}

private enum GroupOption: String, CaseIterable, Identifiable {
    case none = "不分组"
    case tag = "按标签"
    case date = "按日期"

    var id: String { rawValue }
}

struct LibraryView: View {
    @EnvironmentObject var app: AppState

    @State private var search = ""
    @State private var selectedTag: String?
    @State private var statusFilter: StatusFilter = .all
    @State private var sort: SortOption = .newest
    @State private var groupBy: GroupOption = .none
    @State private var editorTarget: EditorTarget?
    @State private var importMessage: String?
    @State private var exportURL: URL?

    var body: some View {
        VStack(spacing: 0) {
            toolbar
                .padding(16)
            Divider()
            if sections.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "books.vertical")
                        .font(.system(size: 40))
                        .foregroundStyle(.secondary)
                    Text("词库为空")
                        .font(.title3)
                    Text("点击右上角「新增词条」录入第一个生词。")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(sections, id: \.title) { section in
                        Section(section.title) {
                            ForEach(section.words) { word in
                                WordRow(word: word, onEdit: { editorTarget = EditorTarget(word: word) })
                            }
                        }
                    }
                }
                .listStyle(.inset)
            }
        }
        .sheet(item: $editorTarget) { target in
            WordEditorView(word: target.word)
                .environmentObject(app)
        }
        .alert("导入结果", isPresented: Binding(
            get: { importMessage != nil },
            set: { if !$0 { importMessage = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(importMessage ?? "")
        }
    }

    // MARK: - 工具栏

    private var toolbar: some View {
        VStack(spacing: 12) {
            HStack {
                Text("词库")
                    .font(.largeTitle.bold())
                Spacer()
                Button {
                    importFile()
                } label: {
                    Label("导入", systemImage: "square.and.arrow.down")
                }
                Button {
                    exportFile()
                } label: {
                    Label("导出", systemImage: "square.and.arrow.up")
                }
                Button {
                    editorTarget = EditorTarget(word: nil)
                } label: {
                    Label("新增词条", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }

            HStack(spacing: 10) {
                TextField("搜索单词 / 释义 / 笔记 / 标签", text: $search)
                    .textFieldStyle(.roundedBorder)

                Picker("", selection: $selectedTag) {
                    Text("全部标签").tag(String?.none)
                    ForEach(app.allTags, id: \.self) { tag in
                        Text(tag).tag(String?.some(tag))
                    }
                }
                .frame(width: 130)

                Picker("", selection: $statusFilter) {
                    ForEach(StatusFilter.allCases) { f in
                        Text(f.rawValue).tag(f)
                    }
                }
                .frame(width: 110)

                Picker("", selection: $sort) {
                    ForEach(SortOption.allCases) { s in
                        Text(s.rawValue).tag(s)
                    }
                }
                .frame(width: 170)

                Picker("", selection: $groupBy) {
                    ForEach(GroupOption.allCases) { g in
                        Text(g.rawValue).tag(g)
                    }
                }
                .frame(width: 110)
            }
        }
    }

    // MARK: - 数据

    private var filtered: [Word] {
        var result = app.data.words

        if statusFilter == .archived {
            result = result.filter { $0.archived }
        } else {
            result = result.filter { !$0.archived }
            switch statusFilter {
            case .new: result = result.filter { $0.mastery == .new }
            case .learning: result = result.filter { $0.mastery == .learning }
            case .mastered: result = result.filter { $0.mastery == .mastered }
            default: break
            }
        }

        if let tag = selectedTag {
            result = result.filter { $0.tags.contains(tag) }
        }

        if !search.isEmpty {
            let q = search.lowercased()
            result = result.filter {
                $0.term.lowercased().contains(q) ||
                $0.definition.lowercased().contains(q) ||
                $0.note.lowercased().contains(q) ||
                $0.tags.contains(where: { $0.lowercased().contains(q) })
            }
        }

        switch sort {
        case .newest: result.sort { $0.createdAt > $1.createdAt }
        case .oldest: result.sort { $0.createdAt < $1.createdAt }
        case .alphabetical: result.sort { $0.term.lowercased() < $1.term.lowercased() }
        case .wrongCount: result.sort { $0.wrongCount > $1.wrongCount }
        case .due: result.sort { $0.dueDate < $1.dueDate }
        }
        return result
    }

    private var sections: [(title: String, words: [Word])] {
        switch groupBy {
        case .none:
            return [("全部 \(filtered.count)", filtered)]
        case .tag:
            var buckets: [String: [Word]] = [:]
            for word in filtered {
                if word.tags.isEmpty {
                    buckets["无标签", default: []].append(word)
                } else {
                    for tag in word.tags {
                        buckets[tag, default: []].append(word)
                    }
                }
            }
            return buckets.keys.sorted().map { ($0, buckets[$0] ?? []) }
        case .date:
            let fmt = DateFormatter()
            fmt.dateFormat = "yyyy-MM-dd"
            let groups = Dictionary(grouping: filtered) { fmt.string(from: $0.createdAt) }
            return groups.keys.sorted(by: >).map { ($0, groups[$0] ?? []) }
        }
    }

    // MARK: - 文件导入导出

    private func importFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [
            UTType.commaSeparatedText,
            UTType.json,
            UTType(filenameExtension: "csv") ?? .plainText
        ]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            importMessage = "无法读取文件（请使用 UTF-8 编码）"
            return
        }
        let result = url.pathExtension.lowercased() == "json"
            ? ImportExport.parseJSON(text)
            : ImportExport.parseCSV(text)
        if let error = result.error {
            importMessage = error
        } else {
            let (added, skipped) = app.importWords(result.words)
            importMessage = "成功导入 \(added) 个词条，跳过 \(skipped) 个（重复或字段缺失）。"
        }
    }

    private func exportFile() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Siltlog导出.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let text = ImportExport.exportJSON(app.data.words.filter { !$0.archived })
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            exportURL = url
        } catch {
            importMessage = "导出失败：\(error.localizedDescription)"
        }
    }
}

// MARK: - 词条行

private struct WordRow: View {
    @EnvironmentObject var app: AppState
    let word: Word
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(word.term)
                        .font(.headline)
                    PronunciationButton(text: word.term)
                    if word.inWrongBook {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .help("在错词本中")
                    }
                }
                Text(word.definition)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                if !word.tags.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(word.tags, id: \.self) { tag in
                            Text(tag)
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.12))
                                .clipShape(Capsule())
                        }
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 5) {
                Text(word.mastery.rawValue)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(masteryColor(word.mastery).opacity(0.15))
                    .foregroundStyle(masteryColor(word.mastery))
                    .clipShape(Capsule())
                if word.wrongCount > 0 {
                    Text("错 \(word.wrongCount) 次")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 76)

            HStack(spacing: 6) {
                Button {
                    onEdit()
                } label: {
                    Image(systemName: "pencil")
                }
                .buttonStyle(.borderless)
                .help("编辑")

                Menu {
                    if word.archived {
                        Button("取消归档") { app.setArchived(id: word.id, archived: false) }
                    } else {
                        Button("归档") { app.setArchived(id: word.id, archived: true) }
                    }
                    Divider()
                    Button("删除", role: .destructive) { app.deleteWord(id: word.id) }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
                .frame(width: 20)
                .help("更多操作")
            }
        }
        .padding(.vertical, 4)
    }
}
