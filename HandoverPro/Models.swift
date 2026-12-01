import Foundation

enum StatusTone: String, Codable, Hashable {
    case pass, fail, pending, blue, neutral
}

enum DropTestStatus: String, Codable, Hashable {
    case passed
    case failed
    case retestRequired
    case notTested

    var title: String {
        switch self {
        case .passed: "Passed"
        case .failed: "Failed"
        case .retestRequired: "Retest required"
        case .notTested: "Not tested"
        }
    }

    var tone: StatusTone {
        switch self {
        case .passed: .pass
        case .failed, .retestRequired: .fail
        case .notTested: .pending
        }
    }
}

enum DefectStage: Int, Codable, Hashable, CaseIterable {
    case discovered, repair, retest, verify, closed

    var title: String {
        switch self {
        case .discovered: "Discovered"
        case .repair: "Repair"
        case .retest: "Retest"
        case .verify: "Verify"
        case .closed: "Verify"
        }
    }
}

enum JobPhase: String, Codable, Hashable {
    case testing, failures, handover, completed
}

enum ExportKind: String, Codable, Hashable, CaseIterable {
    case pdfHandover
    case csvRegister
    case multiProject
    case labelSheet

    var creditCost: Int {
        switch self {
        case .pdfHandover: 5
        case .csvRegister: 2
        case .multiProject: 8
        case .labelSheet: 3
        }
    }

    var title: String {
        switch self {
        case .pdfHandover: "PDF Handover Package"
        case .csvRegister: "CSV Cable Register"
        case .multiProject: "Multi-project Report"
        case .labelSheet: "Printable cable label sheet"
        }
    }

    var detail: String {
        switch self {
        case .pdfHandover: "Complete technical deliverable"
        case .csvRegister: "Drop and location data"
        case .multiProject: "Portfolio quality summary"
        case .labelSheet: "Numbered field labels"
        }
    }
}

enum JobFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case testing = "Testing"
    case failures = "Failures"
    case handover = "Handover"
    var id: String { rawValue }
}

enum JobSort: String, CaseIterable, Identifiable {
    case latest = "Latest"
    case name = "Name"
    case progress = "Progress"
    var id: String { rawValue }
}

enum RegisterSort: String, CaseIterable, Identifiable {
    case room = "Room"
    case cableID = "Cable ID"
    case status = "Status"
    var id: String { rawValue }
}

struct Measurement: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var value: String
    var unit: String
}

struct TestEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var result: String
    var manufacturer: String
    var model: String
    var serial: String
    var date: Date
    var technician: String
    var testType: String
    var notes: String
    var measurements: [Measurement]
    var isRetest: Bool
    var attachmentName: String?
}

struct RepairRecord: Codable, Hashable {
    var work: String
    var date: Date
    var technician: String
    var awaitingRetest: Bool
}

struct DefectRecord: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var code: String
    var type: String
    var severity: String
    var summary: String
    var location: String
    var discovered: Date
    var assignee: String
    var stage: DefectStage
    var repair: RepairRecord?
}

struct TimelineEvent: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var date: Date
    var title: String
    var detail: String
    var tone: StatusTone
}

struct EvidencePhoto: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var dropID: UUID?
    var title: String
    var category: String
    var created: Date
    var author: String
    var fileName: String?
    var style: Int
}

struct CableDrop: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var code: String
    var floor: String
    var room: String
    var outlet: String
    var outletType: String
    var panel: String
    var port: String
    var category: String
    var destination: String
    var installStatus: String
    var testStatus: DropTestStatus
    var events: [TimelineEvent] = []
    var tests: [TestEntry] = []
    var defect: DefectRecord?

    var panelPort: String { "\(panel) / \(port)" }
}

