# P003 · 2026-12-20 · 单题图像采集与预处理

依据 HANDOFF H0.2、需求 V0.3.2、TEST_PLAN T0.1 和 [本轮指令](../prompts/P003_Phase2_ImageIntake.md)。工程 /Users/xiewei/MathMentor/MathMentor。P002 实测已追加至 records/P002_Phase1_response.md 和 TRACEABILITY.md。用户报告模拟器 MV01–MV07 PASS，O12 OPEN。P003 不继承上轮测试结果。

## 变更与接口

- MathMentor/Features/Home/HomeView.swift 将两个 iOS 入口接入同一流程。其余预留入口和非 iOS 分支保留原行为。复用 AppTheme 和 PrimaryButton，现有组件中无专用错误提示，使用原生 Label 配合主题色。
- MathMentor/Features/ImageIntake/ImageIntakeView.swift 包含会话、权限、UIImagePickerController 拍照和单选 PhotosPicker。只有选拍照才申请视频采集权限，不请求麦克风或整库访问。拒绝后可去设置，返回后再次点拍摄。系统相机负责使用照片前的预览与重拍。
- 同目录 CropSurface.swift 以正向图实际显示区域为坐标系，矩形拖角或四点透视。ImageProcessor.swift 在独立 actor 上解码和处理。相册保留 Data，相机保留原始 UIImage。工作图长边上限 4096 像素以控制内存，超大图会缩小。ImageIO 读取方向，相机显式转换八种方向。矩形向外取整至像素边界，透视将左上坐标转换为 Core Image 左下坐标。手动框选四角后用 CIPerspectiveCorrection 拉正，CIColorControls 调亮度与对比度。处理前显示未增强的外接矩形，关闭透视恢复外接矩形。拒绝交叉、退化选区，失败回退上次成功草稿。
- IntakeSession 在 MainActor 更新，140 毫秒防抖，取消任务并核对代次。原图、正向图、参数、处理前后图像分开保留。确认使用同一份 confirmed.output，供后续识别接入。页面退出不持久化，无上传、Motion、OCR、AI、批改或学习记录。
- MathMentor.xcodeproj/project.pbxproj 仅 App Debug 和 Release 各增加一次 INFOPLIST_KEY_NSCameraUsageDescription。MathMentorUITests/FoundationUITests.swift 的 UI-003 更新为 testCameraFallbackAndReturn。同步增量更新 CHANGELOG.md、HANDOFF.md 和追踪表。

## 静态检查

首次检查缺少首页插画输入，且 SwiftUI 宏受沙箱限制。补齐输入并获准使用本机插件后，swiftc -typecheck 检查首页、相关组件与采集模块的 arm64-apple-ios18.0-simulator、arm64-apple-ios18.0 分支（Swift 5，MainActor，MemberImportVisibility），以及模拟器 FoundationUITests，均退出 0。plutil -lint 工程文件正常，配置差异仅两行。未构建、未运行测试、未启动模拟器或安装真机。静态检查不能确认相机权限弹窗、像素对齐、色彩、内存或实际异步表现。

## 手动验收与预期（全部 NOT_RUN）

在 Xcode 打开 MathMentor.xcodeproj，选 MathMentor。使用匿名开发图片，勿使用留出集。分别记录设备、系统、样本、操作、实测、证据与缺陷。

| 编号 | 环境与步骤 | 预期 |
|---|---|---|
| UI-003 | iPhone 18 Pro / iOS 27.0 模拟器，⌘6 → MathMentorUITests → FoundationUITests → testCameraFallbackAndReturn | 拍摄入口提示模拟器无法使用相机，相册按钮可点，返回首页 |
| ENV-T05 | 模拟器及 iPhone 15 Plus / iOS 18.7.8，点相册，取消，再选一张图，换图时取消或选择另一张 | 无整库权限申请，取消不新增记录，已有成功草稿保留，换图后显示新图 |
| ENV-T04 | 真机首次拍摄拒绝，验证说明和相册替代，再点前往设置授权，返回重新拍摄 | 仅拍摄触发授权，恢复后相机可用 |
| MM-T01 采集 | 真机拍一张、预览、重拍、使用照片，再从编辑页重拍 | 最后确认的照片进入编辑页，取消不生成作业 |
| MM-T01 处理 | 两端检查竖拍、横拍、带 EXIF 旋转或镜像的照片。四角框住题干和步骤，排除页码和邻题。调亮度与对比度，开启透视对齐斜拍四角，切换前后，关闭再重选，确认并返回调整 | 方向、边缘和步骤与选区一致，斜边拉正，预览与确认一致，关闭矫正保留外接矩形，恢复原图可重选 |
| MM-T10 | 两端快速拖角、连续滑动、取消、处理中换图或返回，再进入。尝试加载失败，检查上次成功草稿 | 页面可操作，仅最新任务更新，失败可恢复，无旧图回写。只验图像处理，OCR 未接入 |

FR-104 已实现手动四角透视，未做自动页面检测。极端倾斜、超大图、低对比度与实际设备性能待验证。

## P003-A 反馈补记 · 2026-12-20

用户反馈 P003 模拟器已测功能通过，未提供逐项编号，不据此改写 ENV-T05、MM-T01、MM-T10 或 UI-003 的逐项状态。真机 ENV-T04 等保持 NOT_RUN，集中到最终验收。
