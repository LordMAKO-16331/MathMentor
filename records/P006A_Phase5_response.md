# P006-A · 作业识别入口修复 · 2026-12-21

[用户原文](../prompts/P006A_Phase5_ReviewEntry.md) · 需求工作台 V0.3.2 · FR-109–112、116、902，RULE-01、02、12、14。

用户在真实作业图片上复现缺少入口。原 ReviewPage 在 issue 非空时隐藏主按钮，低置信度也触发。其余情况下按钮位于整段摘要末尾，ImageIntakeView 依赖固定 40/84 点留白。grade → accept → result → GradingResultView 导航已存在。没有当时屏幕布局证据，不能确认 TabBar 实际遮挡。

## 变更

- ImageIntakeView 将识别页移出外层滚动区，仅在识别时隐藏 TabBar。ReviewPage 独立滚动，识别和编辑页使用底部 safeAreaInset。选择图片、设置及错误反馈保留。
- 从 ReviewPage 抽出 ReviewText，同一草稿决定查看批改、具体原因与修正识别、明确超范围三种状态。编辑后核实标记行，确认并查看批改，不重跑识别。遇到首次不等价保留原有转录核实，避免 OCR 错归责。Mock 仍隔离。
- MathValidator 仅增加题干范围预检，不改变判分。依据多变量、幂、绝对值及已有解析器的超范围信号。对字母后撇号仅作范围判断，保持原文。GradingResultView 统一超范围文案。范围判断为保守规则，OCR 字母混淆仍可能影响结果，可通过「识别有误？」修正。
- ReviewEntryTests 新增两项 Swift Testing 回归。未改 Vision 配置、工程配置或 P006 辅导接口。

## 证据

Mac arm64，Swift 6.4。复用 test_data/P005B/B07_source_5.jpg，按像素 (60,12,1150,475)、(107,510,1020,443) 请求裁剪，第二框下缘由 CGImage 裁至原图。用既有 DeviceRecognition 运行本机 Vision。第一次沙箱执行 nilError，临时程序退出 133。授权后退出 0。

| 样本 | Vision 题干原文 | 初次分流 | 最终回放 |
|---|---|---|---|
| B07-1 | （1）-0.6a'b-2ab-3. 4a'b +3ab+4a'b； | 低置信需修正 | unsupported |
| B07-2 | （2）3 （4b+2a）+4 （a-3b） | unsupported | unsupported |

最终在本机回放两组五行 OCR 原文，全部标低置信，仍正确优先提示超范围。B01 使用 P005-B 已归档人工转录，grade，答案和过程均 correct。另测第二行缺等号，显示「原文第 2 行待校对 · 等号可能缺失或重复，请对照原图。」修正并核实恢复 grade，题干与答案不变。空答案可批，空题干阻止。以上为模型分流实测，不代表 iOS 触控验收或 B01 OCR 修复。

临时目录内去除 iOS 条件保护以便执行纯逻辑，Vision 与分流分别运行。最终命令退出码均为 0，写回源码已 cmp。下列 SDK 检查未启动模拟器。

```sh
root=/Users/xiewei/MathMentor/MathMentor
cd /private/tmp/ReviewFix.ngEUlmUM
swiftc -module-cache-path cache TextModel.swift VisionCleaner.swift Device.swift MathValidator.swift Sample.swift -o sample && ./sample "$root/test_data/P005B/B07_source_5.jpg"
swiftc -module-cache-path cache TextModel.swift Cleaner.swift MathValidator.swift Check.swift -o check && ./check
swiftc -emit-module -enable-testing -emit-module-path MathMentor.swiftmodule -D DEBUG -target arm64-apple-ios18.0-simulator -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -module-cache-path cache -default-isolation MainActor -module-name MathMentor $(find "$root/MathMentor" -name '*.swift' ! -name 'MathValidator.swift' ! -name 'ReviewText.swift' ! -name 'ImageIntakeView.swift' ! -name 'GradingResultView.swift' ! -name 'ReviewPage.swift') MathValidator.swift GradingResultView.swift ReviewPage.swift ReviewText.swift ImageIntakeView.swift
swiftc -typecheck -D DEBUG -target arm64-apple-ios18.0-simulator -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -module-cache-path cache -I . -plugin-path /Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/host/plugins/testing -F "$(xcrun --sdk iphonesimulator --show-sdk-platform-path)/Developer/Library/Frameworks" ReviewEntryTests.swift "$root/MathMentorTests/OCRDraftTests.swift"
```

待验收（NOT_RUN）：Xcode 测试导航器 ReviewEntryTests；iOS 正常与辅助字号下核对底部操作、编辑键盘、结果页跳转和返回；真机留最终验收。P005-D04 待界面实测，P005-D03 OPEN。未调用外部 API、运行 xcodebuild 或修改 Git 历史。
