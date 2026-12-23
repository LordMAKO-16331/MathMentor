# P017-A · 功能冻结 · 2026-12-23

D32 在 LearningStore 按确认版本保存主动取消，读取与同版更新优先遵守。错题列表及待订正统计共用归档判据，历史正确率仍按判定计算。主动恢复走作业历史详情。旧数据沿用可判断状态，无法追溯已经丢失的意图。未复现原真机触发链。

D33 修正 MathDomain 默认一次方程的回退。负责人样例分类为含参数的一元二次方程，本地判定仍为超范围。中文收尾采用简体中文环境和本地化资源，构建产物含 zh-Hans.lproj/Localizable.strings。

Xcode 27.0 (27A266a)，iPhone 18 Pro / iOS 27.0 模拟器，隔离工程副本及临时学习数据。一次构建成功，退出码 0，6 套件 23 项全部通过。含取消归档后读盘、旧迁移冲突、重新加入、新题及版本隔离、收藏复测保留与分类对照。未调用真实 AI。

真机和 UI 操作 NOT_RUN。请取消一题归档，切页重进并强退重启，从作业历史重新加入；再查看参数题分类及中文系统返回文案。读盘测试未模拟整个进程重启。

## 执行命令
    /Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild -project work/MathMentor.xcodeproj -scheme MathMentor -destination "platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0" -derivedDataPath derived -disableAutomaticPackageResolution -parallel-testing-enabled NO "-only-testing:MathMentorTests/FreezeTests" "-only-testing:MathMentorTests/LearningStoreTests" "-only-testing:MathMentorTests/LearningPathTests" "-only-testing:MathMentorTests/LibraryTests" "-only-testing:MathMentorTests/ReviewEntryTests" "-only-testing:MathMentorTests/DomainTests" build test

### D32 追加修复 · 2026-12-23
负责人反馈弹窗取消后列表行临时消失。左滑入口去除 destructive 角色，仅弹窗确认执行移除。历史删除同样处理。iPhone 18 Pro iOS 27.0 模拟器 LibraryUITests.testCancelUnarchiveKeepsVisibleRow 通过（1/1），取消后原行可再次左滑，确认后重进为空。真机及历史删除路径未复测。
