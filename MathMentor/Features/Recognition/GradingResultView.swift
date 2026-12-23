#if os(iOS)
import SwiftUI

struct GradingResultView: View {
    let version: ConfirmedVersion
    let outcome: GradingOutcome
    let tutor: TutorSession?
    let checkingError: Bool
    @ObservedObject var review: ReviewSession
    let correctText: () -> Void

    let approveError: () -> Void
    let recrop: () -> Void
    let recognizeAgain: () -> Void
    let retake: () -> Void
    @State private var diagnostic = false
    @State private var discarding = false
    @Environment(\.dynamicTypeSize) private var textSize
    let newProblem: () -> Void
    let home: () -> Void

    private var domain:MathDomain { MathDomain.classify(version.problem.question) }
    private var needsAnalysis:Bool {
        switch outcome {
        case .unsupported: true
        case .graded(let report): report.answer == .unsupported || report.process == .unsupported
        case .unreliable: false
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let store = review.store {
                    SaveNotice(store: store)
                }
                switch outcome {
                case .unreliable(let reason):
                    status("暂无法可靠批改", reason)
                case .unsupported:
                    if domain == .proof {
                        status("证明逻辑 · 待分析","仅核对可验证的恒等式，证明是否充分需另行分析。")
                    } else {
                        status("超出本地验证范围",domain == .symbolic ? "请确认指数及变量条件后再进行辅助分析。" : "可检查转录或主动使用 AI 辅助分析。")
                    }
                case .graded(let report):
                    Assessment(WorkState(LearningVerdict(report.answer),LearningVerdict(report.process),uncertain:checkingError,written:version.problem.finalAnswer != nil))
                    if let first = report.firstError {
                        Label(checkingError ? "待核对第 \(first.line) 行" : "首错在第 \(first.line) 行",
                              systemImage: "exclamationmark.circle")
                            .font(.headline).foregroundStyle(AppTheme.amber)
                    } else if let row = report.transitions.first(where: { $0.verdict == .needsReview }) {
                        Label("待核对第 \(row.line) 行", systemImage: "exclamationmark.circle")
                            .font(.headline).foregroundStyle(AppTheme.amber)
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(domain.rawValue).font(.headline)
                    Spacer()
                    Button("修正识别", action: correctText).accessibilityIdentifier("grading.edit")
                        .foregroundStyle(AppTheme.teal).frame(minWidth: 44, minHeight: 44)
                }
                MathText(version.problem.question).font(.system(.title3, design:.serif)).textSelection(.enabled)
                if let issue = review.edit.issue { Text(issue).foregroundStyle(AppTheme.amber) }
                if case .graded(let r) = outcome, !checkingError {
                    SolutionSummary(question:version.problem.question,answer:version.problem.finalAnswer,verified:r.answer == .correct)
                }
                Divider()
                ReviewPhoto(review: review)
                if let store = review.store, let row = store.record(review.assignmentID), row.current.id == version.id {
                    ArchiveControls(store:store,row:row)
                }
                if needsAnalysis {
                    if case .unsupported = outcome { DetailPage(domain == .proof ? "证明步骤与局部核对" : "查看作答步骤") {
                        ProofReview(problem:version.problem)
                    } }
                    DetailPage("AI 辅助分析 · 仅供参考") { ExtraAnalysis(version:version).id(version.id) }
                        .buttonStyle(MentorButton(.primary))
                }
                let tools = textSize.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
                tools {
                    Button("重新裁剪", action: recrop).accessibilityIdentifier("grading.crop")
                    if !textSize.isAccessibilitySize { Divider().frame(height:22) }
                    Button("重新识别", action: recognizeAgain).accessibilityIdentifier("grading.again")
                }.frame(maxWidth:.infinity)
                Divider()
                if case .graded(let report) = outcome {
                    NavigationLink {
                        ScrollView {
                            VStack(alignment:.leading,spacing:16) {
                                if checkingError { Text("请先核对识别文字，以下为相邻算式比较。") }
                                StepCards(problem:version.problem,report:report,checkingError:checkingError,unclear:review.edit.unclearStepIndices)
                            }.padding()
                        }.toolbar(.hidden,for:.tabBar).navigationTitle("逐步批改").background(AppTheme.paper)
                    } label: {
                        HStack {
                            Label("逐步批改",systemImage:"list.number")
                            Spacer()
                            Image(systemName:"chevron.right")
                        }.frame(minHeight:44)
                    }.accessibilityIdentifier("grading.steps")
                }
                if let tutor, !checkingError, !needsAnalysis {
                    NavigationLink {
                        TutorView(session: tutor).id(version.id)
                    } label: {
                        Label("AI 辅导 · 家长与学生",systemImage:"sparkles").frame(maxWidth:.infinity,minHeight:44)
                    }
                    .buttonStyle(MentorButton(.guide))
                    .accessibilityIdentifier("grading.tutor")
                }

                Button(action:newProblem) {
                    Label("再拍一题",systemImage:"camera").frame(maxWidth:.infinity,minHeight:44)
                }.accessibilityIdentifier("grading.newProblem")
                if case .graded(let report) = outcome, checkingError {
                    Divider()
                    compare(report.firstError?.line ?? version.problem.steps.count + 2)
                }
                if let store = review.store, let row = store.record(review.assignmentID), row.current.id == version.id,
                   let skill = row.skills.first {
                    Divider()
                    Text("复习与训练").font(.title3.bold())
                    if let focus = Concept.related(row).first(where: { $0.id == skill.id }) {
                        NavigationLink("家长讲解 · " + focus.name) { ConceptDetail(node:focus) }
                    }
                    NavigationLink("知识点导图") { KnowledgeMap() }.buttonStyle(MentorButton(.row))

                    PracticeLink(skill:skill,source:row,retest:false)
                }
            }
            .buttonStyle(MentorButton())
            .padding(AppTheme.margin).frame(maxWidth: 640).frame(maxWidth: .infinity)
        }
        .foregroundStyle(AppTheme.ink).background(AppTheme.paper)
        .alert("丢弃本次作业？", isPresented: $discarding) {
            Button("取消", role: .cancel) {}
            Button("确认丢弃", role: .destructive) {
                if review.store?.delete(review.assignmentID) != false { home() }
            }
        } message: { Text("本题的历史、图片、错题归档、辅导和关联练习将一并删除。其他作业不受影响。") }
        .toolbar(.hidden,for:.tabBar).navigationTitle("批改结果").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: home) { Text("首页").frame(minWidth: 44, minHeight: 44) }
                    .buttonStyle(MentorButton()).accessibilityIdentifier("grading.home")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("识别详情") { diagnostic = true }
                    Button("重拍",action:retake)
                    Divider()
                    Button("丢弃本次作业",role:.destructive) { discarding = true }
                        .accessibilityIdentifier("grading.discard")
                } label: { HStack { Image(systemName:"ellipsis.circle"); Text("更多") }.frame(minHeight:44) }
                .accessibilityLabel("更多").accessibilityIdentifier("grading.more")
            }
        }
        .sheet(isPresented:$diagnostic) {
            NavigationStack {
                List {
                    Section("题干") { MathText(version.problem.question) }
                    Section("书写步骤") { ForEach(version.problem.steps.indices,id:\.self) { MathText(version.problem.steps[$0]) } }
                    Section("答案") { MathText(version.problem.finalAnswer ?? "未填写") }
                }.toolbar(.hidden,for:.tabBar).navigationTitle("识别详情").toolbar { Button("关闭") { diagnostic = false } }
            }
        }
    }

    @ViewBuilder private func compare(_ line: Int) -> some View {
        Text("当前两行不等价。请对照原图确认，这一步可能是原作答，也可能是识别偏差。")
        let edit = review.edit
        let texts = [edit.question] + edit.steps.map(\.text) + [edit.answer]
        let sources = [edit.questionSource] + edit.steps.map(\.source) + [edit.answerSource]
        ForEach([line - 2, line - 1], id: \.self) { index in
            if texts.indices.contains(index) {
                VStack(alignment: .leading) {
                    Text("第 \(index + 1) 行").font(.subheadline)
                    if let crop = review.rowImage(sources[index]?.number) {
                        Image(decorative: crop, scale: 1, orientation: .up)
                            .resizable().scaledToFit().frame(maxHeight: 100)
                    }
                    MathText(texts[index])
                }
            }
        }
        if !sources.indices.contains(line - 2) || !sources.indices.contains(line - 1) || review.rowImage(sources[line - 2]?.number) == nil || review.rowImage(sources[line - 1]?.number) == nil {
            Image(decorative: review.image, scale: 1, orientation: .up)
                .resizable().scaledToFit().frame(maxHeight: 240)
        }
        Button(action: approveError) {
            PrimaryButton(title: "原图就是这样写的", icon: "checkmark")
        }.buttonStyle(MentorButton(.existing)).accessibilityIdentifier("grading.verify")
    }

    private func status(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            Text(detail)
        }
        .padding().frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 16))
    }

}
struct StepCards:View {
    let problem:ConfirmedProblem
    let report:MathValidator.Report
    var checkingError = false
    var unclear = Set<Int>()
    private var domain:MathDomain { MathDomain.classify(problem.question) }
    var body:some View { graded(report) }
    @ViewBuilder private func graded(_ report: MathValidator.Report) -> some View {
        line(1, "题干", problem.question, report: report)
        ForEach(problem.steps.indices, id: \.self) { index in
            line(index+2, "步骤 \(index+1)", problem.steps[index], report: report)
        }
        if let answer = problem.finalAnswer {
            line(problem.steps.count+2, "答案", answer, report: report)
        }
        if !report.transitions.isEmpty {
            Text("逐行检查比较相邻两行。最终答案单独按原题核对。")
                .font(.footnote).foregroundStyle(AppTheme.muted)
        }
    }

