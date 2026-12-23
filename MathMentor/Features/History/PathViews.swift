#if os(iOS)
import SwiftUI

struct SkillList: View {
    let practice: Bool
    private let store = LearningStore.shared
    var body: some View {
        let summary = ProgressSummary(rows: store.records, events: store.attempts)
        List {
            if practice {
                Section("从哪里开始") {
                    NavigationLink("按错题练习") { HomeworkList(mistakes:true) }
                    NavigationLink("按知识点选择") { KnowledgeMap() }
                }
                if !summary.recommended.isEmpty {
                    Section("根据实际错误推荐") {
                        ForEach(summary.recommended) { skill in
                            PracticeLink(skill: skill, source: summary.mistakes.first { $0.skills.contains(skill) }, retest: false)
                        }
                    }
                }
                NavigationLink("代数推理 · 参考自查") { ReasoningExercises() }
                NavigationLink("普通练习记录") { AttemptList(retest: false) }
            }
            Section(practice ? "选择专项" : "题型与知识点") {
                ForEach(Skill.allCases) { skill in
                    if practice { PracticeLink(skill: skill, source: nil, retest: false) }
                    else {
                        NavigationLink(skill.info.name) { SkillCard(skill: skill, source: nil) }
                    }
                }
            }
            if !practice {
                Section("待分类") {
                    ForEach(store.records.filter { $0.skills.isEmpty }) { HomeworkLink(row: $0) }
                }
            }
        }.scrollContentBackground(.hidden).background(AppTheme.paper).toolbar(.hidden,for:.tabBar).navigationTitle(practice ? "专项训练" : "题型卡片")
            .scrollContentBackground(.hidden).background(AppTheme.paper)
    }
}

struct SkillCard: View {
    let skill: Skill
    let source: Homework?
    private let store = LearningStore.shared
    var body: some View {
        let rows = store.records.filter { $0.skills.contains(skill) }
        let errors = rows.filter { $0.current.reliableError }
        let target = source == nil ? errors.first : rows.first { $0.id == source?.id && $0.current.id == source?.current.id }
        List {
            Section("核心知识点 · " + skill.info.name) {
                MathText(skill.info.method)
                Text("常见错误 · " + skill.info.trap).foregroundStyle(AppTheme.amber)
                if let example = skill.example(2) {
                    DetailPage("查看已校验例题") {
                        let text = ([example.question] + example.steps + [example.finalAnswer ?? ""]).joined(separator: "\n→ ")
                        MathText(text)
                        SaveLink(item:LibraryItem(id:"skill."+skill.id,kind:.lesson,text:text,topic:skill.id))
                    }
                }
            }
            Section("开始练习") {
                PracticeLink(skill: skill, source: target, retest: false)
                PracticeLink(skill: skill, source: target, retest: true)
                if let target {
                    MathText("关联作业 · " + target.current.question).font(.caption)
                    if target.current.bucket == .right || target.current.bucket == .wrong {
                        NavigationLink("联网 AI 讲解这份作业") { SavedWorkTutor(row: target) }
                    }
                }
            }
            Section("我的错误记录") {
                if errors.isEmpty { Text("暂无已确认错误") }
                ForEach(errors) { row in
                    VStack(alignment: .leading) {
                        Text(row.current.errorSummary).foregroundStyle(AppTheme.amber)
                        HomeworkLink(row: row)
                    }
                }
            }
            Section("相关作业") {
                if rows.isEmpty { Text("暂无相关作业") }
                ForEach(rows.filter { !$0.current.reliableError }) { HomeworkLink(row: $0) }
            }
        }.scrollContentBackground(.hidden).background(AppTheme.paper).toolbar(.hidden,for:.tabBar).navigationTitle(skill.info.name)
    }
}

