# MathMentor 需求追踪

## P017-B · 2026-12-23 交付冻结

| 交付范围 | 实现索引 | 证据 |
|---|---|---|
| F01 · FR-101–112、116 · B/C/D/E | CameraMotion、ImageProcessor、MathImageReader、MathValidator | P011、P016-C、P017-A D33 |
| F02 · FR-201–204 · B/D | TutorSession、BailianClient、ParentCenter | P009 负责人反馈、P016-B/C 替身 |
| F03 · FR-301–311、313 · 本地学习 | LearningStore、PracticeBank、Dashboard | P016-B 题库、P017-A D32 含追加 UI |

按模块索引，不代表各条款全通过。见 [分轮证据](docs/Delivery/TEST_SUMMARY.md)。


| 任务 | 需求 ID | 变更范围 | 测试状态 | 记录 |
|---|---|---|---|---|
| P000 | 不涉及业务需求 | 工程静态检查与目录准备 | NOT_RUN | [执行报告](records/P000_Phase0_response.md) |
| P001 | FR-902 | ContentView.swift、HomeView.swift、ComingSoonView.swift，导航骨架 | UI-001–004 NOT_RUN | [报告](records/P001_Phase1_response.md) |
| P001 | FR-301、FR-302 | HistoryView.swift、HomeView.swift，空状态及入口 | UI-002、004 NOT_RUN | [报告](records/P001_Phase1_response.md) |
| P001 | FR-901、FR-903 | ProfileView.swift，档案和家长入口 | UI-002、004 NOT_RUN | [报告](records/P001_Phase1_response.md) |
| P001 | NFR-10、NFR-11、NFR-14 | AppTheme.swift、Controls.swift、HomeHeroIllustration.swift，适配待验 | UI-005、ENV-T01–03 NOT_RUN | [环境](docs/ENVIRONMENT.md) |
| P001 | NFR-12、NFR-13 | FoundationUITests.swift、追踪表及归档 | UI-001–003 NOT_RUN | [测试源码](MathMentorUITests/FoundationUITests.swift) |
| P001 | RULE-10、RULE-15 | Controls.swift、ComingSoonView.swift，空状态，无模拟记录 | UI-004 NOT_RUN | [报告](records/P001_Phase1_response.md) |
| P001 手动 | FR-902、NFR-10 | iPhone 18 Pro / iOS 27.0，用户反馈与聊天五张截图（未入库） | T01–T10 PASS，自动化、辅助大字、旧机 NOT_RUN，独立于 UI-001–005 | [补记](records/P001_Phase1_response.md) |
| P002 | FR-110 / AC-FR-110 | MathValidator.swift 独立验答 | MV01、03、05、06 NOT_RUN | [测试](MathMentorTests/MathValidatorTests.swift) |
| P002 | FR-111 / AC-FR-111 | MathValidator.swift 相邻等价与首错 | MV01、03–05 NOT_RUN | [报告](records/P002_Phase1_response.md) |
| P002 | FR-112 / AC-FR-112 | MathValidator.swift ET02、03、99 | MV02、03、05 NOT_RUN | [测试](MathMentorTests/MathValidatorTests.swift) |
| P002 | FR-116 / AC-FR-116 | MathValidator.swift 未完成、待复核、超范围，O12 OPEN | MV06、07 NOT_RUN | [报告](records/P002_Phase1_response.md) |
| P002 补记 | FR-110、111、112、116 | MathValidatorTests，iPhone 18 Pro / iOS 27.0 模拟器，用户反馈 | MV01–MV07 全部 PASS；旧机、其他语法与准确率未验证，O12 OPEN | [实测补记](records/P002_Phase1_response.md) |
| P003 | FR-101、FR-906 | HomeView、ImageIntakeView、相机用途说明，FoundationUITests | ENV-T04、MM-T01、UI-003 NOT_RUN | [验收](records/P003_Phase2_response.md) |
| P003 | FR-102 | ImageIntakeView 单选与换图 | ENV-T05 NOT_RUN | [验收](records/P003_Phase2_response.md) |
| P003 | FR-103、FR-104 | CropSurface、ImageProcessor 四角裁剪与手动透视、亮度对比度 | MM-T01 NOT_RUN | [验收](records/P003_Phase2_response.md) |
| P003 | FR-908 | IntakeSession、ImageProcessor 取消、过期隔离、草稿恢复 | MM-T10 图像部分 NOT_RUN | [验收](records/P003_Phase2_response.md) |
| P003 补记 | FR-101–104 | 模拟器已测功能，用户反馈 | 已测范围 PASS，未逐项确认的状态保持不变，真机 NOT_RUN | [补记](records/P003_Phase2_response.md) |
| P003-A | FR-101、FR-102 | ImageIntakeView 整图确认及来源对应操作 | A01 NOT_RUN | [报告](records/P003-A_Phase2_response.md) |
| P003-A | FR-103 | CropSurface、ImageIntakeView 八点裁剪与取消回退 | A02、A03 NOT_RUN | [报告](records/P003-A_Phase2_response.md) |
| P003-A | FR-104 | ImageIntakeView 二级图像调整及前后对比 | A04 NOT_RUN | [报告](records/P003-A_Phase2_response.md) |
| P004 | FR-101–104 | ImageIntakeView、CropSurface、ImageProcessor 直接裁剪与旋转 | P4-C1–C3、真机 ENV-T02/04 NOT_RUN | [验收](records/P004_Phase3_response.md) |
| P004 | FR-106–108、RULE-02 | RecognitionService 本机 Vision、原文与待校对分行 | P4-R1 NOT_RUN，Live 未接入 | [原始识别](records/P004_Phase3_response.md) |
| P004 | FR-109、116、RULE-01、12 | ReviewPage 复核、人工确认、旧版本失效 | P4-R2 NOT_RUN | [人工校对](records/P004_Phase3_response.md) |
| P004 | FR-907、908 | ReviewSession、IntakeSession 取消、重试、隔离 | P4-R3、MM-T09 NOT_RUN，O07 OPEN | [恢复](records/P004_Phase3_response.md) |
| P004 | FR-909、910、RULE-15 | ImageIntakeView 本机说明、DEBUG 独立 Mock | P4-M1 NOT_RUN，无上传 | [测试边界](records/P004_Phase3_response.md) |
| P004-A | FR-101、102、103 / P004-D02 | ImageIntakeView、CropWorkspace 共用全屏入口、返回保稿 | A4-01、05、06 NOT_RUN | [记录](records/P004A_Phase3_response.md) |
| P004-A | FR-103、104、908 / P004-D01 | CropSurface、CropWorkspace、ImageProcessor 固定视口与旋转导出 | A4-02、03、04 NOT_RUN | [记录](records/P004A_Phase3_response.md) |
| P004-A 补记 | P004-D01 | 旋转时界面乱动修复，用户实测 | 仅布局稳定 PASS，A4-02 其余未确认 | [补记](records/P004A_Phase3_response.md) |
| P005 | FR-103、104 | CropSurface、CropWorkspace、ImageProcessor 双指变换与导出 | P5-01、02、07 NOT_RUN | [验收](records/P005_Phase4_response.md) |
| P005 | FR-109、116、RULE-01、02、12 | ImageIntakeView、ReviewPage 摘要确认、修正与版本失效 | P5-03、04、06 NOT_RUN | [验收](records/P005_Phase4_response.md) |
| P005 | FR-110–112、RULE-03–05 | GradingResultView、ReviewPage 调用 MathValidator，独立判定及首错 | P5-03–06 NOT_RUN | [验收](records/P005_Phase4_response.md) |
| P005-A | FR-103、104 / P005-D01 OPEN | ImageProcessor、CropWorkspace、CropSurface 直角转向与选区映射 | A5-01、02、05 NOT_RUN | [报告](records/P005A_Phase4_response.md) |
| P005-A | FR-103 / P005-D02 OPEN | CropSurface、ImageProcessor 当前图像边界与触控空间 | A5-03、04、05 NOT_RUN | [测试](MathMentorTests/CropGeometryTests.swift) |
| P005-B | FR-106–108 / P005-D03 OPEN | RecognitionService、DraftCleaner 原文保留与候选末行 | B-OCR NOT_RUN，B01 待补 | [同图对照](records/P005B_Phase4_response.md) |
| P005-B | FR-109、116 / RULE-01、02 | ReviewPage 逐行定位、人工核对 | B-EDIT NOT_RUN | [校对](records/P005B_Phase4_response.md) |
| P005-B | FR-110–112 / RULE-03、05、12 | ReviewPage 原错复核及版本失效 | B-GRADE、B-UT NOT_RUN | [测试](MathMentorTests/OCRDraftTests.swift) |
| P005-B | NFR-10、14 / P005-D04 OPEN | ImageIntakeView、ReviewPage 安全区与辅助字号 | B-UI、B-DEVICE NOT_RUN | [界面](records/P005B_Phase4_response.md) |
| P005-B 补证 | FR-106–109、116 | 用户原图 B01 候选及 B04–B07，目视转录已登记 | OCR、App 校对与批改、界面仍 NOT_RUN | [逐图记录](records/P005B_Phase4_response.md) |
| P005-C | FR-106–108 / P005-D03 OPEN | B01 对比度增强新增负号误读，保留默认 Vision | Mac 已执行，未改善 | [实验](records/P005C_Phase4_response.md) |
| P006 | FR-201–204、210、910 | TutorService、TutorView 引导、追问及主动解析 | B01/B02 Mac Mock PASS，MM-T06 Live NOT_RUN | [记录](records/P006_Phase5_response.md) |
| P006 | FR-902、RULE-12 | ReviewPage 确认版本失效、GradingResultView 入口 | Mac 会话失效 PASS，MM-T05 和 UI NOT_RUN | [测试](MathMentorTests/TutorTests.swift) |
| P006-A | FR-109–112、116、902 / RULE-14 | 识别页底部操作和题干范围分流 | B07 原文回放、B01 人工转录 Mac PASS，P005-D04 iOS UI NOT_RUN | [记录](records/P006A_Phase5_response.md) |
| P006-A 页面复修 | AC-FR-109-A/B、AC-FR-110-A/B、AC-FR-902-A | 固定入口、草稿保存、可靠性结果分流 | B01 Mac PASS，iOS UI NOT_RUN | [记录](records/P006A_Phase5_ReviewFlow_response.md) |
| P006-B-D01 | FR-109–112、116 | 部分批改及低置信提示 | B01 Mac PASS，iOS UI OPEN | [记录](records/P006B_Phase5_response.md) |
| P006-B-D02 | FR-106–109、112 | Vision 行框、局部重读、首个不等价复核 | Mac Vision PASS，iOS UI OPEN | [记录](records/P006B_Phase5_response.md) |
| P006-B-D03 | FR-203、204、210、910 | 分开辅导消息及模拟能力说明 | Mac Mock PASS，Live NOT_RUN，iOS UI OPEN | [记录](records/P006B_Phase5_response.md) |
| P006-B-D04 | FR-902、RULE-12 | 再拍及回首页，清理旧会话 | 类型检查 PASS，iOS UI OPEN | [记录](records/P006B_Phase5_response.md) |
| P006-C | FR-109–112、116、203、902 | 全屏结果、编辑快照、辅导返回及顶栏退出 | iOS 类型检查 PASS，导航及加载 UI NOT_RUN | [记录](records/P006C_Phase5_response.md) |
| P006-C | FR-106–108 / P005-D03 OPEN | 同图 Vision 原始与局部重读对照 | Mac 7 个固定裁剪，完整行 5/31 → 3/31，局部重读未采用 | [逐行记录](records/P006C/ocr.json) |

