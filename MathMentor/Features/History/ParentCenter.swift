#if os(iOS)
import SwiftUI

struct ParentCenter: View {
    private let store = LearningStore.shared
    var body: some View {
        let d = store.dashboard(days:7)
        List {
            NavigationLink {
                HomeworkList(mistakes:false,guide:true)
            } label: {
                VStack(alignment:.leading,spacing:10) {
                    Label("AI 家长助手",systemImage:"sparkles").font(.title2.bold())
                    Text("选一道作业，了解错因，学会怎样提问。").font(.subheadline)
                }.padding(20).frame(maxWidth:.infinity,alignment:.leading)
                .foregroundStyle(.white).background(Color(red:0.29,green:0.25,blue:0.70),in:RoundedRectangle(cornerRadius:AppTheme.radius))
            }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear).accessibilityIdentifier("parent.assistant")
            if d.complete > 0 {
                Text("近 7 天 · 有效批改 \(d.complete) 份，待订正 \(d.outstanding) 份").font(.subheadline)
            }
            if let skill = d.recommended.first {
                Section("建议一起回顾 · " + skill.info.name) {
                    if let row = d.sources[skill] {
                        Text(row.current.errorSummary).foregroundStyle(AppTheme.amber)
                        HomeworkLink(row:row)
                    }
                    Text(skill.info.method)
                    Label(skill.familyQuestion,systemImage:"bubble.left")
                    PracticeLink(skill:skill,source:d.sources[skill],retest:false)
                }
            } else {
                Section("试着这样问") { Text("你能把题目的条件讲给我听吗？下一步想做什么，为什么？") }
            }
            Section("学习工具") {
                NavigationLink { KnowledgeMap() } label: { Label("知识点导图",systemImage:"point.3.connected.trianglepath.dotted") }.accessibilityIdentifier("parent.map")
                NavigationLink { SkillList(practice:true) } label: { Label("专项训练",systemImage:"target").foregroundStyle(AppTheme.azure) }
                NavigationLink { LearningReport() } label: { Label("近期学习报告",systemImage:"chart.bar") }.accessibilityIdentifier("profile.parent")
            }
            if d.complete < 5 { Text("样本不足，暂不判断掌握程度。").font(.footnote) }
        }.navigationTitle("家长辅导").scrollContentBackground(.hidden).background(AppTheme.paper)
    }
}

struct Evidence {
    var count = 0, errors = 0
    var label: String {
        if count == 0 { return "未学习" }
        if errors > 0 { return count < 3 ? "有错题 · 样本不足" : "需要巩固" }
        return count < 3 ? "样本不足" : "已有记录"
    }
    static func index(_ store: LearningStore) -> [String:Evidence] {
        var result = [String:Evidence]()
        for row in store.records where row.current.bucket == .right || row.current.bucket == .wrong {
            for item in Concept.related(row) {
                result[item.id,default:Evidence()].count += 1
                if row.current.reliableError && (row.skills.first?.id == item.id || item.id == "distribute") {
                    result[item.id,default:Evidence()].errors += 1
                }
            }
        }
        for event in store.attempts where event.valid {
            let key = event.topicID ?? event.skill.id
            result[key,default:Evidence()].count += 1
            if !event.passed { result[key,default:Evidence()].errors += 1 }
        }
        return result
    }
}

