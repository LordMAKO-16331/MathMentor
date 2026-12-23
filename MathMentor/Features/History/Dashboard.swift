#if os(iOS)
import SwiftUI

struct Dashboard {
    struct Counts {
        var practice = 0, right = 0, tests = 0, passed = 0
    }
    var processErrors = 0
    var total = 0, right = 0, wrong = 0, review = 0, blank = 0, unsupported = 0
    var outstanding = 0, corrected = 0, tests = 0, passed = 0, uncertain = 0, submissions = 0
    var groups: [String:[Homework]] = [:]
    var reasons = [String]()
    var recommended = [Skill]()
    var sources: [Skill:Homework] = [:]
    var skills: [Skill:Counts] = [:]
    var validUntil = Date.distantFuture
    var complete: Int { right + wrong }
    var empty: Bool { total == 0 && submissions == 0 }

    init(rows: [Homework], events: [PracticeEvent], days: Int, now: Date) {
        let span = Double(days)*86400
        let start = days == 0 ? Date.distantPast : now.addingTimeInterval(-span)
        var priority: [Skill:Int] = [:]
        var oldest = Date.distantFuture
        for row in rows where (start...now).contains(row.created) {
            total += 1
            oldest = min(oldest, row.created)
            switch row.current.bucket {
            case .right: right += 1
            case .wrong: wrong += 1
            
            case .review: review += 1
            case .blank: blank += 1
            case .unsupported: unsupported += 1
            }
            if row.current.state == .process { processErrors += 1 }
            guard row.current.reliableError else { continue }
            if row.inMistakeBook {
                if row.corrected { corrected += 1 } else { outstanding += 1 }
            }
            groups[row.current.errorSummary, default: []].append(row)
            let tags = row.skills
            if let first = tags.first { priority[first, default: 0] += 1 }
            for tag in tags where sources[tag] == nil { sources[tag] = row }
        }
        for event in events where (start...now).contains(event.date) {
            submissions += 1
            oldest = min(oldest, event.date)
            guard event.valid else { uncertain += 1; continue }
            if !event.passed { priority[event.skill, default: 0] += 1 }
            if event.retest {
                tests += 1
                skills[event.skill, default: Counts()].tests += 1
                if event.passed { passed += 1; skills[event.skill, default: Counts()].passed += 1 }
            } else {
                skills[event.skill, default: Counts()].practice += 1
                if event.passed { skills[event.skill, default: Counts()].right += 1 }
            }
        }
        reasons = groups.keys.sorted { groups[$0]!.count > groups[$1]!.count }
        recommended = Skill.allCases.filter { priority[$0] != nil }.sorted { priority[$0,default:0] > priority[$1,default:0] }
        if days > 0 && oldest != .distantFuture { validUntil = oldest.addingTimeInterval(span) }
    }
}

final class DashboardCache {
    private var values = [Int:Dashboard]()
    func reset() { values.removeAll() }
    func snapshot(days: Int, now: Date, rows: [Homework], events: @autoclosure () -> [PracticeEvent]) -> Dashboard {
        if let cached = values[days], now < cached.validUntil { return cached }
        let value = Dashboard(rows: rows, events: events(), days: days, now: now)
        values[days] = value
        return value
    }
}

extension LearningStore {
    func dashboard(days: Int, now: Date = Date()) -> Dashboard {
        _ = dataRevision
        return dashboardCache.snapshot(days: days, now: now, rows: records, events: attempts)
    }
}

struct LearningReport: View {
    var body: some View { DashboardPage() }
}