## P007 课程技术追踪矩阵

依据 [课程原文](docs/COURSE_REQUIREMENTS.md)、[RAM §1、§3、§7](docs/MathMentor_Requirements.md)、[测试计划](docs/TEST_PLAN.md)。以下为工程实现审查，课程认定由教师给出。每轮按 CR、技术项、FR、测试编号和证据更新。

| 项目 | 现状与源码依据（路径相对 MathMentor/） | 缺口、验证与阶段 |
|---|---|---|
| CR01–05 | 用户、痛点和技术路线见 RAM §1 及 [P007 计划](docs/DEVELOPMENT_PLAN.md)。三模块覆盖诊断、讲解、再练 | CR06 演示闭环待 P008–014，原 CR08 作为单人项目过程记录保留 |
| B · 部分 | Features/Recognition/RecognitionService.swift:30–37 的 DeviceRecognition 调用 VNRecognizeTextRequest 和 perform。Core/Math/MathValidator.swift 的 validate 使用精确有理数和一次式规则。Features/Tutoring/TutorService.swift:35–82 仅 DEBUG 参数可创建 Mock，普通模式服务为空 | Mac 七个裁剪首轮完整 5/31 行，局部重读 3/31，见 [P006-C](records/P006C_Phase5_response.md)。P008 实际多轮 AI，P012 数学 OCR，MM-T03–06。云端 AI 认定 O01 待确认 |
| C · 部分 | Features/ImageIntake/ImageIntakeView.swift:88–96、280–295 使用 AVCaptureDevice 授权和 UIImagePickerController 拍照。App 源码未发现 CoreMotion 或 CMMotionManager 调用 | P011 真机同时演示取景、摇动和稳定解除，MM-T02，O02/O09。相册与模拟样本不提供第二种传感器证据 |
| D · 部分 | Features/ImageIntake/ImageProcessor.swift:172、213 的 actor 处理图像，DeviceRecognition actor 执行 OCR，ImageIntakeView.swift 的 run 以任务代号隔离旧结果。ReviewPage.swift 的 start 有超时取消。TutorService.reply 目前返回本地文本，未发现网络客户端 | P008 补网络请求，P014 补线程时间线、界面响应及失败恢复记录，MM-T09/10。actor 本身不能证明运行线程和性能 |
| E · 已实现，待验 | ImageIntakeView.load、CameraSheet、CropSurface、CropWorkspace 和 ImageProcessor.render 连接 PhotosUI、相机、旋转裁剪与导出。ImageProcessor.swift:174、229、244 使用 CIContext、CIPerspectiveCorrection、CIColorControls | [P005-A](records/P005A_Phase4_response.md) 的选框及边缘回归未关闭。MM-T01 真机拍摄和双端导出待验。MM-T11 原图标注另列 |
| A/F/G | RAM §1.1 未选。工程为 iOS 应用，未建立 AR、三项新特性或 visionOS 的课程证据 | 不计入 CR07。B/C/D/E 目标四项，课程至少三项，当前不足以宣称达标 |

