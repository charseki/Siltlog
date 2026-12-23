import Foundation
import Combine

final class AppState: ObservableObject {
    @Published var data: AppData
    @Published var selectedSection: RootSection = .today
    @Published var lastError: String?

    let storeURL: URL

    init() {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Siltlog", isDirectory: true)
        try? fm.createDirectory(at: base, withIntermediateDirectories: true)
        self.storeURL = base.appendingPathComponent("siltlog.json")

        if let loaded = Self.load(from: storeURL) {
            self.data = loaded
        } else {
            self.data = AppData()
            self.save()
        }
        ensureDailyPick()
    }

    private static func load(from url: URL) -> AppData? {
        guard let raw = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(AppData.self, from: raw)
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            let raw = try encoder.encode(data)
            try raw.write(to: storeURL, options: .atomic)
        } catch {
            lastError = "保存失败：\(error.localizedDescription)"
        }
    }

    // MARK: - 词条操作

    @discardableResult
    func addWord(
        term: String,
        definition: String,
        example: String = "",
        note: String = "",
        tags: [String] = []
    ) -> Word {
        let word = Word(term: term.trimmingCharacters(in: .whitespacesAndNewlines),
                        definition: definition.trimmingCharacters(in: .whitespacesAndNewlines),
                        example: example.trimmingCharacters(in: .whitespacesAndNewlines),
                        note: note.trimmingCharacters(in: .whitespacesAndNewlines),
                        tags: tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })
        data.words.append(word)
        save()
        return word
    }

    func updateWord(
        _ word: Word,
        term: String,
        definition: String,
        example: String,
        note: String,
        tags: [String]
    ) {
        guard let index = data.words.firstIndex(where: { $0.id == word.id }) else { return }
        var updated = word
        updated.term = term.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.definition = definition.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.example = example.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.tags = tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        updated.updatedAt = Date()
        data.words[index] = updated
        save()
    }

    func deleteWord(id: UUID) {
        data.words.removeAll { $0.id == id }
        save()
    }

    func setArchived(id: UUID, archived: Bool) {
        guard let index = data.words.firstIndex(where: { $0.id == id }) else { return }
        data.words[index].archived = archived
        data.words[index].updatedAt = Date()
        save()
    }

    @discardableResult
    func importWords(_ candidates: [Word]) -> (added: Int, skipped: Int) {
        let existing = Set(data.words.map { $0.term.lowercased() })
        var added = 0
        var skipped = 0
        for candidate in candidates {
            let term = candidate.term.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !term.isEmpty, !candidate.definition.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                skipped += 1
                continue
            }
            if existing.contains(term.lowercased()) {
                skipped += 1
                continue
            }
            var word = candidate
            word.term = term
            word.definition = candidate.definition.trimmingCharacters(in: .whitespacesAndNewlines)
            word.tags = candidate.tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            data.words.append(word)
            added += 1
        }
        if added > 0 { save() }
        return (added, skipped)
    }

    // MARK: - 每日复盘

    /// 确保今天已生成每日复盘词单；题量变化或跨天时重新生成。
    func ensureDailyPick() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let target = data.settings.questionCount
        let activeWords = data.words.filter { !$0.archived }

        if let pick = data.dailyPick,
           calendar.isDate(pick.date, inSameDayAs: today),
           pick.targetCount == target,
           !(pick.wordIds.isEmpty && !activeWords.isEmpty) {
            return
        }

        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        var previousIds = Set<UUID>()
        if let pick = data.dailyPick, calendar.isDate(pick.date, inSameDayAs: yesterday) {
            previousIds = Set(pick.wordIds)
        }

        let picked = ReviewEngine.selectDailyWords(pool: activeWords, count: target, excluding: previousIds)
        data.dailyPick = DailyPick(date: today, wordIds: picked.map { $0.id }, targetCount: target)
        save()
    }

    /// 今日每日复盘的词条（保持稳定顺序）。
    func dailyWords() -> [Word] {
        guard let pick = data.dailyPick,
              Calendar.current.isDate(pick.date, inSameDayAs: Date()) else { return [] }
        let byId = Dictionary(uniqueKeysWithValues: data.words.map { ($0.id, $0) })
        return pick.wordIds.compactMap { byId[$0] }.filter { !$0.archived }
    }

    // MARK: - 复习

    func dueWords() -> [Word] {
        data.words
            .filter { !$0.archived && $0.dueDate <= Date() }
            .sorted { $0.dueDate < $1.dueDate }
    }

    func wrongBookWords() -> [Word] {
        data.words
            .filter { $0.inWrongBook && !$0.archived }
            .sorted { $0.wrongCount > $1.wrongCount }
    }

    @discardableResult
    func recordAnswer(wordId: UUID, mode: PracticeMode, correct: Bool) -> Word? {
        guard let index = data.words.firstIndex(where: { $0.id == wordId }) else { return nil }
        var word = data.words[index]
        let quality: Int = correct ? 5 : 1
        ReviewEngine.applySM2(to: &word, quality: quality)

        word.reviewCount += 1
        if correct {
            word.consecutiveCorrect += 1
            if word.inWrongBook && word.consecutiveCorrect >= data.settings.wrongBookThreshold {
                word.inWrongBook = false
                word.consecutiveCorrect = 0
            }
        } else {
            word.wrongCount += 1
            word.consecutiveCorrect = 0
            word.inWrongBook = true
        }
        word.updatedAt = Date()
        data.words[index] = word

        let record = ReviewRecord(word: word, mode: mode, correct: correct)
        data.records.append(record)
        save()
        return word
    }

    // MARK: - 统计

    func dayStats(days: Int) -> [DayStat] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return (0..<days).reversed().map { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else {
                return DayStat(day: today, added: 0, practiced: 0, correct: 0)
            }
            let nextDay = calendar.date(byAdding: .day, value: 1, to: day) ?? day
            let added = data.words.filter { $0.createdAt >= day && $0.createdAt < nextDay }.count
            let records = data.records.filter { $0.date >= day && $0.date < nextDay }
            let correct = records.filter { $0.correct }.count
            return DayStat(day: day, added: added, practiced: records.count, correct: correct)
        }
    }

    var totalWords: Int { data.words.filter { !$0.archived }.count }
    var allTags: [String] {
        var set = Set<String>()
        for word in data.words {
            for tag in word.tags { set.insert(tag) }
        }
        return set.sorted()
    }
}
