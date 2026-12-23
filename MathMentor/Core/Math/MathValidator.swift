import Foundation

/// 调用方只传人工确认版本。题干固定为第 1 行，答案单独提供。
nonisolated struct ConfirmedProblem {
    let question: String
    let steps: [String]
    let finalAnswer: String?

    init(question: String, steps: [String] = [], finalAnswer: String? = nil) {
        self.question = question
        self.steps = steps
        self.finalAnswer = finalAnswer
    }
}

nonisolated enum MathValidator {
    enum Verdict: Equatable {
        case correct, incorrect, incomplete, insufficientEvidence, needsReview, unsupported
    }

    enum Cause: String { case ET02, ET03, ET99 }

    struct Transition {
        let line: Int
        let verdict: Verdict
        let cause: Cause?
        // 只表示此前已有错误，不推断当前错误的因果关系。
        let followsError: Bool
        var validFromStart: Bool? = nil
    }

    struct Report {
        let answer: Verdict
        let process: Verdict
        let transitions: [Transition]
        let directError: Transition?
        var firstError: Transition? { transitions.first { $0.verdict == .incorrect } ?? directError }
    }


    // 在进入批改之前只判题干范围，不把 OCR 解析失败等同于超范围。
    static func identity(_ text:String) -> Bool? {
        guard text.utf8.count <= 512 else { return nil }
        let equation = FormulaText.plain(text).replacingOccurrences(of:"≡",with:"=")
        guard let delta = try? ExtendedMath.delta(equation) else { return nil }
        return delta.terms.isEmpty
    }

    static func isClearlyUnsupported(_ question: String) -> Bool {
        guard question.utf8.count <= 512 else { return false }
        let cleaned = FormulaText.plain(question)
        if ExtendedMath.handles(cleaned) {
            do { _ = try ExtendedMath(cleaned); return false }
            catch Issue.unsupported { return true }
            catch { return false }
        }
        do { _ = try Statement(cleaned) }
        catch Issue.unsupported { return true }
        catch { return false }
        return false
    }

    static func variable(_ text: String) -> String? {
        let letters = Set(text.filter { $0.isASCII && $0.isLetter })
        return letters.count == 1 ? letters.first.map { String($0) } : nil
    }

    static func validate(_ rawInput: ConfirmedProblem, unclearSteps: Set<Int> = [], unclearAnswer: Bool = false) -> Report {
        guard rawInput.steps.count <= 100, ([rawInput.question] + rawInput.steps + [rawInput.finalAnswer ?? ""]).allSatisfy({ $0.utf8.count <= 2048 }) else { return Report(answer:.unsupported, process:.unsupported, transitions:[], directError:nil) }
        let input = ConfirmedProblem(question:FormulaText.plain(rawInput.question), steps:rawInput.steps.map(FormulaText.plain), finalAnswer:rawInput.finalAnswer.map(FormulaText.plain))
        if ExtendedMath.handles(input.question) {
            do { return try ExtendedMath(input.question).check(input,unclearSteps,unclearAnswer) }
            catch { let v = failure(error); return Report(answer:v,process:v,transitions:[],directError:nil) }
        }
        let original: Statement
        do {
            original = try Statement(input.question)
        } catch {
            let verdict = failure(error)
            return Report(answer: verdict, process: verdict, transitions: [], directError: nil)
        }

        let raw = input.finalAnswer ?? ""
        let supplied = !raw.allSatisfy(\.isWhitespace)
        var final: Statement?
        let answer: Verdict
        if unclearAnswer {
            answer = .needsReview
        } else if supplied {
            do {
                let result = try Statement(raw, answerTo: original)
                final = result
                answer = result.value != original.value ? .incorrect : (result.finished ? .correct : .incomplete)
            } catch {
                answer = failure(error)
            }
        } else {
            answer = .incomplete
        }

        var rows: [Transition] = []
        var previous: Statement? = original
        var foundError = false
        func append(_ next: Statement?, line: Int, fallback: Verdict) {
            let status: Verdict
            var cause: Cause?
            if let previous, let next {
                status = previous.value == next.value ? .correct : .incorrect
                if status == .incorrect { cause = previous.cause(of: next) }
            } else {
                status = next == nil ? fallback : .needsReview
            }
            rows.append(Transition(line: line, verdict: status, cause: cause, followsError: foundError, validFromStart: next.map { $0.value == original.value }))
            foundError = foundError || status == .incorrect
            previous = next
        }

        for (index, text) in input.steps.enumerated() {
            if unclearSteps.contains(index) {
                append(nil, line: index + 2, fallback: .needsReview)
                continue
            }
            do {
                let step = try Statement(text, expressionStep: !original.isEquation)
                guard step.isEquation == original.isEquation, !step.isEquation || step.variable == original.variable else { throw Issue.review }
                append(step, line: index + 2, fallback: .needsReview)
            } catch {
                append(nil, line: index + 2, fallback: failure(error))
            }
        }
        // 有书写过程才比较末步与答案。直接作答不假设存在中间推导。
        if supplied && !input.steps.isEmpty {
            append(final, line: input.steps.count + 2, fallback: answer)
        }
        let process: Verdict
        if input.steps.isEmpty { process = .insufficientEvidence }
        else if !unclearSteps.isEmpty { process = .needsReview }
        else if foundError { process = .incorrect }
        else if rows.contains(where: { $0.verdict == .unsupported }) { process = .unsupported }
        else if rows.contains(where: { $0.verdict == .needsReview }) { process = .needsReview }
        else { process = .correct }
        let directError: Transition?
        if input.steps.isEmpty, answer == .incorrect, let final {
            directError = Transition(line: 2, verdict: .incorrect,
                                            cause: original.cause(of: final), followsError: false)
        } else {
            directError = nil
        }
        return Report(answer: answer, process: process, transitions: rows, directError: directError)
    }

    private static func failure(_ error: Error) -> Verdict {
        (error as? Issue) == .unsupported ? .unsupported : .needsReview
    }
}