**功能审查。** F01 的单题采集到确认、范围预检、独立验答和步骤比较已有代码。P002 用户反馈 MV01–07 通过，仅覆盖当时的测试。ReviewText.result、ReviewPage.grade、GradingResultView.compare 的部分批改和相邻行核对仍需设备回归。FR-113 仅有条件行图，FR-114/115 无完整分类映射，FR-117 多题批改未实现。F02 已有问答、提示与主动解析的界面和模拟逻辑，未实现 Live。F03 未形成记录、错题或复测闭环。Features/Home/HomeView.swift:47–51、History/HistoryView.swift:6、Profile/ProfileView.swift 和 Core/Components/Controls.swift:67 的预留入口与空状态不能作为交付。见 [缺陷清单](docs/DEFECTS.md)。
| P008 | B/D、FR-201–205、210、907–910 | 百炼直连、Keychain、会话及异常控制 | iOS 模拟器 33 项单测 PASS，AI-01–10 分项见报告，MM-T06/09 Live NOT_RUN | [记录](records/P008_Phase5_response.md) |
| P008-A | B/D、FR-203、907–910 | 共享 Scheme、系统粘贴、独立测试及单条回复诊断 | 模拟器 34 项单测 PASS，真实网络及界面 NOT_RUN | [记录](records/P008A_Phase5_response.md) |

