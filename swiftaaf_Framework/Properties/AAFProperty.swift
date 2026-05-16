import Foundation

public enum AAFPropertyFormat: UInt16, CustomStringConvertible {
    case data = 0x82
    case dataStream = 0x42
    case strongObjectReference = 0x22
    case strongObjectReferenceVector = 0x32
    case strongObjectReferenceSet = 0x3a
    case weakObjectReference = 0x02
    case weakObjectReferenceVector = 0x12
    case weakObjectReferenceSet = 0x1a
    case weakObjectReferenceStoredObjectID = 0x03
    case uniqueObjectID = 0x86
    case opaqueStream = 0x40
    case dataVector = 0xd2
    case dataSet = 0xda

    public var description: String {
        switch self {
        case .data:
            return "Property"
        case .dataStream:
            return "StreamProperty"
        case .strongObjectReference:
            return "StrongRefProperty"
        case .strongObjectReferenceVector:
            return "StrongRefVectorProperty"
        case .strongObjectReferenceSet:
            return "StrongRefSetProperty"
        case .weakObjectReference:
            return "WeakRefProperty"
        case .weakObjectReferenceVector:
            return "WeakRefVectorProperty"
        case .weakObjectReferenceSet:
            return "WeakRefSetProperty"
        case .weakObjectReferenceStoredObjectID:
            return "WeakRefPropertyId"
        case .uniqueObjectID:
            return "UniqueIdProperty"
        case .opaqueStream:
            return "OpaqueStreamProperty"
        case .dataVector:
            return "DataVectorProperty"
        case .dataSet:
            return "DataSetProperty"
        }
    }
}

public enum AAFPropertyFormats {
    public static let sfData: UInt16 = 0x82
    public static let sfDataStream: UInt16 = 0x42
    public static let sfStrongObjectReference: UInt16 = 0x22
    public static let sfStrongObjectReferenceVector: UInt16 = 0x32
    public static let sfStrongObjectReferenceSet: UInt16 = 0x3a
    public static let sfWeakObjectReference: UInt16 = 0x02
    public static let sfWeakObjectReferenceVector: UInt16 = 0x12
    public static let sfWeakObjectReferenceSet: UInt16 = 0x1a
    public static let sfWeakObjectReferenceStoredObjectID: UInt16 = 0x03
    public static let sfUniqueObjectID: UInt16 = 0x86
    public static let sfOpaqueStream: UInt16 = 0x40
    public static let sfDataVector: UInt16 = 0xd2
    public static let sfDataSet: UInt16 = 0xda
    public static let propertyVersion: UInt8 = 32
}

public enum AAFReferenceKey: Hashable, Comparable, CustomStringConvertible {
    case auid(AUID)
    case mobID(MobID)

    public init(value: Any) throws {
        if let auid = value as? AUID {
            self = .auid(auid)
            return
        }
        if let mobID = value as? MobID {
            self = .mobID(mobID)
            return
        }
        throw AAFError.property("expected AUID or MobID reference key")
    }

    public init(bytesLE: some Collection<UInt8>, keySize: UInt8) throws {
        let bytes = Array(bytesLE)
        switch keySize {
        case 16:
            self = .auid(try AUID(bytesLE: bytes))
        case 32:
            self = .mobID(try MobID(bytesLE: bytes))
        default:
            throw AAFError.property("invalid reference key size: \(keySize)")
        }
    }

    public var bytesLE: [UInt8] {
        switch self {
        case let .auid(value):
            return value.bytesLE
        case let .mobID(value):
            return value.bytesLE
        }
    }

    public var keySize: UInt8 {
        UInt8(bytesLE.count)
    }

    public var auid: AUID? {
        if case let .auid(value) = self {
            return value
        }
        return nil
    }

    public var mobID: MobID? {
        if case let .mobID(value) = self {
            return value
        }
        return nil
    }

    public var description: String {
        switch self {
        case let .auid(value):
            return value.description
        case let .mobID(value):
            return value.description
        }
    }

    public static func < (lhs: AAFReferenceKey, rhs: AAFReferenceKey) -> Bool {
        if lhs.keySize != rhs.keySize {
            return lhs.keySize < rhs.keySize
        }
        return lhs.bytesLE.lexicographicallyPrecedes(rhs.bytesLE)
    }
}

open class AAFProperty: CustomStringConvertible {
    public weak var parent: AAFObject?
    public let pid: UInt16
    public let format: UInt16
    public let version: UInt8
    public var data: Data?

    public init(parent: AAFObject?, pid: UInt16, format: UInt16, version: UInt8 = AAFPropertyFormats.propertyVersion) {
        self.parent = parent
        self.pid = pid
        self.format = format
        self.version = version
    }

    public var formatKind: AAFPropertyFormat? {
        AAFPropertyFormat(rawValue: format)
    }

    public var formatName: String {
        formatKind?.description ?? "UnknownProperty"
    }

    public var propertyDefinition: AAFPropertyDefinition? {
        parent?.classDefinition?.propertyDefinition(pid: pid)
    }

    public var attached: Bool {
        parent?.directory != nil
    }

    public var writeable: Bool {
        parent?.root?.mode != .read
    }

    public var unique: Bool {
        propertyDefinition?.unique ?? false
    }

    public var name: String? {
        propertyDefinition?.propertyName
    }

    public var typeDefinition: AAFTypeDefinition? {
        propertyDefinition?.typeDefinition
    }

    open func decode() throws {
    }

    open func readIndex() throws {
    }

    open func writeIndex() throws {
    }

    open func detach() throws {
    }

    open func attach() throws {
    }

    open func copy(parent: AAFObject?, pid: UInt16? = nil) -> AAFProperty {
        let property = type(of: self).make(parent: parent, pid: pid ?? self.pid, format: format, version: version)
        property.data = data
        return property
    }

    public func addPIDEntry() {
        parent?.propertyEntries[pid] = self
    }

    public func removePIDEntry() {
        parent?.propertyEntries.removeValue(forKey: pid)
    }

    public func decodedValue() throws -> Any? {
        guard let data else {
            return nil
        }
        return try typeDefinition?.decode(data) ?? data
    }

    open func setDecodedValue(_ value: Any?, dataType: AAFTypeDefinition? = nil) throws {
        guard writeable else {
            throw AAFError.property("file readonly")
        }

        guard let value else {
            removePIDEntry()
            try markModified()
            return
        }

        guard let typeDefinition else {
            throw AAFError.property("property \(pid) has no typedef")
        }

        let encoded = try typeDefinition.encode(value, dataType: dataType)
        data = encoded
        addPIDEntry()
        try markModified()
    }