private nonisolated enum Issue: Error { case review, unsupported }

// 排除 Int64.min，使取负和求绝对值也能安全执行。
private nonisolated struct Fraction: Equatable {
    let n: Int64
    let d: Int64
    static let zero = Fraction(0)
    static let one = Fraction(1)

    private init(_ integer: Int64) { n = integer; d = 1 }

    init(_ a: Int64, _ b: Int64) throws {
        guard b != 0, a != .min, b != .min else { throw Issue.review }
        var x = abs(a), y = abs(b)
        while y != 0 { (x, y) = (y, x % y) }
        n = (b < 0 ? -a : a) / x
        d = abs(b) / x
    }

    private static func checked(_ pair: (Int64, Bool)) throws -> Int64 {
        guard !pair.1, pair.0 != .min else { throw Issue.review }
        return pair.0
    }

    static prefix func - (a: Self) throws -> Self { try Self(-a.n, a.d) }

    static func + (a: Self, b: Self) throws -> Self {
        let x = try checked(a.n.multipliedReportingOverflow(by: b.d))
        let y = try checked(b.n.multipliedReportingOverflow(by: a.d))
        return try Self(checked(x.addingReportingOverflow(y)), checked(a.d.multipliedReportingOverflow(by: b.d)))
    }

    static func * (a: Self, b: Self) throws -> Self {
        try Self(checked(a.n.multipliedReportingOverflow(by: b.n)), checked(a.d.multipliedReportingOverflow(by: b.d)))
    }

    static func / (a: Self, b: Self) throws -> Self { try a * Self(b.d, b.n) }
}

// 排序后的字母串是单项式键，例如 aab 表示 a²b。空串为常数。
private nonisolated struct Polynomial: Equatable {
    var terms: [String:Fraction] = [:]
    var c: Fraction { terms[""] ?? .zero }
    var constant: Bool { terms.keys.allSatisfy(\.isEmpty) }
    static func number(_ f: Fraction) -> Self { Self(terms: f == .zero ? [:] : ["":f]) }
    mutating func merge(_ key: String, _ f: Fraction) throws {
        let sum = try (terms[key] ?? .zero) + f
        terms[key] = sum == .zero ? nil : sum
        guard terms.count <= 128 else { throw Issue.unsupported }
    }
    func adding(_ rhs: Self, subtract: Bool) throws -> Self {
        var out = self
        for (key,f) in rhs.terms { try out.merge(key, subtract ? -f : f) }
        return out
    }
    func times(_ rhs: Self) throws -> Self {
        guard terms.count * rhs.terms.count <= 2048 else { throw Issue.unsupported }
        var out = Self()
        for (k,a) in terms {
            for (j,b) in rhs.terms {
                guard k.count + j.count <= 24 else { throw Issue.unsupported }
                var key = ""
                var coefficient = try a * b
                for ch in (k+j).sorted() {
                    if !ch.isASCII, key.last == ch, let scalar = ch.unicodeScalars.first {
                        key.removeLast()
                        coefficient = try coefficient * Fraction(Int64(scalar.value) - 0xF0000,1)
                    } else { key.append(ch) }
                }
                try out.merge(key,coefficient)
            }
        }
        return out
    }
    func negated() throws -> Self { try Self().adding(self, subtract:true) }
}

