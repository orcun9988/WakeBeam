import XCTest
#if canImport(Darwin)
import Darwin
#endif
@testable import WakeCore

final class MagicPacketTests: XCTestCase {
    let mac = MACAddress("01:23:45:67:89:AB")!

    func testLayout() {
        let packet = MagicPacket.build(mac: mac)
        XCTAssertEqual(packet.count, 102)
        XCTAssertEqual([UInt8](packet.prefix(6)), [UInt8](repeating: 0xff, count: 6))
        let bytes = [UInt8](packet)
        for i in 0..<16 {
            XCTAssertEqual(Array(bytes[(6 + i * 6)..<(12 + i * 6)]), [0x01, 0x23, 0x45, 0x67, 0x89, 0xAB], "repeat \(i)")
        }
    }

    func testKnownVector() {
        let expected = String(repeating: "ff", count: 6) + String(repeating: "0123456789ab", count: 16)
        let hex = MagicPacket.build(mac: mac).map { String(format: "%02x", $0) }.joined()
        XCTAssertEqual(hex, expected)
    }

    func testSecureOnSixBytes() {
        let pw = MagicPacket.parseSecureOn("AA-BB-CC-DD-EE-FF")
        XCTAssertEqual(pw, [0xAA, 0xBB, 0xCC, 0xDD, 0xEE, 0xFF])
        let packet = MagicPacket.build(mac: mac, secureOn: pw)
        XCTAssertEqual(packet.count, 108)
        XCTAssertEqual([UInt8](packet.suffix(6)), [0xAA, 0xBB, 0xCC, 0xDD, 0xEE, 0xFF])
        XCTAssertEqual(MagicPacket.targetMAC(of: packet), mac)
    }

    func testSecureOnFourBytes() {
        XCTAssertEqual(MagicPacket.parseSecureOn("192.168.1.10"), [192, 168, 1, 10])
        XCTAssertEqual(MagicPacket.parseSecureOn("DE:AD:BE:EF"), [0xDE, 0xAD, 0xBE, 0xEF])
        XCTAssertEqual(MagicPacket.build(mac: mac, secureOn: [1, 2, 3, 4]).count, 106)
    }

    func testSecureOnInvalid() {
        XCTAssertNil(MagicPacket.parseSecureOn(nil))
        XCTAssertNil(MagicPacket.parseSecureOn("  "))
        XCTAssertNil(MagicPacket.parseSecureOn("hello"))
        XCTAssertNil(MagicPacket.parseSecureOn("AA:BB:CC"))
        XCTAssertEqual(MagicPacket.build(mac: mac, secureOn: [1, 2, 3]).count, 102, "bad length is ignored")
    }

    func testTargetMACValidation() {
        XCTAssertEqual(MagicPacket.targetMAC(of: MagicPacket.build(mac: mac)), mac)
        var broken = MagicPacket.build(mac: mac)
        broken[50] ^= 0xff
        XCTAssertNil(MagicPacket.targetMAC(of: broken))
        XCTAssertNil(MagicPacket.targetMAC(of: Data(repeating: 0xff, count: 20)))
    }
}

final class MACAddressTests: XCTestCase {
    func testFormats() {
        let expected: [UInt8] = [0x00, 0x1B, 0x21, 0x3C, 0x4D, 0x5E]
        for text in ["00:1B:21:3C:4D:5E", "00-1b-21-3c-4d-5e", "001B.213C.4D5E", "001b213c4d5e", " 00 1B 21 3C 4D 5E ", "0:1b:21:3c:4d:5e"] {
            XCTAssertEqual(MACAddress(text)?.bytes, expected, text)
        }
        XCTAssertEqual(MACAddress("001b213c4d5e")?.description, "00:1B:21:3C:4D:5E")
    }

    func testInvalid() {
        for text in ["", "00:1B:21:3C:4D", "00:1B:21:3C:4D:5E:FF", "GG:1B:21:3C:4D:5E", "001B213C4D5", "hello world!"] {
            XCTAssertNil(MACAddress(text), text)
        }
    }

