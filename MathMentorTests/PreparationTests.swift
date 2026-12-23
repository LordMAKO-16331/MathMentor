#if os(iOS)
import Testing
import Foundation
@testable import MathMentor

@MainActor struct PreparationTests {
    @Test func fixedData() {
        let p = ConfirmedProblem(question: "3(x+4)=19", steps: ["3x+4=19","3x=15"], finalAnswer:"x=5")
        let v = LearningVersion(ConfirmedVersion(number: 1, problem: p, isMock: false), MathValidator.validate(p))
        let now = Date()
        var rows: [Homework] = []
        for n in 0..<400 {
            var row = Homework(id: UUID(),created: now.addingTimeInterval(-Double(n*600)),updated:now,raw:[],current:v,archive:.automatic)
            row.knowledgeIDs = [Skill.expand.id]
            rows.append(row)
        }
        let events = (0..<1200).map { i in
            PracticeEvent(id: UUID(), skill: Skill.allCases[i%6],source:nil,retest:i%3 == 0,input:p)
        }
        let end = Date()
        for family in [false,true] {
            let cache = DashboardCache()
            var times = [Double]()
            var checksum = 0
            for _ in 0..<21 {
                let start = ProcessInfo.processInfo.systemUptime
                let s = cache.snapshot(days: family ? 7 : 0, now:end, rows:rows, events:events.sorted { $0.date > $1.date })
                var result = s.complete + s.right + s.wrong + s.outstanding
                result += s.review + s.blank + s.unsupported + s.groups.count + s.recommended.count
                if family { result += s.corrected + s.tests }
                else { for counts in s.skills.values { result += counts.practice + counts.tests } }
                checksum += result
                times.append((ProcessInfo.processInfo.systemUptime - start)*1000)
            }
            print("PREP family=\(family) first_ms=\(times[0]) warm_median_ms=\(times.dropFirst().sorted()[10]) checksum=\(checksum)")
            #expect(checksum > 0)
        }
    }
}
#endif
