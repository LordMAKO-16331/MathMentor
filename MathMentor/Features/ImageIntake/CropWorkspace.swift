#if os(iOS)
import SwiftUI
import Foundation

struct CropWorkspace: View {
    let draft: IntakeDraft
    let processor: ImageProcessor
    let back: () -> Void
    let finish: (IntakeDraft, Bool) -> Void

    private enum Panel { case rotate, more }
    @State private var panel: Panel?
    @State private var settings: ImageSettings
    @State private var manipulating = false
    @State private var history: [ImageSettings] = []
    @State private var exportTask: Task<Void, Never>?
    @State private var error: String?
    @State private var compare = false

    init(draft: IntakeDraft, processor: ImageProcessor, back: @escaping () -> Void,
         finish: @escaping (IntakeDraft, Bool) -> Void) {
        self.draft = draft
        self.processor = processor
        self.back = back
        self.finish = finish
        _settings = State(initialValue: draft.settings)
    }

    private var valid: Bool { CropGeometry(draft.size, settings).inside(settings.corners) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("返回") { exportTask?.cancel(); back() }.frame(minHeight: 44)
                Spacer()
                Button("完成") { submit() }.buttonStyle(MentorButton(.primary)).frame(minHeight: 44)
                    .disabled(exportTask != nil || manipulating)
                    .accessibilityIdentifier("crop.done")
            }.padding(.horizontal, 20).frame(height: 52).zIndex(2)
            GeometryReader { proxy in
                let compact = proxy.size.height < 380
                ZStack(alignment: .bottom) {
                    CropSurface(draft: draft, settings: $settings, record: { remember($0) }, active: $manipulating)
                        .clipped().contentShape(Rectangle())
                        .padding(.bottom, compact ? 0 : 122)
                        .padding(.trailing, compact ? 200 : 0)
                    if !valid && !manipulating {
                        Text("选区越界，请移动、放大照片或收紧选框").allowsHitTesting(false)
                            .font(.footnote.bold()).padding(10).background(.red, in: Capsule())
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).allowsHitTesting(false)
                    }
                    if let panel {
                        ScrollView {
                            VStack(spacing: 6) {
                                if panel == .rotate { rotationControls } else { extraControls }
                            }.padding(.horizontal, 12)
                        }
                        .zIndex(1).scrollBounceBehavior(.basedOnSize)
                        .disabled(manipulating)
                        .frame(width: compact ? 200 : nil, height: compact ? proxy.size.height : 122)
                        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }.frame(width: proxy.size.width, height: proxy.size.height)
            }.disabled(exportTask != nil)
            HStack {
                Button { panel = panel == .rotate ? nil : .rotate } label: {
                    Label("旋转", systemImage: "rotate.right").frame(maxWidth: .infinity, minHeight: 48)
                }.foregroundStyle(panel == .rotate ? Color.mint : .white)
                Button { panel = panel == .more ? nil : .more } label: {
                    Label("更多", systemImage: "ellipsis.circle").frame(maxWidth: .infinity, minHeight: 48)
                }.foregroundStyle(panel == .more ? Color.mint : .white)
            }.frame(height: 56).zIndex(2).disabled(exportTask != nil || manipulating)
        }
        .foregroundStyle(.white).tint(.mint).buttonStyle(MentorButton())
        .background(Color(white: 0.075).ignoresSafeArea())
        .preferredColorScheme(.dark)
        .overlay { if exportTask != nil { ProgressView("正在生成裁剪图…").padding().background(.black.opacity(0.8)) } }
        .alert("请检查选区", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("知道了") { error = nil }
        } message: { Text(error ?? "") }
        .sheet(isPresented: $compare) { comparison }
        .onDisappear { exportTask?.cancel(); exportTask = nil }
    }

    @ViewBuilder private var rotationControls: some View {
        Text("双指缩放、旋转，单指移动照片或拖动控制点。")
            .font(.footnote).foregroundStyle(.secondary)
        HStack {
            Button("转 90°") { remember(); settings.turnClockwise() }
            Spacer()
            Button("重置") {
                remember()
                settings.resetPhoto()
            }
            Spacer()
            undo
        }.frame(minHeight: 44)
    }

    private var undo: some View {
        Button("撤销") { if let last = history.popLast() { settings = last } }
            .disabled(history.isEmpty).opacity(history.isEmpty ? 0.45 : 1)
    }

    @ViewBuilder private var extraControls: some View {
        HStack {
            Toggle("透视", isOn: Binding(get: { settings.perspective }, set: { enabled in
                remember()
                if !enabled {
                    let b = settings.bounds
                    settings.corners = ImageSettings.full.map { CGPoint(x: b.minX + $0.x*b.width, y: b.minY + $0.y*b.height) }
                }
                settings.perspective = enabled
            })).fixedSize()
            Spacer()
            Button("对比") { if valid { compare = true } else { warn() } }
            Spacer()
            undo
        }.frame(minHeight: 44)
        HStack {
            Text("亮度")
            Slider(value: $settings.brightness, in: -0.4...0.4, onEditingChanged: { if $0 { remember() } })
            Text("对比度")
            Slider(value: $settings.contrast, in: 0.5...2, onEditingChanged: { if $0 { remember() } })
        }.font(.footnote).frame(minHeight: 44)
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-MathMentorTestMode") {
            Button("Mock 测试 · 固定示例") { submit(mock: true) }.frame(minHeight: 44)
        }
        #endif
    }

    @State private var pair: [CGImage] = []
    @State private var compareFailed = false

    private var comparison: some View {
        NavigationStack {
            ScrollView {
                if compareFailed { Text("无法生成对比图，请重新调整选区。") }
                else if pair.isEmpty { ProgressView("生成预览…") }
                else {
                    ForEach(pair.indices, id: \.self) { index in
                        Text(index == 0 ? "处理前" : "处理后").font(.headline)
                        Image(decorative: pair[index], scale: 1, orientation: .up)
                            .resizable().scaledToFit().frame(maxHeight: 350)
                    }
                }
            }
            .toolbar { Button("关闭") { compare = false } }
            .task {
                pair = []
                compareFailed = false
                var plain = settings
                plain.brightness = 0
                plain.contrast = 1
                let box = plain.bounds
                let rectangle = ImageSettings.full.map { CGPoint(x: box.minX + $0.x*box.width, y: box.minY + $0.y*box.height) }
                if CropGeometry(draft.size, plain).inside(rectangle) {
                    plain.corners = rectangle
                    plain.perspective = false
                } else {
                    // 透视四角有效但外接矩形越界时，用完整正向原图作对照。
                    plain = ImageSettings()
                }
                do {
                    let a = try await processor.render(draft, settings: plain, preview: true)
                    let b = try await processor.render(draft, settings: settings, preview: true)
                    if !Task.isCancelled { pair = [a.output, b.output] }
                } catch { if !Task.isCancelled { compareFailed = true } }
            }
        }
    }

    private func remember(_ initial: ImageSettings? = nil) {
        let value = initial ?? settings
        if history.last != value { history.append(value) }
        if history.count > 40 { history.removeFirst() }
    }

    private func warn() {
        error = "红框超出照片边界，请移动、放大照片或收紧选框后再试。"
    }

    private func submit(mock: Bool = false) {
        guard exportTask == nil, !manipulating else { return }
        guard valid else { warn(); return }
        let snapshot = settings
        exportTask = Task {
            do {
                let result = try await processor.render(draft, settings: snapshot)
                guard !Task.isCancelled else { return }
                exportTask = nil
                finish(result, mock)
            } catch {
                guard !Task.isCancelled else { return }
                exportTask = nil
                self.error = "图片处理失败，请调整选区或透视后再试。"
            }
        }
    }
}
#endif
