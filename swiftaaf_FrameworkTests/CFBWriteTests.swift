import Foundation
import XCTest
import swiftaaf_Framework

final class CFBWriteTests: XCTestCase {
    func testWriteAndReopenMiniStream() throws {
        let url = makeTempURL("mini_stream.aaf")
        let payload = Data(repeatingPattern: Array("small data\n".utf8), count: 10)

        let cfb = try CompoundFileBinary(url: url, mode: .write)
        let stream = try cfb.open("/test_stream0", mode: .write)
        try stream.write(payload)
        XCTAssertEqual(try stream.seek(0), 0)
        XCTAssertEqual(try stream.read(), payload)
        try cfb.close()

        let reopened = try CompoundFileBinary(url: url)
        let entry = try XCTUnwrap(try reopened.find("/test_stream0"))
        XCTAssertEqual(entry.byteSize, UInt64(payload.count))
        XCTAssertLessThan(entry.byteSize, UInt64(reopened.minStreamMaxSize))
        XCTAssertEqual(try reopened.open(entry).read(), payload)
    }

    func testWriteAndReopenLargeStream() throws {
        let url = makeTempURL("large_stream.aaf")
        let payload = Data(repeatingPattern: Array("large data\n".utf8), count: 5_000)

        let cfb = try CompoundFileBinary(url: url, mode: .write)
        let stream = try cfb.open("/large_stream", mode: .write)
        try write(payload, to: stream, chunkSize: 1_024)
        try cfb.close()

        let reopened = try CompoundFileBinary(url: url)
        let entry = try XCTUnwrap(try reopened.find("/large_stream"))
        XCTAssertEqual(entry.byteSize, UInt64(payload.count))
        XCTAssertGreaterThanOrEqual(entry.byteSize, UInt64(reopened.minStreamMaxSize))
        XCTAssertEqual(try reopened.open(entry).read(), payload)
    }

    func testOverwriteStream() throws {
        let url = makeTempURL("overwrite_stream.aaf")
        let first = Data(repeatingPattern: Array("small data\n".utf8), count: 20)
        let second = Data(repeatingPattern: Array("overwrite data\n".utf8), count: 10)

        let cfb = try CompoundFileBinary(url: url, mode: .write)
        try cfb.open("/test_stream", mode: .write).write(first)
        try cfb.open("/test_stream", mode: .write).write(second)
        try cfb.close()

        let reopened = try CompoundFileBinary(url: url)
        XCTAssertEqual(try reopened.open("/test_stream").read(), second)
    }

    func testSeekPadsWithZerosBeforeWrite() throws {
        let url = makeTempURL("seek_stream.aaf")
        let suffix = Data("end of seek".utf8)

        let cfb = try CompoundFileBinary(url: url, mode: .write)
        let stream = try cfb.open("/seektest", mode: .write)
        XCTAssertEqual(try stream.seek(100), 100)
        try stream.write(suffix)
        XCTAssertEqual(stream.tell(), UInt64(100 + suffix.count))
        try cfb.close()

        let reopened = try CompoundFileBinary(url: url)
        let data = try reopened.open("/seektest").read()
        XCTAssertEqual(data.count, 100 + suffix.count)
        XCTAssertEqual(data.prefix(100), Data(repeating: 0, count: 100))
        XCTAssertEqual(data.suffix(suffix.count), suffix)
    }

    func testTruncateLargeStreamBackToMiniStream() throws {
        let url = makeTempURL("truncate_stream.aaf")
        let payload = Data(repeating: 0x46, count: 5_000)

        let cfb = try CompoundFileBinary(url: url, mode: .write)
        let stream = try cfb.open("/grow_trunc", mode: .write)
        try stream.write(payload)
        XCTAssertFalse(stream.isMiniStream)
        try stream.truncate(256)
        XCTAssertTrue(stream.isMiniStream)
        try cfb.close()

        let reopened = try CompoundFileBinary(url: url)
        let data = try reopened.open("/grow_trunc").read()
        XCTAssertEqual(data, Data(repeating: 0x46, count: 256))
    }