private nonisolated struct Statement {
    let text: String
    let value: Polynomial
    let variable: String?
    let finished: Bool
    let isEquation: Bool

    init(_ source: String, answerTo original: Statement? = nil, expressionStep: Bool = false) throws {
        guard source.utf8.count <= 512 else { throw Issue.review }
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw Issue.review }
        if trimmed.contains(where: { $0.isNewline || ";；。？<>≤≥≠".contains($0) || $0.unicodeScalars.contains { $0.properties.isIdeographic } }) {
            throw Issue.unsupported
        }
        var normalized = ""
        var gap = false
        for ch in trimmed {
            if ch.isWhitespace { gap = true; continue }
            if gap && ((ch.isNumber && normalized.last?.isNumber == true) || ch == "." || normalized.last == ".") { throw Issue.review }
            gap = false
            switch ch {
            case "×", "·", "⋅", "＊": normalized.append("*")
            case "−", "－", "–": normalized.append("-")
            case "÷", "／", "⁄": normalized.append("/")
            case "（", "[", "【": normalized.append("(")
            case "）", "]", "】": normalized.append(")")
            case "＝": normalized.append("=")
            case "＋": normalized.append("+")

            default: normalized.append(ch)
            }
        }
        let powers = Array("⁰¹²³⁴⁵⁶⁷⁸⁹")
        var exponent = false
        let input = normalized
        normalized = ""
        for ch in input {
            if let n = powers.firstIndex(of: ch) {
                if !exponent { normalized += "^" }
                normalized += String(n)
                exponent = true
            } else if ch == "⁻" {
                normalized += "^-"
                exponent = true
            } else {
                if exponent && ch.isNumber { throw Issue.review }
                normalized.append(ch); exponent = false
            }
        }
        if (expressionStep || original?.isEquation == false) && normalized.first == "=" { normalized.removeFirst() }
        if original?.isEquation == true && !normalized.contains("=") {
            normalized = (original?.variable ?? "") + "=" + normalized
        }
        text = normalized
        let sides = normalized.components(separatedBy: "=")
        guard sides.count <= 2 else { throw Issue.unsupported }
        isEquation = sides.count == 2
        if let original, original.isEquation != isEquation { throw Issue.review }
        var leftParser = Parser(sides[0])
        let lhs = try leftParser.parse()
        variable = MathValidator.variable(normalized)
        if isEquation {
            guard let name = variable else { throw Issue.unsupported }
            if let original, name != original.variable || sides[0] != name || sides[1].contains(name) { throw Issue.review }
            var right = Parser(sides[1])
            let rhs = try right.parse()
            guard (Array(lhs.terms.keys) + Array(rhs.terms.keys)).allSatisfy({ $0.count <= 1 }) else { throw Issue.unsupported }
            let delta = try lhs.adding(rhs, subtract:true)
            guard let coefficient = delta.terms[name] else { throw Issue.review }
            value = try .number((-delta.c) / coefficient)
            finished = right.simplified
        } else {
            value = lhs
            finished = leftParser.simplified
        }
    }

    func cause(of next: Self) -> MathValidator.Cause {
        // 只识别两个有符号整数的乘积与符号相反的数值结果。
        let factor = #"(?:-?[0-9]+|\(-?[0-9]+\))"#
        if !isEquation,
           text.range(of: "^" + factor + "\\*" + factor + "$", options: .regularExpression) != nil,
           next.text.range(of: "^" + factor + "$", options: .regularExpression) != nil,
           let opposite = try? value.negated(), opposite == next.value {
            return .ET02
        }
        // 常数加一个负乘积，下一行仅把该乘积变成正数。
        if !isEquation, value.constant, next.value.constant,
           let plus = text.firstIndex(of:"+"), let other = next.text.firstIndex(of:"+"),
           text[..<plus] == next.text[..<other],
           let base = try? Statement(String(text[..<plus])), base.value.constant,
           text[text.index(after:plus)...].range(of:#"^\(?-\d+(?:\.\d+)?\*\|-?\d+(?:\.\d+)?\|\)?$"#,options:.regularExpression) != nil,
           let term = try? value.c + (-base.value.c), term.n < 0,
           let flipped = try? base.value.c + (-term), flipped == next.value.c { return .ET02 }
        // 仅在 k(ax ± b) → kax ± b 且其余部分不变时归因。
        if let open = text.firstIndex(of: "("), let close = text.firstIndex(of: ")"), open < close,
           let k = Int64(String(text[..<open]).trimmingCharacters(in: CharacterSet(charactersIn: "*"))),
           k != 1, k != 0 {
            let inside = text[text.index(after: open)..<close]
            if let variable, let x = inside.firstIndex(where: { String($0) == variable }) {
                let prefix = String(inside[..<x])
                let rest = inside[inside.index(after: x)...]
                if let a = Int64(prefix.isEmpty ? "1" : prefix),
                   let b = Int64(rest), b != 0 {
                    let (product, overflow) = k.multipliedReportingOverflow(by: a)
                    if !overflow && next.text == "\(product)\(variable)" + rest + text[text.index(after: close)...] {
                        return .ET03
                    }
                }
            }
        }
        return .ET99
    }
}

