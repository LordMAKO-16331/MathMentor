#if os(iOS)
import Testing
import UIKit
@testable import MathMentor

private final class ImageFixtures {}
private actor RequestCounter {
    var count = 0
    func record() { count += 1 }
}
private actor ReadingStub: RecognitionService {
    private(set) var calls = 0
    func transcribe(_ image: CGImage) async throws -> Transcription {
        calls += 1
        try? await Task.sleep(for: .milliseconds(60))
        return try Transcription(rawLines: ["3(x+4)=19","3x+4=19","3x=15","x=5"])
    }
}

@MainActor struct ImageRecognitionTests {
    private func sample(_ name: String, _ ext: String = "jpg") throws -> CGImage {
        let url = try #require(Bundle(for: ImageFixtures.self).url(forResource: name, withExtension: ext))
        return try #require(UIImage(contentsOfFile: url.path)?.cgImage)
    }

    @Test func requestShapeAndCropPixels() async throws {
        let raw = #"{"question":"5(x-1)=3(2x-4)","steps":["5x-5=6x-12","5x-6x=-12+5","-x=-7"],"answer":null,"candidate":"x=7","kind":"一次方程","structure":"等式","number":"14","noise":["水印"],"multiple":false,"doubts":[]}"#
        let count = RequestCounter()
        let client = BailianClient { req in
            await count.record()
            let body = try #require(JSONSerialization.jsonObject(with: req.httpBody ?? Data()) as? [String:Any])
            #expect(body["model"] as? String == "qwen3-vl-plus")
            #expect(body["enable_thinking"] as? Bool == false)
            #expect((body["response_format"] as? [String:String])?["type"] == "json_object")
            let messages = try #require(body["messages"] as? [[String:Any]])
            let parts = try #require(messages.first?["content"] as? [[String:Any]])
            let url = try #require((parts.first?["image_url"] as? [String:String])?["url"])
            #expect(url.hasPrefix("data:image/png;base64,"))
            #expect(parts.count == 2)
            #expect(parts.last?["text"] as? String == MathTranscript.instruction)
            let response: [String:Any] = ["choices":[["finish_reason":"stop","message":["content":[["type":"text","text":"返回 JSON：\n"+raw]]]]],"id":"stub",
                                         "model":"fixture","usage":["prompt_tokens":100,"completion_tokens":40,"total_tokens":140]]
            return (try JSONSerialization.data(withJSONObject: response), 200)
        }
        let reader = MathImageReader(local: ReadingStub()) { png in
            try await client.complete(AIConfig(model: .standard, workspace: "", key: ""),
                messages: [.init(role: "user", content: MathTranscript.instruction)], limit: 2400, png: png)
        }
        let source = try sample("B01_source_2")
        let crop = try #require(source.cropping(to: CGRect(x: 1, y: 1, width: source.width-2, height: source.height-2)))
        let result = try await reader.transcribe(crop)
        #expect(await count.count == 1)
        #expect(result.response?.diagnostics?.finish == "stop")
        #expect(result.response?.usage?.total_tokens == 140)
        #expect(result.draft.steps.map(\.text) == ["5x-5=6x-12","5x-6x=-12+5","-x=-7"])
        #expect(result.draft.answer?.text == "x=7")
        #expect(result.draft.candidate)
        #expect(result.draft.question.text == "5(x-1)=3(2x-4)")
        #expect(result.payload?.noise == ["水印"])
    }

