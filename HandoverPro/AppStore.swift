import Combine
import Foundation
import SwiftUI
import UIKit

@MainActor
final class Router: ObservableObject {
    @Published var tab: AppTab = .jobs
    @Published var jobsPath = NavigationPath()
    @Published var logPath = NavigationPath()
    @Published var reportsPath = NavigationPath()
    @Published var accountPath = NavigationPath()
    @Published var selectedProjectID: UUID?

    func open(_ route: AppRoute, on tab: AppTab? = nil) {
        if let tab { self.tab = tab }
        switch self.tab {
        case .jobs: jobsPath.append(route)
        case .log: logPath.append(route)
        case .reports: reportsPath.append(route)
        case .account: accountPath.append(route)
        }
    }

    func replaceTop(with route: AppRoute) {
        switch tab {
        case .jobs:
            if !jobsPath.isEmpty { jobsPath.removeLast() }
            jobsPath.append(route)
        case .log:
            if !logPath.isEmpty { logPath.removeLast() }
            logPath.append(route)
        case .reports:
            if !reportsPath.isEmpty { reportsPath.removeLast() }
            reportsPath.append(route)
        case .account:
            if !accountPath.isEmpty { accountPath.removeLast() }
            accountPath.append(route)
        }
    }

    func reset() {
        jobsPath = NavigationPath()
        logPath = NavigationPath()
        reportsPath = NavigationPath()
        accountPath = NavigationPath()
        tab = .jobs
        selectedProjectID = nil
    }
}

@MainActor
final class AppStore: ObservableObject {
    @Published var projects: [JobProject] = []
    @Published var reports: [GeneratedReport] = []
    @Published var credits = 12
    @Published var technician = "James Taylor"
    @Published var company = "Relay Electrical Services"
    @Published var cableCategory = "Cat6 UTP"
    @Published var units = "Metric · DD MMM YYYY"
    @Published var signedIn = false
    @Published var guest = true
    @Published var onboarded = false
    @Published var nextDefectNumber = 9

    init() { load() }

    var activeProjects: [JobProject] { projects.filter { !$0.completed } }
    var completedProjects: [JobProject] { projects.filter(\.completed) }
    var failedTestCount: Int { activeProjects.reduce(0) { $0 + $1.failCount } }
    var handoverCount: Int { activeProjects.filter { $0.phase == .handover }.count }
    var usesExampleProfile: Bool {
        technician == "James Taylor" && company == "Relay Electrical Services"
    }

    var initials: String {
        let parts = technician.split(separator: " ").prefix(2)
        let letters = parts.compactMap(\.first)
        return letters.isEmpty ? "JT" : String(letters).uppercased()
    }

    func project(_ id: UUID) -> JobProject? { projects.first { $0.id == id } }
    func drop(_ projectID: UUID, _ dropID: UUID) -> CableDrop? {
        project(projectID)?.drops.first { $0.id == dropID }
    }

    func enterAsGuest() {
        guest = true
        signedIn = false
        onboarded = true
        save()
    }

    func enterSignedIn(name: String?) {
        if let name, !name.isEmpty { technician = name }
        guest = false
        signedIn = true
        onboarded = true
        save()
        AdjustBridge.shared.trackSignIn()
    }

    func createProject(name: String, client: String, reference: String, site: String, address: String, building: String, notes: String) -> UUID {
        let project = JobProject(
            name: name,
            site: site,
            client: client,
            reference: reference,
            address: address,
            building: building,
            notes: notes,
            technician: technician,
            installDate: .now,
            updatedAt: .now,
            completed: false,
            completedOn: nil,
            drops: [],
            photos: [],
            checks: Array(repeating: false, count: 8),
            clientRepresentative: "",
            clientSigned: false
        )
        projects.insert(project, at: 0)
        save()
        return project.id
    }

    func nextCode(in projectID: UUID) -> String {
        let numbers = project(projectID)?.drops.compactMap { drop -> Int? in
            Int(drop.code.filter(\.isNumber))
        } ?? []
        return String(format: "CD-%03d", (numbers.max() ?? 0) + 1)
    }

