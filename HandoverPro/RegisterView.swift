import SwiftUI

struct FieldLogView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    var body: some View {
        if let id = router.selectedProjectID ?? store.activeProjects.first?.id ?? store.projects.first?.id {
            RegisterView(projectID: id, showsBack: false)
        } else {
            VStack(spacing: 14) {
                EmptyBlock(icon: "cable.connector", title: "No field log yet", message: "Create an installation job, then register the first cable drop.", action: "Create Job") {
                    router.tab = .jobs
                    router.open(.createJob, on: .jobs)
                }
                .padding(20)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .navigationTitle("Field Log")
        }
    }
}

struct RegisterView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    var projectID: UUID
    var showsBack = true
    @State private var query = ""
    @State private var layoutGrid = false
    @State private var sort: RegisterSort = .room
    @State private var floor = "All floors"
    @State private var status = "All test status"
    @State private var showScan = false
    @State private var scanMessage: String?

    private var project: JobProject? { store.project(projectID) }

    private var floors: [String] {
        guard let project else { return ["All floors"] }
        return ["All floors"] + Array(Set(project.drops.map(\.floor))).sorted()
    }

    private var drops: [CableDrop] {
        guard let project else { return [] }
        let needle = query.trimmed.lowercased()
        var items = project.drops.filter { drop in
            if floor != "All floors" && drop.floor != floor { return false }
            if status == "Passed" && drop.testStatus != .passed { return false }
            if status == "Failed" && drop.testStatus != .failed && drop.testStatus != .retestRequired { return false }
            if status == "Not tested" && drop.testStatus != .notTested { return false }
            guard !needle.isEmpty else { return true }
            return [drop.code, drop.room, drop.outlet, drop.panel].joined(separator: " ").lowercased().contains(needle)
        }
        switch sort {
        case .room: items.sort { $0.room < $1.room }
        case .cableID: items.sort { $0.code < $1.code }
        case .status: items.sort { $0.testStatus.rawValue < $1.testStatus.rawValue }
        }
        return items
    }

    var body: some View {
        Group {
            if let project {
                content(project)
            } else {
                Text("This job is no longer on the device.")
                    .foregroundStyle(Theme.muted)
            }
        }
        .background(Theme.background)
        .navigationTitle("Cable Drop Register")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(!showsBack)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Sort", selection: $sort) {
                        ForEach(RegisterSort.allCases) { Text($0.rawValue).tag($0) }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
            }
        }
        .sheet(isPresented: $showScan) {
            QRScannerSheet { code in
                openCode(code)
            }
        }
        .alert("Cable ID", isPresented: Binding(get: { scanMessage != nil }, set: { if !$0 { scanMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(scanMessage ?? "")
        }
    }

    private func content(_ project: JobProject) -> some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(project.name.uppercased())
                        .font(.system(size: 10, weight: .heavy))
                        .tracking(0.8)
                        .foregroundStyle(Color(hex: 0x9FB1C2))
                    HStack(spacing: 8) {
                        Text("\(project.drops.count) drops").fontWeight(.bold)
                        Text("•").foregroundStyle(Color(hex: 0x71869A))
                        Text("\(Int((project.testedFraction * 100).rounded()))% tested").fontWeight(.bold)
                        Spacer()
                        if project.failCount > 0 {
                            StatusBadge(text: "\(project.failCount) failed", tone: .fail)
                        }
                    }
                    .font(.system(size: 12))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 17)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.navy)
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if project.isSample {
                            SampleNotice()
                        }
                        HStack(spacing: 8) {
                            HStack(spacing: 7) {
                                Image(systemName: "magnifyingglass")
                                TextField("Search ID or room", text: $query)
                            }
                            .font(.system(size: 13))
                            .foregroundStyle(Color(hex: 0x7C8793))
                            .padding(.horizontal, 10)
                            .frame(height: 40)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 9))
                            .overlay(RoundedRectangle(cornerRadius: 9).stroke(Theme.line))
                            Menu {
                                ForEach(floors, id: \.self) { item in
                                    Button(item) { floor = item }
                                }
                                Divider()
                                Button("All test status") { status = "All test status" }
                                Button("Passed") { status = "Passed" }
                                Button("Failed") { status = "Failed" }
                                Button("Not tested") { status = "Not tested" }
                            } label: {
                                Image(systemName: "line.3.horizontal.decrease")
                                    .frame(width: 40, height: 40)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 9))
                                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(Theme.line))
                            }
                            Button { layoutGrid.toggle() } label: {
                                Image(systemName: layoutGrid ? "list.bullet" : "square.grid.2x2")
                                    .frame(width: 40, height: 40)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 9))
                                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(Theme.line))
                            }
                        }
                        .foregroundStyle(Color(hex: 0x546475))
                        HStack(spacing: 8) {
                            action("plus", "Add drop") { router.open(.addDrop(projectID)) }
                            action("square.grid.2x2", "Bulk create") { router.open(.bulkCreate(projectID)) }
                            action("qrcode.viewfinder", "Scan QR") { showScan = true }
                        }
                        HStack(spacing: 6) {
                            filterPill(floor)
                            filterPill(status)
                            Spacer()
                            if floor != "All floors" || status != "All test status" {
                                Button("Clear") {
                                    floor = "All floors"
                                    status = "All test status"
                                }
                                .font(.system(size: 12, weight: .bold))
                            }
                        }
                        .foregroundStyle(Theme.blue)
                        HStack {
                            Eyebrow(text: "CABLE DROPS · \(drops.count) OF \(project.drops.count)")
                            Spacer()
                            Text(sort == .room ? "Room ↑" : sort.rawValue)
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.muted)
                        }
                        if project.drops.isEmpty {
                            EmptyBlock(icon: "cable.connector", title: "No cable drops yet", message: "Register the first installed connection or bulk-create a numbered run.", action: "Add first drop") {
                                router.open(.addDrop(projectID))
                            }
                        } else if drops.isEmpty {
                            EmptyBlock(icon: "magnifyingglass", title: "No matching drops", message: "Try another cable ID, room, floor, or test status.", action: "Clear filters") {
                                query = ""
                                floor = "All floors"
                                status = "All test status"
                            }
                        } else if layoutGrid {
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                                ForEach(drops) { drop in
                                    DropRow(drop: drop, grid: true) { open(drop) }
                                }
                            }
                        } else {
                            LazyVStack(spacing: 0) {
                                ForEach(drops) { drop in
                                    DropRow(drop: drop, grid: false) { open(drop) }
                                }
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 11).stroke(Theme.line))
                        }
                    }
                    .padding(17)
                    .padding(.bottom, 70)
                }
            }
            Button { router.open(.addDrop(projectID)) } label: {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.navy)
                    .frame(width: 48, height: 48)
                    .background(Theme.amber, in: Circle())
                    .shadow(color: Theme.amber.opacity(0.35), radius: 8, y: 4)
            }
            .padding(.trailing, 17)
            .padding(.bottom, 16)
        }
    }

    private func action(_ icon: String, _ title: String, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(Theme.blue)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line))
        }
        .buttonStyle(.plain)
    }

    private func filterPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Color(hex: 0x475A6C))
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color(hex: 0xE5ECF2), in: Capsule())
    }

    private func open(_ drop: CableDrop) {
        router.selectedProjectID = projectID
        router.open(.drop(projectID, drop.id))
    }

    private func openCode(_ raw: String) {
        let code = raw.trimmed.uppercased()
        guard let drop = project?.drops.first(where: { $0.code.caseInsensitiveCompare(code) == .orderedSame || code.contains($0.code) }) else {
            scanMessage = "No drop matches \(raw.trimmed)."
            return
        }
        open(drop)
    }
}

