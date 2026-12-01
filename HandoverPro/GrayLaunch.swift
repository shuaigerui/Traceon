import Combine
import SwiftUI

@MainActor
final class LaunchGate: ObservableObject {
    enum Route {
        case checking
        case shell
        case h5
    }

    @Published private(set) var route: Route = .checking
    private var started = false

    func resolve() async {
        guard !started else { return }
        started = true
        let continued = UserDefaults.standard.bool(forKey: BridgeConfig.continuedPastDocumentKey)
        route = continued ? .shell : .h5
    }

    func enterApp() {
        UserDefaults.standard.set(true, forKey: BridgeConfig.continuedPastDocumentKey)
        route = .shell
    }

    /// Shows the native welcome flow for this launch without remembering it.
    func showShell() {
        route = .shell
    }
}

struct LaunchCover: View {
    var body: some View {
        ZStack {
            Theme.navy
            VStack(spacing: 28) {
                Image("logo")
                    .resizable()
                    .frame(width: 80, height: 80)
                ProgressView()
                    .controlSize(.large)
                    .tint(.white)
            }
        }
        .ignoresSafeArea()
    }
}

struct LaunchRoot: View {
    @EnvironmentObject private var gate: LaunchGate

    var body: some View {
        Group {
            switch gate.route {
            case .checking:
                LaunchCover()
            case .shell:
                RootView()
            case .h5:
                H5Container()
            }
        }
        .task { await gate.resolve() }
    }
}
