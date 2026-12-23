#if os(iOS)
import SwiftUI
import Combine
import Foundation

struct ConfirmedVersion {
    let id = UUID()
    let number: Int
    let problem: ConfirmedProblem
    let isMock: Bool
}

@MainActor
final class ReviewSession: ObservableObject {
    enum Phase { case choose, reading, failed(String), editing }
    let image: CGImage
    let isMock: Bool
    @Published private(set) var cloud = false
    var storedLines: [String] {
        (raw?.rawLines ?? []) + [raw?.response?.text].compactMap { $0 }
    }
    private let service: any RecognitionService
    @Published private(set) var lastFailure: TranscriptFailure?
    private let cloudReader: any RecognitionService
    @Published private(set) var completedRead: UUID?
    let imageID = UUID()
    @Published private(set) var raw: Transcription?
    @Published var edit = ReviewText() {
        didSet {
            if oldValue != edit {
                tutor?.invalidate()
                tutor = nil
                confirmed = nil
                grading = nil
            }
        }
    }
    @Published private(set) var confirmed: ConfirmedVersion?
    @Published private(set) var tutor: TutorSession?
    @Published private(set) var grading: MathValidator.Report?
    @Published private(set) var phase = Phase.choose
    private var revision = 0
    private(set) var manuallyReviewed = false
    private var token = UUID()
    private var task: Task<Void, Never>?
    private var timer: Task<Void, Never>?

    private(set) var assignmentID = UUID()
    let original: IntakeSource?
    let store: LearningStore?

    init(image: CGImage, original: IntakeSource? = nil, store: LearningStore? = nil, service: any RecognitionService = DeviceRecognition(), cloudReader: any RecognitionService = MathImageReader(), isMock: Bool = false) {
        self.image = image
        self.original = original
        self.store = store
        self.service = service
        self.cloudReader = cloudReader
        self.isMock = isMock
    }

    enum RereadState {
        case reading
        case finished([String])
    }

    @Published private(set) var reread: [Int: RereadState] = [:]

    var allowsExperimentalReread: Bool {
        #if DEBUG
        !isMock && ProcessInfo.processInfo.arguments.contains("-MathMentorTestMode")
        #else
        false
        #endif
    }
    private var rereadTasks: [Int: Task<Void, Never>] = [:]

