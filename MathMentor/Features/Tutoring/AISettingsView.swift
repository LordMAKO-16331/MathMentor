#if os(iOS)
import SwiftUI

struct AISettingsView: View {
    let connection: AIConnection
    var close: (() -> Void)? = nil
    @State private var exitWarning = false
    @State private var secret = ""
    @State private var workspace = ""
    @State private var model = AIModel.standard
    @State private var message: String?
    @State private var testTask: Task<Void, Never>?
    @State private var confirmDelete = false

    private var changed: Bool {
        model != connection.model || workspace != connection.workspace || !secret.isEmpty
    }

    var body: some View {
        Form {
            Section("作业识别") {
                ImageConsentToggle(connection: connection)
                Text("开启后仍需点击“联网识别”才会向百炼发送选区。请先裁掉姓名等信息。也可选择本地识别。")
            }
            Section {
                Text(message ?? connection.status)
                Picker("模型", selection: $model) {
                    ForEach(AIModel.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                TextField("业务空间 ID（可选）", text: $workspace)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                SecureField(connection.configured ? "已保存，留空沿用原密钥" : "粘贴 API Key", text: $secret)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .accessibilityLabel("API Key")
                HStack {
                    PasteButton(payloadType: String.self) { values in
                        if let value = values.first { secret = value.trimmingCharacters(in: .whitespacesAndNewlines) }
                    }
                    Spacer()
                    Button("清空输入") { secret = "" }.disabled(secret.isEmpty)
                }
                .buttonStyle(MentorButton())
                Button("保存配置") {
                    do {
                        try connection.save(key: secret, workspace: workspace, model: model)
                        secret = ""
                        workspace = connection.workspace
                        message = nil
                    } catch { message = (error as? AIError ?? .storage).rawValue }
                }.buttonStyle(MentorButton(.primary)).disabled(connection.busy || !changed)
            } header: { Text("阿里云百炼 · 华北 2（北京）") } footer: {
                Text("业务空间留空使用北京公共地址。密钥存入本机钥匙串。请保持两个模型的「免费额度用完即停」开启。")
            }

            Section {
                Button("测试连接") {
                    message = nil
                    testTask = Task { await connection.test() }
                }
                .buttonStyle(MentorButton())
                .disabled(changed || !connection.configured || connection.tested || connection.busy || connection.exhausted)
                if connection.busy { ProgressView("正在请求百炼") }
                if let probe = connection.probe {
                    Text("连接测试回复").font(.headline)
                    Text(verbatim: probe.text).textSelection(.enabled)

                }

                Button("删除密钥", role: .destructive) { confirmDelete = true }.buttonStyle(MentorButton(.danger))
                    .disabled(!connection.configured || connection.busy)
            } footer: {
                Text("测试只发送一次简短文本。辅导时将向百炼发送已确认的数学题、步骤、答案、批改结论和本题对话。请勿输入姓名、学校等个人信息。")
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .modifier(DraftExit(dirty: close == nil && changed))
        .interactiveDismissDisabled(changed)
        .toolbar {
            if let close {
                ToolbarItem(placement:.confirmationAction) {
                    Button("完成") { if changed { exitWarning = true } else { close() } }
                }
            }
        }
        .alert("放弃未保存的设置？",isPresented:$exitWarning) {
            Button("继续编辑",role:.cancel) {}
            Button("放弃修改",role:.destructive) { close?() }
        }
        .toolbar(.hidden,for:.tabBar).navigationTitle("AI 服务设置")
        .onAppear {
            workspace = connection.workspace
            model = connection.model
        }
        .onDisappear { secret = ""; testTask?.cancel() }
        .confirmationDialog("删除本机保存的百炼密钥？", isPresented: $confirmDelete) {
            Button("删除密钥", role: .destructive) {
                do {
                    try connection.delete()
                    secret = ""
                    workspace = ""
                    model = .standard
                    message = nil
                } catch { message = AIError.storage.rawValue }
            }
        }
    }
}

struct ResponseDetails: View {
    let info: BailianClient.Diagnostics

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let finish = info.finish { Text("结束原因 " + finish) }
            Text("响应 ID " + (info.responseID ?? "未返回"))
            Text("模型 " + (info.model ?? "未返回"))
            if let usage = info.usage {
                Text("输入 \(usage.prompt_tokens) · 输出 \(usage.completion_tokens) Token")
            } else { Text("Token 用量未返回") }
            Text("请求时间 " + info.started.formatted(date: .numeric, time: .standard))
            Text("耗时 \(info.elapsed, specifier: "%.2f") 秒")
            Text("本地请求 ID " + info.requestID.uuidString)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .font(.footnote).textSelection(.enabled)
    }
}
#endif
