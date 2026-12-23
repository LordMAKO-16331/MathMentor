#if os(iOS)
import SwiftUI

struct ImageConsentToggle: View {
    let connection: AIConnection
    var body: some View {
        Toggle("允许联网识别裁剪图", isOn: Binding(get: { connection.imageConsent },
                                             set: { connection.setImageConsent($0) }))
            .accessibilityIdentifier("privacy.images")
    }
}

struct PrivacyView: View {
    let connection: AIConnection
    var body: some View {
        Form {
            Section("联网许可 · 阿里云百炼（北京）") {
                ImageConsentToggle(connection: connection)
                Text("开启后，只有点击“联网识别”才会把选区画面以 PNG 或 JPEG 发送给百炼。大图可能压缩或等比缩小，本地原图不变。全选时会发送整张画面。请先裁掉姓名、学校及无关内容。可随时选择 Apple Vision 本地识别。")
                Toggle("允许联网辅导和文本分析", isOn: Binding(get: { connection.consent },
                                                          set: { connection.setTextConsent($0) }))
                    .accessibilityIdentifier("privacy.text")
                Text("进入联网辅导时会发送本题数学文本、书写步骤、答案、批改结论、本题对话及提问。超范围分析仅在主动请求时发送题目和作答文本。请勿在作答或提问中填写个人信息。")
                Text("关闭对应开关将取消进行中的请求，并阻止后续请求，直到重新授权。已经发送的内容无法撤回。本地识别、批改和练习仍可用。")
            }
            Section("本机保存") {
                Text("档案、作业原图、识别输入图、缩略图、转录、修改版本、批改、作业辅导回复和练习记录保存在 App 本地目录。昵称、年级和学习目标不会自动发给 AI。家长视图读取同一份记录，不验证身份。")
                Text("Apple Vision 在设备上处理图片，也可在联网识别时辅助定位。拍摄时的运动数据仅用于即时提示。")
                Text("API Key 与服务配置存入系统钥匙串。许可和用量摘要保存在本机偏好设置。手动测试连接仅向百炼发送固定测试短句，不发送学习资料。")
                NavigationLink("AI 服务设置与删除密钥") { AISettingsView(connection: connection) }
            }
            Section("管理与删除") {
                Text("在「学习记录 → 作业历史」左滑删除一份作业及其图片、关联练习和辅导记录。取消归档会保留作业。全部删除将同时重置学习档案和专项记录，不删除密钥、联网许可或相册原件，也不能删除服务商已收到的内容。")
                NavigationLink("管理本地学习数据") { LearningManagement() }
                Text("如需撤销系统相机权限，请在系统设置中找到 MathMentor。相册使用系统选图器，不申请整库访问。")
            }
        }.toolbar(.hidden,for:.tabBar).navigationTitle("隐私说明").scrollContentBackground(.hidden).background(AppTheme.paper)
    }
}
#endif
