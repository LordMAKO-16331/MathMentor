#if os(iOS)
import Foundation
import Vision
import CoreGraphics

nonisolated struct OCRLineEvidence: Sendable {
    let bounds: CGRect
    let alternatives: [String]
}

nonisolated struct Transcription: Sendable {
    let rawLines: [String]
    let draft: OCRDraft
    let evidence: [Int: OCRLineEvidence]

    var payload: MathTranscript?
    var response: BailianClient.Reply?
    var alternatives: [Int: [String]] = [:]

    init(_ value: MathTranscript, reply: BailianClient.Reply, vision: Transcription?) throws {
        guard !value.question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              value.steps.count <= 80, value.answer == nil || value.candidate == nil else { throw AIError.schema }
        var tail = value.answer ?? value.candidate
        var written = value.steps
        func compact(_ s:String) -> String { FormulaText.plain(s).filter { !$0.isWhitespace } }
        let duplicate = tail.map { t in written.last.map { compact($0) == compact(t) } ?? false } ?? false
        if duplicate { written.removeLast() }
        if tail == nil, MathDomain.classify(value.question) == .linear, let last = written.last, DraftCleaner.isEquationAnswer(last),
           MathValidator.variable(value.question) == MathValidator.variable(last), value.question.contains("=") {
            tail = written.removeLast()
        }
        if tail == nil, MathDomain.classify(value.question) == .expression,
           let last = written.last, compact(last).range(of:#"^=[+−-]?[0-9]+(?:\.[0-9]+)?(?:/[0-9]+)?$"#,options:.regularExpression) != nil {
            tail = written.removeLast()
        }
        let rows = [value.question] + written + [tail].compactMap { $0 }
        guard rows.allSatisfy({ $0.utf8.count <= 1024 }),
              value.doubts.allSatisfy({ (1...(rows.count + (duplicate ? 1 : 0))).contains($0.line) }) else { throw AIError.schema }
        rawLines = rows
        payload = value
        response = reply
        var bounds: [Int: OCRLineEvidence] = [:]
        var options: [Int: [String]] = [:]
        func line(_ index: Int) -> OCRLine {
            let n = index + 1
            var text = DraftCleaner.clean(FormulaText.plain(rows[index]), question: index == 0)
            if index > 0 && !rows[0].contains("=") {
                text = text.replacingOccurrences(of: #"^(?:原式)?=\s*"#, with: "", options: .regularExpression)
            }
            let doubt = value.doubts.first { $0.line == n || (duplicate && n == rows.count && $0.line == n+1) }
            var candidates = doubt?.candidates ?? []
            if let vision, vision.rawLines.count == rows.count {
                let other = DraftCleaner.clean(vision.rawLines[index], question: index == 0)
                let a = text.filter { !$0.isWhitespace }
                let b = other.filter { !$0.isWhitespace }
                // 仅在行数一致且内容相近时复用 Vision 位置。差异本身不触发强制校对。
                if !a.isEmpty && !b.isEmpty && abs(a.count-b.count) <= 2 &&
                    a.difference(from: b).count <= max(2, a.count / 2) {
                    bounds[n] = vision.evidence[n]
                    if a != b { candidates.append(other) }
                }
            }
            options[n] = candidates
            return OCRLine(number: n, text: text, warning: nil, uncertainTail: false,
                           cloudDoubt: doubt?.reason)
        }
        let q = line(0)
        let steps = written.indices.map { line($0+1) }
        let answer = tail.map { _ in line(rows.count-1) }
        draft = OCRDraft(question: q, steps: steps, answer: answer, candidate: tail != nil && value.answer == nil)
        evidence = bounds
        alternatives = options
    }

    init(rawLines: [String], lowConfidence: Set<Int> = [], evidence: [Int: OCRLineEvidence] = [:]) throws {
        self.rawLines = rawLines
        self.evidence = evidence
        self.draft = try DraftCleaner.make(rawLines, lowConfidence: lowConfidence)
    }
}

// 服务仅获得用户确认的像素，不接触原图、题库或标准答案。
nonisolated protocol RecognitionService: Sendable {
    func transcribe(_ image: CGImage) async throws -> Transcription
}

nonisolated enum RecognitionFailure: Error { case empty, timeout }

actor DeviceRecognition: RecognitionService {
    func transcribe(_ image: CGImage) async throws -> Transcription {
        try Task.checkCancellation()
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.customWords = ["求证","证明","证毕","因为","所以","任意","存在","假设","方程组","不等式组","无穷多解","反例"]
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        try VNImageRequestHandler(cgImage: image, orientation: .up).perform([request])
        try Task.checkCancellation()
        let observations = (request.results ?? []).sorted { $0.boundingBox.midY > $1.boundingBox.midY }
        var rows: [[VNRecognizedTextObservation]] = []
        for box in observations {
            if let first = rows.last?.first,
               abs(first.boundingBox.midY - box.boundingBox.midY) < min(first.boundingBox.height, box.boundingBox.height) * 0.5 {
                rows[rows.count - 1].append(box)
            } else {
                rows.append([box])
            }
        }
        var raw: [String] = []
        var uncertain: Set<Int> = []
        var evidence: [Int: OCRLineEvidence] = [:]
        for row in rows {
            let boxes = row.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
            let segments = boxes.map { $0.topCandidates(3) }
            let tokens = segments.compactMap(\.first)
            let line = tokens.map(\.string).joined(separator: " ").trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            raw.append(line)
            let region = boxes.reduce(CGRect.null) { $0.union($1.boundingBox) }
            var alternatives: [String] = []
            if tokens.count == segments.count {
                for index in segments.indices {
                    for candidate in segments[index].dropFirst() {
                        var parts = tokens.map(\.string)
                        parts[index] = candidate.string
                        let option = parts.joined(separator: " ")
                        if option != line && !alternatives.contains(option) { alternatives.append(option) }
                    }
                }
            }
            // 只排序有图像依据的候选，首选原文不变。
            let check = line.contains("=") || line.contains("二")
            let preferred = alternatives.filter { DraftCleaner.structuralWarning($0,checkEquality:check) == nil }
            alternatives = preferred + alternatives.filter { !preferred.contains($0) }
            evidence[raw.count] = OCRLineEvidence(bounds: region, alternatives: Array(alternatives.prefix(8)))
            if tokens.contains(where: { $0.confidence < 0.75 }) { uncertain.insert(raw.count) }
        }
        return try Transcription(rawLines: raw, lowConfidence: uncertain, evidence: evidence)
    }
}

#if DEBUG
actor MockRecognition: RecognitionService {
    private var first = true
    func transcribe(_ image: CGImage) async throws -> Transcription {
        try await Task.sleep(for: .seconds(1))
        if first { first = false; throw RecognitionFailure.empty }
        return try Transcription(rawLines: ["4(x+2)=20", "4x+2=20", "答：x=4.5"])
    }
}
#endif
#endif
