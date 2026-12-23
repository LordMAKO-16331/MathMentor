# P013 · 功能框架收尾与系统联动 · 2026-12-22

RAM V0.3.2。负责人实测反馈 P012 联网识别准确度明显提高，未提供逐图量化结果。本轮未修改数学规则、裁剪、识别算法、拍摄辅助或部署配置。

## 交付

- StudentProfile、LearningStore 维护本地 profile.json，默认初一，可选初中三个年级。年级仅用于档案。昵称、目标不在 AI 请求中。全部删除会重置档案，保留密钥和网络偏好。单条作业删除不影响档案。
- FamilyView 使用最近 7×24 小时的作业创建时间和当前版本练习提交时间。复用 ProgressSummary 和 Skill，展示可靠判定、未完成、待复核、超范围、独立复测、手动订正，按真实错误提供六类本地引导问题。无家长身份验证或远程功能。少于 5 份可靠作业或 3 次有效复测提示样本不足。
- Controls、ProfileView 分发真实入口，GradingResultView 通往题型卡和练习，LearningViews 复用 SavedWorkTutor。PathViews 过滤已删除或已换版的来源。历史详情读本机，进入联网讲解需要用户点击。
- PrivacyView 与 AISettingsView 共用图像开关。AIConnection 集中检查两类许可并取消对应任务。ReviewPage 关闭联网后自动使用 Vision，ReviewPhoto 和 TutorView 遵守文本许可。测试连接独立由用户主动触发，只送固定短句。取消无法撤回已发内容，不能保证服务端不计量。

## 执行

隔离副本，iPhone 18 Pro / iOS 27.0 模拟器。测试使用随机临时账户、临时目录、匿名素材与网络替身，无真实密钥或付费调用。三组均退出 0。

```sh
xcodebuild -project work/MathMentor.xcodeproj -scheme MathMentor -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' -derivedDataPath "$PWD/derived" -disableAutomaticPackageResolution -parallel-testing-enabled NO -only-testing:MathMentorTests/ProfileTests -only-testing:MathMentorTests/LiveTutorTests -only-testing:MathMentorTests/ImageRecognitionTests/cancelAndCache -only-testing:MathMentorTests/ImageRecognitionTests/changedCropAndCorrectedTail -test-timeouts-enabled YES -maximum-test-execution-time-allowance 60 build test
xcodebuild -project work/MathMentor.xcodeproj -scheme MathMentor -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' -derivedDataPath "$PWD/derived" -disableAutomaticPackageResolution -parallel-testing-enabled NO -only-testing:MathMentorUITests/ProfileUITests -only-testing:MathMentorUITests/FoundationUITests/testSwitchTabs -only-testing:MathMentorUITests/FoundationUITests/testCameraFallbackAndReturn -only-testing:MathMentorUITests/PathUITests/testLinkedRetest -test-timeouts-enabled YES -maximum-test-execution-time-allowance 90 test-without-building
xcodebuild -project work/MathMentor.xcodeproj -scheme MathMentor -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' -derivedDataPath "$PWD/derived" -disableAutomaticPackageResolution -parallel-testing-enabled NO -only-testing:MathMentorTests/ImageRecognitionTests -test-timeouts-enabled YES -maximum-test-execution-time-allowance 90 test-without-building
```

首组按方法过滤未命中识别用例，实际运行 ProfileTests 3 项、LiveTutorTests 7 项。第二组 UI 5 项。第三组复用构建产物补跑 ImageRecognitionTests 8 项。xcresult 合计 23 通过、0 失败、0 跳过。

| 验收 | 证据及边界 |
|---|---|
| FC01 | 档案默认值、空昵称、保存编辑、重建存储恢复、UI 重开通过 |
| FC02–03 | B01/B02、待核对和时间窗、订正与复测分离、建议映射和空状态通过。真实家庭体验待验 |
| FC04 | 两类在途任务取消、撤销后阻止请求、授权持久化、隐私与设置开关联动通过。未测真实服务 |
| FC05–06 | 三个 Tab、我的五入口、错题到题型卡及复测 UI 通过。其余入口静态核对，完整逐页手测 NOT_RUN |
| FC07–08 | 无记录、模拟器相机替代入口、网络替身错误、取消、同图复用与重裁隔离通过。真机拒权、重拍、返回首页连续操作 NOT_RUN |
| FC09 | 删除关联事件、统计更新和重置档案通过。完整跨页手动核对待验 |
| FC10 | B/D 网络使用替身，C/E 保留原采集与传感器代码。P011 真机联合证据、Live 及 iOS 18.7.8 实机 NOT_RUN |

下一步进入完整产品实测，按用户反馈集中优化。请使用匿名作业，删除验证仅使用可丢弃的测试数据。
