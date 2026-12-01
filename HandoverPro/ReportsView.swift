import SwiftUI

struct ReportsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    private var featured: JobProject? {
        store.activeProjects.first { $0.checks.contains(false) } ?? store.activeProjects.first ?? store.projects.first
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Eyebrow(text: "DOCUMENT CONTROL", light: true)
                Text("Reports & Handover")
                    .font(.system(size: 28, weight: .bold))
                Text("Build contractor-ready commissioning packages from verified field records.")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: 0xAABAC8))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 28)
            .background(Theme.navy.ignoresSafeArea(edges: .top))
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if store.projects.contains(where: \.isSample) {
                        SampleNotice()
                    }
                    if let featured {
                        Button { router.open(.checklist(featured.id)) } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "doc.text")
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundStyle(Theme.blue)
                                    .frame(width: 44, height: 50)
                                    .background(Color(hex: 0xE6F0F8), in: RoundedRectangle(cornerRadius: 8))
                                VStack(alignment: .leading, spacing: 6) {
                                    StatusBadge(text: featured.checks.allSatisfy { $0 } ? "Ready" : "Action required", tone: featured.checks.allSatisfy { $0 } ? .pass : .pending)
                                    Text(featured.name).font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.text).multilineTextAlignment(.leading)
                                    Text("Handover package · \(featured.checks.filter { $0 }.count) of \(featured.checks.count) checks complete")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Theme.muted)
                                    ProgressView(value: Double(featured.checks.filter { $0 }.count), total: Double(max(featured.checks.count, 1)))
                                        .tint(Theme.pendingBar)
                                    HStack(spacing: 4) {
                                        Text("Continue handover")
                                        Image(systemName: "chevron.right")
                                    }
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(Theme.blue)
                                }
                            }
                            .padding(14)
                            .card()
                        }
                        .buttonStyle(.plain)
                    }
                    Eyebrow(text: "CREATE NEW")
                    VStack(spacing: 0) {
                        option("doc.text", .pdfHandover)
                        option("tablecells", .csvRegister)
                        option("chart.bar.doc.horizontal", .multiProject)
                        option("cable.connector", .labelSheet)
                    }
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 11))
                    .overlay(RoundedRectangle(cornerRadius: 11).stroke(Theme.line))
                    Text("Generated reports").font(.system(size: 16, weight: .bold))
                    if store.reports.isEmpty {
                        Text("Exports you generate are listed here and saved on this device.")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.muted)
                    }
                    ForEach(store.reports) { report in
                        HStack(spacing: 10) {
                            Text(report.kind == .csvRegister ? "CSV" : "PDF")
                                .font(.system(size: 10, weight: .heavy))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 8)
                                .background(report.kind == .csvRegister ? Theme.blue : Color(hex: 0xBD4448), in: RoundedRectangle(cornerRadius: 4))
                            VStack(alignment: .leading, spacing: 3) {
                                Text(report.title).font(.system(size: 13, weight: .bold))
                                Text("\(Formatters.day.string(from: report.created)) · \(byteString(report.byteCount)) · \(report.pages) pages")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            if let url = Optional(AppStore.reportURL(report.fileName)), FileManager.default.fileExists(atPath: url.path) {
                                ShareLink(item: url) { Image(systemName: "square.and.arrow.up") }
                            }
                        }
                        .padding(11)
                        .card(radius: 10)
                    }
                    // v1: credit balance returns in the next version.
                    // Button { router.open(.credits) } label: {
                    //     HStack(spacing: 8) {
                    //         Image(systemName: "bolt.fill")
                    //         VStack(alignment: .leading, spacing: 2) {
                    //             Text("\(store.credits) credits available").font(.system(size: 13, weight: .bold))
                    //             Text("View usage and premium features").font(.system(size: 11))
                    //         }
                    //         Spacer()
                    //         Image(systemName: "chevron.right")
                    //     }
                    //     .foregroundStyle(Color(hex: 0xA46D21))
                    //     .padding(12)
                    //     .background(Color(hex: 0xFFF8EA), in: RoundedRectangle(cornerRadius: 10))
                    //     .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0xEAD5AD)))
                    // }
                    // .buttonStyle(.plain)
                }
                .padding(17)
            }
            .padding(.top, -12)
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
    }

    private func option(_ icon: String, _ kind: ExportKind) -> some View {
        Button {
            let project = featured
            if kind == .multiProject, let project {
                router.open(.confirmExport(project.id, kind, .standard))
            } else if let project {
                router.open(kind == .pdfHandover ? .preview(project.id) : .confirmExport(project.id, kind, .standard))
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon).foregroundStyle(Theme.blue).frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(kind.title).font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.text)
                    Text(kind.detail).font(.system(size: 11)).foregroundStyle(Theme.muted)
                }
                Spacer()
                // v1: export credit cost returns in the next version.
                // Text("\(kind.creditCost) credits")
                //     .font(.system(size: 10, weight: .heavy))
                //     .foregroundStyle(Color(hex: 0x9A6B27))
                //     .padding(.horizontal, 6)
                //     .padding(.vertical, 4)
                //     .background(Color(hex: 0xFBF1DF), in: Capsule())
                Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Theme.muted)
            }
            .padding(12)
        }
        .buttonStyle(.plain)
    }

    private func byteString(_ bytes: Int) -> String {
        if bytes < 1024 { return "\(bytes) B" }
        let kb = Double(bytes) / 1024
        if kb < 1024 { return String(format: "%.0f KB", kb) }
        return String(format: "%.1f MB", kb / 1024)
    }
}

