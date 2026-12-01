import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct TestRecordView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss
    var projectID: UUID
    var dropID: UUID
    @State private var result = "Fail"
    @State private var manufacturer = "Fluke Networks"
    @State private var model = "DSX-5000"
    @State private var serial = ""
    @State private var testType = "Certification test"
    @State private var notes = ""
    @State private var measurements: [Measurement] = [
        Measurement(name: "Cable length", value: "", unit: "m"),
        Measurement(name: "Wire map", value: "", unit: ""),
        Measurement(name: "Continuity", value: "", unit: ""),
    ]
    @State private var saved = false
    @State private var tried = false
    @State private var photoItem: PhotosPickerItem?
    @State private var showImporter = false
    @State private var attachmentName: String?

    private var drop: CableDrop? { store.drop(projectID, dropID) }

    var body: some View {
        Group {
            if saved {
                savedPage
            } else if drop != nil {
                form
            } else {
                Text("This cable drop is no longer on the device.").foregroundStyle(Theme.muted)
            }
        }
        .background(Theme.background)
        .navigationTitle(saved ? "Test Result Saved" : "Record Test Result")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !saved {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.bold)
                }
            }
        }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                InfoBanner(
                    icon: "info.circle",
                    title: "Technician-recorded result",
                    message: "This app documents results from external test instruments. It does not electrically test cables."
                )
                if let drop {
                    HStack(spacing: 10) {
                        CableBadge(code: drop.code)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(drop.room) · \(drop.outlet)").font(.system(size: 13, weight: .bold))
                            Text("\(drop.panelPort) · \(drop.category)")
                                .font(.system(size: 11))
                                .foregroundStyle(Color(hex: 0xA1B4C4))
                        }
                        Spacer()
                    }
                    .foregroundStyle(.white)
                    .padding(13)
                    .background(Theme.navy, in: RoundedRectangle(cornerRadius: 11))
                }
                FormSection(eyebrow: "OVERALL RESULT *") {
                    HStack(spacing: 7) {
                        resultButton("Pass", "checkmark", Theme.pass, Color(hex: 0xEEF8F4), Color(hex: 0x4C9878))
                        resultButton("Fail", "xmark", Theme.fail, Color(hex: 0xFDF1F1), Color(hex: 0xCE5559))
                        resultButton("Not Tested", "clock", Theme.pending, Color(hex: 0xFDF7EB), Color(hex: 0xD5A456))
                    }
                }
                FormSection(eyebrow: "TEST INSTRUMENT") {
                    FormField(label: "Manufacturer *", text: $manufacturer, error: tried && manufacturer.trimmed.isEmpty ? "Required" : nil)
                    FormField(label: "Model *", text: $model, error: tried && model.trimmed.isEmpty ? "Required" : nil)
                    FormField(label: "Serial number", text: $serial, placeholder: "Optional")
                }
                FormSection(eyebrow: "TEST INFORMATION") {
                    HStack(spacing: 10) {
                        readOnly("Date & time", Formatters.stamp.string(from: .now))
                        readOnly("Technician", store.technician)
                    }
                    SelectField(label: "Test type", value: $testType, options: AppCopy.testTypes)
                }
                FormSection(eyebrow: "OPTIONAL MEASUREMENTS") {
                    ForEach($measurements) { $measurement in
                        HStack {
                            TextField("Name", text: $measurement.name)
                                .font(.system(size: 13))
                            TextField("Not entered", text: $measurement.value)
                                .multilineTextAlignment(.trailing)
                                .font(.system(size: 13, weight: .medium))
                            TextField("unit", text: $measurement.unit)
                                .multilineTextAlignment(.center)
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.muted)
                                .frame(width: 28)
                        }
                        .padding(.vertical, 6)
                    }
                    Button { measurements.append(Measurement(name: "Measurement", value: "", unit: "")) } label: {
                        Label("Add instrument-reported measurement", systemImage: "plus")
                            .font(.system(size: 12, weight: .bold))
                    }
                }
                HStack(spacing: 8) {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        attachTile("camera", "Photo of tester display")
                    }
                    Button { showImporter = true } label: {
                        attachTile("paperclip", attachmentName == nil ? "Test report attachment" : "Report attached")
                    }
                    .buttonStyle(.plain)
                }
                .onChange(of: photoItem) { _, item in
                    guard let item else { return }
                    Task { await attach(item) }
                }
                .fileImporter(isPresented: $showImporter, allowedContentTypes: [.pdf, .image, .data]) { result in
                    if case .success(let url) = result {
                        attachmentName = store.storeAttachment(from: url)
                    }
                }
                FormField(label: "Technician notes", text: $notes, placeholder: "What the instrument showed", axis: .vertical)
                PrimaryButton(title: "Save Test Result") { save() }
            }
            .padding(17)
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            if let drop, drop.testStatus == .passed { result = "Pass" }
            if serial.isEmpty, let previous = drop?.tests.first {
                manufacturer = previous.manufacturer
                model = previous.model
                serial = previous.serial
            }
        }
    }

    private var savedPage: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: result == "Fail" ? "xmark" : "checkmark")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(result == "Fail" ? Theme.fail : Theme.pass)
                .frame(width: 80, height: 80)
                .background((result == "Fail" ? Theme.failFill : Theme.passFill), in: Circle())
            Eyebrow(text: "\((drop?.code ?? "CABLE")) · \(testType.uppercased())")
            Text(result == "Fail" ? "Failed test recorded" : result == "Pass" ? "Test passed" : "Result recorded")
                .font(.system(size: 26, weight: .bold))
                .multilineTextAlignment(.center)
            Text("The test entry has been added to the cable evidence timeline.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            if result == "Fail" {
                InfoBanner(
                    icon: "exclamationmark.triangle",
                    title: "Defect action required",
                    message: "\(drop?.code ?? "This drop") stays in the defect workflow. The failed result remains in history.",
                    tint: Color(hex: 0xA83B3F),
                    fill: Color(hex: 0xFAEBEB)
                )
            }
            PrimaryButton(title: result == "Fail" ? "Create Defect from Test" : "Return to Cable Drop") {
                if result == "Fail" {
                    router.replaceTop(with: .defect(projectID, dropID))
                } else {
                    dismiss()
                }
            }
            if result == "Fail" {
                PrimaryButton(title: "Not now", kind: .secondary) { dismiss() }
            }
            Spacer()
        }
        .padding(24)
    }

    private func resultButton(_ title: String, _ icon: String, _ color: Color, _ fill: Color, _ stroke: Color) -> some View {
        let active = result == title
        return Button { result = title } label: {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 16, weight: .bold))
                Text(title).font(.system(size: 11, weight: .bold)).multilineTextAlignment(.center)
            }
            .foregroundStyle(active ? color : Color(hex: 0x6E7A86))
            .frame(maxWidth: .infinity)
            .frame(height: 62)
            .background(active ? fill : Color.white, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(active ? stroke : Theme.line))
        }
        .buttonStyle(.plain)
    }

    private func readOnly(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.system(size: 12, weight: .bold)).foregroundStyle(Color(hex: 0x465565))
            Text(value)
                .font(.system(size: 13, weight: .medium))
                .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
                .padding(.horizontal, 10)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: 0xCFD8DF)))
        }
    }

    private func save() {
        tried = true
        guard !manufacturer.trimmed.isEmpty, !model.trimmed.isEmpty else { return }
        let isRetest = (drop?.tests.isEmpty == false) || testType == "Retest" || drop?.testStatus == .retestRequired
        let entry = TestEntry(
            result: result,
            manufacturer: manufacturer.trimmed,
            model: model.trimmed,
            serial: serial.trimmed,
            date: .now,
            technician: store.technician,
            testType: testType,
            notes: notes.trimmed,
            measurements: measurements.filter { !$0.value.trimmed.isEmpty },
            isRetest: isRetest,
            attachmentName: attachmentName
        )
        store.saveTest(projectID: projectID, dropID: dropID, entry: entry)
        saved = true
    }

    private func attachTile(_ icon: String, _ title: String) -> some View {
        Label(title, systemImage: icon)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(Theme.blue)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .frame(height: 62)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0x9FB2C2), style: StrokeStyle(lineWidth: 1, dash: [4])))
    }

    private func attach(_ item: PhotosPickerItem) async {
        guard let file = try? await item.loadTransferable(type: ImageFile.self) else { return }
        store.addPhoto(projectID: projectID, dropID: dropID, title: "Tester display", category: "Defects", data: file.data)
    }
}

