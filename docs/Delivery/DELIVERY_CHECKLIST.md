# 工程与交付检查单｜2026-12-23
## 启动与依赖
用 Xcode 27.0 打开 MathMentor.xcodeproj，选择共享 Scheme MathMentor 和 iPhone 18 Pro / iOS 27.0 模拟器，按 ⌘R。真机使用已配置签名及兼容设备，最低 iOS 18.0。Swift 语言模式 5.0。App 标识 com.mako.MathMentor。共享 Scheme 的 -MathMentorTestMode 为关闭状态。普通本地功能无需密钥。若需联网，由负责人在首页设置中自行配置并确认额度和上传范围。

工程文件未发现 Swift Package 引用，根目录未见 Podfile。主要依赖为 SwiftUI、UIKit、AVFoundation、PhotosUI、Core Motion、Vision、Core Image、ImageIO、Foundation URLSession、Security。测试使用 Swift Testing 与 XCTest。百炼是可选联网服务。

## 私有备份范围
| 路径 | 操作 |
|---|---|
| MathMentor.xcodeproj/ | 保留 project.pbxproj、共享 Scheme 和工作区基础文件，排除 xcuserdata |
| MathMentor/ | 源码、Assets.xcassets、zh-Hans.lproj 一并保留 |
| MathMentorTests/、MathMentorUITests/ | 保留测试源码。单测 B01–B07 及 UI 测试 B02 共 8 个图片文件需在授权的私有备份内按原路径单独核对 |
| docs/、prompts/、records/ | 保留内部需求、设计、测试及过程证据。截图、原始提示和日志只做受限备份 |
| test_data/ | 单独受控存放，禁止直接打入公开包。未读取留出集与真值 |
| 根目录 | 保留 .gitignore、AGENTS.md、HANDOFF.md、TRACEABILITY.md、CHANGELOG.md。私有版本库元数据单独保护 |

## 备份与提交顺序
1. 当前 main 无提交，索引 0 文件，无已配置远端。主要文件均未跟踪。现有 .gitignore 排除 test_data、普通 PNG/JPG 及测试图片。git archive HEAD 无可用快照，仅复制 Git 也不能恢复。
2. 在受控加密磁盘建立日期标记的本地副本，另存一份离线副本。排除 DerivedData、build、.build、.DS_Store、xcuserdata、临时文件、日志、xcresult、安装包及构建归档。需保留的原始测试证据单独受控。不要复制设备沙盒、Keychain、个人配置、签名私钥、描述文件、环境变量或本地凭据。
3. 对副本生成 SHA-256 清单，在独立目录恢复，核对共享 Scheme、资源及测试夹具，再验证构建。工程副本不会备份用户在 App 内的学习数据。本轮未实际制作备份或恢复。
4. 若获批准，在私有仓库按文件白名单分批暂存，核对 git status --ignored、git diff --cached --stat 与内容，再决定首次提交。不要全量强制加入图片。对外提交前单独确认素材授权、个人路径、开发团队标识和必要脱敏。未经授权禁止推送。

## 对外分享
仅将 docs/Delivery 下八份 Markdown 作为候选文字材料。未嵌入图片、用户档案、真实对话、密钥或本机绝对路径。源码和内部文档仅作相对路径索引。工程常见密钥模式扫描未命中不构成完整安全保证。若课程要求截图或源码，逐项人工复核并另制脱敏副本，不要整包发送原工程。
