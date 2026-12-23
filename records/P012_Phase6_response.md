# P012 · 多模态数学识别与练习输入 · 2026-12-22

## 改动与边界

- MathImageReader、BailianClient、AIConnection 和 AISettingsView 复用北京百炼、Keychain、额度拦截及用量统计。默认 qwen3-vl-plus，备选仅手选。图像许可独立于文字辅导。只传当前裁剪输出的无损 PNG，保留像素与色彩块，禁止附带拍摄元数据。超过 7,000,000 字节提示缩小选区或用本机识别，不静默降质。无后台重试。
- 按[视觉理解](https://help.aliyun.com/zh/model-studio/vision/)、[兼容接口](https://help.aliyun.com/zh/model-studio/qwen-vl-compatible-with-openai)和[结构化输出](https://help.aliyun.com/zh/model-studio/qwen-structured-output)使用 image_url、JSON Object 和关闭思考。RecognitionService 保留原始 JSON、题型、杂项和歧义。Vision 行数及文本接近时提供行位置和候选，无法定位则展示完整裁剪图。多题要求重新裁剪。
- ImageIntakeView、ReviewPage、ReviewText、DraftCleaner、GradingResultView、ReviewPhoto 实现同一当前选区复用、旧任务隔离、自动进入结果、修正后本地重判、原图放大和诊断。首错仍需确认原图，超范围 AI 分析仅主动触发，不写入判定。未改 MathValidator、工程配置或部署版本。
- PathViews、LearningStore、LearningViews 接通多行编辑、光标符号插入、显式提交、重编与数据边界说明。未发现旧代码有明确的失焦提交回调。改为独立按钮样式限定命中区域。普通练习修改同一事件，复测重新作答生成新 ID。未提交草稿仅在当前页面保留。

## 验证

临时副本，iPhone 18 Pro / iOS 27.0 模拟器。首次合并运行超时中断，不计通过。分组单测首次发现 ImageIO 解码产生 EXIF 字段，改为过滤 PNG 块并校验解码属性。增加第二种末行误读和重裁回归后，最终执行以下命令，均退出 0。

```sh
xcodebuild -project work/MathMentor.xcodeproj -scheme MathMentor -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' -derivedDataPath "$PWD/derived" -disableAutomaticPackageResolution -parallel-testing-enabled NO -only-testing:MathMentorTests/ImageRecognitionTests -only-testing:MathMentorTests/OCRDraftTests -only-testing:MathMentorTests/ReviewEntryTests -only-testing:MathMentorTests/LearningPathTests -only-testing:MathMentorTests/LiveTutorTests -test-timeouts-enabled YES -maximum-test-execution-time-allowance 60 build test
xcodebuild -project work/MathMentor.xcodeproj -scheme MathMentor -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' -derivedDataPath "$PWD/derived" -disableAutomaticPackageResolution -parallel-testing-enabled NO -only-testing:MathMentorUITests/PracticeEditingTests -only-testing:MathMentorUITests/PathUITests -test-timeouts-enabled YES -maximum-test-execution-time-allowance 90 test-without-building
```

最终 xcresult 30 项单测、3 项 UI 测试通过，零失败、零跳过。网络使用替身。未读取真实凭据或调用百炼。

| 验收 | 实际证据 |
|---|---|
| OCR01–03 | B01 请求结构、替身解码和双裁剪修正通过。本机 Vision 仍漏符号 |
| OCR04–05 | B02 保留首错，B03 确认文本未完成且步骤正确。图像实测见下表 |
| OCR06–07 | 七图双裁剪共 14 份 PNG 尺寸与元数据检查通过。复杂表达式、杂项和多题云端质量 NOT_RUN |
| OCR08–09 | B01 两种末行误读修正，x=7 与 x = 7 答案和过程均正确。局部疑点独立判定通过 |
| OCR10、12、14 | 替身验证当前同图复用、换裁剪版本、旧响应失效、原图和裁剪图对应。真实用量与原图缩放手测 NOT_RUN |
| OCR11 | 替身断网、401、402、429、500、空响应通过。真实降级手测 NOT_RUN |
| OCR13 | PracticeEditingTests、PathUITests 验证换行、焦点切换、草稿、符号、提交、重新编辑和练习复测路径。单测验证普通事件更新及复测成绩保留 |

## 七图本地对照

macOS 本机 Vision，非 iOS 或云端。沙箱内首次执行返回 Foundation._GenericObjCError.nilError，授权后本机脚本成功。A 全图，B 四边各内缩 1 像素。按数学内容人工逐行对照，忽略空白、宽度、X/x、明确题号和排版标点。B06 计第 8、10 题，忽略右侧残题。时间为单次测量，不用于推断速度差异。

| 样本 | 完整正确行 A / B | 毫秒 A / B | 关键字符及顺序 |
|---|---|---|---|
| B01 | 2/5、3/5 | 415、103 | 行序保留。第一步等号误读，A 末位 2 丢失，B 漏负号。末行分别为 メ=7、メニ7，7 保留，x 均误读。自动回归分别修改 3、2 个字段 |
| B02 | 4/4、4/4 | 125、99 | 保留原错 3x+4=19，书写顺序一致 |
| B03 | 2/3、2/3 | 102、110 | 题号和系数连成 12.5，步骤顺序与空答案保留，未擅改小数 |
| B04 | 0/4、0/4 | 172、176 | 分数、幂和负号拆散，末行模糊，无法恢复完整顺序 |
| B05 | 0/3、0/3 | 114、133 | 幂丢失，负号、等号、变量及水印混入，保留大致行序 |
| B06 | 1/10、1/10 | 139、136 | 绝对值、分数、负号、邻题混行，仅第 10 题题干完整 |
| B07 | 1/9、1/9 | 176、181 | 多元项、幂、数字和字母混淆，仅第二题题干完整 |

真实百炼逐图关键字符、完整行、步骤顺序、用户实际修正次数、耗时、输入输出 Token 和响应 ID 全部 NOT_RUN。离线 Vision 不消耗 API Token。替身用量不作真实证据。原始输出附后。

## 最少人工验收

在已配置的 App 导入 B01，裁剪后允许图像联网，核对五行及识别详情，修正后确认响应 ID 不变。B02 对照原错，B03 检查未作答。专项练习输入两行、切换焦点，显式提交后重编，复测重答检查保留两次。完整模型回归继续使用其余开发图，不需补图。真实设备与云端质量保留待验。

### B01_source_2.jpg · 内缩 0 px · 652×656 · 415 ms
    （14） 5（x-1）=3（2x-4）：
    解：5x-526x-1
    5x-6X=-12+5
    -Xニー7
    メ=7

### B01_source_2.jpg · 内缩 1 px · 650×654 · 103 ms
    （14）5（X-1）=3（2x-4）：
    解：5x5526x-12
    5x-6x=-12+5
    -X= -7
    メニ7

### B02_student_error.png · 内缩 0 px · 1280×910 · 125 ms
    8. 3（x+4）= 19
    解：3x+4=19
    3x=15
    x=5。

### B02_student_error.png · 内缩 1 px · 1278×908 · 99 ms
    8. 3（x+4）= 19
    解：3x+4=19
    3x=15
    x=5。

### B03_no_answer.png · 内缩 0 px · 1280×910 · 102 ms
    12.5（x-2）=20
    解：5x-10=20
    5x=30。

### B03_no_answer.png · 内缩 1 px · 1278×908 · 110 ms
    12.5（X-2）=20
    解：5x-10=20
    5x=30。

### B04_source_1.jpg · 内缩 0 px · 1074×641 · 172 ms
    9
    110. -2” 小一X （-2 H（08）-5x（-21
    4 3）
    1：原成=-849
    128
    11- 8-5十4
    12：
    81

### B04_source_1.jpg · 内缩 1 px · 1072×639 · 176 ms
    9 2
    110.-2* +一X 11 +（081.5x1-2）
    4 3
    .原式=一84入每一隻+5本
    4
    128
    いー 5「4
    12
    81

### B05_source_3.jpg · 内缩 0 px · 996×515 · 114 ms
    （2）（3x）•（一4xy）
    解：原ニマ7メ3・（一4xy）
    二ー108xy
    头张C

### B05_source_3.jpg · 内缩 1 px · 994×513 · 133 ms
    （2）（3x）•（一4xy）
    解：原式ニマ7メ3・（一4メ2y）
    二ー108大り
    头杀C

### B06_source_4.jpg · 内缩 0 px · 827×805 · 139 ms
    （8） （9）一台
    解：原成二一方一号一弄一片 解：原式二
    三（台一昔）一停+）
    二ー元
    （10）-1.35+（-0.63）+ 0.35+（-5.37）
    解：原式二-135-0:63+035-537
    =（135+035）-10.63+537）
    ニー1一6
    二7

### B06_source_4.jpg · 内缩 1 px · 825×803 · 136 ms
    （8） -|-（十）---|当 （9）
    解：原式二一方一号一、-三 解：原式二
    =（占一昔）一停+）
    いー
    二ー宮
    （10）-1.35+（-0.63）+0.35+（-5.37）
    解：原式二-135-0.63+0.35-537
    =（135+035）-（0.63+537）
    ニー1一6
    二一7

### B07_source_5.jpg · 内缩 0 px · 1290×935 · 176 ms
    （1）-0.6a'b-2ab-3.4ah+3ab+4a'b；
    解：原式=（-0.60263-3426+426）-206+3a6
    = （-4026+4026） +a6
    二0+a0
    二ムり
    （2）3（4b+2a）+ 4（a-3b）
    解：原式ニ120+60+40-126
    126-126+6a+40
    二/00

### B07_source_5.jpg · 内缩 1 px · 1288×933 · 181 ms
    （1）-0.6a2b-2ab-3.4a'b+3ab+4a'b：
    解：原式=（-0-6036-3.42574026）-206+300
    = （-4026+4026）+06
    二0+a6
    二ムり
    （2） 3 （4b+2a）+4（a-3b）
    解：原式ニ126ま60+4a-126
    126-126 +6a+40
    二/0α
    空H③禄空学让