struct JobProject: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var site: String
    var client: String
    var reference: String
    var address: String
    var building: String
    var notes: String
    var technician: String
    var installDate: Date
    var updatedAt: Date
    var completed: Bool
    var completedOn: Date?
    var drops: [CableDrop]
    var photos: [EvidencePhoto]
    var checks: [Bool]
    var clientRepresentative: String
    var clientSigned: Bool

    var isSample: Bool { SampleData.references.contains(reference) }

    var passCount: Int { drops.filter { $0.testStatus == .passed }.count }
    var failCount: Int { drops.filter { $0.testStatus == .failed || $0.testStatus == .retestRequired }.count }
    var failedOnlyCount: Int { drops.filter { $0.testStatus == .failed }.count }
    var retestCount: Int { drops.filter { $0.testStatus == .retestRequired }.count }
    var pendingCount: Int { drops.filter { $0.testStatus == .notTested }.count }
    var testedCount: Int { drops.count - pendingCount }
    var testedFraction: Double { drops.isEmpty ? 0 : Double(testedCount) / Double(drops.count) }
    var openDefects: Int { drops.filter { guard let stage = $0.defect?.stage else { return false }; return stage != .closed }.count }

    var phase: JobPhase {
        if completed { return .completed }
        if failCount > 0 && pendingCount == 0 { return .failures }
        if failCount == 0 && pendingCount == 0 && !drops.isEmpty { return .handover }
        return .testing
    }

    var statusText: String {
        switch phase {
        case .completed: "Completed"
        case .failures: "\(failCount) failures"
        case .handover: "Ready for handover"
        case .testing: "Testing in progress"
        }
    }

    var statusTone: StatusTone {
        switch phase {
        case .failures: .fail
        case .handover, .completed: .pass
        case .testing: .blue
        }
    }

    func matches(_ filter: JobFilter) -> Bool {
        switch filter {
        case .all: !completed
        case .testing: phase == .testing
        case .failures: phase == .failures || (failCount > 0 && !completed)
        case .handover: phase == .handover
        }
    }
}

struct GeneratedReport: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var kind: ExportKind
    var projectID: UUID?
    var pages: Int
    var byteCount: Int
    var created: Date
    var fileName: String
}

struct StoreSnapshot: Codable {
    var projects: [JobProject]
    var reports: [GeneratedReport]
    var credits: Int
    var technician: String
    var company: String
    var cableCategory: String
    var units: String
    var signedIn: Bool
    var guest: Bool
    var onboarded: Bool
    var nextDefectNumber: Int
}

struct ReportOptions: Hashable {
    var photos = true
    var tests = true
    var defects = true
    static let standard = ReportOptions()
}

enum AppRoute: Hashable {
    case createJob
    case register(UUID)
    case quality(UUID)
    case addDrop(UUID)
    case bulkCreate(UUID)
    case drop(UUID, UUID)
    case recordTest(UUID, UUID)
    case defect(UUID, UUID)
    case repair(UUID, UUID)
    case photos(UUID)
    case checklist(UUID)
    case preview(UUID)
    case confirmExport(UUID, ExportKind, ReportOptions)
    case credits
    case store
    case profile
    case cableDefault
    case units
    case help
    case privacy
    case terms
}

enum AppTab: Hashable {
    case jobs, log, reports, account
}

enum AppCopy {
    static let checklist = [
        "All cable drops registered",
        "Cable labels verified",
        "Test records completed",
        "Failed tests resolved or disclosed",
        "Retest records attached",
        "Photo evidence reviewed",
        "Outstanding defects disclosed",
        "Client documentation prepared",
    ]

    static let categories = ["Cat6 UTP", "Cat6A STP", "Cat5e UTP", "Fiber OS2", "Fiber OM4"]
    static let outletTypes = ["Wall jack", "Floor box", "Ceiling outlet", "Consolidation point"]
    static let severities = ["Low — cosmetic", "Medium — degraded", "High — service blocked"]
    static let defectTypes = ["Open Pair", "Short", "Reversed pair", "Split pair", "Length exceeded", "Damaged jacket", "Wrong labeling"]
    static let testTypes = ["Certification test", "Qualification test", "Verification test", "Retest"]
    static let installStates = ["Installed", "In progress", "Planned"]
}

enum Formatters {
    static let header: DateFormatter = make("EEEE · d MMM")
    static let day: DateFormatter = make("d MMM")
    static let dayYear: DateFormatter = make("d MMM yyyy")
    static let stamp: DateFormatter = make("d MMM, HH:mm")
    static let time: DateFormatter = make("HH:mm")
    static let full: DateFormatter = make("d MMMM yyyy")

    static func apply(units: String) {
        let imperial = units.contains("Imperial")
        header.dateFormat = imperial ? "EEEE · MMM d" : "EEEE · d MMM"
        day.dateFormat = imperial ? "MM/dd" : "d MMM"
        dayYear.dateFormat = imperial ? "MM/dd/yyyy" : "d MMM yyyy"
        stamp.dateFormat = imperial ? "MM/dd, HH:mm" : "d MMM, HH:mm"
        full.dateFormat = imperial ? "MMMM d, yyyy" : "d MMMM yyyy"
    }

    static func headerText(_ date: Date = .now) -> String {
        header.string(from: date).uppercased()
    }

    private static func make(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        return formatter
    }
}