    func addDrop(_ drop: CableDrop, to projectID: UUID) {
        update(projectID) { project in
            project.drops.append(drop)
            project.drops.sort { $0.code < $1.code }
            project.updatedAt = .now
        }
    }

    func addDrops(_ drops: [CableDrop], to projectID: UUID) {
        update(projectID) { project in
            project.drops.append(contentsOf: drops)
            project.drops.sort { $0.code < $1.code }
            project.updatedAt = .now
        }
    }

    @discardableResult
    func saveTest(projectID: UUID, dropID: UUID, entry: TestEntry) -> DropTestStatus {
        var status: DropTestStatus = .notTested
        update(projectID) { project in
            guard let index = project.drops.firstIndex(where: { $0.id == dropID }) else { return }
            var drop = project.drops[index]
            drop.tests.insert(entry, at: 0)
            switch entry.result {
            case "Pass":
                status = drop.defect == nil ? .passed : .passed
                if drop.defect != nil { status = .passed }
                drop.testStatus = .passed
                if var defect = drop.defect, defect.stage == .retest || defect.stage == .verify {
                    defect.stage = .closed
                    drop.defect = defect
                }
            case "Fail":
                status = .failed
                drop.testStatus = .failed
            default:
                status = .notTested
                drop.testStatus = .notTested
            }
            let tone: StatusTone = entry.result == "Pass" ? .pass : (entry.result == "Fail" ? .fail : .pending)
            let title = entry.isRetest ? (entry.result == "Pass" ? "Retest passed" : "Retest recorded") : (entry.result == "Pass" ? "Test passed" : entry.result == "Fail" ? "Initial test failed" : "Test marked not tested")
            drop.events.insert(TimelineEvent(date: entry.date, title: title, detail: "\(entry.manufacturer) \(entry.model) · Technician-recorded", tone: tone), at: 0)
            project.drops[index] = drop
            project.updatedAt = .now
        }
        return status
    }

    func createDefect(projectID: UUID, dropID: UUID, type: String, severity: String, summary: String, location: String) {
        update(projectID) { project in
            guard let index = project.drops.firstIndex(where: { $0.id == dropID }) else { return }
            guard project.drops[index].defect == nil else { return }
            let code = String(format: "DF-%03d", nextDefectNumber)
            nextDefectNumber += 1
            project.drops[index].defect = DefectRecord(
                code: code,
                type: type,
                severity: severity,
                summary: summary,
                location: location,
                discovered: .now,
                assignee: technician,
                stage: .repair,
                repair: nil
            )
            project.drops[index].testStatus = .failed
            project.drops[index].events.insert(
                TimelineEvent(date: .now, title: "Defect created: \(type)", detail: summary, tone: .fail),
                at: 0
            )
            project.updatedAt = .now
        }
    }

    func saveRepair(projectID: UUID, dropID: UUID, work: String, awaitingRetest: Bool) {
        update(projectID) { project in
            guard let index = project.drops.firstIndex(where: { $0.id == dropID }), var defect = project.drops[index].defect else { return }
            defect.repair = RepairRecord(work: work, date: .now, technician: technician, awaitingRetest: awaitingRetest)
            defect.stage = awaitingRetest ? .retest : .verify
            project.drops[index].defect = defect
            project.drops[index].testStatus = .retestRequired
            project.drops[index].events.insert(
                TimelineEvent(date: .now, title: "Connector re-terminated", detail: "Repair by \(technician)", tone: .blue),
                at: 0
            )
            project.updatedAt = .now
        }
    }

    func addPhoto(projectID: UUID, dropID: UUID?, title: String, category: String, data: Data?) {
        var fileName: String?
        if let data, let image = UIImage(data: data), let jpeg = image.jpegData(compressionQuality: 0.72) {
            let name = "\(UUID().uuidString).jpg"
            let url = Self.photoURL(name)
            if (try? jpeg.write(to: url, options: .atomic)) != nil { fileName = name }
        }
        update(projectID) { project in
            project.photos.insert(
                EvidencePhoto(dropID: dropID, title: title, category: category, created: .now, author: technician, fileName: fileName, style: Int.random(in: 0...3)),
                at: 0
            )
            project.updatedAt = .now
        }
    }

