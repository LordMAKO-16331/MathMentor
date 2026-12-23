#if os(iOS)
import UIKit
import Observation

enum LearningVerdict: String, Codable {
    case correct = "正确", incorrect = "错误", incomplete = "未完成"
    case insufficient = "证据不足", review = "待复核", unsupported = "超范围"
    init(_ v: MathValidator.Verdict) {
        switch v {
        case .correct: self = .correct
        case .incorrect: self = .incorrect
        case .incomplete: self = .incomplete
        case .insufficientEvidence: self = .insufficient
        case .needsReview: self = .review
        case .unsupported: self = .unsupported
        }
    }
}

struct LearningVersion: Codable {
    struct Dialogue: Codable, Identifiable {
        var mode: GuidanceMode?
        let id: UUID
        let question, reply: String
        init(_ turn: TutorTurn) {
            id = turn.id
            mode = turn.mode
            reply = turn.reply
            switch turn.action {
            case .hint: question = "引导提示"
            case .solution: question = "完整解析"
            case .question(let text): question = text
            }
        }
    }
    let id: UUID
    let number: Int
    let question: String
    let steps: [String]
    let answer: String?
    let answerResult, process: LearningVerdict
    let firstLine: Int?
    let cause: String?
    // 取消只约束本次确认稿，换版时与旧判定一起进入 previous。
    var archiveDismissed: Bool?
    var correctedAtRevision: Bool?
    var originalValidity: [Int:Bool]?
    let lines: [Int: LearningVerdict]
    var dialogue: [Dialogue] = []
    var imageID: UUID?
    var transcription: [String]?
    var provisional = false
    var reliableError: Bool {
        !provisional && (answerResult == .incorrect || process == .incorrect || lines.values.contains(.incorrect))
    }
    // 仅补回旧规则原本不可能自动收录的记录，尊重旧版用户主动取消的归档。
    var excludedByLegacyRule: Bool {
        let values = [answerResult, process] + Array(lines.values)
        return values.contains(.review) || values.contains(.unsupported) || values.contains(.insufficient)
    }
    init(_ version: ConfirmedVersion, _ report: MathValidator.Report) {
        id = version.id
        number = version.number
        question = version.problem.question
        steps = version.problem.steps
        answer = version.problem.finalAnswer
        answerResult = LearningVerdict(report.answer)
        process = LearningVerdict(report.process)
        firstLine = report.firstError?.line
        cause = report.firstError?.cause?.rawValue
        originalValidity = [:]
        for transition in report.transitions { originalValidity?[transition.line] = transition.validFromStart }
        lines = Dictionary(report.transitions.map { ($0.line, LearningVerdict($0.verdict)) }, uniquingKeysWith: { _, last in last })
    }
}

struct Homework: Codable, Identifiable {
    enum Archive: String, Codable { case none, automatic, manual }
    let id: UUID
    let created: Date
    var updated: Date
    var raw: [String]
    var current: LearningVersion
    var previous: [LearningVersion] = []
    var archive: Archive
    var events: [PracticeEvent]?
    var inMistakeBook: Bool {
        archive == .automatic && current.archiveDismissed != true && current.reliableError
    }
    mutating func reconcileArchive() {
        if current.archiveDismissed == true {
            archive = .none
        } else if archiveRule == nil {
            bookmarked = bookmarked == true || archive == .manual
            if current.reliableError && (current.excludedByLegacyRule || archive == .manual) {
                archive = .automatic
            }
        } else if archive == .none && current.reliableError && current.archiveDismissed == nil {
            // 已迁移的旧版可靠错题中，保留原本的未归档选择。
            current.archiveDismissed = true
        }
    }
    var archiveRule: Int?
    var bookmarked: Bool?
    var personalTopics: Set<String>?
    var corrected = false
    var knowledgeIDs: [String] = []
    var typeID: String?
    var retestIDs: [UUID] = []
    enum Photo: String, CaseIterable { case original, input, thumbnail }
}

