# P002 · 2026-12-20 · 数学验证器

依据 H0.2、需求工作台 V0.3.2 及 [原始指令](../prompts/P002_Phase1_MathValidator.md)。实际工程 /Users/xiewei/MathMentor/MathMentor。已补记 [P001 手动验收](P001_Phase1_response.md)，增量更新交接、追踪和变更记录。main 尚无提交，仅检查 Git 状态。

## 接口与范围

[MathValidator.swift](../MathMentor/Core/Math/MathValidator.swift) 提供 MathValidator.validate(ConfirmedProblem(question:steps:finalAnswer:))。调用方负责人工确认及版本管理（RULE-01/02）。没有读取图片、OCR 或真值，未接 UI。steps 为有序字符串数组，finalAnswer 可空。题干为第 1 行，步骤从 2 起，答案在步骤之后。未填答案记 incomplete，即使步骤看似已解完也不推断。无步骤记 insufficientEvidence，直接错答可定位到第 2 行，不能据此判推导错误。

答案对原题独立比对，过程逐行比较，包括有步骤时末步到答案的转换。firstError 是首个可证实的错误，followsError 标明前面存在错误，后续仍独立判断局部等价性。解析断点两侧不跨行推断。过程已有可证错误时保留 incorrect，其他待复核项详见 transitions（RULE-03–05、14）。

MT01–06 子集支持十进制整数、正负号、括号、加减乘除、常见 Unicode 运算符、x/X、系数及括号隐乘、简单分数。按约分后的 Int64 有理数比较常数和一次项系数，唯一解方程比较根。方程答案支持 x=数值 或单独数值。可接受表达式步骤前的等号。数学等价不代表已检查最简书写格式。

每行最多 512 UTF-8 字节。空题、非法输入、歧义隐乘、除零、中间运算溢出、无唯一解等返回 needsReview。含分母方程变形（允许孤立 x 的数值分数解）、非线性项、应用题和明确的多题分隔返回 unsupported，其他无法识别文本保守复核。ET02 限于整数乘积符号反转，ET03 限于能匹配漏乘常数的展开，其他已证错误用 ET99。O12 仍 OPEN，待确认小数、其他变量、链式等号、分母及退化方程、最简形式、数值边界、扩展错因规则及准确率样本和阈值。未评估准确率。

## 验收映射与运行方法

[测试源码](../MathMentorTests/MathValidatorTests.swift) 仅使用自包含文本。以下编号为本轮局部映射，未改动原规格。

| 编号 | MathValidatorTests 方法 | 验收重点 | 状态 |
|---|---|---|---|
| MV01 | validExpressions | AC-FR-110/111，有理数、同类项、去括号与化简 | NOT_RUN |
| MV02 | signError | AC-FR-112，第 2 行 ET02 与换数 | NOT_RUN |
| MV03 | missedDistribution | AC-FR-110/111/112，ET03、后续等价但答案错误、换数 | NOT_RUN |
| MV04 | alternatePath | AC-FR-111，同除、交换两侧 | NOT_RUN |
| MV05 | recoveredAnswer | AC-FR-110/111/112，过程错答案对、第 3 行首错、ET99 | NOT_RUN |
| MV06 | evidenceAndCompletion | AC-FR-110/116，分数、未完成、仅答案 | NOT_RUN |
| MV07 | boundaries | AC-FR-116，超范围、非法、溢出与断点 | NOT_RUN |

静态检查使用 iPhoneSimulator 27.0 SDK，arm64-apple-ios18.0-simulator，Swift 5。以 swiftc -emit-module -enable-testing -default-isolation MainActor 单独生成验证器临时模块，再用 swiftc -typecheck 检查测试源码。首次缺 TestingMacros，补入 Xcode 自带插件路径后两项退出码均为 0。未构建完整 App，未运行 xcodebuild、模拟器、真机或任何测试。三个 Target 的 Debug/Release 仍为 iOS 18.0。

手动验收时打开 MathMentor.xcodeproj，选 MathMentor scheme 和 iPhone 18 Pro，按 ⌘6，在 MathMentorTests 下点击 MathValidatorTests 左侧运行按钮。核查七个方法，记录设备、结果和失败详情。

## P003 开始前补记 · 2026-12-20

用户反馈在 iPhone 18 Pro / iOS 27.0 模拟器运行 MathValidatorTests，MV01、MV02、MV03、MV04、MV05、MV06、MV07 均 PASS（7/7）。以上为用户实测结果，取代前文相应方法的初始 NOT_RUN。旧版真机、未覆盖语法及准确率仍未验证，O12 OPEN。
