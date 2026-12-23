#if os(iOS)
import SwiftUI
import Combine
import PhotosUI
import AVFoundation

@MainActor
final class IntakeSession: ObservableObject {
    @Published var draft: IntakeDraft?
    @Published var replacing = false
    @Published var message: String?
    @Published var denied = false
    @Published var camera = false
    @Published var album = false
    @Published var confirmed: IntakeDraft?
    @Published var review: ReviewSession?
    private var realReview: ReviewSession?
    @Published var showingReview = false
    @Published var pending: IntakeDraft?
    let processor = ImageProcessor()

    private let makeReview: @MainActor (IntakeDraft) -> ReviewSession

    init(makeReview: @escaping @MainActor (IntakeDraft) -> ReviewSession = {
        ReviewSession(image: $0.output, original: $0.source, store: .shared)
    }) {
        self.makeReview = makeReview
    }

    func complete(_ result: IntakeDraft, mock: Bool) {
        pending = nil
        let priorSession = confirmed?.upright === result.upright ? realReview : nil
        if !mock {
            if let prior = confirmed, prior.upright === result.upright, prior.settings == result.settings,
               let realReview {
                realReview.chooseMethod()
                review = realReview
                showingReview = true
                return
            }
            invalidateReview()
            draft = result
            confirmed = result
        }
        #if DEBUG
        if mock {
            review = ReviewSession(image: result.output, service: MockRecognition(), isMock: true)
            showingReview = true
            review?.start()
            return
        }
        #endif
        let current = makeReview(result)
        realReview = current
        review = current
        showingReview = true
        if let priorSession { current.continueAssignment(priorSession) }
    }

    func resumeReview() {
        realReview?.chooseMethod()
        review = realReview
        showingReview = realReview != nil
    }

    func invalidateReview() {
        realReview?.abandon()
        realReview = nil
        review?.abandon()
        review = nil
        showingReview = false
        confirmed = nil
    }

    func resetForExit() {
        cancel()
        invalidateReview()
        pending = nil
        draft = nil
    }

    private var job: Task<Void, Never>?
    private var generation = UUID()

    func cancel() {
        generation = UUID()
        job?.cancel()
        job = nil
        replacing = false
        message = nil
    }

    func chooseCamera() {
        cancel()
        denied = false
        #if targetEnvironment(simulator)
        message = "模拟器无法使用相机，请从相册导入作业。"
        #else
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            message = "当前设备无法使用相机，请从相册导入作业。"
            return
        }
        let token = generation
        job = Task {
            let status = AVCaptureDevice.authorizationStatus(for: .video)
            var allowed = status == .authorized
            if status == .notDetermined { allowed = await AVCaptureDevice.requestAccess(for: .video) }
            guard token == generation, !Task.isCancelled else { return }
            if allowed { camera = true }
            else {
                denied = true
                message = "未获得相机权限，无法拍摄作业。请在设置中允许访问相机，或从相册导入。"
            }
        }
        #endif
    }

    func chooseAlbum() {
        cancel()
        denied = false
        album = true
    }

    func load(_ item: PhotosPickerItem) {
        run { processor in
            guard let data = try await item.loadTransferable(type: Data.self) else { throw ImageProcessor.Failure.decode }
            return try await processor.open(.album(data))
        }
    }

    func captured(_ photo: UIImage?) {
        camera = false
        guard let photo else { return }
        run { try await $0.open(.camera(photo)) }
    }

    private func run(_ work: @escaping (ImageProcessor) async throws -> IntakeDraft) {
        job?.cancel()
        let token = UUID()
        generation = token
        replacing = true
        message = nil
        denied = false
        job = Task {
            defer { if generation == token { self.replacing = false } }
            do {
                let result = try await work(processor)
                guard generation == token, !Task.isCancelled else { return }
                pending = result
            } catch {
                guard generation == token, !Task.isCancelled else { return }
                message = "无法读取这张图片，请重新拍摄或选择其他图片。"
            }
        }
    }
}

struct ImageIntakeView: View {
    let startWithCamera: Bool
    @StateObject private var session = IntakeSession()
    @State private var selection: PhotosPickerItem?
    @State private var started = false
    @Environment(RootRoute.self) private var root
    @Environment(\.openURL) private var openURL

