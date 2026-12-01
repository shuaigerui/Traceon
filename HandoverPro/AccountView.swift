import AuthenticationServices
import SwiftUI

struct AccountView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @State private var confirmDelete = false
    @State private var authError: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                ZStack(alignment: .bottomTrailing) {
                    Text(store.initials)
                        .font(.system(size: 18, weight: .heavy))
                        .frame(width: 56, height: 56)
                        .background(Color(hex: 0x2B4A67), in: Circle())
                        .overlay(Circle().stroke(Color(hex: 0x58728A)))
                    Circle().fill(Color(hex: 0x59AA7D)).frame(width: 10, height: 10)
                        .overlay(Circle().stroke(Theme.navy, lineWidth: 2))
                }
                VStack(alignment: .leading, spacing: 3) {
                    Eyebrow(text: store.signedIn ? "SIGNED IN" : "GUEST MODE", light: true)
                    Text(store.technician).font(.system(size: 22, weight: .bold))
                    Text(store.signedIn ? "Sign in with Apple on this iPhone" : "Data stored locally on this iPhone")
                        .font(.system(size: 12))
                        .foregroundStyle(Color(hex: 0xA0B3C4))
                }
                Spacer()
            }
            .foregroundStyle(.white)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.navy.ignoresSafeArea(edges: .top))
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if store.usesExampleProfile {
                        SampleNotice(compact: true, message: "James Taylor and Relay Electrical Services are example profile details for review, not a real account.")
                    }
                    if !store.signedIn {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "person")
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Protect and sync your work").font(.system(size: 13, weight: .bold))
                                    Text("Sign in with Apple to put your name on the field profile. Jobs stay on this device.")
                                        .font(.system(size: 11))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            SignInWithAppleButton(.continue) { request in
                                request.requestedScopes = [.fullName]
                            } onCompletion: { result in
                                if case .success(let authorization) = result {
                                    let credential = authorization.credential as? ASAuthorizationAppleIDCredential
                                    let name = [credential?.fullName?.givenName, credential?.fullName?.familyName].compactMap { $0 }.joined(separator: " ")
                                    store.enterSignedIn(name: name.isEmpty ? nil : name)
                                } else {
                                    authError = "Apple didn’t complete sign-in. Guest records stay on this device."
                                }
                            }
                            .signInWithAppleButtonStyle(.white)
                            .frame(height: 40)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .foregroundStyle(Color(hex: 0x285E8C))
                        .padding(12)
                        .background(Color(hex: 0xE8F1F9), in: RoundedRectangle(cornerRadius: 10))
                    }
                    // v1: credit balance and the credit store return in the next version.
                    // Button { router.open(.credits) } label: {
                    //     HStack {
                    //         Label("Credit balance", systemImage: "bolt.fill")
                    //         Spacer()
                    //         Text("\(store.credits)").font(.system(size: 20, weight: .bold))
                    //         Image(systemName: "chevron.right")
                    //     }
                    //     .foregroundStyle(Color(hex: 0x7E5722))
                    //     .padding(12)
                    //     .background(Color(hex: 0xFFF7E8), in: RoundedRectangle(cornerRadius: 10))
                    //     .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0xE5D3B0)))
                    // }
                    // .buttonStyle(.plain)
                    settings("FIELD PROFILE", rows: [
                        ("person", "Technician profile", store.technician, .profile),
                        ("cable.connector", "Default cable category", store.cableCategory, .cableDefault),
                        ("gearshape", "Units & date", store.units, .units),
                    ])
                    settings("DATA & SUPPORT", rows: [
                        ("envelope", "Feedback", "", .help),
                        ("lock", "Privacy Policy", "", .privacy),
                        ("doc.text", "Terms of Service", "", .terms),
                    ])
                    Button("Delete account & local data", role: .destructive) { confirmDelete = true }
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .foregroundStyle(Theme.fail)
                        .background(Color(hex: 0xFFFAFA), in: RoundedRectangle(cornerRadius: 9))
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color(hex: 0xE1C6C7)))
                    Text("Cable Handover Pro · 1.0")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity)
                }
                .padding(17)
            }
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Delete local data?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete jobs, photos and reports", role: .destructive) {
                store.eraseAll()
                router.reset()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes installation records stored on this iPhone.")
        }
        .alert("Sign in with Apple", isPresented: Binding(get: { authError != nil }, set: { if !$0 { authError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(authError ?? "")
        }
    }

    private func settings(_ title: String, rows: [(String, String, String, AppRoute?)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: title)
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    Button {
                        switch row.3 {
                        case .privacy:
                            ExternalBrowser.openPage(["link": HelpText.privacyURL])
                        case .terms:
                            ExternalBrowser.openPage(["link": HelpText.termsURL])
                        case let route?:
                            router.open(route)
                        case nil:
                            break
                        }
                    } label: {
                        rowLabel(row.0, row.1, row.2)
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line))
        }
    }

    private func rowLabel(_ icon: String, _ title: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).frame(width: 22).foregroundStyle(Color(hex: 0x526372))
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.text)
            Spacer()
            Text(value).font(.system(size: 12)).foregroundStyle(Theme.muted).lineLimit(1)
            Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
        .contentShape(Rectangle())
    }
}