struct KnowledgeMap: View {
    @Environment(\.learningTrail) private var sourceTrail
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.accessibilityVoiceOverEnabled) private var voice
    @State private var list = false
    @State private var zoom: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1
    @State private var reset = UUID()
    private let store = LearningStore.shared
    private var asList: Bool { size >= .xxLarge || voice || list }
    @State private var group = 0
    @State private var selected:String?
    private var nodes:[Concept] { Concept.all.filter { $0.group == group } }
    var body:some View {
        let index = store.conceptIndex()
        VStack(spacing:0) {
            if !asList {
                Picker("知识领域",selection:$group) {
                    ForEach(Concept.groups.indices,id:\.self) { Text(Concept.groups[$0]).tag($0) }
                }.pickerStyle(.menu).frame(minHeight:44)
                .onChange(of:group) { resetView() }
            }
            HStack {
                if size < .xxLarge && !voice {
                    Button(list ? "关系图" : "列表") { list.toggle() }.accessibilityIdentifier("map.list")
                }
                if !asList { Button("复位") { resetView() } }
                Spacer()
                Text(asList ? "按领域浏览" : "箭头从前置知识指向进阶内容").font(.caption)
            }.padding(.horizontal).buttonStyle(MentorButton())
            if asList {
                List {
                    ForEach(Concept.groups.indices,id:\.self) { g in
                        Section(Concept.groups[g]) {
                            ForEach(Concept.all.filter { $0.group == g }) { item in node(item,index) }
                        }
                    }
                }.scrollContentBackground(.hidden)
            } else {
                diagram(index)
            }
        }.trail("知识点导图").background(AppTheme.paper).navigationTitle("知识点导图").navigationBarTitleDisplayMode(.inline).toolbar(.hidden,for:.tabBar)
    }
    private func resetView() { selected = nil; zoom = 1; reset = UUID() }
    private func diagram(_ index:[String:Evidence]) -> some View {
        let items = nodes
        let scale = min(2,max(0.8,zoom * pinch))
        let height = CGFloat(items.count)*112+36
        return ScrollView([.horizontal,.vertical]) {
            ZStack(alignment:.topLeading) {
                Canvas { ctx,_ in
                    for (i,item) in items.enumerated() {
                        for (j,parent) in items.enumerated() where item.parents.contains(parent.id) {
                            let y = CGFloat(j)*112+56, z = CGFloat(i)*112+56
                            let side:CGFloat = 36-CGFloat((i+j)%4)*8
                            let color = AppTheme.teal.opacity(selected == nil || selected == item.id || selected == parent.id ? 1 : 0.15)
                            var path = Path()
                            let x:CGFloat = i == j+1 ? 167 : 54
                            let end = i == j+1 ? z-40 : z
                            if i == j+1 { path.addLines([.init(x:x,y:y+40),.init(x:x,y:end)]) }
                            else { path.addLines([.init(x:x,y:y),.init(x:side,y:y),.init(x:side,y:z),.init(x:x,y:z)]) }
                            let tip = CGPoint(x:x,y:end)
                            if i == j+1 { path.addLines([.init(x:x-5,y:end-7),tip,.init(x:x+5,y:end-7)]) }
                            else { path.addLines([.init(x:x-7,y:end-5),tip,.init(x:x-7,y:end+5)]) }
                            ctx.stroke(path,with:.color(color),lineWidth:2)
                        }
                    }
                }
                ForEach(Array(items.enumerated()),id:\.element.id) { i,item in
                    HStack(spacing:0) {
                        Button { selected = item.id } label: {
                            VStack(alignment:.leading,spacing:4) {
                                Text(item.name).font(.headline)
                                Text((index[item.id] ?? Evidence()).label).font(.caption)
                            }.frame(maxWidth:.infinity,minHeight:60,alignment:.leading).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityHint("突出显示相关连线")
                        NavigationLink { ConceptDetail(node:item).environment(\.learningTrail,sourceTrail + ["知识点导图"]) } label: {
                            Image(systemName:"chevron.right.circle.fill").font(.title2).frame(minWidth:44,minHeight:44)
                        }.accessibilityLabel("查看"+item.name).accessibilityIdentifier("concept."+item.id)
                    }.padding(.horizontal,12).frame(width:226).padding(.vertical,10)
                    .background(selected == item.id ? AppTheme.mint : AppTheme.surface,in:RoundedRectangle(cornerRadius:16))
                    .position(x:167,y:CGFloat(i)*112+56)
                }
            }.frame(width:322,height:height).scaleEffect(scale,anchor:.topLeading)
                .frame(width:322*scale,height:height*scale,alignment:.topLeading)
        }.id(reset).simultaneousGesture(MagnifyGesture().updating($pinch) { value,state,_ in state = value.magnification }
            .onEnded { zoom = min(2,max(0.8,zoom * $0.magnification)) })
    }
    private func node(_ item: Concept,_ index:[String:Evidence]) -> some View {
        let status = index[item.id] ?? Evidence()
        return NavigationLink { ConceptDetail(node:item).environment(\.learningTrail,sourceTrail + ["知识点导图"]) } label: {
            VStack(alignment:.leading,spacing:5) {
                Text(item.name).font(.headline)
                Text(status.label).font(.caption).foregroundStyle(status.errors > 0 ? AppTheme.amber : AppTheme.teal)
            }.frame(maxWidth:.infinity,minHeight:48,alignment:.leading).contentShape(Rectangle())
        }.accessibilityIdentifier("concept."+item.id)
    }
}

