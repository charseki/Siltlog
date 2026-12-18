import SwiftUI

struct PracticeView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss

    let mode: PracticeMode
    let questions: [PracticeQuestion]

    @State private var index = 0
    @State private var answered = false
    @State private var selectedIndex: Int?
    @State private var fillAnswer = ""
    @State private var showHint = false
    @State private var lastCorrect = false
    @State private var correctCount = 0

    private var current: PracticeQuestion? {
        index < questions.count ? questions[index] : nil
    }

    var body: some View {
        VStack(spacing: 0) {
            if let question = current {
                header(question: question)
                Divider()
                questionBody(question)
                Divider()
                footer(question: question)
            } else {
                summary
            }
        }
        .frame(width: 640, height: 480)
    }

    // MARK: - 头部

    private func header(question: PracticeQuestion) -> some View {
        HStack {
            Text(mode.rawValue)
                .font(.headline)
            Spacer()
            Text("\(index + 1) / \(questions.count)")
                .foregroundStyle(.secondary)
            Text("答对 \(correctCount)")
                .foregroundStyle(.green)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    // MARK: - 题目

    @ViewBuilder
    private func questionBody(_ question: PracticeQuestion) -> some View {
        VStack(spacing: 20) {
            Text(question.prompt)
                .font(.system(size: 26, weight: .semibold))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            if question.isChoice {
                choiceOptions(question)
            } else {
                fillInput(question)
            }

            if answered {
                feedback(question)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }

    private func choiceOptions(_ question: PracticeQuestion) -> some View {
        VStack(spacing: 10) {
            ForEach(question.options.indices, id: \.self) { i in
                Button {
                    guard !answered else { return }
                    selectedIndex = i
                    submitChoice(question, selected: i)
                } label: {
                    HStack {
                        Text(optionLabel(i))
                            .font(.caption.bold())
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(Color.gray.opacity(0.15)))
                        Text(question.options[i])
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(12)
                    .background(optionBackground(question, i))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(optionBorder(question, i), lineWidth: 1.5))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: 460)
    }

    private func optionLabel(_ i: Int) -> String {
        ["A", "B", "C", "D"][safe: i] ?? "?"
    }

    private func optionBackground(_ q: PracticeQuestion, _ i: Int) -> Color {
        guard answered else { return Color(nsColor: .controlBackgroundColor) }
        if i == q.correctIndex { return Color.green.opacity(0.18) }
        if i == selectedIndex { return Color.red.opacity(0.16) }
        return Color(nsColor: .controlBackgroundColor)
    }

    private func optionBorder(_ q: PracticeQuestion, _ i: Int) -> Color {
        guard answered else { return Color.gray.opacity(0.25) }
        if i == q.correctIndex { return .green }
        if i == selectedIndex { return .red }
        return Color.gray.opacity(0.25)
    }

    private func fillInput(_ question: PracticeQuestion) -> some View {
        VStack(spacing: 12) {
            if let masked = question.maskedExample {
                Text(masked)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            TextField("输入英文单词", text: $fillAnswer)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 18))
                .frame(maxWidth: 320)
                .onSubmit {
                    if !answered { submitFill(question) }
                }
                .disabled(answered)

            HStack(spacing: 10) {
                Button {
                    showHint = true
                } label: {
                    Label("提示", systemImage: "lightbulb")
                }
                .disabled(answered || showHint)

                if showHint {
                    Text(DiffHighlight.hint(for: question.word.term, mode: app.data.settings.fillHintMode))
                        .foregroundStyle(.secondary)
                }

                if !answered {
                    Button("提交") { submitFill(question) }
                        .buttonStyle(.borderedProminent)
                        .disabled(fillAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    // MARK: - 反馈

    @ViewBuilder
    private func feedback(_ question: PracticeQuestion) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: lastCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(lastCorrect ? Color.green : Color.red)
                Text(lastCorrect ? "回答正确" : "回答错误")
                    .font(.headline)
                    .foregroundStyle(lastCorrect ? Color.green : Color.red)
            }

            if !lastCorrect {
                Text("正确答案：\(question.word.term) — \(question.word.definition)")
                    .foregroundStyle(.secondary)
                if question.mode == .fill {
                    Text(DiffHighlight.attributed(user: fillAnswer, correct: question.word.term))
                        .font(.system(.title3, design: .monospaced))
                }
            }
        }
    }

    // MARK: - 底部

    private func footer(question: PracticeQuestion) -> some View {
        HStack {
            Text("词条：\(question.word.term)")
                .foregroundStyle(.secondary)
            Spacer()
            if answered {
                Button(index + 1 < questions.count ? "下一题" : "查看结果") {
                    advance()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    // MARK: - 汇总

    private var summary: some View {
        VStack(spacing: 16) {
            Image(systemName: correctCount == questions.count ? "trophy.fill" : "flag.checkered")
                .font(.system(size: 48))
                .foregroundStyle(.yellow)
            Text("练习完成")
                .font(.largeTitle.bold())
            Text("共 \(questions.count) 题，答对 \(correctCount) 题，正确率 \(questions.isEmpty ? 0 : correctCount * 100 / questions.count)%")
                .foregroundStyle(.secondary)
            Button("完成") { dismiss() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 动作

    private func submitChoice(_ question: PracticeQuestion, selected: Int) {
        let correct = selected == question.correctIndex
        lastCorrect = correct
        answered = true
        if correct { correctCount += 1 }
        app.recordAnswer(wordId: question.word.id, mode: mode, correct: correct)
    }

    private func submitFill(_ question: PracticeQuestion) {
        let input = fillAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        let correct = input.lowercased() == question.word.term.lowercased()
        lastCorrect = correct
        answered = true
        if correct { correctCount += 1 }
        app.recordAnswer(wordId: question.word.id, mode: mode, correct: correct)
    }

    private func advance() {
        index += 1
        answered = false
        selectedIndex = nil
        fillAnswer = ""
        showHint = false
        lastCorrect = false
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
