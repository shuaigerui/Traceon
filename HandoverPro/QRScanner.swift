import AVFoundation
import SwiftUI

struct QRScannerSheet: View {
    var onCode: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var manual = ""
    @State private var denied = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if denied {
                    ContentUnavailableView("Camera access is off", systemImage: "camera", description: Text("Enter the cable ID printed on the label."))
                } else {
                    QRPreview { code in
                        onCode(code)
                        dismiss()
                    }
                    .frame(height: 280)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                TextField("CD-023", text: $manual)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .padding(12)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line))
                PrimaryButton(title: "Find cable ID", enabled: !manual.trimmed.isEmpty) {
                    onCode(manual)
                    dismiss()
                }
                Spacer()
            }
            .padding(16)
            .background(Theme.background)
            .navigationTitle("Scan QR")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear {
                switch AVCaptureDevice.authorizationStatus(for: .video) {
                case .authorized:
                    denied = false
                case .notDetermined:
                    AVCaptureDevice.requestAccess(for: .video) { allowed in
                        Task { @MainActor in denied = !allowed }
                    }
                default:
                    denied = true
                }
            }
        }
    }
}

private struct QRPreview: UIViewRepresentable {
    var onCode: (String) -> Void

    func makeUIView(context: Context) -> QRPreviewView {
        let view = QRPreviewView()
        view.onCode = onCode
        return view
    }

    func updateUIView(_ uiView: QRPreviewView, context: Context) {}
}

private final class QRPreviewView: UIView, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?
    private let session = AVCaptureSession()
    private var sent = false

    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    private var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, session.inputs.isEmpty else { return }
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return }
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
        output.metadataObjectTypes = [.qr]
        previewLayer.session = session
        previewLayer.videoGravity = .resizeAspectFill
        DispatchQueue.global(qos: .userInitiated).async { [session] in
            session.startRunning()
        }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard !sent,
              let code = metadataObjects.compactMap({ $0 as? AVMetadataMachineReadableCodeObject }).first?.stringValue else { return }
        sent = true
        session.stopRunning()
        onCode?(code)
    }
}