private nonisolated struct Parser {
    private let chars: [Character]
    private var i = 0
    init(_ text: String) { chars = Array(text) }
    private var current: Character? { i < chars.count ? chars[i] : nil }

    var simplified = true
    private var absoluteDepth = 0
    var letter: Bool { current?.isASCII == true && current?.isLetter == true }

    mutating func parse() throws -> Polynomial {
        let value = try sum()
        guard current == nil else { throw Issue.review }
        return value
    }

    private mutating func sum() throws -> Polynomial {
        var result = try product()
        while current == "+" || current == "-" {
            let minus = current == "-"
            i += 1
            let rhs = try product()
            if !Set(result.terms.keys).isDisjoint(with: rhs.terms.keys) || rhs.terms.isEmpty || result.terms.isEmpty { simplified = false }
            result = try result.adding(rhs, subtract:minus)
        }
        return result
    }

    private mutating func product() throws -> Polynomial {
        var result = try factor()
        var divided = false
        while current == "*" || current == "/" || current == "(" || letter || current == "√" || (current == "|" && absoluteDepth == 0) {
            let op = current
            if op == "*" || op == "/" { i += 1 }
            else if divided { throw Issue.review }
            let rhs = try factor()
            if op == "/" {
                if divided { throw Issue.review }
                guard rhs.constant else { throw Issue.unsupported }
                result = try result.times(.number(.one / rhs.c))
            } else {
                if (op == "*" && !(rhs.hasRadical && result.constant)) || (op == "(" && rhs.constant) || result.terms.count > 1 || rhs.terms.count > 1 ||
                    result.terms.keys.contains(where: { key in rhs.terms.keys.contains { !Set(key).isDisjoint(with:$0) } }) {
                    simplified = false
                }
                result = try result.times(rhs)
            }
            divided = op == "/"
        }
        return result
    }

    private mutating func digits() -> String {
        let start = i
        while let ch = current, ch.isASCII && ch.isNumber { i += 1 }
        return String(chars[start..<i])
    }

    private mutating func factor() throws -> Polynomial {
        let negative = current == "-"
        if negative || current == "+" { i += 1 }
        var result: Polynomial
        if current == "√" {
            i += 1
            let radicand: Polynomial
            if current == "(" {
                i += 1
                radicand = try sum()
                guard current == ")" else { throw Issue.review }
                i += 1
            } else {
                let whole = digits()
                var decimal = ""
                if current == "." { i += 1; decimal = digits(); guard !decimal.isEmpty else { throw Issue.review } }
                guard let n = Int64(whole+decimal), decimal.count <= 18,
                      let d = Int64("1"+String(repeating:"0",count:decimal.count)) else { throw Issue.unsupported }
                radicand = try .number(Fraction(n,d))
            }
            guard radicand.constant else { throw Issue.unsupported }
            result = try .root(radicand.c)
            if result.constant || result.terms.values.first != .one { simplified = false }
        } else if current == "(" || current == "|" {
            let absolute = current == "|"
            if absolute { absoluteDepth += 1 }
            i += 1
            result = try sum()
            guard current == (absolute ? "|" : ")") else { throw Issue.review }
            i += 1
            if absolute {
                absoluteDepth -= 1
                simplified = false
                if try result.isNegative() { result = try result.negated() }
            }
        } else if letter, let ch = current {
            result = Polynomial(terms:[String(ch):.one])
            i += 1
        } else {
            let whole = digits()
            var decimal = ""
            if current == "." {
                i += 1
                decimal = digits()
                guard !decimal.isEmpty, decimal.count <= 18 else { throw Issue.review }
            }
            guard let n = Int64(whole + decimal), let d = Int64("1" + String(repeating:"0",count:decimal.count)) else { throw Issue.review }
            result = try .number(Fraction(n,d))
        }
        if current == "^" {
            i += 1
            let wrapped = current == "("
            if wrapped { i += 1 }
            let inverse = current == "-"
            if inverse || current == "+" { i += 1 }
            guard let n = Int(digits()), n <= 24 else { throw Issue.unsupported }
            if wrapped {
                guard current == ")" else { throw Issue.unsupported }
                i += 1
            }
            guard current != ".", current != "^", n > 0 || !result.terms.isEmpty else { throw Issue.unsupported }
            if result.constant || result.terms.count > 1 || result.terms.keys.contains(where: { $0.count > 1 }) || result.terms.values.contains(where: { $0 != .one }) || n < 2 { simplified = false }
            if inverse {
                guard result.constant else { throw Issue.unsupported }
                result = try .number(.one / result.c)
            }
            let base = result
            result = .number(.one)
            for _ in 0..<n { result = try result.times(base) }
        }
        return try negative ? result.negated() : result
    }
}

#if DEBUG
// 仅供模拟辅导主动展开解析，复用批改器的精确运算和语法边界。
extension MathValidator {
    static func demoExplanation(_ question: String) -> String {
        func number(_ value: Fraction) -> String {
            value.d == 1 ? "\(value.n)" : "\(value.n)/\(value.d)"
        }
        func expanded(_ value: Polynomial) -> String {
            let parts = value.terms.keys.sorted().map { key in number(value.terms[key]!) + key }
            return parts.isEmpty ? "0" : parts.joined(separator:"+").replacingOccurrences(of:"+-",with:"-")
        }
        do {
            let original = try Statement(question)
            guard original.isEquation else {
                return "原式 \(question)\n先算括号和乘除，再分别合并一次项与常数项，得到 \(expanded(original.value))。"
            }
            let sides = original.text.components(separatedBy: "=")
            var left = Parser(sides[0])
            var right = Parser(sides[1])
            let lhs = try left.parse()
            let rhs = try right.parse()
            let delta = try lhs.adding(rhs, subtract: true)
            guard let name = original.variable, let coefficient = delta.terms[name] else { throw Issue.review }
            let constant = try -delta.c
            return """
            原题 \(question)
            去括号并分别化简两边，得到 \(expanded(lhs))=\(expanded(rhs))。
            把含 \(name) 的项移到左边，常数项移到右边，得到 \(number(coefficient))\(name)=\(number(constant))。
            两边同除以 \(number(coefficient))，得到 \(name)=\(number(original.value.c))。
            """
        } catch {
            return "当前题目需要复核，暂不提供推导。"
        }
    }
}
#endif