struct ConceptDetail: View {
    @Environment(\.learningTrail) private var sourceTrail
    let node: Concept
    private let store = LearningStore.shared
    var body: some View {
        List {
            Section(node.skill == nil ? "本地讲解 · AI 辅助" : "配套练习可本地批改") {
                RouteHint(title:node.name)
                Text(node.plain)
                MathText(node.rule)
                DetailPage("完整例题") {
                    MathText(node.example); Divider(); Text(node.rule)
                    SaveLink(item:LibraryItem(id:"example."+node.id,kind:.lesson,text:node.example,topic:node.id))
                }
                SaveLink(item:LibraryItem(id:"concept."+node.id,kind:.lesson,text:[node.name,node.plain,node.rule,node.example,"易错点 · "+node.trap,node.guide].joined(separator:"\n"),topic:node.id),summary:true)
            }
            Section { Text("家长怎么讲").font(.title3.bold())
                Label(node.trap,systemImage:"exclamationmark.circle")
                Text(node.guide)
                Text("问孩子  “" + node.ask + "”").foregroundStyle(AppTheme.teal)
                NavigationLink("AI 讲解例题") { LessonTutor(node:node) }.foregroundStyle(AppTheme.violet).accessibilityIdentifier("lesson.ai")
            }
            if let skill = node.skill {
                Section { Text("专项训练").font(.title3.bold()).foregroundStyle(AppTheme.azure)
                    NavigationLink("独立作答 · " + skill.info.name) { PracticePage(skill:skill,source:nil,retest:false,topicID:node.id).environment(\.learningTrail,sourceTrail) }
                    NavigationLink("独立复测") { PracticePage(skill:skill,source:nil,retest:true,topicID:node.id).environment(\.learningTrail,sourceTrail) }
                }
            }
            if node.skill == nil {
                NavigationLink("口头训练 · 对照例题自查") {
                    List {
                        Section("请孩子解释") {
                            Text(node.ask)
                            Text("先说出依据，再查看参考。口头自查不计入正确率。").font(.footnote)
                        }
                        DetailPage("参考原理与例题") { Text(node.rule); MathText(node.example) }
                        NavigationLink("AI 辅助讨论") { LessonTutor(node:node) }
                    }.scrollContentBackground(.hidden).background(AppTheme.paper).navigationTitle(node.name).toolbar(.hidden,for:.tabBar)
                }
            }
            Section("相关错题") {
                let rows = store.records.filter { $0.current.reliableError && Concept.related($0).contains(where: { $0.id == node.id }) }
                if rows.isEmpty { Text("暂无已确认错题") }
                ForEach(rows) { row in HomeworkLink(row:row) }
            }
            Section("知识联系") {
                ForEach(Concept.all.filter { node.parents.contains($0.id) || $0.parents.contains(node.id) }) { item in
                    NavigationLink((node.parents.contains(item.id) ? "前置 · " : "进阶 · ") + item.name) { ConceptDetail(node:item) }
                }
            }
        }.scrollContentBackground(.hidden).background(AppTheme.paper).navigationTitle(node.name).toolbar(.hidden,for:.tabBar)
    }
}

private struct LessonTutor: View {
    @State private var session: TutorSession
    init(node:Concept) {
        let input = ConfirmedProblem(question:node.example)
        let context = TutorContext(lesson:node.name + " · " + node.example + "\n" + node.ask,versionID:UUID(),problem:input,report:MathValidator.validate(input))
        _session = State(initialValue:TutorSession(context:context))
    }
    var body: some View { TutorView(session:session) }
}
#endif
