import Foundation

public enum DeviceIcon: String, Codable, CaseIterable, Sendable {
    case desktop, laptop, tower, server, nas, gaming, tv, mac, printer, router, other

    public var symbol: String {
        switch self {
        case .desktop: return "desktopcomputer"
        case .laptop: return "laptopcomputer"
        case .tower: return "pc"
        case .server: return "server.rack"
        case .nas: return "externaldrive.connected.to.line.below"
        case .gaming: return "gamecontroller"
        case .tv: return "tv"
        case .mac: return "macmini"
        case .printer: return "printer"
        case .router: return "wifi.router"
        case .other: return "cpu"
        }
    }
}

public struct Device: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var mac: MACAddress
    public var ip: String?
    public var port: Int
    public var secureOn: String?
    public var icon: DeviceIcon
    public var group: String?
    /// Public IP or DDNS name of the router, for waking over the Internet.
    public var wanHost: String?
    public var wanPort: Int?
    /// Optional custom broadcast address (e.g. another VLAN's directed broadcast).
    public var broadcastAddress: String?
    /// Extra TCP port to probe when checking whether the device is on.
    public var statusPort: Int?
    public var createdAt: Date
    public var lastWake: Date?
    public var sortIndex: Int

    public init(id: UUID = UUID(), name: String, mac: MACAddress, ip: String? = nil, port: Int = 9,
                secureOn: String? = nil, icon: DeviceIcon = .desktop, group: String? = nil,
                wanHost: String? = nil, wanPort: Int? = nil, broadcastAddress: String? = nil,
                statusPort: Int? = nil, createdAt: Date = Date(), lastWake: Date? = nil, sortIndex: Int = 0) {
        self.id = id
        self.name = name
        self.mac = mac
        self.ip = ip
        self.port = port
        self.secureOn = secureOn
        self.icon = icon
        self.group = group
        self.wanHost = wanHost
        self.wanPort = wanPort
        self.broadcastAddress = broadcastAddress
        self.statusPort = statusPort
        self.createdAt = createdAt
        self.lastWake = lastWake
        self.sortIndex = sortIndex
    }

    public var hasWAN: Bool { !(wanHost ?? "").trimmingCharacters(in: .whitespaces).isEmpty }
    public var trimmedIP: String? {
        guard let ip = ip?.trimmingCharacters(in: .whitespaces), !ip.isEmpty else { return nil }
        return ip
    }
    public var trimmedGroup: String? {
        guard let g = group?.trimmingCharacters(in: .whitespaces), !g.isEmpty else { return nil }
        return g
    }

    /// `wakebeam://add?...` link used for QR sharing between phones.
    public var shareURL: URL? {
        var c = URLComponents()
        c.scheme = "wakebeam"
        c.host = "add"
        var items = [URLQueryItem(name: "name", value: name), URLQueryItem(name: "mac", value: mac.description),
                     URLQueryItem(name: "port", value: String(port)), URLQueryItem(name: "icon", value: icon.rawValue)]
        if let ip = trimmedIP { items.append(URLQueryItem(name: "ip", value: ip)) }
        if hasWAN, let wanHost { items.append(URLQueryItem(name: "wan", value: wanHost)) }
        if let wanPort { items.append(URLQueryItem(name: "wanport", value: String(wanPort))) }
        c.queryItems = items
        return c.url
    }

    public init?(shareURL url: URL) {
        guard url.scheme == "wakebeam", url.host == "add",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func value(_ key: String) -> String? { items.first { $0.name == key }?.value }
        guard let macText = value("mac"), let mac = MACAddress(macText) else { return nil }
        self.init(name: value("name") ?? mac.description, mac: mac, ip: value("ip"),
                  port: value("port").flatMap(Int.init) ?? 9,
                  icon: value("icon").flatMap(DeviceIcon.init(rawValue:)) ?? .desktop,
                  wanHost: value("wan"), wanPort: value("wanport").flatMap(Int.init))
    }
}

public enum WakeSource: String, Codable, Sendable {
    case app, widget, shortcut, schedule
}

public enum WakeRoute: String, Codable, Sendable {
    case lan, wan
}

public struct HistoryEntry: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var deviceID: UUID
    public var deviceName: String
    public var date: Date
    public var source: WakeSource
    public var route: WakeRoute
    public var sent: Bool
    /// nil = not verified, true = came online, false = did not respond in time.
    public var cameOnline: Bool?
    /// Seconds from packet to first response.
    public var bootSeconds: Double?
    public var note: String?

    public init(id: UUID = UUID(), deviceID: UUID, deviceName: String, date: Date = Date(), source: WakeSource,
                route: WakeRoute, sent: Bool, cameOnline: Bool? = nil, bootSeconds: Double? = nil, note: String? = nil) {
        self.id = id
        self.deviceID = deviceID
        self.deviceName = deviceName
        self.date = date
        self.source = source
        self.route = route
        self.sent = sent
        self.cameOnline = cameOnline
        self.bootSeconds = bootSeconds
        self.note = note
    }
}

public struct WakeSchedule: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var label: String
    public var deviceIDs: [UUID]
    public var hour: Int
    public var minute: Int
    /// 1 = Sunday … 7 = Saturday (Calendar weekday). Empty = every day.
    public var weekdays: Set<Int>
    public var enabled: Bool

    public init(id: UUID = UUID(), label: String = "", deviceIDs: [UUID] = [], hour: Int = 8, minute: Int = 0,
                weekdays: Set<Int> = [], enabled: Bool = true) {
        self.id = id
        self.label = label
        self.deviceIDs = deviceIDs
        self.hour = hour
        self.minute = minute
        self.weekdays = weekdays
        self.enabled = enabled
    }
}

public struct WakeSettings: Codable, Equatable, Sendable {
    public var repeatCount: Int = 3
    public var defaultPort: Int = 9
    /// Seconds to keep checking whether the device came online after a wake.
    public var verifyTimeout: Int = 90
    public var verifyAfterWake: Bool = true
    public var haptics: Bool = true
    public init() {}
}