struct ChecklistView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    var projectID: UUID
    @State private var representative = ""
    @State private var signed = false

    private var project: JobProject? { store.project(projectID) }

    var body: some View {
        ScrollView {
            if let project {
                let complete = project.checks.filter { $0 }.count
                VStack(alignment: .leading, spacing: 16) {
                    if project.isSample {
                        SampleNotice(compact: true)
                    }
                    HStack(spacing: 14) {
                        VStack {
                            Text("\(complete)/\(project.checks.count)").font(.system(size: 16, weight: .bold))
                            Text("complete").font(.system(size: 10)).foregroundStyle(Color(hex: 0xAAB9C6))
                        }
                        .frame(width: 68, height: 68)
                        .overlay(Circle().stroke(complete == project.checks.count ? Theme.passBar : Theme.amber, lineWidth: 5))
                        VStack(alignment: .leading, spacing: 4) {
                            Eyebrow(text: "FINAL ACCEPTANCE", light: true)
                            Text(complete == project.checks.count ? "Ready for acceptance" : "Not ready for acceptance")
                                .font(.system(size: 16, weight: .bold))
                            Text(complete == project.checks.count ? "All required items are complete" : "\(project.checks.count - complete) outstanding item\(project.checks.count - complete == 1 ? "" : "s")")
                                .font(.system(size: 12))
                                .foregroundStyle(Color(hex: 0xAAB9C6))
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.navy)
                    .padding(.horizontal, -17)
                    if complete < project.checks.count {
                        Label("A project cannot be marked accepted while required items remain incomplete.", systemImage: "exclamationmark.triangle")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(hex: 0x936120))
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(hex: 0xFBF0DC))
                            .padding(.horizontal, -17)
                    }
                    Eyebrow(text: "HANDOVER CHECKLIST")
                    VStack(spacing: 0) {
                        ForEach(Array(AppCopy.checklist.enumerated()), id: \.offset) { index, label in
                            Button {
                                store.toggleCheck(projectID: projectID, index: index)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: project.checks[safe: index] == true ? "checkmark.square.fill" : "square")
                                        .foregroundStyle(project.checks[safe: index] == true ? Theme.passBar : Color(hex: 0xAEBAC4))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(label).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.text)
                                        if index == 6 && project.checks[safe: index] != true && project.openDefects > 0 {
                                            Text("\(project.openDefects) open defects must be disclosed")
                                                .font(.system(size: 11))
                                                .foregroundStyle(Theme.fail)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(12)
                                .background(Color.white)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                    .overlay(RoundedRectangle(cornerRadius: 11).stroke(Theme.line))
                    FormSection(eyebrow: "CLIENT SIGN-OFF") {
                        FormField(label: "Client representative", text: $representative, placeholder: "Full name")
                        readOnly("Handover date", Formatters.dayYear.string(from: .now))
                        readOnly("Acceptance status", complete == project.checks.count && signed ? "Accepted" : "Pending review")
                        SignaturePad(signed: $signed)
                    }
                    PrimaryButton(title: "Review Handover Package", enabled: complete == project.checks.count) {
                        store.updateHandover(projectID: projectID, representative: representative.trimmed, signed: signed)
                        router.open(.preview(projectID))
                    }
                }
                .padding(17)
                .onAppear {
                    if representative.isEmpty { representative = project.clientRepresentative }
                    signed = project.clientSigned
                }
            }
        }
        .background(Theme.background)
        .navigationTitle("Client Handover")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
    }

    private func readOnly(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.system(size: 12, weight: .bold)).foregroundStyle(Color(hex: 0x465565))
            Text(value)
                .font(.system(size: 14, weight: .medium))
                .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
                .padding(.horizontal, 11)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: 0xCFD8DF)))
        }
    }
}

