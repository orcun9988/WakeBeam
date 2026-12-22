import Foundation

/// A 48-bit Ethernet hardware address.
public struct MACAddress: Hashable, Sendable, CustomStringConvertible {
    public let bytes: [UInt8]

    public init?(bytes: [UInt8]) {
        guard bytes.count == 6 else { return nil }
        self.bytes = bytes
    }

    /// Accepts `AA:BB:CC:DD:EE:FF`, `AA-BB-…`, `AABB.CCDD.EEFF`, `AABBCCDDEEFF`
    /// and single-digit groups such as `0:1b:2:…`.
    public init?(_ string: String) {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        let separators = CharacterSet(charactersIn: ":-. ")
        let parts = trimmed.components(separatedBy: separators).filter { !$0.isEmpty }
        var hex: String
        if parts.count == 6, parts.allSatisfy({ $0.count <= 2 }) {
            hex = parts.map { $0.count == 1 ? "0" + $0 : $0 }.joined()
        } else {
            hex = parts.joined()
        }
        guard hex.count == 12, hex.allSatisfy({ $0.isHexDigit }) else { return nil }
        var out: [UInt8] = []
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            guard let byte = UInt8(hex[index..<next], radix: 16) else { return nil }
            out.append(byte)
            index = next
        }
        self.bytes = out
    }

    /// Derives the MAC from a modified EUI-64 IPv6 interface identifier
    /// (e.g. `fe80::a2b3:ccff:fedd:eeff`). Returns nil for privacy/random identifiers.
    public init?(eui64InterfaceID iid: [UInt8]) {
        guard iid.count == 8, iid[3] == 0xff, iid[4] == 0xfe else { return nil }
        self.bytes = [iid[0] ^ 0x02, iid[1], iid[2], iid[5], iid[6], iid[7]]
    }

    public var description: String {
        bytes.map { String(format: "%02X", $0) }.joined(separator: ":")
    }

    /// First three bytes as upper-case hex, used for vendor lookup.
    public var ouiKey: String {
        bytes.prefix(3).map { String(format: "%02X", $0) }.joined()
    }

    public var isBroadcast: Bool { bytes.allSatisfy { $0 == 0xff } }
    public var isZero: Bool { bytes.allSatisfy { $0 == 0 } }
    public var isMulticast: Bool { bytes[0] & 0x01 == 1 }
    /// Randomised / locally administered addresses have no registered vendor.
    public var isLocallyAdministered: Bool { bytes[0] & 0x02 != 0 }
    /// A destination a magic packet can sensibly target.
    public var isWakeable: Bool { !isBroadcast && !isZero && !isMulticast }

    /// Finds the first MAC-looking token inside free text (label photo, clipboard, QR…).
    public static func firstMatch(in text: String) -> MACAddress? {
        let patterns = [
            #"(?<![0-9A-Fa-f])(?:[0-9A-Fa-f]{2}[:\-]){5}[0-9A-Fa-f]{2}(?![0-9A-Fa-f])"#,
            #"(?<![0-9A-Fa-f])(?:[0-9A-Fa-f]{4}\.){2}[0-9A-Fa-f]{4}(?![0-9A-Fa-f])"#,
            #"(?<![0-9A-Fa-f])(?:[0-9A-Fa-f]{2} ){5}[0-9A-Fa-f]{2}(?![0-9A-Fa-f])"#,
            #"(?<![0-9A-Za-z])[0-9A-Fa-f]{12}(?![0-9A-Za-z])"#,
        ]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let range = NSRange(text.startIndex..., in: text)
            for match in regex.matches(in: text, range: range) {
                if let r = Range(match.range, in: text), let mac = MACAddress(String(text[r])), mac.isWakeable {
                    return mac
                }
            }
        }
        return nil
    }
}

extension MACAddress: Codable {
    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        guard let mac = MACAddress(raw) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid MAC"))
        }
        self = mac
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }
}
