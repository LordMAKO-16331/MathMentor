# P010 · 题型总结、强化练习与学情分析

RAM V0.3.2，F03。LearningPath、PathViews 实现六类本地卡片、例题、练习、复测与分期统计。Controls、LearningViews 接通入口，GradingResultView 展开首错确认，LearningStore 沿用 Learning-v1。未改 OCR、MathValidator、网络或工程配置。

## 证据与边界

P009 reliableError 把任一证据不足、待复核、超范围用作整题否决条件。只有答案且答错时过程为 insufficient，旧规则漏收。首错原图确认曾折叠，未确认时没有有效错题证据。本轮按非临时版的答案、过程或确定错误行分别采信。仅有 OCR 疑点不归责。未核实的结果保留待核对状态，正确收藏不增加错题数。已存旧数据只补回原规则必然漏收的错误，保留可辨认的取消归档意图。未保存的旧作业无法补回。未访问用户设备实际数据。

归档与正确率分开，部分待核对保留可靠错误但排除在整题正确率外。按作业创建时间和练习提交时间筛选，少于 5 份完整作业或单项不足 3 次有效复测提示样本不足，阈值为展示约定，不推断掌握度。卡片由静态知识和持久化记录重建。关联练习按作业及确认版本写入，换版保留旧事件但不计当前统计，删除作业同步删除关联事件。自选专项存同目录 practice.json，仅清空全部时删除。例题参数 2，专项 3–20，复测 21–40，均先本地校验。未分类不推荐猜测题型。

## 测试

临时副本完整 build 退出 0。首轮 8 项通过，补充 B02 路径后最终命令如下。

```
xcodebuild -quiet -project work/MathMentor.xcodeproj -scheme MathMentor -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' -derivedDataPath "$PWD/derived" -disableAutomaticPackageResolution -parallel-testing-enabled NO -only-testing:MathMentorTests/LearningStoreTests -only-testing:MathMentorTests/LearningPathTests -only-testing:MathMentorUITests/PathUITests build test
```

iPhone 18 Pro / iOS 27.0 模拟器，退出 0，xcresult 9 通过、0 失败、0 跳过。LearningPathTests 4 项、LearningStoreTests 3 项、PathUITests 2 项。以临时目录和 B01、B02 确认文本测试，无重复 OCR。

- LP01–03 分类组合、迁移、重新批改、B02 题型关联通过。旧格式直接错答模拟记录从 0 条自动归档恢复为 1 条，主动取消后重载仍为 0。
- LP04–06 六类 234 组参数通过，UI 验证提交前隐藏解析和辅导、提交错误反馈、再练清空。
- LP07–10 关联、重复提交去重、重建存储后恢复、统计分母、级联删除通过。完整杀进程重启本轮未重测。
- LP11 静态检查及入口可见性通过。用户点击题型卡的联网 AI 讲解或提交后联网 AI 辅导才进入 P008 TutorView。真实网络、请求计数及真机 NOT_RUN。

人工验收可选已有错题进入题型卡，练习后独立复测，在学习记录检查关联和统计。联网验证由用户按需点击，核对 Live 标识和回复详情。P011 为下一轮。
