import Testing
import Foundation
@testable import MathMentor

@MainActor struct ExpansionTests {
    @Test func examples() throws {
        for (q,steps,a) in [
            ("7+3x=5(x+3)-6x",["7+3x=5x+15-6x","3x-5x+6x=15-7","4x=8"],"x=2"),
            ("3(4b+2a)+4(a-3b)",["12b+6a+4a-12b"],"10a"),
            ("-0.6a²b-2ab-3.4a²b+3ab+4a²b",["-4a²b+4a²b+ab"],"ab"),
            ("(3x)³·(-4x²y)",["27x^3*(-4x²y)"],"-108x⁵y"),
            ("-|-1/6|-(+2/3)-|-2/7|-|-5/7|",["-5/6-1"],"-11/6"),
            ("-1.35+(-0.63)+0.35+(-5.37)",["-1-6"],"-7"),
            ("-2^2+2⁻²",["-4+0.25"],"-15/4")
        ] {
            let r = MathValidator.validate(.init(question:q,steps:steps,finalAnswer:a))
            #expect(r.answer == .correct && r.process == .correct, "\(q)")
        }
        for ch in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ" {
            let q = "2\(ch)+1=9"
            #expect(MathValidator.validate(.init(question:q, finalAnswer:"\(ch)=4")).answer == .correct)
        }
        let variableProblem = try #require(Skill.equation.example(8,matching:"2y+1=9"))
        #expect(variableProblem.finalAnswer == "y=8")
        #expect(MathValidator.validate(.init(question:"2|-3|+(-2)^3",finalAnswer:"-2")).answer == .correct)
        #expect(MathValidator.validate(.init(question:"(a+b)^2",steps:["a²+ab+ab+b²"],finalAnswer:"a²+2ab+b²")).process == .correct)
        #expect(MathValidator.validate(.init(question:"(a+b)^2",steps:["a²+b²"],finalAnswer:"a²+2ab+b²")).firstError?.line == 2)
        #expect(MathValidator.validate(.init(question:"3y=9",finalAnswer:"x=3")).answer == .needsReview)
        #expect(MathValidator.validate(.init(question:"5+6",finalAnswer:"3+8")).answer == .incomplete)
        #expect(MathValidator.validate(.init(question:"-2³÷(9/4)×(-2/3)²+(-0.8)-5×(-1/2²)",steps:["-8×4/9×4/9-4/5+5×1/4","-128/81-4/5+5/4"])).answer == .incomplete)
        let draft = try DraftCleaner.make(["2y+1=9","2y=8","y=4"])
        #expect(draft.answer?.text == "y=4")
        #expect(MathValidator.validate(.init(question:"2a+a",finalAnswer:"a+2a")).answer == .incomplete)
        #expect(MathValidator.validate(.init(question:"2a+a",finalAnswer:"4a")).answer == .incorrect)
        for q in ["2^100","a^-1","0^0","(a+b+c+d)^24","2/0","2^2.5"] {
            #expect([MathValidator.Verdict.unsupported,.needsReview].contains(MathValidator.validate(.init(question:q)).answer))
        }
    }

    @Test func envelopes() throws {
        let body = #"{"question":"2y=8","steps":[],"answer":"y=5","kind":"方程","structure":"一次","noise":[],"multiple":false,"doubts":[]}"#
        for text in [body, "```json\n"+body+"\n```", "{\"data\":"+body+"}", String(decoding:try JSONEncoder().encode(body),as:UTF8.self)] {
            #expect(try MathImageReader.parse(text).answer == "y=5")
        }
        let minimal = try MathImageReader.parse(#"{"question":"4y=9","steps":"4y=9\ny=9/4","multiple":false,"doubts":[]}"#)
        #expect(minimal.steps == ["4y=9","y=9/4"] && minimal.answer == nil)
        #expect(throws: AIError.wrapper) { try MathImageReader.parse(body + body) }
        #expect(throws: AIError.wrapper) { try MathImageReader.parse("bad") }
        #expect(throws: AIError.schema) { try MathImageReader.parse("{}") }
        #expect(throws: AIError.noMath) { try MathImageReader.parse(body.replacingOccurrences(of:"2y=8",with:"")) }
    }
}
