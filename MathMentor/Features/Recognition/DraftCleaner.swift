#if os(iOS)
import Foundation

// 索引始终指向 Vision 原文，删除或重排步骤后也不重新编号。
nonisolated struct OCRLine: Equatable, Sendable {
    let number: Int
    let text: String
    let warning: String?
    let uncertainTail: Bool
    var lowConfidence = false
    var cloudDoubt: String? = nil
}

nonisolated struct OCRDraft: Sendable {
    let question: OCRLine
    let steps: [OCRLine]
    let answer: OCRLine?
    let candidate: Bool
}

nonisolated enum DraftCleaner {
    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    static func clean(_ text: String, question: Bool) -> String {
        var value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if question {
            // Vision 有时吞掉编号后的空格。仅当尾部也有排版标点且紧跟显式系数时处理。
            let joinedNumber = #"^[（(][0-9０-９]+[）)](?=[0-9０-９]+[（(][^=＝]+[=＝].*[；;：:]$)"#
            value = value.replacingOccurrences(of: joinedNumber, with: "", options: .regularExpression)
            // 括号里的数可能是因数。小数点后紧跟数字时不能当作题号。
            value = value.replacingOccurrences(
                of: #"^(?:第\s*[0-9]+\s*题[：:]?|[（(][0-9０-９]+[）)]\s+(?=[0-9０-９]+[（(][^\r\n]*[=＝])|[0-9０-９]+(?:、|[.．](?![0-9０-９])))\s*(?=\S)"#,
                with: "", options: .regularExpression)
        }
        value = value.replacingOccurrences(of: #"^(?:解|解答|解题过程)\s*[:：]\s*"#,
                                           with: "", options: .regularExpression)
        value = value.replacingOccurrences(of: #"(?:[。，,；;：:]|(?<![0-9])[．.])+\s*$"#, with: "", options: .regularExpression)
        // 不把 O/I/l 转成数字，不将 x 推测成乘号，不合并空格分开的数字。
        return value.map { c -> String in
            switch c {
            case "（": return "("
            case "）": return ")"
            case "−", "－": return "-"
            case "＋": return "+"
            case "＝": return "="
            case "×", "＊", "⋅": return "*"
            case "／", "⁄": return "/"
            case "ｘ", "Ｘ", "X": return "x"
            case "０"..."９": return c.wholeNumberValue.map(String.init) ?? String(c)
            default: return String(c)
            }
        }.joined().trimmingCharacters(in: .whitespaces)
    }

    static func structuralWarning(_ text: String, checkEquality: Bool) -> String? {
        if FormulaText.ambiguousDivision(text) { return "连续除法的分组不清，请用括号标明完整分数。" }
        if checkEquality && text.filter({ $0 == "=" }).count != 1 {
            return "等号可能缺失或重复，请对照原图。"
        }
        if matches(text, #"([=+\-*/]\s*$|[+*/-]\s*=|=\s*[*/]|[0-9]\s+[0-9]|[a-zA-Z)]\s*[0-9]|[?？□_二ーメ]|[OoIl](?=[0-9]))"#) {
            return "可能缺少数字或符号，请核对原图。"
        }
        return nil
    }

    static func isEquationAnswer(_ text: String) -> Bool {
        matches(clean(text, question: false), #"^[a-zA-Z]\s*=\s*[+-]?\s*[0-9]+(?:\.[0-9]+)?(?:\s*/\s*[0-9]+)?$"#)
    }

    static func make(_ raw: [String], lowConfidence: Set<Int> = []) throws -> OCRDraft {
        var rows: [(number: Int, text: String)] = []
        for (i, original) in raw.enumerated() {
            let trimmed = original.trimmingCharacters(in: .whitespacesAndNewlines)
            if matches(trimmed, #"^(第\s*\d+\s*页|页码[：: ]*\d+|[Pp]age\s+\d+|姓名[：:].*|日期[：:].*)$"#) { continue }
            let value = clean(trimmed, question: rows.isEmpty)
            if !value.isEmpty { rows.append((i+1, value)) }
        }
        guard let first = rows.first else { throw RecognitionFailure.empty }
        let domain = MathDomain.classify(first.text)
        if domain == .proof || domain == .symbolic || domain == .inequality || domain == .system || domain == .quadratic {
            let lines = rows.map { OCRLine(number:$0.number,text:$0.text,warning:nil,uncertainTail:false,lowConfidence:lowConfidence.contains($0.number)) }
            var steps = Array(lines.dropFirst())
            var answer:OCRLine?
            if let last = steps.last, matches(last.text,#"^(答|答案|结论|最终答案)\s*[:：]"#) {
                let text = last.text.replacingOccurrences(of:#"^(答|答案|结论|最终答案)\s*[:：]\s*"#,with:"",options:.regularExpression)
                answer = OCRLine(number:last.number,text:text,warning:nil,uncertainTail:false)
                steps.removeLast()
            }
            return OCRDraft(question:lines[0],steps:steps,answer:answer,candidate:false)
        }
        let variable = MathValidator.variable(first.text)
        let equation = variable != nil && first.text.filter({ $0 == "=" }).count == 1
        let expectsEquality = equation || rows.dropFirst().contains { MathValidator.variable($0.text) != nil && $0.text.contains("=") }
        let number = #"[+-]?\s*[0-9]+(?:\.[0-9]+)?(?:\s*/\s*[0-9]+)?"#
        func line(_ n: Int, _ text: String, checkEquality: Bool, tail: Bool = false) -> OCRLine {
            var reason: String?
            if tail { reason = "末行待确认，请核对字符，并选择答案或步骤。" }
            else if let structural = structuralWarning(text, checkEquality: checkEquality) { reason = structural }
            
            return OCRLine(number: n, text: text, warning: reason, uncertainTail: tail, lowConfidence: lowConfidence.contains(n))
        }
        let question = line(first.number, first.text, checkEquality: expectsEquality)
        var steps: [OCRLine] = []
        var answer: OCRLine?
        var candidate = false
        for row in rows.dropFirst() {
            let text = row.text
            if row.number == rows.last?.number {
                if let label = text.range(of: #"^(答案|答|最终答案)\s*[:：]\s*"#, options: .regularExpression) {
                    let value = String(text[label.upperBound...])
                    let uncertain = value.isEmpty || (equation && !matches(value, #"^(?:[a-zA-Z]\s*=\s*)?"# + number + "$"))
                    answer = line(row.number, value, checkEquality: false, tail: uncertain)
                    break
                }
                if equation && MathValidator.variable(text) == variable && matches(text, #"^[a-zA-Z]\s*=\s*"# + number + "$") {
                    answer = line(row.number, text, checkEquality: true)
                    candidate = true
                    break
                }
                let ambiguous = expectsEquality && (
                    matches(text, #"^[a-zA-Zメ×χ]\s*[ニ二ー一≈]\s*[-+]?\s*[0-9IlOo]+$"#) ||
                    matches(text, #"^[a-zA-Z](?:\s*$|\s*[=≈:：?？0-9OoIl])|^=|^[+-]?\s*[0-9]+\s*$"#) ||
                    matches(text, #"^[^0-9+\-*/()a-zA-Z]\s*="#) ||
                    (!text.contains("=") && matches(text, #"^[a-zA-Z]\s*[+\-−–—]\s*[0-9OoIl]+$"#)))
                if ambiguous {
                    steps.append(line(row.number, text, checkEquality: true, tail: true))
                    break
                }
            }
            steps.append(line(row.number, text, checkEquality: expectsEquality))
        }
        return OCRDraft(question: question, steps: steps, answer: answer, candidate: candidate)
    }
}
#endif
