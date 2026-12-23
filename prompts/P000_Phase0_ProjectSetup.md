# P000_Phase0_ProjectSetup
MathMentor 工程接管与开发准备

一、项目背景

这是一个单人 iOS 期末项目，采用软件工程、
规格驱动开发（SDD）与 Codex 相结合的开发方式。

项目名称：MathMentor
目标用户：初一数学自主学习学生，家长辅助。
计划交付日期：2026-12-18。

三个核心模块：
F01 智能作业识别与过程批改。
F02 AI 个性化学习辅导。
F03 学情分析与强化训练。

本轮仅负责工程接管、检查和目录准备，
不实施任何业务功能。

二、已知开发环境

macOS 27.0.1（26A434）
Xcode 27.0
新版模拟器：iPhone 18 Pro，iOS 27.0
旧版真机：iPhone 15 Plus，iOS 18.7.8
Minimum Deployment Target：iOS 18.0
Bundle Identifier：com.mako.MathMentor

用户已经手动运行初始工程，
新版模拟器成功显示 Hello World。

旧版真机、单元测试、UI 测试均未执行。

三、本轮任务

1. 检查当前工作目录及实际绝对路径。

2. 检查是否包含 MathMentor.xcodeproj、
MathMentor、MathMentorTests、
MathMentorUITests。

3. 使用只读方式检查 Git 仓库状态、
当前分支、已有 commit 和未提交文件。
若不存在 Git 仓库，仅报告，不自行初始化。

4. 静态检查必要的工程配置，确认：
- iOS Deployment Target
- App Target
- Unit Test Target
- UI Test Target
- Swift 语言配置
- Bundle Identifier
- 当前工程文件组织方式
- 是否使用文件系统同步目录

5. 检查现有 Swift 文件及项目入口，
说明目前的工程结构。

6. 在包含 MathMentor.xcodeproj 的工程根目录
创建以下缺失目录：

docs/
prompts/
records/
test_data/

若目录已经存在则保留。
不要将这些目录加入 App Target。

7. 在根目录建立以下缺失文件：

TRACEABILITY.md
CHANGELOG.md

仅建立必要的追踪表头及初始记录。
不得虚构需求实现状态、Git 记录和测试结果。

8. AGENTS.md、HANDOFF.md 及其他需求文档
后续由项目负责人提供。
如果已经存在则读取并遵守，
如果尚不存在则列入待补充清单，
不要自行编写替代版本。

四、执行限制

- 不修改任何现有 Swift 源代码。
- 不修改 project.pbxproj。
- 不修改签名、部署版本及平台配置。
- 不安装依赖。
- 不运行 xcodebuild。
- 不启动模拟器或安装真机。
- 不执行网络请求。
- 不提交、推送或切换 Git 分支。
- 不删除或覆盖任何已有文件。
- 不编造测试证据。
- 不访问工程目录之外的无关文件。

五、开发记录

将本轮完整原始提示词保存至：

prompts/P000_Phase0_ProjectSetup.md

将本轮执行报告保存至：

records/P000_Phase0_response.md

若同名文件已经存在，不覆盖，报告冲突。

六、输出要求

完成后使用中文输出：

1. 实际工程根目录。
2. 当前工程目录树。
3. Git 状态。
4. 工程配置检查结果。
5. 已创建文件与目录。
6. 现有测试模块及测试框架。
7. 缺少的 SDD 文档。
8. 兼容性风险及其他问题。
9. 是否具备进入 P001 的条件。

本轮完成后停止，等待下一轮任务。