    public func setValue(_ value: Any?, dataType: AAFTypeDefinition? = nil) throws {
        try setDecodedValue(value, dataType: dataType)
    }

    public func markModified() throws {
        try parent?.markModifiedIfAttached()
    }

    public var description: String {
        if let data {
            return "<\(formatName) \(data.count) bytes>"
        }
        return "<\(formatName) nil>"
    }

    public static func make(parent: AAFObject?, pid: UInt16, format: UInt16, version: UInt8) -> AAFProperty {
        switch AAFPropertyFormat(rawValue: format) {
        case .dataStream:
            return AAFStreamProperty(parent: parent, pid: pid, format: format, version: version)
        case .strongObjectReference:
            return AAFStrongReferenceProperty(parent: parent, pid: pid, format: format, version: version)
        case .strongObjectReferenceVector:
            return AAFStrongReferenceVectorProperty(parent: parent, pid: pid, format: format, version: version)
        case .strongObjectReferenceSet:
            return AAFStrongReferenceSetProperty(parent: parent, pid: pid, format: format, version: version)
        case .weakObjectReference:
            return AAFWeakReferenceProperty(parent: parent, pid: pid, format: format, version: version)
        case .weakObjectReferenceVector:
            return AAFWeakReferenceVectorProperty(parent: parent, pid: pid, format: format, version: version)
        case .weakObjectReferenceSet:
            return AAFWeakReferenceSetProperty(parent: parent, pid: pid, format: format, version: version)
        case .weakObjectReferenceStoredObjectID:
            return AAFWeakReferencePropertyID(parent: parent, pid: pid, format: format, version: version)
        case .uniqueObjectID:
            return AAFUniqueIDProperty(parent: parent, pid: pid, format: format, version: version)
        case .opaqueStream:
            return AAFOpaqueStreamProperty(parent: parent, pid: pid, format: format, version: version)
        default:
            return AAFProperty(parent: parent, pid: pid, format: format, version: version)
        }
    }

    func requireParentDirectory() throws -> CFBDirectoryEntry {
        guard let directory = parent?.directory else {
            throw AAFError.property("property is not attached to a CFB directory")
        }
        return directory
    }

    func requireIndexName(_ indexName: String?) throws -> String {
        guard let indexName, !indexName.isEmpty else {
            throw AAFError.property("property \(pid) has no index name")
        }
        return indexName
    }

    func openIndexStream(named indexName: String) throws -> CFBStream {
        let directory = try requireParentDirectory()
        let streamName = indexName + " index"
        guard let entry = try directory.get(streamName) else {
            throw AAFError.property("cannot find index stream: \(streamName)")
        }
        return try entry.open()
    }

    func openWritableIndexStream(named indexName: String) throws -> CFBStream {
        let directory = try requireParentDirectory()
        return try directory.touch(indexName + " index").open(mode: .readWrite)
    }
}

public final class AAFStreamProperty: AAFProperty {
    public private(set) var streamName: String?
    public private(set) var detachedEntry: CFBDirectoryEntry?

    public override func decode() throws {
        guard let data, !data.isEmpty else {
            streamName = nil
            return
        }
        guard data.first == 0x55 else {
            throw AAFError.property("unexpected stream-property byte order marker")
        }
        streamName = BinaryPrimitives.decodeUTF16LE(data.dropFirst())
    }

    public static func encodeStreamName(_ name: String) -> Data {
        var result = Data([0x55])
        result.append(BinaryPrimitives.encodeUTF16LE(name))
        return result
    }

    public func setStreamName(_ name: String) {
        streamName = name
        data = Self.encodeStreamName(name)
        addPIDEntry()
    }

    public func streamEntry() throws -> CFBDirectoryEntry? {
        guard let streamName else {
            return nil
        }
        if let directory = parent?.directory {
            return try directory.get(streamName)
        }
        return detachedEntry
    }

    public func open(mode: CFBStreamMode = .read) throws -> CFBStream {
        guard let streamName else {
            throw AAFError.property("stream property has no stream name")
        }

        if mode.canWrite, parent?.root?.mode == .read {
            throw AAFError.property("file readonly")
        }

        if let directory = parent?.directory {
            if mode.canWrite {
                return try directory.touch(streamName).open(mode: mode)
            }
            guard let entry = try directory.get(streamName) else {
                throw AAFError.property("cannot find stream: \(streamName)")
            }
            return try entry.open(mode: mode)
        }

        if let detachedEntry {
            return try detachedEntry.open(mode: mode)
        }

        guard mode.canWrite, let root = parent?.root else {
            throw AAFError.property("cannot find stream: \(streamName)")
        }
        let tempDirectory = try root.manager.createTempDirectory()
        let stream = try tempDirectory.touch(streamName).open(mode: mode)
        detachedEntry = stream.directoryEntry
        return stream
    }

    public override func detach() throws {
        guard let streamName else {
            throw AAFError.attach("stream has no name")
        }
        guard let parent, let directory = parent.directory, let root = parent.root else {
            throw AAFError.attach("stream parent not attached")
        }
        guard let stream = try directory.get(streamName) else {
            throw AAFError.attach("stream does not exist")
        }

        let tempPath = try root.manager.createTempDirectory().path()
        detachedEntry = try root.cfb.move(stream.path(), to: tempPath + "/" + streamName)
    }

    public override func attach() throws {
        guard let detachedEntry else {
            return
        }
        guard let streamName else {
            throw AAFError.attach("stream has no name")
        }
        guard let parent, let directory = parent.directory, let root = parent.root else {
            throw AAFError.attach("stream parent not attached")
        }
        if try directory.get(streamName) != nil {
            throw AAFError.attach("destination stream already exists")
        }

        let separator = directory.isRoot ? "" : "/"
        _ = try root.cfb.move(detachedEntry.path(), to: directory.path() + separator + streamName)
        self.detachedEntry = nil
    }

    public var value: CFBDirectoryEntry? {
        get throws {
            try streamEntry()
        }
    }
}

public class AAFStrongReferenceProperty: AAFProperty {
    public private(set) var referenceName: String?
    private var cachedObject: AAFObject?

    public override func decode() throws {
        guard let data else {
            referenceName = nil
            return
        }
        referenceName = BinaryPrimitives.decodeUTF16LE(data)
    }

    public static func encodeReferenceName(_ name: String) -> Data {
        BinaryPrimitives.encodeUTF16LE(name)
    }

