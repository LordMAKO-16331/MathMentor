# B / C / D / E 技术证据索引
下列路径以工程根目录为起点，行号对应冻结快照。答辩时可按符号名定位。

## B · 识别和辅导
1. MathMentor/Features/Recognition/ReviewPage.swift 第 133 行 start(cloud:) 接收主动选择。MathImageReader.swift 第 163 行 transcribe 将上传副本交给模型，第 51 行 parse 解析题干、步骤、答案与疑点。同目录 RecognitionService.swift 第 90 行 DeviceRecognition.transcribe 通过 VNRecognizeTextRequest 提供离线识别。
2. MathMentor/Features/Tutoring/TutorService.swift 第 8、52、63 行分别为 TutorContext、LiveTutorService、TutorSession。题目与批改证据、家长或学生模式、历史和本次问题共同构成文本请求。TutorView.swift 显示回复。AIConnection.swift 中 TutorKeychain 使用 Security，默认 qwen3-vl-plus，备选 qwen3.7-plus，不自动切换。
3. 证据见 MathMentorTests/ImageRecognitionTests.swift、LiveTutorTests.swift、DeliveryTests.swift 和 P009、P016-C 记录。真实回复由负责人反馈，模型正确性需逐题核实。

## C · Camera 与 Core Motion
MathMentor/Features/ImageIntake/ImageIntakeView.swift 第 297–307 行 CameraSheet 将 CameraGuideOverlay 安装到系统相机。CameraMotion.swift 第 17、50、69 行的 DeviceMotionSource、MotionFilter、CameraMotion 将重力、用户加速度及旋转速率转成防抖提示。CameraGuideOverlay.swift 显示反馈。相册不需要运动采样，退出及后台停止，提示不阻止手动快门。

证据见 MathMentorTests/CameraMotionTests.swift 和 records/P011_Phase6_response.md。现场在同一相机画面展示静止、倾斜与晃动。注入样本无法证明真实硬件联动。

## D · 异步、网络与取消
MathMentor/Features/Tutoring/BailianClient.swift 第 113 行 complete 以 Codable 构造文本或图像请求，URLSession 异步收发，解析响应与用量。TutorService.swift 第 113、132 行 cancel 和 send 管理在途请求。取消和版本检查防止过期结果回写，截断可保留正文并由用户选择续写。图像处理独立使用 actor。网络替身见 MathMentorTests/StabilityTests.swift、LiveTutorTests.swift，证据范围见 P016-B、C 记录。

## E · 图像变换与上传
MathMentor/Features/ImageIntake/CropWorkspace.swift、CropSurface.swift 承接旋转、缩放、平移和八点选区。ImageProcessor.swift 第 88、118、172、213 行分别定位 CropGeometry、sourcePoint、ImageProcessor 和 render。由统一映射回到源图，Core Image 渲染选区，支持透视、亮度及对比度。MathMentor/Features/Recognition/MathImageReader.swift 第 132 行 upload 优先 PNG，再根据字节限制调整 JPEG 质量和尺寸。ReviewPhoto.swift 提供查看。证据见 MathMentorTests/CropGeometryTests.swift、StabilityTests.swift 及 P016-B 大图实验。
