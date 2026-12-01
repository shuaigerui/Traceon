import SwiftUI

struct JobsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @State private var query = ""
    @State private var filter: JobFilter = .all
    @State private var sort: JobSort = .latest
    @State private var showSort = false

    private var visible: [JobProject] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var items = store.activeProjects.filter { project in
            guard project.matches(filter) else { return false }
            guard !needle.isEmpty else { return true }
            return [project.name, project.site, project.client, project.reference]
                .joined(separator: " ")
                .lowercased()
                .contains(needle)
        }
        switch sort {
        case .latest: items.sort { $0.updatedAt > $1.updatedAt }
        case .name: items.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case .progress: items.sort { $0.testedFraction > $1.testedFraction }
        }
        return items
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .bottom) {
                            VStack(alignment: .leading, spacing: 2) {
                                Eyebrow(text: "LATEST ACTIVITY")
                                Text("Active projects").font(.system(size: 22, weight: .bold))
                            }
                            Spacer()
                            Button { showSort = true } label: {
                                HStack(spacing: 4) {
                                    Text(sort.rawValue)
                                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
                                }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Color(hex: 0x596779))
                                .padding(.horizontal, 8)
                                .frame(height: 30)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line))
                            }
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 7) {
                                ForEach(JobFilter.allCases) { item in
                                    Button(item.rawValue) { filter = item }
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(filter == item ? Color.white : Color(hex: 0x657180))
                                        .padding(.horizontal, 12)
                                        .frame(height: 32)
                                        .background(filter == item ? Theme.blue : Color.white, in: Capsule())
                                        .overlay(Capsule().stroke(filter == item ? Theme.blue : Theme.line))
                                }
                            }
                        }
                        if store.projects.contains(where: \.isSample) {
                            SampleNotice()
                        }
                        if visible.isEmpty {
                            EmptyBlock(icon: "briefcase", title: "No jobs in this view", message: "Create an installation job or clear the filter.", action: "Create Job") {
                                router.open(.createJob)
                            }
                        } else {
                            ForEach(visible) { project in
                                ProjectCard(project: project) { open(project) }
                            }
                        }
                        if !store.completedProjects.isEmpty && filter == .all && query.isEmpty {
                            HStack {
                                Text("Recently completed").font(.system(size: 16, weight: .bold))
                                Spacer()
                            }
                            .padding(.top, 8)
                            ForEach(store.completedProjects) { project in
                                Button { open(project) } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundStyle(Theme.pass)
                                            .frame(width: 37, height: 37)
                                            .background(Theme.passFill, in: RoundedRectangle(cornerRadius: 9))
                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack(spacing: 6) {
                                                Text(project.name).font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.text).lineLimit(1)
                                                if project.isSample { SampleChip() }
                                            }
                                            Text("\(project.drops.count) drops · Completed \(Formatters.day.string(from: project.completedOn ?? project.updatedAt))")
                                                .font(.system(size: 11))
                                                .foregroundStyle(Theme.muted)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right").foregroundStyle(Theme.muted)
                                    }
                                    .padding(11)
                                    .card(radius: 12)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(17)
                    .padding(.bottom, 70)
                }
            }
            Button { router.open(.createJob) } label: {
                Label("Create Job", systemImage: "plus")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.navy)
                    .padding(.horizontal, 16)
                    .frame(height: 46)
                    .background(Theme.amber, in: Capsule())
                    .shadow(color: Theme.amber.opacity(0.35), radius: 8, y: 4)
            }
            .padding(.trailing, 17)
            .padding(.bottom, 16)
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Sort projects", isPresented: $showSort, titleVisibility: .visible) {
            ForEach(JobSort.allCases) { item in
                Button(item.rawValue) { sort = item }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Eyebrow(text: Formatters.headerText(), light: true)
                    Text("Installation Jobs")
                        .font(.system(size: 28, weight: .bold))
                        .tracking(-0.5)
                }
                Spacer()
                Button { router.tab = .account } label: {
                    ZStack(alignment: .bottomTrailing) {
                        Text(store.initials)
                            .font(.system(size: 12, weight: .heavy))
                            .frame(width: 38, height: 38)
                            .background(Color(hex: 0x29435D), in: Circle())
                            .overlay(Circle().stroke(Color(hex: 0x658098)))
                        Circle().fill(Color(hex: 0x59AA7D)).frame(width: 9, height: 9)
                            .overlay(Circle().stroke(Theme.navy, lineWidth: 2))
                    }
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                TextField("", text: $query, prompt: Text("Search jobs, sites or clients").foregroundColor(Color(hex: 0x9DB0C1)))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain)
                }
            }
            .font(.system(size: 14))
            .foregroundStyle(Color(hex: 0x9DB0C1))
            .padding(.horizontal, 11)
            .frame(height: 40)
            .background(Theme.search, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color(hex: 0x496177)))
            HStack {
                stat("\(store.activeProjects.count)", "Active")
                divider
                stat("\(store.failedTestCount)", "Failed tests")
                divider
                stat("\(store.handoverCount)", "Handover")
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 18)
        .background(Theme.navy.ignoresSafeArea(edges: .top))
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 20, weight: .bold))
            Text(label).font(.system(size: 11)).foregroundStyle(Color(hex: 0x9CB0C1))
        }
        .frame(maxWidth: .infinity)
    }

    private var divider: some View {
        Rectangle().fill(Color(hex: 0x415971)).frame(width: 1, height: 28)
    }

    private func open(_ project: JobProject) {
        router.selectedProjectID = project.id
        if project.name.contains("Building A") {
            router.open(.quality(project.id))
        } else {
            router.open(.register(project.id))
        }
    }
}

