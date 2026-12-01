import AuthenticationServices
import SwiftUI

@main
struct HandoverProApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = AppStore()
    @StateObject private var router = Router()
    @StateObject private var gate = LaunchGate()

    init() { NavAppearance.apply() }

    var body: some Scene {
        WindowGroup {
            LaunchRoot()
                .environmentObject(store)
                .environmentObject(router)
                .environmentObject(gate)
                .tint(Theme.blue)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        Group {
            if store.onboarded {
                MainTabView()
            } else {
                WelcomeView()
            }
        }
        .preferredColorScheme(.light)
    }
}

struct MainTabView: View {
    @EnvironmentObject private var router: Router

    var body: some View {
        TabView(selection: $router.tab) {
            stack(path: $router.jobsPath) { JobsView() }
                .tabItem { Label("Jobs", systemImage: "briefcase") }
                .tag(AppTab.jobs)
            stack(path: $router.logPath) { FieldLogView() }
                .tabItem { Label("Field Log", systemImage: "list.clipboard") }
                .tag(AppTab.log)
            stack(path: $router.reportsPath) { ReportsView() }
                .tabItem { Label("Reports", systemImage: "chart.bar.doc.horizontal") }
                .tag(AppTab.reports)
            stack(path: $router.accountPath) { AccountView() }
                .tabItem { Label("Account", systemImage: "person") }
                .tag(AppTab.account)
        }
    }

    private func stack<Root: View>(path: Binding<NavigationPath>, @ViewBuilder root: () -> Root) -> some View {
        NavigationStack(path: path) {
            root()
                .navigationDestination(for: AppRoute.self) { route in
                    RouteScreen(route: route)
                        .toolbar(.hidden, for: .tabBar)
                }
        }
    }
}

struct RouteScreen: View {
    @EnvironmentObject private var store: AppStore
    var route: AppRoute

    var body: some View {
        switch route {
        case .createJob:
            CreateJobView()
        case .register(let id):
            RegisterView(projectID: id)
        case .quality(let id):
            QualityView(projectID: id)
        case .addDrop(let id):
            AddDropView(projectID: id)
        case .bulkCreate(let id):
            BulkCreateView(projectID: id)
        case .drop(let projectID, let dropID):
            DropDetailView(projectID: projectID, dropID: dropID)
        case .recordTest(let projectID, let dropID):
            TestRecordView(projectID: projectID, dropID: dropID)
        case .defect(let projectID, let dropID):
            DefectView(projectID: projectID, dropID: dropID)
        case .repair(let projectID, let dropID):
            RepairView(projectID: projectID, dropID: dropID)
        case .photos(let id):
            PhotosView(projectID: id)
        case .checklist(let id):
            ChecklistView(projectID: id)
        case .preview(let id):
            ReportPreviewView(projectID: id)
        case .confirmExport(let id, let kind, let options):
            ExportView(projectID: id, kind: kind, options: options)
        case .credits:
            CreditsView()
        case .store:
            StoreView()
        case .profile:
            ProfileEditView()
        case .cableDefault:
            CableDefaultView()
        case .units:
            UnitsView()
        case .help:
            FeedbackView()
        case .privacy:
            TextPage(title: "Privacy Policy", text: HelpText.privacy)
        case .terms:
            TextPage(title: "Terms of Service", text: HelpText.terms)
        }
    }
}

struct WelcomeView: View {
    @EnvironmentObject private var store: AppStore
    @State private var authError: String?

    var body: some View {
        ZStack {
            Theme.navy.ignoresSafeArea()
            GridBackdrop().ignoresSafeArea().opacity(0.35)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    AppMark()
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("Cable Handover").font(.system(size: 16, weight: .bold))
                        Text("PRO")
                            .font(.system(size: 9, weight: .heavy))
                            .tracking(1.4)
                            .foregroundStyle(Theme.amber)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                HeroDiagram()
                    .padding(.top, 8)
                VStack(alignment: .leading, spacing: 10) {
                    Eyebrow(text: "FIELD COMMISSIONING SYSTEM", light: true)
                    Text("Every cable tested.\nEvery detail documented.")
                        .font(.system(size: 30, weight: .bold))
                        .tracking(-0.6)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Capture installation, test evidence, defects and client sign-off in one auditable field record.")
                        .font(.system(size: 14))
                        .foregroundStyle(Color(hex: 0xAFC0CF))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 24)
                Spacer(minLength: 16)
                VStack(spacing: 10) {
                    SignInWithAppleButton(.continue) { request in
                        request.requestedScopes = [.fullName]
                    } onCompletion: { result in
                        switch result {
                        case .success(let authorization):
                            let credential = authorization.credential as? ASAuthorizationAppleIDCredential
                            let name = [credential?.fullName?.givenName, credential?.fullName?.familyName]
                                .compactMap { $0 }
                                .joined(separator: " ")
                            store.enterSignedIn(name: name.isEmpty ? nil : name)
                        case .failure:
                            authError = "Apple couldn’t complete sign-in. You can continue as a guest and keep this job on the device."
                        }
                    }
                    .signInWithAppleButtonStyle(.white)
                    .frame(height: 50)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    PrimaryButton(title: "Continue as Guest", kind: .guest) {
                        store.enterAsGuest()
                    }
                    Label("Guest projects are stored locally on this device. No account required.", systemImage: "lock")
                        .font(.system(size: 11))
                        .foregroundStyle(Color(hex: 0x8DA3B6))
                        .multilineTextAlignment(.center)
                    if store.projects.contains(where: \.isSample) {
                        Text("Jobs already on this device are sample data for review, not live customer work.")
                            .font(.system(size: 11))
                            .foregroundStyle(Color(hex: 0xF2D7A2))
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
            }
            .foregroundStyle(.white)
        }
        .alert("Sign in with Apple", isPresented: Binding(
            get: { authError != nil },
            set: { if !$0 { authError = nil } }
        )) {
            Button("Continue as Guest") { store.enterAsGuest() }
            Button("OK", role: .cancel) {}
        } message: {
            Text(authError ?? "")
        }
    }
}

private struct GridBackdrop: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            let step: CGFloat = 28
            var x: CGFloat = 0
            while x <= size.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                x += step
            }
            var y: CGFloat = 0
            while y <= size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                y += step
            }
            context.stroke(path, with: .color(Color(hex: 0x6F9DC4).opacity(0.35)), lineWidth: 1)
        }
    }
}

