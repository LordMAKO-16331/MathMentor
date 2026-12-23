#if os(iOS)
import SwiftUI

struct LibraryItem: Codable, Identifiable {
    enum Kind: String, Codable, CaseIterable { case work = "作业", exercise = "练习", lesson = "例题", reply = "辅导讲解", note = "个人总结" }
    let id: String
    let kind: Kind
    let text: String
    var topic: String?
    var topicIDs: Set<String>?
    var tags:Set<String> { topicIDs ?? Set([topic].compactMap { $0 }) }
    var tagLabel:String {
        let values = tags.sorted().map { id in Concept.all.first { $0.id == id }?.name ?? id }
        return values.isEmpty ? "未分类" : values.joined(separator:" · ")
    }
    func includesTopic(_ id:String?) -> Bool { id.map { tags.contains($0) } ?? true }
    mutating func toggleTag(_ id:String) {
        var values = tags
        if !values.insert(id).inserted { values.remove(id) }
        topicIDs = values
        topic = values.sorted().first
    }
    var workID: UUID?
    var stars = 1
    var memo = ""
    var date = Date()
    var importedDate:Bool?
    var summary = false
    static func work(_ row: Homework) -> Self {
        Self(id:"work."+row.id.uuidString,kind:.work,text:row.current.question,topic:row.skills.first?.id,topicIDs:Set(row.knowledgeIDs),workID:row.id)
    }
    static func exercise(_ event:PracticeEvent) -> Self {
        Self(id:"practice."+event.id.uuidString,kind:.exercise,text:([event.question]+event.steps+["作答 "+event.answer]).joined(separator:"\n"),topic:event.topicID ?? event.skill.id,workID:event.sourceID)
    }
    static func explanation(_ id:UUID,_ text:String,work:UUID? = nil) -> Self {
        Self(id:"reply."+id.uuidString,kind:.reply,text:text,workID:work)
    }
    var key: String { (summary ? "notes." : "stars.") + id }
}

struct LibraryFile: Codable {
    var items = [String:LibraryItem]()
    var imported = Set<UUID>()
    mutating func importMarks(_ rows:[Homework]) {
        for row in rows where row.bookmarked == true || row.archive == .manual {
            guard imported.insert(row.id).inserted else { continue }
            var item = LibraryItem.work(row)
            item.date = row.updated
            item.importedDate = true
            if items[item.key] == nil { items[item.key] = item }
        }
    }
}

struct SaveLink: View {
    var item: LibraryItem
    var summary = false
    private let store = LearningStore.shared
    var body: some View {
        let key = (summary ? "notes." : "stars.") + item.id
        let saved = store.library.items[key]
        NavigationLink {
            LibraryEditor(item:saved ?? item,summary:summary)
        } label: {
            Label(summary ? (saved == nil ? "存入知识总结" : "编辑总结") :
                  (saved.map { "已收藏 " + String(repeating:"★", count:max(1,min(3,$0.stars))) } ?? "收藏"),
                  systemImage:summary ? "book.closed" : saved == nil ? "star" : "star.fill").frame(minHeight:44)
        }.buttonStyle(MentorButton(summary ? .row : .favorite)).accessibilityIdentifier(summary ? "library.note" : "library.save")
    }
}