### P009 · RAM V0.3.2 · F03

| 需求 | 证据 | 状态 |
|---|---|---|
| FR-301、302、904 | LearningStore、LearningViews、LearningStoreTests、FoundationUITests，DB-01–07、09、11 | 模拟器验证，真机待验 |
| FR-303 | HomeworkList 关键词匹配日期、题干及预留分类字段 | 部分实现，组合筛选待 P010 |
| FR-901、905、909 | 本机匿名目录、数据管理、受保护文件及删除范围说明，DB-07–10 | 隔离测试及静态检查，真实 Keychain 对照待验 |

[分项证据](records/P009_Phase6_response.md)

### P010 · RAM V0.3.2

| 需求 | 实现与验证 |
|---|---|
| FR-114/115、207–209、304 | Skill、SkillCard、LearningVersion，LP01–04 本地验证。LP11 真实 AI 待验 |
| FR-305–311 | PracticeEvent、LearningStore、PracticePage、AttemptList，LP04–10 有效事件、来源、重载、删除与反馈 |
| FR-313 | ProgressSummary、LearningReport，LP09–10 样本与统计。展示阈值暂定，开放事项保持原状态 |

[测试边界](records/P010_Phase6_response.md)

### P011 · 课程技术追踪矩阵增量（更新 P007 C/E）