private struct DropRow: View {
    var drop: CableDrop
    var grid: Bool
    var onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            if grid {
                VStack(alignment: .leading, spacing: 8) {
                    CableBadge(code: drop.code)
                    Text(drop.room).font(.system(size: 13, weight: .bold))
                    Text("\(drop.outlet) · \(drop.panelPort)")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                    StatusBadge(text: drop.testStatus.title, tone: drop.testStatus.tone)
                }
                .padding(10)
                .frame(maxWidth: .infinity, minHeight: 118, alignment: .leading)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line))
            } else {
                HStack(spacing: 9) {
                    CableBadge(code: drop.code)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(drop.room).font(.system(size: 13, weight: .bold))
                        Text("\(drop.outlet) · \(drop.panelPort)")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    StatusBadge(text: drop.testStatus.title, tone: drop.testStatus.tone)
                    Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Theme.muted)
                }
                .padding(.horizontal, 10)
                .frame(minHeight: 67)
                .background(Color.white)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.text)
    }
}

struct AddDropView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    var projectID: UUID
    @State private var code = ""
    @State private var floor = "Level 2"
    @State private var room = ""
    @State private var outlet = ""
    @State private var outletType = "Wall jack"
    @State private var panel = "PP-01"
    @State private var port = ""
    @State private var category = "Cat6 UTP"
    @State private var destination = "Main Comms Room"
    @State private var install = "Installed"
    @State private var another = false
    @State private var tried = false
    @State private var editingCode = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("NEXT CABLE ID")
                            .font(.system(size: 10, weight: .heavy))
                            .tracking(1)
                            .foregroundStyle(Color(hex: 0x96AEC3))
                        Text(code).font(.system(size: 28, weight: .bold, design: .monospaced))
                    }
                    Spacer()
                    Button("Change") { editingCode = true }
                        .font(.system(size: 12, weight: .bold))
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(Color(hex: 0x203A54), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: 0x577087)))
                }
                .foregroundStyle(.white)
                .padding(14)
                .background(Theme.navy, in: RoundedRectangle(cornerRadius: 12))
                FormSection(eyebrow: "PHYSICAL LOCATION") {
                    HStack(spacing: 10) {
                        FormField(label: "Building / floor *", text: $floor, placeholder: "Level 2", error: tried && floor.trimmed.isEmpty ? "Required" : nil)
                        FormField(label: "Room *", text: $room, placeholder: "e.g. Office 204", error: tried && room.trimmed.isEmpty ? "Required" : nil)
                    }
                    FormField(label: "Outlet label *", text: $outlet, placeholder: "e.g. Wall Jack A", error: tried && outlet.trimmed.isEmpty ? "Required" : nil)
                    SelectField(label: "Outlet type", value: $outletType, options: AppCopy.outletTypes)
                }
                FormSection(eyebrow: "TERMINATION") {
                    HStack(spacing: 10) {
                        FormField(label: "Patch panel *", text: $panel, error: tried && panel.trimmed.isEmpty ? "Required" : nil)
                        FormField(label: "Port *", text: $port, error: tried && port.trimmed.isEmpty ? "Required" : nil)
                    }
                    SelectField(label: "Cable category", value: $category, options: AppCopy.categories)
                    FormField(label: "Destination", text: $destination)
                }
                FormSection(eyebrow: "INSTALLATION STATUS") {
                    SegmentChips(options: AppCopy.installStates, selection: $install)
                }
                Toggle(isOn: $another) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Create another after saving").font(.system(size: 13, weight: .bold))
                        Text("Continue the numbered cable run").font(.system(size: 11)).foregroundStyle(Theme.muted)
                    }
                }
                .tint(Theme.blue)
                .padding(12)
                .card(radius: 11)
                PrimaryButton(title: "Save Cable Drop") { save() }
            }
            .padding(17)
        }
        .background(Theme.background)
        .navigationTitle("Add Cable Drop")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if code.isEmpty { prepareNext() }
        }
        .alert("Cable ID", isPresented: $editingCode) {
            TextField("CD-026", text: $code)
            Button("Done") { code = code.trimmed.uppercased() }
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func prepareNext() {
        code = store.nextCode(in: projectID)
        let digits = code.filter(\.isNumber)
        port = String(Int(digits) ?? 1)
        category = store.cableCategory
    }

    private func save() {
        tried = true
        guard !floor.trimmed.isEmpty, !room.trimmed.isEmpty, !outlet.trimmed.isEmpty, !panel.trimmed.isEmpty, !port.trimmed.isEmpty else { return }
        let drop = CableDrop(
            code: code.trimmed.isEmpty ? store.nextCode(in: projectID) : code.trimmed.uppercased(),
            floor: floor.trimmed,
            room: room.trimmed,
            outlet: outlet.trimmed,
            outletType: outletType,
            panel: panel.trimmed,
            port: port.trimmed,
            category: category,
            destination: destination.trimmed,
            installStatus: install,
            testStatus: .notTested,
            events: [TimelineEvent(date: .now, title: "Cable registered", detail: "\(panel.trimmed) / Port \(port.trimmed) → \(room.trimmed)", tone: .neutral)]
        )
        store.addDrop(drop, to: projectID)
        if another {
            room = ""
            outlet = ""
            tried = false
            prepareNext()
        } else {
            dismiss()
        }
    }
}

