import Foundation

public struct MobID: Hashable, Comparable, CustomStringConvertible {
    public private(set) var bytesLE: [UInt8]

    public init() {
        self.bytesLE = Array(repeating: 0, count: 32)
    }

    public init(_ urn: String) throws {
        self.init()
        try setURN(urn)
    }

    public init(bytesLE: some Collection<UInt8>) throws {
        let bytes = Array(bytesLE)
        guard bytes.count == 32 else {
            throw AAFError.invalidValue("MobID little-endian byte count must be 32")
        }
        self.bytesLE = bytes
    }

    public init(integer: UInt64) {
        self.bytesLE = AAFBigUInt(integer).padded(toByteCount: 32)
    }

    public init(integer: AAFBigUInt) {
        self.bytesLE = integer.padded(toByteCount: 32)
    }

    public static func new() -> MobID {
        var mobID = MobID()
        mobID.smpteLabel = [
            0x06, 0x0a, 0x2b, 0x34,
            0x01, 0x01, 0x01, 0x05,
            0x01, 0x01, 0x0f, 0x20
        ]
        mobID.length = 0x13
        mobID.instanceHigh = 0x00
        mobID.instanceMid = 0x00
        mobID.instanceLow = 0x00
        mobID.material = AUID(uuid: UUID())
        return mobID
    }

    public var material: AUID {
        get {
            try! AUID(bytesLE: bytesLE[16..<32])
        }
        set {
            bytesLE.replaceSubrange(16..<32, with: newValue.bytesLE)
        }
    }

    public var materialUUID: UUID {
        get {
            material.uuid
        }
        set {
            material = AUID(uuid: newValue)
        }
    }

    public var smpteLabel: [UInt8] {
        get {
            Array(bytesLE[0..<12])
        }
        set {
            precondition(newValue.count == 12, "SMPTELabel must contain 12 bytes")
            bytesLE.replaceSubrange(0..<12, with: newValue)
        }
    }

    public var length: UInt8 {
        get { bytesLE[12] }
        set { bytesLE[12] = newValue }
    }

    public var instanceHigh: UInt8 {
        get { bytesLE[13] }
        set { bytesLE[13] = newValue }
    }

    public var instanceMid: UInt8 {
        get { bytesLE[14] }
        set { bytesLE[14] = newValue }
    }

    public var instanceLow: UInt8 {
        get { bytesLE[15] }
        set { bytesLE[15] = newValue }
    }

    public var data1: UInt32 {
        get {
            UInt32(bytesLE[16])
                | (UInt32(bytesLE[17]) << 8)
                | (UInt32(bytesLE[18]) << 16)
                | (UInt32(bytesLE[19]) << 24)
        }
        set {
            bytesLE[16] = UInt8(newValue & 0xff)
            bytesLE[17] = UInt8((newValue >> 8) & 0xff)
            bytesLE[18] = UInt8((newValue >> 16) & 0xff)
            bytesLE[19] = UInt8((newValue >> 24) & 0xff)
        }
    }

    public var data2: UInt16 {
        get {
            UInt16(bytesLE[20]) | (UInt16(bytesLE[21]) << 8)
        }
        set {
            bytesLE[20] = UInt8(newValue & 0xff)
            bytesLE[21] = UInt8((newValue >> 8) & 0xff)
        }
    }

    public var data3: UInt16 {
        get {
            UInt16(bytesLE[22]) | (UInt16(bytesLE[23]) << 8)
        }
        set {
            bytesLE[22] = UInt8(newValue & 0xff)
            bytesLE[23] = UInt8((newValue >> 8) & 0xff)
        }
    }

    public var data4: [UInt8] {
        get {
            Array(bytesLE[24..<32])
        }
        set {
            precondition(newValue.count == 8, "Data4 must contain 8 bytes")
            bytesLE.replaceSubrange(24..<32, with: newValue)
        }
    }

    public var dictionary: [String: Any] {
        [
            "material": [
                "Data1": data1,
                "Data2": data2,
                "Data3": data3,
                "Data4": data4
            ],
            "length": length,
            "instanceHigh": instanceHigh,
            "instanceMid": instanceMid,
            "instanceLow": instanceLow,
            "SMPTELabel": smpteLabel
        ]
    }

    public var integer: AAFBigUInt {
        AAFBigUInt(bigEndianBytes: bytesLE)
    }

