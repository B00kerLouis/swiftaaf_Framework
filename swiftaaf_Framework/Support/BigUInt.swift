import Foundation

public struct AAFBigUInt: Hashable, Comparable, CustomStringConvertible {
    public var bigEndianBytes: [UInt8]

    public init(bigEndianBytes: some Collection<UInt8>) {
        self.bigEndianBytes = Array(bigEndianBytes)
        self.trimLeadingZeros()
    }

    public init(_ value: UInt64) {
        if value == 0 {
            self.bigEndianBytes = []
            return
        }

        var result: [UInt8] = []
        var remaining = value
        while remaining > 0 {
            result.append(UInt8(remaining & 0xff))
            remaining >>= 8
        }
        self.bigEndianBytes = result.reversed()
    }

    public var isZero: Bool {
        bigEndianBytes.isEmpty
    }

    public var description: String {
        hexString()
    }

    public func hexString(paddedToByteCount byteCount: Int? = nil) -> String {
        let bytes = padded(toByteCount: byteCount ?? bigEndianBytes.count)
        if bytes.isEmpty {
            return byteCount == nil ? "0" : String(repeating: "0", count: (byteCount ?? 0) * 2)
        }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    public func padded(toByteCount byteCount: Int) -> [UInt8] {
        if bigEndianBytes.count == byteCount {
            return bigEndianBytes
        }
        if bigEndianBytes.count > byteCount {
            return Array(bigEndianBytes.suffix(byteCount))
        }
        return Array(repeating: 0, count: byteCount - bigEndianBytes.count) + bigEndianBytes
    }

    public static func < (lhs: AAFBigUInt, rhs: AAFBigUInt) -> Bool {
        if lhs.bigEndianBytes.count != rhs.bigEndianBytes.count {
            return lhs.bigEndianBytes.count < rhs.bigEndianBytes.count
        }
        return lhs.bigEndianBytes.lexicographicallyPrecedes(rhs.bigEndianBytes)
    }

    private mutating func trimLeadingZeros() {
        while bigEndianBytes.first == 0 {
            bigEndianBytes.removeFirst()
        }
    }
}
