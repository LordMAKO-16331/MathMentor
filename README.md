# MathMentor · 家长数学辅导助手

**MathMentor** 是一款面向七年级学生家长的 iOS 应用，也支持学生自主学习。家长可以拍下孩子的解题过程，找出从哪一步开始出错，了解怎样讲解，再通过同类新题观察孩子能否独立作答。

**项目状态**　功能冻结 · 负责人已完成最终真机验收 · 最低支持 iOS 18.0

[快速启动](#快速启动) · [数学与训练](#数学与训练) · [测试与边界](#测试与边界) · [交付文档](#交付文档)

## 从一道错题开始

孩子把 `3(x + 4) = 19` 写成了 `3x + 4 = 19`，接着得到 `3x = 15`、`x = 5`。家长知道答案有误，却可能说不清孩子在哪一步出了问题。

| 家长想解决的问题 | 功能 | 可以采取的行动 |
|---|---|---|
| 从哪一步开始错了？ | **F01 拍照识别与作业批改** | 对照原图核对转录。逐步批改定位到去括号这一步，后面的移项即使局部正确，也沿用了前面的错误。 |
| 怎样讲，孩子才有机会自己发现？ | **F02 AI 家长辅导与知识理解** | 切换家长指导或学生辅导。家长可以问孩子“如果有三袋东西，每袋都有 4 个苹果，这一共是几个苹果？” |
| 订正后能独立做出来吗？ | **F03 错题管理、专项训练与学习反馈** | 从错题进入分配律知识点，练习同类变式，再独立复测。学习记录分别展示手动订正与复测结果。 |

**推荐路径**　拍照或导入 → 裁剪单题 → 主动选择识别方式 → 核对原图与批改 → 家长引导 → 专项训练 → 独立复测 → 查看学情。

## 快速启动

| 项目 | 开发与验证环境 |
|---|---|
| 工具链 | macOS、Xcode 27.0、Swift 5 语言模式 |
| 部署范围 | iOS 18.0 及以上 |
| 模拟器 | iPhone 18 Pro / iOS 27.0，可从相册导入 |
| 真机 | iPhone 15 Plus / iOS 18.7.8，适合演示拍摄和运动辅助 |
| 依赖 | 使用 Apple 原生框架，无需安装第三方 SDK |

1. 在 Xcode 中打开 [MathMentor.xcodeproj](MathMentor.xcodeproj)，选择共享 Scheme `MathMentor`。
2. 选择已安装的 iOS 模拟器，按 **⌘R** 运行。使用真机时，请先配置自己的开发团队及有效签名。
3. 从首页选择「从相册导入」，裁出一道题，点击「使用离线识别」。本地识别、数学批改、历史记录和专项训练无需 API 密钥。

### 可选的联网识别与 AI 辅导

1. 在阿里云百炼华北 2（北京）准备自己的 API Key，确认模型访问权限、可用额度及「免费额度用完即停」设置。
2. 打开 **首页 → 设置 → AI 服务设置**，输入密钥并保存。业务空间 ID 留空时使用北京公共地址。默认模型为 `qwen3-vl-plus`，可手动选择 `qwen3.7-plus`。
3. 按需点击「测试连接」。这会发起一次真实文本请求，可能消耗额度。普通启动请保持 `-MathMentorTestMode` 关闭。

> 密钥保存在本机 Keychain，请勿写入源码、提交到仓库或展示在截图中。裁剪完成不会自动上传，主动选择联网识别时发送裁剪区域的图像副本。AI 辅导会发送题目、学生作答、批改信息及相关对话。请先移除姓名、学校等个人信息，可在隐私设置中撤销联网许可。

## 系统架构

```mermaid
flowchart TD
    A["相机或相册"] --> B["方向处理与单题裁剪"]
    M["Core Motion 拍摄提示"] -.-> A
    B --> C{"用户选择识别方式"}
    C -->|本地| D["Apple Vision"]
    C -->|联网| E["百炼多模态识别"]
    D --> F["转录与按需修正"]
    E --> F
    F --> G["MathValidator 本地批改"]
    G --> H["批改结果与原图"]
    H -->|主动提问| I["家长指导或学生辅导"]
    H --> J["LearningStore 本地记录"]
    I -->|关联当前版本的对话| J
    J --> K["错题与知识点"]
    K --> L["专项训练与独立复测"]
    L -->|作答记录| J
    J --> N["学情分析"]
```

原图、识别输入、机器转录和人工确认稿分别保留。修正文字后直接在本地重新批改，同一作业更新有效版本，旧版辅导与新稿隔离。取消错题归档保留作业历史和原始判定，收藏也不改变正确率。

### 技术栈与课程要求

| 技术项 | 实现方式 | 关键源码 |
|---|---|---|
| B · AI | 多模态转录、个性化多轮辅导，Vision 提供离线方案 | [MathImageReader](MathMentor/Features/Recognition/MathImageReader.swift) · [TutorService](MathMentor/Features/Tutoring/TutorService.swift) |
| C · 两类设备感知 | Camera 采集画面，Core Motion 依据重力、加速度和角速度提示倾斜与晃动，保留手动快门 | [CameraMotion](MathMentor/Features/ImageIntake/CameraMotion.swift) · [相机覆盖层](MathMentor/Features/ImageIntake/CameraGuideOverlay.swift) |
| D · 异步与网络 | Swift 并发、actor、URLSession、Codable，管理取消、重复请求和过期响应 | [BailianClient](MathMentor/Features/Tutoring/BailianClient.swift) · [AIConnection](MathMentor/Features/Tutoring/AIConnection.swift) |
| E · 图像处理 | UIKit、PhotosUI、Core Image、ImageIO，处理八点裁剪、旋转、透视、增强与上传压缩 | [ImageProcessor](MathMentor/Features/ImageIntake/ImageProcessor.swift) · [CropSurface](MathMentor/Features/ImageIntake/CropSurface.swift) |

### 工程目录

```text
MathMentor.xcodeproj/       Xcode 工程与共享 Scheme
MathMentor/
├── MathMentorApp.swift     应用入口
├── ContentView.swift       首页、学习记录、家长辅导三栏导航
├── Core/                   数学引擎、公式显示、主题与基础组件
└── Features/
    ├── Home/               首页与最近学习
    ├── ImageIntake/        采集、拍摄辅助与裁剪
    ├── Recognition/        识别、修正及批改结果
    ├── Tutoring/           AI 配置、网络客户端与辅导会话
    ├── History/            本地存储、错题、收藏、知识点、训练及学情
    └── Profile/            本地学习档案与隐私设置
MathMentorTests/            Swift Testing 单元及集成测试
MathMentorUITests/          XCTest 界面自动化测试
docs/Delivery/              课程交付资料
```

## 数学与训练

[本地数学引擎](MathMentor/Core/Math/MathValidator.swift) 在支持范围内使用精确有理数和多项式规范化，按表达式等价或方程解集检查推导。最终答案与书写过程独立判断。只写答案时，系统会说明过程证据不足。

| 领域 | 专项训练内容 |
|---|---|
| 数与运算 | 整数运算、有理数运算、绝对值、整数幂、算术平方根 |
| 整式与因式分解 | 合并同类项、去括号、平方差公式、因式分解 |
| 方程与不等式 | 移项、一元一次方程、消元法、一元二次方程、一元一次不等式 |

[本地题库](MathMentor/Features/History/PracticeBank.swift) 包含 **14 个专项、75 个结构条目**，提供基础、巩固、进阶三档难度。训练按结构轮换并对题面去重。学生可多行输入步骤，点击「提交答案」后才批改。原题重做和新题独立复测分别记录。

## 测试与边界

以下摘自[冻结版测试总结](docs/Delivery/TEST_SUMMARY.md)。各轮存在重复覆盖，结果按运行批次列出。

| 轮次 | 已记录的通过结果 | 主要覆盖 |
|---|---|---|
| P011 | 5 项 | 运动样本注入、生命周期与不可用降级 |
| P016-B | 60 项单测、4 项 UI 测试 | 题库、大图处理、网络替身、收藏与复测 |
| P016-C | 综合回归 64 项单测、6 项 UI 测试；定点复验 20 项单测、4 项 UI 测试 | 分数结构、历史修正、AI 冲突与导航 |
| P017-A | 构建成功，6 个套件共 23 项通过；追加 1 项 UI 回归通过 | 归档持久化、参数题分类、左滑取消后原行仍可操作 |

[题库校验](MathMentorTests/StabilityTests.swift) 对每个结构遍历参数 3 至 40，共 **75 × 38 = 2850 组**参考过程与答案的本地核验。这一数字统计参数样例，不代表独立单测数量或 OCR 准确率。部分测试依赖未随仓库分发的图片夹具，复现完整回归前请核对[交付检查单](docs/Delivery/DELIVERY_CHECKLIST.md)。

负责人已完成最终真机功能验收，未发现阻断性问题。网络替身验证请求和异常处理，运动样本注入验证提示逻辑。真实服务质量、硬件表现和不同设备布局仍需分别评估。

- **识别**　手写负号、分数线、指数与邻题可能引起误读。请先核对原图，再解释错误。
- **批改**　复杂根式、含参数方程的分类讨论及一般证明可能超出本地验证范围。系统保留待核对或超范围状态。
- **辅导**　AI 讲解可能出错或截断。未经可靠验证的 AI 判断不计入确定性错题统计。
- **学情**　正确率仅使用能可靠判定对错的作业。样本少时，不能据此推断孩子已掌握知识点。

## 交付文档

| 项目与实现 | 验收与演示 |
|---|---|
| [项目概览](docs/Delivery/PROJECT_OVERVIEW.md) | [测试总结](docs/Delivery/TEST_SUMMARY.md) |
| [系统架构与详细设计](docs/Delivery/ARCHITECTURE.md) | [能力边界](docs/Delivery/LIMITATIONS.md) |
| [技术实现与源码索引](docs/Delivery/TECHNICAL_IMPLEMENTATION.md) | [课堂演示指南](docs/Delivery/DEMO_GUIDE.md) |
| [开发历程](docs/Delivery/DEVELOPMENT_HISTORY.md) | [交付检查单](docs/Delivery/DELIVERY_CHECKLIST.md) |