private struct ProjectCard: View {
    var project: JobProject
    var onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "cable.connector")
                        .foregroundStyle(Theme.blue)
                        .frame(width: 37, height: 37)
                        .background(Color(hex: 0xE5F0FA), in: RoundedRectangle(cornerRadius: 9))
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(project.name).font(.system(size: 14, weight: .bold)).lineLimit(1)
                            if project.isSample { SampleChip() }
                        }
                        Text(project.site).font(.system(size: 12)).foregroundStyle(Theme.muted).lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Theme.muted)
                }
                HStack {
                    Text(project.client).font(.system(size: 12)).foregroundStyle(Theme.muted)
                    Spacer()
                    StatusBadge(text: project.statusText, tone: project.statusTone)
                }
                HStack {
                    Text("\(project.testedCount) of \(project.drops.count) drops tested")
                    Spacer()
                    Text("\(Int((project.testedFraction * 100).rounded()))%")
                        .fontWeight(.bold)
                        .foregroundStyle(Theme.text)
                }
                .font(.system(size: 12))
                .foregroundStyle(Theme.muted)
                GeometryReader { proxy in
                    HStack(spacing: 2) {
                        bar(Theme.passBar, CGFloat(project.passCount), proxy.size.width)
                        bar(Theme.fail, CGFloat(project.failCount), proxy.size.width)
                        bar(Theme.pendingBar, CGFloat(project.pendingCount), proxy.size.width)
                    }
                }
                .frame(height: 5)
                .background(Color(hex: 0xE6EAEE), in: Capsule())
                HStack(spacing: 14) {
                    count(project.passCount, "Passed", Theme.pass)
                    count(project.failCount, "Failed", Theme.fail)
                    count(project.pendingCount, "Pending", Theme.text)
                }
                .font(.system(size: 11))
                .foregroundStyle(Theme.muted)
            }
            .padding(13)
            .card()
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.text)
    }

    private func bar(_ color: Color, _ count: CGFloat, _ width: CGFloat) -> some View {
        let total = CGFloat(max(project.drops.count, 1))
        return color.frame(width: max(0, width * count / total))
    }

    private func count(_ value: Int, _ label: String, _ color: Color) -> some View {
        HStack(spacing: 3) {
            Text("\(value)").fontWeight(.bold).foregroundStyle(color)
            Text(label)
        }
    }
}

struct CreateJobView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @State private var name = ""
    @State private var client = ""
    @State private var reference = ""
    @State private var site = ""
    @State private var address = ""
    @State private var building = ""
    @State private var notes = ""
    @State private var tried = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                InfoBanner(icon: "bolt.fill", title: "Offline ready", message: "This job will be saved securely on this device.")
                FormSection(eyebrow: "PROJECT INFORMATION") {
                    FormField(label: "Project name *", text: $name, placeholder: "e.g. East Wing Cabling Upgrade", error: tried && name.trimmed.isEmpty ? "Project name is required" : nil)
                    FormField(label: "Client / contractor *", text: $client, placeholder: "Company name", error: tried && client.trimmed.isEmpty ? "Client is required" : nil)
                    FormField(label: "Project reference", text: $reference, placeholder: "e.g. WO-2024-1187")
                }
                FormSection(eyebrow: "SITE") {
                    FormField(label: "Site name *", text: $site, placeholder: "Building or facility", error: tried && site.trimmed.isEmpty ? "Site name is required" : nil)
                    FormField(label: "Site address *", text: $address, placeholder: "Street address", error: tried && address.trimmed.isEmpty ? "Address is required" : nil)
                    FormField(label: "Building or floor", text: $building, placeholder: "e.g. Building B, Level 3")
                }
                FormSection(eyebrow: "INSTALLATION") {
                    HStack(spacing: 10) {
                        readOnly("Installation date", Formatters.dayYear.string(from: .now))
                        readOnly("Technician", store.technician)
                    }
                    FormField(label: "Notes", text: $notes, placeholder: "Scope, access instructions, or site details", optional: true, axis: .vertical)
                }
                PrimaryButton(title: "Create Job") { submit() }
            }
            .padding(17)
        }
        .background(Theme.background)
        .navigationTitle("New Installation Job")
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

    private func submit() {
        tried = true
        guard !name.trimmed.isEmpty, !client.trimmed.isEmpty, !site.trimmed.isEmpty, !address.trimmed.isEmpty else { return }
        let id = store.createProject(
            name: name.trimmed,
            client: client.trimmed,
            reference: reference.trimmed,
            site: site.trimmed,
            address: address.trimmed,
            building: building.trimmed,
            notes: notes.trimmed
        )
        router.selectedProjectID = id
        router.replaceTop(with: .register(id))
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
