import Foundation

public struct AAFDNXFrameHeader: Equatable {
    public let cid: Int
    public let width: Int
    public let height: Int
    public let bitDepth: Int
    public let interlaced: Bool

    public init(cid: Int, width: Int, height: Int, bitDepth: Int, interlaced: Bool) {
        self.cid = cid
        self.width = width
        self.height = height
        self.bitDepth = bitDepth
        self.interlaced = interlaced
    }
}

public enum AAFVideo {
    public static let dnxHDFrameSizes: [Int: Int] = [
        1235: 917_504,
        1237: 606_208,
        1238: 917_504,
        1241: 917_504,
        1242: 606_208,
        1243: 917_504,
        1244: 606_208,
        1250: 458_752,
        1251: 458_752,
        1252: 303_104,
        1253: 188_416,
        1256: 1_835_008,
        1258: 212_992,
        1259: 417_792,
        1260: 835_584
    ]

    public static let dnxHRCompressionRatio: [Int: (numerator: Int, denominator: Int)] = [
        1270: (57_344, 255),
        1271: (28_672, 255),
        1272: (28_672, 255),
        1273: (18_944, 255),
        1274: (5_888, 255)
    ]

    public static let dnxCompressionAUIDs: [Int: AUID] = [
        1235: try! AUID("04010202-7101-0000-060e-2b340401010a"),
        1236: try! AUID("04010202-7102-0000-060e-2b340401010a"),
        1237: try! AUID("04010202-7103-0000-060e-2b340401010a"),
        1238: try! AUID("04010202-7104-0000-060e-2b340401010a"),
        1241: try! AUID("04010202-7107-0000-060e-2b340401010a"),
        1242: try! AUID("04010202-7108-0000-060e-2b340401010a"),
        1243: try! AUID("04010202-7109-0000-060e-2b340401010a"),
        1244: try! AUID("04010202-710a-0000-060e-2b340401010a"),
        1250: try! AUID("04010202-7110-0000-060e-2b340401010a"),
        1251: try! AUID("04010202-7111-0000-060e-2b340401010a"),
        1252: try! AUID("04010202-7112-0000-060e-2b340401010a"),
        1253: try! AUID("04010202-7113-0000-060e-2b340401010a"),
        1256: try! AUID("04010202-7116-0000-060e-2b340401010a"),
        1257: try! AUID("04010202-7117-0000-060e-2b340401010a"),
        1258: try! AUID("04010202-7118-0000-060e-2b340401010a"),
        1259: try! AUID("04010202-7119-0000-060e-2b340401010a"),
        1260: try! AUID("04010202-711a-0000-060e-2b340401010a"),
        1270: try! AUID("04010202-7124-0000-060e-2b340401010d"),
        1271: try! AUID("04010202-7125-0000-060e-2b340401010d"),
        1272: try! AUID("04010202-7126-0000-060e-2b340401010d"),
        1273: try! AUID("04010202-7127-0000-060e-2b340401010d"),
        1274: try! AUID("04010202-7128-0000-060e-2b340401010d")
    ]

    public static func dnxFrameSize(cid: Int, width: Int? = nil, height: Int? = nil) throws -> Int {
        if let size = dnxHDFrameSizes[cid] {
            return size
        }
        guard let ratio = dnxHRCompressionRatio[cid], let width, let height else {
            throw AAFError.invalidValue("unknown DNxHD/DNxHR cid: \(cid)")
        }
        let macroblockRows = (height + 15) / 16
        let macroblockColumns = (width + 15) / 16
        var size = macroblockRows * macroblockColumns * ratio.numerator / ratio.denominator
        size = (size + 2_048) / 4_096 * 4_096
        return max(size, 8_192)
    }

    public static func validDNXPrefix(_ prefix: UInt64) -> Bool {
        if prefix == 0x0000_0280_0100 {
            return true
        }

        let dataOffset = prefix >> 16
        return (prefix & 0xffff_0000_ffff) == 0x0300
            && dataOffset >= 0x0280
            && dataOffset <= 0x2170
            && (dataOffset & 3) == 0
    }

    public static func readDNXFrameHeader(_ data: Data) throws -> AAFDNXFrameHeader {
        let bytes = Array(data)
        guard bytes.count >= 640 else {
            throw AAFError.invalidValue("Invalid DNxHD frame: header too short")
        }

        let prefix = readUInt48BE(bytes, 0) & 0xffff_ffff_ff00
        guard validDNXPrefix(prefix) else {
            throw AAFError.invalidValue(String(format: "Invalid DNxHD frame: unknown prefix: 0x%012llX", prefix))
        }

        let height = Int(readInt16BE(bytes, 24))
        let width = Int(readInt16BE(bytes, 26))
        let cid = Int(readInt32BE(bytes, 40))
        let interlaced = (bytes[5] & 2) != 0
        let depthCode = bytes[33] >> 5
        let bitDepth: Int
        switch depthCode {
        case 1:
            bitDepth = 8
        case 2:
            bitDepth = 10
        case 3:
            bitDepth = 12
        default:
            throw AAFError.invalidValue("Invalid DNxHD frame: unknown bitdepth: \(depthCode)")
        }

        if ((bytes[44] >> 6) & 1) != 0 {
            throw AAFError.invalidValue("DNx 4:4:4 horizontal subsampling is not implemented")
        }

        return AAFDNXFrameHeader(cid: cid, width: width, height: height, bitDepth: bitDepth, interlaced: interlaced)
    }

    public static func iterDNXStream(data: Data) throws -> [Data] {
        let bytes = Array(data)
        var offset = 0
        var packets: [Data] = []
        while offset + 640 <= bytes.count {
            let headerData = Data(bytes[offset..<(offset + 640)])
            let header = try readDNXFrameHeader(headerData)
            let frameSize = try dnxFrameSize(cid: header.cid, width: header.width, height: header.height)
            guard offset + frameSize <= bytes.count else {
                break
            }
            packets.append(Data(bytes[offset..<(offset + frameSize)]))
            offset += frameSize
        }
        return packets
    }

    public static func iterDNXStream(url: URL) throws -> [Data] {
        try iterDNXStream(data: Data(contentsOf: url))
    }

    public static func iterDNXStream(path: String) throws -> [Data] {
        try iterDNXStream(url: URL(fileURLWithPath: path))
    }

    private static func readUInt48BE(_ bytes: [UInt8], _ offset: Int) -> UInt64 {
        var value: UInt64 = 0
        for index in offset..<(offset + 6) {
            value = (value << 8) | UInt64(bytes[index])
        }
        return value
    }

    private static func readInt16BE(_ bytes: [UInt8], _ offset: Int) -> Int16 {
        let value = UInt16(bytes[offset]) << 8 | UInt16(bytes[offset + 1])
        return Int16(bitPattern: value)
    }

    private static func readInt32BE(_ bytes: [UInt8], _ offset: Int) -> Int32 {
        let value = UInt32(bytes[offset]) << 24
            | UInt32(bytes[offset + 1]) << 16
            | UInt32(bytes[offset + 2]) << 8
            | UInt32(bytes[offset + 3])
        return Int32(bitPattern: value)
    }
}