    @Test func sevenDevelopmentPhotos() throws {
        for name in ["B01_source_2.jpg","B02_student_error.png","B03_no_answer.png","B04_source_1.jpg","B05_source_3.jpg","B06_source_4.jpg","B07_source_5.jpg"] {
            let photo = try sample(String(name.dropLast(4)), String(name.suffix(3)))
            for margin in [0,1] {
                let crop = try #require(photo.cropping(to: CGRect(x: margin, y: margin, width: photo.width-2*margin,height:photo.height-2*margin)))
                let data = try MathImageReader.png(crop)
                let decoded = try #require(UIImage(data:data)?.cgImage)
                #expect(decoded.width == crop.width && decoded.height == crop.height)
                let source = try #require(CGImageSourceCreateWithData(data as CFData,nil))
                let props = CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [String:Any]
                #expect(props?["{GPS}"] == nil)
                let exif = props?["{Exif}"] as? [String:Any] ?? [:]
                #expect(Set(exif.keys).isSubset(of: ["PixelXDimension","PixelYDimension","ColorSpace"]))
                var offset = 8
                while offset + 12 <= data.count {
                    let name = String(decoding: data[(offset+4)..<(offset+8)], as: UTF8.self)
                    #expect(!["eXIf","iTXt","tEXt","zTXt","tIME"].contains(name))
                    offset += 12 + data[offset..<(offset+4)].reduce(0) { $0*256 + Int($1) }
                }
                #expect(offset == data.count)
            }
        }
    }

    @Test func correctedB01() throws {
        for answer in ["x=7","x = 7"] {
            let review = ReviewSession(image: try sample("B01_source_2"))
            review.edit = ReviewText(try DraftCleaner.make(["（14） 5（x-1）=3（2x-4）：","解：5x-526x-1","5x-6X=-12+5","-Xニー7","メ=7"],lowConfidence:[2,4,5]))
            review.edit.unreadable = true
            review.confirm()
            let old = review.confirmed?.id
            var draft = review.edit
            draft.steps[0].text = "5x-5=6x-12"
            draft.steps[2].text = "-x=-7"
            draft.steps[3].text = answer
            review.saveCorrection(draft)
            review.confirm()
            #expect(review.confirmed?.id != old)
            #expect(review.edit.steps.count == 3)
            guard case .graded(let r) = review.edit.result else { Issue.record("修正后未能批改"); return }
            #expect(r.answer == .correct && r.process == .correct)
        }
    }

    @Test func uncertaintyAndOriginalMistakes() throws {
        let payload = MathTranscript(question:"3(x+4)=19",steps:["3x+4=19","3x=15"],answer:"x=5",candidate:nil,kind:"方程",structure:"等式",number:"8",noise:[],multiple:false,doubts:[.init(line:2,reason:"符号存疑",candidates:["3x-4=19"])])
        let raw = try Transcription(payload, reply:.init(text:"fixture",diagnostics:nil),vision:nil)
        var edit = ReviewText(raw.draft)
        guard case .graded(let partial) = edit.result else { Issue.record("没有部分结论"); return }
        #expect(partial.answer == .incorrect && partial.process == .needsReview)
        edit.verify(raw.draft.steps[0])
        guard case .graded(let report) = edit.result else { Issue.record("未批改"); return }
        #expect(report.firstError?.line == 2 && report.firstError?.cause == .ET03)
        let b03 = ReviewText(try DraftCleaner.make(["5(x-2)=20","5x-10=20","5x=30"]))
        guard case .graded(let incomplete) = b03.result else { Issue.record("未完成题失败"); return }
        #expect(incomplete.answer == .incomplete && incomplete.process == .correct)
    }

    @Test func cancelAndCache() async throws {
        let stub = ReadingStub()
        let img = try sample("B02_student_error","png")
        let review = ReviewSession(image:img,service:stub)
        review.start()
        review.start()
        try await Task.sleep(for:.milliseconds(200))
        review.start()
        let calls = await stub.calls
        #expect(calls == 1 && review.raw != nil)
        let other = ReviewSession(image:img,service:stub)
        other.start()
        try await Task.sleep(for:.milliseconds(10))
        other.cancel()
        try await Task.sleep(for:.milliseconds(100))
        #expect(other.raw == nil && other.assignmentID != review.assignmentID)
    }

