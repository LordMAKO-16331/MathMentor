#if os(iOS)
import Foundation

nonisolated struct ReviewStep: Identifiable, Equatable {
    let id = UUID()
    var text: String
    var source: OCRLine?
}

nonisolated struct ReviewText: Equatable {
    var question = ""
    var steps: [ReviewStep] = []
    var answer = ""
    var unreadable = false
    var questionSource: OCRLine?
    var answerSource: OCRLine?
    var verified: [Int: String] = [:]

    init() {}

    init(_ draft: OCRDraft) {
        question = draft.question.text
        questionSource = draft.question
        steps = draft.steps.map { ReviewStep(text: $0.text, source: $0) }
        answer = draft.answer?.text ?? ""
        answerSource = draft.answer
    }

    func warning(for source: OCRLine, text: String, isAnswer: Bool = false) -> String? {
        if isAnswer && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return nil }
        if MathDomain.classify(question) == .proof { return verified[source.number] == text ? nil : source.cloudDoubt }
        if let warning = DraftCleaner.structuralWarning(DraftCleaner.clean(text, question: false),
                                                        checkEquality: !isAnswer && expectsEquality) {
            return warning
        }
        if verified[source.number] == text { return nil }
        if text == source.text, let reason = source.cloudDoubt { return reason }
        if source.uncertainTail && !isAnswer && text == source.text { return "末行待确认，请核对字符，并选择答案或步骤。" }
        return nil
    }

    private var expectsEquality: Bool {
        guard MathDomain.classify(question) == .linear || MathDomain.classify(question) == .expression else { return false }
        return question.contains("=") || (MathValidator.variable(question) != nil &&
            (steps.contains { $0.text.contains("=") } || answer.contains("=")))
    }

    var unclearStepIndices: Set<Int> {
        Set(steps.indices.filter { index in
            let step = steps[index]
            return step.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                pending(step.source, step.text) ||
                DraftCleaner.structuralWarning(DraftCleaner.clean(step.text, question: false),
                                               checkEquality: expectsEquality) != nil
        })
    }

    func pending(_ source: OCRLine?, _ text: String) -> Bool {
        guard let source else { return false }
        return warning(for: source, text: text, isAnswer: answerSource == source) != nil
    }

    var flagged: [OCRLine] {
        var lines: [OCRLine] = []
        if let q = questionSource, pending(q, question) { lines.append(q) }
        for step in steps {
            if let line = step.source, pending(line, step.text) { lines.append(line) }
        }
        if let a = answerSource, pending(a, answer) { lines.append(a) }
        return lines
    }

    var issue: String? {
        if question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "题干缺失，请补录或重拍。" }
        if let first = flagged.first {
            let text = first == questionSource ? question : first == answerSource ? answer :
                steps.first(where: { $0.source == first })?.text ?? ""
            return "原文第 \(first.number) 行待确认 · " + (warning(for: first, text: text, isAnswer: first == answerSource) ?? "")
        }
        if let i = steps.firstIndex(where: { $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            return "步骤 \(i+1) 为空，请填写或删除。"
        }
        if unreadable { return "草稿标有无法辨认的内容，请在修正页对照原图核对。" }
        return nil
    }

    var problem: ConfirmedProblem {
        let final = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        return ConfirmedProblem(question: question, steps: steps.map(\.text), finalAnswer: final.isEmpty ? nil : final)
    }

    var result: GradingOutcome {
        if FormulaText.ambiguousDivision(question) { return .unreliable("题干分数范围不清，请对照原图用括号标明分子和分母。") }
        if pending(questionSource, question), questionSource?.cloudDoubt != nil {
            return .unreliable("题干第 1 行待核对，请修正识别。")
        }
        let domain = MathDomain.classify(question)
        if domain == .proof || domain == .symbolic || question.contains("≠") || MathValidator.isClearlyUnsupported(question) { return .unsupported }
        if question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .unreliable("题干（第 1 行）缺失，请补录或重拍。")
        }
        if let warning = DraftCleaner.structuralWarning(DraftCleaner.clean(question, question: true),
                                                        checkEquality: expectsEquality) {
            return .unreliable("题干（第 1 行）待确认 · " + warning)
        }
        let unclear = unreadable ? Set(steps.indices) : unclearStepIndices
        let ambiguousTail = steps.last.map { $0.source?.uncertainTail == true && pending($0.source, $0.text) } ?? false
        let report = MathValidator.validate(problem, unclearSteps: unclear,
                                            unclearAnswer: unreadable || pending(answerSource, answer) || (answer.isEmpty && ambiguousTail))
        if report.transitions.isEmpty && report.process == .needsReview {
            return .unreliable("题干（第 1 行）无法可靠解析，请核对数字、符号及等号。")
        }
        if report.transitions.isEmpty && report.process == .unsupported { return .unsupported }
        return .graded(report)
    }

    enum NextAction: Equatable {
        case grade, correct(String), unsupported
    }

    var nextAction: NextAction {
        // 只看题干的明确范围证据。低置信、缺字符或步骤噪声不能单独证明超范围。
        if MathValidator.isClearlyUnsupported(question) { return .unsupported }
        if let issue { return .correct(issue) }
        return .grade
    }

    var canConfirm: Bool { nextAction == .grade }

    mutating func verify(_ line: OCRLine) {
        if questionSource == line { verified[line.number] = question }
        else if answerSource == line { verified[line.number] = answer }
        else if let step = steps.first(where: { $0.source == line }) { verified[line.number] = step.text }
    }

    mutating func useLastStep() {
        guard answer.isEmpty, let step = steps.popLast() else { return }
        answer = step.text
        answerSource = step.source
        if let source = step.source, warning(for: source, text: answer, isAnswer: true) == nil { verify(source) }
    }

    mutating func resolveCorrectedTail() {
        guard answer.isEmpty, let last = steps.last, let source = last.source,
              source.uncertainTail, last.text != source.text,
              verified[source.number] != last.text, DraftCleaner.isEquationAnswer(last.text) else { return }
        useLastStep()
    }

    mutating func returnAnswerToSteps() {
        guard !answer.isEmpty else { return }
        steps.append(ReviewStep(text: answer, source: answerSource))
        if let line = answerSource { verified[line.number] = answer }
        answer = ""
        answerSource = nil
    }
}
nonisolated enum GradingOutcome: Sendable {
    case graded(MathValidator.Report)
    case unreliable(String)
    case unsupported
}
#endif