// 根式以平方自由素因子为基，键中私用区字符只在内存计算中使用，永不写入原稿。
private extension Polynomial {
    // 对 a+b√d 只在符号相反时比较平方，避免浮点近似。
    nonisolated func isNegative() throws -> Bool {
        if constant { return c.n < 0 }
        var radical = self
        radical.terms[""] = nil
        guard radical.terms.count == 1, let (key,b) = radical.terms.first,
              key.allSatisfy({ !$0.isASCII }) else { throw Issue.unsupported }
        if c.n == 0 || (c.n < 0) == (b.n < 0) { return b.n < 0 }
        let square = try radical.times(radical)
        guard square.constant else { throw Issue.unsupported }
        let delta = try c * c + (-square.c)
        return delta.n > 0 ? c.n < 0 : b.n < 0
    }
    nonisolated var hasRadical: Bool { terms.keys.contains { $0.contains { !$0.isASCII } } }
    nonisolated static func root(_ f:Fraction) throws -> Self {
        guard f.n >= 0 else { throw Issue.review }
        if f.n == 0 { return .number(.zero) }
        let (product, overflow) = f.n.multipliedReportingOverflow(by:f.d)
        guard !overflow, product <= 100_000_000 else { throw Issue.unsupported }
        var remaining = product, factor:Int64 = 2, outside:Int64 = 1
        var key = ""
        func symbol(_ prime:Int64) throws -> Character {
            guard prime < 65534, let scalar = UnicodeScalar(Int(prime)+0xF0000) else { throw Issue.unsupported }
            return Character(scalar)
        }
        while factor * factor <= remaining {
            while remaining % (factor * factor) == 0 {
                remaining /= factor * factor
                outside *= factor
            }
            if remaining % factor == 0 {
                key.append(try symbol(factor))
                remaining /= factor
            }
            factor += 1
        }
        if remaining > 1 { key.append(try symbol(remaining)) }
        return try Self(terms:[key:Fraction(outside,f.d)])
    }
}

