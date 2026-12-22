import Foundation
#if canImport(Darwin)
import Darwin
#endif

/// The active local (Wi-Fi / Ethernet) IPv4 interface.
public struct NetInterface: Sendable, Equatable {
    public let name: String
    public let subnet: Subnet
    public let index: UInt32

    public var address: IPv4 { subnet.address }

    public init(name: String, subnet: Subnet, index: UInt32) {
        self.name = name
        self.subnet = subnet
        self.index = index
    }

    /// Returns the best broadcast-capable IPv4 interface, preferring Wi-Fi (`en0`).
    public static func current() -> NetInterface? {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return nil }
        defer { freeifaddrs(head) }
        var found: [NetInterface] = []
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let entry = cursor {
            defer { cursor = entry.pointee.ifa_next }
            let flags = Int32(entry.pointee.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0, flags & IFF_BROADCAST != 0,
                  let sa = entry.pointee.ifa_addr, sa.pointee.sa_family == sa_family_t(AF_INET),
                  let maskPtr = entry.pointee.ifa_netmask else { continue }
            let name = String(cString: entry.pointee.ifa_name)
            let addr = sa.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
            let mask = maskPtr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
            guard addr != 0, mask != 0 else { continue }
            // Skip link-local self-assigned addresses unless nothing else exists.
            found.append(NetInterface(name: name,
                                      subnet: Subnet(address: IPv4(value: addr), mask: IPv4(value: mask)),
                                      index: if_nametoindex(name)))
        }
        func rank(_ i: NetInterface) -> Int {
            var score = 0
            if i.name == "en0" { score += 100 }
            if i.name.hasPrefix("en") { score += 50 }
            if i.name.hasPrefix("bridge") { score += 20 } // personal hotspot host side
            if i.address.octets[0] == 169 { score -= 80 }
            if i.address.isPrivate { score += 10 }
            return score
        }
        return found.max { rank($0) < rank($1) }
    }
}
