#if os(iOS)
import Testing
import CoreGraphics
@testable import MathMentor

@MainActor
struct OCRDraftTests {
    private func assess(_ text: ReviewText) -> MathValidator.Report? {
        guard text.canConfirm else { return nil }
        return MathValidator.validate(ConfirmedProblem(question: text.question,
            steps: text.steps.map(\.text), finalAnswer: text.answer.isEmpty ? nil : text.answer))
    }

    @Test func preservesRawAndMath() throws {
        let lines = ["第 2 页", "17、（−３）×（x＋2）＝−6。", "解：−3x−6＝−6，", "x＝0。"]
        let transcription = try Transcription(rawLines: lines)
        #expect(transcription.rawLines == lines)
        #expect(transcription.draft.question.text == "(-3)*(x+2)=-6")
        #expect(transcription.draft.steps.map(\.text) == ["-3x-6=-6"])
        #expect(transcription.draft.answer?.text == "x=0")
        #expect(transcription.draft.candidate)
        #expect(DraftCleaner.clean("2.5x=5", question: true) == "2.5x=5")
        #expect(DraftCleaner.clean("(2)(x-1)=6", question: true) == "(2)(x-1)=6")
    }

    @Test func authenticErrorSurvives() throws {
        let input = try Transcription(rawLines: ["8.   3(x + 4) = 19", "解：3x + 4 = 19", "3x = 15", "x = 5。"])
        let edit = ReviewText(input.draft)
        #expect(edit.answer == "x = 5")
        let report = try #require(assess(edit))
        #expect(report.firstError?.line == 2)
        #expect(report.firstError?.cause == .ET03)
        #expect(report.answer == .incorrect)
        #expect(report.process == .incorrect)
    }

    @Test func noInventedAnswer() throws {
        let input = try Transcription(rawLines: ["12.   5(x − 2) = 20", "解：5x − 10 = 20", "5x = 30。"])
        let edit = ReviewText(input.draft)
        #expect(edit.answer.isEmpty)
        #expect(edit.steps.count == 2)
        let report = try #require(assess(edit))
        #expect(report.answer == .incomplete)
        #expect(report.process == .correct)
    }

    @Test func lostCharactersNeedReview() throws {
        let input = try Transcription(rawLines: ["23. 4x+2=18", "解：4x 16", "x=O"])
        var edit = ReviewText(input.draft)
        #expect(edit.flagged.map(\.number) == [2,3])
        #expect(edit.flagged.last?.uncertainTail == true)
        #expect(!edit.canConfirm)
        edit.steps[0].text = "4x=16"
        edit.verify(input.draft.steps[0])
        edit.steps[1].text = "x=4"
        edit.useLastStep()
        let report = try #require(assess(edit))
        #expect(report.answer == .correct)
        #expect(report.process == .correct)
        #expect(input.rawLines.last == "x=O")
        #expect(input.draft.steps.first?.text == "4x 16")
        edit.steps[0].text = "4x="
        #expect(!edit.canConfirm)
    }

    @Test func ambiguousTailAndConfidence() throws {
        for tail in ["x＝", "x 6", "x=I", "x≈6", "=6", "6"] {
            let draft = try DraftCleaner.make(["2x=12", tail])
            #expect(draft.answer == nil)
            #expect(draft.steps.last?.uncertainTail == true)
            #expect(!ReviewText(draft).canConfirm)
        }
        let draft = try DraftCleaner.make(["3x=2", "x=2/3"], lowConfidence: [2])
        #expect(draft.answer?.lowConfidence == true)
        #expect(ReviewText(draft).canConfirm)
    }

    @Test func otherProblemsAndFractions() throws {
        let fraction = try DraftCleaner.make(["第9题：7x=-3", "x=−3／7"])
        #expect(fraction.answer?.text == "x=-3/7")
        let expression = try DraftCleaner.make(["3x+2x", "x=5"])
        #expect(expression.answer == nil)
        let labelled = try DraftCleaner.make(["6x=12", "答：x=2。"])
        #expect(labelled.answer?.text == "x=2")
        #expect(!labelled.candidate)
    }
    @Test func revisionInvalidatesPreviousGrade() throws {
        let context = try #require(CGContext(data: nil, width: 2, height: 2, bitsPerComponent: 8,
                                            bytesPerRow: 8, space: CGColorSpaceCreateDeviceRGB(),
                                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let session = ReviewSession(image: try #require(context.makeImage()))
        let transcription = try Transcription(rawLines: ["7x=21", "x=8"])
        session.edit = ReviewText(transcription.draft)
        session.confirm()
        let first = try #require(session.confirmed)
        let old = MathValidator.validate(first.problem)
        session.accept(old, for: first.id)
        #expect(session.grading?.answer == .incorrect)
        session.edit.answer = "x=3"
        #expect(session.confirmed == nil)
        #expect(session.grading == nil)
        session.confirm()
        let second = try #require(session.confirmed)
        #expect(second.number == first.number+1)
        session.accept(old, for: first.id)
        #expect(session.grading == nil)
        session.accept(MathValidator.validate(second.problem), for: second.id)
        #expect(session.grading?.answer == .correct)
        #expect(transcription.rawLines.last == "x=8")
    }
}
#endif