struct LibraryEditor: View {
    @State var item:LibraryItem
    let summary:Bool
    private let store = LearningStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var remove = false
    @State private var failed = false
    @State private var dirty = false
    var body: some View {
        let saved = store.library.items[item.key] != nil
        Form {
            if item.kind != .note {
                Section(item.kind.rawValue) {
                    if let id = item.workID, let row = store.record(id) {
                        HomeworkLink(row:row)
                    }
                    if item.kind != .work { MathText(item.text) }
                }
            }
            Section {
                if !summary {
                    Picker("收藏等级",selection:$item.stars) {
                        Text("★ 普通").tag(1); Text("★★ 重点").tag(2); Text("★★★ 经典").tag(3)
                    }
                }
                NavigationLink {
                    TopicPicker(item:$item)
                } label: {
                    VStack(alignment:.leading,spacing:6) {
                        Label("关联知识点",systemImage:"tag").font(.headline)
                        Text(item.tagLabel).foregroundStyle(AppTheme.teal)
                    }
                }.accessibilityIdentifier("library.topics")
                Text(summary ? "个人总结" : "收藏备注").font(.headline)
                TextField(summary ? "解题方法、易错点或个人理解" : "添加简短备注",text:$item.memo,axis:.vertical)
                    .lineLimit(2...10).accessibilityIdentifier("library.memo")
                if saved { Text(item.importedDate == true ? "旧收藏 · 原收藏日期未知" : item.date.localStamp).font(.footnote) }
            }
            Button(summary ? "保存总结" : "保存收藏") { commit(false) }
                .buttonStyle(MentorButton(.primary)).accessibilityIdentifier("library.commit")
                .disabled(item.kind == .note && item.memo.allSatisfy(\.isWhitespace))
            if saved {
                Button(summary ? "删除总结" : "取消收藏",role:.destructive) { remove = true }.accessibilityIdentifier("library.remove")
            }
        }.navigationTitle(summary ? "知识总结" : "收藏设置").toolbar(.hidden,for:.tabBar)
        .scrollContentBackground(.hidden).background(AppTheme.paper)
        .modifier(DraftExit(dirty:dirty))
        .onAppear { item.summary = summary }
        .onChange(of:item.memo) { dirty = true }
        .onChange(of:item.stars) { dirty = true }
        .onChange(of:item.tags) { dirty = true }
        .alert(summary ? "删除这条总结？" : "取消这项收藏？",isPresented:$remove) {
            Button("取消",role:.cancel) {}
            Button("确认",role:.destructive) { commit(true) }
        } message: { Text("原作业、错题和练习记录将保留。") }
        .alert("无法保存，请检查存储空间后重试",isPresented:$failed) {}
    }
    private func commit(_ removing:Bool) {
        if store.library.items[item.key] == nil { item.date = Date() }
        do { try store.updateLibrary(item,remove:removing); dismiss() } catch { failed = true }
    }
}

struct Shelf: View {
    let summary:Bool
    private let store = LearningStore.shared
    @State private var stars = 0
    @State private var byRank = false
    @State private var filter = WorkFilter()
    @State private var query = ""
    @State private var show = false
    @State private var note = LibraryItem(id:UUID().uuidString,kind:.note,text:"",summary:true)
    private func sourceDate(_ item:LibraryItem,_ rows:[UUID:Homework]) -> Date {
        if item.kind == .work, let id = item.workID,let row = rows[id] { return row.created }
        return item.date
    }
    private func entries(_ rows:[UUID:Homework]) -> [LibraryItem] {
        return store.library.items.values.filter { item in
            guard item.summary == summary, stars == 0 || item.stars == stars else { return false }
            if let id = item.workID, rows[id] == nil { return false }
            if item.kind == .work, let id = item.workID, let row = rows[id] {
                return filter.matches(row,topic:item.includesTopic(filter.topic) ? filter.topic : nil) && (query.isEmpty || row.current.question.localizedStandardContains(query) || item.memo.localizedStandardContains(query))
            }
            return filter.domain == nil && filter.state == nil && filter.includes(item.date)
                && item.includesTopic(filter.topic)
                && (query.isEmpty || (item.text+item.memo).localizedStandardContains(query))
        }.sorted { byRank && $0.stars != $1.stars ? $0.stars > $1.stars : sourceDate($0,rows) > sourceDate($1,rows) }
    }
    var body: some View {
        let rows = Dictionary(uniqueKeysWithValues:store.records.map { ($0.id,$0) })
        let items = entries(rows)
        let days = Dictionary(grouping:items) { Calendar.current.startOfDay(for:sourceDate($0,rows)) }
        List {
            if summary {
                NavigationLink("写一条总结") { LibraryEditor(item:note,summary:true) }
            } else {
                Picker("等级",selection:$stars) {
                    Text("全部").tag(0)
                    ForEach(1...3,id:\.self) { Text("\($0) 星").tag($0) }
                }
                Toggle("优先显示高星收藏",isOn:$byRank)
            }
            if items.isEmpty { Text(summary ? "暂无匹配的总结" : "暂无匹配的收藏") }
            if byRank {
                ForEach(items,id:\.key) { item in entry(item,rows) }
            } else {
                ForEach(days.keys.sorted(by:>),id:\.self) { day in
                    Section(day.localDay) {
                        ForEach(days[day] ?? [],id:\.key) { item in entry(item,rows) }
                    }
                }
            }
        }.navigationTitle(summary ? "知识总结" : "收藏本").searchable(text:$query,prompt:"题干或备注")
        .onAppear { note = LibraryItem(id:UUID().uuidString,kind:.note,text:"",summary:true) }
        .toolbar(.hidden,for:.tabBar).toolbar { Button { show = true } label: { HStack { Image(systemName:"line.3.horizontal.decrease.circle"); Text("筛选") } } }
        .sheet(isPresented:$show) { FilterPage(filter:$filter) { stars = 0; query = ""; byRank = false } }
        .scrollContentBackground(.hidden).background(AppTheme.paper)
    }
    @ViewBuilder private func entry(_ item:LibraryItem,_ rows:[UUID:Homework]) -> some View {
        let topic = item.tagLabel
        if item.kind == .work, let id = item.workID, let row = rows[id] {
            HomeworkLink(row:row)
        }
        NavigationLink { LibraryEditor(item:item,summary:summary) } label: {
            VStack(alignment:.leading,spacing:7) {
                Text(item.kind.rawValue + " · " + topic).font(.caption).foregroundStyle(AppTheme.muted)
                if item.kind != .work && !item.text.isEmpty { MathText(String(item.text.prefix(90))) }
                if !item.memo.isEmpty { Text(item.memo).lineLimit(3) }
                let action = summary ? "查看总结" : String(repeating:"★",count:max(1,min(3,item.stars)))+" · 编辑收藏"
                Text(action + " · " + (item.importedDate == true ? "旧收藏" : item.date.localDay)).font(.subheadline.bold()).foregroundStyle(AppTheme.teal)
            }.frame(minHeight:44)
        }.accessibilityIdentifier("library.edit."+item.id)
    }
}

