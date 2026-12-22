import Foundation

/// Builds Wake-on-LAN "magic packets".
///
/// Layout: 6 × 0xFF, then the target MAC repeated 16 times (102 bytes),
/// optionally followed by a 4 or 6 byte SecureOn password.
public enum MagicPacket {
    public static let baseLength = 102

    public static func build(mac: MACAddress, secureOn: [UInt8]? = nil) -> Data {
        var data = Data(repeating: 0xff, count: 6)
        for _ in 0..<16 { data.append(contentsOf: mac.bytes) }
        if let secureOn, secureOn.count == 4 || secureOn.count == 6 {
            data.append(contentsOf: secureOn)
        }
        return data
    }

    /// Parses a SecureOn password. Accepts 6 hex bytes (`AA:BB:CC:DD:EE:FF`,
    /// `AABBCCDDEEFF`), a dotted IPv4-style 4 byte value (`192.168.1.1`),
    /// or 4 hex bytes (`AA-BB-CC-DD`). Returns nil for empty/invalid input.
    public static func parseSecureOn(_ text: String?) -> [UInt8]? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let mac = MACAddress(trimmed) { return mac.bytes }
        if let ip = IPv4(trimmed), trimmed.contains(".") {
            return ip.octets
        }
        let hex = trimmed.filter { $0.isHexDigit }
        let separatorsOnly = trimmed.allSatisfy { $0.isHexDigit || ":- ".contains($0) }
        if separatorsOnly, hex.count == 8 {
            var out: [UInt8] = []
            var i = hex.startIndex
            while i < hex.endIndex {
                let n = hex.index(i, offsetBy: 2)
                out.append(UInt8(hex[i..<n], radix: 16)!)
                i = n
            }
            return out
        }
        return nil
    }

    /// Validates raw bytes as a magic packet and returns the target MAC.
    public static func targetMAC(of data: Data) -> MACAddress? {
        let bytes = [UInt8](data)
        guard bytes.count >= baseLength, bytes.prefix(6).allSatisfy({ $0 == 0xff }) else { return nil }
        let first = Array(bytes[6..<12])
        for i in 0..<16 where Array(bytes[(6 + i * 6)..<(12 + i * 6)]) != first { return nil }
        return MACAddress(bytes: first)
    }
}
