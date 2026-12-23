# P006 · 从批改结果进入 AI 辅导 · 2026-12-21

[原始提示](../prompts/P006_Phase5_Tutoring.md) · 候选 SRS V0.3.2 · E0.1

[P005-C](P005C_Phase4_response.md) 中 B01 对比度增强新增负号误读，未达改善标准。保持 Vision 默认方案，P005-D03 OPEN。下面仅使用 [P005-B](P005B_Phase4_response.md) 已有人工文本，不补图、不重测 OCR。

## 实现范围

- FR-902、RULE-12。Recognition/GradingResultView.swift 增加入口，ReviewPage.swift 在有效批改写回时按 UUID 绑定确认题干、步骤、答案和报告。编辑立即清空会话，拒收旧版本报告及迟到回复。
- FR-201–204、210、910。Tutoring/TutorService.swift、TutorView.swift 首轮提示、追问、主动解析。仅 DEBUG 加 -MathMentorTestMode 提供明确标注的规则模拟。MathValidator.swift 仅追加 DEBUG 解析函数，复用分数与一次式，判分不变。主动解析记录在内存对话中。待复核不归责，不给推导。
- MathMentorTests/TutorTests.swift 增加三项 Swift Testing 测试。同步更新追踪表、交接与变更日志。无工程配置、签名或依赖变化。未提交或推送。

## Mac 会话实测

macOS 27.0.1 arm64，Swift 6.4。临时程序通过显式参数调用 TutorSession，未操作 iOS 界面。B01 正确路径、B02 第 2 行 ET03、提示去重、追问、主动解析、失效后拒绝追问、普通模式无回复、未完成和待复核分流均通过本地断言。追问为固定规则演示，无法理解任意自然语言。

```text
B01 correct correct 回顾已写步骤
hint 从「5(x-1)=3(2x-4)」到「5x-5=6x-12」，你用了什么运算规则？
question("为什么要去括号？") 看「5x-5=6x-12」。去括号时，外面的因数要乘括号里的每一项，连同它的正负号。
solution 原题 5(x-1)=3(2x-4)
去括号并分别化简两边，得到 5x-5=6x-12。
把含 x 的项移到左边，常数项移到右边，得到 -1x=-7。
两边同除以 -1，得到 x=7。
B02 incorrect incorrect 首错在第 2 行
hint 第 2 行「3x + 4 = 19」与上一行「3(x + 4) = 19」相比，括号外的数需要乘里面的哪几项？
question("为什么要去括号？") 用分配律 k(a+b)=ka+kb。把上一行的常数项单独乘以括号外的系数，再核对第 2 行。
solution 原题 3(x + 4) = 19
去括号并分别化简两边，得到 3x+12=19。
把含 x 的项移到左边，常数项移到右边，得到 3x=7。
两边同除以 3，得到 x=7/3。
未完成 · 回顾已写步骤 你写到了「x=4」。下一步可以怎样继续？
待复核 · 请先核对题干和书写内容 这部分还不能可靠判断。请对照原图核对符号和数字，修正转录后再批改。
```

## 命令及边界

临时目录内使用待写入文件，归档时已逐个 cmp 核对。以下本机验证及静态检查退出码均为 0。首次 swiftc -typecheck -D DEBUG -module-cache-path cache MathValidator.swift TutorService.swift 沙箱拒绝宏插件，退出 1，授权重试为 0。测试源码首次缺 Testing 框架、补框架后缺 TestingMacros，各退出 1，最终显式提供两个搜索路径通过。

```sh
root=/Users/xiewei/MathMentor/MathMentor
cd /private/tmp/P006.At8g5awf
swiftc -D DEBUG -D LOCAL_TUTOR_CHECK -module-cache-path cache MathValidator.swift TutorService.swift TutorTests.swift Check.swift -o check && ./check
swiftc -typecheck -D DEBUG -target arm64-apple-ios18.0-simulator -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -module-cache-path cache -default-isolation MainActor -module-name MathMentor $(find "$root/MathMentor" -name '*.swift' ! -name 'MathValidator.swift' ! -name 'GradingResultView.swift' ! -name 'ReviewPage.swift') MathValidator.swift GradingResultView.swift ReviewPage.swift TutorView.swift TutorService.swift
swiftc -emit-module -enable-testing -emit-module-path MathMentor.swiftmodule -D DEBUG -target arm64-apple-ios18.0-simulator -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -module-cache-path cache -default-isolation MainActor -module-name MathMentor $(find "$root/MathMentor" -name '*.swift' ! -name 'MathValidator.swift' ! -name 'GradingResultView.swift' ! -name 'ReviewPage.swift') MathValidator.swift GradingResultView.swift ReviewPage.swift TutorView.swift TutorService.swift
swiftc -typecheck -D DEBUG -target arm64-apple-ios18.0-simulator -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -module-cache-path cache -I . -plugin-path /Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/host/plugins/testing -F "$(xcrun --sdk iphonesimulator --show-sdk-platform-path)/Developer/Library/Frameworks" TutorTests.swift
swiftc -typecheck  -target arm64-apple-ios18.0-simulator -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -module-cache-path cache -default-isolation MainActor -module-name MathMentor $(find "$root/MathMentor" -name '*.swift' ! -name 'MathValidator.swift' ! -name 'GradingResultView.swift' ! -name 'ReviewPage.swift') MathValidator.swift GradingResultView.swift ReviewPage.swift TutorView.swift TutorService.swift
```

## iOS 验收清单（均 NOT_RUN）

1. Xcode 测试导航器选择 MathMentorTests → TutorTests，运行 correctAndFirstError、safeguards、editInvalidatesConversation。
2. 普通启动从批改页点「帮我理解这道题」，应明确服务未配置。Debug Scheme → Run → Arguments 添加 -MathMentorTestMode。走正常校对和批改入口，使用已有 B01/B02 人工文本，B02 核实原错。进入辅导应标明模拟，首次仅一条提示，追问后可主动查看完整解析。
3. 返回修正识别，再批改后对话应重新开始。MM-T05、模拟器 UI、旧机未运行。O07、O14 OPEN，MM-T06 Live NOT_RUN。未运行 xcodebuild、模拟器、真机或外部 API。