| 技术项 | 实现与需求 | 验收 |
|---|---|---|
| C · 已接入，待真机证明 | FR-101、105、906、908。CameraSheet 系统相机与 DeviceMotionSource 真实运动数据同时驱动取景辅助。CameraGuideOverlay 随窗口和场景管理采样 | MM-T02、CM01–08 部分验证，CM09/10 真机 NOT_RUN，O02/O09 保留 |
| E · 保留图像采集链 | 原图交回 captured，覆盖层不写入图像，相册不启动采样 | MM-T01 拍摄、重拍与裁剪真机回归 NOT_RUN |

[分项证据与取证方法](records/P011_Phase6_response.md)

### P012 · 2026-12-22

| 范围 | 实现与证据 |
|---|---|
| B/D/E · FR-103、106–109、116、908–910 | MathImageReader、BailianClient、ReviewSession、ReviewPhoto，OCR01–08、10–12、14。本机 Vision 与替身分开，Live NOT_RUN |
| FR-110–112、301–302 | 修正重判及版本复用，OCR08–10、14。超范围参考不计自动错题 |
| FR-305、308–311 | PathViews、LearningStore、PracticeEditingTests，OCR13 显式提交与复测新尝试通过 |
| C | 拍摄辅助不变，真机证据仍待验 |

[逐项状态](records/P012_Phase6_response.md)

### P013 · RAM V0.3.2 · 2026-12-22

| 需求 | 落点与状态 |
|---|---|
| FR-901、904、905 | StudentProfileView / LearningStore，FC01、09 档案与清除回归通过 |
| FR-211、314、903 | FamilyView / ProgressSummary，FC02、03 真实数据链与本地建议，家庭实测待验 |
| FR-902、906–908 | 共用路由与会话，FC05–08 模拟器选定路径通过，拍摄真机待验 |
| FR-909 | PrivacyView / AIConnection，FC04 两通道撤销和共享开关通过，Live NOT_RUN |
| 课程 B/C/D/E | FC10 保留现有实现，P012 联网识别提升为用户定性反馈，联合传感器证据仍待真机 |

[执行记录与验证边界](records/P013_Phase7_response.md)

## P015-A · UI15
| 验收 | 实现与证据 | 状态 |
|---|---|---|
|01–02、11|AppTheme、Dashboard、Flow15Tests，截图见 records/P015A|重点页抽测，全页面组合待验|
|03–04|IntakeSession、ReviewSession，ImageRecognitionTests.changedCropAndCorrectedTail|替身零次与一次通过，真实网络 NOT_RUN|
|05–06|ReviewPage、LearningStore、Flow15Tests|重新选择与丢弃已测，完整重裁及统计真机待验|
|07–09|RootRoute、ArchiveControls、Flow15Tests|结果与历史首页、取消归档弹窗及滚动丢弃抽测，辅导回首页待验|
|10|PreparationTests.fixedData|计算耗时已测，真机帧率 NOT_RUN|
|12|LearningStoreTests、LiveTutorTests、PathUITests|选定回归通过|

## P015-B · RAM V0.3.2 与 12 月 22 日补充规范
| 范围 | 实施与回归依据 | 状态 |
|---|---|---|
| FR-110–112、116 | MathValidator、ExpansionTests、MathValidatorTests。用户新样例、52 个大小写字母、整式、分数、幂、首错与未完成 | 本地通过，有界语法 |
| FR-106–109、907–910 | DraftCleaner、MathImageReader、BailianClient。B01–B07 图像编码与确认文本、异常分类和单次请求 | 替身通过，真机异常原因 OPEN |
| FR-207–209、304–311、313 | 题型分类、模板、历史、练习、辅导、学情和家庭详情 | 选定测试通过，全设备体验待验 |
| UI15-01–12 后续 | Flow15Tests、PathUITests、ProfileUITests 和 FoundationUITests。子页隐藏底栏，重裁恢复、草稿保护与数据管理 | 分批回归，证据在 records/P015B |

