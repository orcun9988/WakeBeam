import SwiftUI
import WakeCore

/// Entry point of the skeleton: one screen with a device list and a wake button.
@main
struct SkeletonApp: App {
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup {
            DeviceListView()
                .environment(state)
                .tint(.brand)
        }
    }
}

struct DeviceListView: View {
    @Environment(AppState.self) private var state
    @State private var name = ""
    @State private var macText = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    VStack(spacing: 10) {
                        TextField(L("Name (e.g. Gaming PC)"), text: $name)
                            .textFieldStyle(.roundedBorder)
                        TextField("AA:BB:CC:DD:EE:FF", text: $macText)
                            .textFieldStyle(.roundedBorder)
                            .font(.body.monospaced())
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                        Button(L("Add device")) {
                            guard let mac = MACAddress(macText), mac.isWakeable else { return }
                            state.add(Device(name: name.isEmpty ? mac.description : name, mac: mac))
                            name = ""
                            macText = ""
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(MACAddress(macText)?.isWakeable != true)
                    }
                    .card()

                    ForEach(state.devices) { device in
                        let wake = state.wakeStates[device.id] ?? .idle
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 12) {
                                IconTile(symbol: device.icon.symbol)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(device.name).font(.headline)
                                    Text(device.mac.description)
                                        .font(.footnote.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                    StatusPill(status: state.status[device.id] ?? .unknown)
                                }
                                Spacer()
                                PowerButton(state: wake) { state.wake(device) }
                            }
                            if wake != .idle { WakeStateText(state: wake) }
                        }
                        .card()
                    }
                }
                .padding(16)
            }
            .background(Color.pageBackground)
            .navigationTitle("WakeBeam")
        }
    }
}
