import Foundation

public enum AAFByteOrder: String {
    case big
    case little
}

public struct EndianDataReader {
    public private(set) var data: Data
    public private(set) var offset: Int

    public init(data: Data, offset: Int = 0) {
        self.data = data
        self.offset = offset
    }

    public var remainingCount: Int {
        max(0, data.count - offset)
    }

    public mutating func readData(count: Int) throws -> Data {
        guard count >= 0 else {
            throw AAFError.invalidValue("count must be non-negative")
        }
        guard offset + count <= data.count else {
            throw AAFError.endOfData(expected: count, actual: remainingCount)
        }
        let result = data.subdata(in: offset..<(offset + count))
        offset += count
        return result
    }

    public mutating func readUInt8() throws -> UInt8 {
        try readData(count: 1)[0]
    }

    public mutating func readUInt16LE() throws -> UInt16 {
        UInt16(littleEndianBytes: try readData(count: 2))
    }

    public mutating func readUInt16BE() throws -> UInt16 {
        UInt16(bigEndianBytes: try readData(count: 2))
    }

    public mutating func readUInt32LE() throws -> UInt32 {
        UInt32(littleEndianBytes: try readData(count: 4))
    }

    public mutating func readUInt32BE() throws -> UInt32 {
        UInt32(bigEndianBytes: try readData(count: 4))
    }

    public mutating func readInt32BE() throws -> Int32 {
        Int32(bitPattern: try readUInt32BE())
    }

    public mutating func readUInt64LE() throws -> UInt64 {
        UInt64(littleEndianBytes: try readData(count: 8))
    }

    public mutating func readInt64LE() throws -> Int64 {
        Int64(bitPattern: try readUInt64LE())
    }

    public mutating func readUInt64BE() throws -> UInt64 {
        UInt64(bigEndianBytes: try readData(count: 8))
    }

    public mutating func readInt64BE() throws -> Int64 {
        Int64(bitPattern: try readUInt64BE())
    }

    public mutating func readSID() throws -> UInt32? {
        BinaryPrimitives.decodeSID(try readUInt32LE())
    }
}

public struct EndianDataWriter {
    public private(set) var data: Data

    public init(data: Data = Data()) {
        self.data = data
    }

    public mutating func writeUInt8(_ value: UInt8) {
        data.append(value)
    }

    public mutating func writeUInt16LE(_ value: UInt16) {
        data.append(contentsOf: value.littleEndianBytes)
    }

    public mutating func writeUInt32LE(_ value: UInt32) {
        data.append(contentsOf: value.littleEndianBytes)
    }

    public mutating func writeUInt64LE(_ value: UInt64) {
        data.append(contentsOf: value.littleEndianBytes)
    }

    public mutating func writeInt64LE(_ value: Int64) {
        writeUInt64LE(UInt64(bitPattern: value))
    }

    public mutating func writeSID(_ value: UInt32?) {
        writeUInt32LE(BinaryPrimitives.encodeSID(value))
    }

    public mutating func writeData(_ value: Data) {
        data.append(value)
    }
}

public enum BinaryPrimitives {
    public static func decodeSID(_ sid: UInt32) -> UInt32? {
        sid == 0xffff_ffff ? nil : sid
    }

    public static func encodeSID(_ sid: UInt32?) -> UInt32 {
        sid ?? 0xffff_ffff
    }

    public static func readFileTime(_ reader: inout EndianDataReader) throws -> UInt64 {
        try reader.readUInt64LE()
    }

    public static func writeFileTime(_ value: UInt64, to writer: inout EndianDataWriter) {
        writer.writeUInt64LE(value)
    }

    public static func decodeUTF16LE(_ data: Data) -> String {
        let string = String(data: data, encoding: .utf16LittleEndian) ?? String(decoding: data, as: UTF8.self)
        if let nullIndex = string.firstIndex(of: "\0") {
            return String(string[..<nullIndex])
        }
        return string
    }

    public static func encodeUTF16LE(_ string: String) -> Data {
        var data = string.data(using: .utf16LittleEndian) ?? Data()
        data.append(contentsOf: [0, 0])
        return data
    }

    public static func encodeUInt16LE(_ value: UInt16) -> Data {
        Data(value.littleEndianBytes)
    }

    public static func encodeUInt32LE(_ value: UInt32) -> Data {
        Data(value.littleEndianBytes)
    }

    public static func encodeUInt8(_ value: UInt8) -> Data {
        Data([value])
    }

    public static func encodeUTF16Array(_ values: [String]) -> Data {
        values.reduce(into: Data()) { result, value in
            result.append(encodeUTF16LE(value))
        }
    }

    public static func encodeAUIDArray(_ values: [AUID]) -> Data {
        values.reduce(into: Data()) { result, value in
            result.append(contentsOf: value.bytesLE)
        }
    }

