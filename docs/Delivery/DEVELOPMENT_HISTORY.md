# 从需求到功能冻结
依据工程 prompts、records、TRACEABILITY.md 和当前源码回溯。阶段编号沿用任务档案，未用 Git 提交时间推定开发日期。

| 阶段 | 关键决策与结果 | 可追溯证据 |
|---|---|---|
| P000–P002 | 建立文档和测试目录、首页框架。分开题干、步骤与答案，将数学判断做成可独立测试的组件 | MathValidatorTests，早期执行记录 |
| P003–P006 | 采集、裁剪、Vision、修正、批改和模拟辅导。OCR 漏字促使流程区分识别疑点与学生错误 | B01 开发回归，P005-C 对照实验，P006 系列记录 |
| P007–P009 | 对照课程 B/C/D/E，接入百炼、独立连接检查和本地历史 | COURSE_REQUIREMENTS.md、LiveTutorTests、LearningStoreTests |
| P010–P013 | 串联训练、复测、学情，接入 Motion 和联网识别，补齐本地档案及隐私入口 | LearningPathTests、CameraMotionTests、ImageRecognitionTests |
| P015 系列 | 上传改为主动操作，扩充可确定验证的数学范围，C2 将核心用户聚焦到初一家长 | P015-C1/C2 执行记录、ParentCenter.swift |
| P016 系列 | 统一记录检索和收藏，迭代多结构练习、上传副本、分数结构、历史修正和多知识点 | StabilityTests、DeliveryTests、LibraryUITests |
| P017-A/B | 按版本保存取消归档，纠正参数题分类。真机反馈揭示左滑取消后行消失，追加 UI 回归后冻结 | FreezeTests、D32 追加记录与负责人最终反馈 |

SDD 示例可选 D32。先以“取消归档后不自动恢复”写持久化断言。负责人进一步区分了“取消这次操作”和“确认移除”，据此补充可见行仍能点击的界面断言。Codex 用于实现、测试和证据整理，负责人确定目标、体验和验收边界。课程报告可引用这次反馈说明为什么读盘测试不足以验证交互。