    func rowImage(_ number: Int?) -> CGImage? {
        guard let number, let bounds = raw?.evidence[number]?.bounds else { return nil }
        let rect = CGRect(x: bounds.minX * CGFloat(image.width), y: (1 - bounds.maxY) * CGFloat(image.height),
                          width: bounds.width * CGFloat(image.width), height: bounds.height * CGFloat(image.height))
        let padded = rect.insetBy(dx: -6, dy: -4).integral
        return image.cropping(to: padded.intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height)))
    }

    func rereadLine(_ number: Int) {
        guard allowsExperimentalReread, reread[number] == nil, let crop = rowImage(number) else { return }
        reread[number] = .reading
        rereadTasks[number] = Task { [weak self] in
            let text = try? await DeviceRecognition().transcribe(crop)
            guard let self, !Task.isCancelled else { return }
            let options = text?.rawLines.count == 1 ?
                (text?.rawLines ?? []) + (text?.evidence[1]?.alternatives ?? []) : []
            self.reread[number] = .finished(options)
            self.rereadTasks[number] = nil
        }
    }

    func abandon() {
        stop()
        tutor?.invalidate()
        for task in rereadTasks.values { task.cancel() }
        rereadTasks.removeAll()
    }

    var phaseIsReady: Bool {
        if case .reading = phase { return false }
        return true
    }

    func stop() {
        token = UUID()
        task?.cancel()
        timer?.cancel()
        task = nil
        timer = nil
    }

    func cancel() {
        stop()
        phase = .failed("识别已取消，裁剪图仍在。")
    }

    func continueAssignment(_ prior: ReviewSession) {
        assignmentID = prior.assignmentID
        revision = prior.revision
    }

    func chooseMethod() {
        stop()
        phase = .choose
    }

    func start(cloud: Bool = false) {
        guard task == nil else { return }
        if case .editing = phase, raw != nil { return }
        self.cloud = cloud
        lastFailure = nil
        let reader: any RecognitionService = cloud ? cloudReader : service
        stop()
        let id = token
        phase = .reading
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(cloud ? 100 : 25))
            guard let self, self.token == id, !Task.isCancelled else { return }
            self.stop()
            self.phase = .failed("识别超时，请重试或手动录入。")
        }
        task = Task { [weak self, reader, image] in
            do {
                let result = try await reader.transcribe(image)
                guard let self, self.token == id, !Task.isCancelled else { return }
                self.stop()
                self.tutor?.invalidate()
                self.tutor = nil
                self.confirmed = nil
                self.grading = nil
                self.reread = [:]
                self.manuallyReviewed = false
                self.raw = result
                self.edit = ReviewText(result.draft)
                self.phase = .editing
                self.completedRead = UUID()
            } catch {
                guard let self, self.token == id, !Task.isCancelled else { return }
                self.stop()
                if let failure = error as? TranscriptFailure {
                    self.lastFailure = failure
                    self.phase = .failed(failure.reason.rawValue)
                } else if let failure = error as? AIError, failure == .length, cloud {
                    self.phase = .failed("裁剪图过大，请缩小选区或改用本机识别。")
                } else {
                    self.phase = .failed((error as? AIError)?.rawValue ?? "未能可靠读取文字。请检查清晰度和选区，或手动录入。")
                }
            }
        }
    }

    func manual() {
        stop()
        phase = .editing
    }

    func confirm() {
        guard confirmed == nil, !isMock || edit.canConfirm else { return }
        revision += 1
        confirmed = ConfirmedVersion(number: revision, problem: edit.problem, isMock: isMock)
    }

    // 后续批改只能写回仍有效的真实确认版本。
    func saveCorrection(_ draft: ReviewText) {
        var saved = draft
        if saved.unreadable && edit.unreadable &&
            (saved.question != edit.question || saved.steps != edit.steps || saved.answer != edit.answer) {
            saved.unreadable = false
        }
        manuallyReviewed = raw?.payload?.multiple != true || draft.problem.question != edit.question || draft.steps != edit.steps
        if confirmed != nil { tutor?.invalidate(); tutor = nil; confirmed = nil; grading = nil }
        for line in saved.flagged { saved.verify(line) }
        saved.resolveCorrectedTail()
        edit = saved
        manual()
    }

    func accept(_ result: MathValidator.Report, for id: UUID) {
        guard !isMock, confirmed?.id == id else { return }
        guard let version = confirmed else { return }
        if tutor?.context.versionID != id {
            tutor?.invalidate()
            tutor = TutorSession(context: TutorContext(versionID: id, problem: version.problem, report: result))
        }
        grading = result
        if let store, let original {
            store.save(assignmentID, version: version, report: result, raw: storedLines,
                       original: original, input: image, imageID: imageID)
            tutor?.onReply = { [assignmentID] turn in store.append(turn, to: assignmentID) }
        }
    }
}

struct ReviewPage<Notice: View>: View {
    @Environment(\.dynamicTypeSize) private var textSize
    private var largeText: Bool { textSize.isAccessibilitySize }
    @ObservedObject var review: ReviewSession
    @State private var intakeCorrection: CorrectionRequest?
    @State private var resultCorrection: CorrectionRequest?
    @State private var gradingTask:Task<Void,Never>?
    @State private var showingResult = false
    @State private var outcome: GradingOutcome?
    let back: () -> Void
    let replace: () -> Void
    let retake: () -> Void
    let newProblem: () -> Void
    let home: () -> Void
    @State private var afterDismiss: (() -> Void)?
    @State private var checkingError = false
    @State private var consent = false
    @State private var settings = false
    @State private var privacy = false
    @ViewBuilder let notice: () -> Notice