    public func objectValue() throws -> AAFObject? {
        if let cachedObject {
            return cachedObject
        }
        guard let referenceName, let parent, let parentDirectory = parent.directory else {
            return nil
        }
        guard let directory = try parentDirectory.get(referenceName) else {
            return nil
        }
        let object = try parent.root?.manager.readObject(directory)
        cachedObject = object
        return object
    }

    public func setObjectValue(_ value: AAFObject?) throws {
        guard writeable else {
            throw AAFError.property("file readonly")
        }

        guard let value else {
            removePIDEntry()
            cachedObject = nil
            try markModified()
            return
        }

        guard let parent else {
            throw AAFError.property("strong-reference property has no parent")
        }
        guard value.root === parent.root else {
            throw AAFError.attach("Object is from a different root")
        }
        if let expectedClass = typeDefinition?.referencedClassDefinition,
           let actualClass = value.classDefinition,
           !actualClass.isInstance(of: expectedClass) {
            throw AAFError.property("must be instance of: \(expectedClass.className)")
        }

        if referenceName == nil {
            guard let propertyDefinition else {
                throw AAFError.property("strong-reference property \(pid) has no property definition")
            }
            referenceName = BinaryPrimitives.mangleName(propertyDefinition.propertyName, pid: UInt32(pid), size: 32)
            data = Self.encodeReferenceName(referenceName!)
        }

        if let current = try objectValue(), current !== value {
            try current.detach()
        }
        cachedObject = value
        addPIDEntry()
        try attach()
        try markModified()
    }

    public override func detach() throws {
        cachedObject = try objectValue()
    }

    public override func attach() throws {
        guard let object = cachedObject else {
            return
        }
        guard let referenceName else {
            throw AAFError.attach("strong reference has no reference name")
        }
        guard let parentDirectory = parent?.directory else {
            return
        }
        let directory = try parentDirectory.get(referenceName) ?? parentDirectory.makedir(referenceName)
        if object.directory !== directory {
            try object.attach(to: directory)
        }
    }
}

public class AAFStrongReferenceVectorProperty: AAFProperty {
    public private(set) var indexName: String?
    public var references: [UInt32] = []
    public var nextFreeKey: UInt32 = 0
    public var lastFreeKey: UInt32 = 0xffff_ffff
    private var objectCache: [Int: AAFObject] = [:]

    public var count: Int {
        references.count
    }

    public override func decode() throws {
        guard let data else {
            indexName = nil
            return
        }
        indexName = BinaryPrimitives.decodeUTF16LE(data)
    }

    public static func encodeIndexName(_ name: String) -> Data {
        BinaryPrimitives.encodeUTF16LE(name)
    }

    public func setIndexName(_ name: String) {
        indexName = name
        data = Self.encodeIndexName(name)
    }

    public var referencedClassDefinition: AAFClassDefinition? {
        typeDefinition?.elementTypeDefinition?.referencedClassDefinition
    }

    @discardableResult
    public func ensureIndexName() throws -> String {
        if let indexName {
            return indexName
        }
        guard let propertyDefinition else {
            throw AAFError.property("strong-reference vector \(pid) has no property definition")
        }
        let name = BinaryPrimitives.mangleName(propertyDefinition.propertyName, pid: UInt32(pid), size: 22)
        setIndexName(name)
        return name
    }

    public override func readIndex() throws {
        let indexName = try requireIndexName(indexName)
        let stream = try openIndexStream(named: indexName)
        var reader = EndianDataReader(data: try stream.read())
        let count = Int(try reader.readUInt32LE())
        nextFreeKey = try reader.readUInt32LE()
        lastFreeKey = try reader.readUInt32LE()

        references = []
        references.reserveCapacity(count)
        for _ in 0..<count {
            references.append(try reader.readUInt32LE())
        }
    }

    public override func writeIndex() throws {
        let indexName = try requireIndexName(indexName)
        let stream = try openWritableIndexStream(named: indexName)
        var writer = EndianDataWriter()
        writer.writeUInt32LE(UInt32(references.count))
        writer.writeUInt32LE(nextFreeKey)
        writer.writeUInt32LE(lastFreeKey)
        for localKey in references {
            writer.writeUInt32LE(localKey)
        }

        try stream.seek(0)
        try stream.write(writer.data)
        try stream.truncate(UInt64(writer.data.count))
    }

    public func indexReferenceName(at index: Int) throws -> String {
        guard references.indices.contains(index) else {
            throw AAFError.property("strong-reference vector index out of range: \(index)")
        }
        return "\(try requireIndexName(indexName)){\(String(references[index], radix: 16))}"
    }

    public func object(at index: Int) throws -> AAFObject? {
        if let object = objectCache[index] {
            return object
        }
        guard let parent, let parentDirectory = parent.directory else {
            return nil
        }
        let name = try indexReferenceName(at: index)
        guard let directory = try parentDirectory.get(name) else {
            return nil
        }
        let object = try parent.root?.manager.readObject(directory)
        objectCache[index] = object
        return object
    }

    public func objects() throws -> [AAFObject] {
        var result: [AAFObject] = []
        result.reserveCapacity(references.count)
        for index in references.indices {
            if let object = try object(at: index) {
                result.append(object)
            }
        }
        return result
    }

    public subscript(index: Int) -> UInt32 {
        references[index]
    }

    public func appendLocalKey(_ localKey: UInt32? = nil) {
        let key = localKey ?? nextFreeKey
        references.append(key)
        if localKey == nil {
            nextFreeKey += 1
        } else if key >= nextFreeKey {
            nextFreeKey = key + 1
        }
        addPIDEntry()
    }

    public func append(_ object: AAFObject) throws {
        try extend([object])
    }

    public func insert(_ object: AAFObject, at index: Int) throws {
        guard writeable else {
            throw AAFError.property("file readonly")
        }
        guard (0...references.count).contains(index) else {
            throw AAFError.property("strong-reference vector insert index out of range: \(index)")
        }
        if let expectedClass = referencedClassDefinition,
           let actualClass = object.classDefinition,
           !actualClass.isInstance(of: expectedClass) {
            throw AAFError.property("Invalid Value, expected \(expectedClass.className), got \(actualClass.className)")
        }
        guard object.root === parent?.root else {
            throw AAFError.attach("Object is from a different root")
        }
        if object.directory != nil {
            throw AAFError.attach("Object already attached")
        }

        _ = try ensureIndexName()
        let key = nextFreeKey
        references.insert(key, at: index)
        nextFreeKey += 1

        var shifted: [Int: AAFObject] = [:]
        for (cachedIndex, cachedObject) in objectCache {
            shifted[cachedIndex >= index ? cachedIndex + 1 : cachedIndex] = cachedObject
        }
        shifted[index] = object
        objectCache = shifted

        addPIDEntry()
        try attach()
        try markModified()
    }

