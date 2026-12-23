# P008-A · Live 服务与诊断 · 2026-12-21

[原始指令](../prompts/P008A_Phase5_LiveDiagnostics.md) · B/D · FR-203、907–910，RULE-12、15。

共享 MathMentor.xcscheme 的 LaunchAction 原来启用了 -MathMentorTestMode，导致从 Xcode 普通 Debug 启动时选择 Mock。已将该参数改为禁用。仅明确启用该参数的 DEBUG 启动使用 Mock。TutorService / TutorSession 未配置时提示设置，失败时只由用户选择重试。服务模式与请求状态显示在聊天标题。

BailianClient 通过 URLSession 提交 TutorMessages 的消息，解码 choices 首项的 message.content 及可选 id、model、usage。AIConnection 返回完整回复，在设置页单独保留最近一次主动验证结果。AISettingsView 提供系统粘贴、清空输入、保存、测试及删除。Keychain 保管凭据，普通偏好仅含用途同意、额度标志及用量。源码扫描未发现辅导模块日志输出。沿用额度耗尽停止策略。

TutorSession 将成功响应按版本和本地请求 ID 校验后写入带独立消息 ID 的 turns。TutorView 按消息 ID 展示，详情默认折叠。已收到的回复随同题会话保留，重进从 turns 恢复；退出应用后的持久化不在本轮。请求时间和耗时来自本机，供应商缺失字段标明未返回。Mock 无 Live 诊断。

## 证据

- Mac 上临时工程副本，iPhone 18 Pro / iOS 27.0 模拟器完成构建与单测。xcodebuild、xcresulttool 退出 0，34 通过、0 失败、0 跳过。写回七个文件后逐个 cmp 一致。命令如下。

```sh
cd /private/tmp/P008A.CGPBaeSm
xcodebuild -quiet -project work/MathMentor.xcodeproj -scheme MathMentor -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' -derivedDataPath "$PWD/derived" -disableAutomaticPackageResolution -parallel-testing-enabled NO -only-testing:MathMentorTests test
bundle=$(ls -dt derived/Logs/Test/*.xcresult | head -1)
xcrun xcresulttool get test-results summary --path "$bundle"
xcrun xcresulttool get test-results tests --path "$bundle"
```

- LiveTutorTests.distinctRepliesReachChatAndSurviveReentry 使用 B01 与注入的本地传输，两次请求返回不同回复、模型及响应 ID。确认聊天数据源内容、消息 ID、请求 ID、版本和用量，并验证再进入时没有第三次请求。keychainOneProbeAndUsage 核查单次测试、应答文本及缺失字段。其他测试覆盖失败、限额、取消和版本失效。
- 真实百炼网络、键盘粘贴、界面渲染及真机 NOT_RUN。替身在网络传输边界注入，未使用用户密钥。验收时普通启动，到「我的 → AI 服务设置」，保存后主动测试一次，核对返回文本、响应 ID 和 Token。已有配置可直接测试。聊天中展开回复详情核查不同请求。
