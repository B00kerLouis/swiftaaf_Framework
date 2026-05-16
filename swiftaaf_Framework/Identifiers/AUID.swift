import Foundation

public struct AUID: Hashable, Comparable, CustomStringConvertible, Codable {
    public private(set) var bytesLE: [UInt8]

    public init(_ hex: String) throws {
        var cleaned = hex.lowercased()
        cleaned = cleaned.replacingOccurrences(of: "urn:", with: "")
        cleaned = cleaned.replacingOccurrences(of: "uuid:", with: "")
        cleaned = cleaned.trimmingCharacters(in: CharacterSet(charactersIn: "{}"))
        cleaned = cleaned.replacingOccurrences(of: "-", with: "")

        guard cleaned.count == 32 else {
            throw AAFError.invalidValue("badly formed hexadecimal UUID string")
        }
        guard let bytes = Self.parseHex(cleaned), bytes.count == 16 else {
            throw AAFError.invalidValue("badly formed hexadecimal UUID string")
        }
        self.bytesLE = Self.bigEndianToLittleEndian(bytes)
    }

    public init(uuid: UUID) {
        self.bytesLE = Self.bigEndianToLittleEndian(uuid.uuidBytes)
    }

    public init(bytesLE: some Collection<UInt8>) throws {
        let bytes = Array(bytesLE)
        guard bytes.count == 16 else {
            throw AAFError.invalidValue("AUID little-endian byte count must be 16")
        }
        self.bytesLE = bytes
    }

    public init(bytesBE: some Collection<UInt8>) throws {
        let bytes = Array(bytesBE)
        guard bytes.count == 16 else {
            throw AAFError.invalidValue("AUID big-endian byte count must be 16")
        }
        self.bytesLE = Self.bigEndianToLittleEndian(bytes)
    }

    public init(integer: UInt64) {
        self.bytesLE = Self.bigEndianToLittleEndian(AAFBigUInt(integer).padded(toByteCount: 16))
    }

    public init(integer: AAFBigUInt) {
        self.bytesLE = Self.bigEndianToLittleEndian(integer.padded(toByteCount: 16))
    }

    public var bytesBE: [UInt8] {
        Self.littleEndianToBigEndian(bytesLE)
    }

    public var integer: AAFBigUInt {
        AAFBigUInt(bigEndianBytes: bytesBE)
    }

    public var hex: String {
        integer.hexString(paddedToByteCount: 16)
    }

    public var uuid: UUID {
        UUID(uuidString: description)!
    }

    public var data1: UInt32 {
        UInt32(bytesLE[0])
            | (UInt32(bytesLE[1]) << 8)
            | (UInt32(bytesLE[2]) << 16)
            | (UInt32(bytesLE[3]) << 24)
    }

    public var data2: UInt16 {
        UInt16(bytesLE[4]) | (UInt16(bytesLE[5]) << 8)
    }

    public var data3: UInt16 {
        UInt16(bytesLE[6]) | (UInt16(bytesLE[7]) << 8)
    }

    public var data4: [UInt8] {
        Array(bytesLE[8..<16])
    }

    public var description: String {
        let value = hex
        return "\(value.prefix(8))-\(value.dropFirst(8).prefix(4))-\(value.dropFirst(12).prefix(4))-\(value.dropFirst(16).prefix(4))-\(value.dropFirst(20))"
    }

    public static func < (lhs: AUID, rhs: AUID) -> Bool {
        lhs.integer < rhs.integer
    }

    private static func bigEndianToLittleEndian(_ bytes: [UInt8]) -> [UInt8] {
        [bytes[3], bytes[2], bytes[1], bytes[0],
         bytes[5], bytes[4],
         bytes[7], bytes[6]] + bytes[8..<16]
    }

    private static func littleEndianToBigEndian(_ bytes: [UInt8]) -> [UInt8] {
        [bytes[3], bytes[2], bytes[1], bytes[0],
         bytes[5], bytes[4],
         bytes[7], bytes[6]] + bytes[8..<16]
    }

    private static func parseHex(_ string: String) -> [UInt8]? {
        guard string.count % 2 == 0 else {
            return nil
        }

        var result: [UInt8] = []
        result.reserveCapacity(string.count / 2)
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
}

private extension UUID {
    var uuidBytes: [UInt8] {
        withUnsafeBytes(of: uuid) { Array($0) }
    }
}