struct DefectView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    var projectID: UUID
    var dropID: UUID
    @State private var type = "Open Pair"
    @State private var severity = "High — service blocked"
    @State private var summary = ""
    @State private var tried = false

    private var drop: CableDrop? { store.drop(projectID, dropID) }

    var body: some View {
        Group {
            if let drop, let defect = drop.defect {
                detail(drop, defect)
            } else if let drop {
                form(drop)
            } else {
                Text("This cable drop is no longer on the device.").foregroundStyle(Theme.muted)
            }
        }
        .background(Theme.background)
        .navigationTitle(drop?.defect == nil ? "Create Defect" : (drop?.defect?.code ?? "Defect"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if summary.isEmpty, let note = drop?.tests.first?.notes, !note.isEmpty {
                summary = note
            } else if summary.isEmpty {
                summary = "Describe the failed pair, location, and what the instrument displayed."
            }
        }
    }

    private func form(_ drop: CableDrop) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let test = drop.tests.first(where: { $0.result == "Fail" }) ?? drop.tests.first {
                    VStack(alignment: .leading, spacing: 6) {
                        StatusBadge(text: "Failed test", tone: .fail)
                        Text("\(drop.code) · \(Formatters.stamp.string(from: test.date))").font(.system(size: 13, weight: .bold))
                        Text(test.measurements.first(where: { $0.name == "Wire map" })?.value ?? test.notes)
                            .font(.system(size: 12))
                            .foregroundStyle(Color(hex: 0x96575A))
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(hex: 0xF9EBEB), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(alignment: .leading) { Rectangle().fill(Color(hex: 0xC84C51)).frame(width: 4) }
                }
                FormSection(eyebrow: "DEFECT DETAILS") {
                    SelectField(label: "Defect type *", value: $type, options: AppCopy.defectTypes)
                    readOnly("Affected cable ID", drop.code)
                    readOnly("Defect location", "\(drop.room) · \(drop.outlet)")
                    SelectField(label: "Severity", value: $severity, options: AppCopy.severities)
                    FormField(label: "Description *", text: $summary, error: tried && summary.trimmed.isEmpty ? "Description is required" : nil, axis: .vertical)
                }
                FormSection(eyebrow: "OWNERSHIP") {
                    HStack(spacing: 10) {
                        readOnly("Discovered", Formatters.dayYear.string(from: .now))
                        readOnly("Assigned to", store.technician)
                    }
                }
                PhotoAttachButton(title: "Add defect photo", subtitle: "Camera or photo library") { data in
                    store.addPhoto(projectID: projectID, dropID: dropID, title: type, category: "Defects", data: data)
                }
                PrimaryButton(title: "Create Defect") {
                    tried = true
                    guard !summary.trimmed.isEmpty else { return }
                    store.createDefect(projectID: projectID, dropID: dropID, type: type, severity: severity, summary: summary.trimmed, location: "\(drop.room) · \(drop.outlet)")
                }
            }
            .padding(17)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func detail(_ drop: CableDrop, _ defect: DefectRecord) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.fail)
                        .frame(width: 45, height: 45)
                        .background(Theme.failFill, in: RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 3) {
                        Eyebrow(text: "\(defect.stage == .closed ? "CLOSED" : "OPEN") DEFECT · \(severityWord(defect.severity))")
                        Text(defect.type).font(.system(size: 24, weight: .bold))
                        Text("\(drop.code) · \(drop.room)").font(.system(size: 12)).foregroundStyle(Theme.muted)
                    }
                }
                WorkflowTrack(stage: defect.stage)
                VStack(alignment: .leading, spacing: 4) {
                    Text("PAIR STATUS").font(.system(size: 10, weight: .heavy)).tracking(1).foregroundStyle(Color(hex: 0x96ACC0))
                    Text(defect.type).font(.system(size: 18, weight: .bold))
                    Text(defect.summary).font(.system(size: 12)).foregroundStyle(Color(hex: 0x91A6B9))
                }
                .foregroundStyle(.white)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.navy, in: RoundedRectangle(cornerRadius: 11))
                Text("Repair & retest history").font(.system(size: 16, weight: .bold))
                if let repair = defect.repair {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(repair.work).font(.system(size: 13))
                        Text("\(repair.technician) · \(Formatters.stamp.string(from: repair.date))")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.muted)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "wrench.and.screwdriver")
                        Text("No repair recorded").font(.system(size: 13, weight: .bold))
                        Text("Record the physical work before adding a retest.").font(.system(size: 12)).foregroundStyle(Theme.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(24)
                    .foregroundStyle(Theme.muted)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 11))
                    .overlay(RoundedRectangle(cornerRadius: 11).stroke(Theme.line, style: StrokeStyle(lineWidth: 1, dash: [5])))
                }
                if defect.stage != .closed {
                    PrimaryButton(title: defect.repair == nil ? "Record Repair" : "Record Retest") {
                        router.open(defect.repair == nil ? .repair(projectID, dropID) : .recordTest(projectID, dropID))
                    }
                }
            }
            .padding(17)
        }
    }

    private func severityWord(_ value: String) -> String {
        if value.hasPrefix("High") { return "HIGH" }
        if value.hasPrefix("Medium") { return "MEDIUM" }
        return "LOW"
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

struct WorkflowTrack: View {
    var stage: DefectStage
    private let steps = ["Discovered", "Repair", "Retest", "Verify"]

    var body: some View {
        HStack {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, name in
                VStack(spacing: 6) {
                    Circle()
                        .fill(color(index))
                        .frame(width: 11, height: 11)
                    Text(name)
                        .font(.system(size: 10, weight: index == current ? .heavy : .medium))
                        .foregroundStyle(index == current ? Theme.blue : Theme.muted)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var current: Int { min(stage.rawValue, 3) }
    private func color(_ index: Int) -> Color {
        if stage == .closed || index < current { return Theme.passBar }
        if index == current { return Theme.blue }
        return Color(hex: 0xCBD3DA)
    }
}

struct RepairView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    var projectID: UUID
    var dropID: UUID
    @State private var work = "Removed outlet faceplate and re-terminated pairs to T568B. Re-seated keystone and visually inspected all conductors."
    @State private var awaiting = true
    @State private var saved = false
    @State private var tried = false

    private var drop: CableDrop? { store.drop(projectID, dropID) }

    var body: some View {
        Group {
            if saved { success } else if let drop { form(drop) } else {
                Text("This defect is no longer on the device.").foregroundStyle(Theme.muted)
            }
        }
        .background(Theme.background)
        .navigationTitle(saved ? "Awaiting Retest" : "Record Repair")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func form(_ drop: CableDrop) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    Text(drop.defect?.code ?? "DF")
                        .font(.system(size: 12, weight: .heavy, design: .monospaced))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(drop.defect?.type ?? "Defect") · \(drop.code)").font(.system(size: 13, weight: .bold))
                        Text("\(drop.room) · \(drop.defect?.severity ?? "")").font(.system(size: 11)).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    StatusBadge(text: "In progress", tone: .pending)
                }
                .padding(12)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(Theme.line))
                .overlay(alignment: .leading) { Rectangle().fill(Theme.fail).frame(width: 4) }
                FormSection(eyebrow: "REPAIR WORK") {
                    FormField(label: "Work performed *", text: $work, error: tried && work.trimmed.isEmpty ? "Describe the repair" : nil, axis: .vertical)
                    HStack(spacing: 10) {
                        labeled("Repair date", Formatters.stamp.string(from: .now))
                        labeled("Technician", store.technician)
                    }
                }
                PhotoAttachButton(title: "Repair evidence", subtitle: "Camera or photo library") { data in
                    store.addPhoto(projectID: projectID, dropID: dropID, title: "Repair evidence", category: "Repairs", data: data)
                }
                Toggle(isOn: $awaiting) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Mark as awaiting retest").font(.system(size: 13, weight: .bold))
                        Text("Required before verification").font(.system(size: 11)).foregroundStyle(Theme.muted)
                    }
                }
                .tint(Theme.blue)
                .padding(12)
                .card(radius: 11)
                PrimaryButton(title: "Save Repair Record") {
                    tried = true
                    guard !work.trimmed.isEmpty else { return }
                    store.saveRepair(projectID: projectID, dropID: dropID, work: work.trimmed, awaitingRetest: awaiting)
                    saved = true
                }
            }
            .padding(17)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var success: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "wrench.and.screwdriver")
                .font(.system(size: 32, weight: .bold))
                .foregroundStyle(Theme.pending)
                .frame(width: 80, height: 80)
                .background(Theme.pendingFill, in: Circle())
            Eyebrow(text: "\(drop?.defect?.code ?? "DEFECT") · \(drop?.code ?? "")")
            Text("Repair recorded").font(.system(size: 26, weight: .bold))
            Text("The defect remains open until a successful retest is recorded and verified.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            InfoBanner(icon: "info.circle", title: "Verification is never automatic", message: "The original failed test and repair evidence remain in the cable timeline.")
            PrimaryButton(title: "Record Retest") { router.replaceTop(with: .recordTest(projectID, dropID)) }
            Spacer()
        }
        .padding(24)
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 12, weight: .bold)).foregroundStyle(Color(hex: 0x465565))
            Text(value)
                .font(.system(size: 13, weight: .medium))
                .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
                .padding(.horizontal, 10)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: 0xCFD8DF)))
        }
    }
}