## P015-C1 · RAM V0.3.2 及本轮增量
|需求|实现及验证|边界|
|---|---|---|
|FR-106–109、907–910|RecognitionService、DraftCleaner、MathImageReader、BailianClient、AIConnection。DomainTests、ImageRecognitionTests、LiveTutorTests|网络替身通过，真实识别效果 NOT_RUN|
|FR-110–112、116|MathValidator、ReviewText、MathDomain。DomainTests、ExpansionTests、MathValidatorTests、ReviewEntryTests|有限精确根式、实数解集、线性系统与区间交集，证明逻辑不出确定性成绩|
|FR-207–209、304–311、313|FormulaText、MathText、ProofOutline、学习及辅导视图。TutorTests、LearningPathTests、LearningStoreTests|原训练模板保留，新增题型不误标为一次方程|
|UI15 延续|Flow15Tests.testFlow、testLightDiscard，PathUITests.testIndependentFlow|模拟器选定流程通过，真机待核|

## P015-C2 · RAM V0.3.2 与家长定位增量
|需求|实现|证据与边界|
|---|---|---|
|C2-01，FR-101、103、109|ContentView、HomeView、ProfileView、GradingResultView|FoundationUITests、Flow15Tests。真实拍摄待验|
|C2-02，FR-201–209|TutorSession、TutorMessages、TutorView、GuideChoice|ParentTests.separate、TutorTests、LiveTutorTests。真实服务 NOT_RUN|
|C2-03，FR-114、115、304–306|Concept、KnowledgeMap、ConceptDetail|ParentTests.lessons、ParentUITests。导图节点与题库覆盖分开记录|
|C2-04，FR-301–303、307–311|PracticePage、PracticeEvent、LearningStore|ParentTests.linked、LearningPathTests、PathUITests、ParentUITests.testRedo|
|C2-05，FR-313、901、904、905|ParentCenter、Dashboard、Evidence|按有效记录统计，版本变更使索引失效。详见本轮执行记录|

## P016-A · RAM V0.3.2 增量
|需求|实现|验证|
|---|---|---|
|FR-110–116|Assessment、StepCards、SolutionSummary|LibraryTests、MathValidatorTests、LibraryUITests|
|FR-201–209|ParentCenter、HomeworkList、TutorView|模拟家长选题与聊天。真实调用 NOT_RUN|
|FR-301–311、313|HistoryView、Library、WorkFilter、Dashboard、KnowledgeMap、PathViews|旧档迁移、收藏、筛选、学习记录与训练截图|
|FR-901、904、905|LearningStore、LibraryFile|隔离存储、重启与清除。实际用户数据未用于测试|

## P016-B · RAM V0.3.2 增量
FR-106–116 → MathImageReader、RecognitionService、MathValidator、StepCards → StabilityTests、DomainTests、ImageRecognitionTests。FR-201–209 → BailianClient、TutorMessages、TutorSession → LiveTutorTests 与多轮替身。FR-304–311、313、901、904、905 → PracticeBank、PathViews、LearningVersion → catalog、rotation、savedTraining、LibraryTests 和练习 UI 回归。证据见 records/P016B_Phase7_response.md。

## P016-C · RAM V0.3.2 与 D20–D31
- FR-103、104、908 → CropSurface、CropWorkspace、ReviewPhoto → Flow15Tests.testFlow、CropGeometryTests。
- FR-106–116、201–209 → FormulaText、MathValidator、ReviewText、TutorMessages、TutorSession → DeliveryTests.grouping / rendering / networkConflict、LiveTutorTests。
- FR-301–313、901、904、905 → HistoryReview、LearningStore、Library、Dashboard、ParentCenter → DeliveryTests.repair / migration、LibraryUITests、Flow15Tests.testReports。
- 证据及范围见 records/P016C_Phase7_response.md。保留 P016-B 题库结构矩阵。

## P017-A · 2026-12-23 功能冻结
P016-C 负责人真机总体通过。D32 按批改版本保存取消归档意图，支持从历史重新加入。D33 参数二次题分类与待分类兜底。补充简体中文返回本地化。FreezeTests 及相关回归 23/23 通过，本补丁真机 NOT_RUN。详见 records/P017A_Phase7_response.md。后续仅准备课程报告及演示材料。
