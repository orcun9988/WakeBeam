import Foundation
import Observation
import WakeCore

enum DeviceStatus: Equatable {
    case unknown, checking, online, offline
}

enum WakeState: Equatable {
    case idle
    case sending
    case waiting(since: Date)
    case online(seconds: Double)
    case noResponse
    case sent
    case failed(String)

    var isBusy: Bool {
        switch self {
        case .sending, .waiting: return true
        default: return false
        }
    }
}

/// Minimal in-memory app state. The shipping app adds persistence, status probing,
/// wake verification, history, schedules, widgets and Shortcuts on top of this shape.
@MainActor
@Observable
final class AppState {
    var devices: [Device] = []
    var status: [UUID: DeviceStatus] = [:]
    var wakeStates: [UUID: WakeState] = [:]

    func add(_ device: Device) {
        devices.append(device)
    }

    func wake(_ device: Device) {
        guard !(wakeStates[device.id]?.isBusy ?? false) else { return }
        wakeStates[device.id] = .sending
        Task {
            let report: SendReport = await Task.detached(priority: .userInitiated) {
                let packet = MagicPacket.build(mac: device.mac, secureOn: MagicPacket.parseSecureOn(device.secureOn))
                let interface = NetInterface.current()
                let targets = WakePlanner.lanTargets(for: device, interface: interface)
                return WakeSender.send(packet, to: targets, repeats: 3, interface: interface)
            }.value
            wakeStates[device.id] = report.succeeded ? .sent : .failed(report.errors.first ?? L("Packet could not be sent"))
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            wakeStates[device.id] = .idle
        }
    }
}
