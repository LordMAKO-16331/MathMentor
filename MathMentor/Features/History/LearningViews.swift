#if os(iOS)
import SwiftUI

struct SaveNotice: View {
    let store: LearningStore
    var body: some View {
        if store.saving { ProgressView("正在保存作业…") }
        if let warning = store.warning { Text(warning).foregroundStyle(AppTheme.amber) }
        if !store.failures.isEmpty {
            Button("保存失败，点此重试") {
                for id in store.failures { store.retry(id) }
            }.buttonStyle(MentorButton())
        }
    }
}

private struct UnarchivePrompt: ViewModifier {
    let store: LearningStore
    @Binding var selection: UUID?
    func body(content: Content) -> some View {
        content.alert("从错题本取消归档？", isPresented: Binding(get: { selection != nil },
                            set: { if !$0 { selection = nil } }), presenting: selection) { id in
            Button("取消", role: .cancel) {}
            Button("确认取消归档", role: .destructive) { store.mark(id, archive: .none) }
        } message: { _ in Text("仅从错题本移除本题，作业历史、图片和练习记录会保留。") }
    }
}

struct ArchiveControls: View {
    @State private var removing: UUID?
    let store: LearningStore
    let row: Homework
    var body: some View {
        SaveLink(item:.work(row))
        if row.inMistakeBook {
            Button(row.corrected ? "恢复待订正" : "标记已订正") {
                store.mark(row.id,archive:.automatic,corrected:!row.corrected)
            }.frame(minHeight:44)
            Menu {
                Button("取消归档",role:.destructive) { removing = row.id }
            } label: { Label("更多操作",systemImage:"ellipsis.circle").frame(minHeight:44) }
                .accessibilityIdentifier("work.more")
                .modifier(UnarchivePrompt(store:store,selection:$removing))
        } else if row.current.reliableError {
            Button("重新加入错题本") {
                guard store.record(row.id)?.current.id == row.current.id else { return }
                store.mark(row.id,archive:.automatic,corrected:row.corrected)
            }.buttonStyle(MentorButton()).accessibilityIdentifier("work.rearchive")
        }
    }
}

private struct LocalPhoto: View {
    let url: URL
    var zoomable = false
    @State private var width:CGFloat = 300
    @State private var scale:CGFloat = 1
    @State private var initialScale:CGFloat = 1
    @State private var image: UIImage?
    @State private var missing = false
    var body: some View {
        Group {
            if let image {
                if zoomable {
                    ScrollView([.horizontal,.vertical]) {
                        Image(uiImage:image).resizable().scaledToFit().frame(width:width*scale)
                    }.frame(minHeight:350,maxHeight:520).clipped().contentShape(Rectangle()).onGeometryChange(for:CGFloat.self) { $0.size.width } action: { width = $0 }.simultaneousGesture(MagnifyGesture().onChanged { scale = min(5,max(1,initialScale * $0.magnification)) }.onEnded { _ in initialScale = scale })
                    Button("恢复原图大小") { scale = 1; initialScale = 1 }.buttonStyle(MentorButton())
                } else { Image(uiImage: image).resizable().scaledToFit() }
            }
            else if missing { Label("图片缺失", systemImage: "photo") }
            else { ProgressView() }
        }.task(id: url) {
            let value = await Task.detached { [url] in UIImage(contentsOfFile: url.path)?.preparingForDisplay() }.value
            guard !Task.isCancelled else { return }
            image = value
            missing = value == nil
        }
    }
}

struct HomeworkLink: View {
    @Environment(\.learningTrail) private var sourceTrail
    let row: Homework
    var guide = false
    var body: some View {
        NavigationLink {
            if guide { SavedWorkTutor(row:row) } else { HomeworkDetail(id:row.id).environment(\.learningTrail,sourceTrail) }
        } label: {
            HStack {
                LocalPhoto(url: LearningStore.shared.photo(row.id, .thumbnail)).frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: 5) {
                    MathText(row.current.question).font(.headline).lineLimit(2)
                    Text(row.created.localStamp).font(.caption).foregroundStyle(AppTheme.muted)
                    Assessment(row.current.state)
                    if let skill = row.skills.first { Text(skill.info.name).font(.caption) }
                    if let saved = LearningStore.shared.library.items[LibraryItem.work(row).key] { Text("收藏 \(saved.stars) 星").font(.caption) }
                    if row.inMistakeBook {
                        Text(row.corrected ? "已订正" : "待订正").font(.caption)
                    }
                }
            }
        }.accessibilityIdentifier("homework." + row.id.uuidString)
    }
}

