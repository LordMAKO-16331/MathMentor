# 系统架构与冻结版详细设计
文中源码路径相对工程根目录。SwiftUI 负责页面，UIKit 承接系统相机。学习记录保存在本机，联网识别与文本辅导使用百炼客户端直连。没有业务后端、学生账号或远程监控。

## 入口与职责
- MathMentor/MathMentorApp.swift → MathMentor/ContentView.swift。三个根页分别由 MathMentor/Features/Home/HomeView.swift、MathMentor/Features/History/HistoryView.swift、MathMentor/Features/History/ParentCenter.swift 承接。档案、隐私、数据与 AI 设置从首页进入。
- MathMentor/Features/ImageIntake/ 负责采集和变换。原图、处理参数、裁剪结果与上传副本分离。用户结束裁剪后先看图，再决定识别方式。
- MathMentor/Features/Recognition/ 下的 RecognitionService.swift、DraftCleaner.swift、ReviewText.swift、ReviewPage.swift 分别承接转录、清理、可编辑稿和流程。原始证据不按正确答案改写。修正文稿直接在本地重新批改。
- MathMentor/Core/Math/MathValidator.swift 处理确定性判定，FormulaText.swift 处理数学文本。GradingResultView.swift 位于 Recognition 目录。结果按答案、过程和首错组织，证据不足时保留待核对状态。
- MathMentor/Features/Tutoring/ 中 TutorService.swift 绑定确认版本与对话。新版本隔离旧回复，辅导不能改写数学判定。

## 数据关系和写入规则
以下文件位于 MathMentor/Features/History/。

| 对象 | 写入与读取 | 边界 |
|---|---|---|
| LearningStore.swift 中的 Homework、LearningVersion | 作业 ID 关联图片与 record.json，current 表示有效版本，previous 留存旧版本。HistoryReview.swift 支持历史修正 | 新作业独立，改稿沿用作业 ID。历史查看不触发网络 |
| 错题本 | 可靠错误、自动归档和当前版本未主动取消共同决定可见性 | 左滑只请求确认。确认取消写入 archiveDismissed，复归可恢复。新版本重新判定，取消不改历史正确率 |
| Library.swift | 收藏等级、备注、总结及多个知识点关联。用户标签和数学证据分离 | 收藏不代表错误，关联多个标签不复制原记录 |
| Concept.swift、LearningPath.swift、PracticeBank.swift、PathViews.swift | 知识关系、专项、出题校验和显式提交。练习事件关联来源与版本 | 复测另记，未提交草稿不计入成绩 |
| Dashboard.swift、Assessment.swift | 统计有效判定和呈现状态。正确率分母为可靠正确数加可靠错误数 | 待核对、未作答和超范围分列，缺少过程证据不表示过程正确 |

识别失败可取消、改用本地或人工修正。保留原始图像以便重裁。联网许可关闭后不能撤回已发送的请求。历史修改与删除应在独立演示数据上操作。
