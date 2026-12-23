# P008 · 百炼 Live 辅导与网络服务 · 2026-12-21

[原始指令](../prompts/P008_Phase5_LiveTutor.md) · CR03、05–07，B/D，FR-201–205、210、907–910。O07 供应商及原型直连方式已定，Live 证据待补。

## 实现及限制

- ProfileView、AISettingsView 与 AIConnection 提供北京配置和原题返回，Keychain 按本机解锁保护保存配置。原型由用户提供个人密钥，正式发布前迁移到服务端代理。普通偏好仅保存告知同意、用量和按模型的停用标记。
- BailianClient 对照[官方 Chat Completions](https://help.aliyun.com/zh/model-studio/qwen-api-via-openai-chat-completions/)及[模型文档](https://help.aliyun.com/zh/model-studio/qwen3-vl-plus)，支持北京公共域名与业务空间专属域名。临时 URLSession 禁缓存和重定向。仅发送文本，协议层可另加内容编码和响应解码。默认 qwen3-vl-plus，手动备选 qwen3.7-plus，关闭思考。备选模型可用性待账号验证。
- TutorMessages 从确认稿和当前验证报告构造提示，保留至多 6 轮、3600 字历史。题目报告上限 3000 字，追问 400 字。仅送数学字段及本题对话，追问过滤常见身份信息，用户须避免输入个人资料，自由文本过滤无法识别所有姓名。首次点「开始联网辅导」才发题。待复核在本地说明限制。
- TutorService、TutorSession、TutorView 实现真实与 DEBUG Mock 隔离、分角色消息、单在途、取消、主动重试、改稿失效。返回保留成功轮次。普通回复上限 480 Token，解析 900，连接测试 8。请求超时 25 秒，总计 45 秒。连接测试一次点击一次请求，成功后锁定，瞬时错误允许手动重试。未自动换模型。
- 本轮允许付费金额为 0 元，项目总上限 20 元。依赖用户已开启的[免费额度用完即停](https://help.aliyun.com/zh/model-studio/new-free-quota)，遇 AllocationQuota.FreeTierOnly 按模型本机停用，重启仍生效。控制台实际余额和扣费无法由客户端 Token 统计确认。测试中未使用真实凭据或调用百炼推理。

## 检查与证据

macOS 27.0.1，iPhone 18 Pro 模拟器 iOS 27.0 arm64，Xcode 27，最低 iOS 18。为减少工程外写入授权，使用不含样本和密钥的临时工程副本，写回后逐个 cmp 九份 Swift 文件及工程配置。第一次沙箱内 simctl 连接被拒，xcresulttool 写 TestReport 被拒，获准后成功。初次构建退出 0，修正默认参数 MainActor 警告。首次及补测单测命令均退出 0，最终 xcresulttool 汇总通过 33、失败 0、跳过 0，最终测试日志扫描未见编译警告和错误。仅运行 MathMentorTests。

| 验收 | 结果 |
|---|---|
| AI-01 | LiveTutorTests 随机独立测试项的 Keychain 写入、读取、删除及替身单次探测 PASS。真实输入及连接 NOT_RUN |
| AI-02–05 | B01、B02 上下文、首错 ET03、历史及解析请求、本地 Mock 测试 PASS。真实教学质量及不同解法 NOT_RUN |
| AI-06 | 本地 401、429、免费额度 403、503、空回复、错误结构、超时、离线及手动重试 PASS |
| AI-07 | 在途取消失效、旧版本与重改测试 PASS。实际退出和换题界面 NOT_RUN |
| AI-08 | UI 已编译。键盘、滚动、返回与首次设置实点 NOT_RUN |
| AI-09 | 源码检查及独立钥匙串测试通过。未发现内置密钥、密钥日志或密钥写入普通偏好。真实设备检查 NOT_RUN |
| AI-10 | 并发去重、Token 汇总、耗尽后重启继续停止测试 PASS。供应商实际用量待验 |

主要命令如下。工程副本为临时路径，测试替身通过注入 Transport 工作。

```sh
cd /private/tmp/P008.PNTPAiGd
xcodebuild -quiet -project work/MathMentor.xcodeproj -scheme MathMentor -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' -derivedDataPath "$PWD/derived" -disableAutomaticPackageResolution build
xcodebuild -quiet -project work/MathMentor.xcodeproj -scheme MathMentor -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' -derivedDataPath "$PWD/derived" -disableAutomaticPackageResolution -parallel-testing-enabled NO -only-testing:MathMentorTests test
xcrun xcresulttool get test-results summary --path "$bundle"
xcrun xcresulttool get test-results tests --path "$bundle"
```

人工验收时使用普通启动参数，在「我的」保存并测试一次。用已归档 B01 正确稿追问另一种解法，用 B02 原错核实首错引导。测试完整解析、取消、返回、改稿和键盘可达性，记录匿名结果与 Token 数。MM-T06、MM-T09 的 Live 状态均为 NOT_RUN。