struct HomeworkList: View {
    let mistakes: Bool
    var guide = false
    @State private var filter = WorkFilter()
    @State private var show = false
    private let store = LearningStore.shared
    @State private var query = ""
    @State private var removing: UUID?
    @State private var deleting: UUID?
    @ViewBuilder private func workRow(_ row:Homework) -> some View {
        if guide {
            let eligible = row.current.bucket == .right || row.current.bucket == .wrong
            HomeworkLink(row:row,guide:eligible)
        } else {
            HomeworkLink(row:row).swipeActions(allowsFullSwipe:false) {
                // 左滑只打开确认框，破坏性角色会让列表提前移除行。
                if mistakes { Button("取消归档") { removing = row.id }.tint(.red) }
                else { Button("删除") { deleting = row.id }.tint(.red) }
            }
        }
    }
    var body: some View {
        let rows = filter.results(mistakes ? store.archived : store.records,query)
        let grouped = Dictionary(grouping:rows) { Calendar.current.startOfDay(for:$0.created) }
        List {
            SaveNotice(store:store)
            if guide { NavigationLink("从知识点例题开始") { KnowledgeMap() } }
            if rows.isEmpty {
                Text(store.records.isEmpty || (mistakes && store.archived.isEmpty) ? (mistakes ? "还没有归档题目" : "还没有作业记录") : "没有匹配记录")
                Button("清除筛选条件") { filter = WorkFilter(); query = "" }.buttonStyle(MentorButton())
            }
            ForEach(grouped.keys.sorted(by:>),id:\.self) { date in
                Section(date.localDay) {
                    ForEach(grouped[date] ?? []) { row in
                        workRow(row)
                    }
                }
            }
        }
        .trail(guide ? "辅导选题" : mistakes ? "错题本" : "作业历史")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button { show = true } label: { HStack { Image(systemName:"line.3.horizontal.decrease.circle"); Text("筛选") } }.accessibilityIdentifier("work.filter") }
        .sheet(isPresented:$show) { FilterPage(filter:$filter) { query = "" } }
        .modifier(UnarchivePrompt(store: store, selection: $removing))
        .alert("删除这份作业、图片、辅导和关联练习？", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { id in
            Button("删除", role: .destructive) { store.delete(id) }
            Button("取消", role: .cancel) {}
        }
        .searchable(text: $query, prompt: "搜索题干")
        .toolbar(.hidden,for:.tabBar).navigationTitle(guide ? "选择辅导题目" : mistakes ? "错题本" : "作业历史")
        .scrollContentBackground(.hidden).background(AppTheme.paper)
    }
}

