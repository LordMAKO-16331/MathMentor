import Testing
import UIKit
@testable import MathMentor

private final class StabilityBundle {}
@MainActor struct StabilityTests {
    @Test func largeUpload() throws {
        let url = try #require(Bundle(for:StabilityBundle.self).url(forResource:"B01_source_2",withExtension:"jpg"))
        let original = try #require(UIImage(contentsOfFile:url.path)?.cgImage)
        let canvas = try #require(CGContext(data:nil,width:4200,height:4200,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue))
        canvas.draw(original,in:CGRect(x:0,y:0,width:2100,height:2100),byTiling:true)
        // 七张匿名开发图作为内容，叠加确定性的微弱亮度噪声模拟相机颗粒。
        for (i,name) in ["B01_source_2.jpg","B02_student_error.png","B03_no_answer.png","B04_source_1.jpg","B05_source_3.jpg","B06_source_4.jpg","B07_source_5.jpg"].enumerated() {
            let path = try #require(Bundle(for:StabilityBundle.self).path(forResource:name,ofType:nil))
            let photo = try #require(UIImage(contentsOfFile:path)?.cgImage)
            canvas.draw(photo,in:CGRect(x:(i%3)*1400,y:(i/3)*1400,width:1400,height:1400))
        }
        let bytes = try #require(canvas.data).assumingMemoryBound(to:UInt8.self)
        var state:UInt32 = 57
        for index in 0..<(4200*4200) {
            state = state &* 1664525 &+ 1013904223
            let noise = UInt8(state >> 29)
            for offset in 0..<3 {
                let i = 4*index+offset
                if bytes[i] >= noise { bytes[i] -= noise }
            }
        }
        let frame = try #require(canvas.makeImage())
        let before = try MathImageReader.png(frame)
        let after = try MathImageReader.upload(frame)
        print("B01-B07 upload",before.count,after.count)
        #expect(before.count > 7_000_000)
        #expect(after.count <= 7_000_000)
        #expect(UIImage(data:after)?.cgImage?.width == 4200)
        #expect(after.starts(with:[255,216]))
    }
    @Test func exact() {
        for (q,a) in [("325 + |√799−108| − 328⁰ + 444 − 2⁻¹","875.5−√799"),("|3-√10|","√10-3"),("2^(-2)+3⁰","5/4"),("|√8-3|","3-2√2")] {
            #expect(MathValidator.validate(.init(question:q,finalAnswer:a)).answer == .correct)
        }
        for q in ["0⁰","0⁻¹","√(-3)"] { #expect(MathValidator.validate(.init(question:q,finalAnswer:"0")).answer != .correct) }
        let r = MathValidator.validate(.init(question:"5 + (−0.3 × |−0.7|)",steps:["=5+0.21"],finalAnswer:"5.21"))
        #expect(r.firstError?.cause == .ET02)
        #expect(r.transitions.last?.validFromStart == false)
        #expect(r.transitions.last?.verdict == .correct)
        let fixed = MathValidator.validate(.init(question:"5-2",steps:["4"],finalAnswer:"3"))
        #expect(fixed.answer == .correct && fixed.process == .incorrect)
        #expect(fixed.transitions.last?.validFromStart == true)
    }
    @Test func chat() async throws {
        let c = LiveTutorTests()
        let client = BailianClient { request in
            #expect(!String(decoding:request.httpBody ?? Data(),as:UTF8.self).contains("image_url"))
            return (Data(#"{"choices":[{"finish_reason":"length","message":{"content":"先把系数"}}]}"#.utf8),200)
        }
        var history:[TutorTurn] = []
        for action in [TutorAction.hint,.question("我应该怎么讲？"),.question("还有其他方法吗？"),.solution] {
            let messages = try TutorMessages.make(action,context:c.context(c.b02),history:history)
            if !history.isEmpty { #expect(messages[messages.count-2].content == "先把系数") }
            #expect(messages[1].content.contains(c.b02.question))
            let reply = try await client.complete(.init(model:.standard,workspace:"",key:""),messages:messages,limit:2200)
            #expect(reply.diagnostics?.finish == "length")
            history.append(.init(action:action,reply:reply.text))
        }
    }
    @Test func duplicate() throws {
        let raw = #"{"question":"2x=8","steps":["2x=8","x = 4"],"answer":"x=4","kind":"方程","structure":"等式","noise":[],"multiple":false,"doubts":[]}"#
        let t = try Transcription(MathImageReader.parse(raw),reply:.init(text:raw,diagnostics:nil),vision:nil)
        #expect(t.draft.steps.count == 1)
        #expect(t.payload?.steps.count == 2)
    }
}

extension StabilityTests {
    @Test func catalog() {
        for skill in Skill.allCases {
            for index in PracticeItem.templates(skill,3).indices {
                let failed = (3...40).filter { PracticeItem.validated(skill,$0,index,0) == nil }
                if !failed.isEmpty { print("REJECT",skill.id,index,failed.count,failed.first ?? 0) }
                #expect(failed.isEmpty)
            }
        }
    }
    @Test func rotation() throws {
        for skill in Skill.allCases {
            for level in 0...2 {
                var events:[PracticeEvent] = []
                for _ in 0..<5 {
                    let item = try #require(PracticeItem.pick(skill,level:level,retest:false,original:nil,events:events))
                    var e = PracticeEvent(id:UUID(),skill:skill,source:nil,retest:false,input:item.problem)
                    e.structureID = item.structure
                    events.insert(e,at:0)
                }
                #expect(Set(events.map(\.question)).count == 5)
                #expect(Set(events.compactMap(\.structureID)).count >= 3)
                let test = try #require(PracticeItem.pick(skill,level:level,retest:true,original:events[0].question,events:events))
                #expect(!events.contains { $0.question == test.problem.question })
            }
        }
    }
}

extension StabilityTests {
    @Test func savedTraining() throws {
        let root = URL.temporaryDirectory.appending(path:UUID().uuidString)
        let store = LearningStore(root:root)
        defer { store.clear() }
        for retest in [false,true,true] {
            let p = try #require(PracticeItem.pick(.quadratic,level:2,retest:retest,original:nil,events:store.attempts))
            var e = PracticeEvent(id:UUID(),skill:.quadratic,source:nil,retest:retest,input:p.problem)
            e.structureID = p.structure
            e.problemID = p.id
            e.difficulty = PracticeItem.levels[p.level]
            try store.submit(e)
            try store.updateLibrary(.exercise(e))
        }
        let copy = LearningStore(root:root)
        #expect(copy.dashboard(days:0).tests == 2)
        #expect(copy.library.items.count == 3)
        #expect(Set(copy.attempts.compactMap(\.problemID)).count == 3)
        #expect(Set(copy.attempts.compactMap(\.structureID)).count == 3)
    }

    @Test func readableAnswers() throws {
        #expect(MathValidator.displayAnswer("5+(-0.3×|-0.7|)") == "4.79")
        let q = "325+|√799−108|−328⁰+444−2⁻¹"
        let a = try #require(MathValidator.displayAnswer(q))
        #expect(a.contains("√799"))
        let raw = #"{"question":"2+2","steps":["=2+2","=5"],"answer":null,"kind":"计算","structure":"加法","noise":[],"multiple":false,"doubts":[]}"#
        let t = try Transcription(MathImageReader.parse(raw),reply:.init(text:raw,diagnostics:nil),vision:nil)
        #expect(t.draft.answer?.text == "5")
        #expect(t.draft.steps.count == 1)
    }

    @Test func multiTurnSession() async throws {
        let id = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName:id))
        let client = BailianClient { request in
            let body = try JSONDecoder().decode(BailianClient.Request.self,from:request.httpBody ?? Data())
            let latest = body.messages.last?.content ?? ""
            #expect(body.max_tokens == (latest.contains("完整解析") ? 3200 : 2200))
            if latest.contains("继续") { #expect(body.messages.dropLast().last?.content.contains("未完") == true) }
            let finish = latest.contains("生活例子") ? "length" : "stop"
            return (Data("{\"choices\":[{\"finish_reason\":\"\(finish)\",\"message\":{\"content\":\"观察等式两边\"}}]}".utf8),200)
        }
        let connection = AIConnection(client:client,defaults:defaults,account:id)
        defer { try? connection.delete(); defaults.removePersistentDomain(forName:id) }
        try connection.save(key:UUID().uuidString,workspace:"",model:.standard)
        connection.authorizeText()
        let f = LiveTutorTests()
        let session = TutorSession(context:f.context(f.b01),arguments:[],connection:connection)
        await session.send(.hint)
        await session.send(.question("怎样用生活例子讲解？"))
        #expect(session.turns.last?.reply.contains("未完") == true)
        await session.send(.question("请继续"))
        await session.send(.question("还有其他方法吗？"))
        await session.send(.solution)
        #expect(session.turns.count == 5)
        #expect(session.turns.last?.reply == "观察等式两边")
    }
}
