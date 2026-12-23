# P001 · 2026-12-20 · UI 基础与归档

工程 /Users/xiewei/MathMentor/MathMentor。依据 HANDOFF H0.2、Requirements V0.3.2 和 prompts/P001_Phase1_UIFoundation.md。当前指令优先于旧冲刺草案。未批准其他范围。

## 工作与边界

- 核对 P000、工程路径、上级 Git 探测和下级仓库标记后执行 git init。main 无提交、无暂存、无远程。新增 .gitignore，排除个人状态、产物、常见凭据、测试数据与常见图片（保留资源目录）。未建立可回滚提交。
- 从同级交接包复制 AGENTS.md、HANDOFF.md 和 docs 下需求、冲刺、环境、测试计划四份 Markdown，cmp 逐份一致后增补工程内交接与环境。未读取验收数据或旧真值。Word 留在原位。
- 修改 MathMentor/ContentView.swift。新增 Core/DesignSystem/AppTheme.swift、Core/Components/Controls.swift、Features/Home 下 HomeView.swift 和 HomeHeroIllustration.swift、Features/History/HistoryView.swift、Features/Profile/ProfileView.swift、Features/Shared/ComingSoonView.swift（均相对 MathMentor 源码目录）。新增 MathMentorUITests/FoundationUITests.swift。更新根目录追踪表、变更记录并保存提示词和本报告。
- 原生 TabView 分别承载 NavigationStack。首页使用折纸标识、薄荷底笔记本、两项作业操作及三项工具。无参考图，按文字规范绘制。大号辅助字体时工具改纵排。历史五项、我的四项及首页五项均按 Feature 显示专属说明并支持返回。后续替换相应 NavigationLink 目标。无权限调用、业务数据、持久化或网络服务。

## 静态证据

- project.pbxproj 前后 SHA-1 均为 cb0fda321a7c893c2dcecb989b78a8469c417f09。三个目标 Debug/Release iOS 18.0，Swift 5.0，App 默认 MainActor，唯一入口 MathMentorApp。签名、平台、同步目录配置未改。
- 本机 CoreGlyphs name_availability.plist 对照 18 个符号，均属 2019 或 2020 批次。未做设备渲染验证。
- 首次 swiftc 检查受预览宏沙箱限制及 XCTest Swift 模块路径缺失影响。授权后补充搜索路径并重试。以下两项退出码均为 0，仅类型检查，无链接或运行。

```sh
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
swiftc -typecheck -module-cache-path /private/tmp/MathMentorP001Cache -sdk "$sdk" -target arm64-apple-ios18.0-simulator -swift-version 5 -default-isolation MainActor MathMentor/*.swift MathMentor/*/*/*.swift
swiftc -typecheck -module-cache-path /private/tmp/MathMentorP001Cache -sdk "$sdk" -target arm64-apple-ios18.0-simulator -swift-version 5 -I "$sdk/../../usr/lib" -F "$sdk/../../Library/Frameworks" MathMentorUITests/*.swift
```

## 验收清单

| 编号 | 操作和预期 | 状态 |
|---|---|---|
| UI-001 | testLaunchShowsHome，冷启动显示标题，两项作业操作可点击 | NOT_RUN |
| UI-002 | testSwitchTabs，学习记录→我的→首页，核对各页入口 | NOT_RUN |
| UI-003 | testCameraAndReturn，拍摄作业→正在开发→返回首页 | NOT_RUN |
| UI-004 | 手动逐项打开 14 个入口，核对功能名、介绍、两种返回方式、跨 Tab 保留路径，无权限请求和虚假记录 | NOT_RUN |
| UI-005 | 手动切换浅深色、普通及辅助大字，检查滚动、安全区、对比度、截断和首屏按钮 | NOT_RUN |
| ENV-T01/02/03 | 新模拟器与旧机启动、前后台和配置核对 | NOT_RUN |

在 Xcode 打开 MathMentor.xcodeproj，选择 MathMentor 和 iPhone 18 Pro（iOS 27），运行后按表手验。在测试导航器运行 FoundationUITests 三例。确认签名及配对后在 iPhone 15 Plus（18.7.8）复核。记录设备、构建、实测和结果附件。测试代码对原生 Tab 标识提供中文标签回退。尚未验证系统无障碍树、实际布局和真机兼容性。未执行 xcodebuild、构建、模拟器、真机、单元或 UI 测试。

P002 等待界面反馈、明确需求编号和验收范围。如涉及图片，另确认匿名开发样本、授权和真值，隔离验收集。原计划日期已过，实际交付状态待确认。

## P001 手动验收补记 · 2026-12-20

用户报告 iPhone 18 Pro 模拟器 / iOS 27.0 上以下十项均通过。证据为用户实测反馈及用户说明的聊天中五张界面截图，未复制到仓库，本轮未独立核验截图。按原聊天清单顺序编号。

| 手动编号 | 核对项 | 用户结果 |
|---|---|---|
| T01 | 品牌标识与首页标题 | PASS |
| T02 | 数学插画与公式 | PASS |
| T03 | 正常字体两项作业按钮首屏可见 | PASS |
| T04 | 三个学习工具排列 | PASS |
| T05 | 最近学习空状态 | PASS |
| T06 | 三个 Tab 切换 | PASS |
| T07 | 14 个入口及说明页面 | PASS |
| T08 | 页面按钮与系统返回 | PASS |
| T09 | 无相机、相册权限请求 | PASS |
| T10 | 深色模式与已检查字号下无遮挡、截断 | PASS |

T10 不包含辅助功能大字号。自动化测试、辅助大字体和旧版真机均 NOT_RUN。T 编号独立于 UI-001 至 UI-005，不据此改写原测试或完整环境冒烟状态。
