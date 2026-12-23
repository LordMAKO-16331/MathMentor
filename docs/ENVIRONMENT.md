# MathMentor 环境与兼容性登记表
E0.1 | DRAFT | 关联 O10、O09、O07、O21、NFR-14、FR-101/102/105/906

## 1. 用户确认表
| 项目 | 当前值 | 证据/填写方式 |
|---|---|---|
| Mac 型号、芯片、内存 | [TBD] ____ | 关于本机 |
| macOS 版本及 build | 27.0.1（26A434） | P001 用户提供 |
| Xcode 版本及 build | 27.0，build TBD | P001 用户提供 |
| iOS SDK 版本 | iPhoneSimulator 27.0，真机 SDK TBD | xcrun 模拟器 SDK 路径 |
| 新版模拟器机型和 runtime | iPhone 18 Pro，iOS 27.0 | P001 用户提供 |
| 旧版真机机型 | iPhone 15 Plus | P001 用户提供 |
| 真机 iOS 版本 | 18.7.8 | P001 用户提供 |
| Minimum Deployment Target | iOS 18.0（三个 Target，Debug/Release） | project.pbxproj 静态核对 |
| 低版本模拟器 runtime | [TBD] ____（可选） | Xcode 平台组件、设备列表 |
| Bundle ID / Team | com.mako.MathMentor / TBD | 工程配置，仅记录 Bundle ID |
| Developer Mode / 真机配对 | [TBD] ____ | USB 连接并信任，按系统提示启用 |
| 真机基础项目启动 | NOT_RUN | 日期、日志/截图 ____ |
| AI API 供应商/预算/网络 | [TBD] ____ | O07；不登记密钥 |
| Codex 执行环境 | 本地 Mac，工程位于默认工作区外 | 本轮路径检查 |
| 截止日期 / 交付方式 | 原计划 2026-12-18 / TBD | P001 用户提供 |

上述命令由用户自行运行，仅读取版本及设备信息；无需提供序列号、UDID、账号、密钥。不要为了测试升级真机。先确认 Xcode 支持该设备系统。

## 2. 兼容策略（候选）
- SDK 是编译所使用的系统 API 集合；deployment target 是最低可安装运行的系统版本；Simulator runtime 与真机 OS 是独立测试环境。
- 使用本机可用的最新稳定 SDK（已安装版本为准），不强制 Beta；最低部署目标在确认真机后批准，建议若真机仍为 iOS 18.x 则以 iOS 18.0 为候选，检查所有 P0 依赖与工具链后再设置。若实际版本不同则重新评估。
- 不为了使用新版界面特性提高最低系统要求。对确实需要的新版 API，使用 `if #available(iOS 27.0, *)` 等与实际 API 引入版本匹配的检查；旧版使用功能等价的基础 UI 或服务。不要把示例版本当作所有 API 的引入版本。
- OS 版本检查之外还需检查相机、运动数据、权限、网络、模型/设备能力。新版系统并不代表支持全部硬件能力。
- P0 功能在新版模拟器（以替代图像输入验证非硬件业务）和旧版真机完成真实闭环。P1 智能扫描需真机采样；若设备不支持，应降级手动拍摄并记录阻塞，不能声称 c 已完成。新版模拟器的相机替代入口可用不代表真实相机通过。
- 优先一份代码库、一套业务逻辑、不同 provider；不维护两个独立 App。接口示意：ImageSource（Camera/PhotoLibrary/Fixture），MotionSource（Device/Mock/Unavailable），AIService（Live/Mock）。测试模式与实际模式明确区分。

## 3. 版本与能力矩阵（待验证）
| 能力 | 新版模拟器 | 较旧真机 | 失败/缺失时处理 |
|---|---|---|---|
| 启动、导航、持久化 | NOT_RUN | NOT_RUN | 查构建/存储兼容 |
| 图像导入、裁剪、增强 | NOT_RUN | NOT_RUN | 样本输入或错误提示 |
| 实时相机 | 不作硬件验收 | NOT_RUN | 相册入口 |
| Motion 稳定度反馈 | 仅 Mock 逻辑测试 | NOT_RUN | 手动拍摄 |
| Live OCR/AI、网络 | NOT_RUN | NOT_RUN | 重试/取消、明确失败 |
| 批改、辅导、复测 | NOT_RUN | NOT_RUN | 记录结果及差异 |
| 新版 API 降级 | 新版分支 NOT_RUN | 旧版分支 NOT_RUN | 基础实现 |
| 真实性能/权限/内存 | 仅参考 | NOT_RUN | 真机为准 |

## 4. 核验来源
- Apple SDK 与 Xcode 系统要求：https://developer.apple.com/xcode/system-requirements/
- API 可用性：https://developer.apple.com/documentation/xcode/running-code-on-a-specific-version/
- 模拟器与真机运行：https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices
- 添加运行环境：https://developer.apple.com/documentation/xcode/downloading-and-installing-additional-xcode-components

## 5. 决策记录
- O10 最终批准值：____；批准日期：____；证据：____
- 最低版本变更及影响：____
- 无法获得的测试环境：____；验收处理：____

## 6. P001 · 2026-12-20

Swift 5.0 语言模式，App 默认 MainActor。用户已将两个测试目标从 27.0 调至 18.0，与 App 一致。用户曾在新版模拟器看到初始 Hello World，仅作历史观察。P001 模拟器、真机、单元及 UI 测试和完整环境冒烟均为 NOT_RUN。
