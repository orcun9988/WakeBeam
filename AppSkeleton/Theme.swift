import SwiftUI
import WakeCore

extension Color {
    static let brand = Color(red: 0.29, green: 0.36, blue: 1.0)
    static let brandAlt = Color(red: 0.58, green: 0.30, blue: 0.98)
    static let online = Color(red: 0.13, green: 0.77, blue: 0.47)
    static let cardBackground = Color(uiColor: .secondarySystemGroupedBackground)
    static let pageBackground = Color(uiColor: .systemGroupedBackground)
}

extension LinearGradient {
    static let brand = LinearGradient(colors: [.brand, .brandAlt], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let online = LinearGradient(colors: [Color(red: 0.10, green: 0.80, blue: 0.55), Color(red: 0.05, green: 0.65, blue: 0.62)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct CardModifier: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 10, y: 4)
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(CardModifier(padding: padding)) }
}

struct StatusPill: View {
    let status: DeviceStatus

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label).font(.caption2.weight(.semibold))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.13), in: Capsule())
    }

    private var color: Color {
        switch status {
        case .online: return .online
        case .offline: return .secondary
        case .checking: return .orange
        case .unknown: return .secondary
        }
    }

    private var label: String {
        switch status {
        case .online: return L("On")
        case .offline: return L("Off")
        case .checking: return L("Checking…")
        case .unknown: return L("Unknown")
        }
    }
}

struct IconTile: View {
    let symbol: String
    var size: CGFloat = 48
    var active = false

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
            .fill(active ? AnyShapeStyle(LinearGradient.online) : AnyShapeStyle(Color.brand.opacity(0.12)))
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(active ? Color.white : Color.brand)
            }
    }
}

/// Round wake button that reflects the current wake state.
struct PowerButton: View {
    let state: WakeState
    var size: CGFloat = 52
    let action: () -> Void
    @State private var pulse = false

    var body: some View {
        Button(action: action) {
            ZStack {
                if state.isBusy {
                    Circle()
                        .stroke(Color.brand.opacity(0.35), lineWidth: 2)
                        .frame(width: size, height: size)
                        .scaleEffect(pulse ? 1.45 : 1)
                        .opacity(pulse ? 0 : 1)
                        .animation(.easeOut(duration: 1.2).repeatForever(autoreverses: false), value: pulse)
                }
                Circle()
                    .fill(fill)
                    .frame(width: size, height: size)
                    .shadow(color: shadow.opacity(0.35), radius: 8, y: 4)
                icon
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact, trigger: state.isBusy)
        .onAppear { pulse = state.isBusy }
        .onChange(of: state.isBusy) { _, busy in pulse = busy }
        .accessibilityLabel(L("Wake"))
    }

    private var fill: AnyShapeStyle {
        switch state {
        case .online: return AnyShapeStyle(LinearGradient.online)
        case .failed: return AnyShapeStyle(Color.red)
        case .noResponse: return AnyShapeStyle(Color.orange)
        default: return AnyShapeStyle(LinearGradient.brand)
        }
    }

    private var shadow: Color {
        switch state {
        case .online: return .online
        case .failed: return .red
        case .noResponse: return .orange
        default: return .brand
        }
    }

    @ViewBuilder private var icon: some View {
        switch state {
        case .sending: ProgressView().tint(.white)
        case .waiting: Image(systemName: "dot.radiowaves.left.and.right").symbolEffect(.variableColor.iterative)
        case .online: Image(systemName: "checkmark")
        case .failed: Image(systemName: "exclamationmark")
        case .noResponse: Image(systemName: "questionmark")
        case .sent: Image(systemName: "paperplane.fill")
        case .idle: Image(systemName: "power")
        }
    }
}

/// One-line description of a wake state; ticks while waiting.
struct WakeStateText: View {
    let state: WakeState

    var body: some View {
        switch state {
        case .idle:
            EmptyView()
        case .sending:
            label(L("Sending magic packet…"), "paperplane", .brand)
        case .waiting(let since):
            TimelineView(.periodic(from: .now, by: 1)) { context in
                label(L("Packet sent · waiting for response… %d s", Int(context.date.timeIntervalSince(since))),
                      "dot.radiowaves.left.and.right", .brand)
            }
        case .online(let seconds):
            label(seconds < 2 ? L("Device is on") : L("Came online in %d s", Int(seconds.rounded())), "checkmark.circle.fill", .online)
        case .noResponse:
            label(L("Packet sent, but no response yet"), "questionmark.circle.fill", .orange)
        case .sent:
            label(L("Magic packet sent"), "paperplane.fill", .online)
        case .failed(let reason):
            label(reason, "exclamationmark.triangle.fill", .red)
        }
    }

    private func label(_ text: String, _ symbol: String, _ color: Color) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption.weight(.medium))
            .foregroundStyle(color)
            .lineLimit(2)
    }
}

struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 6)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var gradient: LinearGradient = .brand
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(gradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.brand)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(Color.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension Date {
    func relativeText(locale: Locale) -> String {
        let f = RelativeDateTimeFormatter()
        f.locale = locale
        f.unitsStyle = .short
        return f.localizedString(for: self, relativeTo: Date())
    }
}
