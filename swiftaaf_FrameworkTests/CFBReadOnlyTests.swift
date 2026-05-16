import Foundation
import XCTest
import swiftaaf_Framework

final class CFBReadOnlyTests: XCTestCase {
    private let fixtureRoot = "/Volumes/HP_SSD_FX900_Pro /Xcode_WorkSpace/" + "pyaaf" + "2-main/tests/test_files"

    func testReadEmptyAAFDirectoryAndMiniStreams() throws {
        let cfb = try CompoundFileBinary(path: "\(fixtureRoot)/empty.aaf")

        XCTAssertEqual(cfb.sectorSize, 4096)
        XCTAssertEqual(cfb.miniStreamSectorSize, 64)
        XCTAssertEqual(cfb.fat.count, 1024)
        XCTAssertEqual(cfb.miniFAT.count, 2048)
        XCTAssertEqual(cfb.root.name, "Root Entry")
        XCTAssertEqual(cfb.root.type, .rootStorage)
        XCTAssertEqual(cfb.root.byteSize, 65_984)
        XCTAssertEqual(cfb.root.sectorID, 3)

        XCTAssertEqual(
            Set(try cfb.listDirectory("/").map(\.name)),
            Set(["Header-2", "MetaDictionary-1", "properties", "referenced properties"])
        )

        let metaProperties = try XCTUnwrap(try cfb.find("/MetaDictionary-1/properties"))
        XCTAssertEqual(metaProperties.byteSize, 90)
        XCTAssertEqual(metaProperties.path(), "/MetaDictionary-1/properties")
        XCTAssertEqual(try cfb.open(metaProperties).read(16).hexString, "4c20020003003a00260004003a002400")

        let headerProperties = try XCTUnwrap(try cfb.find("/Header-2/properties"))
        XCTAssertEqual(headerProperties.byteSize, 164)
        XCTAssertEqual(try cfb.open(headerProperties).read(16).hexString, "4c200700073b82000400053b82000200")

        let rootProperties = try XCTUnwrap(try cfb.find("/properties"))
        XCTAssertEqual(rootProperties.byteSize, 68)
        XCTAssertEqual(try cfb.open(rootProperties).read(16).hexString, "4c200200010022002200020022001200")
    }

    func testReadSector512AAF() throws {
        let cfb = try CompoundFileBinary(path: "\(fixtureRoot)/sector_size_512.aaf")

        XCTAssertEqual(cfb.sectorSize, 512)
        XCTAssertEqual(cfb.miniStreamSectorSize, 64)
        XCTAssertEqual(cfb.fat.count, 640)
        XCTAssertEqual(cfb.miniFAT.count, 1_920)
        XCTAssertEqual(cfb.root.byteSize, 120_256)
        XCTAssertEqual(cfb.root.sectorID, 3)

        let metaProperties = try XCTUnwrap(try cfb.find("/MetaDictionary-1/properties"))
        XCTAssertEqual(metaProperties.byteSize, 90)
        XCTAssertEqual(try cfb.open(metaProperties).read(16).hexString, "4c20020003003a00260004003a002400")
    }

    func testReadTestFile01HeaderAndWalk() throws {
        let cfb = try CompoundFileBinary(path: "\(fixtureRoot)/test_file_01.aaf")

        XCTAssertEqual(cfb.sectorSize, 4096)
        XCTAssertEqual(cfb.miniStreamSectorSize, 64)
        XCTAssertEqual(cfb.fat.count, 1024)
        XCTAssertEqual(cfb.miniFAT.count, 9_216)
        XCTAssertEqual(cfb.root.byteSize, 558_592)
        XCTAssertEqual(cfb.root.sectorID, 3)

        let headerProperties = try XCTUnwrap(try cfb.find("/Header-2/properties"))
        XCTAssertEqual(headerProperties.byteSize, 186)
        XCTAssertEqual(try cfb.open(headerProperties).read(16).hexString, "4c200800093b82001000073b82000400")

        let walk = try cfb.walk("/")
        let rootFrame = try XCTUnwrap(walk.first)
        XCTAssertEqual(rootFrame.root.path(), "/")
        XCTAssertEqual(Set(rootFrame.storages.map(\.name)), Set(["Header-2", "MetaDictionary-1"]))
        XCTAssertEqual(Set(rootFrame.streams.map(\.name)), Set(["properties", "referenced properties"]))
    }

    func testStreamSeekMatchesReferenceReadSemantics() throws {
        let cfb = try CompoundFileBinary(path: "\(fixtureRoot)/empty.aaf")
        let stream = try cfb.open("/MetaDictionary-1/properties")

        XCTAssertEqual(try stream.read(4).hexString, "4c200200")
        XCTAssertEqual(stream.tell(), 4)
        XCTAssertEqual(try stream.seek(2, whence: .current), 6)
        XCTAssertEqual(try stream.read(4).hexString, "3a002600")
        XCTAssertEqual(try stream.seek(-4, whence: .end), 86)
        XCTAssertEqual(try stream.read().count, 4)
        XCTAssertEqual(try stream.seek(10_000), 90)
        XCTAssertEqual(try stream.read().count, 0)
    }

    func testMissingEntriesAndInvalidOpensThrow() throws {
        let cfb = try CompoundFileBinary(path: "\(fixtureRoot)/empty.aaf")

        XCTAssertFalse(try cfb.exists("/does-not-exist"))
        XCTAssertThrowsError(try cfb.open("/does-not-exist"))
        XCTAssertThrowsError(try cfb.open("/Header-2"))
        XCTAssertThrowsError(try cfb.listDirectory("/properties"))
    }
}

private extension Data {
    var hexString: String {
        map { String(format: "%02x", $0) }.joined()
    }
}
