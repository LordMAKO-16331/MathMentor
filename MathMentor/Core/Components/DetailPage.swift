#if os(iOS)
import SwiftUI

struct DetailPage<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content
    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }
    var body: some View {
        NavigationLink {
            ScrollView {
                VStack(alignment:.leading, spacing:16) { content() }
                    .frame(maxWidth:.infinity,alignment:.leading).padding(AppTheme.margin)
            }
            .background(AppTheme.paper).navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden,for:.tabBar)
        } label: {
            Text(title).frame(maxWidth:.infinity,minHeight:44,alignment:.leading)
        }
    }
}

struct DraftExit: ViewModifier {
    let dirty: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var warning = false
    func body(content: Content) -> some View {
        content.navigationBarBackButtonHidden(dirty)
            .toolbar {
                if dirty {
                    ToolbarItem(placement:.topBarLeading) {
                        Button("返回") { warning = true }
                    }
                }
            }
            .interactiveDismissDisabled(dirty)
            .alert("放弃未保存的内容？",isPresented:$warning) {
                Button("继续编辑",role:.cancel) {}
                Button("放弃并返回",role:.destructive) { dismiss() }
            }
    }
}
#endif
