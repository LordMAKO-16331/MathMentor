import SwiftUI

struct ProfileView: View {
    var body: some View {
        List {
            #if os(iOS)
            NavigationLink {
                AISettingsView(connection: .shared)
            } label: {
                Label("AI 服务设置", systemImage: "sparkles").frame(minHeight: 44)
            }.accessibilityIdentifier("profile.ai")
            #endif
            FeatureGroup(title: "学习与陪伴", items: [
                Feature("profile.local", "本地学习档案", "person.crop.circle", "以后可以在这台设备上建立自己的学习档案。"),
            ])
            FeatureGroup(title: "数据与隐私", items: [
                Feature("profile.data", "数据管理", "tray", "以后可以查看和管理保存在本机的学习资料。"),
                Feature("profile.privacy", "隐私说明", "lock", "这里将说明作业图片和学习记录的用途与保存方式。")
            ])
        }
        .scrollContentBackground(.hidden).background(AppTheme.paper)
        .foregroundStyle(AppTheme.ink).navigationTitle("个人设置").toolbar(.hidden,for:.tabBar)
    }
}
