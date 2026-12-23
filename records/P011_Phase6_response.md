# P011 · Camera 与 Core Motion 联合拍摄辅助

RAM V0.3.2，课程 C/E，FR-101、105、906、908。ImageIntakeView 保留系统相机并安装 CameraGuideOverlay，CameraMotion 通过 CMMotionManager 读取重力投影、用户加速度和旋转速率。仅相机创建服务。覆盖层不接收触摸，图片与后续处理不变。仅在 App 的两套配置增加运动用途说明。运动数据不留存、不联网。

设备目标 20 Hz，视图 10 Hz。三次有效读数后显示，超过 0.6 秒失效。平滑后按屏幕平面重力投影 0.22/0.14 切换倾斜提示，按加速度 0.075 g 或角速度 0.45 rad/s 归一化，晃动优先，回稳阈值为 0.48。均为初始工程参数，须真机核对。水平仅供参考。

## 构建和测试

隔离副本，iPhone 18 Pro / iOS 27.0 模拟器。首次退出 1，默认参数触发主线程隔离编译错误，改由 CameraSheet 显式构造并注入服务。最终命令如下。

```
xcodebuild -quiet -project work/MathMentor.xcodeproj -scheme MathMentor -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' -derivedDataPath "$PWD/derived" -disableAutomaticPackageResolution -parallel-testing-enabled NO -only-testing:MathMentorTests/CameraMotionTests -only-testing:MathMentorUITests/FoundationUITests/testCameraFallbackAndReturn build test
```

退出 0，xcresult 5 通过、0 失败、0 跳过。plutil 核对生成产物包含相机及运动说明，MinimumOSVersion 18.0。

| 编号 | 证据 |
|---|---|
| CM01、05、06 | CameraMotionTests.lifecycle 注入启动、停止、后台恢复和重复进入通过。真机场景通知联动 NOT_RUN |
| CM02、03 | tiltShakeAndRecovery 稳定、倾斜、加速度与角速度晃动、回稳和滞回通过。实际帧率及感受 NOT_RUN |
| CM04 | overlayCannotInterceptShutter 覆盖层不拦截点击通过。真实快门 NOT_RUN |
| CM07 | 静态核对 PhotosPicker 不创建 Motion。实际导入 NOT_RUN |
| CM08 | staleAndUnavailable 和 testCameraFallbackAndReturn 通过。无数据、过期、无效、模拟器不可用及相册替代入口已覆盖 |
| CM09、10 | 真机 NOT_RUN，暂不宣称课程 C 通过 |

真机用 iPhone 15 Plus / iOS 18.7.8 普通启动。取景时保持手机近水平、倾斜、摇动、回稳，检查绿色提示、圆点、倾斜及稳住提示。晃动时仍按快门，重拍后确认，核对原图没有叠加提示并进入裁剪。另测切后台恢复、取消再进和相册。调试时在 start、stop 设断点核对采样生命周期，体验测试关闭断点。用匿名作业录制同一段取景和状态变化，记录设备、系统及结果作为 MM-T02、CM10 证据。