    public func replaceObject(at index: Int, with object: AAFObject) throws {
        guard writeable else {
            throw AAFError.property("file readonly")
        }
        guard references.indices.contains(index) else {
            throw AAFError.property("strong-reference vector replace index out of range: \(index)")
        }
        if let expectedClass = referencedClassDefinition,
           let actualClass = object.classDefinition,
           !actualClass.isInstance(of: expectedClass) {
            throw AAFError.property("Invalid Value, expected \(expectedClass.className), got \(actualClass.className)")
        }
        guard object.root === parent?.root else {
            throw AAFError.attach("Object is from a different root")
        }

        if let current = try self.object(at: index), current !== object {
            try current.detach(delete: true)
        }
        if object.directory != nil {
            throw AAFError.attach("Object already attached")
        }

        objectCache[index] = object
        addPIDEntry()
        try attach()
        try markModified()
    }

    public func extend(_ objects: [AAFObject]) throws {
        guard writeable else {
            throw AAFError.property("file readonly")
        }
        let expectedClass = referencedClassDefinition
        for object in objects {
            if let expectedClass,
               let actualClass = object.classDefinition,
               !actualClass.isInstance(of: expectedClass) {
                throw AAFError.property("Invalid Value, expected \(expectedClass.className), got \(actualClass.className)")
            }
            guard object.root === parent?.root else {
                throw AAFError.attach("Object is from a different root")
            }
            if object.directory != nil {
                throw AAFError.attach("Object already attached")
            }
        }

        _ = try ensureIndexName()
        for object in objects {
            let index = references.count
            references.append(nextFreeKey)
            objectCache[index] = object
            nextFreeKey += 1
        }
        addPIDEntry()
        try attach()
        try markModified()
    }

    public func setObjects(_ objects: [AAFObject]?) throws {
        guard let objects else {
            removePIDEntry()
            try markModified()
            return
        }
        try clear()
        try extend(objects)
    }

    public func insertLocalKey(_ localKey: UInt32? = nil, at index: Int) {
        let key = localKey ?? nextFreeKey
        references.insert(key, at: index)
        if localKey == nil {
            nextFreeKey += 1
        } else if key >= nextFreeKey {
            nextFreeKey = key + 1
        }
        addPIDEntry()
    }

    public func clear() throws {
        for object in try objects() {
            try object.detach()
        }
        references = []
        nextFreeKey = 0
        objectCache = [:]
        addPIDEntry()
        try markModified()
    }

    @discardableResult
    public func removeLocalKey(at index: Int) -> UInt32 {
        let key = references.remove(at: index)
        objectCache.removeValue(forKey: index)
        var shifted: [Int: AAFObject] = [:]
        for (cachedIndex, object) in objectCache {
            shifted[cachedIndex > index ? cachedIndex - 1 : cachedIndex] = object
        }
        objectCache = shifted
        addPIDEntry()
        return key
    }

    public func clearLocalKeys() {
        references = []
        nextFreeKey = 0
        objectCache = [:]
        addPIDEntry()
    }

    public override func detach() throws {
        var objects: [Int: AAFObject] = [:]
        for index in references.indices {
            if let object = try object(at: index) {
                objects[index] = object
            }
        }
        objectCache = objects
    }

    public override func attach() throws {
        guard let parentDirectory = parent?.directory else {
            return
        }
        for index in references.indices {
            guard let object = try object(at: index) else {
                continue
            }
            let name = try indexReferenceName(at: index)
            let directory = try parentDirectory.get(name) ?? parentDirectory.makedir(name)
            if object.directory !== directory {
                try object.attach(to: directory)
            }
        }
    }
}

public class AAFStrongReferenceSetProperty: AAFProperty {
    public private(set) var indexName: String?
    public private(set) var references: [AAFReferenceKey: UInt32] = [:]
    public private(set) var referenceOrder: [AAFReferenceKey] = []
    public var nextFreeKey: UInt32 = 0
    public var lastFreeKey: UInt32 = 0xffff_ffff
    public var keyPID: UInt16?
    public var keySize: UInt8?
    private var objectCache: [AAFReferenceKey: AAFObject] = [:]

    public var count: Int {
        references.count
    }

    public override func decode() throws {
        guard let data else {
            indexName = nil
            return
        }
        indexName = BinaryPrimitives.decodeUTF16LE(data)
    }

    public static func encodeIndexName(_ name: String) -> Data {
        BinaryPrimitives.encodeUTF16LE(name)
    }

    public func setIndexName(_ name: String) {
        indexName = name
        data = Self.encodeIndexName(name)
    }

    public var referencedClassDefinition: AAFClassDefinition? {
        typeDefinition?.elementTypeDefinition?.referencedClassDefinition
    }

    @discardableResult
    public func ensureIndexName() throws -> String {
        if let indexName {
            return indexName
        }
        guard let propertyDefinition else {
            throw AAFError.property("strong-reference set \(pid) has no property definition")
        }
        let name = BinaryPrimitives.mangleName(propertyDefinition.propertyName, pid: UInt32(pid), size: 22)
        setIndexName(name)
        return name
    }

    public override func readIndex() throws {
        let indexName = try requireIndexName(indexName)
        let stream = try openIndexStream(named: indexName)
        var reader = EndianDataReader(data: try stream.read())
        let count = Int(try reader.readUInt32LE())
        nextFreeKey = try reader.readUInt32LE()
        lastFreeKey = try reader.readUInt32LE()
        keyPID = try reader.readUInt16LE()
        let size = try reader.readUInt8()
        guard size == 16 || size == 32 else {
            throw AAFError.property("invalid strong-reference-set key size: \(size)")
        }
        keySize = size

        references = [:]
        referenceOrder = []
        referenceOrder.reserveCapacity(count)
        for _ in 0..<count {
            let localKey = try reader.readUInt32LE()
            let referenceCount = try reader.readUInt32LE()
            guard referenceCount == 1 else {
                throw AAFError.property("unsupported strong-reference-set reference count: \(referenceCount)")
            }
            let key = try AAFReferenceKey(bytesLE: try reader.readData(count: Int(size)), keySize: size)
            references[key] = localKey
            referenceOrder.append(key)
        }
    }

