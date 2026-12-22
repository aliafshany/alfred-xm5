// Reads and changes the settings of a Sony WH-1000XM5 over its Bluetooth
// control channel, then disconnects from that channel. Nothing stays running.
//
//   xm5 get                 print the current settings as JSON
//   xm5 set KEY VALUE ...   change settings, then print them as JSON
//
// Keys: mode nc|ambient|off, level 1-20, voice 0|1, chat 0|1, dsee 0|1,
//       preset off|bright|excited|mellow|relaxed|vocal|treble|bass|speech|manual|custom1|custom2,
//       eq CLEARBASS,400,1K,2.5K,6.3K,16K   (each -10 to 10, saved in Manual)
//
// Protocol: https://github.com/aecca/sound-connect (MIT), Gadgetbridge and
// SonyHeadphonesClient.
import CoreBluetooth
import Foundation
import IOBluetooth

let presets: [(String, UInt8)] = [
    ("off", 0x00), ("bright", 0x10), ("excited", 0x11), ("mellow", 0x12), ("relaxed", 0x13), ("vocal", 0x14),
    ("treble", 0x15), ("bass", 0x16), ("speech", 0x17), ("manual", 0xa0), ("custom1", 0xa1), ("custom2", 0xa2),
]

func finish(_ object: [String: Any], _ code: Int32) -> Never {
    let data = try! JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    print(String(decoding: data, as: UTF8.self))
    exit(code)
}

final class Link: NSObject, IOBluetoothRFCOMMChannelDelegate {
    var channel: IOBluetoothRFCOMMChannel?
    var opened: IOReturn?
    var closed = false
    private var buffer: [UInt8] = []
    private var seq: UInt8 = 0
    private var acked = false
    private var replies: [[UInt8]] = []

    func rfcommChannelOpenComplete(_ c: IOBluetoothRFCOMMChannel!, status error: IOReturn) { opened = error }
    func rfcommChannelClosed(_ c: IOBluetoothRFCOMMChannel!) { closed = true }
    func rfcommChannelData(_ c: IOBluetoothRFCOMMChannel!, data: UnsafeMutableRawPointer!, length: Int) {
        buffer += UnsafeRawBufferPointer(start: data, count: length)
        while let end = buffer.firstIndex(of: 0x3c) {
            let frame = Array(buffer[..<end])
            buffer.removeSubrange(...end)
            guard let start = frame.lastIndex(of: 0x3e) else { continue }
            receive(Array(frame[(start + 1)...]))
        }
    }

    private func receive(_ escaped: [UInt8]) {
        var b: [UInt8] = []
        var i = 0
        while i < escaped.count {
            if escaped[i] == 0x3d {
                i += 1
                guard i < escaped.count else { return }
                b.append(escaped[i] | 0x10)
            } else {
                b.append(escaped[i])
            }
            i += 1
        }
        guard b.count >= 7, let sum = b.popLast(), b.reduce(0, &+) == sum else { return }
        if b[0] == 0x01 {
            seq = b[1]
            acked = true
        } else {
            write(kind: 0x01, seq: 1 &- b[1], [])
            if b[0] == 0x0c { replies.append(Array(b[6...])) }
        }
    }

    private func write(kind: UInt8, seq: UInt8, _ payload: [UInt8]) {
        var body = [kind, seq, 0, 0, 0, UInt8(payload.count)] + payload
        body.append(body.reduce(0, &+))
        var out: [UInt8] = [0x3e]
        for b in body { out += (0x3c...0x3e).contains(b) ? [0x3d, b & 0xef] : [b] }
        out.append(0x3c)
        _ = channel?.writeSync(&out, length: UInt16(out.count))
    }

    func wait(_ seconds: Double, until done: () -> Bool) -> Bool {
        let limit = Date(timeIntervalSinceNow: seconds)
        while !done() {
            if closed || Date() >= limit { return done() }
            RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.02))
        }
        return true
    }

    /// Sends a request and waits for its ACK, and for the reply `match` accepts.
    func ask(_ payload: [UInt8], _ match: (([UInt8]) -> Bool)? = nil) -> [UInt8]? {
        for _ in 0..<2 {
            acked = false
            replies = []
            write(kind: 0x0c, seq: seq, payload)
            guard wait(1, until: { acked }) else { continue }
            guard let match else { return [] }
            if wait(1, until: { replies.contains(where: match) }) { return replies.last(where: match) }
        }
        return nil
    }

    func get(_ opcode: UInt8, _ type: UInt8, count: Int) -> [UInt8]? {
        ask([opcode, type]) { $0.count >= count && $0[0] == opcode + 1 && $0[1] == type }
    }

    func close() {
        channel?.setDelegate(nil)
        channel?.close()
        // Let the close reach the headphones before the process ends.
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.15))
    }
}

func fail(_ message: String, _ link: Link? = nil) -> Never {
    link?.close()
    finish(["error": message], 1)
}

// MARK: Arguments, all checked before anything is sent

