# P005-A · 直角转向与裁剪边界

[原始指令](../prompts/P005A_Phase4_CropRotation.md) · FR-103、FR-104 · 需求工作台 V0.3.2

## P005-A · 2026-12-21 用户报告的模拟器缺陷

| 编号 | 用户实测现象 | 状态 |
|---|---|---|
| P005-D01 | 横图全选转 90° 后报越界，偏心选区没有跟随照片 | OPEN，已修改，待模拟器复验 |
| P005-D02 | 拖动裁剪边界无法触及当前照片的全部四边 | OPEN，已修改，待模拟器复验 |

未据此改写其他测试状态。模拟器验收后再关闭，真机留至最终验收。

## 根因及修改

P005 的快捷转向只累加自由旋转角度。裁剪控制点又被限制在初始归一化范围 0…1，未反映当前照片偏移及缩放。已检查 ImageIntakeView 中的 pending、confirmed 与恢复流程，沿用 ImageSettings 值快照，未改识别与批改接口。

- MathMentor/Features/ImageIntake/ImageProcessor.swift 新增直角朝向和适配范围。转向时按 (1−y, x) 映射四角并重排，平移向量变为 (−dy, dx)，奇数次转向交换参考宽高。保留自由旋转和缩放。CropGeometry 的同一变换矩阵用于预览、逆映射到原图边界及 Core Image 导出。边界拖动分轴处理，沿拖动路径取原图边界交点，斜图以先触边的端点为准。
- CropSurface.swift 从矩阵读取图片中心、角度和倍率，固定视口内适配朝向，四周预留 24 pt，沿用 22 pt 触控半径。按可用视口限制拖点，允许超过初始参考框。放大后用单指平移使视口外的边缘可见。双指自由旋转时选框依然固定，实际越界仍提示并阻止导出。
- CropWorkspace.swift 快捷转向和重置调用成组变换，沿用历史快照。重置照片时逆转直角方向，清除自由旋转、缩放和平移。
- MathMentorTests/CropGeometryTests.swift 新增 5 个 Swift Testing 方法。几何测试只验证坐标及状态，不代替系统手势与真实导出检查。

## 静态检查与验收

swiftc -typecheck 覆盖 iOS 18 模拟器 DEBUG 与真机非 DEBUG 源码分支，Swift 5、MainActor、MemberImportVisibility，退出码 0。临时生成可测试 ImageProcessor 模块，静态核对测试文件，退出码 0。未运行 xcodebuild、应用、单测或设备测试。

Xcode 选择 MathMentor 和 iPhone 18 Pro / iOS 27.0。⌘6 → MathMentorTests → CropGeometryTests 可运行下列单测。⌘R 选一张四角内容不同、边缘有标记的匿名横图。手动路径分别记录裁剪截图与完成后识别页图片，允许像素取整误差。

| 编号 | 方法 | 模拟器复验预期 | 状态 |
|---|---|---|---|
| A5-01 | landscapeFullSelection | 默认全选转 90°，不报越界，导出完整竖图 | NOT_RUN |
| A5-02 | offCenterSelectionAndFourTurns | 偏心选区随照片转，首转宽高交换，同一原图内容；连续四转恢复原方向和选区 | NOT_RUN |
| A5-03 | edgesFollowMovedPhoto | 移动或缩小照片后分别拖四边至实际边缘，转向后重复，逐边核对导出 | NOT_RUN |
| A5-04 | zoomedEdgeBeyondInitialFrame | 放大后单指平移，边界移到视口内后可拖到，导出无拉伸填充 | NOT_RUN |
| A5-05 | combinedTransformAndUndoSnapshot | 双指缩放旋转并平移，再转 90°，核对内容；依次撤销验证手势与转向历史 | NOT_RUN |

两个缺陷均不因静态检查而关闭。iPhone 15 Plus / iOS 18.7.8 真机最终验收 NOT_RUN。
