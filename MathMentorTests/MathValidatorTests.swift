import Testing
@testable import MathMentor

struct MathValidatorTests {
    private func grade(_ question: String, _ steps: [String] = [], _ answer: String? = nil) -> MathValidator.Report {
        MathValidator.validate(ConfirmedProblem(question: question, steps: steps, finalAnswer: answer))
    }

    @Test func validExpressions() {
        for (question, step, answer) in [
            ("(−3) + 5 − 7", "2-7", "-5"),
            ("3x+5x−2", "(3+5)x-2", "8x-2"),
            ("3(x−2)+5", "3x-6+5", "3x-1"),
            ("2(x+3)−4x", "2x+6-4x", "6-2x"),
            ("(−3)·(−2)÷4", "6/4", "3/2")
        ] {
            let result = grade(question, [step], answer)
            #expect(result.answer == .correct)
            #expect(result.process == .correct)
            #expect(result.firstError == nil)
        }
    }

    @Test func signError() {
        let result = grade("(-3)×(-2)", ["-6"], "-6")
        #expect(result.firstError?.line == 2)
        #expect(result.firstError?.cause == .ET02)
        #expect(result.answer == .incorrect)
        let direct = grade("(-7)*(-5)", [], "-35")
        #expect(direct.firstError?.cause == .ET02)
        #expect(direct.process == .insufficientEvidence)
    }

    @Test func missedDistribution() {
        for (question, step, answer) in [
            ("3(x-2)=12", "3x-2=12", "x=14/3"),
            ("5(x+4)=30", "5x+4=30", "x=26/5")
        ] {
            let report = grade(question, [step], answer)
            #expect(report.firstError?.line == 2)
            #expect(report.firstError?.cause == .ET03)
            #expect(report.answer == .incorrect)
            #expect(report.transitions.last?.verdict == .correct)
            #expect(report.transitions.last?.followsError == true)
        }
    }

    @Test func alternatePath() {
        let result = grade("2(x+3)=14", ["x+3=7"], "x=4")
        #expect(result.answer == .correct)
        #expect(result.process == .correct)
        #expect(grade("3x+2=14", ["14=2+3x", "-3x=-12"], "4").process == .correct)
    }

    @Test func recoveredAnswer() {
        let result = grade("2(x+3)=14", ["2x+3=14", "2x=8"], "x=4")
        #expect(result.answer == .correct)
        #expect(result.process == .incorrect)
        #expect(result.firstError?.line == 2)
        #expect(result.transitions.map(\.verdict) == [.incorrect, .incorrect, .correct])
        #expect(result.transitions.map(\.followsError) == [false, true, true])
        let late = grade("4(x-1)=20", ["x-1=5", "x=8"], "x=6")
        #expect(late.firstError?.line == 3)
        #expect(late.firstError?.cause == .ET99)
    }

    @Test func evidenceAndCompletion() {
        let direct = grade("3x+2=14", [], "x=4")
        #expect(direct.answer == .correct)
        #expect(direct.process == .insufficientEvidence)
        #expect(grade("3x+2=14", ["3x=12", "x=4"]).answer == .incomplete)
        #expect(grade("4+5", [], "  ").answer == .incomplete)
        #expect(grade("3x=14", [], "x=28/6").answer == .correct)
        #expect(grade("3x=-2", [], "-4/6").answer == .correct)
        #expect(grade("1/3+1/6", [], "2/4").answer == .correct)
        #expect(grade("3x=12", [], "3x=12").answer == .needsReview)
    }

    @Test func boundaries() {
        #expect(grade("(x-1)/2=3", ["x-1=6"], "x=7").answer == .correct)
        for text in ["x³=4", "x*x*x=9", "小明有三本书", "1+2\n2+3", "x=1;x=2"] {
            #expect(grade(text).answer == .unsupported)
        }
        for text in ["", " ", "1÷0", "x/0=3", "1@2", "3 4", "1/2x", "(", "1+",
                     "9223372036854775807+1", "4000000000*4000000000", String(repeating: "(", count: 600)] {
            #expect(grade(text).answer == .needsReview)
        }
        #expect(grade("1+1", [], "2/0").answer == .needsReview)
        let gap = grade("3x=12", ["?", "x=4"], "4")
        #expect(gap.answer == .correct)
        #expect(gap.process == .needsReview)
        #expect(gap.firstError == nil)
        #expect(gap.transitions.map(\.verdict) == [.needsReview, .needsReview, .correct])
    }
}