    public var urn: String {
        let label = smpteLabel
        let d4 = data4

        if label[11] == 0x00,
           d4[0] == 0x06, d4[1] == 0x0e,
           d4[2] == 0x2b, d4[3] == 0x34,
           d4[4] == 0x7f, d4[5] == 0x7f {
            return String(format: "urn:smpte:umid:%02x%02x%02x%02x.%02x%02x%02x%02x.%02x%02x%02x%02x.%02x%02x%02x%02x.%02x%02x%02x%02x.%02x%02x%02x%02x.%08x.%04x%04x",
                          label[0], label[1], label[2], label[3],
                          label[4], label[5], label[6], label[7],
                          label[8], label[9], label[10], label[11],
                          length,
                          instanceHigh, instanceMid, instanceLow,
                          d4[0], d4[1], d4[2], d4[3],
                          d4[4], d4[5], d4[6], d4[7],
                          data1, data2, data3)
        }

        return String(format: "urn:smpte:umid:%02x%02x%02x%02x.%02x%02x%02x%02x.%02x%02x%02x%02x.%02x%02x%02x%02x.%08x.%04x%04x.%02x%02x%02x%02x.%02x%02x%02x%02x",
                      label[0], label[1], label[2], label[3],
                      label[4], label[5], label[6], label[7],
                      label[8], label[9], label[10], label[11],
                      length,
                      instanceHigh, instanceMid, instanceLow,
                      data1, data2, data3,
                      d4[0], d4[1], d4[2], d4[3],
                      d4[4], d4[5], d4[6], d4[7])
    }

    public var description: String {
        urn
    }

    public mutating func setDictionary(_ dictionary: [String: Any]) throws {
        length = dictionary["length"] as? UInt8 ?? 0
        instanceHigh = dictionary["instanceHigh"] as? UInt8 ?? 0
        instanceMid = dictionary["instanceMid"] as? UInt8 ?? 0
        instanceLow = dictionary["instanceLow"] as? UInt8 ?? 0

        if let material = dictionary["material"] as? [String: Any] {
            data1 = material["Data1"] as? UInt32 ?? 0
            data2 = material["Data2"] as? UInt16 ?? 0
            data3 = material["Data3"] as? UInt16 ?? 0
            data4 = try Self.byteArray(material["Data4"], count: 8)
        } else {
            data1 = 0
            data2 = 0
            data3 = 0
            data4 = Array(repeating: 0, count: 8)
        }

        smpteLabel = try Self.byteArray(dictionary["SMPTELabel"], count: 12)
    }

    public mutating func setURN(_ value: String) throws {
        var text = value.lowercased()
        for item in ["urn:smpte:umid:", ".", "-", "0x"] {
            text = text.replacingOccurrences(of: item, with: "")
        }

        guard text.count == 64, let bytes = Self.parseHex(text), bytes.count == 32 else {
            throw AAFError.invalidValue("badly formed MobID URN")
        }

        smpteLabel = Array(bytes[0..<12])
        length = bytes[12]
        instanceHigh = bytes[13]
        instanceMid = bytes[14]
        instanceLow = bytes[15]

        let probe = Array(bytes[16..<22])
        if smpteLabel[11] == 0x00,
           probe == [0x06, 0x0e, 0x2b, 0x34, 0x7f, 0x7f] {
            data4 = Array(bytes[16..<24])
            data1 = UInt32(bytes[24]) << 24 | UInt32(bytes[25]) << 16 | UInt32(bytes[26]) << 8 | UInt32(bytes[27])
            data2 = UInt16(bytes[28]) << 8 | UInt16(bytes[29])
            data3 = UInt16(bytes[30]) << 8 | UInt16(bytes[31])
        } else {
            data1 = UInt32(bytes[16]) << 24 | UInt32(bytes[17]) << 16 | UInt32(bytes[18]) << 8 | UInt32(bytes[19])
            data2 = UInt16(bytes[20]) << 8 | UInt16(bytes[21])
            data3 = UInt16(bytes[22]) << 8 | UInt16(bytes[23])
            data4 = Array(bytes[24..<32])
        }
    }

    public static func < (lhs: MobID, rhs: MobID) -> Bool {
        lhs.integer < rhs.integer
    }

    private static func parseHex(_ string: String) -> [UInt8]? {
        guard string.count % 2 == 0 else {
            return nil
        }
        var result: [UInt8] = []
        var index = string.startIndex
        while index < string.endIndex {
            let next = string.index(index, offsetBy: 2)
            guard let byte = UInt8(string[index..<next], radix: 16) else {
                return nil
            }
            result.append(byte)
            index = next
        }
        return result
    }

    private static func byteArray(_ value: Any?, count: Int) throws -> [UInt8] {
        guard let value else {
            return Array(repeating: 0, count: count)
        }

        if let bytes = value as? [UInt8] {
            guard bytes.count == count else {
                throw AAFError.invalidValue("expected \(count) bytes")
            }
            return bytes
        }

        if let values = value as? [Int] {
            guard values.count == count else {
                throw AAFError.invalidValue("expected \(count) bytes")
            }
            return values.map { UInt8($0) }
        }

        throw AAFError.invalidValue("expected byte array")
    }
}