struct PracticeLink: View {
    @Environment(\.learningTrail) private var sourceTrail
    let skill: Skill
    let source: Homework?
    let retest: Bool
    var body: some View {
        NavigationLink {
            PracticePage(skill: skill, source: source, retest: retest).environment(\.learningTrail,sourceTrail)
        } label: {
            Label((retest ? "独立复测 · " : "专项练习 · ") + skill.info.name,systemImage:retest ? "checkmark.seal" : "pencil.line").frame(minHeight: 44).foregroundStyle(AppTheme.azure)
        }.buttonStyle(MentorButton(.training)).accessibilityIdentifier((retest ? "retest." : "practice.") + skill.id)
    }
}

struct PracticePage: View {
    let skill: Skill
    let source: Homework?
    let retest: Bool
    private let store = LearningStore.shared
    var topicID: String? = nil
    var redo = false
    @State private var seed = 0
    @State private var level = 0
    @State private var item: PracticeItem?
    @State private var id = UUID()
    @State private var steps = ""
    @State private var answer = ""
    @State private var result: PracticeEvent?
    @State private var failure = false
    @State private var stepSelection: TextSelection?
    @State private var answerSelection: TextSelection?
    @State private var lastSteps = false
    @FocusState private var editingSteps: Bool?
    private var inputSteps: [String] { steps.components(separatedBy: .newlines).filter { !$0.allSatisfy(\.isWhitespace) } }
    @State private var problem: ConfirmedProblem?

