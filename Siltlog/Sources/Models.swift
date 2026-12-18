import Foundation

// MARK: - 基本枚举

enum Mastery: String, CaseIterable, Codable {
    case new = "新词"
    case learning = "学习中"
    case mastered = "已掌握"
}

enum PracticeMode: String, CaseIterable, Codable, Identifiable {
    case choiceWordToMeaning = "看词选义"
    case choiceMeaningToWord = "看义选词"
    case fill = "拼写填空"

    var id: String { rawValue }
}

enum FillHintMode: String, CaseIterable, Codable, Identifiable {
    case firstLetter = "首字母"
    case letterCount = "字母数"
    case both = "首字母 + 字母数"
    case none = "不提示"

    var id: String { rawValue }
}

enum RootSection: String, CaseIterable, Identifiable {
    case today = "今日复盘"
    case library = "词库"
    case wrongBook = "错词本"
    case stats = "统计"
    case settings = "设置"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .today: return "calendar.badge.clock"
        case .library: return "books.vertical"
        case .wrongBook: return "exclamationmark.triangle"
        case .stats: return "chart.bar"
        case .settings: return "gearshape"
        }
    }
}

// MARK: - 词条

struct Word: Identifiable, Codable, Hashable {
    var id: UUID
    var term: String
    var definition: String
    var example: String
    var note: String
    var tags: [String]
    var createdAt: Date
    var updatedAt: Date
    var archived: Bool

    // 学习状态
    var wrongCount: Int
    var reviewCount: Int
    var consecutiveCorrect: Int
    var inWrongBook: Bool

    // 简化版 SM-2
    var easeFactor: Double
    var intervalDays: Int
    var repetitions: Int
    var dueDate: Date

    init(
        term: String,
        definition: String,
        example: String = "",
        note: String = "",
        tags: [String] = []
    ) {
        let now = Date()
        self.id = UUID()
        self.term = term
        self.definition = definition
        self.example = example
        self.note = note
        self.tags = tags
        self.createdAt = now
        self.updatedAt = now
        self.archived = false
        self.wrongCount = 0
        self.reviewCount = 0
        self.consecutiveCorrect = 0
        self.inWrongBook = false
        self.easeFactor = 2.5
        self.intervalDays = 0
        self.repetitions = 0
        self.dueDate = now
    }

    var mastery: Mastery {
        if reviewCount == 0 { return .new }
        if consecutiveCorrect >= 5 || repetitions >= 5 { return .mastered }
        return .learning
    }

    var isDue: Bool {
        !archived && dueDate <= Date()
    }
}

// MARK: - 复习记录

struct ReviewRecord: Identifiable, Codable, Hashable {
    var id: UUID
    var wordId: UUID
    var term: String
    var mode: PracticeMode
    var correct: Bool
    var date: Date

    init(word: Word, mode: PracticeMode, correct: Bool, date: Date = Date()) {
        self.id = UUID()
        self.wordId = word.id
        self.term = word.term
        self.mode = mode
        self.correct = correct
        self.date = date
    }
}

// MARK: - 设置

struct Settings: Codable {
    var questionCount: Int = 10
    var wrongBookThreshold: Int = 3
    var fillHintMode: FillHintMode = .both
    var hotkeyEnabled: Bool = true
}

// MARK: - 应用数据

struct AppData: Codable {
    var words: [Word]
    var records: [ReviewRecord]
    var settings: Settings

    init(words: [Word] = [], records: [ReviewRecord] = [], settings: Settings = Settings()) {
        self.words = words
        self.records = records
        self.settings = settings
    }
}

// MARK: - 统计

struct DayStat: Identifiable {
    let day: Date
    let added: Int
    let practiced: Int
    let correct: Int

    var id: Date { day }
    var accuracy: Double {
        practiced == 0 ? 0 : Double(correct) / Double(practiced)
    }
}
