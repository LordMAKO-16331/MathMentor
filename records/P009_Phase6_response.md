# P009 · 本地历史与错题归档 · 2026-12-21

RAM V0.3.2，F03，课程 B/E 数据支撑。用户反馈 P008 已收到真实 AI 回复。P009 未访问外部服务。

- LearningStore、LearningViews 管理本机匿名档案、时间倒序、检索、两图与缩略图、逐行结果、错因、版本及对话。Controls、HomeView、HistoryView 分发首页、历史和个人页入口。历史左滑删除，错题左滑仅取消归档。清空需二次确认。
- ImageIntakeView 向 ReviewSession 注入真实来源。ReviewPage 在接受判定后保存，GradingResultView 提供收藏和重试，TutorService 仅在有效非模拟回复完成后回传。图像算法、判分、请求接口、工程配置均未改。确认首错前不新建正式记录。已有记录改稿进入不可靠状态时用暂定版本隔离旧结论。
- 测试资源仅在测试目标，取自 test_data/P005B 的 B01、B02。测试启动参数 -IsolatedHistory 只在 DEBUG 走临时目录。未读留出集。

## 执行证据

隔离副本，macOS 27.0.1，iPhone 18 Pro 模拟器 iOS 27.0，arm64。首次 build 退出 1，检索字段层级错误已修正。首轮 build test 退出 0，41 项通过。增加重启回归及后台写图后最终执行

```
xcodebuild -quiet -project work/MathMentor.xcodeproj -scheme MathMentor -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' -derivedDataPath "$PWD/derived" -disableAutomaticPackageResolution -parallel-testing-enabled NO -only-testing:MathMentorTests -only-testing:MathMentorUITests/FoundationUITests build test
```

退出 0，xcresulttool summary 和 tests 确认 42 通过、0 失败、0 跳过，含 37 项单测和 5 项 FoundationUITests。日志含调试器版本查询提示。工程回写前比对原始文件，回写后逐文件比对测试副本。

| 验收 | 结果与边界 |
|---|---|
| DB-01、11 | PASS，testArchiveSurvivesRelaunch 以 B02 确认稿和开发图建立记录，终止后移除样本参数，重启核对首页、历史和错题归档同一 UUID，清空后返回空状态 |
| DB-02、03 | PASS，restoreAndClassify 读取三份图像文件、原文、首错第 2 行及 ET03，B01 正确和待核对版本不自动归档，Mock 不写入。样本使用全图，实际不同选区的像素对照 NOT_RUN |
| DB-04、05 | PASS，versionAndDialogue 同 ID 两版仅一条记录，拒绝低版本及迟到回复，恢复仅展示当前对话 |
| DB-06、07 | PASS，订正、恢复、取消归档、手动收藏、单条删除与其他记录保留 |
| DB-08 | 部分验证，隔离目录外哨兵保留、UI 确认及取消通过。清除只操作 Learning-v1，无 Keychain 或设置写入。真实密钥前后对比 NOT_RUN |
| DB-09 | PASS，阻塞目录触发失败后重试成功，缺失原图仍能读取结构化记录。缺图提示视觉验收 NOT_RUN |
| DB-10 | 历史与错题详情 UI 已运行，静态核对仅本地读取，无识别或辅导调用。网络计数探针 NOT_RUN |

真机、正式账户、完整拍摄至保存、深色与大字号人工核对 NOT_RUN。等待保存指示消失再终止应用。未完成写入时强制终止可能丢失该次未提交内容。OCR 及裁剪问题保留到 P012。P010 尚未实施。
