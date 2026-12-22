import Foundation

/// IPv4 address in host byte order.
public struct IPv4: Hashable, Sendable, Comparable, CustomStringConvertible {
    public let value: UInt32

    public init(value: UInt32) { self.value = value }

    public init?(_ string: String) {
        let parts = string.trimmingCharacters(in: .whitespaces).split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return nil }
        var v: UInt32 = 0
        for part in parts {
            guard !part.isEmpty, part.count <= 3, part.allSatisfy({ $0.isASCII && $0.isNumber }),
                  let n = UInt32(part), n <= 255 else { return nil }
            v = (v << 8) | n
        }
        value = v
    }

    public var octets: [UInt8] {
        [UInt8(value >> 24 & 0xff), UInt8(value >> 16 & 0xff), UInt8(value >> 8 & 0xff), UInt8(value & 0xff)]
    }

    public var description: String { octets.map(String.init).joined(separator: ".") }

    public static func < (lhs: IPv4, rhs: IPv4) -> Bool { lhs.value < rhs.value }

    public var isPrivate: Bool {
        let o = octets
        return o[0] == 10 || (o[0] == 172 && (16...31).contains(o[1])) || (o[0] == 192 && o[1] == 168)
            || (o[0] == 169 && o[1] == 254)
    }
}

public struct Subnet: Hashable, Sendable {
    public let address: IPv4
    public let mask: IPv4

    public init(address: IPv4, mask: IPv4) {
        self.address = address
        self.mask = mask
    }

    public init?(address: String, mask: String) {
        guard let a = IPv4(address), let m = IPv4(mask) else { return nil }
        self.init(address: a, mask: m)
    }

    public var prefixLength: Int { mask.value.nonzeroBitCount }
    public var network: IPv4 { IPv4(value: address.value & mask.value) }
    public var broadcast: IPv4 { IPv4(value: (address.value & mask.value) | ~mask.value) }

    public func contains(_ ip: IPv4) -> Bool { ip.value & mask.value == network.value }

    /// Usable host addresses. Very large networks are narrowed to the /24
    /// around our own address so a scan stays quick.
    public func hosts(maxCount: Int = 1022) -> [IPv4] {
        var net = network.value
        var bcast = broadcast.value
        if prefixLength >= 31 { return [] }
        if Int(bcast - net) - 1 > maxCount {
            net = address.value & 0xffff_ff00
            bcast = net | 0xff
        }
        guard bcast > net + 1 else { return [] }
        return ((net + 1)..<bcast).map { IPv4(value: $0) }
    }
}
