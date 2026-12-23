import SwiftUI

// 只负责外观，交互交给外层 Button 或 NavigationLink。
struct PrimaryButton: View {
    let title: String
    let icon: String
    var secondary = false

    var body: some View {
        Label {
            Text(title).foregroundStyle(secondary ? AppTheme.ink : Color.white)
        } icon: {
            Image(systemName: icon).foregroundStyle(secondary ? AppTheme.teal : Color.white)
        }
        .font(.headline).padding(10).frame(maxWidth: .infinity, minHeight: 56)
        .background(secondary ? AppTheme.surface : AppTheme.action, in: RoundedRectangle(cornerRadius: 16))
        .contentShape(Rectangle())
    }
}

struct FeatureShortcut: View {
    let feature: Feature
    let color: Color
    let background: Color

    var body: some View {
        NavigationLink {
            #if os(iOS)
            if feature.id == Feature.mistakes.id { HomeworkList(mistakes: true) }
            else if feature.id == Feature.summary.id { KnowledgeMap() }
            else if feature.id == Feature.practice.id { SkillList(practice: true) }
            else { ComingSoonView(feature: feature) }
            #else
            ComingSoonView(feature: feature)
            #endif
        } label: {
            VStack(spacing: 9) {
                Image(systemName: feature.icon).font(.title2.weight(.medium))
                    .foregroundStyle(color).padding(14)
                    .frame(minWidth: 58, minHeight: 58)
                    .background(background, in: RoundedRectangle(cornerRadius: 18))
                Text(feature.name).font(.subheadline.weight(.medium)).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity).padding(.vertical,12)
            .background(AppTheme.surface,in:RoundedRectangle(cornerRadius:AppTheme.radius))
            .contentShape(Rectangle())
        }
        .buttonStyle(MentorButton(.existing)).accessibilityIdentifier("home." + feature.id)
    }
}

struct EmptyStateView: View {
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "note.text").font(.title).foregroundStyle(AppTheme.teal)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text("还没有学习记录").font(.headline)
                Text("完成第一次作业分析后，记录会出现在这里。")
                    .font(.subheadline).foregroundStyle(AppTheme.muted)
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.mint.opacity(0.55), in: RoundedRectangle(cornerRadius: AppTheme.radius))
    }
}

struct FeatureGroup: View {
    let title: String
    let items: [Feature]

    var body: some View {
        Section(title) {
            ForEach(items) { item in
                NavigationLink {
                    #if os(iOS)
                    switch item.id {
                    case "history.cards": SkillList(practice: false)
                    case "history.analysis": LearningReport()
                    case "history.retest": AttemptList(retest: true)
                    case "history.work": HomeworkList(mistakes: false)
                    case "history.errors": HomeworkList(mistakes: true)
                    case "profile.local": StudentProfileView()
                    case "profile.parent": LearningReport()
                    case "profile.privacy": PrivacyView(connection: .shared)
                    case "profile.data": LearningManagement()
                    default: ComingSoonView(feature: item)
                    }
                    #else
                    ComingSoonView(feature: item)
                    #endif
                } label: {
                    Label(item.name, systemImage: item.icon).frame(minHeight: 44)
                }
                .accessibilityIdentifier(item.id)
                .listRowBackground(AppTheme.surface)
            }
        }
    }
}
