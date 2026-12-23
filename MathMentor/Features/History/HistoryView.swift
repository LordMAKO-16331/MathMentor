import SwiftUI

struct HistoryView: View {
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:AppTheme.section) {
                SaveNotice(store:.shared)
                VStack(spacing:6) {
                    entry("作业历史","clock","work") { HomeworkList(mistakes:false) }
                    Divider()
                    entry("错题本","pencil.and.list.clipboard","errors") { HomeworkList(mistakes:true) }
                    Divider()
                    entry("收藏本","star","stars") { Shelf(summary:false) }
                    Divider()
                    entry("知识总结","book","notes") { Shelf(summary:true) }
                    Divider()
                    entry("学情分析","chart.bar","analysis") { LearningReport() }
                }.mentorCard()
                Text("最近学习").font(.title3.bold())
                if let row = LearningStore.shared.records.first { HomeworkLink(row:row).mentorCard() }
                else { EmptyStateView() }
                VStack(spacing:6) {
                    entry("题型卡片","rectangle.stack","cards") { SkillList(practice:false) }
                    Divider()
                    entry("独立复测记录","checkmark.circle","retest") { AttemptList(retest:true) }
                    Divider()
                    entry("练习记录","list.number","practice") { AttemptList(retest:false) }
                }.mentorCard()
            }.padding(AppTheme.margin).frame(maxWidth:640)
        }.navigationTitle("学习记录").background(AppTheme.paper)
    }
    private func entry<V:View>(_ title:String,_ icon:String,_ key:String,@ViewBuilder destination:()->V) -> some View {
        NavigationLink(destination:destination()) {
            HStack(spacing:14) {
                Image(systemName:icon).frame(minWidth:32).foregroundStyle(AppTheme.teal)
                Text(title).font(.headline).foregroundStyle(AppTheme.ink)
                Spacer()
                Image(systemName:"chevron.right").foregroundStyle(AppTheme.muted)
            }.frame(minHeight:46).contentShape(Rectangle())
        }.accessibilityIdentifier("history."+key)
    }
}