private struct SignaturePad: View {
    @Binding var signed: Bool
    @State private var finished: [[CGPoint]] = []
    @State private var current: [CGPoint] = []

    var body: some View {
        VStack(spacing: 6) {
            Canvas { context, _ in
                let lines = finished + (current.isEmpty ? [] : [current])
                for line in lines {
                    var path = Path()
                    guard let first = line.first else { continue }
                    path.move(to: first)
                    for point in line.dropFirst() { path.addLine(to: point) }
                    context.stroke(path, with: .color(Theme.navy), lineWidth: 2)
                }
            }
            .frame(height: 90)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        current.append(value.location)
                        signed = true
                    }
                    .onEnded { _ in
                        finished.append(current)
                        current = []
                    }
            )
            Text(signed ? "SIGNATURE CAPTURED" : "CLIENT SIGNATURE")
                .font(.system(size: 10, weight: .heavy))
                .tracking(1)
            if signed && finished.isEmpty && current.isEmpty {
                Text("Signature captured at final acceptance").font(.system(size: 11))
            }
        }
        .foregroundStyle(Theme.muted)
        .frame(maxWidth: .infinity)
        .padding(8)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: 0x9EACB8), style: StrokeStyle(lineWidth: 1, dash: [4])))
    }
}

struct ReportPreviewView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    var projectID: UUID
    @State private var includePhotos = true
    @State private var includeTests = true
    @State private var includeDefects = true
    @State private var showContents = false
    @State private var contentQuery = ""

    private var project: JobProject? { store.project(projectID) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { showContents = true } label: {
                    HStack(spacing: 4) {
                        Text("Contents")
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
                    }
                }
                Spacer()
                Text("Page 1 of \(pageCount)")
                Spacer()
                Button { showContents = true } label: {
                    Image(systemName: "magnifyingglass")
                }
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Color(hex: 0x405160))
            .padding(.horizontal, 16)
            .frame(height: 40)
            .background(Color.white)
            ScrollView {
                if let project {
                    VStack(alignment: .leading, spacing: 12) {
                        if project.isSample {
                            SampleNotice(compact: true)
                        }
                        HStack {
                            AppMark(size: 22)
                            Text("STRUCTURED CABLING HANDOVER")
                                .font(.system(size: 8, weight: .heavy))
                                .tracking(0.6)
                            Spacer()
                            Text("CHP").font(.system(size: 11, weight: .heavy)).foregroundStyle(Theme.amber)
                        }
                        Text("FINAL COMMISSIONING RECORD")
                            .font(.system(size: 9, weight: .heavy))
                            .tracking(1)
                            .foregroundStyle(Theme.blue)
                        Text(project.name)
                            .font(.system(size: 26, weight: .bold))
                        Text(project.site).font(.system(size: 12)).foregroundStyle(Theme.muted)
                        Rectangle().fill(Theme.amber).frame(width: 58, height: 4)
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            meta("Prepared for", project.client)
                            meta("Prepared by", store.company)
                            meta("Project reference", project.reference.isEmpty ? "—" : project.reference)
                            meta("Issue date", Formatters.full.string(from: .now))
                        }
                        .padding(10)
                        .background(Color(hex: 0xF1F4F6))
                        HStack {
                            summary("\(project.drops.count)", "Cable drops")
                            summary("\(project.passCount)", "Passed")
                            summary("\(project.failCount)", "Open failures")
                        }
                        if includeTests {
                            Label("Test evidence included", systemImage: "checkmark")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.pass)
                        }
                        if includeDefects {
                            Label("Defect history included", systemImage: "checkmark")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.pass)
                        }
                    }
                    .padding(18)
                    .background(Color.white)
                    .padding(24)
                    .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
                }
            }
            .background(Color(hex: 0xD6DDE2))
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    optionSwitch("Photos", $includePhotos)
                    optionSwitch("Tests", $includeTests)
                    optionSwitch("Defects", $includeDefects)
                }
                HStack {
                    Text("\(pageCount) pages · \(estimatedSize)")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    // v1: PDF credit cost returns in the next version.
                    // Label("5 credits", systemImage: "bolt.fill")
                    //     .font(.system(size: 12, weight: .bold))
                    //     .foregroundStyle(Color(hex: 0x9B6924))
                }
                PrimaryButton(title: "Generate PDF Handover") {
                    router.open(.confirmExport(projectID, .pdfHandover, ReportOptions(photos: includePhotos, tests: includeTests, defects: includeDefects)))
                }
            }
            .padding(16)
            .background(Color.white)
        }
        .navigationTitle("Report Preview")
        .navigationBarTitleDisplayMode(.inline)
        .background(Color(hex: 0xD6DDE2))
        .sheet(isPresented: $showContents) {
            NavigationStack {
                List(filteredContents, id: \.self) { item in
                    Text(item)
                }
                .searchable(text: $contentQuery, prompt: "Search contents")
                .navigationTitle("Contents")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showContents = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var contents: [String] {
        var items = ["Cover and project details", "Cable register (\(project?.drops.count ?? 0) drops)"]
        if includeTests { items.append("Test evidence") }
        if includeDefects { items.append("Defect history") }
        if includePhotos { items.append("Photo index (\(project?.photos.count ?? 0))") }
        items.append("Client acceptance")
        return items
    }

    private var filteredContents: [String] {
        let needle = contentQuery.trimmed.lowercased()
        guard !needle.isEmpty else { return contents }
        return contents.filter { $0.lowercased().contains(needle) }
    }

    private var pageCount: Int {
        let drops = project?.drops.count ?? 0
        let photos = includePhotos ? Int((Double(project?.photos.count ?? 0) / 4).rounded(.up)) : 0
        let extra = (includeTests ? 1 : 0) + (includeDefects ? 1 : 0)
        return max(1, 1 + Int((Double(drops) / 18).rounded(.up)) + photos + extra)
    }

    private var estimatedSize: String {
        let mb = 0.4 + (includePhotos ? Double(project?.photos.count ?? 0) * 0.35 : 0)
        return String(format: "%.1f MB", mb)
    }

    private func meta(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased()).font(.system(size: 9)).foregroundStyle(Theme.muted)
            Text(value).font(.system(size: 12, weight: .bold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func summary(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading) {
            Text(value).font(.system(size: 18, weight: .bold))
            Text(label).font(.system(size: 10)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func optionSwitch(_ title: String, _ value: Binding<Bool>) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
            Toggle(title, isOn: value)
                .labelsHidden()
        }
        .frame(maxWidth: .infinity)
    }
}

struct ExportView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss
    var projectID: UUID
    var kind: ExportKind
    var options: ReportOptions = .standard
    @State private var phase: Phase = .confirm
    @State private var file: ReportBuilder.File?
    @State private var task: Task<Void, Never>?

    private enum Phase { case confirm, progress, success, failed, insufficient }
    private var project: JobProject? { kind == .multiProject ? store.projects.first : store.project(projectID) }

    var body: some View {
        Group {
            switch phase {
            case .confirm: confirm
            case .progress: progress
            case .success: success
            case .failed: failed
            case .insufficient: insufficient
            }
        }
        .background(Theme.background)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(phase == .progress)
    }

    private var title: String {
        switch phase {
        case .confirm: "Confirm Export"
        case .progress: "Generating Report"
        case .success: "Export Complete"
        case .failed: "Export Failed"
        case .insufficient: "Credits Required"
        }
    }

    private var confirm: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "doc.text").font(.system(size: 28)).foregroundStyle(Color(hex: 0x70AAE0))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(kind == .csvRegister ? "CSV REGISTER" : "PROFESSIONAL PDF")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(Theme.amber)
                        Text(kind == .multiProject ? "All active projects" : (project?.name ?? "Project"))
                            .font(.system(size: 16, weight: .bold))
                        Text(kind.detail).font(.system(size: 12)).foregroundStyle(Color(hex: 0x9FB2C2))
                    }
                }
                .foregroundStyle(.white)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.navy, in: RoundedRectangle(cornerRadius: 12))
                if project?.isSample == true || (kind == .multiProject && store.projects.contains(where: \.isSample)) {
                    SampleNotice(compact: true, message: "This export is generated from sample data for review. It is not a live customer handover.")
                }
                Eyebrow(text: "PACKAGE INCLUDES")
                VStack(alignment: .leading, spacing: 8) {
                    include("Project, client and site details")
                    include(kind == .multiProject ? "\(store.projects.count) project summaries" : "\(project?.drops.count ?? 0)-drop cable register")
                    if kind != .pdfHandover || options.tests {
                        include("Test summary and evidence")
                    }
                    if kind != .pdfHandover || options.defects {
                        include("Repair and retest history")
                        include("Defect register")
                    }
                    if kind == .pdfHandover && options.photos {
                        include("Photo evidence index")
                    }
                    include("Client acceptance, when completed")
                }
                // v1: credit balance and the charge notice return in the next version.
                // HStack {
                //     balance("CURRENT BALANCE", store.credits)
                //     Image(systemName: "chevron.right").foregroundStyle(Theme.muted)
                //     balance("AFTER EXPORT", max(0, store.credits - kind.creditCost))
                // }
                // .padding(14)
                // .card()
                // InfoBanner(
                //     icon: "info.circle",
                //     title: "\(kind.creditCost) credits",
                //     message: "Credits are deducted only after the file is created. Cancelling or a failed generation is free.",
                //     tint: Color(hex: 0x8D6125),
                //     fill: Color(hex: 0xFFF6E6)
                // )
                PrimaryButton(title: "Confirm & Generate") { start() }
            }
            .padding(17)
        }
    }

    private var progress: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "doc.text")
                .font(.system(size: 40))
                .foregroundStyle(Theme.blue)
                .frame(width: 96, height: 110)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line))
            Text("Building handover package").font(.system(size: 22, weight: .bold)).padding(.top, 8)
            Text("Combining cable records, test evidence, defect history and selected photos.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            ProgressView().padding(.top, 8)
            Button("Cancel export") { cancel() }
                .font(.system(size: 14, weight: .bold))
                .padding(.top, 20)
            // Text("No credits are charged if you cancel.").font(.system(size: 11)).foregroundStyle(Theme.muted)
            Spacer()
        }
        .padding(24)
    }

    private var success: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "checkmark")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Theme.pass)
                .frame(width: 80, height: 80)
                .background(Theme.passFill, in: Circle())
            Eyebrow(text: kind.title.uppercased())
            Text("Package generated").font(.system(size: 26, weight: .bold))
            Text("\(file?.pages ?? 1) pages · \(byteString(file?.byteCount ?? 0))\nSaved to Reports")
                .font(.system(size: 14))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            if let url = file?.url {
                ShareLink(item: url) {
                    Label("Share or Save File", systemImage: "square.and.arrow.up")
                        .font(.system(size: 16, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .foregroundStyle(.white)
                        .background(Theme.blue, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            PrimaryButton(title: "Done", kind: .secondary) { dismiss() }
            // v1: credit deduction notice returns in the next version.
            // Label("\(kind.creditCost) credits deducted · Balance \(store.credits)", systemImage: "bolt.fill")
            //     .font(.system(size: 12))
            //     .foregroundStyle(Theme.muted)
            Spacer()
        }
        .padding(24)
    }

    private var failed: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "xmark")
                .font(.system(size: 32, weight: .bold))
                .foregroundStyle(Theme.fail)
                .frame(width: 80, height: 80)
                .background(Theme.failFill, in: Circle())
            Text("Report could not be generated").font(.system(size: 24, weight: .bold)).multilineTextAlignment(.center)
            Text("Your records are safe. Check available storage and try again.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            // InfoBanner(icon: "info.circle", title: "No credits deducted", message: "Credits are charged only after a successful export.", tint: Color(hex: 0xA83B3F), fill: Color(hex: 0xFAEBEB))
            PrimaryButton(title: "Retry Generation") { start() }
            PrimaryButton(title: "Return to Reports", kind: .secondary) { dismiss() }
            Spacer()
        }
        .padding(24)
    }

    private var insufficient: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "bolt.fill")
                .font(.system(size: 32, weight: .bold))
                .foregroundStyle(Theme.pending)
                .frame(width: 80, height: 80)
                .background(Theme.pendingFill, in: Circle())
            Text("\(max(0, kind.creditCost - store.credits)) more credits needed")
                .font(.system(size: 24, weight: .bold))
                .multilineTextAlignment(.center)
            Text("This export costs \(kind.creditCost) credits. Your current balance is \(store.credits).")
                .font(.system(size: 14))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            PrimaryButton(title: "View Credit Packages") { router.open(.store) }
            PrimaryButton(title: "Not now", kind: .secondary) { dismiss() }
            Spacer()
        }
        .padding(24)
    }

    private func include(_ text: String) -> some View {
        Label(text, systemImage: "checkmark")
            .font(.system(size: 13))
            .foregroundStyle(Theme.text)
    }

    private func balance(_ label: String, _ value: Int) -> some View {
        VStack(spacing: 4) {
            Text(label).font(.system(size: 10, weight: .heavy)).foregroundStyle(Theme.muted)
            Text("\(value)").font(.system(size: 22, weight: .bold))
            Text("credits").font(.system(size: 11)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
    }

    private func start() {
        // v1 does not gate exports on a credit balance.
        // guard store.canAfford(kind) else {
        //     phase = .insufficient
        //     return
        // }
        phase = .progress
        let projects = store.projects
        let current = project
        task = Task {
            try? await Task.sleep(for: .milliseconds(900))
            if Task.isCancelled { return }
            do {
                let built = try ReportBuilder.make(kind: kind, project: current, projects: projects, options: options)
                let charged = store.recordExport(kind: kind, project: current, file: built)
                if charged {
                    file = built
                    phase = .success
                } else {
                    phase = .insufficient
                }
            } catch {
                phase = .failed
            }
        }
    }

    private func cancel() {
        task?.cancel()
        phase = .confirm
    }

    private func byteString(_ bytes: Int) -> String {
        if bytes < 1024 * 1024 { return "\(max(1, bytes / 1024)) KB" }
        return String(format: "%.1f MB", Double(bytes) / 1024 / 1024)
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
