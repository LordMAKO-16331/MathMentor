# P007 · 课程核查和基线校正

本轮由课程原文出发，核对 AGENTS、HANDOFF、RAM V0.3.2、环境 E0.1、测试计划、现有概要设计、追踪、P006-C 记录及相关 Swift 调用。Git 起始 main 尚无提交，项目文件未跟踪。使用 git --no-optional-locks status -sb、rg、sed、head、tail 及本地文档核验。只读审查与文档更新，构建、测试、设备和 Live 均 NOT_RUN。

[原始指令](../prompts/P007_Phase5_CourseBaseline.md) · [课程依据](../docs/COURSE_REQUIREMENTS.md) · [实现与证据矩阵](../TRACEABILITY.md) · [缺陷](../docs/DEFECTS.md) · [依赖与排期](../docs/DEVELOPMENT_PLAN.md) · [P008 技术设计](../docs/MathMentor_识别与批改概要设计.md)

未发现当前追踪表把 Mock 宣称为 Live 或把空历史宣称为已持久化。历史叙述有三处易误读。P006-B 曾在辅导页提供退出，P006-C 后入口移至结果页。P006-A 保存统一返回识别页的说明只适用于识别页发起的编辑。原 RAM 的阻断条件已被部分批改和低置信提示调整。已补现行说明。依据 ReviewPage.resultPage、ReviewText.result、GradingResultView.toolbar 及 TutorView.controls。旧报告保留为当时快照。课程原文没有要求全做 46 项候选冲刺条目，优先级和范围仍待负责人裁决。