    var body: some View {
        List {
            RouteHint(title:redo ? "原题重做" : retest ? "独立复测" : "专项训练")
            if let p = problem {
                Section(skill.info.name) {
                    if !redo {
                        if result == nil {
                            Picker("难度",selection:$level) {
                                ForEach(PracticeItem.levels.indices,id: \.self) { n in Text(PracticeItem.levels[n]).tag(n) }
                            }.disabled(!steps.isEmpty || !answer.isEmpty)
                            .onChange(of:level) { _, new in if item?.level != new { next() } }
                        } else { Text(PracticeItem.levels[level]).font(.caption) }
                    }
                    MathText(p.question).font(.title2.bold()).accessibilityIdentifier("exercise.question") }
                if let result {
                    Section { Text("提交结果").font(.headline)
                        Assessment(WorkState(result.answerResult,result.process,written:!result.answer.isEmpty)).accessibilityIdentifier("exercise.feedback")
                        DetailPage("逐步批改") {
                            let input = ConfirmedProblem(question:result.question,steps:result.steps,finalAnswer:result.answer)
                            StepCards(problem:input,report:MathValidator.validate(input))
                        }
                        SaveLink(item:.exercise(result))
                        MathText("你的答案  \(result.answer)")

                        if let line = result.firstLine { Text("首错第 \(line) 行（题干为第 1 行）") }
                        if !result.valid { Text("请检查输入格式，本次不计入正确率。") }
                        DetailPage("查看解析") {
                            if redo { MathText(skill.info.method) }
                            if !redo { MathText((p.steps + [p.finalAnswer ?? ""]).joined(separator: "\n→ ")) }
                        }
                        NavigationLink("复习知识点") { SkillCard(skill:skill,source:source) }
                        NavigationLink("联网 AI 辅导") { AttemptTutor(event: result) }.foregroundStyle(AppTheme.violet)
                        Button(retest || redo ? "重新作答（保留原成绩）" : "修改本次输入") {
                            id = UUID()
                            self.result = nil
                            failure = false
                        }.buttonStyle(MentorButton()).accessibilityIdentifier("exercise.edit")
                        if redo { PracticeLink(skill:skill,source:source,retest:false) } else { Button("再练一道同类题") { next() }.buttonStyle(MentorButton(.primary)) }
                        if !retest { PracticeLink(skill: skill, source: source, retest: true) }
                    }
                } else {
                    Section("独立作答") {
                        VStack(alignment: .leading) {
                            Text("书写步骤（可选，每行一步）").font(.caption)
                            TextEditor(text: $steps, selection: $stepSelection)
                                .frame(minHeight: 110).focused($editingSteps, equals: true)
                                .accessibilityIdentifier("exercise.steps")
                        }
                        TextField("最终答案", text: $answer, selection: $answerSelection)
                            .focused($editingSteps, equals: false)
                            .accessibilityIdentifier("exercise.answer")
                        ScrollView(.horizontal) {
                            HStack {
                                ForEach(["x", "=", "-", "+", "×", "÷", "/", "(", ")", ".", "a", "b", "y", "^", "|", "√", "<", ">", "≤", "≥", ",", ";", "²"], id: \.self) { symbol in
                                    Button { insert(symbol) } label: {
                                        Text(symbol).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                                    }.buttonStyle(MentorButton()).accessibilityIdentifier("symbol." + symbol)
                                }
                            }
                        }
                        Button(failure ? "保存失败，重试提交答案" : "提交答案") { submit(p) }
                            .buttonStyle(MentorButton(.primary))
                            .disabled(answer.allSatisfy(\.isWhitespace)).frame(minHeight: 44)
                            .accessibilityIdentifier("exercise.submit")
                    }.textInputAutocapitalization(.never).autocorrectionDisabled()
                }
            } else if seed != 0 {
                Text("这个难度暂无未练过的已校验题目。")
                Button("换一个难度") { level = (level + 1) % 3; next() }.buttonStyle(MentorButton())
            }
        }
        .scrollContentBackground(.hidden).background(AppTheme.paper)
        .onChange(of: editingSteps) { _, field in if let field { lastSteps = field } }
        .toolbar(.hidden,for:.tabBar).navigationTitle(redo ? "原题重做" : retest ? "独立复测" : "专项练习")
        .modifier(DraftExit(dirty: result == nil && (!steps.isEmpty || !answer.isEmpty)))
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            guard problem == nil else { return }
            if redo, let source { problem = ConfirmedProblem(question:source.current.question) }
            else {
                let valid = store.attempts.filter { $0.skill == skill && $0.valid && $0.redo != true }.prefix(3)
                let prior = source?.current.cause == "ET02" && skill == .rational ? 1 : 0
                level = valid.count == 3 && valid.allSatisfy(\.passed) ? 2 : (valid.first?.passed == true ? 1 : prior)
                next()
            }
        }
    }

    private func insert(_ symbol: String) {
        let inSteps = editingSteps ?? lastSteps
        var text = inSteps ? steps : answer
        let selection = inSteps ? stepSelection : answerSelection
        var range = text.endIndex..<text.endIndex
        if let selection, case .selection(let selected) = selection.indices,
           selected.lowerBound >= text.startIndex, selected.upperBound <= text.endIndex {
            range = selected
        }
        let offset = text.distance(from: text.startIndex, to: range.lowerBound)
        text.replaceSubrange(range, with: symbol)
        let caret = TextSelection(insertionPoint: text.index(text.startIndex, offsetBy: offset + 1))
        if inSteps { steps = text; stepSelection = caret }
        else { answer = text; answerSelection = caret }
        editingSteps = inSteps
    }

    private func next() {
        stepSelection = nil
        answerSelection = nil
        lastSteps = false
        seed = -1
        item = PracticeItem.pick(skill,level:level,retest:retest,original:source?.current.question,events:store.attempts)
        problem = item?.problem
        id = UUID()
        steps = ""
        answer = ""
        result = nil
        failure = false
    }
    private func submit(_ p: ConfirmedProblem) {
        guard result == nil else { return }
        editingSteps = nil
        let input = ConfirmedProblem(question: p.question, steps: inputSteps, finalAnswer: answer)
        var event = PracticeEvent(id: id, skill: skill, source: source, retest: retest, input: input)
        event.structureID = item?.structure
        event.problemID = item?.id
        event.difficulty = redo ? nil : PracticeItem.levels[level]
        event.redo = redo
        event.topicID = topicID ?? skill.id
        do { try store.submit(event); result = event }
        catch { failure = true }
    }
}