    public override func writeIndex() throws {
        try refreshKeysFromCachedObjects()
        let indexName = try requireIndexName(indexName)
        guard let keyPID else {
            throw AAFError.property("strong-reference set \(pid) has no key pid")
        }
        let resolvedKeySize = try requireConsistentKeySize()
        let stream = try openWritableIndexStream(named: indexName)
        var writer = EndianDataWriter()
        writer.writeUInt32LE(UInt32(referenceOrder.count))
        writer.writeUInt32LE(nextFreeKey)
        writer.writeUInt32LE(lastFreeKey)
        writer.writeUInt16LE(keyPID)
        writer.writeUInt8(resolvedKeySize)
        for key in referenceOrder {
            guard let localKey = references[key] else {
                throw AAFError.property("strong-reference set \(pid) is missing local key for \(key)")
            }
            writer.writeUInt32LE(localKey)
            writer.writeUInt32LE(1)
            writer.writeData(Data(key.bytesLE))
        }

        try stream.seek(0)
        try stream.write(writer.data)
        try stream.truncate(UInt64(writer.data.count))
    }

    public func localKey(for key: AAFReferenceKey) -> UInt32? {
        references[key]
    }

    public func contains(_ key: AAFReferenceKey) -> Bool {
        references[key] != nil
    }

    public func indexReferenceName(for key: AAFReferenceKey) throws -> String {
        guard let localKey = references[key] else {
            throw AAFError.property("strong-reference set does not contain key: \(key)")
        }
        return "\(try requireIndexName(indexName)){\(String(localKey, radix: 16))}"
    }

    public func object(for key: AAFReferenceKey) throws -> AAFObject? {
        if let object = objectCache[key] {
            return object
        }
        guard let parent, let parentDirectory = parent.directory else {
            return nil
        }
        let name = try indexReferenceName(for: key)
        guard let directory = try parentDirectory.get(name) else {
            return nil
        }
        let object = try parent.root?.manager.readObject(directory)
        objectCache[key] = object
        return object
    }

    public func items() throws -> [(key: AAFReferenceKey, object: AAFObject)] {
        var result: [(key: AAFReferenceKey, object: AAFObject)] = []
        result.reserveCapacity(referenceOrder.count)
        for key in referenceOrder {
            if let object = try object(for: key) {
                result.append((key, object))
            }
        }
        return result
    }

    public func values() throws -> [AAFObject] {
        try items().map(\.object)
    }

    public func append(_ object: AAFObject) throws {
        try extend([object])
    }

    public func extend(_ objects: [AAFObject]) throws {
        guard writeable else {
            throw AAFError.property("file readonly")
        }
        guard let expectedClass = referencedClassDefinition else {
            throw AAFError.property("strong-reference set \(pid) has no referenced class")
        }

        for object in objects {
            guard let actualClass = object.classDefinition,
                  actualClass.isInstance(of: expectedClass) else {
                throw AAFError.property("Invalid Value, expected \(expectedClass.className)")
            }
            guard object.root === parent?.root else {
                throw AAFError.attach("Object is from a different root")
            }
            if object.directory != nil {
                throw AAFError.attach("Object already attached")
            }
        }

        if keyPID == nil {
            guard let pid = expectedClass.uniqueKeyPID else {
                throw AAFError.property("strong-reference set target class has no unique key pid")
            }
            keyPID = pid
        }
        if keySize == nil {
            keySize = expectedClass.uniqueKeySize
        }
        _ = try ensureIndexName()

        for object in objects {
            guard let uniqueKey = try object.uniqueKey else {
                throw AAFError.property("strong-reference set item has no unique key")
            }
            let key = try AAFReferenceKey(value: uniqueKey)
            let localKey = references[key]
            if localKey == nil {
                references[key] = nextFreeKey
                referenceOrder.append(key)
                nextFreeKey += 1
            }
            objectCache[key] = object
        }

        addPIDEntry()
        try attach()
        try markModified()
    }

    public func setObjects(_ objects: [AAFObject]?) throws {
        guard let objects else {
            removePIDEntry()
            try markModified()
            return
        }
        try clear()
        try extend(objects)
    }

    public func setReference(_ key: AAFReferenceKey, localKey: UInt32? = nil) {
        if keySize == nil {
            keySize = key.keySize
        }
        let resolvedLocalKey = localKey ?? references[key] ?? nextFreeKey
        if references[key] == nil {
            referenceOrder.append(key)
        }
        references[key] = resolvedLocalKey
        if localKey == nil {
            nextFreeKey = max(nextFreeKey, resolvedLocalKey + 1)
        } else if resolvedLocalKey >= nextFreeKey {
            nextFreeKey = resolvedLocalKey + 1
        }
        addPIDEntry()
    }

    public func clear() throws {
        for object in try values() {
            try object.detach()
        }
        references = [:]
        referenceOrder = []
        objectCache = [:]
        nextFreeKey = 0
        addPIDEntry()
        try markModified()
    }

    @discardableResult
    public func removeReference(_ key: AAFReferenceKey) -> UInt32? {
        referenceOrder.removeAll { $0 == key }
        let removed = references.removeValue(forKey: key)
        addPIDEntry()
        return removed
    }

    public func clearReferences() {
        references = [:]
        referenceOrder = []
        nextFreeKey = 0
        objectCache = [:]
        addPIDEntry()
    }

    public override func detach() throws {
        var objects: [AAFReferenceKey: AAFObject] = [:]
        for key in referenceOrder {
            if let object = try object(for: key) {
                objects[key] = object
            }
        }
        objectCache = objects
    }

    public override func attach() throws {
        guard let parentDirectory = parent?.directory else {
            return
        }
        for key in referenceOrder {
            guard let object = try object(for: key) else {
                continue
            }
            let name = try indexReferenceName(for: key)
            let directory = try parentDirectory.get(name) ?? parentDirectory.makedir(name)
            if object.directory !== directory {
                try object.attach(to: directory)
            }
        }
    }

    private func requireConsistentKeySize() throws -> UInt8 {
        let resolved = keySize ?? referenceOrder.first?.keySize
        guard let resolved, resolved == 16 || resolved == 32 else {
            throw AAFError.property("strong-reference set \(pid) has no valid key size")
        }
        for key in referenceOrder where key.keySize != resolved {
            throw AAFError.property("strong-reference set \(pid) contains mixed key sizes")
        }
        return resolved
    }