struct CreditsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("AVAILABLE BALANCE")
                        .font(.system(size: 11, weight: .heavy))
                        .tracking(1)
                        .foregroundStyle(Color(hex: 0x9EB2C3))
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(store.credits)").font(.system(size: 42, weight: .bold))
                        Text("credits").foregroundStyle(Color(hex: 0x9EB2C3))
                        Spacer()
                        Image(systemName: "bolt.fill").font(.system(size: 32)).foregroundStyle(Theme.amber)
                    }
                    Button { router.open(.store) } label: {
                        Label("Get credits", systemImage: "chevron.right")
                            .font(.system(size: 13, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(Color(hex: 0x26435E), in: RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: 0x4D677E)))
                    }
                    .buttonStyle(.plain)
                }
                .foregroundStyle(.white)
                .padding(18)
                .background(Theme.navy, in: RoundedRectangle(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 8) {
                    Eyebrow(text: "INCLUDED FREE")
                    free("1 or more active projects on this device")
                    free("Cable drops, tests, defects and photos")
                    free("Project status dashboard")
                    free("Viewing or editing never spends credits")
                }
                .foregroundStyle(Color(hex: 0x34765D))
                .padding(14)
                .background(Color(hex: 0xE8F3EE), in: RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color(hex: 0xC7DED3)))
                Eyebrow(text: "CREDIT OPERATIONS")
                VStack(spacing: 0) {
                    cost("doc.text", ExportKind.pdfHandover.title, ExportKind.pdfHandover.detail, ExportKind.pdfHandover.creditCost)
                    cost("tablecells", ExportKind.csvRegister.title, ExportKind.csvRegister.detail, ExportKind.csvRegister.creditCost)
                    cost("chart.bar.doc.horizontal", ExportKind.multiProject.title, ExportKind.multiProject.detail, ExportKind.multiProject.creditCost)
                    cost("cable.connector", ExportKind.labelSheet.title, ExportKind.labelSheet.detail, ExportKind.labelSheet.creditCost)
                }
                .background(Color.white, in: RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(Theme.line))
                InfoBanner(icon: "info.circle", title: "Credits are always transparent", message: "Never charged for viewing, editing, cancelling, opening an existing report, or a failed generation.")
            }
            .padding(17)
        }
        .background(Theme.background)
        .navigationTitle("Credits & Premium")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func free(_ text: String) -> some View {
        Label(text, systemImage: "checkmark").font(.system(size: 12, weight: .semibold))
    }

    private func cost(_ icon: String, _ title: String, _ detail: String, _ amount: Int) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(Theme.blue)
                .frame(width: 34, height: 34)
                .background(Color(hex: 0xE8F1F8), in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .bold))
                Text(detail).font(.system(size: 11)).foregroundStyle(Theme.muted)
            }
            Spacer()
            Text("\(amount)").font(.system(size: 18, weight: .bold)).foregroundStyle(Color(hex: 0xA46D20))
        }
        .padding(10)
    }
}

struct StoreView: View {
    @EnvironmentObject private var store: AppStore
    @State private var phase: Phase = .idle
    @State private var selected: Package?

    private enum Phase { case idle, buying, success, failed }
    private struct Package: Identifiable {
        var id: String { name }
        var name: String
        var credits: Int
        var blurb: String
        var featured: Bool
    }
    private let packages = [
        Package(name: "Starter", credits: 20, blurb: "For a small handover", featured: false),
        Package(name: "Field Kit", credits: 60, blurb: "For active installation work", featured: true),
        Package(name: "Contractor", credits: 150, blurb: "For multiple project teams", featured: false),
    ]