    func toggleCheck(projectID: UUID, index: Int) {
        update(projectID) { project in
            guard project.checks.indices.contains(index) else { return }
            project.checks[index].toggle()
        }
    }

    func updateHandover(projectID: UUID, representative: String, signed: Bool) {
        update(projectID) { project in
            project.clientRepresentative = representative
            project.clientSigned = signed
        }
    }

    func canAfford(_ kind: ExportKind) -> Bool { credits >= kind.creditCost }

    @discardableResult
    func recordExport(kind: ExportKind, project: JobProject?, file: ReportBuilder.File) -> Bool {
        // v1 does not spend credits. Restore the balance check in the next version.
        // guard credits >= kind.creditCost else { return false }
        // credits -= kind.creditCost
        reports.insert(
            GeneratedReport(
                title: project?.name ?? "Portfolio report",
                kind: kind,
                projectID: project?.id,
                pages: file.pages,
                byteCount: file.byteCount,
                created: .now,
                fileName: file.url.lastPathComponent
            ),
            at: 0
        )
        save()
        return true
    }

    func purchase(credits amount: Int) {
        credits += amount
        save()
    }

    func eraseAll() {
        projects = []
        reports = []
        credits = 0
        technician = "James Taylor"
        company = "Relay Electrical Services"
        cableCategory = "Cat6 UTP"
        units = "Metric · DD MMM YYYY"
        signedIn = false
        guest = true
        onboarded = false
        nextDefectNumber = 1
        save()
    }

    nonisolated static func photoURL(_ name: String) -> URL {
        photosFolder().appendingPathComponent(name)
    }

    nonisolated static func reportURL(_ name: String) -> URL {
        exportsFolder().appendingPathComponent(name)
    }

    nonisolated static func exportsFolder() -> URL { folder("Exports") }
    nonisolated static func photosFolder() -> URL { folder("Photos") }

    nonisolated private static func folder(_ name: String) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("HandoverPro", isDirectory: true)
            .appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    private var snapshotURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("HandoverPro", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("store.json")
    }

    private func update(_ id: UUID, _ body: (inout JobProject) -> Void) {
        guard let index = projects.firstIndex(where: { $0.id == id }) else { return }
        var copy = projects[index]
        body(&copy)
        projects[index] = copy
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: snapshotURL),
              let snapshot = try? JSONDecoder.store.decode(StoreSnapshot.self, from: data) else {
            projects = SampleData.projects(technician: technician)
            credits = 12
            nextDefectNumber = 9
            save()
            return
        }
        apply(snapshot)
    }

    func save() {
        Formatters.apply(units: units)
        let snapshot = StoreSnapshot(
            projects: projects,
            reports: reports,
            credits: credits,
            technician: technician,
            company: company,
            cableCategory: cableCategory,
            units: units,
            signedIn: signedIn,
            guest: guest,
            onboarded: onboarded,
            nextDefectNumber: nextDefectNumber
        )
        guard let data = try? JSONEncoder.store.encode(snapshot) else { return }
        try? data.write(to: snapshotURL, options: .atomic)
    }

    private func apply(_ snapshot: StoreSnapshot) {
        projects = snapshot.projects
        reports = snapshot.reports
        credits = snapshot.credits
        technician = snapshot.technician
        company = snapshot.company
        cableCategory = snapshot.cableCategory
        units = snapshot.units
        signedIn = snapshot.signedIn
        guest = snapshot.guest
        onboarded = snapshot.onboarded
        nextDefectNumber = snapshot.nextDefectNumber
        Formatters.apply(units: units)
    }

    func storeAttachment(from url: URL) -> String? {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return nil }
        let safe = url.lastPathComponent.filter { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" || $0 == "_" }
        let name = "\(UUID().uuidString)-\(safe.isEmpty ? "report" : safe)"
        let destination = Self.attachmentsFolder().appendingPathComponent(name)
        do {
            try data.write(to: destination, options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    nonisolated static func attachmentURL(_ name: String) -> URL {
        attachmentsFolder().appendingPathComponent(name)
    }

    nonisolated static func attachmentsFolder() -> URL { folder("Attachments") }
}

private extension JSONEncoder {
    static var store: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

private extension JSONDecoder {
    static var store: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
