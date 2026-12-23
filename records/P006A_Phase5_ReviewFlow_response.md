# P006-A · 页面流转复修 · 2026-12-21

[用户指令](../prompts/P006A_Phase5_ReviewFlow.md) · FR-109–112、116、902。以用户描述的两张实测截图为反馈依据。本轮未收到截图文件，沿用 B01 已归档的原文和人工转录。

ReviewPage 固定两个主流程入口。确认转录直接打开 GradingResultView，由结果呈现待确认位置或题型限制。识别存疑的版本没有学生错因及辅导结论。修正页独立编辑，保存部分草稿后回识别，重新计算当前行警告。已保存的文本变动失效旧批改及辅导，返回丢弃未保存内容。ImageIntakeView 在识别页隐藏 TabBar。保存按钮位于键盘安全区，返回按钮位于导航栏。

RAM 更新见需求工作台。工程 docs 中增加概要设计补充页，交接包历史 Word 规约保留。ReviewEntryTests 增加归档 B01 数据回归。

| 验收项 | 实际状态 |
|---|---|
| B01 原文回放 | Mac PASS。先报第 1 行待核对。校对题干后准确提示原文第 2 行疑似缺等号。 |
| B01 部分修正 | Mac PASS。第 2 行修好后旧警告清除，第 3 行低置信提示仍保留。 |
| B01 完整修正 | Mac PASS。按归档人工转录校对后，模型返回答案及过程均正确。 |
| B07 范围判断 | Mac PASS。双变量一次式进入超范围状态。 |
| iOS 18.0 静态编译 | PASS。App 模块及 ReviewEntryTests、OCRDraftTests 类型检查通过。首次类型检查发现闭包多余左括号，修正后退出 0。 |
| 识别页实际点击和结果页标题 | NOT_RUN |
| 保存后实际返回、原图与机器原文界面、旧辅导失效回归 | NOT_RUN |
| 模拟器键盘、TabBar、辅助字号、真机及 XCTest 测试执行 | NOT_RUN |

Mac 验证复用 records/P005C/A.txt，未重跑 Vision。临时目录中的命令如下，最终均退出 0。

```sh
root=/Users/xiewei/MathMentor/MathMentor
cd /private/tmp/P006Aflow.B6SqcPXh
swiftc -module-cache-path cache TextModel.swift Cleaner.swift "$root/MathMentor/Core/Math/MathValidator.swift" Check.swift -o check
./check "$root/records/P005C/A.txt"
swiftc -emit-module -enable-testing -emit-module-path MathMentor.swiftmodule -D DEBUG -target arm64-apple-ios18.0-simulator -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -module-cache-path cache -default-isolation MainActor -module-name MathMentor $(find "$root/MathMentor" -name '*.swift' ! -name 'DraftCleaner.swift' ! -name 'ReviewText.swift' ! -name 'ImageIntakeView.swift' ! -name 'GradingResultView.swift' ! -name 'ReviewPage.swift') DraftCleaner.swift GradingResultView.swift ReviewPage.swift ReviewText.swift ImageIntakeView.swift
swiftc -typecheck -D DEBUG -target arm64-apple-ios18.0-simulator -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -module-cache-path cache -I . -plugin-path /Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/host/plugins/testing -F "$(xcrun --sdk iphonesimulator --show-sdk-platform-path)/Developer/Library/Frameworks" ReviewEntryTests.swift "$root/MathMentorTests/OCRDraftTests.swift"
```