struct HomeworkDetail: View {
    @Environment(\.learningTrail) private var sourceTrail
    private struct Request: Identifiable { let id = UUID(); let row:Homework; let cloud:Bool }
    @State private var request:Request?
    @Environment(\.dynamicTypeSize) private var typeSize
    let id: UUID
    var fromTutor = false
    private let store = LearningStore.shared
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SaveNotice(store: store)
                if let row = store.record(id) {
                    let v = row.current
                    RouteHint(title:"作业详情")
                    Assessment(v.state)
                    MathText(v.question).font(.title3.bold())
                    if v.provisional && v.answerResult != .unsupported { Text("请先对照原图核实作答。") }
                    else {
                        SolutionSummary(question:v.question,answer:v.answer,verified:v.answerResult == .correct)
                        if v.reliableError, let line = v.firstLine { Text("首错第 \(line) 行").foregroundStyle(AppTheme.error) }
                    }
                    if !fromTutor && !v.provisional && (v.bucket == .right || v.bucket == .wrong) {
                        NavigationLink("AI 家长辅导") { SavedWorkTutor(row:row).id(v.id) }.buttonStyle(MentorButton(.guide))
                    } else if v.answerResult == .unsupported || v.process == .unsupported {
                        DetailPage("AI 辅助分析 · 仅供参考") {
                            ExtraAnalysis(version:ConfirmedVersion(number:v.number,problem:.init(question:v.question,steps:v.steps,finalAnswer:v.answer),isMock:false))
                        }
                    }
                    VStack(alignment:.leading,spacing:8) {
                    Text("作业核对").font(.headline)
                    let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment:.leading)) : AnyLayout(HStackLayout())
                    layout {
                        Button("修正识别") { request = Request(row:row,cloud:false) }.accessibilityIdentifier("work.correct")
                        Button("重新联网识别") { request = Request(row:row,cloud:true) }.accessibilityIdentifier("work.online")
                    }
                    Divider()
                    DetailPage("逐步批改") {
                        let input = ConfirmedProblem(question:v.question,steps:v.steps,finalAnswer:v.answer)
                        let unclear = Set(v.lines.compactMap { $0.value == .review ? $0.key-2 : nil })
                        StepCards(problem:input,report:v.savedReport,checkingError:v.provisional,unclear:unclear)
                    }.accessibilityIdentifier("work.steps")
                    Divider()
                    DetailPage("作业原图") { LocalPhoto(url:store.photo(id,.original),zoomable:true) }
                    }.buttonStyle(MentorButton(.row)).mentorCard()
                    ViewThatFits(in:.horizontal) {
                        HStack { ArchiveControls(store:store,row:row) }
                        VStack(alignment:.leading) { ArchiveControls(store:store,row:row) }
                    }
                    Divider()
                    Text("订正与训练").font(.title3.bold())
                    if row.skills.isEmpty { Text("待分类") }
                    if let skill = row.skills.first {
                        VStack(alignment:.leading,spacing:10) {
                        if v.reliableError && v.bucket == .wrong {
                            NavigationLink("原题重做") { PracticePage(skill:skill, source:row, retest:false, redo:true).environment(\.learningTrail,sourceTrail) }.buttonStyle(MentorButton(.training))
                                .accessibilityIdentifier("work.redo")
                            let count = store.attempts.filter { $0.sourceID == id && $0.redo == true }.count
                            if count > 0 { Text("已重新作答 \(count) 次") }
                            PracticeLink(skill:skill,source:row,retest:false)
                        }
                        PracticeLink(skill: skill, source: row, retest: true)
                        }.environment(\.learningTrail,sourceTrail)
                        Text("独立复测通过 \(store.attempts.filter { $0.sourceID == id && $0.retest && $0.passed }.count) 次")
                    }
                    Divider()
                    NavigationLink {
                        WorkTags(work:row)
                    } label: {
                        Label("个人知识点标签 · " + String(row.personalTopics?.count ?? 0),systemImage:"tag")
                    }
                    ForEach(Concept.related(row)) { node in
                        NavigationLink("知识点 · " + node.name) { ConceptDetail(node:node) }
                    }
                    Divider()
                    if !row.previous.isEmpty {
                        DetailPage("历史版本（不计入当前批改）") {
                            ForEach(row.previous,id:\.id) { old in
                                Text(old.correctedAtRevision == true ? "旧稿 · 已标记订正" : "旧稿").font(.headline)
                                MathText(([old.question]+old.steps+[old.answer ?? "未作答"]).joined(separator:"\n"))
                                Assessment(old.state)
                                ForEach(old.dialogue) { turn in MathText(turn.question); MathText(turn.reply) }
                                Divider()
                            }
                        }
                    }
                    Text("辅导记录").font(.title3.bold())
                    if v.dialogue.isEmpty { Text("暂无辅导记录").foregroundStyle(AppTheme.muted) }
                    if !v.dialogue.isEmpty { DetailPage("查看辅导记录") {
                        ForEach(v.dialogue) { pair in
                        Divider()
                        Text((pair.mode ?? .student).rawValue).font(.headline).foregroundStyle(AppTheme.violet)
                        MathText(pair.question).bold()
                        MathText(pair.reply)
                        SaveLink(item:.explanation(pair.id,pair.reply,work:row.id))
                        SaveLink(item:.explanation(pair.id,pair.reply,work:row.id),summary:true)
                        }
                    } }
                } else { Text("记录已删除") }
            }.padding().frame(maxWidth: .infinity, alignment: .leading)
        }.buttonStyle(MentorButton(.row)).background(AppTheme.paper).toolbar(.hidden,for:.tabBar).navigationTitle("作业详情")
            .sheet(item:$request) { entry in HistoryReview(work:entry.row,online:entry.cloud) }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { HomeAction() } }
    }
}

struct LearningManagement: View {
    private let store = LearningStore.shared
    @State private var confirming = false
    @State private var usage = "计算中…"
    var body: some View {
        List {
            SaveNotice(store: store)
            Section("本机匿名学习档案") {
                LabeledContent("作业记录", value: "\(store.records.count)")
                LabeledContent("自动归档错题", value: "\(store.archived.filter { $0.archive == .automatic }.count)")
                LabeledContent("手动收藏", value: "\(store.library.items.values.filter { !$0.summary }.count)")
                LabeledContent("练习与复测", value: "\(store.attempts.count)")
                LabeledContent("本地占用", value: usage)
            }
            Text("记录保存在本机。允许联网识别后，裁剪图会发送至百炼。全部删除会重置学习档案，保留 AI 设置和密钥，无法撤回已发送的图像和文本。")
            Button("删除全部学习记录", role: .destructive) { confirming = true }.buttonStyle(MentorButton(.danger))
        }.task(id: store.dataRevision) {
            let root = store.root
            let total = await Task.detached { LearningStore.directorySize(root) }.value
            guard !Task.isCancelled else { return }
            usage = ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
        }.toolbar(.hidden,for:.tabBar).navigationTitle("数据管理").alert("永久删除本地档案、全部作业图片、辅导、练习和复测记录？", isPresented: $confirming) {
            Button("全部删除", role: .destructive) { store.clear() }
            Button("取消", role: .cancel) {}
        }
    }
}
#endif