    var body: some View {
        Group {
            if let pending = session.pending {
                CropWorkspace(draft: pending, processor: session.processor) {
                    session.pending = nil
                    session.resumeReview()
                } finish: { result, mock in
                    session.complete(result, mock: mock)
                }
                .toolbar(.hidden, for: .navigationBar, .tabBar)
            } else {
                intake
            }
        }
        .photosPicker(isPresented: $session.album, selection: $selection, matching: .images)
        .onChange(of: selection) { _, item in
            if let item { selection = nil; session.load(item) }
        }
        .fullScreenCover(isPresented: $session.camera) {
            CameraSheet { image in session.captured(image) }.ignoresSafeArea()
        }
        .onAppear {
            guard !started else { return }
            started = true
            root.cleanup = { [weak current = session] in current?.resetForExit() }
            #if DEBUG
            if CommandLine.arguments.contains("-IsolatedHistory"),
               let encoded = ProcessInfo.processInfo.environment["ReviewTestPhoto"],
               let data = Data(base64Encoded: encoded), let cg = UIImage(data: data)?.cgImage {
                session.complete(IntakeDraft(source: .album(data), size: CGSize(width: cg.width, height: cg.height),
                                             upright: cg, settings: ImageSettings(), output: cg), mock: false)
                return
            }
            #endif
            if startWithCamera { session.chooseCamera() } else { session.chooseAlbum() }
        }
        .onDisappear {
            if !session.camera && !session.album {
                session.cancel()
                if let review = session.review, case .reading = review.phase { review.cancel() }
            }
        }
    }

    private var intake: some View {
        Group {
            if let review = session.review, session.showingReview, !session.replacing {
                ReviewPage(review: review) {
                    if case .reading = review.phase { review.cancel() }
                    session.showingReview = false
                    session.pending = session.draft
                } replace: {
                    if case .reading = review.phase { review.cancel() }
                    session.chooseAlbum()
                } retake: {
                    if case .reading = review.phase { review.cancel() }
                    session.chooseCamera()
                } newProblem: {
                    selection = nil
                    session.resetForExit()
                    #if targetEnvironment(simulator)
                    session.chooseAlbum()
                    #else
                    session.chooseCamera()
                    #endif
                } home: {
                    selection = nil
                    root.home()
                } notice: {
                    notice
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        notice
                        if !session.replacing {
                            sources
                            if let draft = session.draft {
                                Button("继续上次裁剪") { session.pending = draft }.frame(minHeight: 44)
                                Button("返回图片确认") { session.resumeReview() }.frame(minHeight: 44)
                            }
                        }
                        if session.replacing {
                            HStack {
                                ProgressView()
                                Text("正在处理图片…")
                                Spacer()
                                Button("取消处理") { session.cancel() }.frame(minHeight: 44)
                            }
                        }
                    }
                    .frame(maxWidth: 640).padding(AppTheme.margin).frame(maxWidth: .infinity)
                }
            }
        }
        .buttonStyle(MentorButton())
        .foregroundStyle(AppTheme.ink).background(AppTheme.paper)
        .toolbar(.hidden, for: .tabBar)
        .navigationTitle(session.showingReview ? "确认作业图片" : "选择作业图片")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var notice: some View {
        if let message = session.message {
            Label(message, systemImage: "info.circle").padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.mint, in: RoundedRectangle(cornerRadius: 16))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("intake.notice")
            if session.denied {
                Button("前往设置") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }.foregroundStyle(AppTheme.teal).frame(minHeight: 44)
            }
        }
    }

    private var sources: some View {
        HStack(spacing: 10) {
            Button { session.chooseCamera() } label: {
                PrimaryButton(title: session.draft == nil ? "拍摄作业" : "重拍", icon: "camera.fill", secondary: true)
            }
            .buttonStyle(MentorButton(.existing))
            Button { session.chooseAlbum() } label: {
                PrimaryButton(title: session.draft == nil ? "从相册导入" : "重新选择", icon: "photo")
            }.buttonStyle(MentorButton(.existing)).accessibilityIdentifier("intake.album")
        }
    }

}

private struct CameraSheet: UIViewControllerRepresentable {
    let finish: (UIImage?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(finish: finish) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        let overlay = CameraGuideOverlay(frame: picker.view.bounds, source: DeviceMotionSource())
        picker.cameraOverlayView = overlay
        context.coordinator.overlay = overlay
        return picker
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    static func dismantleUIViewController(_ controller: UIImagePickerController, coordinator: Coordinator) {
        coordinator.overlay?.finish()
        controller.delegate = nil
    }

    @MainActor final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        weak var overlay: CameraGuideOverlay?
        let finish: (UIImage?) -> Void
        init(finish: @escaping (UIImage?) -> Void) { self.finish = finish }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { overlay?.finish(); finish(nil) }
        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            overlay?.finish()
            finish(info[.originalImage] as? UIImage)
        }
    }
}
#endif