    func testMakeDirectoriesAndMixedStreams() throws {
        let url = makeTempURL("mixed_streams.aaf")
        let small = Data(repeatingPattern: Array("small data\n".utf8), count: 10)
        let large = Data(repeatingPattern: Array("large data\n".utf8), count: 5_000)

        let cfb = try CompoundFileBinary(url: url, mode: .write)
        try cfb.makeDirectories("/path/to/item")
        try cfb.open("/path/to/item/small", mode: .write).write(small)
        try cfb.open("/path/to/item/large", mode: .write).write(large)
        try cfb.close()

        let reopened = try CompoundFileBinary(url: url)
        XCTAssertTrue(try reopened.exists("/path/to/item"))
        XCTAssertEqual(try reopened.open("/path/to/item/small").read(), small)
        XCTAssertEqual(try reopened.open("/path/to/item/large").read(), large)
    }

    func testMoveDirectoryTreeAndStream() throws {
        let url = makeTempURL("move_tree.aaf")
        let payload = Data("move stream data".utf8)

        let cfb = try CompoundFileBinary(url: url, mode: .write)
        try cfb.makeDirectories("/path/to/item/child1/sub/sub")
        try cfb.makeDirectories("/path/to/item/child3/more_stuff")
        try cfb.makeDirectories("/path/to/item2")
        try cfb.makeDirectories("/dest/path")
        try cfb.open("/path/to/item/child1/sub/sub/stream", mode: .write).write(payload)
        try cfb.open("/path/to/item/stream", mode: .write).write(payload)
        try cfb.open("/path/to/item2/stream", mode: .write).write(payload)

        try cfb.move("/path/to/item", to: "/dest/path/moved_item")
        try cfb.move("/path/to/item2/stream", to: "/dest/path/moved_item/child3/")
        try cfb.close()

        let reopened = try CompoundFileBinary(url: url)
        XCTAssertFalse(try reopened.exists("/path/to/item"))
        XCTAssertTrue(try reopened.exists("/dest/path/moved_item/child1/sub/sub"))
        XCTAssertEqual(try reopened.open("/dest/path/moved_item/child1/sub/sub/stream").read(), payload)
        XCTAssertEqual(try reopened.open("/dest/path/moved_item/stream").read(), payload)
        XCTAssertEqual(try reopened.open("/dest/path/moved_item/child3/stream").read(), payload)
    }

    func testRemoveTreeAndStreams() throws {
        let url = makeTempURL("remove_tree.aaf")
        let payload = Data("temporary stream data".utf8)

        let cfb = try CompoundFileBinary(url: url, mode: .write)
        try cfb.makeDirectories("/root/remove/child/sub")
        try cfb.makeDirectories("/root/keep")
        try cfb.open("/root/remove/child/sub/stream", mode: .write).write(payload)
        try cfb.open("/root/keep/stream", mode: .write).write(payload)

        try cfb.removeTree("/root/remove")
        XCTAssertFalse(try cfb.exists("/root/remove"))
        XCTAssertTrue(try cfb.exists("/root/keep/stream"))

        try cfb.remove("/root/keep/stream")
        XCTAssertFalse(try cfb.exists("/root/keep/stream"))
        try cfb.close()

        let reopened = try CompoundFileBinary(url: url)
        XCTAssertFalse(try reopened.exists("/root/remove"))
        XCTAssertTrue(try reopened.exists("/root/keep"))
        XCTAssertFalse(try reopened.exists("/root/keep/stream"))
    }

    private func makeTempURL(_ filename: String) -> URL {
        let root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("swiftaaf_cfb_write_tests", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root.appendingPathComponent(filename)
    }

    private func write(_ data: Data, to stream: CFBStream, chunkSize: Int) throws {
        var offset = 0
        while offset < data.count {
            let end = min(offset + chunkSize, data.count)
            try stream.write(data[offset..<end])
            offset = end
        }
    }
}

private extension Data {
    init(repeatingPattern pattern: [UInt8], count: Int) {
        self.init()
        reserveCapacity(pattern.count * count)
        for _ in 0..<count {
            append(contentsOf: pattern)
        }
    }
}