extension Date {
    var localDay:String { formatted(.dateTime.year().month().day().locale(Locale(identifier:"zh_Hans_CN"))) }
    var localStamp:String { formatted(.dateTime.year().month().day().hour().minute().locale(Locale(identifier:"zh_Hans_CN"))) }
}
#endif

#if os(iOS)
struct TopicPicker:View {
    @Binding var item:LibraryItem
    @State private var query = ""
    var body:some View {
        List {
            if !item.tags.isEmpty {
                Section("已选 · 点击移除") {
                    ForEach(item.tags.sorted(),id:\.self) { id in
                        Button { item.toggleTag(id) } label: {
                            Label(Concept.all.first { $0.id == id }?.name ?? id,systemImage:"xmark.circle")
                        }
                    }
                }
            }
            ForEach(Concept.groups.indices,id:\.self) { i in
                let rows = Concept.all.filter { $0.group == i && (query.isEmpty || $0.name.localizedStandardContains(query)) }
                if !rows.isEmpty {
                    Section(Concept.groups[i]) {
                        ForEach(rows) { node in
                            Button { item.toggleTag(node.id) } label: {
                                Label(node.name,systemImage:item.tags.contains(node.id) ? "checkmark.circle.fill" : "circle")
                                    .frame(maxWidth:.infinity,minHeight:44,alignment:.leading).contentShape(Rectangle())
                            }.accessibilityValue(item.tags.contains(node.id) ? "已选" : "未选")
                            .accessibilityIdentifier("topic."+node.id)
                        }
                    }
                }
            }
        }.navigationTitle("关联知识点").searchable(text:$query,prompt:"查找知识点")
        .scrollContentBackground(.hidden).background(AppTheme.paper).toolbar(.hidden,for:.tabBar)
    }
}
#endif
#if os(iOS)
struct WorkTags: View {
    let work:Homework
    @State private var item:LibraryItem
    @Environment(\.dismiss) private var dismiss
    init(work:Homework) {
        self.work = work
        var draft = LibraryItem.work(work)
        draft.topicIDs = work.personalTopics ?? []
        _item = State(initialValue:draft)
    }
    var body:some View {
        TopicPicker(item:$item)
            .safeAreaInset(edge:.bottom) {
                Button("保存个人标签") {
                    LearningStore.shared.tagWork(work.id,topics:item.tags)
                    dismiss()
                }.buttonStyle(MentorButton(.primary)).padding().background(AppTheme.paper)
            }.modifier(DraftExit(dirty:item.tags != (work.personalTopics ?? [])))
    }
}
#endif
