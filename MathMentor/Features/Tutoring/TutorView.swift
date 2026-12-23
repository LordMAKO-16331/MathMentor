#if os(iOS)
import SwiftUI

struct TutorView: View {
    let session: TutorSession
    @State private var question = ""
    @State private var settings = false
    @State private var request: Task<Void, Never>?
    private var connection: AIConnection { session.connection }
    private var allowed: Bool { session.isMock || connection.consent }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if session.isMock { Text("开发模拟 · 不使用真实服务").font(.caption) }
                    Picker("辅导方式", selection: Binding(get: { session.mode }, set: { session.select($0); question = "" })) {
                        ForEach(GuidanceMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.menu).disabled(session.busy)
                    MathText(session.context.lesson ?? session.context.problem.question).font(.title3.bold())
                    Text(session.context.lesson == nil ? session.context.focus : "教材例题 · 不计入学习记录").foregroundStyle(AppTheme.teal)
                    if !session.active {
                        Text("转录已修改，请重新批改。")
                    } else if session.context.reviewRequired {
                        Text(AIError.review.rawValue)
                    } else if !session.configured {
                        Text(AIError.missing.rawValue)
                        setup
                    } else if !allowed {
                        Text("联网辅导会将本题已确认的题干、步骤、答案、批改结论和本题对话发送给阿里云百炼。请仅输入数学问题，避免姓名、学校等个人信息。")
                        Button {
                            connection.authorizeText()
                            send(.hint)
                        } label: { PrimaryButton(title: "允许发送数学文本并开始辅导", icon: "sparkles") }
                        .buttonStyle(MentorButton(.existing))
                    } else {
                        if session.turns.isEmpty && session.failed == nil && !session.busy {
                            Button("开始" + session.mode.rawValue) { send(.hint) }
                                .buttonStyle(MentorButton(.primary)).accessibilityIdentifier("guide.start")
                        }
                        conversation
                        if session.mode == .parent && !session.turns.isEmpty {
                            Menu("家长可以这样问") {
                                ForEach(["考查什么知识点？","孩子为什么可能在这里做错？","怎样用生活例子讲解？","我可以怎样提问？","接下来练什么？"],id: \.self) { item in
                                    Button(item) { send(.question(item)) }
                                }
                            }.disabled(session.busy)
                        }
                    }
                    Color.clear.frame(height: 1).id("latest")
                }
                .padding(AppTheme.margin).frame(maxWidth: 640, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if session.active && session.configured && allowed && !session.context.reviewRequired &&
                    (session.busy || !session.turns.isEmpty) { controls }
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: session.turns.count) { _, _ in proxy.scrollTo("latest", anchor: .bottom) }
            .onChange(of: session.pending) { _, _ in proxy.scrollTo("latest", anchor: .bottom) }
        }
        .background(AppTheme.paper).foregroundStyle(AppTheme.ink)
        .buttonStyle(MentorButton())
        .toolbar { ToolbarItem(placement: .topBarTrailing) { HomeAction() } }
        .toolbar(.hidden,for:.tabBar).navigationTitle(session.mode == .parent ? "AI 家长辅导" : "AI 学生辅导")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $settings) {
            NavigationStack {
                AISettingsView(connection:connection, close:{ settings = false })
            }
        }
        
        .onDisappear { request?.cancel(); session.cancel() }
    }

    private var setup: some View {
        Button("AI 服务设置") { settings = true }.frame(minHeight: 44)
    }

    @ViewBuilder private var conversation: some View {
        ForEach(session.turns) { turn in
            if case .question(let text) = turn.action { message("你", text, student: true) }
            if turn.reply.hasSuffix("【回复未完】") && turn.id == session.turns.last?.id {
                Button("继续生成") { send(.question("请从上一条截断处继续，不重复前文。")) }
                    .buttonStyle(MentorButton()).disabled(session.busy)
            }
            if turn.action == .solution {
                DetailPage("辅导 · 完整解析") { message("辅导",turn.reply) }
                    .accessibilityIdentifier("tutor.reply." + turn.id.uuidString)
            } else {
                message("辅导", turn.reply)
                    .accessibilityIdentifier("tutor.reply." + turn.id.uuidString)
            }
            if !session.isMock && !turn.reply.contains("尚未可靠核实") {
                let item = LibraryItem.explanation(turn.id,turn.reply,work:LearningStore.shared.records.first { $0.current.id == session.context.versionID }?.id)
                SaveLink(item:item)
                SaveLink(item:item,summary:true)
            }
        }
        if case .question(let text) = session.pending ?? session.failed { message("你", text, student: true) }
        if let failure = session.failure, let action = session.failed {
            Text(failure.rawValue).foregroundStyle(AppTheme.amber)
            if failure == .invalid || failure == .missing || failure == .storage || failure == .quota {
                setup
            }
            if failure != .privacy && failure != .length && !connection.exhausted {
                Button("重试") { send(action) }.frame(minHeight: 44)
            }
        }
        if !session.turns.isEmpty && !session.turns.contains(where: { $0.action == .solution }) {
            Button("查看完整解析") { send(.solution) }.frame(minHeight: 44).disabled(session.busy)
        }
    }

    private func message(_ author: String, _ text: String, student: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(author).font(.headline)
            MathText(text).lineSpacing(5).textSelection(.enabled)
        }
        .padding()
        .background(student ? AppTheme.surface : AppTheme.violet.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
        .frame(maxWidth: .infinity, alignment: student ? .trailing : .leading)
    }

    private var controls: some View {
        VStack(spacing: 4) {
            if session.busy {
                HStack {
                    ProgressView("正在准备回复")
                    Spacer()
                    Button("取消") { request?.cancel(); session.cancel() }.frame(minHeight: 44)
                }
            }
            HStack {
                TextField("还有哪里不明白？", text: $question, axis: .vertical)
                    .textFieldStyle(.roundedBorder).lineLimit(1...3)
                Button("发送") {
                    send(.question(question.trimmingCharacters(in: .whitespacesAndNewlines)))
                    question = ""
                }.buttonStyle(MentorButton(.primary))
                .disabled(session.busy || session.turns.isEmpty || question.allSatisfy(\.isWhitespace))
            }
        }
        .frame(maxWidth: 640).padding(.horizontal, AppTheme.margin)
        .frame(maxWidth: .infinity).background(AppTheme.surface)
    }

    private func send(_ action: TutorAction) {
        guard !session.busy else { return }
        request = Task { await session.send(action) }
    }
}
#endif
