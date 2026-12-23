import SwiftUI

@MainActor @Observable final class RootRoute {
    var tab = 0
    var generation = UUID()
    var cleanup: (() -> Void)?
    func home() {
        cleanup?()
        cleanup = nil
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            tab = 0
            generation = UUID()
        }
    }
}

struct HomeAction: View {
    @Environment(RootRoute.self) private var root
    var body: some View {
        Button("首页") { root.home() }
            .buttonStyle(MentorButton()).accessibilityIdentifier("route.home")
    }
}

// 只让当前可见的一级内容声明根栏，避免深层返回时沿用上个详情的隐藏状态。
private struct RootBar: ViewModifier {
    @Environment(RootRoute.self) private var route
    let tab: Int
    @State private var atRoot = true
    func body(content: Content) -> some View {
        content.toolbar(atRoot && route.tab == tab ? .visible : .automatic, for: .tabBar)
            .onAppear { atRoot = true }
            .onDisappear { if route.tab == tab { atRoot = false } }
    }
}

struct ContentView: View {
    @State private var root = RootRoute()
    var body: some View {
        @Bindable var route = root
        TabView(selection: $route.tab) {
            NavigationStack { HomeView().modifier(RootBar(tab:0)) }.environment(\.learningTrail,["首页"])
                .tabItem { Label("首页", systemImage: "house.fill").accessibilityIdentifier("tab.home") }.tag(0)
            NavigationStack { HistoryView().modifier(RootBar(tab:1)) }.environment(\.learningTrail,["学习记录"])
                .tabItem { Label("学习记录", systemImage: "clock.fill").accessibilityIdentifier("tab.history") }.tag(1)
            NavigationStack { ParentCenter().modifier(RootBar(tab:2)) }.environment(\.learningTrail,["家长辅导"])
                .tabItem { Label("家长辅导", systemImage: "person.2.fill").accessibilityIdentifier("tab.parent") }.tag(2)
        }
        .id(root.generation).environment(root).tint(AppTheme.teal)
        .environment(\.locale, Locale(identifier:"zh-Hans"))
        .environment(\.defaultMinListRowHeight, 48)
        #if DEBUG
        .dynamicTypeSize(ProcessInfo.processInfo.arguments.contains("-IsolatedLightPreview") ? DynamicTypeSize.accessibility1...DynamicTypeSize.accessibility5 : DynamicTypeSize.xSmall...DynamicTypeSize.accessibility5)
        .preferredColorScheme(ProcessInfo.processInfo.arguments.contains("-IsolatedLightPreview") ? .light : nil)
        #endif
    }
}

#Preview { ContentView() }

private struct TrailKey:EnvironmentKey { static let defaultValue:[String] = [] }
extension EnvironmentValues {
    var learningTrail:[String] {
        get { self[TrailKey.self] }
        set { self[TrailKey.self] = newValue }
    }
}
extension View {
    func trail(_ name:String) -> some View {
        transformEnvironment(\.learningTrail) { path in
            if path.last != name { path.append(name) }
        }
    }
}
struct RouteHint:View {
    @Environment(\.learningTrail) private var path
    let title:String
    var body:some View {
        if !path.isEmpty {
            let route = path.last == title ? path : path + [title]
            Text(route.joined(separator:" › ")).font(.footnote).foregroundStyle(AppTheme.muted)
                .lineLimit(1).truncationMode(.middle).accessibilityIdentifier("route.hint")
        }
    }
}