    var body: some View {
        Group {
            if phase == .idle { catalog } else { purchase }
        }
        .background(Theme.background)
        .navigationTitle(phase == .idle ? "Credit Store" : "Credit Purchase")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var catalog: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "bolt.fill").foregroundStyle(Theme.amber)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("CURRENT BALANCE").font(.system(size: 10, weight: .heavy)).foregroundStyle(Color(hex: 0x9DB1C2))
                        Text("\(store.credits) credits").font(.system(size: 18, weight: .bold))
                    }
                    Spacer()
                    StatusBadge(text: "On device", tone: .blue)
                }
                .foregroundStyle(.white)
                .padding(14)
                .background(Theme.navy, in: RoundedRectangle(cornerRadius: 11))
                Eyebrow(text: "CHOOSE A PACKAGE")
                Text("Credits for field deliverables").font(.system(size: 24, weight: .bold))
                Text("One-time packages added to this device. When App Store products are connected, Apple shows the price before you confirm.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
                ForEach(packages) { package in
                    Button {
                        selected = package
                        phase = .buying
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(package.name).font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.text)
                                    Text(package.blurb).font(.system(size: 12)).foregroundStyle(Theme.muted)
                                }
                                Spacer()
                                Text("\(package.credits)")
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundStyle(Color(hex: 0x17344E))
                                Text("credits").font(.system(size: 11)).foregroundStyle(Theme.muted)
                            }
                            HStack {
                                Text(package.featured ? "Most used on site" : "Add to this device")
                                Spacer()
                                Image(systemName: "chevron.right")
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Theme.blue)
                        }
                        .padding(14)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 11))
                        .overlay(RoundedRectangle(cornerRadius: 11).stroke(package.featured ? Theme.blue : Theme.line, lineWidth: package.featured ? 2 : 1))
                    }
                    .buttonStyle(.plain)
                }
                Text("Credits in this build are stored on the iPhone and are added only after you confirm the package.")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .padding(17)
        }
    }

    private var purchase: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: phase == .success ? "checkmark" : phase == .failed ? "xmark" : "cart")
                .font(.system(size: 32, weight: .bold))
                .foregroundStyle(phase == .success ? Theme.pass : phase == .failed ? Theme.fail : Theme.pending)
                .frame(width: 80, height: 80)
                .background((phase == .success ? Theme.passFill : phase == .failed ? Theme.failFill : Theme.pendingFill), in: Circle())
            Text(phase == .buying ? "Confirm package" : phase == .success ? "\((selected?.credits ?? 0)) credits added" : "Purchase not completed")
                .font(.system(size: 24, weight: .bold))
                .multilineTextAlignment(.center)
            Text(phase == .buying
                 ? "Confirm to add the \(selected?.name ?? "") package to this device."
                 : phase == .success
                 ? "Your updated balance is \(store.credits) credits."
                 : "No credits were added. You can try again.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            if phase == .buying, let selected {
                VStack(spacing: 4) {
                    Text(selected.name.uppercased()).font(.system(size: 11, weight: .heavy)).foregroundStyle(Theme.muted)
                    Text("\(selected.credits) credits").font(.system(size: 22, weight: .bold))
                    Text("Added only after confirmation").font(.system(size: 12)).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity)
                .padding(18)
                .card()
            }
            PrimaryButton(title: phase == .buying ? "Confirm Purchase" : "Done") {
                if phase == .buying, let selected {
                    store.purchase(credits: selected.credits)
                    phase = .success
                } else {
                    phase = .idle
                }
            }
            if phase == .buying {
                Button("Cancel") { phase = .failed }
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.blue)
            }
            Spacer()
        }
        .padding(24)
    }
}

struct ProfileEditView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var company = ""

    var body: some View {
        Form {
            TextField("Technician name", text: $name)
            TextField("Company", text: $company)
        }
        .navigationTitle("Technician profile")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            name = store.technician
            company = store.company
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    if !name.trimmed.isEmpty { store.technician = name.trimmed }
                    store.company = company.trimmed
                    store.save()
                    dismiss()
                }
                .fontWeight(.bold)
            }
        }
    }
}

struct CableDefaultView: View {
    @EnvironmentObject private var store: AppStore
    var body: some View {
        List(AppCopy.categories, id: \.self) { category in
            Button {
                store.cableCategory = category
                store.save()
            } label: {
                HStack {
                    Text(category).foregroundStyle(Theme.text)
                    Spacer()
                    if store.cableCategory == category { Image(systemName: "checkmark").foregroundStyle(Theme.blue) }
                }
            }
        }
        .navigationTitle("Default cable category")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct UnitsView: View {
    @EnvironmentObject private var store: AppStore
    private let options = ["Metric · DD MMM YYYY", "Imperial · MM/DD/YYYY"]
    var body: some View {
        List(options, id: \.self) { option in
            Button {
                store.units = option
                store.save()
            } label: {
                HStack {
                    Text(option).foregroundStyle(Theme.text)
                    Spacer()
                    if store.units == option { Image(systemName: "checkmark").foregroundStyle(Theme.blue) }
                }
            }
        }
        .navigationTitle("Units & date")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct FeedbackView: View {
    private let address = "TraceonFeedback@gmail.com"

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Send feedback")
                .font(.system(size: 22, weight: .bold))
            Text("Questions and suggestions for this app can be sent to:")
                .font(.system(size: 15))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            if let url = URL(string: "mailto:\(address)") {
                Link(address, destination: url)
                    .font(.system(size: 16, weight: .semibold))
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.background)
        .navigationTitle("Feedback")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct TextPage: View {
    var title: String
    var text: String
    var body: some View {
        ScrollView {
            Text(text)
                .font(.system(size: 15))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
        }
        .background(Theme.background)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