@MainActor @Observable
final class LearningStore {
    static let shared: LearningStore = {
        #if DEBUG
        if CommandLine.arguments.contains("-IsolatedHistory") || NSClassFromString("XCTestCase") != nil {
            let env = ProcessInfo.processInfo.environment
            let run = UUID(uuidString: env["HistoryTestRun"] ?? "") ?? UUID()
            let isolated = LearningStore(root: URL.temporaryDirectory.appending(path: run.uuidString))
            if let encoded = env["HistoryTestPhoto"], let data = Data(base64Encoded: encoded),
               let image = UIImage(data: data)?.cgImage, let question = env["HistoryTestQuestion"],
               let steps = env["HistoryTestSteps"], let answer = env["HistoryTestAnswer"] {
                let problem = ConfirmedProblem(question: question, steps: steps.components(separatedBy: "|"), finalAnswer: answer)
                let version = ConfirmedVersion(number: 1, problem: problem, isMock: false)
                isolated.save(run, version: version, report: MathValidator.validate(problem),
                              raw: [], original: .album(data), input: image)
            }
            return isolated
        }
        #endif
        return LearningStore(root: URL.applicationSupportDirectory.appending(path: "Learning-v1"))
    }()
    let root: URL
    private(set) var profile = StudentProfile()
    func saveProfile(_ value: StudentProfile) throws {
        var directory = root
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try directory.setResourceValues(attributes)
        try JSONEncoder().encode(value).write(to: directory.appending(path: "profile.json"),
                                              options: [.atomic, .completeFileProtection])
        profile = value
    }
    @ObservationIgnored let dashboardCache = DashboardCache()
    @ObservationIgnored private var evidenceCache: (Int,[String:Evidence])?
    func conceptIndex() -> [String:Evidence] {
        if let cached = evidenceCache, cached.0 == dataRevision { return cached.1 }
        let index = Evidence.index(self)
        evidenceCache = (dataRevision,index)
        return index
    }
    private(set) var dataRevision = 0
    @ObservationIgnored private var sortedAttempts: [PracticeEvent]?
    private func dataChanged() {
        dataRevision &+= 1
        sortedAttempts = nil
        dashboardCache.reset()
    }
    private(set) var records: [Homework] = [] { didSet { dataChanged() } }
    private(set) var standalone: [PracticeEvent] = [] { didSet { dataChanged() } }
    var attempts: [PracticeEvent] {
        _ = dataRevision
        if let sortedAttempts { return sortedAttempts }
        let sorted = (standalone + records.flatMap { row in
            (row.events ?? []).filter { $0.versionID == row.current.id }
        }).sorted { $0.date > $1.date }
        sortedAttempts = sorted
        return sorted
    }
    func submit(_ event: PracticeEvent, replacingPractice: Bool = false) throws {
        func revised(_ existing: [PracticeEvent]) -> [PracticeEvent] {
            guard let i = existing.firstIndex(where: { $0.id == event.id }) else { return existing + [event] }
            guard replacingPractice, !event.retest, !existing[i].retest, existing[i].question == event.question,
                  event.versionID == existing[i].versionID else { return existing }
            var result = existing
            result[i] = event
            return result
        }
        if let id = event.sourceID {
            guard var row = record(id), row.current.id == event.versionID, pending[id] == nil,
                  row.skills.contains(event.skill) else { throw CocoaError(.fileWriteUnknown) }
            row.events = revised(row.events ?? [])
            row.indexSkills()
            try JSONEncoder().encode(row).write(to: folder(id).appending(path: "record.json"), options: [.atomic, .completeFileProtection])
            if let index = records.firstIndex(where: { $0.id == id }) { records[index] = row }
        } else {
            guard !practiceUnreadable else { throw CocoaError(.fileReadCorruptFile) }

            var directory = root
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
            var attributes = URLResourceValues()
            attributes.isExcludedFromBackup = true
            try directory.setResourceValues(attributes)
            let updated = revised(standalone)
            try JSONEncoder().encode(updated).write(to: root.appending(path: "practice.json"), options: [.atomic, .completeFileProtection])
            standalone = updated
        }
    }
    var archived: [Homework] { records.filter(\.inMistakeBook) }
    private(set) var library = LibraryFile()
    private var libraryUnreadable = false
    private var libraryURL:URL { root.appending(path:"library.json") }
    func updateLibrary(_ item:LibraryItem, remove:Bool = false) throws {
        guard !libraryUnreadable, (1...3).contains(item.stars) else { throw CocoaError(.fileWriteUnknown) }
        var copy = library
        if let id = item.workID {
            guard record(id) != nil else { throw CocoaError(.fileNoSuchFile) }
            if item.kind == .work { copy.imported.insert(id) }
        }
        copy.items[item.key] = remove ? nil : item
        try persist(copy)
    }
    private func persist(_ copy:LibraryFile) throws {
        var dir = root
        try fm.createDirectory(at:dir,withIntermediateDirectories:true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try dir.setResourceValues(values)
        try JSONEncoder().encode(copy).write(to:libraryURL,options:[.atomic,.completeFileProtection])
        library = copy
    }
    var warning: String?
    private var practiceUnreadable = false
    private let fm = FileManager.default
    private var pending: [UUID: Homework] = [:]
    private var sources: [UUID: (IntakeSource, CGImage)] = [:]
    private var jobs: [UUID: UUID] = [:]
    private(set) var failures = Set<UUID>()
    var saving: Bool { !jobs.isEmpty }

    init(root: URL) {
        self.root = root
        guard fm.fileExists(atPath: root.path) else { return }
        do {
            if fm.fileExists(atPath:libraryURL.path) {
                do { library = try JSONDecoder().decode(LibraryFile.self,from:Data(contentsOf:libraryURL)) }
                catch { libraryUnreadable = true; warning = "收藏文件无法读取，已保留原文件。" }
            }
            for folder in try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) {
                if folder.lastPathComponent == "profile.json" {
                    do { profile = try JSONDecoder().decode(StudentProfile.self, from: Data(contentsOf: folder)) }
                    catch { warning = "学习档案读取失败，已保留原文件。" }
                    continue
                }
                if folder.lastPathComponent == "practice.json" {
                    do { standalone = try JSONDecoder().decode([PracticeEvent].self, from: Data(contentsOf: folder)) }
                    catch { warning = "专项记录无法读取，已保留文件。"; practiceUnreadable = true }
                    continue
                }
                if folder.lastPathComponent.hasPrefix(".writing-") {
                    try? fm.removeItem(at: folder)
                    continue
                }
                guard let id = UUID(uuidString: folder.lastPathComponent) else { continue }
                do {
                    let data = try Data(contentsOf: folder.appending(path: "record.json"))
                    var row = try JSONDecoder().decode(Homework.self, from: data)
                    guard row.id == id else { throw CocoaError(.fileReadCorruptFile) }
                    row.reconcileArchive()
                    // 旧版连除可能对应丢失的分数括号。保留原判定证据，核对前退出可靠统计。
                    if FormulaText.ambiguousDivision(row.current.question) { row.current.provisional = true }
                    row.indexSkills()
                    records.append(row)
                } catch { warning = "部分记录暂时无法读取，已保留原文件。" }
            }
            records.sort { $0.created > $1.created }
            if !libraryUnreadable {
                var migrated = library
                migrated.importMarks(records)
                if migrated.imported != library.imported {
                    library = migrated
                    do { try persist(migrated) } catch { warning = "旧收藏已读取，转换尚未保存。" }
                }
            }
        } catch { warning = "学习目录暂时无法读取，请稍后重新打开。" }
    }

