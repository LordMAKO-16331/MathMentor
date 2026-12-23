#if os(iOS)
import Foundation

enum Skill: String, CaseIterable, Codable, Identifiable {
    case integers, rational, combine, expand, transpose, equation, absolute, power, root, product, factor, quadratic, system, inequality
    var id: String { rawValue }
    var info: (name: String, method: String, trap: String) {
        switch self {
        case .absolute: ("绝对值","先算到零的距离，再做加减。","保留了负号")
        case .power: ("整数幂","先明确底数，再连乘。","把指数当乘数")
        case .root: ("算术平方根","寻找平方等于被开方数的非负数。","写出负根")
        case .product: ("平方差公式","和与差相乘，得到两项平方的差。","第二项忘了平方")
        case .factor: ("因式分解","把平方之差还原成两因式的积。","分解成两个相同因式")
        case .quadratic: ("一元二次方程","移项后用平方差分解，再逐因式求根。","遗漏负根")
        case .system: ("消元法","两式相加消去一个未知数，再回代。","只求一个未知数")
        case .inequality: ("一元一次不等式","先移项，两边同除负数要反向。","漏改不等号方向")
        case .integers: ("整数运算", "先定积的符号，再乘绝对值，最后加减。", "两个负数相乘误写成负数")
        case .rational: ("有理数运算", "分数加减先通分，分母不变，分子相加减。", "分子和分母分别相加")
        case .combine: ("合并同类项", "找出字母和次数相同的项，带符号相加系数。", "把常数项也并入一次项")
        case .expand: ("去括号", "括号外的因数要乘到括号内每一项，再合并同类项。", "漏乘常数项")
        case .transpose: ("移项", "等式两边同时加减相同的项，把未知项移到同侧。", "移项时漏变号")
        case .equation: ("一元一次方程", "先化简，再移项合并，最后两边同除以未知数系数。", "只除等号一侧")
        }
    }
    static func classify(_ v: LearningVersion) -> [Skill] {
        guard !v.provisional, v.answerResult != .unsupported,
              !v.question.isEmpty else { return [] }
        let q = v.question.filter { !$0.isWhitespace }.replacingOccurrences(of: "＝", with: "=")
        switch MathDomain.classify(q) {
        case .quadratic: return [.quadratic]
        case .system: return [.system]
        case .inequality: return [.inequality]
        case .factor: return [.factor]
        case .linear,.expression: break
        default: return []
        }
        let probe = MathValidator.validate(ConfirmedProblem(question: v.question))
        guard probe.answer == .incomplete else { return [] }
        if q.contains("=") {
            let sides = q.components(separatedBy: "=")
            guard sides.count == 2, q.contains(where: { $0.isLetter }) else { return [] }
            var skills: [Skill] = []
            if q.contains("(") || q.contains("（") { skills.append(.expand) }
            if sides.allSatisfy({ $0.contains(where: { $0.isLetter }) }) { skills.append(.transpose) }
            return skills + [.equation]
        }
        if q.contains("√") { return [.root] }
        if q.contains("|") { return [.absolute] }
        if !q.contains(where: { $0.isLetter }), q.contains(where: { "^²³".contains($0) }) { return [.power] }
        if q.range(of:#"^\(([a-zA-Z])\+([0-9]+)\)\(\1-\2\)$"#,options:.regularExpression) != nil { return [.product] }
        if q.contains(where: { $0.isLetter }) {
            if q.contains("(") || q.contains("（") { return [.expand] }
            return q.contains(where: { "+-−".contains($0) }) && q.filter { $0.isLetter }.count > 1 ? [.combine] : []
        }
        return q.contains(where: { "./÷".contains($0) }) ? [.rational] : [.integers]
    }

    // 例题专用参数 2，练习与复测使用不同区间。
    func example(_ n: Int, matching source: String? = nil) -> ConfirmedProblem? {
        guard (2...40).contains(n) else { return nil }
        let q, step, answer: String
        switch self {
        case .absolute:
            q = "|-\(n)|+3"; step = "\(n)+3"; answer = "\(n+3)"
        case .power:
            q = "\(n)^2+1"; step = "\(n*n)+1"; answer = "\(n*n+1)"
        case .root:
            q = "√(\(n*n))+1"; step = "\(n)+1"; answer = "\(n+1)"
        case .product:
            q = "(x+\(n))(x-\(n))"; step = "x²-\(n)²"; answer = "x²-\(n*n)"
        case .factor:
            q = "因式分解：x²-\(n*n)"; step = "x²-\(n)²"; answer = "(x+\(n))(x-\(n))"
        case .quadratic:
            q = "x²=\(n*n)"; step = "x²-\(n*n)=0"; answer = "x=\(n),x=-\(n)"
        case .system:
            q = "x+y=\(n+1);x-y=\(n-1)"; step = "2x=\(2*n);x-y=\(n-1)"; answer = "x=\(n),y=1"
        case .inequality:
            q = "-2x+\(2*n)>0"; step = "-2x>-\(2*n)"; answer = "x<\(n)"
        case .integers:
            q = "(-\(n))×(-3)+2"; step = "\(3*n)+2"; answer = "\(3*n+2)"
        case .rational:
            q = "\(n)/3+1/6"; step = "\(2*n)/6+1/6"; answer = "\(2*n+1)/6"
        case .combine:
            q = "\(n)x+3x-1"; step = "(\(n)+3)x-1"; answer = "\(n+3)x-1"
        case .expand:
            q = "\(n)(x-3)+2"; step = "\(n)x-\(3*n)+2"; answer = "\(n)x-\(3*n-2)"
        case .transpose:
            q = "3x+\(n)=x+\(3*n)"; step = "2x=\(2*n)"; answer = "x=\(n)"
        case .equation:
            q = "4x+3=\(4*n+3)"; step = "4x=\(4*n)"; answer = "x=\(n)"
        }
        // 只为新生成的模板选择字母，不改写作业或 OCR 原文。
        let variable = self == .system ? "x" : source.flatMap { MathValidator.variable($0) } ?? "x"
        func render(_ expression: String) -> String { expression.replacingOccurrences(of:"x",with:variable) }
        let p = ConfirmedProblem(question: render(q), steps: [render(step)], finalAnswer: render(answer))
        let report = MathValidator.validate(p)
        return report.answer == .correct && report.process == .correct ? p : nil
    }
}

extension LearningVersion {
    var errorSummary: String {
        guard reliableError else { return "无已确认错误" }
        switch cause {
        case "ET02": return "乘积符号错误"
        case "ET03": return "去括号漏乘"
        default: return process == .incorrect || lines.values.contains(.incorrect) ? "步骤与上行不等价" : "答案与原题不符"
        }
    }
    enum Bucket { case right, wrong, review, blank, unsupported }
    var bucket: Bucket {
        if provisional && answerResult != .unsupported { return .review }
        if answerResult == .unsupported || process == .unsupported { return .unsupported }
        if answerResult == .incomplete { return .blank }
        if answerResult == .review || process == .review || lines.values.contains(.review) { return .review }
        if reliableError { return .wrong }
        return answerResult == .correct ? .right : .review
    }
}

struct PracticeEvent: Codable, Identifiable {
    let id: UUID
    let date: Date
    let skill: Skill
    let sourceID, versionID: UUID?
    var structureID, problemID, difficulty: String?
    var topicID: String?
    var redo: Bool?
    let retest: Bool
    let question, answer: String
    let steps: [String]
    let answerResult, process: LearningVerdict
    let firstLine: Int?
    let cause: String?
    var passed: Bool { answerResult == .correct && (process == .correct || steps.isEmpty) }
    var valid: Bool {
        [.correct, .incorrect].contains(answerResult) &&
        (steps.isEmpty || [.correct, .incorrect].contains(process))
    }
    init(id: UUID, skill: Skill, source: Homework?, retest: Bool, input: ConfirmedProblem) {
        self.id = id
        self.skill = skill
        self.retest = retest
        date = Date()
        sourceID = source?.id
        versionID = source?.current.id
        question = input.question
        steps = input.steps
        answer = input.finalAnswer ?? ""
        let r = MathValidator.validate(input)
        answerResult = LearningVerdict(r.answer)
        process = LearningVerdict(r.process)
        firstLine = r.firstError?.line
        cause = r.firstError?.cause?.rawValue
    }
}

extension Homework {
    var skills: [Skill] { knowledgeIDs.compactMap(Skill.init(rawValue:)) }
    mutating func indexSkills() {
        knowledgeIDs = Skill.classify(current).map(\.rawValue)
        typeID = knowledgeIDs.first
        if current.reliableError && current.cause == "ET02" {
            for skill in [Skill.rational] + (current.question.contains("|") ? [.absolute] : []) where !knowledgeIDs.contains(skill.id) { knowledgeIDs.append(skill.id) }
        }
        retestIDs = (events ?? []).filter { $0.retest && $0.versionID == current.id }.map(\.id)
    }
}

struct ProgressSummary {
    let rows: [Homework]
    let events: [PracticeEvent]
    func count(_ bucket: LearningVersion.Bucket) -> Int { rows.filter { $0.current.bucket == bucket }.count }
    var denominator: Int { count(.right) + count(.wrong) }
    var outstanding: Int { rows.filter { $0.inMistakeBook && !$0.corrected }.count }
    var mistakes: [Homework] { rows.filter { $0.current.reliableError } }
    var recommended: [Skill] {
        let ids = mistakes.compactMap { $0.skills.first } + events.filter { $0.valid && !$0.passed }.map(\.skill)
        let counts = Dictionary(grouping: ids, by: { $0 }).mapValues(\.count)
        return Skill.allCases.filter { counts[$0] != nil }.sorted { counts[$0, default: 0] > counts[$1, default: 0] }
    }
}
#endif