struct PhotoAttachButton: View {
    var title: String
    var subtitle: String
    var onImage: (Data) -> Void
    @State private var item: PhotosPickerItem?

    var body: some View {
        PhotosPicker(selection: $item, matching: .images) {
            HStack(spacing: 10) {
                Image(systemName: "camera")
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 13, weight: .bold))
                    Text(subtitle).font(.system(size: 11)).foregroundStyle(Theme.muted)
                }
                Spacer()
                Image(systemName: "plus")
            }
            .foregroundStyle(Theme.blue)
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 67, alignment: .leading)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0xA8BAC9), style: StrokeStyle(lineWidth: 1, dash: [4])))
        }
        .onChange(of: item) { _, newItem in
            guard let newItem else { return }
            Task {
                if let file = try? await newItem.loadTransferable(type: ImageFile.self) {
                    onImage(file.data)
                }
            }
        }
    }
}

struct PhotosView: View {
    @EnvironmentObject private var store: AppStore
    var projectID: UUID
    @State private var category = "All"

    private var project: JobProject? { store.project(projectID) }
    private let categories = ["All", "Outlets", "Patch panels", "Defects", "Repairs"]

    var body: some View {
        ScrollView {
            if let project {
                VStack(alignment: .leading, spacing: 14) {
                    if project.isSample {
                        SampleNotice(compact: true)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(project.name.uppercased())
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(Color(hex: 0x9DB1C3))
                        HStack {
                            Text("\(filtered(project).count) evidence photos").font(.system(size: 16, weight: .bold))
                            Spacer()
                            Text("Available offline").font(.system(size: 11)).foregroundStyle(Color(hex: 0x8BC2A9))
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.navy, in: RoundedRectangle(cornerRadius: 11))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(categories, id: \.self) { item in
                                Button(item) { category = item }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(category == item ? .white : Color(hex: 0x657180))
                                    .padding(.horizontal, 12)
                                    .frame(height: 32)
                                    .background(category == item ? Theme.blue : .white, in: Capsule())
                                    .overlay(Capsule().stroke(category == item ? Theme.blue : Theme.line))
                            }
                        }
                    }
                    let groups = Dictionary(grouping: filtered(project)) { photo -> String in
                        if let id = photo.dropID, let drop = project.drops.first(where: { $0.id == id }) {
                            return drop.code
                        }
                        return "Project evidence"
                    }
                    ForEach(groups.keys.sorted(), id: \.self) { key in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Eyebrow(text: key == "Project evidence" ? "PROJECT EVIDENCE" : "GROUPED BY CABLE ID")
                                Text(key).font(.system(size: 16, weight: .bold, design: .monospaced))
                            }
                            Spacer()
                            Text("\(groups[key]?.count ?? 0) photos").font(.system(size: 12)).foregroundStyle(Theme.muted)
                        }
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                            ForEach(groups[key] ?? []) { photo in
                                VStack(alignment: .leading, spacing: 6) {
                                    PhotoArtwork(photo: photo)
                                    Text(photo.title).font(.system(size: 12, weight: .bold)).padding(.horizontal, 8)
                                    Text("\(Formatters.time.string(from: photo.created)) · \(photo.author)")
                                        .font(.system(size: 10))
                                        .foregroundStyle(Theme.muted)
                                        .padding(.horizontal, 8)
                                        .padding(.bottom, 8)
                                }
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                    PhotoAttachButton(title: "Capture evidence", subtitle: "Link to a cable, rack, or the project") { data in
                        pendingPhoto = data
                    }
                }
                .padding(17)
            }
        }
        .background(Theme.background)
        .navigationTitle("Photo Evidence")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: Binding(get: { pendingPhoto != nil }, set: { if !$0 { pendingPhoto = nil } })) {
            if let project = store.project(projectID) {
                linkSheet(project)
            }
        }
    }

    @State private var pendingPhoto: Data?
    @State private var linkQuery = ""

    private func linkSheet(_ project: JobProject) -> some View {
        let needle = linkQuery.trimmed.lowercased()
        let drops = project.drops.filter {
            needle.isEmpty || $0.code.lowercased().contains(needle) || $0.room.lowercased().contains(needle)
        }
        return NavigationStack {
            List {
                Button("Whole project") { commit(dropID: nil) }
                ForEach(drops) { drop in
                    Button("\(drop.code) · \(drop.room)") { commit(dropID: drop.id) }
                }
            }
            .searchable(text: $linkQuery, prompt: "Cable ID or room")
            .navigationTitle("Link photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { pendingPhoto = nil }
                }
            }
        }
    }

    private func commit(dropID: UUID?) {
        guard let data = pendingPhoto else { return }
        store.addPhoto(
            projectID: projectID,
            dropID: dropID,
            title: "Field evidence",
            category: category == "All" ? "Outlets" : category,
            data: data
        )
        linkQuery = ""
        pendingPhoto = nil
    }

    private func filtered(_ project: JobProject) -> [EvidencePhoto] {
        guard category != "All" else { return project.photos }
        return project.photos.filter { $0.category == category }
    }
}

