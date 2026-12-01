import SwiftUI

struct TestResultSheet: View {
    var test: TestEntry
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        StatusBadge(text: test.result, tone: test.result == "Pass" ? .pass : test.result == "Fail" ? .fail : .pending)
                        Spacer()
                        Text(Formatters.stamp.string(from: test.date)).font(.system(size: 12)).foregroundStyle(Theme.muted)
                    }
                    Text("\(test.manufacturer) \(test.model)").font(.system(size: 20, weight: .bold))
                    Text("\(test.testType) · \(test.technician)").font(.system(size: 13)).foregroundStyle(Theme.muted)
                    if !test.serial.isEmpty {
                        labeled("Serial", test.serial)
                    }
                    ForEach(test.measurements) { measurement in
                        labeled(measurement.name, measurement.unit.isEmpty ? measurement.value : "\(measurement.value) \(measurement.unit)")
                    }
                    if !test.notes.isEmpty {
                        labeled("Notes", test.notes)
                    }
                    if let name = test.attachmentName {
                        ShareLink(item: AppStore.attachmentURL(name)) {
                            Label("Open test report attachment", systemImage: "paperclip")
                                .font(.system(size: 14, weight: .bold))
                        }
                    }
                }
                .padding(20)
            }
            .background(Theme.background)
            .navigationTitle(test.isRetest ? "Retest" : "Test result")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.muted)
            Text(value).font(.system(size: 15))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .card(radius: 10)
    }
}