    func record(_ id: UUID) -> Homework? { records.first { $0.id == id } }
    func folder(_ id: UUID) -> URL { root.appending(path: id.uuidString) }
    func photo(_ id: UUID, _ kind: Homework.Photo) -> URL {
        let directory = folder(id)
        if kind != .original, let imageID = record(id)?.current.imageID {
            return directory.appending(path: imageID.uuidString).appending(path: kind.rawValue)
        }
        return directory.appending(path: kind.rawValue)
    }

    func save(_ id: UUID, version: ConfirmedVersion, report: MathValidator.Report,
              raw: [String], original: IntakeSource, input: CGImage, provisional: Bool = false, imageID: UUID? = nil) {
        guard !version.isMock else { return }
        var value = LearningVersion(version, report)
        value.provisional = provisional
        value.imageID = imageID
        value.transcription = raw
        let mode: Homework.Archive = value.reliableError ? .automatic : .none
        let now = Date()
        var row = pending[id] ?? record(id) ?? Homework(id: id, created: now, updated: now,
            raw: raw, current: value, archive: mode)
        let changedImage = row.current.imageID != imageID
        if row.current.id != value.id {
            guard value.number > row.current.number else { return }
            row.current.correctedAtRevision = row.corrected
            row.previous.append(row.current)
            row.current = value
            row.updated = now
            row.corrected = false
            row.archive = mode
        } else if row.current.provisional && !provisional {
            value.archiveDismissed = row.current.archiveDismissed
            row.current = value
            row.archive = value.archiveDismissed == true ? .none : mode
        } else if pending[id] != nil || record(id) != nil { return }
        row.raw = raw
        row.indexSkills()
        pending[id] = row
        if changedImage || record(id) == nil {
            if changedImage { jobs[id] = nil }
            sources[id] = (original, input)
        }
        retry(id)
    }