nonisolated enum MathDomain: String {
    case expression = "运算与化简", factor = "因式分解", linear = "一元一次方程", system = "方程组"
    case parameter = "含参数的一元二次方程", unclassified = "待分类"
    case quadratic = "一元二次方程", inequality = "不等式", proof = "证明与推理", symbolic = "含符号指数"
    static func classify(_ raw:String) -> Self {
        let q = FormulaText.plain(raw).replacingOccurrences(of:"＜",with:"<").replacingOccurrences(of:"＞",with:">")
        if ["求证","证明","反例","任意","存在","恒等","整除","奇数","偶数","∀","∃","≡"].contains(where:q.contains) { return .proof }
        if q.contains("因式分解") || q.contains("分解因式") { return .factor }
        if q.range(of:#"\^\s*[\(\{]?\s*[a-zA-Z]"#,options:.regularExpression) != nil { return .symbolic }
        if q.contains(where:{"<>≥≤".contains($0)}) { return .inequality }
        if q.filter({ "=＝".contains($0) }).count > 1 { return .system }
        if q.contains("=") || q.contains("＝") {
            // 只剥离提问用语用于分类，原式及本地求解范围不变。
            let body = q.replacingOccurrences(of:#"^\s*(?:试)?(?:讨论|判断|分析|求解)\s*(?:方程)?\s*[:：]?"#,with:"",options:.regularExpression)
                .replacingOccurrences(of:#"[，,\s]*(?:是否有(?:实数)?解|有解吗)?[？?。\s]*$"#,with:"",options:.regularExpression)
            let expression = ExtendedMath.clean(body)
            guard expression.utf8.count <= 1024, let p = try? ExtendedMath.delta(expression) else { return .unclassified }
            if let variable = MathValidator.variable(expression) {
                guard p.terms.keys.allSatisfy({ $0.isEmpty || $0 == variable || $0 == variable+variable }) else { return .unclassified }
                return p.terms[variable+variable] != nil ? .quadratic : .linear
            }
            let variables = Set(expression.filter { $0.isASCII && $0.isLetter })
            let squared = variables.filter { p.terms[String(repeating:String($0),count:2)] != nil }
            if variables.count == 2, squared.count == 1, let unknown = squared.first,
               p.terms.keys.allSatisfy({ $0.count <= 2 }),
               p.terms.keys.contains(where:{ $0.contains(where:{ $0 != unknown }) }),
               q.contains("讨论") || q.contains("是否有") || (unknown == "x" && variables.contains("a")) {
                return .parameter
            }
            return .unclassified
        }
        return .expression
    }
}

private nonisolated struct Bounds: Equatable {
    struct End: Equatable { let value:Fraction; let inclusive:Bool }
    var lower:End?
    var upper:End?
    var impossible = false
    mutating func include(_ left:String,_ op:String,_ right:String,_ variable:String) throws {
        let p = try ExtendedMath.delta(left+"="+right)
        guard p.terms.keys.allSatisfy({ $0.isEmpty || $0 == variable }) else { throw Issue.unsupported }
        let a = p.terms[variable] ?? .zero
        let inclusive = op == "≤" || op == "≥"
        let greater = op == ">" || op == "≥"
        if a == .zero {
            if p.c.n == 0 ? !inclusive : ((p.c.n > 0) != greater) { impossible = true }
            return
        }
        let end = try End(value:(-p.c)/a,inclusive:inclusive)
        let isLower = greater == (a.n > 0)
        if let old = isLower ? lower : upper {
            let diff = try end.value + (-old.value)
            if diff.n == 0 ? inclusive : ((diff.n > 0) != isLower) { return }
        }
        if isLower { lower = end } else { upper = end }
        if let lower, let upper {
            let gap = try upper.value + (-lower.value)
            if gap.n < 0 || (gap.n == 0 && !(lower.inclusive && upper.inclusive)) { impossible = true }
        }
    }
}

private nonisolated enum Solution: Equatable {
    case empty, all, roots([Polynomial]), pair(Fraction,Fraction), line([Fraction]), interval(Bounds), expression(Polynomial)
    func equivalent(_ other:Self) -> Bool {
        if case .roots(let a) = self, case .roots(let b) = other {
            return a.allSatisfy(b.contains) && b.allSatisfy(a.contains)
        }
        return self == other
    }
}

private nonisolated struct ExtendedMath {
    typealias V = MathValidator.Verdict
    let kind:MathDomain
    let names:[String]
    let expected:Solution

    static func clean(_ raw:String) -> String {
        var s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        for (a,b) in [("＝","="),("－","-"),("−","-"),(">=","≥"),("<=","≤"),("＜","<"),("＞",">"),("；",";"),("，",","),("或",","),("且",";"),("∪",","),("₁","1"),("₂","2")] {
            s = s.replacingOccurrences(of:a,with:b)
        }
        return s.replacingOccurrences(of:#"^(?:解方程组|解不等式组|解不等式|解方程|因式分解|分解因式|解集为|解为|∴|所以|⇒|⇔)\s*[:：]?\s*"#,with:"",options:.regularExpression)
            .replacingOccurrences(of:#"\s*[\n;]\s*"#,with:";",options:.regularExpression)
            .trimmingCharacters(in:CharacterSet(charactersIn:"{} "))
    }

    static func handles(_ raw:String) -> Bool {
        if raw.contains(where:{"<>≥≤＜＞".contains($0)}) || raw.contains("因式") || raw.hasPrefix("解方程") { return true }
        guard raw.contains("=") || raw.contains("＝") else { return false }
        return raw.contains("√") || (try? Statement(raw)) == nil
    }

    static func polynomial(_ s:String) throws -> Polynomial {
        guard !s.contains("="), !s.contains("＝") else { throw Issue.review }
        return try Statement(s).value
    }
    static func delta(_ s:String) throws -> Polynomial {
        let parts = s.components(separatedBy:"=")
        guard parts.count == 2 else { throw Issue.review }
        return try polynomial(parts[0]).adding(polynomial(parts[1]),subtract:true)
    }
    static func split(_ s:String) -> [String] {
        s.components(separatedBy:CharacterSet(charactersIn:",;")).map { $0.trimmingCharacters(in:.whitespaces) }
    }
    init(_ raw:String) throws {
        guard raw.utf8.count <= 1024 else { throw Issue.unsupported }
        let q = Self.clean(raw)
        let k = MathDomain.classify(raw)
        if k == .inequality && raw.contains(where: { "或∪".contains($0) }) { throw Issue.unsupported }
        let vars = Set(q.filter { $0.isASCII && $0.isLetter }).sorted().map { String($0) }
        kind = k
        names = vars
        switch k {
        case .factor: expected = .expression(try Self.polynomial(q))
        case .system:
            guard vars.count == 2, Self.split(q).count == 2 else { throw Issue.unsupported }
            expected = try Self.system(q,vars)
        case .inequality:
            guard vars.count == 1 else { throw Issue.unsupported }
            expected = try Self.interval(q,vars[0])
        case .linear,.quadratic,.unclassified:
            guard vars.count == 1 else { throw Issue.unsupported }
            expected = try Self.equation(q,vars[0])
        default: throw Issue.unsupported
        }
    }

    static func equation(_ s:String,_ x:String) throws -> Solution {
        let p = try delta(s)
        guard p.terms.keys.allSatisfy({ $0.isEmpty || $0 == x || $0 == x+x }) else { throw Issue.unsupported }
        let b = p.terms[x] ?? .zero
        guard let a = p.terms[x+x] else {
            if b == .zero { return p.c == .zero ? .all : .empty }
            return try .roots([.number((-p.c)/b)])
        }
        let disc = try b*b + (-(Fraction(4,1)*a*p.c))
        if disc.n < 0 { return .empty }
        let divisor = try Fraction(2,1)*a
        let center = try Polynomial.number((-b)/divisor)
        if disc == .zero { return .roots([center]) }
        let distance = try Polynomial.root(disc).times(.number(.one/divisor))
        return try .roots([center.adding(distance,subtract:false),center.adding(distance,subtract:true)])
    }

    static func system(_ s:String,_ vars:[String]) throws -> Solution {
        let rows = split(s)
        guard rows.count == 2 else { throw Issue.review }
        let x = vars[0], y = vars[1]
        let p = try delta(rows[0]), q = try delta(rows[1])
        guard [p,q].allSatisfy({ $0.terms.keys.allSatisfy { $0.isEmpty || $0 == x || $0 == y } }) else { throw Issue.unsupported }
        let a = p.terms[x] ?? .zero, b = p.terms[y] ?? .zero, c = try -p.c
        let d = q.terms[x] ?? .zero, e = q.terms[y] ?? .zero, f = try -q.c
        let det = try a*e + (-(b*d))
        let dx = try c*e + (-(b*f))
        let dy = try a*f + (-(c*d))
        if det != .zero { return try .pair(dx/det,dy/det) }
        if dx != .zero || dy != .zero || (a == .zero && b == .zero && c != .zero) || (d == .zero && e == .zero && f != .zero) { return .empty }
        for row in [[a,b,c],[d,e,f]] {
            if let pivot = row.prefix(2).first(where: { $0 != .zero }) { return .line(try row.map { try $0/pivot }) }
        }
        return .all
    }

    static func interval(_ s:String,_ x:String) throws -> Solution {
        var bounds = Bounds()
        for line in split(s) {
            let ops = line.filter { "<>≤≥".contains($0) }
            let sides = line.components(separatedBy:CharacterSet(charactersIn:"<>≤≥"))
            guard (1...2).contains(ops.count) else { throw Issue.review }
            for (i,op) in ops.enumerated() { try bounds.include(sides[i],String(op),sides[i+1],x) }
        }
        if bounds.impossible { return .empty }
        if bounds.upper == nil && bounds.lower == nil { return .all }
        return .interval(bounds)
    }

    func decode(_ raw:String, final:Bool) throws -> Solution {
        guard raw.utf8.count <= 1024 else { throw Issue.unsupported }
        let s = Self.clean(raw)
        let compact = s.filter { !$0.isWhitespace }
        if kind == .factor { return try .expression(Self.polynomial(s.first == "=" ? String(s.dropFirst()) : s)) }
        if names.count == 1, compact == names[0]+"∈ℝ" { return .all }
        if ["无解","无实根","无实数根","∅","空集"].contains(compact) { return .empty }
        if ["无穷多解","有无穷多解","无限多解","任意实数","全体实数","ℝ"].contains(compact) {
            if case .line = expected, final && compact.contains("多解") { return expected }
            return .all
        }
        if kind == .inequality {
            guard !raw.contains(where: { "或∪".contains($0) }) else { throw Issue.unsupported }
            return try Self.interval(s,names[0])
        }
        if kind == .system {
            if !final && Self.split(s).count == 1 {
                // 单行消元式只检查是否为当前线性系统的必要推论，不当作完整解集。
                guard case .pair(let x,let y) = expected else { throw Issue.review }
                let p = try Self.delta(s)
                guard p.terms.keys.allSatisfy({ $0.isEmpty || names.contains($0) }) else { throw Issue.unsupported }
                let residual = try (p.terms[names[0]] ?? .zero)*x + (p.terms[names[1]] ?? .zero)*y + p.c
                return residual == .zero ? expected : .empty
            }
            if final {
                let pieces = Self.split(s)
                guard pieces.count == 2 else { throw Issue.review }
                var numbers:[String:Fraction] = [:]
                for piece in pieces {
                    let pair = piece.components(separatedBy:"=")
                    guard pair.count == 2 else { throw Issue.review }
                    let name = pair[0].trimmingCharacters(in:.whitespaces)
                    let value = try Self.polynomial(pair[1])
                    guard names.contains(name), value.constant else { throw Issue.review }
                    numbers[name] = value.c
                }
                guard let x = numbers[names[0]], let y = numbers[names[1]] else { throw Issue.review }
                return .pair(x,y)
            }
            return try Self.system(s,names)
        }
        let x = names[0]
        if !final && compact.hasPrefix("Δ=") { throw Issue.unsupported }
        if !final && !s.contains(",") && !s.contains("±") && !s.contains(";") && !compact.hasPrefix(x+"=") {
            return try Self.equation(s,x)
        }
        var roots:[Polynomial] = []
        for piece in Self.split(s) {
            let parts = piece.components(separatedBy:"=")
            guard parts.count <= 2, let rhs = parts.last else { throw Issue.review }
            if parts.count == 2 {
                let name = parts[0].filter { !$0.isWhitespace }
                guard [x,x+"1",x+"2",x+"_1",x+"_2"].contains(name) else { throw Issue.review }
            }
            let signs = rhs.contains("±") ? ["+","-"] : ["+"]
            for sign in signs {
                let value = try Self.polynomial(rhs.replacingOccurrences(of:"±",with:sign))
                guard value.terms.keys.allSatisfy({ !$0.contains(where:\.isASCII) }) else { throw Issue.review }
                roots.append(value)
            }
        }
        return .roots(roots)
    }

    func check(_ input:ConfirmedProblem,_ unclear:Set<Int>,_ uncertain:Bool) -> MathValidator.Report {
        var previous:Solution? = expected
        var rows = [MathValidator.Transition]()
        var found = false
        func append(_ next:Solution?,_ line:Int,_ fallback:V) {
            let v:V
            if let previous,let next { v = previous.equivalent(next) ? .correct : .incorrect }
            else { v = next == nil ? fallback : .needsReview }
            rows.append(.init(line:line,verdict:v,cause:v == .incorrect ? .ET99 : nil,followsError:found,validFromStart:next.map { $0.equivalent(expected) }))
            found = found || v == .incorrect
            previous = next
        }
        for (i,step) in input.steps.enumerated() {
            if unclear.contains(i) { append(nil,i+2,.needsReview); continue }
            do {
                if kind == .system && Self.split(Self.clean(step)).count == 1 {
                    let consequence = try decode(step,final:false)
                    let valid = consequence.equivalent(expected)
                    rows.append(.init(line:i+2,verdict:valid ? .correct : .incorrect,cause:valid ? nil : .ET99,followsError:found,validFromStart:valid))
                    found = found || !valid
                    if !valid { previous = nil }
                } else { append(try decode(step,final:false),i+2,.needsReview) }
            }
            catch { append(nil,i+2,(error as? Issue) == .unsupported ? .unsupported : .needsReview) }
        }
        let raw = input.finalAnswer?.trimmingCharacters(in:.whitespacesAndNewlines) ?? ""
        var final:Solution?
        var answer:V = uncertain ? .needsReview : .incomplete
        if !raw.isEmpty && !uncertain {
            do {
                let solution = try decode(raw,final:true)
                final = solution
                answer = expected.equivalent(solution) ? .correct : .incorrect
                if kind == .factor, answer == .correct, !Self.productForm(Self.clean(raw)) { answer = .incomplete }
            } catch {
                answer = (error as? Issue) == .unsupported ? .unsupported : .needsReview
                if kind == .system, Self.split(raw).count == 1, case .pair = expected,
                   let partial = try? decode(raw,final:false), partial.equivalent(expected) { answer = .incomplete }
            }
        }
        if !raw.isEmpty && !input.steps.isEmpty && (final != nil || answer != .incomplete) { append(final,input.steps.count+2,answer) }
        let process:V = input.steps.isEmpty ? .insufficientEvidence : found ? .incorrect :
            rows.contains(where:{$0.verdict == .unsupported}) ? .unsupported :
            rows.contains(where:{$0.verdict == .needsReview}) ? .needsReview : .correct
        let direct:MathValidator.Transition? = input.steps.isEmpty && answer == .incorrect ?
            .init(line:2,verdict:.incorrect,cause:.ET99,followsError:false) : nil
        return .init(answer:answer,process:process,transitions:rows,directError:direct)
    }

    static func productForm(_ s:String) -> Bool {
        var depth = 0
        let text = s.filter { !$0.isWhitespace }
        for (i,ch) in text.enumerated() {
            if ch == "(" { depth += 1 }
            if ch == ")" { depth -= 1 }
            if depth == 0 && i > 0 && "+-−".contains(ch) { return false }
        }
        return text.contains("(") && (text.contains(")(") || text.contains(")^") || text.contains(")²") ||
            text.firstIndex(of:"(").map { let prefix = text[..<$0]; return !["","1","-","+","1*"].contains(String(prefix)) } == true)
    }
}

// 只读展示适配。使用既有精确结果，候选必须再经原验证器核验。
extension MathValidator {
    nonisolated static func displayAnswer(_ question:String) -> String? {
        guard question.utf8.count <= 512 else { return nil }
        func number(_ f:Fraction) -> String {
            if f.d == 1 { return String(f.n) }
            if (1000 % f.d) == 0 {
                let thousandths = abs(f.n % f.d) * (1000 / f.d)
                var decimal = String(1000 + thousandths).dropFirst()
                while decimal.last == "0" { decimal = decimal.dropLast() }
                return (f.n < 0 ? "-" : "") + String(abs(f.n / f.d)) + "." + decimal
            }
            return "\(f.n)/\(f.d)"
        }
        func polynomial(_ p:Polynomial) -> String {
            guard !p.terms.isEmpty else { return "0" }
            var result:[String] = []
            let keys = p.terms.keys.sorted { (a:String,b:String) -> Bool in
                if a.count == b.count { return a < b }
                return a.count > b.count
            }
            for key in keys {
                var value = number(p.terms[key] ?? .zero)
                if !key.isEmpty {
                    if value == "1" { value = "" }
                    if value == "-1" { value = "-" }
                }
                var letters = ""
                var root:Int64 = 1
                for ch in key {
                    if ch.isASCII { letters.append(ch) }
                    else if let scalar = ch.unicodeScalars.first {
                        let (v,overflow) = root.multipliedReportingOverflow(by:Int64(scalar.value)-0xF0000)
                        if overflow { return "" }
                        root = v
                    }
                }
                result.append(value + letters + (root > 1 ? "√" + String(root) : ""))
            }
            return result.joined(separator:"+").replacingOccurrences(of:"+-",with:"-")
        }
        let candidate:String
        do {
            let q = FormulaText.plain(question)
            if MathDomain.classify(q) == .expression {
                candidate = polynomial(try Statement(q).value)
            } else {
                let math = try ExtendedMath(q)
                let x = math.names.first ?? ""
                switch math.expected {
                case .roots(let roots): candidate = roots.map { x+"="+polynomial($0) }.joined(separator:",")
                case .empty: candidate = "无解"
                case .all: candidate = "无穷多解"
                case .pair(let a,let b): candidate = x+"="+number(a)+","+(math.names.last ?? "")+"="+number(b)
                case .interval(let bounds):
                    let left = bounds.lower.map { number($0.value)+($0.inclusive ? "≤":"<") } ?? ""
                    let right = bounds.upper.map { ($0.inclusive ? "≤":"<")+number($0.value) } ?? ""
                    candidate = left+x+right
                default: return nil
                }
            }
        } catch { return nil }
        guard validate(ConfirmedProblem(question:question,finalAnswer:candidate)).answer == .correct else { return nil }
        return candidate
    }
}