    var body: some View {
        GeometryReader { area in
            ScrollView {
                VStack(spacing: 16) {
                    Image(decorative: review.image, scale: 1, orientation: .up)
                        .resizable().scaledToFit()
                        .frame(maxWidth:.infinity)
                        .frame(height:max(190, area.size.height - (largeText ? 420 : 318)))
                        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius:18))
                    if case .reading = review.phase {} else {
                        HStack(spacing:10) {
                            tool("裁剪","crop",back)
                            tool("重拍","camera",retake)
                            tool("换图","photo",replace)
                        }
                    }
                    notice()
                    content
                }.padding(AppTheme.margin).frame(maxWidth:640).frame(maxWidth:.infinity)
            }
        }
        .toolbar {
            ToolbarItem(placement:.topBarTrailing) {
                Menu {
                    Button("隐私说明") { privacy = true }
                    Button("AI 服务设置") { settings = true }
                    if review.confirmed != nil { Button("查看上次批改") { grade() } }
                } label: { HStack { Image(systemName:"ellipsis.circle"); Text("更多") }.frame(minHeight:44) }
                .accessibilityLabel("更多")
            }
        }
        .alert("智能识别与隐私",isPresented:$privacy) {
            Button("知道了",role:.cancel) {}
        } message: { Text("仅点击智能识别后将裁剪图发送至阿里云百炼。离线识别在设备上完成。") }
        .buttonStyle(MentorButton())
        .overlay { if gradingTask != nil { ProgressView("正在核对数学步骤…").padding().background(.regularMaterial,in:RoundedRectangle(cornerRadius:16)) } }
        .onDisappear { gradingTask?.cancel(); gradingTask = nil }
        .onChange(of: review.completedRead) { _, ready in
            if ready != nil && !review.isMock && !showingResult { grade() }
        }
        .alert("发送当前裁剪区域到阿里云百炼？", isPresented: $consent) {
            Button("取消", role: .cancel) {}
            Button("允许并联网识别") {
                AIConnection.shared.setImageConsent(true)
                review.start(cloud: true)
            }
        } message: { Text("请先裁掉个人信息。仅在你点击联网识别后发送，可能消耗模型额度。许可可在隐私说明关闭。") }
        .sheet(isPresented: $settings) {
            NavigationStack { AISettingsView(connection:.shared, close:{ settings = false }) }
        }
        .sheet(item: $intakeCorrection) { request in
            CorrectionEditor(review: review, request: request) { draft in
                review.saveCorrection(draft)
                intakeCorrection = nil
                grade()
            }
        }
        .fullScreenCover(isPresented: $showingResult, onDismiss: {
            let action = afterDismiss
            afterDismiss = nil
            action?()
        }) {
            resultPage
                .interactiveDismissDisabled()
                .sheet(item: $resultCorrection) { request in
                    CorrectionEditor(review: review, request: request) { draft in
                        review.saveCorrection(draft)
                        grade()
                        resultCorrection = nil
                    }
                }
        }
    }

    private func tool(_ name:String, _ icon:String, _ action:@escaping () -> Void) -> some View {
        Button(action:action) {
            VStack(spacing:6) {
                Image(systemName:icon).font(.title3)
                Text(name).font(.subheadline)
            }.frame(maxWidth:.infinity,minHeight:60)
        }.buttonStyle(MentorButton())
    }

    @ViewBuilder private var content: some View {
        if review.isMock {
            Text("Mock 测试 · 固定示例，不是图片识别结果").foregroundStyle(AppTheme.amber).bold()
        }
        switch review.phase {
        case .reading:
            ProgressView(review.isMock ? "模拟识别中…" : (review.cloud ? "正在联网识别…" : "正在本机识别…"))
                .frame(maxWidth: .infinity).mentorCard()
            Button("取消识别") { review.cancel() }
        case .choose, .failed, .editing:
            if review.isMock { summary }
            else {
                if case .failed(let reason) = review.phase {
                    Text(reason).foregroundStyle(AppTheme.amber)
                    Button("手动录入", action: openCorrection)
                }
                if !AIConnection.shared.imageConsent {
                    Text("智能识别将裁剪图发送至阿里云百炼，请先裁掉个人信息。离线识别仅在本机处理。")
                        .font(.footnote).foregroundStyle(AppTheme.muted)
                }
                Button {
                    if !AIConnection.shared.configured { settings = true }
                    else if !AIConnection.shared.imageConsent { consent = true }
                    else { review.start(cloud: true) }
                } label: {
                    PrimaryButton(title: "开始智能识别 · 推荐", icon: "cloud")
                }.buttonStyle(MentorButton(.existing)).accessibilityIdentifier("review.cloud")
                Button { review.start() } label: {
                    PrimaryButton(title: "使用离线识别 · 免费", icon: "iphone", secondary: true)
                }.buttonStyle(MentorButton(.existing)).accessibilityIdentifier("review.local")
            }
        }
    }

    private func openCorrection() {
        openCorrection(at: review.edit.flagged.first)
    }

    private func openCorrection(at line: OCRLine?) {
        let request = CorrectionRequest(draft: review.phaseIsReady ? review.edit : nil, focusLine: line)
        if showingResult { resultCorrection = request }
        else { intakeCorrection = request }
    }

    private func grade() {
        guard !review.isMock else { return }
        review.confirm()
        guard let version = review.confirmed else { return }
        gradingTask?.cancel()
        let snapshot = review.edit
        let multiple = review.raw?.payload?.multiple == true && !review.manuallyReviewed
        gradingTask = Task {
            let result = await Task.detached(priority:.userInitiated) {
                multiple ? GradingOutcome.unreliable("检测到多道题，请重新裁剪保留一道题。") : snapshot.result
            }.value
            guard !Task.isCancelled else { return }
            gradingTask = nil
            guard review.confirmed?.id == version.id, review.edit == snapshot else { return }
            apply(result,version:version)
        }
    }

    private func apply(_ result:GradingOutcome,version:ConfirmedVersion) {
        checkingError = false
        if case .graded(let report) = result {
            checkingError = review.raw != nil && !review.manuallyReviewed && review.grading == nil && (report.firstError != nil || report.answer == .incorrect || report.process == .incorrect)
            if !checkingError { review.accept(report, for: version.id) }
        }
        if review.grading == nil, let original = review.original {
            let status: MathValidator.Verdict
            if case .unsupported = result { status = .unsupported } else { status = .needsReview }
            let pending = MathValidator.Report(answer: status, process: status, transitions: [], directError: nil)
            review.store?.save(review.assignmentID, version: version, report: pending,
                               raw: review.storedLines, original: original, input: review.image, provisional: true, imageID: review.imageID)
        }
        outcome = result
        showingResult = true
    }

    private var answerLabel: String {
        if review.edit.flagged.contains(where: \.uncertainTail) { return "末行待确认" }
        if review.edit.answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "无最终答案 · 仍可检查步骤"
        }
        let candidate = review.raw?.draft.candidate == true && review.edit.answerSource == review.raw?.draft.answer && review.confirmed == nil
        return (candidate ? "候选答案：" : "答案：") + review.edit.answer
    }

    @ViewBuilder private var summary: some View {
        Text("识别结果").font(.title3.bold())
        VStack(alignment: .leading, spacing: 8) {
            row(review.edit.questionSource, review.edit.question)
            ForEach(review.edit.steps) { step in row(step.source, step.text) }
            Divider()
            Text(verbatim: answerLabel).font(.headline)
            if review.edit.pending(review.edit.answerSource, review.edit.answer) {
                row(review.edit.answerSource, review.edit.answer)
            }
        }
        .padding().frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.mint, in: RoundedRectangle(cornerRadius: 16))
        if review.isMock {
            Button("修正识别", action: openCorrection).frame(minHeight: 44)
            if review.edit.canConfirm {
                Button("确认测试文本") { review.confirm() }.frame(minHeight: 44)
            }
        }
    }

    @ViewBuilder private func row(_ line: OCRLine?, _ text: String) -> some View {
        if let line, review.edit.pending(line, text) {
            Button { openCorrection(at: line) } label: {
                Label("原文第 \(line.number) 行 · \(text)", systemImage: "exclamationmark.circle")
                    .foregroundStyle(AppTheme.amber).multilineTextAlignment(.leading)
                    .frame(minHeight: 44)
            }
        } else if line?.lowConfidence == true && line?.text == text {
            Label(text, systemImage: "info.circle").accessibilityHint("识别置信度较低")
        } else { MathText(text) }
    }

    private func exit(_ action: @escaping () -> Void) {
        afterDismiss = action
        showingResult = false
    }

    private var resultPage: some View {
        NavigationStack {
            if let version = review.confirmed, let outcome {
                GradingResultView(version: version, outcome: outcome, tutor: review.tutor,
                                  checkingError: checkingError, review: review, correctText: {
                                      if checkingError, case .graded(let report) = outcome, let first = report.firstError {
                                          let lines = [review.edit.questionSource] + review.edit.steps.map(\.source) + [review.edit.answerSource]
                                          openCorrection(at: lines[first.line - 1])
                                      } else { openCorrection() }
                                  }, approveError: {
                                      if case .graded(let report) = outcome { review.accept(report, for: version.id) }
                                      checkingError = false
                                  }, recrop: { exit(back) }, recognizeAgain: { review.chooseMethod(); exit({}) },
                                  retake: { exit(retake) }, newProblem: { exit(newProblem) }, home: home)
            } else {
                ProgressView("正在更新批改结果")
            }
        }.tint(AppTheme.teal)

    }
}