struct QualityView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var store: AppStore
    var projectID: UUID
    @State private var floor = "All floors"

    private var project: JobProject? { store.project(projectID) }

    var body: some View {
        ScrollView {
            if let project {
                let drops = floor == "All floors" ? project.drops : project.drops.filter { $0.floor == floor }
                let total = drops.count
                let passed = drops.filter { $0.testStatus == .passed }.count
                let failedOnly = drops.filter { $0.testStatus == .failed }.count
                let retest = drops.filter { $0.testStatus == .retestRequired }.count
                let pending = drops.filter { $0.testStatus == .notTested }.count
                let tested = total - pending
                let fraction = total == 0 ? 0.0 : Double(tested) / Double(total)
                let installed = drops.filter { $0.installStatus == "Installed" }.count
                let installedPct = total == 0 ? 0 : Int((Double(installed) / Double(total) * 100).rounded())
                let floors = ["All floors"] + Array(Set(project.drops.map(\.floor))).sorted()
                VStack(alignment: .leading, spacing: 14) {
                    if project.isSample {
                        SampleNotice(compact: true)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Eyebrow(text: project.name.uppercased(), light: true)
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("\(Int((fraction * 100).rounded()))%")
                                .font(.system(size: 32, weight: .bold))
                            Text("Installation complete").font(.system(size: 13)).foregroundStyle(Color(hex: 0xB1C1CE))
                        }
                        GeometryReader { proxy in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color(hex: 0x385168))
                                Capsule().fill(Theme.passBar).frame(width: proxy.size.width * fraction)
                            }
                        }
                        .frame(height: 6)
                        Text("\(tested) of \(total) drops fully commissioned")
                            .font(.system(size: 11))
                            .foregroundStyle(Color(hex: 0x91A8BB))
                    }
                    .foregroundStyle(.white)
                    .padding(16)
                    .background(Theme.navy, in: RoundedRectangle(cornerRadius: 12))
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            metric("Total registered", total, nil, Theme.blue, icon: "cable.connector")
                            metric("Installed", installed, "\(installedPct)%", Color(hex: 0x8C9AA7))
                                .frame(maxWidth: 110)
                        }
                        HStack(spacing: 8) {
                            metric("Tested", tested, "\(Int((fraction * 100).rounded()))%", Color(hex: 0x8C9AA7))
                            metric("Passed", passed, percent(passed, total), Theme.passBar)
                            metric("Failed", failedOnly, "Needs action", Theme.fail)
                        }
                        metric("Not tested", pending, "Outstanding", Theme.pendingBar)
                    }
                    Text("Status distribution").font(.system(size: 16, weight: .bold))
                    HStack(spacing: 18) {
                        DonutChart(parts: [
                            (Theme.passBar, passed),
                            (Theme.fail, failedOnly),
                            (Theme.pendingBar, retest),
                            (Color(hex: 0xDFE4E7), pending),
                        ])
                        VStack(alignment: .leading, spacing: 8) {
                            legend(Theme.passBar, "Passed", passed)
                            legend(Theme.fail, "Failed", failedOnly)
                            legend(Theme.pendingBar, "Retest", retest)
                            legend(Color(hex: 0xDFE4E7), "Not tested", pending)
                        }
                    }
                    .padding(14)
                    .card()
                    Text("Work requiring attention").font(.system(size: 16, weight: .bold))
                    if failedOnly + retest == 0 && pending == 0 {
                        Text("Nothing outstanding. This job is ready for handover.")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.muted)
                    }
                    if failedOnly + retest > 0 {
                        attention("exclamationmark.triangle", Theme.fail, Theme.failFill, "\(failedOnly + retest) failed cable tests", "Open the register to repair or retest") {
                            router.open(.register(projectID))
                        }
                    }
                    if pending > 0 {
                        attention("clock", Theme.pending, Theme.pendingFill, "\(pending) drops not tested", "Still waiting on an instrument result") {
                            router.open(.register(projectID))
                        }
                    }
                    Menu {
                        ForEach(floors, id: \.self) { item in
                            Button(item) { floor = item }
                        }
                    } label: {
                        HStack {
                            Text(project.building.isEmpty ? "All buildings" : project.building)
                            Circle().fill(Color(hex: 0x71869A)).frame(width: 3, height: 3)
                            Text(floor)
                            Spacer()
                            Image(systemName: "line.3.horizontal.decrease")
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(12)
                        .background(Color(hex: 0x1B3046), in: RoundedRectangle(cornerRadius: 9))
                    }
                }
                .padding(17)
            }
        }
        .background(Theme.background)
        .navigationTitle("Project Quality")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func percent(_ value: Int, _ total: Int) -> String {
        guard total > 0 else { return "0%" }
        return "\(Int((Double(value) / Double(total) * 100).rounded()))%"
    }

    private func metric(_ label: String, _ value: Int, _ note: String?, _ accent: Color, icon: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 11)).foregroundStyle(Theme.muted)
            HStack {
                Text("\(value)").font(.system(size: 22, weight: .bold))
                Spacer()
                if let icon {
                    Image(systemName: icon).font(.system(size: 22)).foregroundStyle(Color(hex: 0x8BB8DF))
                }
            }
            if let note { Text(note).font(.system(size: 10)).foregroundStyle(Theme.muted) }
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Theme.line))
        .overlay(alignment: .top) { Rectangle().fill(accent).frame(height: 3) }
    }

    private func legend(_ color: Color, _ name: String, _ value: Int) -> some View {
        HStack {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 8, height: 8)
            Text(name).foregroundStyle(Theme.muted)
            Spacer()
            Text("\(value)").fontWeight(.bold)
        }
        .font(.system(size: 12))
    }

    private func attention(_ icon: String, _ tint: Color, _ fill: Color, _ title: String, _ subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                    .frame(width: 36, height: 36)
                    .background(fill, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.text)
                    Text(subtitle).font(.system(size: 11)).foregroundStyle(Theme.muted)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Theme.muted)
            }
            .padding(10)
            .card(radius: 10)
        }
        .buttonStyle(.plain)
    }
}

struct DonutChart: View {
    var parts: [(Color, Int)]
    private var total: Int { max(parts.map(\.1).reduce(0, +), 1) }

    var body: some View {
        ZStack {
            ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                Circle()
                    .trim(from: start(index), to: start(index) + CGFloat(part.1) / CGFloat(total))
                    .stroke(part.0, style: StrokeStyle(lineWidth: 14, lineCap: .butt))
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 0) {
                Text("\(parts.map(\.1).reduce(0, +))").font(.system(size: 18, weight: .bold))
                Text("drops").font(.system(size: 10)).foregroundStyle(Theme.muted)
            }
        }
        .frame(width: 108, height: 108)
    }

    private func start(_ index: Int) -> CGFloat {
        CGFloat(parts.prefix(index).map(\.1).reduce(0, +)) / CGFloat(total)
    }
}
