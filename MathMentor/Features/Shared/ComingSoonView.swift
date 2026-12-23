import SwiftUI

struct Feature: Identifiable {
    let id: String
    let name: String
    let icon: String
    let detail: String

    init(_ id: String, _ name: String, _ icon: String, _ detail: String) {
        self.id = id
        self.name = name
        self.icon = icon
        self.detail = detail
    }

    static let camera = Feature("camera", "拍照检查作业", "camera.fill", "以后可以拍下一道题，核对题目和自己的解题步骤。")
    static let album = Feature("album", "从相册导入", "photo", "以后可以从相册选择作业照片，截取想分析的题目。")
    static let mistakes = Feature("mistakes", "错题重做", "book.fill", "以后可以在这里回顾做错的题目，找到需要加强的知识点。")
    static let practice = Feature("practice", "专项训练", "target", "以后可以针对薄弱知识点，换一道相似的题练一练。")
    static let summary = Feature("summary", "知识点导图", "rectangle.on.rectangle", "以后可以按题型梳理解题思路，了解每一步为什么这样做。")
}

struct ComingSoonView: View {
    let feature: Feature
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image(systemName: feature.icon)
                    .font(.largeTitle).foregroundStyle(AppTheme.teal)
                    .frame(width: 84, height: 84).background(AppTheme.mint, in: Circle())
                    .accessibilityHidden(true)
                Text(feature.name).font(.title.bold()).accessibilityAddTraits(.isHeader)
                Text("功能正在开发中").font(.headline).accessibilityIdentifier("comingSoon")
                Text(feature.detail).foregroundStyle(AppTheme.muted)
                Button { dismiss() } label: {
                    PrimaryButton(title: "返回", icon: "arrow.left")
                }
                .buttonStyle(MentorButton(.existing)).accessibilityIdentifier("comingSoon.back").padding(.top)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, AppTheme.margin).padding(.top, 64)
            .frame(maxWidth: 480)
        }
        .frame(maxWidth: .infinity)
        .toolbar(.hidden,for:.tabBar).foregroundStyle(AppTheme.ink).background(AppTheme.paper)
    }
}