    private func refreshKeysFromCachedObjects() throws {
        guard !referenceOrder.isEmpty else {
            return
        }

        var updatedReferences: [AAFReferenceKey: UInt32] = [:]
        var updatedOrder: [AAFReferenceKey] = []
        var updatedCache: [AAFReferenceKey: AAFObject] = [:]

        for oldKey in referenceOrder {
            guard let localKey = references[oldKey] else {
                throw AAFError.property("strong-reference set \(pid) is missing local key for \(oldKey)")
            }

            let referencedObject: AAFObject?
            if let cachedObject = objectCache[oldKey] {
                referencedObject = cachedObject
            } else {
                referencedObject = try object(for: oldKey)
            }
            guard let referencedObject, let uniqueKey = try referencedObject.uniqueKey else {
                updatedReferences[oldKey] = localKey
                updatedOrder.append(oldKey)
                if let referencedObject {
                    updatedCache[oldKey] = referencedObject
                }
                continue
            }

            let newKey = try AAFReferenceKey(value: uniqueKey)
            if let existingLocalKey = updatedReferences[newKey], existingLocalKey != localKey {
                throw AAFError.property("strong-reference set \(pid) contains duplicate key: \(newKey)")
            }
            if updatedReferences[newKey] == nil {
                updatedOrder.append(newKey)
            }
            updatedReferences[newKey] = localKey
            updatedCache[newKey] = referencedObject
        }

        references = updatedReferences
        referenceOrder = updatedOrder
        objectCache = updatedCache
    }
}

public class AAFWeakReferenceProperty: AAFProperty {
    public private(set) var weakReferenceIndex: UInt16?
    public private(set) var keyPID: UInt16?
    public private(set) var keySize: UInt8?
    public private(set) var referenceKey: AAFReferenceKey?
    public private(set) var referenceAUID: AUID?
    public private(set) var referenceMobID: MobID?

    public override func decode() throws {
        guard let data, !data.isEmpty else {
            return
        }
        var reader = EndianDataReader(data: data)
        weakReferenceIndex = try reader.readUInt16LE()
        keyPID = try reader.readUInt16LE()
        let size = try reader.readUInt8()
        keySize = size
        switch size {
        case 16:
            let key = try AAFReferenceKey(bytesLE: try reader.readData(count: 16), keySize: size)
            referenceKey = key
            referenceAUID = key.auid
            referenceMobID = nil
        case 32:
            let key = try AAFReferenceKey(bytesLE: try reader.readData(count: 32), keySize: size)
            referenceKey = key
            referenceAUID = nil
            referenceMobID = key.mobID
        default:
            throw AAFError.property("invalid weak-reference key size: \(size)")
        }
    }

    public func setReference(weakReferenceIndex: UInt16, keyPID: UInt16, key: AAFReferenceKey) {
        self.weakReferenceIndex = weakReferenceIndex
        self.keyPID = keyPID
        self.keySize = key.keySize
        self.referenceKey = key
        self.referenceAUID = key.auid
        self.referenceMobID = key.mobID
        data = encode()
        addPIDEntry()
    }

    public var referencedClassDefinition: AAFClassDefinition? {
        typeDefinition?.referencedClassDefinition
    }

    public var pidPath: [UInt16] {
        typeDefinition?.weakReferencePIDPath ?? []
    }

    public func setObjectValue(_ value: AAFObject?) throws {
        guard writeable else {
            throw AAFError.property("file readonly")
        }

        guard let value else {
            removePIDEntry()
            try markModified()
            return
        }

        guard let expectedClass = referencedClassDefinition else {
            throw AAFError.property("weak-reference property \(pid) has no referenced class")
        }
        guard let actualClass = value.classDefinition,
              actualClass.isInstance(of: expectedClass) else {
            throw AAFError.property("Invalid Value, expected \(expectedClass.className)")
        }
        guard let root = parent?.root, value.root === root else {
            throw AAFError.attach("Object is from a different root")
        }

        if keyPID == nil {
            guard let pid = expectedClass.uniqueKeyPID else {
                throw AAFError.property("weak-reference target class has no unique key pid")
            }
            keyPID = pid
        }
        if keySize == nil {
            keySize = expectedClass.uniqueKeySize
        }
        if weakReferenceIndex == nil {
            weakReferenceIndex = root.weakReferenceIndex(pidPath)
        }

        guard let uniqueKey = try value.uniqueKey else {
            throw AAFError.property("weak-reference target has no unique key")
        }
        let key = try AAFReferenceKey(value: uniqueKey)
        if let keySize, keySize != key.keySize {
            throw AAFError.property("weak-reference key size \(key.keySize) does not match expected \(keySize)")
        }

        referenceKey = key
        referenceAUID = key.auid
        referenceMobID = key.mobID
        keySize = key.keySize
        data = encode()
        addPIDEntry()
        try markModified()
    }

    public override func setDecodedValue(_ value: Any?, dataType: AAFTypeDefinition? = nil) throws {
        guard let value else {
            try setObjectValue(nil)
            return
        }
        guard let object = value as? AAFObject else {
            throw AAFError.property("expected AAFObject for weak-reference property \(pid)")
        }
        try setObjectValue(object)
    }

    public func encode() -> Data? {
        guard let weakReferenceIndex, let keyPID, let referenceKey else {
            return nil
        }
        var writer = EndianDataWriter()
        writer.writeUInt16LE(weakReferenceIndex)
        writer.writeUInt16LE(keyPID)
        writer.writeUInt8(referenceKey.keySize)
        writer.writeData(Data(referenceKey.bytesLE))
        return writer.data
    }

    public func objectValue() throws -> AAFObject? {
        guard let weakReferenceIndex, let keyPID, let referenceKey else {
            return nil
        }
        return try parent?.root?.resolveWeakReference(index: weakReferenceIndex, keyPID: keyPID, key: referenceKey)
    }
}

public class AAFWeakReferenceArrayProperty: AAFProperty {
    public private(set) var indexName: String?
    public private(set) var references: [AAFReferenceKey] = []
    public var weakReferenceIndex: UInt16?
    public var keyPID: UInt16?
    public var keySize: UInt8?

    public var count: Int {
        references.count
    }

    public override func decode() throws {
        guard let data else {
            indexName = nil
            return
        }
        indexName = BinaryPrimitives.decodeUTF16LE(data)
    }

    public static func encodeIndexName(_ name: String) -> Data {
        BinaryPrimitives.encodeUTF16LE(name)
    }

    public func setIndexName(_ name: String) {
        indexName = name
        data = Self.encodeIndexName(name)
    }