private struct HeroDiagram: View {
    var body: some View {
        VStack(spacing: 8) {
            Canvas { context, size in
                let rack = CGRect(x: 36, y: 28, width: 34, height: 112)
                context.stroke(Path(roundedRect: rack, cornerRadius: 3), with: .color(Color(hex: 0x6895BD)), lineWidth: 1.5)
                for index in 0..<6 {
                    let slot = CGRect(x: rack.minX + 5, y: rack.minY + 8 + CGFloat(index) * 17, width: rack.width - 10, height: 9)
                    context.stroke(Path(slot), with: .color(Color(hex: 0x5B88AE)), lineWidth: 1)
                }
                let startX = rack.maxX
                let endX = size.width - 46
                let pairs: [(CGFloat, CGFloat)] = [(36, 132), (70, 58), (104, 96)]
                for pair in pairs {
                    var path = Path()
                    path.move(to: CGPoint(x: startX, y: pair.0))
                    path.addCurve(
                        to: CGPoint(x: endX, y: pair.1),
                        control1: CGPoint(x: startX + 70, y: pair.0),
                        control2: CGPoint(x: endX - 70, y: pair.1)
                    )
                    context.stroke(path, with: .color(Color(hex: 0x4D87BA)), lineWidth: 2)
                    context.stroke(Path(ellipseIn: CGRect(x: startX - 5, y: pair.0 - 5, width: 10, height: 10)), with: .color(Color(hex: 0x6BA8DB)), lineWidth: 2)
                    let jack = CGRect(x: endX, y: pair.1 - 8, width: 22, height: 16)
                    context.stroke(Path(roundedRect: jack, cornerRadius: 3), with: .color(Color(hex: 0x6BA8DB)), lineWidth: 1.5)
                }
                var marker = Path()
                marker.move(to: CGPoint(x: startX + 62, y: 28))
                marker.addLine(to: CGPoint(x: startX + 62, y: 126))
                context.stroke(marker, with: .color(Theme.amber), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                let dot = CGRect(x: startX + 55, y: 78, width: 14, height: 14)
                context.fill(Path(ellipseIn: dot), with: .color(Theme.amber))
            }
            .frame(height: 188)
            HStack {
                ForEach(["INSTALL", "TEST", "VERIFY", "HANDOVER"], id: \.self) { step in
                    Text(step).frame(maxWidth: .infinity)
                }
            }
            .font(.system(size: 10, weight: .heavy))
            .tracking(1.1)
            .foregroundStyle(Color(hex: 0x8FAABE))
            .padding(.horizontal, 28)
        }
    }
}

enum HelpText {
    static let privacyURL = "https://docs.google.com/document/d/1Sg08pAK56j9oNgBbm0qK7Yulhhnh7xeIUuL3H8YUHg8/edit?usp=sharing"
    static let termsURL = "https://docs.google.com/document/d/1EKb2GE8l6s5VyAe0aPP3-O8T2DF7GFwrnaLmC_7YQbg/edit?usp=sharing"
    static let privacy = """
    Cable Handover Pro stores jobs, test notes, defect history and photos on this device. Guest mode does not create an account.

    If you sign in with Apple, Apple provides a private identifier and, if you allow it, your name. That name is saved only in the local profile.

    Photos you attach are copied into the app’s storage and are not uploaded. Export files stay on this device until you share them with the system share sheet.

    Deleting local data removes the on-device record, including photos and generated reports saved by the app.
    """

    static let terms = """
    Cable Handover Pro helps technicians keep an installation record. Test values are entered by the technician from a separate instrument. A pass result in this app is not itself a certification.

    You are responsible for the accuracy of the cable IDs, locations and results you record before handing documents to a client.
    """
    // v1: credit store terms return in the next version.
    // Report generation uses credits stored on this device. The credit store in this build adds credits on this device after you confirm the package. App Store pricing applies when purchases are connected to App Store products.
}