struct BulkCreateView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    var projectID: UUID
    @State private var count = "10"
    @State private var floor = "Level 2"
    @State private var roomPrefix = "Office"
    @State private var panel = "PP-01"
    @State private var category = "Cat6 UTP"
    @State private var destination = "Main Comms Room"
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                InfoBanner(icon: "square.grid.2x2", title: "Numbered run", message: "Creates the next cable IDs in order. Each drop starts as not tested.")
                FormSection(eyebrow: "RUN") {
                    FormField(label: "How many drops *", text: $count, placeholder: "10")
                    FormField(label: "Floor *", text: $floor, placeholder: "Level 2")
                    FormField(label: "Room prefix", text: $roomPrefix, placeholder: "Office")
                    FormField(label: "Patch panel", text: $panel, placeholder: "PP-01")
                    SelectField(label: "Cable category", value: $category, options: AppCopy.categories)
                    FormField(label: "Destination", text: $destination)
                }
                if let error {
                    Text(error).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.fail)
                }
                PrimaryButton(title: "Create Drops") { save() }
            }
            .padding(17)
        }
        .background(Theme.background)
        .navigationTitle("Bulk Create")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
    }

    private func save() {
        guard let amount = Int(count.trimmed), (1...200).contains(amount) else {
            error = "Enter a count from 1 to 200."
            return
        }
        guard !floor.trimmed.isEmpty else {
            error = "Floor is required."
            return
        }
        let start = Int(store.nextCode(in: projectID).filter(\.isNumber)) ?? 1
        let prefix = roomPrefix.trimmed.isEmpty ? "Room" : roomPrefix.trimmed
        let drops = (0..<amount).map { offset in
            let number = start + offset
            return CableDrop(
                code: String(format: "CD-%03d", number),
                floor: floor.trimmed,
                room: "\(prefix) \(number)",
                outlet: "Wall Jack A",
                outletType: "Wall jack",
                panel: panel.trimmed.isEmpty ? "PP-01" : panel.trimmed,
                port: "\(number)",
                category: category,
                destination: destination.trimmed,
                installStatus: "Planned",
                testStatus: .notTested
            )
        }
        store.addDrops(drops, to: projectID)
        dismiss()
    }
}
