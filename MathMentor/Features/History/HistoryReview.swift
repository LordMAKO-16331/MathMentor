#if os(iOS)
import SwiftUI

struct HistoryReview: View {
    let work: Homework
    let online: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var session: ReviewSession?
    @State private var error = ""
    @State private var visible = true
    @State private var saving = false
    private let store = LearningStore.shared

    var body: some View {
        Group {
            if let session {
                HistoryDraft(session:session,online:online,save:save)
            } else if error.isEmpty { ProgressView("正在读取作业图片") }
            else { ContentUnavailableView(error,systemImage:"photo.badge.exclamationmark") }
        }
        .overlay(alignment:.topTrailing) {
            if session == nil { Button("关闭") { dismiss() }.buttonStyle(MentorButton()).padding() }
        }
        .overlay { if saving { ProgressView("正在重新批改").mentorCard() } }
        .task {
            let url = store.photo(work.id,.input)
            let image = await Task.detached { UIImage(contentsOfFile:url.path)?.cgImage }.value
            guard !Task.isCancelled else { return }
            guard let image else { error = "找不到对应裁剪图，请返回作业查看原图"; return }
            let review = ReviewSession(image:image)
            if !online {
                review.edit.question = work.current.question
                review.edit.steps = work.current.steps.map { ReviewStep(text:$0) }
                review.edit.answer = work.current.answer ?? ""
                review.manual()
            }
            session = review
        }
        .onDisappear { visible = false; session?.abandon() }
        .alert("保存未完成",isPresented:Binding(get:{ !error.isEmpty && session != nil },set:{ if !$0 { error = "" } })) {
            Button("知道了") {}
        } message: { Text(error) }
    }

    private func save(_ draft:ReviewText) {
        guard !saving, let session else { return }
        saving = true
        var confirmed = draft
        for line in draft.flagged { confirmed.verify(line) }
        confirmed.resolveCorrectedTail()
        if session.raw?.payload?.multiple == true && draft == session.edit {
            saving = false
            error = "检测到多道题，请只保留其中一道再确认。"
            return
        }
        let snapshot = confirmed
        let raw = online ? session.storedLines : work.current.transcription ?? work.raw
        Task {
            let outcome = await Task.detached { snapshot.result }.value
            saving = false
            guard visible else { return }
            if case .unreliable(let issue) = outcome { error = issue; return }
            if store.regrade(work.id,expected:work.current.id,draft:snapshot,outcome:outcome,raw:raw) {
                dismiss()
            } else { error = "作业已变化或保存失败，请返回作业查看最新状态。" }
        }
    }
}

private struct HistoryDraft: View {
    @ObservedObject var session:ReviewSession
    let online:Bool
    let save:(ReviewText)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var settings = false
    var body:some View {
        switch session.phase {
        case .editing:
            CorrectionEditor(review:session,request:CorrectionRequest(draft:session.edit,focusLine:session.edit.flagged.first),save:save)
        default:
            NavigationStack {
                ScrollView {
                    VStack(spacing:18) {
                        Image(decorative:session.image,scale:1).resizable().scaledToFit()
                        if case .reading = session.phase {
                            ProgressView("正在联网识别")
                            Button("取消识别") { session.cancel() }
                        } else {
                            if case .failed(let reason) = session.phase { Text(reason).foregroundStyle(AppTheme.error) }
                            Text("仅发送这张裁剪图至阿里云百炼。请确认没有个人信息。确认新稿前保留原记录。")
                            Button(AIConnection.shared.configured ? "同意并联网识别" : "配置 AI 服务") {
                                if !AIConnection.shared.configured { settings = true; return }
                                AIConnection.shared.setImageConsent(true)
                                session.start(cloud:true)
                            }.buttonStyle(MentorButton(.primary))
                        }
                    }.padding()
                }.navigationTitle("重新识别").toolbar { Button("取消") { session.stop(); dismiss() } }
                .sheet(isPresented:$settings) { NavigationStack { AISettingsView(connection:.shared,close:{ settings = false }) } }
            }
        }
    }
}
#endif
