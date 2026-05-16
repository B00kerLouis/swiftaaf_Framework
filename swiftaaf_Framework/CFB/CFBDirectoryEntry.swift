import Foundation

public final class CFBDirectoryEntry: CustomStringConvertible {
    public unowned let storage: CompoundFileBinary
    public let directoryID: UInt32
    public weak var parent: CFBDirectoryEntry?
    public var data: [UInt8]

    private var cachedName: String?

    init(storage: CompoundFileBinary, directoryID: UInt32, data: [UInt8], parent: CFBDirectoryEntry? = nil) {
        precondition(data.count == 128, "CFB directory entries are 128 bytes")
        self.storage = storage
        self.directoryID = directoryID
        self.data = data
        self.parent = parent
    }

    public var name: String {
        get {
            if let cachedName {
                return cachedName
            }

            let size = Int(readUInt16LE(at: 64))
            precondition(size <= 64, "CFB directory entry name length is corrupt")
            let nameData = Data(data[0..<size])
            let value = BinaryPrimitives.decodeUTF16LE(nameData)
            cachedName = value
            return value
        }
        set {
            let nameData = Array(BinaryPrimitives.encodeUTF16LE(newValue).dropLast(2))
            precondition(nameData.count <= 64, "CFB directory entry name is too long")
            cachedName = newValue
            data.replaceSubrange(0..<64, with: Array(repeating: 0, count: 64))
            data.replaceSubrange(0..<nameData.count, with: nameData)
            writeUInt16LE(UInt16(min(nameData.count + 2, 64)), at: 64)
            markModified()
        }
    }

    public var type: CFBDirectoryType {
        get {
            CFBDirectoryType(rawByte: data[66])
        }
        set {
            data[66] = newValue.rawValue
            markModified()
        }
    }

    public var color: CFBDirectoryColor {
        get {
            data[67] == CFBDirectoryColor.black.rawValue ? .black : .red
        }
        set {
            data[67] = newValue.rawValue
            markModified()
        }
    }

    public var isRed: Bool {
        color == .red
    }

    public var leftID: UInt32? {
        get {
            BinaryPrimitives.decodeSID(readUInt32LE(at: 68))
        }
        set {
            writeUInt32LE(BinaryPrimitives.encodeSID(newValue), at: 68)
            markModified()
        }
    }

    public var rightID: UInt32? {
        get {
            BinaryPrimitives.decodeSID(readUInt32LE(at: 72))
        }
        set {
            writeUInt32LE(BinaryPrimitives.encodeSID(newValue), at: 72)
            markModified()
        }
    }

    public var childID: UInt32? {
        get {
            BinaryPrimitives.decodeSID(readUInt32LE(at: 76))
        }
        set {
            writeUInt32LE(BinaryPrimitives.encodeSID(newValue), at: 76)
            markModified()
        }
    }

    public var classID: AUID? {
        get {
            let bytes = data[80..<96]
            let value = try! AUID(bytesLE: bytes)
            return value.integer.isZero ? nil : value
        }
        set {
            if let newValue {
                data.replaceSubrange(80..<96, with: newValue.bytesLE)
            } else {
                data.replaceSubrange(80..<96, with: Array(repeating: 0, count: 16))
            }
            markModified()
        }
    }

    public var flags: UInt32 {
        get {
            readUInt32LE(at: 96)
        }
        set {
            writeUInt32LE(newValue, at: 96)
            markModified()
        }
    }

    public var createTime: UInt64 {
        get {
            readUInt64LE(at: 100)
        }
        set {
            writeUInt64LE(newValue, at: 100)
            markModified()
        }
    }

    public var modifyTime: UInt64 {
        get {
            readUInt64LE(at: 108)
        }
        set {
            writeUInt64LE(newValue, at: 108)
            markModified()
        }
    }

    public var sectorID: UInt32? {
        get {
            BinaryPrimitives.decodeSID(readUInt32LE(at: 116))
        }
        set {
            writeUInt32LE(BinaryPrimitives.encodeSID(newValue), at: 116)
            markModified()
        }
    }

    public var byteSize: UInt64 {
        get {
            readUInt64LE(at: 120)
        }
        set {
            writeUInt64LE(newValue, at: 120)
            markModified()
        }
    }

    public var description: String {
        name
    }

