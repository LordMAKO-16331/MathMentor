#if os(iOS)
import SwiftUI

enum WorkState:String,CaseIterable {
    case correct = "答案与过程正确", wrong = "答案错误", process = "答案正确，过程有误"
    case direct = "答案正确，过程未检查", review = "待核对", unsupported = "超出范围", blank = "未作答", unfinished = "答案未完成"
    init(_ a:LearningVerdict,_ p:LearningVerdict, uncertain:Bool = false, written:Bool = false) {
        if uncertain { self = .review }
        else if a == .unsupported { self = .unsupported }
        else if a == .incorrect { self = .wrong }
        else if a == .incomplete { self = written ? .unfinished : .blank }
        else if a != .correct { self = .review }
        else if p == .incorrect { self = .process }
        else if p == .correct { self = .correct }
        else if p == .insufficient { self = .direct }
        else { self = .review }
    }
    var color:Color {
        switch self {
        case .correct: AppTheme.teal
        case .wrong: AppTheme.error
        case .process: AppTheme.gold
        default: AppTheme.muted
        }
    }
    var icon:String {
        switch self {
        case .correct:"checkmark.circle.fill"
        case .wrong:"xmark.circle.fill"
        case .process:"exclamationmark.triangle.fill"
        case .direct:"checkmark.circle"
        default:"questionmark.circle"
        }
    }
}
extension LearningVerdict {
    var storedVerdict:MathValidator.Verdict {
        switch self {
        case .correct: .correct
        case .incorrect: .incorrect
        case .incomplete: .incomplete
        case .unsupported: .unsupported
        case .review: .needsReview
        case .insufficient: .insufficientEvidence
        }
    }
}
extension LearningVersion {
    // 历史证据按保存时的逐行判定还原，不随未来规则更新而改写。
    var savedReport:MathValidator.Report {
        let transitions = lines.keys.sorted().compactMap { n -> MathValidator.Transition? in
            guard let result = lines[n] else { return nil }
            return .init(line:n,verdict:result.storedVerdict,
                         cause:n == firstLine ? cause.flatMap(MathValidator.Cause.init(rawValue:)) : nil,
                         followsError:firstLine.map { $0 < n } ?? false,validFromStart:originalValidity?[n])
        }
        let direct = firstLine.map { n in
            MathValidator.Transition(line:n,verdict:.incorrect,cause:cause.flatMap(MathValidator.Cause.init(rawValue:)),followsError:false)
        }
        return .init(answer:answerResult.storedVerdict,process:process.storedVerdict,transitions:transitions,directError:direct)
    }

    var state:WorkState {
        WorkState(answerResult,process,uncertain:provisional && answerResult != .unsupported,written:!(answer ?? "").isEmpty)
    }
}
struct Assessment:View {
    let state:WorkState
    init(_ state:WorkState) { self.state = state }
    var body:some View {
        HStack(alignment:.firstTextBaseline,spacing:6) { Image(systemName:state.icon).accessibilityHidden(true); Text(state.rawValue) }.font(.subheadline.bold())
            .foregroundStyle(state.color).fixedSize(horizontal:false,vertical:true)
            .padding(.horizontal,10).padding(.vertical,8)
            .background(state.color.opacity(0.11),in:RoundedRectangle(cornerRadius:12))
    }
}
struct SolutionSummary:View {
    let question:String
    let answer:String?
    var verified = false
    @State private var reference:String?
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            MathText("学生答案  " + (answer ?? "未填写"))
            if let value = reference ?? (verified && !FormulaText.ambiguousDivision(question) ? answer : nil) { MathText("正确答案  " + value).foregroundStyle(AppTheme.teal) }
        }.task(id:question) {
            reference = nil
            let result = await Task.detached { [question] in MathValidator.displayAnswer(question) }.value
            if !Task.isCancelled { reference = result }
        }
    }
}

struct WorkFilter {
    var start: Date?
    var end: Date?
    var state: WorkState?
    var topic: String?
    var domain: MathDomain?
    func includes(_ date:Date) -> Bool {
        let day = Calendar.current.startOfDay(for:date)
        if let start,day < Calendar.current.startOfDay(for:start) { return false }
        if let end,day > Calendar.current.startOfDay(for:end) { return false }
        return true
    }
    func matches(_ row:Homework,topic custom:String? = nil) -> Bool {
        includes(row.created) && (state == nil || row.current.state == state)
            && (domain == nil || domain == MathDomain.classify(row.current.question))
            && (topic == nil || custom == topic || (topic.map { row.personalTopics?.contains($0) == true } ?? false) || Concept.related(row).contains { $0.id == topic })
    }
    func results(_ rows:[Homework],_ query:String) -> [Homework] {
        let key = query.filter { !$0.isWhitespace }
        return rows.filter { matches($0) && (key.isEmpty || $0.current.question.filter { !$0.isWhitespace }.localizedStandardContains(key)) }
            .sorted { $0.created > $1.created }
    }
}

struct FilterPage:View {
    @Binding var filter:WorkFilter
    let clear:()->Void
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        NavigationStack {
            Form {
                Section("作业创建日期或内容收藏日期") {
                    date("起始日期",$filter.start)
                    date("结束日期",$filter.end)
                }
                Picker("题型",selection:$filter.domain) {
                    Text("全部").tag(MathDomain?.none)
                    ForEach([MathDomain.expression,.linear,.factor,.system,.quadratic,.parameter,.inequality,.proof,.symbolic,.unclassified],id:\.self) { Text($0.rawValue).tag(Optional($0)) }
                }
                Picker("知识点",selection:$filter.topic) {
                    Text("全部").tag(String?.none)
                    ForEach(Concept.all) { Text($0.name).tag(Optional($0.id)) }
                }
                Picker("批改状态",selection:$filter.state) {
                    Text("全部").tag(WorkState?.none)
                    ForEach(WorkState.allCases,id:\.self) { Text($0.rawValue).tag(Optional($0)) }
                }
                Button("清除筛选条件") { filter = WorkFilter(); clear(); dismiss() }.buttonStyle(MentorButton())
            }.scrollContentBackground(.hidden).background(AppTheme.paper).navigationTitle("筛选").toolbar { Button("完成") { dismiss() } }
        }
    }
    @ViewBuilder private func date(_ name:String,_ binding:Binding<Date?>) -> some View {
        Toggle(name,isOn:Binding(get:{ binding.wrappedValue != nil },set:{ binding.wrappedValue = $0 ? Date() : nil }))
        if binding.wrappedValue != nil {
            DatePicker(name,selection:Binding(get:{ binding.wrappedValue ?? Date() },set:{ binding.wrappedValue = $0 }),displayedComponents:.date)
        }
    }
}
#endif