private struct DashboardPage: View {
    @State private var days = 0
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.scenePhase) private var phase
    @State private var clock = Date()
    private let store = LearningStore.shared

    var body: some View {
        let d = store.dashboard(days: days, now: max(clock, Date()))
        List {
            Group {
                Picker("统计范围", selection: $days) {
                    Text("全部").tag(0); Text("近 7 天").tag(7); Text("近 30 天").tag(30)
                }.pickerStyle(.segmented)
            }
            if d.empty {
                ContentUnavailableView("这段时间还没有学习记录",
                                       systemImage: "book.closed", description: Text("完成作业或提交练习后，这里会展示学习情况。"))
                    .listRowBackground(Color.clear)
            } else {
                Section { Text("学习概况").font(.title3.bold())
                    let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
                    layout {
                        metric("已完成", "\(d.complete)", AppTheme.green)
                        metric("待订正", "\(d.outstanding)", AppTheme.orange)
                        metric("正确率", d.complete == 0 ? "—" : "\(d.right*100/d.complete)%", AppTheme.blue)
                    }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                    if d.complete > 0 {
                        GeometryReader { g in
                            HStack(spacing:0) {
                                AppTheme.teal.frame(width:g.size.width * CGFloat(d.right) / CGFloat(d.complete))
                                AppTheme.gold.frame(width:g.size.width * CGFloat(d.processErrors) / CGFloat(d.complete))
                                AppTheme.error
                            }.clipShape(Capsule())
                        }.frame(height:10).accessibilityHidden(true)
                        Label("正确 \(d.right) 份",systemImage:WorkState.correct.icon).foregroundStyle(AppTheme.teal)
                        Label("答案错误 \(d.wrong-d.processErrors) 份",systemImage:WorkState.wrong.icon).foregroundStyle(AppTheme.error)
                        Text("正确率按 \(d.complete) 份有效作业计算，未写步骤仅核对答案。").font(.footnote)
                    }
                    Label("答案正确、过程有误 \(d.processErrors) 份",systemImage:WorkState.process.icon).foregroundStyle(AppTheme.gold)
                    Text("全部作业 \(d.total) 份")
                    Text("待核对 \(d.review) · 未作答 \(d.blank) · 超范围 \(d.unsupported)").font(.subheadline)
                    if d.complete < 5 { Label("样本不足，暂不判断掌握程度。", systemImage: "info.circle").font(.footnote) }
                }
                Section("订正与独立复测") {
                    Text("已手动订正 \(d.corrected) 份")
                    Text("复测 \(d.tests) 次 · 通过 \(d.passed) 次")
                    if d.uncertain > 0 { Text("另有 \(d.uncertain) 次作答待核对").font(.caption) }
                }
                Section("学习详情") {
                    NavigationLink {
                        List { practice(d); suggestions(d) }.scrollContentBackground(.hidden).background(AppTheme.paper)
                            .toolbar(.hidden,for:.tabBar).navigationTitle("知识点与练习")
                            .toolbar(.hidden,for:.tabBar)
                    } label: {
                        Label("知识点与练习", systemImage:"lightbulb")
                    }.accessibilityIdentifier("report.skills")
                    NavigationLink {
                        List {
                            if d.reasons.isEmpty { Text("暂无已确认错误") }
                            ForEach(d.reasons, id: \.self) { reason in
                                let matches = d.groups[reason] ?? []
                                Section(reason + " · \(matches.count) 份") {
                                    ForEach(matches) { HomeworkLink(row: $0) }
                                }
                            }
                        }.scrollContentBackground(.hidden).background(AppTheme.paper).toolbar(.hidden,for:.tabBar).navigationTitle("错误与作业").toolbar(.hidden,for:.tabBar)
                    } label: {
                        Label("错误与作业",systemImage:"doc.text.magnifyingglass")
                    }.accessibilityIdentifier("report.errors")
                }
                if let focus = d.recommended.first {
                    Section("优先回顾") {
                        MathText(focus.info.method)
                        if let item = Concept.all.first(where: { $0.id == focus.id }) {
                            NavigationLink(focus.info.name) { ConceptDetail(node:item) }
                        }
                        if let row = d.sources[focus] { HomeworkLink(row:row) }
                        PracticeLink(skill:focus,source:d.sources[focus],retest:false)
                    }
                }
                DetailPage("统计说明") {
                    Text("按作业创建和作答提交时间筛选。正确率只计算可完整判断的作业；待核对作业中已确认的错误仍可查看。手动订正不代表复测通过。").font(.footnote)
                }
            }

        }
        .toolbar(.hidden,for:.tabBar).navigationTitle("学情分析")
        .scrollContentBackground(.hidden).background(AppTheme.paper)
        .onAppear { clock = Date() }
        .onChange(of: phase) { _, state in if state == .active { clock = Date() } }
        .task(id: d.validUntil) {
            guard d.validUntil != .distantFuture else { return }
            do { try await Task.sleep(for: .seconds(max(0.1, d.validUntil.timeIntervalSinceNow + 0.1))) }
            catch { return }
            clock = Date()
        }
    }

    private func metric(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 6) {
            Text(value).font(.title2.bold()).monospacedDigit()
            Text(label).font(.subheadline)
        }.padding(.vertical, 16).frame(maxWidth: .infinity)
            .foregroundStyle(AppTheme.ink).background(color, in: RoundedRectangle(cornerRadius: 16))
    }

    private func practice(_ d: Dashboard) -> some View {
        Section("知识点练习") {
            if d.skills.isEmpty { Text("暂无有效练习").foregroundStyle(AppTheme.muted) }
            ForEach(Skill.allCases) { skill in
                if let count = d.skills[skill] {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(skill.info.name).font(.headline)
                        if count.practice > 0 {
                            Text("练习 \(count.practice) 次 · 正确率 \(count.right*100/count.practice)%")
                            ProgressView(value: Double(count.right)/Double(count.practice))
                        }
                        if count.tests > 0 { Text("复测 \(count.tests) 次 · 通过 \(count.passed) 次").font(.subheadline) }
                    }
                }
            }
        }
    }

    private func suggestions(_ d: Dashboard) -> some View {
        Section("推荐练习") {
            if d.recommended.isEmpty { Text("暂无可推荐的错误样本") }
            ForEach(d.recommended) { skill in
                VStack(alignment:.leading) {
                    NavigationLink {
                        SkillCard(skill: skill, source: d.sources[skill])
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(skill.info.name).font(.headline)
                            Text("可以这样问").font(.caption).foregroundStyle(AppTheme.teal)
                            Text("“" + skill.familyQuestion + "”")
                        }.padding(.vertical, 6)
                    }
                }
            }
            Group { Text("先听孩子解释这一步，留时间自行检查。订正后隔一天再独立做一道同类题。").font(.subheadline) }
        }
    }
}
#endif
