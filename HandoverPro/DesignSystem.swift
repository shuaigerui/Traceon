import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum Theme {
    static let navy = Color(hex: 0x14283F)
    static let navyDeep = Color(hex: 0x0D1D2E)
    static let blue = Color(hex: 0x2474C8)
    static let blueDark = Color(hex: 0x185A9E)
    static let amber = Color(hex: 0xF2A23A)
    static let background = Color(hex: 0xF3F5F7)
    static let text = Color(hex: 0x1D2733)
    static let muted = Color(hex: 0x697586)
    static let line = Color(hex: 0xDDE3E8)
    static let pass = Color(hex: 0x2E7B60)
    static let passFill = Color(hex: 0xE6F2ED)
    static let passBar = Color(hex: 0x4D9679)
    static let fail = Color(hex: 0xC44747)
    static let failFill = Color(hex: 0xFAE9E9)
    static let pending = Color(hex: 0x966320)
    static let pendingFill = Color(hex: 0xF9F0DE)
    static let pendingBar = Color(hex: 0xD9A34D)
    static let field = Color(hex: 0xFAFBFC)
    static let search = Color(hex: 0x20364D)
    static let infoFill = Color(hex: 0xE6F0F9)
    static let info = Color(hex: 0x245F95)

    static func toneColor(_ tone: StatusTone) -> Color {
        switch tone {
        case .pass: pass
        case .fail: fail
        case .pending: pending
        case .blue: blue
        case .neutral: muted
        }
    }

    static func toneFill(_ tone: StatusTone) -> Color {
        switch tone {
        case .pass: passFill
        case .fail: failFill
        case .pending: pendingFill
        case .blue: Color(hex: 0xE4EFF9)
        case .neutral: Color(hex: 0xEDF0F3)
        }
    }
}

extension Color {
    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

enum NavAppearance {
    static func apply() {
        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = UIColor(red: 1, green: 1, blue: 1, alpha: 0.96)
        nav.shadowColor = UIColor(red: 0.86, green: 0.89, blue: 0.91, alpha: 1)
        nav.titleTextAttributes = [
            .font: UIFont.systemFont(ofSize: 16, weight: .bold),
            .foregroundColor: UIColor(red: 0.11, green: 0.15, blue: 0.20, alpha: 1),
        ]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        UINavigationBar.appearance().tintColor = UIColor(red: 0.14, green: 0.45, blue: 0.78, alpha: 1)
    }
}

struct Eyebrow: View {
    var text: String
    var light = false
    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .heavy))
            .tracking(1.3)
            .foregroundStyle(light ? Color(hex: 0x9EB4C9) : Theme.muted)
    }
}

struct SampleChip: View {
    var body: some View {
        Text("SAMPLE")
            .font(.system(size: 9, weight: .heavy))
            .tracking(0.4)
            .foregroundStyle(Color(hex: 0x8A5A10))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Color(hex: 0xFFF1D4), in: Capsule())
    }
}

struct SampleNotice: View {
    var compact = false
    var message: String?

    private var text: String {
        if let message { return message }
        return compact
            ? "Sample data for review. This is an example record, not a live customer job."
            : "Sample data for review. Project names, sites, clients and test results on this screen are examples, not live customer work."
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: compact ? 13 : 15))
                .padding(.top, 1)
            Text(text)
                .font(.system(size: compact ? 12 : 13, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Color(hex: 0x6A4E12))
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: 0xFFF4D8), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0xE6D0A0)))
    }
}

struct StatusBadge: View {
    var text: String
    var tone: StatusTone
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(Theme.toneColor(tone)).frame(width: 5, height: 5)
            Text(text.uppercased())
                .font(.system(size: 9, weight: .heavy))
                .tracking(0.3)
        }
        .foregroundStyle(Theme.toneColor(tone))
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(Theme.toneFill(tone), in: Capsule())
    }
}

struct PrimaryButton: View {
    enum Kind { case primary, secondary, danger, apple, guest }
    var title: String
    var systemImage: String?
    var kind: Kind = .primary
    var enabled = true
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 15, weight: .bold))
                }
                Text(title)
            }
            .font(.system(size: 16, weight: .bold))
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .foregroundStyle(foreground)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(border, lineWidth: showsBorder ? 1 : 0)
            )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private var showsBorder: Bool { kind == .secondary || kind == .guest }
    private var foreground: Color {
        if !enabled { return .white }
        switch kind {
        case .primary, .danger: return .white
        case .secondary: return Theme.text
        case .apple: return .black
        case .guest: return .white
        }
    }

    private var background: Color {
        if !enabled { return Color(hex: 0xA9B4BE) }
        switch kind {
        case .primary: return Theme.blue
        case .secondary: return .white
        case .danger: return Color(hex: 0xC84646)
        case .apple: return .white
        case .guest: return .clear
        }
    }

    private var border: Color {
        kind == .guest ? Color(hex: 0x7790A7) : Color(hex: 0xCFD8E0)
    }
}

