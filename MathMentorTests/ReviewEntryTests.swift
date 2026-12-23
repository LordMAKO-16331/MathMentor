#if os(iOS)
import Testing
@testable import MathMentor

@MainActor
struct ReviewEntryTests {
    @Test func unsupportedBeforeWarnings() throws {
        for question in ["a³=2", "x+y=1", "x*x*x=4"] {
            let edit = ReviewText(try DraftCleaner.make([question, "解：原式=?"], lowConfidence: [1, 2]))
            #expect(edit.nextAction == .unsupported)
            #expect(!edit.canConfirm)
        }
    }

    @Test func readyAndCorrectable() throws {
        let rows = ["5(x-1)=3(2x-4)", "解：5x-5=6x-12", "5x-6x=-12+5", "-x=-7", "x=7"]
        let ready = ReviewText(try DraftCleaner.make(rows))
        #expect(ready.nextAction == .grade)
        var edit = ReviewText(try DraftCleaner.make([rows[0], "5x-56x-12", rows[4]]))
        let source = try #require(edit.flagged.first)
        #expect(edit.issue?.contains("等号") == true)
        #expect(!edit.canConfirm)
        edit.steps[0].text = ready.steps[0].text
        edit.verify(source)
        #expect(edit.nextAction == .grade)
        #expect(edit.answer == "x=7")
        #expect(edit.question == ready.question)
        edit.answer = ""
        #expect(edit.nextAction == .grade)
        edit.question = ""
        #expect(!edit.canConfirm)
    }
    @Test func archivedB01ShowsPartialThenCompleteGrade() throws {
        let raw = ["（14）5（X-1）=3（2x-4）：", "解：5x5526x-1", "5x-6x=-12+5", "-X= -7", "メ=7"]
        let transcription = try Transcription(rawLines: raw, lowConfidence: Set(1...5))
        var edit = ReviewText(transcription.draft)
        #expect(edit.question == "5(x-1)=3(2x-4)")
        #expect(edit.flagged.map(\.number) == [2, 5])
        guard case .graded(let rawResult) = edit.result else { Issue.record("应返回部分批改"); return }
        #expect(rawResult.answer == .needsReview)
        #expect(rawResult.firstError == nil)

        edit.steps[3].text = "x=7"
        edit.resolveCorrectedTail()
        guard case .graded(let partial) = edit.result else { Issue.record("应返回答案判定"); return }
        #expect(partial.answer == .correct)
        #expect(partial.process == .needsReview)
        #expect(partial.transitions.first?.verdict == .needsReview)
        #expect(partial.firstError == nil)

        edit.steps[0].text = "5x-5=6x-12"
        guard case .graded(let report) = edit.result else { Issue.record("应返回完整批改"); return }
        #expect(report.answer == .correct && report.process == .correct)
        #expect(transcription.rawLines == raw)
    }

    @Test func ambiguousSymbolsAndRealNegativeError() throws {
        for line in ["-x=ー7", "-x二-7"] {
            let edit = ReviewText(try DraftCleaner.make(["-x=-7", line, "x=7"]))
            guard case .graded(let report) = edit.result else { Issue.record("应返回部分批改"); continue }
            #expect(edit.steps.first?.text == line)
            #expect(report.answer == .correct)
            #expect(report.firstError == nil)
        }
        let real = ReviewText(try DraftCleaner.make(["-x=-7", "-x=7", "x=-7"]))
        guard case .graded(let report) = real.result else { Issue.record("原错必须保留"); return }
        #expect(report.firstError?.line == 2)
        #expect(DraftCleaner.clean("(2) (x+1)=6", question: true) == "(2) (x+1)=6")
        #expect(DraftCleaner.clean("2.5x=5", question: true) == "2.5x=5")
    }
}
#endif