struct SavedWorkTutor: View {
    @State private var session: TutorSession
    init(row: Homework) {
        let v = row.current
        let input = ConfirmedProblem(question: v.question, steps: v.steps, finalAnswer: v.answer)
        let context = TutorContext(versionID: v.id, problem: input, report: v.savedReport)
        let tutor = TutorSession(context: context)
        tutor.onReply = { turn in LearningStore.shared.append(turn, to: row.id) }
        _session = State(initialValue: tutor)
    }
    var body: some View {
        if LearningStore.shared.records.contains(where: { $0.current.id == session.context.versionID }) {
            TutorView(session: session)
                .toolbar {
                    if let row = LearningStore.shared.records.first(where:{ $0.current.id == session.context.versionID }) {
                        ToolbarItem(placement:.topBarTrailing) {
                            NavigationLink("核对作业") { HomeworkDetail(id:row.id,fromTutor:true) }
                        }
                    }
                }
        } else { Text("作业已更新或删除，请返回重新选择。") }
    }
}

private struct AttemptTutor: View {
    @State private var session: TutorSession
    init(event: PracticeEvent) {
        let input = ConfirmedProblem(question: event.question, steps: event.steps, finalAnswer: event.answer)
        _session = State(initialValue: TutorSession(context: TutorContext(versionID: event.id, problem: input, report: MathValidator.validate(input))))
    }
    var body: some View { TutorView(session: session) }
}

struct AttemptList: View {
    let retest: Bool
    private let store = LearningStore.shared
    var body: some View {
        let events = store.attempts.filter { $0.retest == retest }
        List {
            if events.isEmpty { Text("暂无提交记录") }
            ForEach(events) { event in
                Section((event.redo == true ? "原题重做 · " : "") + event.skill.info.name + " · " + event.date.localStamp) {
                    Assessment(WorkState(event.answerResult,event.process,written:!event.answer.isEmpty))
                    MathText(event.question).bold()
                    SaveLink(item:.exercise(event))
                    MathText("作答  " + (event.steps + [event.answer]).joined(separator: "\n"))

                    Text(event.valid ? (event.passed ? "通过" : "未通过") : "待核对")
                    if let id = event.sourceID, let row = store.record(id) { HomeworkLink(row: row) }
                }
            }
        }.scrollContentBackground(.hidden).background(AppTheme.paper).toolbar(.hidden,for:.tabBar).navigationTitle(retest ? "独立复测记录" : "普通练习记录")
    }
}

#endif

#if os(iOS)
private struct ReasoningExercises: View {
    private let prompts = [
        "reason":"若 a²=4，是否一定有 a=2？请说明理由。",
        "equiv":"从 ab=ac 能否总推出 b=c？",
        "identity":"证明 2(a+1)−2a 恒等于 2。",
        "parity":"证明任意两个奇数的和为偶数。",
        "divide":"证明整数 n 对应的 6n+3 能被 3 整除。",
        "exists":"用一个反例否定每个整数的平方都是奇数。",
        "contradiction":"用反证法证明不存在最大的整数。",
        "cases":"分类说明 |a|=2 的全部实数解。"
    ]
    var body: some View {
        List {
            Text("先独立说明理由，再核对参考。AI 只辅助讨论，不计入正确率。")
            ForEach(Concept.all.filter { $0.group == 5 }) { node in
                NavigationLink(node.name) {
                    List {
                        MathText(prompts[node.id] ?? node.ask)
                        DetailPage("查看参考推理") {
                            if node.id == "reason" { MathText("不能。a=−2 时平方也是 4。") }
                            else if node.id == "equiv" { MathText("不能。a=0 时，b=1、c=2 也满足原式。只有 a≠0 才可约去 a。") }
                            else { MathText(node.example) }
                        }
                        NavigationLink("知识点与 AI 辅助讨论") { ConceptDetail(node:node) }
                    }.navigationTitle(node.name).toolbar(.hidden,for:.tabBar)
                }
            }
        }.navigationTitle("代数推理").toolbar(.hidden,for:.tabBar)
    }
}
#endif