    @discardableResult
    public func ensureIndexName() throws -> String {
        if let indexName {
            return indexName
        }
        guard let propertyDefinition else {
            throw AAFError.property("weak-reference array \(pid) has no property definition")
        }
        let name = BinaryPrimitives.mangleName(propertyDefinition.propertyName, pid: UInt32(pid), size: 22)
        setIndexName(name)
        return name
    }

    public var referencedClassDefinition: AAFClassDefinition? {
        typeDefinition?.elementTypeDefinition?.referencedClassDefinition
    }

    public var pidPath: [UInt16] {
        typeDefinition?.elementTypeDefinition?.weakReferencePIDPath ?? []
    }

    public override func readIndex() throws {
        let indexName = try requireIndexName(indexName)
        let stream = try openIndexStream(named: indexName)
        var reader = EndianDataReader(data: try stream.read())
        let count = Int(try reader.readUInt32LE())
        weakReferenceIndex = try reader.readUInt16LE()
        keyPID = try reader.readUInt16LE()
        let size = try reader.readUInt8()
        guard size == 16 || size == 32 else {
            throw AAFError.property("invalid weak-reference-array key size: \(size)")
        }
        keySize = size

        references = []
        references.reserveCapacity(count)
        for _ in 0..<count {
            references.append(try AAFReferenceKey(bytesLE: try reader.readData(count: Int(size)), keySize: size))
        }
    }

    public override func writeIndex() throws {
        let indexName = try requireIndexName(indexName)
        guard let weakReferenceIndex else {
            throw AAFError.property("weak-reference array \(pid) has no weak-reference index")
        }
        guard let keyPID else {
            throw AAFError.property("weak-reference array \(pid) has no key pid")
        }
        let resolvedKeySize = try requireConsistentKeySize()
        let stream = try openWritableIndexStream(named: indexName)
        var writer = EndianDataWriter()
        writer.writeUInt32LE(UInt32(references.count))
        writer.writeUInt16LE(weakReferenceIndex)
        writer.writeUInt16LE(keyPID)
        writer.writeUInt8(resolvedKeySize)
        for key in references {
            writer.writeData(Data(key.bytesLE))
        }

        try stream.seek(0)
        try stream.write(writer.data)
        try stream.truncate(UInt64(writer.data.count))
    }

    public func appendReference(_ key: AAFReferenceKey) {
        if keySize == nil {
            keySize = key.keySize
        }
        references.append(key)
        addPIDEntry()
    }

    public func extendReferences(_ keys: [AAFReferenceKey]) {
        for key in keys {
            appendReference(key)
        }
    }

    public func append(_ object: AAFObject) throws {
        try extend([object])
    }

    public func extend(_ objects: [AAFObject]) throws {
        guard writeable else {
            throw AAFError.property("file readonly")
        }
        guard let expectedClass = referencedClassDefinition else {
            throw AAFError.property("weak-reference array \(pid) has no referenced class")
        }
        guard let root = parent?.root else {
            throw AAFError.property("weak-reference array \(pid) has no root")
        }

        for object in objects {
            guard let actualClass = object.classDefinition,
                  actualClass.isInstance(of: expectedClass) else {
                throw AAFError.property("Invalid Value, expected \(expectedClass.className)")
            }
            guard object.root === root else {
                throw AAFError.attach("Object is from a different root")
            }
        }

        _ = try ensureIndexName()
        if weakReferenceIndex == nil {
            weakReferenceIndex = root.weakReferenceIndex(pidPath)
        }
        if keyPID == nil {
            guard let pid = expectedClass.uniqueKeyPID else {
                throw AAFError.property("weak-reference array target class has no unique key pid")
            }
            keyPID = pid
        }
        if keySize == nil {
            keySize = expectedClass.uniqueKeySize
        }

        for object in objects {
            guard let uniqueKey = try object.uniqueKey else {
                throw AAFError.property("weak-reference array item has no unique key")
            }
            let key = try AAFReferenceKey(value: uniqueKey)
            if let keySize, keySize != key.keySize {
                throw AAFError.property("weak-reference key size \(key.keySize) does not match expected \(keySize)")
            }
            references.append(key)
        }

        addPIDEntry()
        try markModified()
    }

    public func setObjects(_ objects: [AAFObject]?) throws {
        guard let objects else {
            removePIDEntry()
            try markModified()
            return
        }
        references = []
        try extend(objects)
    }

    public func contains(_ key: AAFReferenceKey) -> Bool {
        references.contains(key)
    }

    public func object(for key: AAFReferenceKey) throws -> AAFObject? {
        guard references.contains(key), let weakReferenceIndex, let keyPID else {
            return nil
        }
        return try parent?.root?.resolveWeakReference(index: weakReferenceIndex, keyPID: keyPID, key: key)
    }

    public func items() throws -> [(key: AAFReferenceKey, object: AAFObject)] {
        var result: [(key: AAFReferenceKey, object: AAFObject)] = []
        result.reserveCapacity(references.count)
        for key in references {
            if let object = try object(for: key) {
                result.append((key, object))
            }
        }
        return result
    }

    public func objects() throws -> [AAFObject] {
        try items().map(\.object)
    }

    public func clearReferences() {
        references = []
        addPIDEntry()
    }

    public func clear() throws {
        references = []
        addPIDEntry()
        try markModified()
    }

    private func requireConsistentKeySize() throws -> UInt8 {
        let resolved = keySize ?? references.first?.keySize
        guard let resolved, resolved == 16 || resolved == 32 else {
            throw AAFError.property("weak-reference array \(pid) has no valid key size")
        }
        for key in references where key.keySize != resolved {
            throw AAFError.property("weak-reference array \(pid) contains mixed key sizes")
        }
        return resolved
    }
}

public final class AAFWeakReferenceVectorProperty: AAFWeakReferenceArrayProperty {
}

public final class AAFWeakReferenceSetProperty: AAFWeakReferenceArrayProperty {
}

public final class AAFWeakReferencePropertyID: AAFWeakReferenceProperty {
}

public final class AAFUniqueIDProperty: AAFProperty {
}

public final class AAFOpaqueStreamProperty: AAFProperty {
}

@discardableResult
public func addStringProperty(parent: AAFObject, pid: UInt16, value: String?) -> AAFProperty {
    let property = AAFProperty(parent: parent, pid: pid, format: AAFPropertyFormats.sfData)
    if let value, !value.isEmpty {
        property.data = BinaryPrimitives.encodeUTF16LE(value)
    }
    parent.propertyEntries[pid] = property
    return property
}