struct DropDetailView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    var projectID: UUID
    var dropID: UUID
    @State private var tab = "Timeline"
    @State private var selectedTest: TestEntry?

    private var project: JobProject? { store.project(projectID) }
    private var drop: CableDrop? { store.drop(projectID, dropID) }

    var body: some View {
        Group {
            if let project, let drop {
                detail(project, drop)
            } else {
                Text("This cable drop is no longer on the device.")
                    .foregroundStyle(Theme.muted)
            }
        }
        .background(Theme.background)
        .navigationTitle("Cable Drop")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedTest) { test in
            TestResultSheet(test: test)
        }
    }

    private func detail(_ project: JobProject, _ drop: CableDrop) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Eyebrow(text: "CABLE DROP", light: true)
                            Text(drop.code)
                                .font(.system(size: 30, weight: .bold, design: .monospaced))
                            Text("\(drop.category) · \(drop.floor)")
                                .font(.system(size: 12))
                                .foregroundStyle(Color(hex: 0xA7B7C6))
                        }
                        Spacer()
                        StatusBadge(text: heroStatus(drop), tone: drop.testStatus.tone)
                    }
                    HStack(spacing: 8) {
                        endpoint("cable.connector", drop.panelPort, "Main Comms")
                        Rectangle().fill(Color(hex: 0x4F8CC5)).frame(height: 2)
                            .overlay(Circle().fill(Theme.amber).frame(width: 8, height: 8))
                        endpoint("mappin", drop.outlet, drop.room)
                    }
                }
                .foregroundStyle(.white)
                .padding(18)
                .background(Theme.navy)
                if project.isSample {
                    SampleNotice(compact: true)
                        .padding(.horizontal, 17)
                }
                HStack(spacing: 8) {
                    quick("bolt.fill", "Record test") { router.open(.recordTest(projectID, dropID)) }
                    quick("camera", "Add photo") { router.open(.photos(projectID)) }
                    quick("exclamationmark.triangle", "Defect") { router.open(.defect(projectID, dropID)) }
                }
                .padding(.horizontal, 17)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(["Timeline", "Installation", "Tests", "Photos", "Changes"], id: \.self) { name in
                            Button(name) { tab = name }
                                .font(.system(size: 13, weight: tab == name ? .heavy : .medium))
                                .foregroundStyle(tab == name ? Theme.blue : Theme.muted)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .overlay(alignment: .bottom) {
                                    if tab == name { Rectangle().fill(Theme.blue).frame(height: 2) }
                                }
                        }
                    }
                    .padding(.horizontal, 12)
                }
                .background(Theme.background)
                Group {
                    switch tab {
                    case "Installation": installation(drop)
                    case "Tests": tests(drop)
                    case "Photos": photos(project, drop)
                    case "Changes": changes(drop)
                    default: timeline(drop)
                    }
                }
                .padding(.horizontal, 17)
                .padding(.bottom, 24)
            }
        }
    }

    private func heroStatus(_ drop: CableDrop) -> String {
        if drop.testStatus == .passed, drop.tests.contains(where: \.isRetest) { return "Passed after retest" }
        return drop.testStatus.title
    }

    private func endpoint(_ icon: String, _ title: String, _ subtitle: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 12))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 11, weight: .bold)).lineLimit(1)
                Text(subtitle).font(.system(size: 9)).foregroundStyle(Color(hex: 0x92A8BB)).lineLimit(1)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: 0x203A53), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: 0x49637C)))
    }

    private func quick(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(Theme.blue)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(Theme.line))
        }
        .buttonStyle(.plain)
    }

    private func timeline(_ drop: CableDrop) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Auditable evidence history · Original records retained", systemImage: "lock")
                .font(.system(size: 11))
                .foregroundStyle(Theme.muted)
            if drop.events.isEmpty {
                Text("No events yet. Record a test or add a photo to start the history.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 8)
            }
            ForEach(drop.events) { event in
                HStack(alignment: .top, spacing: 10) {
                    Circle()
                        .fill(Theme.toneColor(event.tone))
                        .frame(width: 18, height: 18)
                        .overlay {
                            Image(systemName: event.tone == .pass ? "checkmark" : event.tone == .fail ? "xmark" : "circle.fill")
                                .font(.system(size: event.tone == .neutral || event.tone == .blue ? 6 : 9, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Formatters.time.string(from: event.date)).font(.system(size: 12, weight: .heavy))
                        Text(Formatters.day.string(from: event.date)).font(.system(size: 10)).foregroundStyle(Theme.muted)
                    }
                    .frame(width: 52, alignment: .leading)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(event.title).font(.system(size: 13, weight: .bold))
                        Text(event.detail).font(.system(size: 12)).foregroundStyle(Theme.muted)
                    }
                }
                .padding(.vertical, 6)
            }
        }
    }

    private func installation(_ drop: CableDrop) -> some View {
        VStack(spacing: 0) {
            row("Building / floor", drop.floor)
            row("Room", drop.room)
            row("Outlet", drop.outlet)
            row("Outlet type", drop.outletType)
            row("Patch panel", drop.panelPort)
            row("Cable category", drop.category)
            row("Destination", drop.destination)
            row("Install status", drop.installStatus)
        }
        .card(radius: 11)
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(Theme.muted)
            Spacer()
            Text(value).fontWeight(.semibold).multilineTextAlignment(.trailing)
        }
        .font(.system(size: 13))
        .padding(12)
        .background(Color.white)
        .overlay(alignment: .bottom) { Rectangle().fill(Color(hex: 0xEDF0F2)).frame(height: 1) }
    }

    private func tests(_ drop: CableDrop) -> some View {
        VStack(spacing: 10) {
            if drop.tests.isEmpty {
                EmptyBlock(icon: "bolt", title: "No test recorded", message: "Results are typed from the instrument display. This app does not test the cable.", action: "Record test") {
                    router.open(.recordTest(projectID, dropID))
                }
            }
            ForEach(drop.tests) { test in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        StatusBadge(text: test.result, tone: test.result == "Pass" ? .pass : test.result == "Fail" ? .fail : .pending)
                        Spacer()
                        Text((test.isRetest ? "Retest · " : "") + Formatters.stamp.string(from: test.date))
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.muted)
                    }
                    Text("\(test.manufacturer) \(test.model)").font(.system(size: 16, weight: .bold))
                    Text("Manual technician entry · \(test.testType)").font(.system(size: 12)).foregroundStyle(Theme.muted)
                    if !test.notes.isEmpty {
                        Text(test.notes).font(.system(size: 12)).foregroundStyle(Theme.text)
                    }
                    Button { selectedTest = test } label: {
                        HStack {
                            Text("View recorded result")
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                        .font(.system(size: 13, weight: .bold))
                    }
                    .padding(.top, 4)
                }
                .padding(14)
                .card()
            }
        }
    }

    private func photos(_ project: JobProject, _ drop: CableDrop) -> some View {
        let items = project.photos.filter { $0.dropID == drop.id }
        return VStack(spacing: 10) {
            if items.isEmpty {
                EmptyBlock(icon: "camera", title: "No photos on \(drop.code)", message: "Installation and repair photos stay attached to this cable record.", action: "Open photo gallery") {
                    router.open(.photos(projectID))
                }
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                    ForEach(items) { photo in
                        photoCard(photo)
                    }
                }
            }
        }
    }

    private func photoCard(_ photo: EvidencePhoto) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PhotoArtwork(photo: photo)
            Text(photo.title).font(.system(size: 12, weight: .bold)).padding(.horizontal, 8)
            Text("\(Formatters.stamp.string(from: photo.created)) · \(photo.author)")
                .font(.system(size: 10))
                .foregroundStyle(Theme.muted)
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
        }
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func changes(_ drop: CableDrop) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if drop.events.isEmpty {
                Text("No change records.").foregroundStyle(Theme.muted).padding(12)
            }
            ForEach(drop.events) { event in
                VStack(alignment: .leading, spacing: 3) {
                    Text(event.title).font(.system(size: 13, weight: .bold))
                    Text("\(Formatters.stamp.string(from: event.date)) · \(event.detail)")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color.white)
                .overlay(alignment: .bottom) { Rectangle().fill(Color(hex: 0xEDF0F2)).frame(height: 1) }
            }
        }
        .card(radius: 11)
    }
}