struct CorrectionRequest: Identifiable {
    let id = UUID()
    let draft: ReviewText?
    let focusLine: OCRLine?
}

struct CorrectionEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize
    @ObservedObject var review: ReviewSession
    let request: CorrectionRequest
    let save: (ReviewText) -> Void
    @State private var abandoning = false
    @State private var correction: ReviewText
    @State private var ready: Bool

    private var largeText: Bool { textSize.isAccessibilitySize }
    private var focusLine: OCRLine? { request.focusLine }

    init(review: ReviewSession, request: CorrectionRequest, save: @escaping (ReviewText) -> Void) {
        self.review = review
        self.request = request
        self.save = save
        _correction = State(initialValue: request.draft ?? ReviewText())
        _ready = State(initialValue: request.draft != nil)
    }

    var body: some View {
        NavigationStack {
            Group {
                if ready {
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 14) {
                                flaggedFields
                                if correction.question.isEmpty && correction.steps.isEmpty && correction.answer.isEmpty {
                                    Text("暂无转录内容，可对照原图录入。").foregroundStyle(AppTheme.muted)
                                }
                                DetailPage("查看完整裁剪图") {
                                    Image(decorative: review.image, scale: 1, orientation: .up)
                                        .resizable().scaledToFit().frame(maxHeight: 260)
                                }
                                fields
                                recognitionSources
                            }.padding(AppTheme.margin).frame(maxWidth: 640).frame(maxWidth: .infinity)
                        }
                        .task(id: focusLine?.number) {
                            if let number = focusLine?.number { proxy.scrollTo(number, anchor: .top) }
                        }
                    }
                } else {
                    ProgressView("正在准备校对内容")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button { save(correction) } label: {
                    PrimaryButton(title: "确认并重新批改", icon: "checkmark")
                }
                .buttonStyle(MentorButton(.existing)).disabled(!ready)
                .accessibilityIdentifier("review.save")
                .frame(maxWidth: 640)
                .padding(.horizontal, AppTheme.margin).padding(.vertical, 10)
                .frame(maxWidth: .infinity).background(AppTheme.surface)
            }
            .onChange(of: review.phaseIsReady, initial: true) { _, available in
                if available && !ready {
                    correction = review.edit
                    ready = true
                }
            }
            .buttonStyle(MentorButton())
            .scrollDismissesKeyboard(.interactively)
            .background(AppTheme.paper).foregroundStyle(AppTheme.ink)
            .textFieldStyle(.roundedBorder).autocorrectionDisabled()
            .toolbar(.hidden,for:.tabBar).navigationTitle("修正识别").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("返回") { if correction != review.edit { abandoning = true } else { dismiss() } } }
            }
        }.tint(AppTheme.teal)
        .interactiveDismissDisabled(correction != review.edit)
        .alert("放弃本次修正？",isPresented:$abandoning) {
            Button("继续编辑",role:.cancel) {}
            Button("放弃修正",role:.destructive) { dismiss() }
        }
    }

    private func value(for line: OCRLine) -> Binding<String> {
        Binding(get: {
            let edit = correction
            if edit.questionSource == line { return edit.question }
            if edit.answerSource == line { return edit.answer }
            return edit.steps.first(where: { $0.source == line })?.text ?? ""
        }, set: { text in
            if correction.questionSource == line { correction.question = text }
            else if correction.answerSource == line { correction.answer = text }
            else if let index = correction.steps.firstIndex(where: { $0.source == line }) {
                correction.steps[index].text = text
            }
        })
    }

    @ViewBuilder private var flaggedFields: some View {
        let lines = review.edit.flagged
        let displayed = lines + [focusLine].compactMap { $0 }.filter { !lines.contains($0) }
        ForEach(displayed.filter { line in
            correction.questionSource == line || correction.answerSource == line ||
                correction.steps.contains(where: { $0.source == line })
        }, id: \.number) { line in
            VStack(alignment: .leading, spacing: 8) {
                Text("原文第 \(line.number) 行 · 待校对").font(.headline)

                Text(correction.warning(for: line, text: value(for: line).wrappedValue,
                                        isAnswer: correction.answerSource == line) ?? "").font(.subheadline).foregroundStyle(AppTheme.amber)
                TextField("对照图片修正这一行", text: value(for: line), axis: .vertical)
                if let crop = review.rowImage(line.number) {
                    Image(decorative: crop, scale: 1, orientation: .up)
                        .resizable().scaledToFit().frame(maxHeight: 100)
                } else {
                    Image(decorative: review.image, scale: 1, orientation: .up)
                        .resizable().scaledToFit().frame(maxHeight: 200)
                }
                if review.allowsExperimentalReread && review.rowImage(line.number) != nil {
                    switch review.reread[line.number] {
                    case nil:
                        Button("测试局部重读一次") { review.rereadLine(line.number) }.frame(minHeight: 44)
                    case .some(.reading):
                        ProgressView("正在局部重读")
                    case .some(.finished(let alternatives)):
                        let found = !candidates(for: line, from: alternatives).isEmpty
                        Text(found ? "找到待核对候选" : "未找到更可靠结果").font(.footnote)
                    }
                }
                if line.cloudDoubt != nil {
                    Button("原图与此行一致") { correction.verify(line) }.frame(minHeight: 44)
                }
                let original = (review.raw?.alternatives[line.number] ?? []) + (review.raw?.evidence[line.number]?.alternatives ?? [])
                let local: [String] = if case .finished(let options) = review.reread[line.number] { options } else { [] }
                let options = candidates(for: line, from: original + local)
                ForEach(options, id: \.self) { option in
                    Button {
                        value(for: line).wrappedValue = option
                        if correction.steps.last?.source == line && correction.answer.isEmpty &&
                            line.uncertainTail && DraftCleaner.isEquationAnswer(option) {
                            correction.useLastStep()
                        }
                    } label: {
                        Label(option, systemImage: "arrow.turn.down.right")
                    }.frame(minHeight: 44)
                }
                if line.uncertainTail && correction.steps.last?.source == line && correction.answer.isEmpty {
                    Button("移为答案") { correction.useLastStep() }.frame(minHeight: 44)
                    Button("保留为步骤") { correction.verify(line) }.frame(minHeight: 44)
                }
            }.padding().frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.mint, in: RoundedRectangle(cornerRadius: 16))
                .id(line.number)
        }
    }

    private func candidates(for line: OCRLine, from readings: [String]) -> [String] {
        var seen = Set<String>()
        return readings.map { DraftCleaner.clean($0, question: correction.questionSource == line) }
            .filter { candidate in
                !candidate.isEmpty && candidate != value(for: line).wrappedValue &&
                    correction.warning(for: line, text: candidate,
                                       isAnswer: correction.answerSource == line || line.uncertainTail) == nil &&
                    seen.insert(candidate).inserted
            }
    }

    @ViewBuilder private var recognitionSources: some View {
        if let raw = review.raw {
            DetailPage("查看清理后的初稿") {
                let draft = raw.draft
                let lines = [draft.question] + draft.steps + [draft.answer].compactMap { $0 }
                ForEach(lines, id: \.number) { line in
                    Text("原文第 \(line.number) 行   \(line.text)").frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder private var fields: some View {
        Text("按原样校对").font(.title3.bold())
        Text("只改识别错误，保留学生写错的内容。多题或题干不完整时请重新裁剪或换图。")
            .font(.subheadline).foregroundStyle(AppTheme.muted)
        Text("题干").font(.headline)
        TextField("输入一道题", text: $correction.question, axis: .vertical)
        Text("书写步骤（可空）").font(.headline)
        ForEach($correction.steps) { $step in
            let layout = largeText ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            layout {
                TextField("按原样填写", text: $step.text, axis: .vertical)
                Button {
                    let id = step.id
                    if let i = correction.steps.firstIndex(where: { $0.id == id }), i > 0 {
                        correction.steps.swapAt(i, i-1)
                    }
                } label: { Image(systemName: "arrow.up").frame(width: 44, height: 44) }
                .disabled(correction.steps.first?.id == step.id).accessibilityLabel("上移步骤")
                Button {
                    let id = step.id
                    correction.steps.removeAll { $0.id == id }
                } label: { Image(systemName: "trash").frame(width: 44, height: 44) }
                .buttonStyle(MentorButton(.danger)).accessibilityLabel("删除步骤")
            }
        }
        Button { correction.steps.append(ReviewStep(text: "")) } label: {
            Label("添加步骤", systemImage: "plus.circle").frame(minHeight: 44)
        }.foregroundStyle(AppTheme.teal)
        Text("学生答案（可空）").font(.headline)
        TextField("没有写答案时留空", text: $correction.answer, axis: .vertical)
        if correction.answer.isEmpty && !correction.steps.isEmpty {
            Button("将最后一步移为答案") { correction.useLastStep() }.frame(minHeight: 44)
        } else if !correction.answer.isEmpty {
            Button("将答案移回步骤") { correction.returnAnswerToSteps() }.frame(minHeight: 44)
        }
        Toggle("有内容无法辨认", isOn: $correction.unreadable)
    }
}
#endif
