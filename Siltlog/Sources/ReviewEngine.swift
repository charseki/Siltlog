import Foundation

enum ReviewEngine {
    /// 简化版 SM-2：quality 为 1（错误）或 5（正确）。
    static func applySM2(to word: inout Word, quality: Int) {
        if quality >= 3 {
            switch word.repetitions {
            case 0:
                word.intervalDays = 1
            case 1:
                word.intervalDays = 6
            default:
                word.intervalDays = max(1, Int((Double(word.intervalDays) * word.easeFactor).rounded()))
            }
            word.repetitions += 1
        } else {
            word.repetitions = 0
            word.intervalDays = 1
        }

        // 简化 EF 调整
        let q = Double(quality)
        word.easeFactor = max(1.3, word.easeFactor + (0.1 - (5.0 - q) * (0.08 + (5.0 - q) * 0.02)))
        if quality < 3 {
            word.easeFactor = max(1.3, word.easeFactor - 0.2)
        }

        let calendar = Calendar.current
        word.dueDate = calendar.date(byAdding: .day, value: word.intervalDays, to: Date()) ?? Date()
    }

    /// 生成一次练习的题目。
    static func makeQuestions(pool: [Word], mode: PracticeMode, count: Int) -> [PracticeQuestion] {
        var questions: [PracticeQuestion] = []
        let shuffled = pool.shuffled()
        let limited = count <= 0 ? shuffled : Array(shuffled.prefix(count))

        for word in limited {
            switch mode {
            case .choiceWordToMeaning:
                let distractors = pool.filter { $0.id != word.id }.shuffled().prefix(3).map { $0.definition }
                if distractors.count == 3 {
                    let options = (distractors + [word.definition]).shuffled()
                    let correctIndex = options.firstIndex(of: word.definition) ?? 0
                    questions.append(PracticeQuestion(
                        word: word,
                        mode: mode,
                        prompt: word.term,
                        options: options,
                        correctIndex: correctIndex,
                        maskedExample: nil
                    ))
                }
            case .choiceMeaningToWord:
                let distractors = pool.filter { $0.id != word.id }.shuffled().prefix(3).map { $0.term }
                if distractors.count == 3 {
                    let options = (distractors + [word.term]).shuffled()
                    let correctIndex = options.firstIndex(of: word.term) ?? 0
                    questions.append(PracticeQuestion(
                        word: word,
                        mode: mode,
                        prompt: word.definition,
                        options: options,
                        correctIndex: correctIndex,
                        maskedExample: nil
                    ))
                }
            case .fill:
                questions.append(PracticeQuestion(
                    word: word,
                    mode: mode,
                    prompt: word.definition,
                    options: [],
                    correctIndex: 0,
                    maskedExample: maskedExample(for: word)
                ))
            }
        }
        return questions
    }

    /// 每日复盘选词：错词优先，其余随机；尽量避开上一日已选过的词。
    static func selectDailyWords(pool: [Word], count: Int, excluding previousIds: Set<UUID>) -> [Word] {
        let candidates = pool.filter { !$0.archived }
        guard !candidates.isEmpty else { return [] }

        var wrongFresh: [(word: Word, order: Int)] = []
        var wrongRepeated: [(word: Word, order: Int)] = []
        var otherFresh: [Word] = []
        var otherRepeated: [Word] = []

        for (order, word) in candidates.shuffled().enumerated() {
            let isWrong = word.inWrongBook || word.wrongCount > 0
            let repeated = previousIds.contains(word.id)
            if isWrong {
                if repeated {
                    wrongRepeated.append((word, order))
                } else {
                    wrongFresh.append((word, order))
                }
            } else if repeated {
                otherRepeated.append(word)
            } else {
                otherFresh.append(word)
            }
        }

        func sortedWrong(_ items: [(word: Word, order: Int)]) -> [Word] {
            items.sorted { a, b in
                if a.word.wrongCount != b.word.wrongCount {
                    return a.word.wrongCount > b.word.wrongCount
                }
                if a.word.consecutiveCorrect != b.word.consecutiveCorrect {
                    return a.word.consecutiveCorrect < b.word.consecutiveCorrect
                }
                return a.order < b.order
            }.map { $0.word }
        }

        let ordered = sortedWrong(wrongFresh) + sortedWrong(wrongRepeated) + otherFresh + otherRepeated
        if count <= 0 || count >= ordered.count {
            return ordered
        }
        return Array(ordered.prefix(count))
    }

    private static func maskedExample(for word: Word) -> String? {
        let example = word.example.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !example.isEmpty else { return nil }
        let term = word.term
        var result = example
        let lower = example.lowercased()
        let lowerTerm = term.lowercased()
        if let range = lower.range(of: lowerTerm) {
            result.replaceSubrange(range, with: "______")
            return result
        }
        return example
    }
}

struct PracticeQuestion: Identifiable {
    let id = UUID()
    let word: Word
    let mode: PracticeMode
    let prompt: String
    let options: [String]
    let correctIndex: Int
    let maskedExample: String?

    var isChoice: Bool {
        mode == .choiceWordToMeaning || mode == .choiceMeaningToWord
    }
}