    func testFlags() {
        XCTAssertFalse(MACAddress("FF:FF:FF:FF:FF:FF")!.isWakeable)
        XCTAssertFalse(MACAddress("00:00:00:00:00:00")!.isWakeable)
        XCTAssertFalse(MACAddress("01:00:5E:00:00:FB")!.isWakeable)
        XCTAssertTrue(MACAddress("B4:2E:99:01:02:03")!.isWakeable)
        XCTAssertTrue(MACAddress("02:00:00:00:00:01")!.isLocallyAdministered)
    }

    func testFirstMatchInText() {
        XCTAssertEqual(MACAddress.firstMatch(in: "S/N 12345 MAC: b4-2e-99-aa-bb-cc Model X")?.description, "B4:2E:99:AA:BB:CC")
        XCTAssertEqual(MACAddress.firstMatch(in: "Physical Address. . . : B42E.99AA.BBCC")?.description, "B4:2E:99:AA:BB:CC")
        XCTAssertEqual(MACAddress.firstMatch(in: "LAN MAC B42E99AABBCC")?.description, "B4:2E:99:AA:BB:CC")
        XCTAssertNil(MACAddress.firstMatch(in: "no address here 12:34"))
        XCTAssertNil(MACAddress.firstMatch(in: "FF:FF:FF:FF:FF:FF"))
    }

    func testEUI64() {
        // fe80::b62e:99ff:feaa:bbcc → B4:2E:99:AA:BB:CC
        XCTAssertEqual(MACAddress(eui64InterfaceID: [0xb6, 0x2e, 0x99, 0xff, 0xfe, 0xaa, 0xbb, 0xcc])?.description, "B4:2E:99:AA:BB:CC")
        XCTAssertNil(MACAddress(eui64InterfaceID: [1, 2, 3, 4, 5, 6, 7, 8]))
    }

    func testCodable() throws {
        let mac = MACAddress("B4:2E:99:AA:BB:CC")!
        let data = try JSONEncoder().encode([mac])
        XCTAssertEqual(String(data: data, encoding: .utf8), "[\"B4:2E:99:AA:BB:CC\"]")
        XCTAssertEqual(try JSONDecoder().decode([MACAddress].self, from: data), [mac])
    }
}

final class SubnetTests: XCTestCase {
    func testIPv4Parsing() {
        XCTAssertEqual(IPv4("192.168.1.20")?.value, 0xC0A8_0114)
        XCTAssertEqual(IPv4("192.168.1.20")?.description, "192.168.1.20")
        for bad in ["192.168.1", "256.1.1.1", "a.b.c.d", "1.2.3.4.5", "1..2.3", ""] { XCTAssertNil(IPv4(bad), bad) }
    }

    func testBroadcast() {
        XCTAssertEqual(Subnet(address: "192.168.1.20", mask: "255.255.255.0")?.broadcast.description, "192.168.1.255")
        XCTAssertEqual(Subnet(address: "10.0.5.7", mask: "255.255.252.0")?.broadcast.description, "10.0.7.255")
        XCTAssertEqual(Subnet(address: "172.20.10.3", mask: "255.255.255.240")?.broadcast.description, "172.20.10.15")
    }

    func testHosts() {
        let s24 = Subnet(address: "192.168.1.20", mask: "255.255.255.0")!
        XCTAssertEqual(s24.hosts().count, 254)
        XCTAssertEqual(s24.hosts().first?.description, "192.168.1.1")
        XCTAssertEqual(s24.hosts().last?.description, "192.168.1.254")
        XCTAssertEqual(s24.prefixLength, 24)
        let s16 = Subnet(address: "10.1.2.3", mask: "255.255.0.0")!
        XCTAssertEqual(s16.hosts().count, 254, "large networks are narrowed to our /24")
        XCTAssertEqual(s16.hosts().first?.description, "10.1.2.1")
        XCTAssertEqual(Subnet(address: "10.0.5.7", mask: "255.255.252.0")!.hosts().count, 1022)
        XCTAssertTrue(s24.contains(IPv4("192.168.1.99")!))
        XCTAssertFalse(s24.contains(IPv4("192.168.2.99")!))
    }
}

final class WakePlannerTests: XCTestCase {
    let iface = NetInterface(name: "en0", subnet: Subnet(address: "192.168.1.20", mask: "255.255.255.0")!, index: 4)

