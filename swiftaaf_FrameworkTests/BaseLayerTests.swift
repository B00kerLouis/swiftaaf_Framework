import XCTest
import swiftaaf_Framework

final class BaseLayerTests: XCTestCase {
    func testAUIDParity() throws {
        let text = "0d010101-0101-2100-060e-2b3402060101"
        let value = try AUID(text)

        XCTAssertEqual(value.description, text)
        XCTAssertEqual(value.uuid.uuidString.lowercased(), text)
        XCTAssertEqual(value.hex, "0d01010101012100060e2b3402060101")
        XCTAssertEqual(value.bytesBE, [0x0d, 0x01, 0x01, 0x01, 0x01, 0x01, 0x21, 0x00, 0x06, 0x0e, 0x2b, 0x34, 0x02, 0x06, 0x01, 0x01])

        let integerValue = AUID(integer: UInt64(100))
        XCTAssertEqual(integerValue.integer, AAFBigUInt(100))
        XCTAssertEqual(integerValue.hex, "00000000000000000000000000000064")
    }

    func testMobIDParity() throws {
        var mobID = MobID.new()
        let material = try AUID("52c02cd8-6801-4806-986a-b68c0a0cf9d3")
        mobID.material = material

        let text = "urn:smpte:umid:060a2b34.01010105.01010f20.13000000.52c02cd8.68014806.986ab68c.0a0cf9d3"
        let parsed = try MobID(text)

        XCTAssertEqual(mobID, parsed)
        XCTAssertEqual(try MobID(bytesLE: mobID.bytesLE), mobID)
        XCTAssertEqual(mobID.integer, parsed.integer)
        XCTAssertEqual(mobID.urn, text)
        XCTAssertEqual(mobID.material, material)

        for value in UInt64(0)..<1_000 {
            let item = MobID(integer: value)
            XCTAssertEqual(item.integer, AAFBigUInt(value))
        }
    }

    func testBinaryPrimitives() throws {
        var writer = EndianDataWriter()
        writer.writeUInt8(0x12)
        writer.writeUInt16LE(0x3456)
        writer.writeUInt32LE(0x789abcde)
        writer.writeUInt64LE(0x0102_0304_0506_0708)
        writer.writeSID(nil)

        var reader = EndianDataReader(data: writer.data)
        XCTAssertEqual(try reader.readUInt8(), 0x12)
        XCTAssertEqual(try reader.readUInt16LE(), 0x3456)
        XCTAssertEqual(try reader.readUInt32LE(), 0x789abcde)
        XCTAssertEqual(try reader.readUInt64LE(), 0x0102_0304_0506_0708)
        XCTAssertNil(try reader.readSID())

        let encoded = BinaryPrimitives.encodeUTF16LE("hello")
        XCTAssertEqual(BinaryPrimitives.decodeUTF16LE(encoded), "hello")
        XCTAssertLessThanOrEqual(BinaryPrimitives.mangleName("TaggedValueAttributeList", pid: 0xffd0, size: 22).count, 22)
        XCTAssertEqual(try BinaryPrimitives.bytesFromInt(AAFBigUInt(0x1234), length: 4, byteOrder: .big), [0, 0, 0x12, 0x34])
        XCTAssertEqual(try BinaryPrimitives.bytesFromInt(AAFBigUInt(0x1234), length: 4, byteOrder: .little), [0x34, 0x12, 0, 0])
    }

    func testAAFRationalCompatibility() throws {
        let unreduced = AAFRational(2, 4)
        XCTAssertEqual(unreduced.numerator, 2)
        XCTAssertEqual(unreduced.denominator, 4)

        let zeroZero = AAFRational(0, 0)
        XCTAssertEqual(zeroZero.numerator, 0)
        XCTAssertEqual(zeroZero.denominator, 1)

        let parsed = try AAFRational("23.976")
        XCTAssertEqual(parsed.doubleValue, 23.976, accuracy: 0.000_001)
    }

    func testLRUCacheCompatibility() {
        let cache = LRUCache<String, Int>(capacity: 2)
        cache["a"] = 1
        cache["b"] = 2
        XCTAssertEqual(cache.get("a"), 1)

        cache["c"] = 3
        XCTAssertEqual(cache.count, 3)
        XCTAssertTrue(cache.contains("b"))
        cache["d"] = 4
        XCTAssertNil(cache.get("b"))
        XCTAssertEqual(cache.get("a"), 1)
        XCTAssertEqual(cache.get("c"), 3)
        XCTAssertEqual(cache.get("d"), 4)
    }
}
