import Foundation
import AppKit
import Carbon.HIToolbox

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
    case today = "每日复盘"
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

// MARK: - 快捷键

enum HotkeyAction: String, CaseIterable, Identifiable, Codable {
    case quickEntry
    case openMain
    case dailyReview
    case quit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .quickEntry: return "快速录入"
        case .openMain: return "打开 Siltlog"
        case .dailyReview: return "每日复盘"
        case .quit: return "退出 Siltlog"
        }
    }

    var hotKeyID: UInt32 {
        switch self {
        case .quickEntry: return 1
        case .openMain: return 2
        case .dailyReview: return 3
        case .quit: return 4
        }
    }

    static func from(hotKeyID: UInt32) -> HotkeyAction? {
        allCases.first { $0.hotKeyID == hotKeyID }
    }
}

struct HotkeyBinding: Codable, Equatable, Hashable {
    var keyCode: UInt32
    var modifiers: UInt32

    static let quickEntryDefault = HotkeyBinding(
        keyCode: UInt32(kVK_ANSI_L),
        modifiers: UInt32(cmdKey | shiftKey)
    )
    static let openMainDefault = HotkeyBinding(
        keyCode: UInt32(kVK_ANSI_O),
        modifiers: UInt32(cmdKey | shiftKey)
    )
    static let dailyReviewDefault = HotkeyBinding(
        keyCode: UInt32(kVK_ANSI_R),
        modifiers: UInt32(cmdKey | shiftKey)
    )
    static let quitDefault = HotkeyBinding(
        keyCode: UInt32(kVK_ANSI_Q),
        modifiers: UInt32(cmdKey | shiftKey | optionKey)
    )

    var hasRequiredModifier: Bool {
        (modifiers & UInt32(cmdKey | optionKey | controlKey)) != 0
    }

    /// 把 AppKit 的修饰键转换为 Carbon 的修饰键掩码。
    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var mask: UInt32 = 0
        if flags.contains(.command) { mask |= UInt32(cmdKey) }
        if flags.contains(.shift) { mask |= UInt32(shiftKey) }
        if flags.contains(.option) { mask |= UInt32(optionKey) }
        if flags.contains(.control) { mask |= UInt32(controlKey) }
        return mask
    }

    var appKitModifiers: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if modifiers & UInt32(cmdKey) != 0 { flags.insert(.command) }
        if modifiers & UInt32(shiftKey) != 0 { flags.insert(.shift) }
        if modifiers & UInt32(optionKey) != 0 { flags.insert(.option) }
        if modifiers & UInt32(controlKey) != 0 { flags.insert(.control) }
        return flags
    }

    var displayString: String {
        var text = ""
        if modifiers & UInt32(controlKey) != 0 { text += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { text += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { text += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { text += "⌘" }
        text += HotkeyBinding.keyLabel(for: keyCode)
        return text
    }

    /// 菜单项能表示的按键（字母、数字），否则返回 nil。
    var menuKeyEquivalent: String? {
        switch Int(keyCode) {
        case kVK_ANSI_A: return "a"
        case kVK_ANSI_B: return "b"
        case kVK_ANSI_C: return "c"
        case kVK_ANSI_D: return "d"
        case kVK_ANSI_E: return "e"
        case kVK_ANSI_F: return "f"
        case kVK_ANSI_G: return "g"
        case kVK_ANSI_H: return "h"
        case kVK_ANSI_I: return "i"
        case kVK_ANSI_J: return "j"
        case kVK_ANSI_K: return "k"
        case kVK_ANSI_L: return "l"
        case kVK_ANSI_M: return "m"
        case kVK_ANSI_N: return "n"
        case kVK_ANSI_O: return "o"
        case kVK_ANSI_P: return "p"
        case kVK_ANSI_Q: return "q"
        case kVK_ANSI_R: return "r"
        case kVK_ANSI_S: return "s"
        case kVK_ANSI_T: return "t"
        case kVK_ANSI_U: return "u"
        case kVK_ANSI_V: return "v"
        case kVK_ANSI_W: return "w"
        case kVK_ANSI_X: return "x"
        case kVK_ANSI_Y: return "y"
        case kVK_ANSI_Z: return "z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        default: return nil
        }
    }

    static func keyLabel(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_ANSI_Minus: return "-"
        case kVK_ANSI_Equal: return "="
        case kVK_ANSI_LeftBracket: return "["
        case kVK_ANSI_RightBracket: return "]"
        case kVK_ANSI_Backslash: return "\\"
        case kVK_ANSI_Semicolon: return ";"
        case kVK_ANSI_Quote: return "'"
        case kVK_ANSI_Comma: return ","
        case kVK_ANSI_Slash: return "/"
        case kVK_ANSI_Period: return "."
        case kVK_ANSI_Grave: return "`"
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Escape: return "⎋"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_Home: return "↖"
        case kVK_End: return "↘"
        case kVK_PageUp: return "⇞"
        case kVK_PageDown: return "⇟"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        default: return "Key \(keyCode)"
        }
    }
}

struct HotkeyConfig: Codable, Equatable {
    var quickEntry: HotkeyBinding = .quickEntryDefault
    var openMain: HotkeyBinding = .openMainDefault
    var dailyReview: HotkeyBinding = .dailyReviewDefault
    var quit: HotkeyBinding = .quitDefault

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        quickEntry = try container.decodeIfPresent(HotkeyBinding.self, forKey: .quickEntry) ?? .quickEntryDefault
        openMain = try container.decodeIfPresent(HotkeyBinding.self, forKey: .openMain) ?? .openMainDefault
        dailyReview = try container.decodeIfPresent(HotkeyBinding.self, forKey: .dailyReview) ?? .dailyReviewDefault
        quit = try container.decodeIfPresent(HotkeyBinding.self, forKey: .quit) ?? .quitDefault
    }

    subscript(action: HotkeyAction) -> HotkeyBinding {
        get {
            switch action {
            case .quickEntry: return quickEntry
            case .openMain: return openMain
            case .dailyReview: return dailyReview
            case .quit: return quit
            }
        }
        set {
            switch action {
            case .quickEntry: quickEntry = newValue
            case .openMain: openMain = newValue
            case .dailyReview: dailyReview = newValue
            case .quit: quit = newValue
            }
        }
    }

    /// 返回冲突的动作对。
    func conflicts() -> [(HotkeyAction, HotkeyAction)] {
        var result: [(HotkeyAction, HotkeyAction)] = []
        let actions = HotkeyAction.allCases
        for i in 0..<actions.count {
            for j in (i + 1)..<actions.count {
                if self[actions[i]] == self[actions[j]] {
                    result.append((actions[i], actions[j]))
                }
            }
        }
        return result
    }
}