    private func description(_ value: MathValidator.Verdict) -> String {
        switch value {
        case .correct: return "正确"
        case .incorrect: return "有误"
        case .incomplete: return "未完成 · 请补全或化简答案"
        case .insufficientEvidence: return "步骤不足 · 没有可核对的书写步骤"
        case .needsReview: return "待复核 · 部分内容无法核对"
        case .unsupported: return "暂不支持这类题目"
        }
    }

    private func line(_ number: Int, _ title: String, _ text: String, report: MathValidator.Report) -> some View {
        let transition = report.transitions.first { $0.line == number }
        let first = report.firstError?.line == number
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("第 \(number) 行 · \(title)").font(.subheadline)
                Spacer()
                if first {
                    Label(checkingError ? "待核对" : "首错", systemImage: "exclamationmark.circle.fill")
                        .font(.headline).foregroundStyle(AppTheme.amber)
                }
            }
            MathText(text).font(.title3.monospacedDigit()).textSelection(.enabled)
            if number >= 2 && unclear.contains(number - 2) {
                Text("这一步识别不清").foregroundStyle(AppTheme.amber)
            } else if let transition {
                switch transition.verdict {
                case .correct:
                    Text(domain == .system ? "与方程组一致" : (transition.followsError && !checkingError ? (transition.validFromStart == false ? "本步计算正确，但延续了前面的错误" : "与上行等价，前面已有错误") : "与上行等价"))
                case .incorrect:
                    Text(transition.followsError && !checkingError ? (transition.validFromStart == true ? "与上行不同，已回到正确推导" : "与上行不等价，出现新的错误") : "与上行不等价")
                default:
                    Text(description(transition.verdict))
                }
            }
            if !checkingError, transition?.validFromStart != true, let cause = (first ? report.firstError : transition)?.cause {
                switch cause {
                case .ET02: Text("乘积符号写反了。先看两个因数的符号，异号得负，同号得正。")
                case .ET03: Text("展开括号时，括号内的常数项也要乘以括号外的系数。")
                case .ET99:
                    switch domain {
                    case .inequality: Text("解集发生变化。请核对端点，以及乘除负数时是否变号。")
                    case .quadratic: Text("实数解集不一致。请核对是否漏根或引入了增根。")
                    case .system: Text("请将两项取值代回原方程组的每一个方程核对。")
                    default: EmptyView()
                    }
                }
            }
        }
        .font(.subheadline)
        .padding().frame(maxWidth: .infinity, alignment: .leading)
        .background(first ? AppTheme.orange : AppTheme.surface, in: RoundedRectangle(cornerRadius: 16))
    }
}
private struct ProofReview:View {
    let problem:ConfirmedProblem
    @State private var rows:[ProofOutline.Row] = []
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            if rows.isEmpty { ProgressView("正在核对等式…") }
            ForEach(Array(rows.enumerated()),id:\.offset) { _, row in
                VStack(alignment:.leading,spacing:8) {
                    Text(row.role).font(.headline).foregroundStyle(AppTheme.teal)
                    MathText(row.text)
                    if let identity = row.identity {
                        Text(identity ? "本行恒等成立，不代表证明完整。" : "并非无条件恒等，请结合已知条件核对。")
                            .font(.footnote).foregroundStyle(AppTheme.muted)
                    }
                }.mentorCard()
            }
        }.task {
            let input = problem
            let values = await Task.detached { ProofOutline(input).rows }.value
            if !Task.isCancelled { rows = values }
        }
    }
}
#endif