struct FormSection<Content: View>: View {
    var eyebrow: String?
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let eyebrow { Eyebrow(text: eyebrow) }
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Theme.line))
    }
}

struct FormField: View {
    var label: String
    @Binding var text: String
    var placeholder = ""
    var optional = false
    var error: String?
    var axis: Axis = .horizontal

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                Spacer()
                if optional {
                    Text("Optional").fontWeight(.medium).foregroundStyle(Color(hex: 0x8B96A1))
                }
            }
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(Color(hex: 0x465565))
            Group {
                if axis == .vertical {
                    TextField(placeholder, text: $text, axis: .vertical)
                        .lineLimit(3...6)
                } else {
                    TextField(placeholder, text: $text)
                }
            }
            .font(.system(size: 14, weight: .medium))
            .padding(.horizontal, 11)
            .frame(minHeight: axis == .vertical ? 76 : 42, alignment: .leading)
            .background(error == nil ? Theme.field : Color(hex: 0xFFFAFA))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(error == nil ? Color(hex: 0xCFD8DF) : Theme.fail, lineWidth: 1)
            )
            if let error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.fail)
            }
        }
    }
}

struct SelectField: View {
    var label: String
    @Binding var value: String
    var options: [String]

    var body: some View {
        Menu {
            ForEach(options, id: \.self) { option in
                Button(option) { value = option }
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(label)
                        .font(.system(size: 11))
                        .foregroundStyle(Color(hex: 0x74808D))
                    Text(value)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.text)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x7B8792))
            }
            .padding(.vertical, 8)
        }
    }
}

struct CableBadge: View {
    var code: String
    var body: some View {
        Text(code)
            .font(.system(size: 11, weight: .heavy, design: .monospaced))
            .foregroundStyle(Color(hex: 0x18354F))
            .padding(.vertical, 5)
            .padding(.horizontal, 6)
            .background(Color(hex: 0xF8FAFB))
            .overlay(alignment: .leading) {
                Rectangle().fill(Theme.blue).frame(width: 4)
            }
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(hex: 0x8DA0B2)))
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

struct InfoBanner: View {
    var icon: String
    var title: String
    var message: String
    var tint: Color = Theme.info
    var fill: Color = Theme.infoFill

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13, weight: .bold))
                Text(message).font(.system(size: 11)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(tint)
        .padding(12)
        .background(fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct EmptyBlock: View {
    var icon: String
    var title: String
    var message: String
    var action: String
    var onAction: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Theme.blue)
                .frame(width: 57, height: 57)
                .background(Color(hex: 0xE7F0F8), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            Text(title).font(.system(size: 16, weight: .bold)).padding(.top, 6)
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            Button(action, action: onAction)
                .font(.system(size: 14, weight: .bold))
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color(hex: 0xCFD8E0)))
                .padding(.top, 6)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.line, style: StrokeStyle(lineWidth: 1, dash: [5])))
    }
}

struct SegmentChips: View {
    var options: [String]
    @Binding var selection: String
    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                Button(option) { selection = option }
                    .font(.system(size: 12, weight: selection == option ? .bold : .medium))
                    .foregroundStyle(selection == option ? Theme.blue : Color(hex: 0x657382))
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(selection == option ? Color.white : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
        }
        .padding(3)
        .background(Color(hex: 0xEDF1F4), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

struct AppMark: View {
    var size: CGFloat = 38
    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(Theme.blue)
                .frame(width: size, height: size)
            Image(systemName: "cable.connector")
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
            Circle()
                .fill(Theme.amber)
                .frame(width: size * 0.2, height: size * 0.2)
                .padding(size * 0.08)
        }
    }
}

struct PhotoArtwork: View {
    var photo: EvidencePhoto
    var body: some View {
        ZStack {
            LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            if let fileName, let image = UIImage(contentsOfFile: fileName) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: symbol)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(symbolColor)
            }
        }
        .frame(height: 96)
        .clipped()
    }

    private var fileName: String? {
        guard let name = photo.fileName else { return nil }
        return AppStore.photoURL(name).path
    }

    private var colors: [Color] {
        switch photo.style % 4 {
        case 1: [Color(hex: 0x364C60), Color(hex: 0x172A3C)]
        case 2: [Color(hex: 0xB59E87), Color(hex: 0x655545)]
        case 3: [Color(hex: 0x8BA1AD), Color(hex: 0x405969)]
        default: [Color(hex: 0xA9B8C4), Color(hex: 0x5E7487)]
        }
    }

    private var symbol: String {
        switch photo.category {
        case "Defects": "exclamationmark.triangle"
        case "Repairs": "wrench.and.screwdriver"
        case "Patch panels": "square.grid.3x3"
        default: "cable.connector"
        }
    }

    private var symbolColor: Color {
        photo.style % 4 == 1 ? Theme.amber : Color(hex: 0xEEF4F8)
    }
}

struct ImageFile: Transferable {
    let data: Data
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .image) { data in
            ImageFile(data: data)
        }
    }
}

extension View {
    func card(radius: CGFloat = 13) -> some View {
        background(Color.white, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Theme.line))
    }
}