    public var isDirectory: Bool {
        type == .storage || type == .rootStorage
    }

    public var isRoot: Bool {
        type == .rootStorage
    }

    public var isFile: Bool {
        type == .stream
    }

    public func left() throws -> CFBDirectoryEntry? {
        try storage.readDirectoryEntry(leftID, parent: parent)
    }

    public func right() throws -> CFBDirectoryEntry? {
        try storage.readDirectoryEntry(rightID, parent: parent)
    }

    public func child() throws -> CFBDirectoryEntry? {
        try storage.readDirectoryEntry(childID, parent: self)
    }

    public func listDirectory() throws -> [CFBDirectoryEntry] {
        try storage.listDirectory(self)
    }

    public func get(_ name: String) throws -> CFBDirectoryEntry? {
        try storage.listDirectoryDictionary(self)[name]
    }

    public func open(mode: CFBStreamMode = .read) throws -> CFBStream {
        guard isFile else {
            throw AAFError.compoundFileBinary("can only open streams")
        }
        return try storage.open(self, mode: mode)
    }

    public func isdir() -> Bool {
        isDirectory
    }

    public func isroot() -> Bool {
        isRoot
    }

    public func isfile() -> Bool {
        isFile
    }

    public func listdir() throws -> [CFBDirectoryEntry] {
        try listDirectory()
    }

    public func makedir(_ relativePath: String, classID: AUID? = nil) throws -> CFBDirectoryEntry {
        guard isDirectory else {
            throw AAFError.compoundFileBinary("can only add a DirEntry to a storage type")
        }

        let separator = isRoot ? "" : "/"
        return try storage.makedir(path() + separator + relativePath, classID: classID)
    }

    public func touch(_ name: String) throws -> CFBDirectoryEntry {
        if let item = try get(name) {
            return item
        }

        let separator = isRoot ? "" : "/"
        return try storage.touch(path() + separator + name)
    }

    public func addChild(_ entry: CFBDirectoryEntry) throws {
        guard isDirectory else {
            throw AAFError.compoundFileBinary("can only add a DirEntry to a storage type")
        }

        entry.parent = self
        entry.color = .black

        guard let child = try child() else {
            childID = entry.directoryID
            storage.cacheChild(entry, under: self)
            return
        }

        var node = child
        while true {
            if entry.comparesLessThan(node.name) {
                if let next = try node.left() {
                    node = next
                } else {
                    node.leftID = entry.directoryID
                    break
                }
            } else {
                if let next = try node.right() {
                    node = next
                } else {
                    node.rightID = entry.directoryID
                    break
                }
            }
        }

        storage.cacheChild(entry, under: self)
    }

    public func path() -> String {
        var path: [String] = []
        var item: CFBDirectoryEntry? = self

        while let current = item {
            if current.name == "Root Entry" {
                break
            }
            path.append(current.name)
            item = current.parent
        }

        return "/" + path.reversed().joined(separator: "/")
    }

    func comparesLessThan(_ otherName: String) -> Bool {
        if name.count == otherName.count {
            return name.uppercased() < otherName.uppercased()
        }
        return name.count < otherName.count
    }

    func comparesEqual(_ otherName: String) -> Bool {
        name.count == otherName.count && name.uppercased() == otherName.uppercased()
    }

    private func readUInt16LE(at offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private func readUInt32LE(at offset: Int) -> UInt32 {
        UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }

    private func readUInt64LE(at offset: Int) -> UInt64 {
        var value: UInt64 = 0
        for index in 0..<8 {
            value |= UInt64(data[offset + index]) << UInt64(index * 8)
        }
        return value
    }

    private func writeUInt16LE(_ value: UInt16, at offset: Int) {
        data[offset] = UInt8(value & 0xff)
        data[offset + 1] = UInt8((value >> 8) & 0xff)
    }

    private func writeUInt32LE(_ value: UInt32, at offset: Int) {
        for index in 0..<4 {
            data[offset + index] = UInt8((value >> UInt32(index * 8)) & 0xff)
        }
    }

    private func writeUInt64LE(_ value: UInt64, at offset: Int) {
        for index in 0..<8 {
            data[offset + index] = UInt8((value >> UInt64(index * 8)) & 0xff)
        }
    }

    private func markModified() {
        storage.markDirectoryEntryModified(self)
    }
}