    @Test func unavailableCloud() async throws {
        for code in [0,401,402,429,500,200] {
            let client = BailianClient { _ in
                if code == 0 { throw URLError(.notConnectedToInternet) }
                return (Data(),code)
            }
            do {
                _ = try await client.complete(.init(model:.standard,workspace:"",key:""),messages:[.init(role:"user",content:"JSON")],limit:100,png:Data([1]))
                Issue.record("不应成功")
            } catch {
                let expected: [Int:AIError] = [0:.offline,401:.invalid,402:.quota,429:.limited,500:.service,200:.body]
                #expect(error as? AIError == expected[code])
            }
        }
    }

    @Test func editingAndRetestHistory() throws {
        let store = LearningStore(root: URL.temporaryDirectory.appending(path: UUID().uuidString))
        defer { store.clear() }
        let id = UUID()
        func event(_ attempt: UUID, _ answer: String, _ retest: Bool) -> PracticeEvent {
            PracticeEvent(id: attempt, skill: .integers, source: nil, retest: retest,
                          input: ConfirmedProblem(question: "3+4", finalAnswer: answer))
        }
        try store.submit(event(id,"6",false))
        try store.submit(event(id,"7",false), replacingPractice:true)
        #expect(store.attempts.count == 1 && store.attempts.first?.passed == true)
        let first = UUID()
        try store.submit(event(first,"6",true))
        try store.submit(event(first,"7",true), replacingPractice:true)
        try store.submit(event(UUID(),"7",true))
        #expect(store.attempts.count == 3)
        #expect(store.attempts.first { $0.id == first }?.answer == "6")
    }
    @Test func changedCropAndCorrectedTail() async throws {
        let image = try sample("B01_source_2")
        let stub = ReadingStub()
        let intake = IntakeSession(makeReview: { ReviewSession(image: $0.output, original: $0.source, service: stub, cloudReader: stub) })
        let size = CGSize(width: image.width, height: image.height)
        let source = IntakeSource.camera(UIImage(cgImage: image))
        let full = IntakeDraft(source: source, size: size, upright: image, settings: ImageSettings(), output: image)
        intake.complete(full, mock: false)
        let first = try #require(intake.review)
        intake.complete(full, mock: false)
        try await Task.sleep(for: .milliseconds(90))
        #expect(await stub.calls == 0)
        first.start(cloud: true)
        first.start(cloud: true)
        #expect(intake.review === first)
        try await Task.sleep(for: .milliseconds(10))
        #expect(await stub.calls == 1)
        var settings = ImageSettings()
        settings.corners[2].y = 0.9
        settings.corners[3].y = 0.9
        let crop = try #require(image.cropping(to: CGRect(x: 0, y: 0, width: size.width, height: floor(size.height * 0.9))))
        let changed = IntakeDraft(source: source, size: size, upright: image, settings: settings, output: crop)
        intake.complete(changed, mock: false)
        let second = try #require(intake.review)
        second.start()
        try await Task.sleep(for: .milliseconds(180))
        #expect(first.raw == nil && second.raw != nil)
        #expect(second.assignmentID == first.assignmentID && second.imageID != first.imageID)
        #expect(second.image === crop)
        let beforeResume = await stub.calls
        intake.resumeReview()
        try await Task.sleep(for:.milliseconds(90))
        #expect(await stub.calls == beforeResume)
        if case .choose = second.phase {} else { Issue.record("取消重裁后应能重新选择识别方式") }
        if case .camera(let original) = second.original { #expect(original.cgImage?.height == image.height) }
        else { Issue.record("原图来源丢失") }
        intake.complete(changed, mock: false)
        #expect(intake.review === second)
        let calls = await stub.calls
        #expect(calls == 2)
        var edited = ReviewText(try DraftCleaner.make(["（14）5（X-1）=3（2x-4）：","解：5x5526x-12","5x-6x=-12+5","-X= -7","メニ7"]))
        #expect(edited.steps.last?.source?.uncertainTail == true)
        edited.steps[0].text = "5x-5=6x-12"
        edited.steps[3].text = "x = 7"
        second.saveCorrection(edited)
        guard case .graded(let r) = second.edit.result else { Issue.record("校对未生效"); return }
        #expect(r.answer == .correct && r.process == .correct)
    }
}
#endif