    // 只更新元数据。固定同一裁剪文件，避免迟到的识别结果覆盖新稿或复活已删除记录。
    func regrade(_ id:UUID, expected:UUID, draft:ReviewText, outcome:GradingOutcome, raw:[String]) -> Bool {
        guard var row = record(id), row.current.id == expected, pending[id] == nil else { return false }
        let report:MathValidator.Report
        switch outcome {
        case .graded(let value): report = value
        case .unsupported: report = .init(answer:.unsupported,process:.unsupported,transitions:[],directError:nil)
        case .unreliable: return false
        }
        let version = ConfirmedVersion(number:row.current.number+1,problem:draft.problem,isMock:false)
        var value = LearningVersion(version,report)
        value.imageID = row.current.imageID
        value.transcription = raw
        row.current.correctedAtRevision = row.corrected
        if row.current.transcription == nil { row.current.transcription = row.raw }
        row.previous.append(row.current)
        row.current = value
        row.raw = raw
        row.corrected = false
        row.updated = Date()
        row.archive = value.reliableError ? .automatic : .none
        row.indexSkills()
        pending[id] = row
        retry(id)
        return record(id)?.current.id == version.id
    }

    func append(_ turn: TutorTurn, to id: UUID) {
        guard var row = pending[id] ?? record(id), row.current.id == turn.versionID,
              !row.current.dialogue.contains(where: { $0.id == turn.id }) else { return }
        row.current.dialogue.append(.init(turn))
        row.updated = Date()
        pending[id] = row
        if jobs[id] == nil { retry(id) }
    }

    func tagWork(_ id:UUID, topics:Set<String>) {
        guard var row = pending[id] ?? record(id) else { return }
        row.personalTopics = topics
        pending[id] = row
        retry(id)
    }

    func mark(_ id: UUID, archive: Homework.Archive, corrected: Bool = false) {
        guard var row = pending[id] ?? record(id) else { return }
        if archive == .manual {
            do { try updateLibrary(.work(row)) } catch { warning = "收藏保存失败" }
            return
        }
        guard row.current.reliableError else { return }
        row.current.archiveDismissed = archive == .none
        row.archive = archive
        if archive == .automatic { row.corrected = corrected }
        pending[id] = row
        retry(id)
    }

