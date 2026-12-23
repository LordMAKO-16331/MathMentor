#if os(iOS)
import SwiftUI

struct StudentProfile: Codable, Equatable {
    var nickname = ""
    var grade = "初一"
    var goal = ""
}

struct StudentProfileView: View {
    private let store = LearningStore.shared
    @State private var draft = StudentProfile()
    @State private var message = ""
    @State private var loaded = false
    var body: some View {
        let events = store.attempts
        let tests = events.filter(\.retest)
        Form {
            Section {
                TextField("昵称（选填）", text: $draft.nickname).accessibilityIdentifier("student.nickname")
                Picker("年级", selection: $draft.grade) {
                    ForEach(["初一","初二","初三"], id: \.self) { Text($0) }
                }
                TextField("学习目标（选填）", text: $draft.goal, axis: .vertical)
                    .lineLimit(2...6).accessibilityIdentifier("student.goal")
                Button("保存档案") {
                    do {
                        try store.saveProfile(draft)
                        message = "档案已保存到本机"
                    } catch { message = "保存失败，请检查设备空间后重试。" }
                }.buttonStyle(MentorButton(.primary)).accessibilityIdentifier("student.save")
                if !message.isEmpty { Text(message).font(.footnote) }
            } header: { Text("我的学习档案") } footer: {
                Text("无需实名或注册。昵称、年级和目标保存在本机，不会自动发给 AI。更改年级不会改变题目范围。")
            }
            Section("累计学习") {
                NavigationLink { HomeworkList(mistakes: false) } label: {
                    LabeledContent("作业历史", value: "\(store.records.count) 份")
                }
                NavigationLink { AttemptList(retest: false) } label: {
                    LabeledContent("专项练习", value: "\(events.count - tests.count) 次")
                }
                NavigationLink { AttemptList(retest: true) } label: {
                    LabeledContent("独立复测", value: "\(tests.count) 次，\(tests.filter(\.passed).count) 次通过")
                }
                NavigationLink("学情分析") { LearningReport() }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollContentBackground(.hidden).background(AppTheme.paper)
        .toolbar(.hidden,for:.tabBar).navigationTitle("本地学习档案")
        .modifier(DraftExit(dirty: loaded && draft != store.profile))
        .onAppear { if !loaded { draft = store.profile; loaded = true } }
        .onChange(of: draft) { _, _ in message = "" }
        .onChange(of: store.profile) { _, fresh in draft = fresh }
    }
}

extension Skill {
    var familyQuestion: String {
        switch self {
        case .integers: "先不算数值，你怎么判断这一步的正负号？"
        case .rational: "这两个分数的单位一样吗？怎样让它们可以直接相加？"
        case .combine: "哪些项可以放到一组？你比较了哪些字母和次数？"
        case .expand: "括号外的数要和里面哪几项相乘？能逐项指给我看吗？"
        case .transpose: "这一行等式两边分别做了什么，为什么还相等？"
        case .absolute,.power,.root,.product,.factor,.quadratic,.system,.inequality: "你能用自己的话说说「\(info.name)」这一步的依据吗？"
        case .equation: "你会怎样把答案代回原方程，检查左右两边？"
        }
    }
}

extension ProgressSummary {
    static func recent(_ store: LearningStore, now: Date = Date()) -> Self {
        let start = now.addingTimeInterval(-7 * 86400)
        return Self(rows: store.records.filter { (start...now).contains($0.created) },
                    events: store.attempts.filter { (start...now).contains($0.date) })
    }
}

#endif
