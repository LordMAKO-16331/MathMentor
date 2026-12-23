import Foundation
#if os(iOS)
import SwiftUI
#endif

nonisolated enum FormulaText {
    // 只作可逆含义的排版转换，原始机器文本与输入仍独立保存。
    static func plain(_ source: String) -> String {
        guard source.utf8.count <= 32000 else { return source }
        var s = source
        if s.contains("\\") || s.contains("$") {
            for (a,b) in [
                ("\\begin{cases}",""),("\\end{cases}",""),("\\begin{aligned}",""),("\\end{aligned}",""),
                ("\\begin{array}{l}",""),("\\end{array}",""),("\\\\","\n"),("\\(",""),("\\)",""),("\\[",""),("\\]",""),("$",""),
                ("\\left",""),("\\right",""),("\\dfrac","\\frac"),("\\tfrac","\\frac"),
                ("\\times","×"),("\\cdot","·"),("\\div","÷"),("\\pm","±"),("\\leq","≤"),("\\geq","≥"),
                ("\\le","≤"),("\\ge","≥"),("\\neq","≠"),("\\equiv","≡"),("\\approx","≈"),
                ("\\therefore","∴"),("\\because","∵"),("\\Rightarrow","⇒"),("\\Leftrightarrow","⇔"),
                ("\\forall","∀"),("\\exists","∃"),("\\infty","∞"),("\\mathbb{R}","ℝ"),
                ("\\in ","∈"),("\\lvert","|"),("\\rvert","|"),("\\vert","|"),("\\,"," "),("\\;"," "),
                ("&=","="),("&<","<"),("&>",">"),("\\{","{"),("\\}","}")
            ] { s = s.replacingOccurrences(of:a,with:b) }
            for _ in 0..<12 {
                let before = s
                for (pattern,replacement) in [
                    (#"\\frac\s*\{([^{}]+)\}\s*\{([^{}]+)\}"#,"(($1)/($2))"),
                    (#"\\sqrt\s*\{([^{}]+)\}"#,"√($1)"),
                    (#"\\(?:text|mathrm|mathbf|boxed|operatorname)\{([^{}]+)\}"#,"$1"),
                    (#"\^\{([^{}]+)\}"#,"^($1)")
                ] { s = s.replacingOccurrences(of:pattern,with:replacement,options:.regularExpression) }
                if s == before { break }
            }
            s = s.replacingOccurrences(of:"\\sqrt",with:"√")
            if s.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { return source }
        }
        return s
    }

    static func display(_ source:String) -> String {
        var s = readableMarkdown(plain(source))
        // 视觉层可缩短原子分数，送给验证器的分组保持原样。
        s = s.replacingOccurrences(of:#"\(\(([0-9]+)\)/\(([0-9]+)\)\)"#,with:"($1⁄$2)",options:.regularExpression)
        if s.contains("^"), let re = try? NSRegularExpression(pattern:#"\^(?:\((-?[0-9]+)\)|(-?[0-9]+)(?![0-9.]))"#) {
            let digits = Array("⁰¹²³⁴⁵⁶⁷⁸⁹")
            for match in re.matches(in:s,range:NSRange(s.startIndex...,in:s)).reversed() {
                if let r = Range(match.range,in:s) {
                    let power = s[r].compactMap { c -> Character? in
                        if c == "-" { return "⁻" }
                        return c.wholeNumberValue.map { digits[$0] }
                    }
                    s.replaceSubrange(r,with:power)
                }
            }
        }
        return s
    }
}

#if os(iOS)
struct MathText: View {
    let text:String
    init(_ raw:String) { text = FormulaText.display(raw) }
    var body: some View {
        VStack(alignment:.leading,spacing:5) {
            ForEach(Array(text.components(separatedBy:"\n").enumerated()),id:\.offset) { _, line in
                ViewThatFits(in:.horizontal) {
                    Text(verbatim:line).fixedSize(horizontal:true,vertical:false)
                    if line.contains(where:{ $0.unicodeScalars.contains { $0.properties.isIdeographic } }) {
                        Text(verbatim:line).fixedSize(horizontal:false,vertical:true)
                    } else {
                        ScrollView(.horizontal) { Text(verbatim:line).fixedSize() }
                    }
                }
            }
        }.monospacedDigit().accessibilityElement(children:.combine).accessibilityLabel(text)
    }
}
#endif

nonisolated struct ProofOutline {
    struct Row {
        let role:String
        let text:String
        let identity:Bool?
    }
    let rows:[Row]
    init(_ p:ConfirmedProblem) {
        var result = [Row]()
        for line in p.question.components(separatedBy:CharacterSet(charactersIn:"\n；。")).filter({ !$0.isEmpty }) {
            let role = line.contains("已知") || line.contains("整数") || line.contains("条件") ? "已知条件与范围" : "待证命题"
            if let index = line.range(of:#"(?:求证|证明)[:：]?"#,options:.regularExpression) {
                if index.lowerBound != line.startIndex { result.append(Row(role:"已知条件与范围",text:String(line[..<index.lowerBound]),identity:nil)) }
                result.append(Row(role:"待证命题",text:String(line[index.lowerBound...]),identity:nil))
            } else { result.append(Row(role:role,text:line,identity:nil)) }
        }
        for raw in p.steps {
            let text = raw.trimmingCharacters(in:.whitespacesAndNewlines)
            let formula = text.replacingOccurrences(of:#"^(?:∵|∴|所以|因为|⇒|⇔)\s*"#,with:"",options:.regularExpression)
            let identity = MathValidator.identity(formula)
            let role:String
            if ["设","假设","令"].contains(where:text.hasPrefix) { role = "学生假设" }
            else if identity != nil { role = "数学计算" }
            else if text.contains("证毕") { role = "证明结论" }
            else { role = "文字推理" }
            result.append(Row(role:role,text:raw,identity:identity))
        }
        if let answer = p.finalAnswer { result.append(Row(role:"证明结论",text:answer,identity:nil)) }
        rows = result
    }
}

extension FormulaText {
    nonisolated static func ambiguousDivision(_ raw:String) -> Bool {
        // 同一乘法链上两个相邻除法必须标明结合方式。显式括号另起一层。
        var levels = [false]
        var prior:Character?
        for c in plain(raw) where !c.isWhitespace {
            if "（([【".contains(c) { levels.append(false) }
            else if "）)]】".contains(c) { if levels.count > 1 { levels.removeLast() } }
            else if "÷/／⁄".contains(c) {
                if levels.last == true { return true }
                levels[levels.count-1] = true
            } else if "=＝×*·⋅;,，；".contains(c) || ("+-−".contains(c) && prior != "^" && !"÷/／⁄".contains(prior ?? " ")) {
                levels[levels.count-1] = false
            }
            prior = c
        }
        return false
    }

    nonisolated static func readableMarkdown(_ raw:String) -> String {
        var rows = raw.components(separatedBy:"\n")
        func cells(_ line:String) -> [String] {
            line.trimmingCharacters(in:.whitespaces).trimmingCharacters(in:CharacterSet(charactersIn:"|"))
                .components(separatedBy:"|").map { $0.trimmingCharacters(in:.whitespaces) }
        }
        for i in rows.indices where i > 0 && rows[i].contains("|") {
            let columns = cells(rows[i])
            guard columns.count > 1, columns.allSatisfy({ $0.range(of:#"^:?-{2,}:?$"#,options:.regularExpression) != nil }) else { continue }
            rows[i] = ""
            var j = i-1
            while j < rows.count {
                if j == i { j += 1; continue }
                let parts = cells(rows[j])
                guard parts.count == columns.count else { break }
                rows[j] = parts.joined(separator:"　·　")
                j += 1
            }
        }
        return rows.map { line in
            line.replacingOccurrences(of:#"^\s*(?:#{1,6}\s+|>+\s*|```\w*|(?:-{3,}|\*{3,}|_{3,})\s*$)"#,with:"",options:.regularExpression)
                .replacingOccurrences(of:#"^\s*[-*+]\s+"#,with:"• ",options:.regularExpression)
                .replacingOccurrences(of:#"(?:\*\*|__)(.+?)(?:\*\*|__)"#,with:"$1",options:.regularExpression)
                .replacingOccurrences(of:#"\\([A-Za-z]+)"#,with:"$1",options:.regularExpression)
        }.joined(separator:"\n")
    }

    nonisolated static func conflicts(_ raw:String, question:String) -> Bool {
        guard MathValidator.displayAnswer(question) != nil else { return false }
        let boxed = raw.contains("\\boxed{")
        let lines = readableMarkdown(plain(raw)).components(separatedBy:"\n")
        if boxed, let last = lines.last(where:{ !$0.isEmpty }),
           MathValidator.validate(.init(question:question,finalAnswer:last)).answer == .incorrect { return true }
        for line in lines {
            guard let range = line.range(of:#"^\s*(?:因此|所以|故|∴)?[，, ]*(?:最终答案|正确答案|答案|最终结果|结果|最终解|解得)\s*(?:是|为|[:：=])\s*"#,options:.regularExpression) else { continue }
            let value = String(line[range.upperBound...]).trimmingCharacters(in:CharacterSet(charactersIn:" 。！"))
            if MathValidator.validate(.init(question:question,finalAnswer:value)).answer == .incorrect { return true }
        }
        return false
    }
}
