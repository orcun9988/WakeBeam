import Foundation
#if canImport(Darwin)
import Darwin
#endif

public struct WakeTarget: Hashable, Sendable {
    public var host: String
    public var port: UInt16
    public var isBroadcast: Bool

    public init(host: String, port: UInt16, isBroadcast: Bool) {
        self.host = host
        self.port = port
        self.isBroadcast = isBroadcast
    }
}

public struct SendReport: Sendable, Equatable {
    public var datagramsSent = 0
    public var broadcastSent = 0
    public var unicastSent = 0
    /// The OS refused broadcast traffic (missing multicast entitlement or Local Network permission).
    public var broadcastBlocked = false
    public var unresolvedHosts: [String] = []
    public var errors: [String] = []

    public var succeeded: Bool { datagramsSent > 0 }
    public init() {}
}

/// Decides where a magic packet should be sent.
public enum WakePlanner {
    public static func ports(for device: Device) -> [UInt16] {
        var out: [UInt16] = []
        for p in [UInt16(clamping: device.port), 9, 7] where p > 0 && !out.contains(p) { out.append(p) }
        return out
    }

    /// Local network: subnet-directed broadcast + limited broadcast + the device's own IP.
    public static func lanTargets(for device: Device, interface: NetInterface?) -> [WakeTarget] {
        var hosts: [(String, Bool)] = []
        if let custom = device.broadcastAddress?.trimmingCharacters(in: .whitespaces), !custom.isEmpty {
            hosts.append((custom, true))
        }
        if let interface {
            hosts.append((interface.subnet.broadcast.description, true))
        }
        hosts.append(("255.255.255.255", true))
        if let ipText = device.ip, let ip = IPv4(ipText) {
            if interface == nil || interface!.subnet.contains(ip) {
                hosts.append((ip.description, false))
            }
        }
        var seen = Set<String>()
        var targets: [WakeTarget] = []
        for (host, broadcast) in hosts where seen.insert(host).inserted {
            for port in ports(for: device) {
                targets.append(WakeTarget(host: host, port: port, isBroadcast: broadcast))
            }
        }
        return targets
    }

    /// Internet: unicast to the router's public address; the router must forward the port.
    public static func wanTargets(for device: Device) -> [WakeTarget] {
        guard let host = device.wanHost?.trimmingCharacters(in: .whitespaces), !host.isEmpty else { return [] }
        let port = UInt16(clamping: device.wanPort ?? device.port)
        return [WakeTarget(host: host, port: port == 0 ? 9 : port, isBroadcast: false)]
    }
}

public enum WakeSender {
    /// Sends `packet` to every target `repeats` times. Blocking; call off the main thread.
    public static func send(_ packet: Data, to targets: [WakeTarget], repeats: Int = 3,
                            interface: NetInterface? = nil) -> SendReport {
        var report = SendReport()
        var resolved: [(WakeTarget, sockaddr_in)] = []
        for target in targets {
            if let addr = resolve(host: target.host, port: target.port) {
                resolved.append((target, addr))
            } else if !report.unresolvedHosts.contains(target.host) {
                report.unresolvedHosts.append(target.host)
            }
        }
        guard !resolved.isEmpty else { return report }

        let plain = makeSocket(boundTo: nil)
        let bound = interface.map { makeSocket(boundTo: $0.index) } ?? -1
        defer {
            if plain >= 0 { close(plain) }
            if bound >= 0 { close(bound) }
        }
        guard plain >= 0 else {
            report.errors.append("socket: \(String(cString: strerror(errno)))")
            return report
        }

        for round in 0..<max(1, repeats) {
            for (target, addr) in resolved {
                let fd = (target.isBroadcast && bound >= 0) ? bound : plain
                var code = sendDatagram(fd: fd, data: packet, to: addr)
                if code != 0, fd != plain {
                    code = sendDatagram(fd: plain, data: packet, to: addr)
                }
                if code == 0 {
                    report.datagramsSent += 1
                    if target.isBroadcast { report.broadcastSent += 1 } else { report.unicastSent += 1 }
                } else {
                    if target.isBroadcast, [EHOSTUNREACH, EPERM, EACCES, ENETUNREACH].contains(code) {
                        report.broadcastBlocked = true
                    }
                    let text = "\(target.host):\(target.port) \(String(cString: strerror(code)))"
                    if !report.errors.contains(text) { report.errors.append(text) }
                }
            }
            if round < repeats - 1 { usleep(120_000) }
        }
        if report.broadcastSent > 0 { report.broadcastBlocked = false }
        return report
    }

    static func makeSocket(boundTo index: UInt32?) -> Int32 {
        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard fd >= 0 else { return -1 }
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &on, socklen_t(MemoryLayout<Int32>.size))
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        if let index, index != 0 {
            var idx = index
            setsockopt(fd, IPPROTO_IP, IP_BOUND_IF, &idx, socklen_t(MemoryLayout<UInt32>.size))
        }
        return fd
    }

    static func sendDatagram(fd: Int32, data: Data, to address: sockaddr_in) -> Int32 {
        var addr = address
        let sent = data.withUnsafeBytes { raw -> Int in
            withUnsafePointer(to: &addr) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    sendto(fd, raw.baseAddress, raw.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }
        return sent == data.count ? 0 : (errno == 0 ? EIO : errno)
    }

    /// Resolves an IPv4 literal or DNS name (blocking for names).
    public static func resolve(host: String, port: UInt16) -> sockaddr_in? {
        if let ip = IPv4(host) { return SocketUtil.address(ip, port: port) }
        var hints = addrinfo()
        hints.ai_family = AF_INET
        hints.ai_socktype = SOCK_DGRAM
        var result: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, nil, &hints, &result) == 0, let info = result else { return nil }
        defer { freeaddrinfo(result) }
        guard let sa = info.pointee.ai_addr else { return nil }
        var addr = sa.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
        addr.sin_port = port.bigEndian
        return addr
    }
}

enum SocketUtil {
    static func address(_ ip: IPv4, port: UInt16) -> sockaddr_in {
        var a = sockaddr_in()
        a.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        a.sin_family = sa_family_t(AF_INET)
        a.sin_port = port.bigEndian
        a.sin_addr.s_addr = ip.value.bigEndian
        return a
    }

    static func setNonBlocking(_ fd: Int32) {
        let flags = fcntl(fd, F_GETFL, 0)
        _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)
    }

    static func raiseFileLimit() {
        var limit = rlimit()
        guard getrlimit(RLIMIT_NOFILE, &limit) == 0 else { return }
        let wanted = min(rlim_t(4096), limit.rlim_max)
        if limit.rlim_cur < wanted {
            limit.rlim_cur = wanted
            setrlimit(RLIMIT_NOFILE, &limit)
        }
    }

    static func now() -> TimeInterval { ProcessInfo.processInfo.systemUptime }
}
