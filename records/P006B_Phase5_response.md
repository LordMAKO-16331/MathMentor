# P006-B · 校对、辅导与快捷退出 · 2026-12-21

[用户指令](../prompts/P006B_Phase5_ReviewTutorExit.md) · 需求工作台 V0.3.2。本轮以用户已在真机和模拟器实测的反馈登记缺陷。反馈未分别指定每台设备复现了哪些项。本轮附件未含新的截图文件，实测截图以用户反馈登记，原图与 Vision 复核复用 B01 归档。

## 缺陷追踪

| 编号 | 用户反馈 | 实现位置及验收状态 |
|---|---|---|
| P006-B-D01 | 已读对的行仍需逐行确认，单步不清阻碍答案判定 | DraftCleaner、ReviewText、MathValidator、ReviewPage 分开低置信提示和关键缺失，保留独立答案。Mac 回放 PASS，iOS UI OPEN。 |
| P006-B-D02 | 漏等号、末行误读缺少对应原图与就地修正 | RecognitionService 记录原始行框和真实候选，ReviewPage 显示小图、手改及一次局部重读。GradingResultView 对首个不等价显示两行原图及人工确认操作。Mac Vision PASS，iOS UI OPEN。 |
| P006-B-D03 | 辅导问答混排，另求解法会收到重复移项提示 | TutorView 分消息并固定键盘上方输入，TutorService 给出模拟能力范围。Mac Mock PASS，iOS UI OPEN。 |
| P006-B-D04 | 批改及辅导缺少快捷再拍、回首页 | GradingResultView、TutorView、ReviewPage、ImageIntakeView 接通退出。关结果页后清理识别、草稿、辅导，返回入口导航或开始新采集。类型检查通过，iOS UI OPEN。 |

需求对应 FR-106–112、116、201–204、210、902、910，RULE-01、02、03、05、12、14、15。未扩大题型范围。继续使用现有 iOS 18.0 目标，模拟器再拍直接打开系统相册。Vision 配置及默认图像处理沿用现有设置。无服务配置变更。

## B01 本机对照

使用归档 test_data/P005C/A.png，应用现有 Vision 配置在 macOS 27.0.1 arm64、Swift 6.4 实跑，原文与 records/P005C/A.txt 一致。

| 原文行 | 原始 OCR | 清理结果及操作 |
|---|---|---|
| 1 | （14）5（X-1）=3（2x-4）： | 5(x-1)=3(2x-4)。利用题首括号编号结构、系数及行末排版标点处理。0 处手改。 |
| 2 | 解：5x5526x-1 | 5x5526x-1。缺等号且有其他字符误读，标「等号可能缺失或重复」。人工对照改为 5x-5=6x-12。 |
| 3 | 5x-6x=-12+5 | 数学内容一致，0 处手改，无需逐行确认。 |
| 4 | -X= -7 | -x= -7，X 归一化，0 处手改。 |
| 5 | メ=7 | 歧义保留。人工将 メ 改为 x 后可保存并作为答案。 |

B01 两个疑点行都有 Vision 行框，坐标只用于整行。Top 3 无额外候选。局部重读第 2 行得到「解：5×=526x-12」，第 5 行得到「メ=/」，均未通过候选过滤，本图走手改。整张图未重新处理作为修正的一部分。若步骤可解析却不等价，界面供用户比较其与上一行，确认原图一致后才展示已核实的错误。

本机回放初稿答、过程均待复核。只修末行时，答案正确，过程待复核。在末行可读的条件下，只修第 2 行即可从部分结果进入答案正确、过程正确；原始归档 OCR 两个字段可在同一次保存中改完。等号「二」及负号「ー」误读保留原字符，测试中不会产生学生首错。真实漏负号由验证器定位第 2 行，由界面供用户核实。带数学括号的因数、2.5 和尾部小数点保持原样。

## 执行状态

| 项目 | 状态 |
|---|---|
| B01 题首题号、尾标点、第三行低置信提示、末行メ及漏等号部分批改 | Mac PASS |
| 两处修正后的完整批改及真实漏负号、真假歧义、括号与小数 | Mac PASS |
| B01 两处 Vision 行框和局部重读 | Mac PASS，样本没有可用候选 |
| 模拟追问「还有其他方法吗」、会话失效 | Mac Mock PASS |
| iOS 18.0 App 模块、ReviewEntryTests、OCRDraftTests、TutorTests 源码 | 类型检查 PASS。初次检查发现共享退出组件未加入，补齐后退出 0 |
| 逐项点击、候选点选、核实学生原错、一次保存、问答气泡、键盘、真机再拍、模拟器相册与返回首页 | NOT_RUN |
| Xcode 测试套件实际执行、真实 AI 服务 | NOT_RUN |

临时目录中去除纯逻辑和 Vision 源码的 iOS 条件保护用于本机检查。所有最终验证命令退出 0。未运行 xcodebuild，也未启动模拟器或安装真机。P005-D03 及 Live O07 保持 OPEN。

```sh
root=/Users/xiewei/MathMentor/MathMentor
cd /private/tmp/P006B.JhJGHp3S
swiftc -module-cache-path cache TextModel.swift Cleaner.swift MathValidator.swift Check.swift -o check
./check "$root/records/P005C/A.txt"
swiftc -module-cache-path cache TextModel.swift VisionCleaner.swift Device.swift MathValidator.swift EvidenceCheck.swift -o evidence
./evidence "$root/test_data/P005C/A.png"
swiftc -D DEBUG -module-cache-path cache MathValidator.swift TutorService.swift TutorCheck.swift -o tutorcheck
./tutorcheck
sdk="$(xcrun --sdk iphonesimulator --show-sdk-path)"
sources=$(find "$root/MathMentor" -name '*.swift' | awk -F/ 'NR==FNR{skip[$1];next} !($NF in skip)' <(ls orig) -)
swiftc -emit-module -enable-testing -emit-module-path MathMentor.swiftmodule -D DEBUG -target arm64-apple-ios18.0-simulator -sdk "$sdk" -module-cache-path cache -default-isolation MainActor -module-name MathMentor $sources {DraftCleaner,ReviewText,ReviewPage,GradingResultView,RecognitionService,TutorView,TutorService,ImageIntakeView,MathValidator}.swift
swiftc -typecheck -D DEBUG -target arm64-apple-ios18.0-simulator -sdk "$sdk" -module-cache-path cache -I . -plugin-path /Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/host/plugins/testing -F "$(xcrun --sdk iphonesimulator --show-sdk-platform-path)/Developer/Library/Frameworks" {ReviewEntryTests,OCRDraftTests}.swift "$root/MathMentorTests/TutorTests.swift"
```