    public static func str2auid(_ value: String?) -> Any? {
        guard let value else {
            return nil
        }
        guard value.count >= 32 else {
            return value
        }
        if let auid = try? AUID(value) {
            return auid
        }
        return value
    }

    public static func encodeInt64LE(_ value: Int64) -> Data {
        Data(UInt64(bitPattern: value).littleEndianBytes)
    }

    public static func unpackUInt16LE(from buffer: some Collection<UInt8>, offset: Int) throws -> UInt16 {
        let bytes = Array(buffer)
        guard offset >= 0, offset + 2 <= bytes.count else {
            throw AAFError.endOfData(expected: 2, actual: max(0, bytes.count - offset))
        }
        return UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
    }

    public static func unpackUInt32LE(from buffer: some Collection<UInt8>, offset: Int) throws -> UInt32 {
        let bytes = Array(buffer)
        guard offset >= 0, offset + 4 <= bytes.count else {
            throw AAFError.endOfData(expected: 4, actual: max(0, bytes.count - offset))
        }
        return UInt32(bytes[offset])
            | (UInt32(bytes[offset + 1]) << 8)
            | (UInt32(bytes[offset + 2]) << 16)
            | (UInt32(bytes[offset + 3]) << 24)
    }

    public static func unpackUInt64LE(from buffer: some Collection<UInt8>, offset: Int) throws -> UInt64 {
        let bytes = Array(buffer)
        guard offset >= 0, offset + 8 <= bytes.count else {
            throw AAFError.endOfData(expected: 8, actual: max(0, bytes.count - offset))
        }
        var value: UInt64 = 0
        for index in 0..<8 {
            value |= UInt64(bytes[offset + index]) << UInt64(index * 8)
        }
        return value
    }

    public static func intFromBytes(_ bytes: some Collection<UInt8>, byteOrder: AAFByteOrder = .big) -> AAFBigUInt {
        switch byteOrder {
        case .big:
            return AAFBigUInt(bigEndianBytes: bytes)
        case .little:
            return AAFBigUInt(bigEndianBytes: Array(bytes).reversed())
        }
    }

    public static func bytesFromInt(_ value: AAFBigUInt, length: Int, byteOrder: AAFByteOrder = .big) throws -> [UInt8] {
        guard length >= 0 else {
            throw AAFError.invalidValue("length must be non-negative")
        }
        let bytes = value.padded(toByteCount: length)
        switch byteOrder {
        case .big:
            return bytes
        case .little:
            return bytes.reversed()
        }
    }

    public static func squeezeName(_ name: String, size: Int) -> String {
        guard size >= 0 else {
            return ""
        }
        let characters = Array(name)
        guard characters.count > size else {
            return name
        }
        guard size > 0 else {
            return ""
        }

        let half = size / 2
        var result: [Character] = []
        result.reserveCapacity(size)

        for index in 0..<size {
            if index < half {
                result.append(characters[index])
            } else if index == half {
                result.append("-")
            } else {
                result.append(characters[characters.count - (size - index)])
            }
        }
        return String(result)
    }

    public static func mangleName(_ name: String, pid: UInt32, size: Int) -> String {
        let suffix = String(pid, radix: 16)
        let maxSize = size - suffix.count - 2
        let squeezed = squeezeName(name, size: max(0, maxSize))
        return "\(squeezed)-\(suffix)"
    }

    public static func rescale(value: Double, currentRate: Double, newRate: Double) -> Double {
        (value * newRate) / currentRate
    }
}

extension FixedWidthInteger {
    var littleEndianBytes: [UInt8] {
        var value = self.littleEndian
        return withUnsafeBytes(of: &value) { Array($0) }
    }

    var bigEndianBytes: [UInt8] {
        var value = self.bigEndian
        return withUnsafeBytes(of: &value) { Array($0) }
    }
}

extension UInt16 {
    init(littleEndianBytes data: Data) {
        self = UInt16(data[0]) | (UInt16(data[1]) << 8)
    }

    init(bigEndianBytes data: Data) {
        self = (UInt16(data[0]) << 8) | UInt16(data[1])
    }
}

extension UInt32 {
    init(littleEndianBytes data: Data) {
        self = UInt32(data[0])
            | (UInt32(data[1]) << 8)
            | (UInt32(data[2]) << 16)
            | (UInt32(data[3]) << 24)
    }

    init(bigEndianBytes data: Data) {
        self = (UInt32(data[0]) << 24)
            | (UInt32(data[1]) << 16)
            | (UInt32(data[2]) << 8)
            | UInt32(data[3])
    }
}

extension UInt64 {
    init(littleEndianBytes data: Data) {
        var value: UInt64 = 0
        for index in 0..<8 {
            value |= UInt64(data[index]) << UInt64(index * 8)
        }
        self = value
    }

    init(bigEndianBytes data: Data) {
        var value: UInt64 = 0
        for byte in data {
            value = (value << 8) | UInt64(byte)
        }
        self = value
    }
}
