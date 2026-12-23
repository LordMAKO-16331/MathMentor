import SwiftUI

struct HomeView: View {
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.section) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 8) {
                        FoldedMark().frame(width: 32, height: 30)
                        Text("MathMentor").font(.headline).foregroundStyle(AppTheme.teal)
                    }
                    Text("一起检查作业").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                }
                VStack(spacing: 12) {
                    HomeHeroIllustration().frame(height: 138)
                    action(.camera)
                    action(.album, secondary: true)
                }
                .padding(16).background(AppTheme.mint, in: RoundedRectangle(cornerRadius: AppTheme.radius))
                VStack(alignment: .leading, spacing: 16) {
                    heading("订正与巩固")
                    let layout = size >= .xxLarge ? AnyLayout(VStackLayout(spacing: 16)) :
                        AnyLayout(HStackLayout(alignment: .top, spacing: 8))
                    layout {
                        FeatureShortcut(feature: .mistakes, color: AppTheme.azure, background: AppTheme.blue)
                        FeatureShortcut(feature: .practice, color: AppTheme.amber, background: AppTheme.orange)
                        FeatureShortcut(feature: .summary, color: AppTheme.teal, background: AppTheme.green)
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    heading("最近学习")
                    #if os(iOS)
                    SaveNotice(store: .shared)
                    if let row = LearningStore.shared.records.first {
                        HomeworkLink(row: row).buttonStyle(MentorButton(.existing))
                    } else { EmptyStateView() }
                    #else
                    EmptyStateView()
                    #endif
                }
            }
            .frame(maxWidth: 600).padding(AppTheme.margin).frame(maxWidth: .infinity)
        }
        .foregroundStyle(AppTheme.ink).background(AppTheme.paper)
        .toolbar { ToolbarItem(placement: .primaryAction) {
            NavigationLink { ProfileView() } label: {
                HStack { Image(systemName: "person.crop.circle"); Text("设置") }.frame(minWidth:44,minHeight:44)
            }.accessibilityLabel("个人设置").accessibilityIdentifier("home.settings")
        } }
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.title3.bold()).accessibilityAddTraits(.isHeader)
    }

    private func action(_ feature: Feature, secondary: Bool = false) -> some View {
        NavigationLink {
            #if os(iOS)
            ImageIntakeView(startWithCamera: feature.id == Feature.camera.id)
            #else
            ComingSoonView(feature: feature)
            #endif
        } label: {
            PrimaryButton(title: feature.name, icon: feature.icon, secondary: secondary)
        }
        .buttonStyle(MentorButton(.existing)).accessibilityIdentifier("home." + feature.id)
    }
}

private struct FoldedMark: View {
    var body: some View {
        Canvas { context, _ in
            func facet(_ points: [CGPoint], _ color: Color) {
                var path = Path()
                path.addLines(points)
                path.closeSubpath()
                context.fill(path, with: .color(color))
            }
            facet([.init(x: 0,y: 2), .init(x: 16,y: 14), .init(x: 3,y: 28)], AppTheme.teal)
            facet([.init(x: 0,y: 2), .init(x: 16,y: 24), .init(x: 32,y: 2), .init(x: 16,y: 13)], .mint)
            facet([.init(x: 32,y: 2), .init(x: 29,y: 28), .init(x: 16,y: 14)], AppTheme.teal)
        }.accessibilityHidden(true)
    }
}