    func testLanTargets() {
        let device = Device(name: "PC", mac: MACAddress("B4:2E:99:AA:BB:CC")!, ip: "192.168.1.50", port: 9)
        let targets = WakePlanner.lanTargets(for: device, interface: iface)
        XCTAssertEqual(Set(targets.map(\.host)), ["192.168.1.255", "255.255.255.255", "192.168.1.50"])
        XCTAssertEqual(Set(targets.map(\.port)), [9, 7])
        XCTAssertEqual(targets.count, 6)
        XCTAssertTrue(targets.filter { $0.host != "192.168.1.50" }.allSatisfy(\.isBroadcast))
        XCTAssertFalse(targets.first { $0.host == "192.168.1.50" }!.isBroadcast)
    }

    func testCustomPortAndForeignIP() {
        let device = Device(name: "PC", mac: MACAddress("B4:2E:99:AA:BB:CC")!, ip: "10.9.9.9", port: 4000,
                            broadcastAddress: "192.168.5.255")
        let targets = WakePlanner.lanTargets(for: device, interface: iface)
        XCTAssertEqual(WakePlanner.ports(for: device), [4000, 9, 7])
        XCTAssertFalse(targets.contains { $0.host == "10.9.9.9" }, "IP outside the subnet is not a LAN target")
        XCTAssertEqual(targets.first?.host, "192.168.5.255")
    }

    func testWanTargets() {
        var device = Device(name: "PC", mac: MACAddress("B4:2E:99:AA:BB:CC")!, port: 9)
        XCTAssertTrue(WakePlanner.wanTargets(for: device).isEmpty)
        device.wanHost = "home.example.org"
        device.wanPort = 40009
        XCTAssertEqual(WakePlanner.wanTargets(for: device), [WakeTarget(host: "home.example.org", port: 40009, isBroadcast: false)])
    }

    /// End-to-end: the bytes that leave the socket are a valid magic packet.
    func testSenderDeliversPacketOverLoopback() throws {
        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        XCTAssertGreaterThanOrEqual(fd, 0)
        defer { close(fd) }
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_addr.s_addr = UInt32(0x7f00_0001).bigEndian
        addr.sin_port = 0
        let bound = withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        XCTAssertEqual(bound, 0)
        var len = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &len) } }
        let port = UInt16(bigEndian: addr.sin_port)
        var tv = timeval(tv_sec: 2, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        let mac = MACAddress("B4:2E:99:AA:BB:CC")!
        let packet = MagicPacket.build(mac: mac, secureOn: [1, 2, 3, 4, 5, 6])
        let report = WakeSender.send(packet, to: [WakeTarget(host: "127.0.0.1", port: port, isBroadcast: false)], repeats: 2)
        XCTAssertEqual(report.datagramsSent, 2)
        XCTAssertTrue(report.succeeded)

        var buffer = [UInt8](repeating: 0, count: 512)
        let n = recv(fd, &buffer, buffer.count, 0)
        XCTAssertEqual(n, 108)
        XCTAssertEqual(MagicPacket.targetMAC(of: Data(buffer[0..<max(0, n)])), mac)
    }

    func testUnresolvableHost() {
        let report = WakeSender.send(Data([1]), to: [WakeTarget(host: "no-such-host.invalid", port: 9, isBroadcast: false)])
        XCTAssertFalse(report.succeeded)
        XCTAssertEqual(report.unresolvedHosts, ["no-such-host.invalid"])
    }
}

final class ModelTests: XCTestCase {
    func testShareURLRoundTrip() {
        let device = Device(name: "Oyun PC'si & Ev", mac: MACAddress("B4:2E:99:AA:BB:CC")!, ip: "192.168.1.50", port: 7,
                            icon: .gaming, wanHost: "ev.example.org", wanPort: 40009)
        let url = device.shareURL!
        let copy = Device(shareURL: url)
        XCTAssertEqual(copy?.name, device.name)
        XCTAssertEqual(copy?.mac, device.mac)
        XCTAssertEqual(copy?.ip, "192.168.1.50")
        XCTAssertEqual(copy?.port, 7)
        XCTAssertEqual(copy?.icon, .gaming)
        XCTAssertEqual(copy?.wanHost, "ev.example.org")
        XCTAssertEqual(copy?.wanPort, 40009)
        XCTAssertNil(Device(shareURL: URL(string: "wakebeam://add?name=x")!))
    }
}