let args = Array(CommandLine.arguments.dropFirst())
var changes: [(key: String, value: String)] = []
switch args.first {
case "get" where args.count == 1: break
case "set" where args.count >= 3 && args.count % 2 == 1:
    changes = stride(from: 1, to: args.count, by: 2).map { (args[$0], args[$0 + 1]) }
default: fail("Usage: xm5 get | xm5 set KEY VALUE ...")
}
func bands(_ value: String) -> [Int]? {
    let v = value.split(separator: ",").compactMap { Int($0) }
    return v.count == 6 && value.split(separator: ",").count == 6 && v.allSatisfy { (-10...10).contains($0) } ? v : nil
}
for (key, value) in changes {
    let ok: Bool
    switch key {
    case "mode": ok = ["nc", "ambient", "off"].contains(value)
    case "level": ok = Int(value).map { (1...20).contains($0) } ?? false
    case "voice", "chat", "dsee": ok = ["0", "1"].contains(value)
    case "preset": ok = presets.contains { $0.0 == value }
    case "eq": ok = bands(value) != nil
    default: ok = false
    }
    if !ok { fail("Invalid setting: \(key) \(value)") }
}

// MARK: Bluetooth permission: the first run makes macOS ask, so wait for the answer

if CBManager.authorization == .notDetermined {
    let manager = CBCentralManager(delegate: nil, queue: nil)
    let limit = Date(timeIntervalSinceNow: 60)
    while CBManager.authorization == .notDetermined, Date() < limit {
        RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.1))
    }
    _ = manager
}
guard CBManager.authorization == .allowedAlways else {
    fail("Allow XM5 Helper in System Settings > Privacy & Security > Bluetooth, then refresh")
}

// MARK: Connect

let devices = (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice]) ?? []
guard let device = devices.first(where: { $0.isConnected() && ($0.name ?? "").contains("WH-1000XM5") }) else {
    fail("XM5 is not connected to this Mac")
}
var uuid = UUID(uuidString: "956C7B26-D49A-4BA8-B03F-B17D393CB6E2")!.uuid
let service = withUnsafeBytes(of: &uuid) { IOBluetoothSDPUUID(bytes: $0.baseAddress, length: 16) }
if device.getServiceRecord(for: service) == nil {
    device.performSDPQuery(nil)
    let limit = Date(timeIntervalSinceNow: 4)
    while device.getServiceRecord(for: service) == nil, Date() < limit {
        RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.05))
    }
}
var channelID: BluetoothRFCOMMChannelID = 0
guard let record = device.getServiceRecord(for: service), record.getRFCOMMChannelID(&channelID) == kIOReturnSuccess else {
    fail("XM5 control service not found")
}
let link = Link()
var channel: IOBluetoothRFCOMMChannel?
let status = device.openRFCOMMChannelAsync(&channel, withChannelID: channelID, delegate: link)
link.channel = channel
guard status == kIOReturnSuccess, link.wait(6, until: { link.opened != nil }), link.opened == kIOReturnSuccess else {
    fail(String(format: "Could not open the control channel (0x%08x)", UInt32(bitPattern: link.opened ?? status)), link)
}
guard link.ask([0x00, 0x00], { $0[0] == 0x01 }) != nil else { fail("XM5 did not answer", link) }

// MARK: Change

if changes.contains(where: { ["mode", "level", "voice"].contains($0.key) }) {
    // Noise control goes out as a whole, so start from the current state.
    guard var n = link.get(0x66, 0x17, count: 7), n.count == 7 else { fail("Could not read noise control", link) }
    n[0] = 0x68
    n[2] = 0x01
    for (key, value) in changes {
        switch key {
        case "mode":
            n[3] = value == "off" ? 0 : 1
            n[4] = value == "ambient" ? 1 : 0
        case "level": n[6] = UInt8(value)!
        case "voice": n[5] = UInt8(value)!
        default: break
        }
    }
    n[6] = min(max(n[6], 1), 20)
    if link.ask(n) == nil { fail("XM5 did not accept noise control", link) }
}
for (key, value) in changes {
    let payload: [UInt8]
    switch key {
    case "chat": payload = [0xf8, 0x0c, value == "1" ? 0 : 1, 0x01]
    case "dsee": payload = [0xe8, 0x01, UInt8(value)!]
    case "preset": payload = [0x58, 0x00, presets.first { $0.0 == value }!.1, 0x00]
    case "eq": payload = [0x58, 0x00, 0xa0, 0x06] + bands(value)!.map { UInt8($0 + 10) }
    default: continue
    }
    if link.ask(payload) == nil { fail("XM5 did not accept \(key)", link) }
}
if !changes.isEmpty { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2)) }

// MARK: Read back

var state: [String: Any] = ["name": device.name ?? "WH-1000XM5"]
if let r = link.get(0x22, 0x00, count: 4) { state["battery"] = Int(r[2]); state["charging"] = r[3] == 1 }
if let r = link.get(0x12, 0x02, count: 3) {
    state["codec"] = [0x01: "SBC", 0x02: "AAC", 0x10: "LDAC"][r[2]] ?? String(format: "0x%02x", r[2])
}
if let r = link.get(0x66, 0x17, count: 7), r.count == 7 {
    state["mode"] = r[3] == 0 ? "off" : r[4] == 1 ? "ambient" : "nc"
    state["voice"] = r[5] == 1
    state["level"] = Int(r[6])
}
if let r = link.get(0xf6, 0x0c, count: 3) { state["chat"] = r[2] == 0 }
if let r = link.get(0xe6, 0x01, count: 3) { state["dsee"] = r[2] == 1 }
if let r = link.get(0x56, 0x00, count: 10), r[3] == 6 {
    state["preset"] = presets.first { $0.1 == r[2] }?.0 ?? String(format: "0x%02x", r[2])
    state["eq"] = r[4..<10].map { Int(min($0, 20)) - 10 }
}
link.close()
finish(state, 0)
