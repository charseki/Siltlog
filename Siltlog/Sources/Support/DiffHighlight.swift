import SwiftUI

enum DiffHighlight {
    /// 将用户输入与正确答案逐字符对比，生成带颜色标注的文本。
    static func attributed(user: String, correct: String) -> AttributedString {
        var result = AttributedString()
        let userChars = Array(user)
        let correctChars = Array(correct)
        let maxCount = max(userChars.count, correctChars.count)

        for i in 0..<maxCount {
            let u = i < userChars.count ? String(userChars[i]) : ""
            let c = i < correctChars.count ? String(correctChars[i]) : ""
            let isCorrect = (u.lowercased() == c.lowercased()) && !u.isEmpty && !c.isEmpty

            if isCorrect {
                var part = AttributedString(c)
                part.foregroundColor = .green
                result += part
            } else {
                var part = AttributedString(c.isEmpty ? " " : c)
                part.foregroundColor = .red
                part.inlinePresentationIntent = .stronglyEmphasized
                result += part
            }
        }
        return result
    }

    /// 生成“提示”文本：首字母 / 字母数。
    static func hint(for term: String, mode: FillHintMode) -> String {
        let count = term.count
        let first = term.first.map { String($0) } ?? ""
        switch mode {
        case .firstLetter:
            return "首字母：\(first)"
        case .letterCount:
            return "共 \(count) 个字母"
        case .both:
            return "首字母：\(first) · 共 \(count) 个字母"
        case .none:
            return ""
        }
    }
}