// MARK: - 设置

struct Settings: Codable {
    var questionCount: Int = 10
    var wrongBookThreshold: Int = 3
    var fillHintMode: FillHintMode = .both
    var hotkeyEnabled: Bool = true
    var hotkeys: HotkeyConfig = HotkeyConfig()

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        questionCount = try container.decodeIfPresent(Int.self, forKey: .questionCount) ?? 10
        wrongBookThreshold = try container.decodeIfPresent(Int.self, forKey: .wrongBookThreshold) ?? 3
        fillHintMode = try container.decodeIfPresent(FillHintMode.self, forKey: .fillHintMode) ?? .both
        hotkeyEnabled = try container.decodeIfPresent(Bool.self, forKey: .hotkeyEnabled) ?? true
        hotkeys = try container.decodeIfPresent(HotkeyConfig.self, forKey: .hotkeys) ?? HotkeyConfig()
    }
}

// MARK: - 每日复盘

struct DailyPick: Codable, Hashable {
    var date: Date
    var wordIds: [UUID]
    var targetCount: Int
}

// MARK: - 应用数据

struct AppData: Codable {
    var words: [Word]
    var records: [ReviewRecord]
    var settings: Settings
    var dailyPick: DailyPick?

    init(words: [Word] = [], records: [ReviewRecord] = [], settings: Settings = Settings(), dailyPick: DailyPick? = nil) {
        self.words = words
        self.records = records
        self.settings = settings
        self.dailyPick = dailyPick
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        words = try container.decodeIfPresent([Word].self, forKey: .words) ?? []
        records = try container.decodeIfPresent([ReviewRecord].self, forKey: .records) ?? []
        settings = try container.decodeIfPresent(Settings.self, forKey: .settings) ?? Settings()
        dailyPick = try container.decodeIfPresent(DailyPick.self, forKey: .dailyPick)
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
