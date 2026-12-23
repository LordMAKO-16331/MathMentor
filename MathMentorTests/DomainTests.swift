import Testing
import Foundation
@testable import MathMentor

@MainActor struct DomainTests {
    private func check(_ q:String,_ a:String,_ steps:[String] = []) -> MathValidator.Report {
        MathValidator.validate(.init(question:q,steps:steps,finalAnswer:a))
    }
    @Test func realNumbers() {
        for (q,a) in [("√8+√2","3√2"),("√(9/16)","3/4"),("√2×√3","√6"),("√2×√2","2"),("√0.25","1/2"),("2|-1.5|+3^2","12"),("(a+b)(a-b)","a²-b²"),("因式分解：m²-9","(m+3)(m-3)"),("因式分解：a²+2ab+b²","(a+b)²"),("因式分解：6a+3b","3(2a+b)")] {
            #expect(check(q,a).answer == .correct, "\(q)")
        }
        #expect(check("因式分解：x²-4","x²-4").answer == .incomplete)
        #expect(check("√(-1)","0").answer == .needsReview)
        #expect(check("(-1)^n","1").answer == .unsupported)
        #expect(check("1^n","1").answer == .unsupported)
    }
    @Test func equations() {
        for (q,a) in [("a/2=3","a=6"),("x=x","无穷多解"),("a+1=a","无解"),("m²=4","m=±2"),("a²-2a+1=0","a=1"),("b²+1=0","无实根"),("y²=2","y=±√2"),("2a²-3a+1=0","a1=1/2,a2=1")] {
            #expect(check(q,a).answer == .correct, "\(q)")
        }
        #expect(check("m²=4","m=2").answer == .incorrect)
        #expect(check("m²=4","m=2,m=-2,m=0").answer == .incorrect)
        #expect(check("y²-5y+6=0","y=2或y=3",["(y-2)(y-3)=0"]).process == .correct)
        #expect(check("x²-4x+3=0","x=1,x=3",["(x-2)^2=1"]).process == .correct)
        #expect(check("x²-2x-1=0","x=(2±√8)/2").answer == .correct)
    }
    @Test func systems() {
        let q = "{a+b=5\na-b=1}"
        #expect(check(q,"a=3,b=2",["2a=6;a-b=1","a=3;b=2"]).process == .correct)
        #expect(check(q,"b=2;a=3",["a=b+1;b+1+b=5"]).answer == .correct)
        #expect(check(q,"a=3").answer != .correct)
        #expect(check(q,"a=3,b=3").answer == .incorrect)
        #expect(check("x+y=2;2x+2y=4","无穷多解").answer == .correct)
        #expect(check("x+y=2;2x+2y=5","无解").answer == .correct)
        #expect(check("-2y+4>0","y<2",["-2y>-4","y<2"]).process == .correct)
        #expect(check("-2y+4>0","y>2",["-2y>-4","y>2"]).firstError?.line == 3)
        #expect(check("2x>2;x≤5","1<x≤5").answer == .correct)
        #expect(check("x<1;x≥1","无解").answer == .correct)
    }

    @Test func proofAndDisplay() throws {
        let p = ConfirmedProblem(question:"已知 n 是整数，证明 n²+n 是偶数",steps:["设 n=2k","∵n²+n=n(n+1)","∴必有一个因数为偶数"],finalAnswer:"证毕")
        let outline = ProofOutline(p)
        #expect(outline.rows.contains { $0.role == "学生假设" })
        #expect(outline.rows.contains { $0.identity == true })
        #expect(outline.rows.last?.text == "证毕")
        #expect(MathValidator.validate(p).answer == .unsupported)
        let draft = try DraftCleaner.make([p.question]+p.steps)
        #expect(draft.steps.map(\.text) == p.steps)
        let rendered = FormulaText.display(#"因为 $\frac{1}{2}$，所以 \(\sqrt{9}=3\)，\[a^{2}+1\]"#)
        #expect(rendered.contains("√(9)") && rendered.contains("a²") && !rendered.contains("$") && !rendered.contains("\\"))
        #expect(FormulaText.display("(-1)^n") == "(-1)^n")
        #expect(check(#"\frac{1}{2}+\frac{1}{3}"#,"5/6").answer == .correct)
        #expect(check("a+b=5;a-b=1","a=3;b=2",["2a=6","a=3","b=2"]).process == .correct)
    }
    @Test func recovery() throws {
        let raw = #"{"stem":"\frac{1}{2}+\sqrt{9}","work":["∵ 1/2+3"],"finalAnswer":"7/2"}"#
        let value = try MathImageReader.parse(raw)
        #expect(value.doubts.first?.line == 1)
        #expect(value.question.contains(#"\frac"#))
        #expect(value.answer == "7/2")
        let system = try MathImageReader.parse(#"{"question":["x+y=3","x-y=1"],"steps":["2x=4"],"answer":["x=2","y=1"],"multiple":false,"doubts":[]}"#)
        let t = try Transcription(system,reply:.init(text:"fixture",diagnostics:nil),vision:nil)
        let edit = ReviewText(t.draft)
        guard case .graded(let r) = edit.result else { Issue.record("方程组被拦截"); return }
        #expect(r.answer == .correct && r.process == .correct)
    }

    @Test func boundariesAndTruncation() async throws {
        #expect(check("x>1或x<0","无解").answer == .unsupported)
        #expect(check("x>1","x>1或x<0").answer == .unsupported)
        #expect(check("2a+1=2a+1","a∈ℝ").answer == .correct)
        let client = BailianClient { _ in
            (Data(#"{"id":"fixture","choices":[{"finish_reason":"length","message":{"content":"partial"}}]}"#.utf8),200)
        }
        do {
            _ = try await client.complete(.init(model:.standard,workspace:"",key:""),messages:[.init(role:"user",content:"JSON")],limit:8,png:Data([1]))
            Issue.record("截断响应不得进入批改")
        } catch let failure as TranscriptFailure {
            #expect(failure.reason == .truncated && failure.reply.text == "partial")
            #expect(failure.reply.diagnostics?.finish == "length")
        }
    }
}