    // 同一作业的图片不可变。编码期间只合并最新版 JSON，删除时撤销写入令牌。
    func retry(_ id: UUID) {
        guard pending[id] != nil, jobs[id] == nil else { return }
        failures.remove(id)
        guard let (original, input) = sources[id] else { commit(id, staging: nil); return }
        let token = UUID()
        let staging = root.appending(path: ".writing-" + token.uuidString)
        do {
                var directory = root
                try fm.createDirectory(at: directory, withIntermediateDirectories: true)
                var attributes = URLResourceValues()
                attributes.isExcludedFromBackup = true
                try directory.setResourceValues(attributes)
                try fm.createDirectory(at: staging, withIntermediateDirectories: false)
        } catch {
            failures.insert(id)
            return
        }
        let replacing = record(id) != nil
        jobs[id] = token
        Task {
            let ready = await Task.detached(priority: .utility) {
                let full: Data?
                if replacing { full = Data() }
                else { switch original {
                case .album(let data): full = data
                case .camera(let image): full = image.pngData()
                } }
                let crop = UIImage(cgImage: input)
                guard let full, let output = crop.pngData(),
                      let thumb = crop.preparingThumbnail(of: CGSize(width: 180, height: 180))?.jpegData(compressionQuality: 0.8)
                else { return false }
                do {
                    if !replacing { try full.write(to: staging.appending(path: "original"), options: .completeFileProtection) }
                    try output.write(to: staging.appending(path: "input"), options: .completeFileProtection)
                    try thumb.write(to: staging.appending(path: "thumbnail"), options: .completeFileProtection)
                    return true
                } catch { return false }
            }.value
            defer { try? fm.removeItem(at: staging) }
            guard jobs[id] == token else { return }
            jobs[id] = nil
            guard ready else { failures.insert(id); return }
            commit(id, staging: staging)
        }
    }

    private func commit(_ id: UUID, staging: URL?) {
        guard var row = pending[id] else { return }
        row.archiveRule = 3
        do {
            let json = try JSONEncoder().encode(row)
            if let staging, let key = row.current.imageID, record(id) != nil {
                // 先发布新像素，再原子切换 JSON。旧目录仍供旧版回溯。
                let destination = folder(id).appending(path: key.uuidString)
                try fm.moveItem(at: staging, to: destination)
                do {
                    try json.write(to: folder(id).appending(path: "record.json"), options: [.atomic, .completeFileProtection])
                } catch {
                    try? fm.removeItem(at: destination)
                    throw error
                }
            } else if let staging {
                if let key = row.current.imageID {
                    let assets = staging.appending(path: key.uuidString)
                    try fm.createDirectory(at: assets, withIntermediateDirectories: false)
                    for file in ["input", "thumbnail"] {
                        try fm.moveItem(at: staging.appending(path: file), to: assets.appending(path: file))
                    }
                }
                try json.write(to: staging.appending(path: "record.json"), options: .completeFileProtection)
                try fm.moveItem(at: staging, to: folder(id))
            } else {
                try json.write(to: folder(id).appending(path: "record.json"), options: [.atomic, .completeFileProtection])
            }
            records.removeAll { $0.id == id }
            records.append(row)
            records.sort { $0.created > $1.created }
            pending[id] = nil
            sources[id] = nil
            failures.remove(id)
        } catch { failures.insert(id) }
    }

    @discardableResult func delete(_ id: UUID) -> Bool {
        do {
            if fm.fileExists(atPath: folder(id).path) { try fm.removeItem(at: folder(id)) }
            jobs[id] = nil
            sources[id] = nil
            pending[id] = nil
            failures.remove(id)
            records.removeAll { $0.id == id }
            if !libraryUnreadable {
                var copy = library
                copy.items = copy.items.filter { $0.value.workID != id }
                copy.imported.remove(id)
                do { try persist(copy) } catch { warning = "作业已删除，关联收藏清理失败。" }
            }
            return true
        } catch { warning = "删除失败，请重试。"; return false }
    }

    func clear() {
        do {
            if fm.fileExists(atPath: root.path) { try fm.removeItem(at: root) }
            profile = StudentProfile()
            library = LibraryFile()
            libraryUnreadable = false
            standalone = []
            practiceUnreadable = false
            records = []
            pending = [:]
            jobs = [:]
            sources = [:]
            failures = []
            warning = nil
        } catch { warning = "清除未完成，请重试。" }
    }

    var bytes: Int64 { Self.directorySize(root) }
    nonisolated static func directorySize(_ root: URL) -> Int64 {
        let urls = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.fileSizeKey])
        var total: Int64 = 0
        while let url = urls?.nextObject() as? URL {
            total += Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
        return total
    }
}
#endif