@discardableResult
public func addBoolProperty(parent: AAFObject, pid: UInt16, value: Bool) -> AAFProperty {
    let property = AAFProperty(parent: parent, pid: pid, format: AAFPropertyFormats.sfData)
    property.data = Data([value ? 1 : 0])
    parent.propertyEntries[pid] = property
    return property
}

@discardableResult
public func addUInt32LEProperty(parent: AAFObject, pid: UInt16, value: UInt32?) -> AAFProperty {
    let property = AAFProperty(parent: parent, pid: pid, format: AAFPropertyFormats.sfData)
    if let value {
        property.data = BinaryPrimitives.encodeUInt32LE(value)
    }
    parent.propertyEntries[pid] = property
    return property
}

@discardableResult
public func addUInt16LEProperty(parent: AAFObject, pid: UInt16, value: UInt16?) -> AAFProperty {
    let property = AAFProperty(parent: parent, pid: pid, format: AAFPropertyFormats.sfData)
    if let value {
        property.data = BinaryPrimitives.encodeUInt16LE(value)
    }
    parent.propertyEntries[pid] = property
    return property
}

@discardableResult
public func addUInt8Property(parent: AAFObject, pid: UInt16, value: UInt8?) -> AAFProperty {
    let property = AAFProperty(parent: parent, pid: pid, format: AAFPropertyFormats.sfData)
    if let value {
        property.data = BinaryPrimitives.encodeUInt8(value)
    }
    parent.propertyEntries[pid] = property
    return property
}

@discardableResult
public func addAUIDProperty(parent: AAFObject, pid: UInt16, value: AUID?) -> AAFProperty {
    let property = AAFProperty(parent: parent, pid: pid, format: AAFPropertyFormats.sfData)
    property.data = Data((value ?? AUID(integer: 0)).bytesLE)
    parent.propertyEntries[pid] = property
    return property
}

@discardableResult
public func addAUIDArrayProperty(parent: AAFObject, pid: UInt16, values: [AUID]) -> AAFProperty {
    let property = AAFProperty(parent: parent, pid: pid, format: AAFPropertyFormats.sfData)
    property.data = BinaryPrimitives.encodeAUIDArray(values)
    parent.propertyEntries[pid] = property
    return property
}

@discardableResult
public func addAUIDArrayPropertry(parent: AAFObject, pid: UInt16, values: [AUID]) -> AAFProperty {
    addAUIDArrayProperty(parent: parent, pid: pid, values: values)
}

@discardableResult
public func addUTF16ArrayProperty(parent: AAFObject, pid: UInt16, values: [String]) -> AAFProperty {
    let property = AAFProperty(parent: parent, pid: pid, format: AAFPropertyFormats.sfData)
    property.data = BinaryPrimitives.encodeUTF16Array(values)
    parent.propertyEntries[pid] = property
    return property
}

@discardableResult
public func addInt64LEArrayProperty(parent: AAFObject, pid: UInt16, values: [Int64]) -> AAFProperty {
    let property = AAFProperty(parent: parent, pid: pid, format: AAFPropertyFormats.sfData)
    var data = Data()
    for value in values {
        data.append(BinaryPrimitives.encodeInt64LE(value))
    }
    property.data = data
    parent.propertyEntries[pid] = property
    return property
}

@discardableResult
public func addWeakRefProperty(parent: AAFObject, pid: UInt16, pidPath: [UInt16], keyPID: UInt16, value: AAFReferenceKey) throws -> AAFWeakReferenceProperty {
    guard let root = parent.root else {
        throw AAFError.property("weak-reference helper requires an attached AAFFile root")
    }
    let property = AAFWeakReferenceProperty(parent: parent, pid: pid, format: AAFPropertyFormats.sfWeakObjectReference)
    property.setReference(weakReferenceIndex: root.weakReferenceIndex(pidPath), keyPID: keyPID, key: value)
    parent.propertyEntries[pid] = property
    return property
}

@discardableResult
public func addWeakRefProperty(parent: AAFObject, pid: UInt16, pidPath: [UInt16], keyPID: UInt16, value: AUID) throws -> AAFWeakReferenceProperty {
    try addWeakRefProperty(parent: parent, pid: pid, pidPath: pidPath, keyPID: keyPID, value: .auid(value))
}

@discardableResult
public func addWeakRefProperty(parent: AAFObject, pid: UInt16, pidPath: [UInt16], keyPID: UInt16, value: MobID) throws -> AAFWeakReferenceProperty {
    try addWeakRefProperty(parent: parent, pid: pid, pidPath: pidPath, keyPID: keyPID, value: .mobID(value))
}

@discardableResult
public func addClassDefWeakRefProperty(parent: AAFObject, pid: UInt16, value: AUID) throws -> AAFWeakReferenceProperty {
    try addWeakRefProperty(parent: parent, pid: pid, pidPath: [0x0001, 0x0003], keyPID: 0x0005, value: value)
}

@discardableResult
public func addTypeDefWeakRefProperty(parent: AAFObject, pid: UInt16, value: AUID) throws -> AAFWeakReferenceProperty {
    try addWeakRefProperty(parent: parent, pid: pid, pidPath: [0x0001, 0x0004], keyPID: 0x0005, value: value)
}

@discardableResult
public func addStrongRefSetProperty(parent: AAFObject, pid: UInt16, propertyName: String, uniquePID: UInt16, keySize: UInt8 = 16) -> AAFStrongReferenceSetProperty {
    let property = AAFStrongReferenceSetProperty(parent: parent, pid: pid, format: AAFPropertyFormats.sfStrongObjectReferenceSet)
    let name = BinaryPrimitives.mangleName(propertyName, pid: UInt32(pid), size: 22)
    property.setIndexName(name)
    property.keyPID = uniquePID
    property.keySize = keySize
    parent.propertyEntries[pid] = property
    return property
}

@discardableResult
public func addTypeDefWeakRefVectorProperty(parent: AAFObject, pid: UInt16, propertyName: String, values: [AUID]) throws -> AAFWeakReferenceVectorProperty {
    guard let root = parent.root else {
        throw AAFError.property("weak-reference-vector helper requires an attached AAFFile root")
    }
    let property = AAFWeakReferenceVectorProperty(parent: parent, pid: pid, format: AAFPropertyFormats.sfWeakObjectReferenceVector)
    property.weakReferenceIndex = root.weakReferenceIndex([0x0001, 0x0004])
    property.keyPID = 0x0005
    property.keySize = 16
    property.setIndexName(BinaryPrimitives.mangleName(propertyName, pid: UInt32(pid), size: 32))
    property.extendReferences(values.map { .auid($0) })
    parent.propertyEntries[pid] = property
    return property
}
