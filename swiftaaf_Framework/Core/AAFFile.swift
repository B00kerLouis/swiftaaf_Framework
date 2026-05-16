import Foundation

public final class AAFFile {
    public let cfb: CompoundFileBinary
    public let mode: CFBFileMode
    public let canonicalMode: String
    public private(set) var isOpen = true
    public private(set) var weakReferenceTable: [[UInt16]] = []
    public private(set) var manager: AAFObjectManager! = nil
    public private(set) var create: AAFFactory! = nil
    public private(set) var metaDictionary: AAFMetaDictionary?

    public init(url: URL, mode: CFBFileMode = .read, sectorSize: Int = 4096) throws {
        self.mode = mode
        self.canonicalMode = mode.aafCanonicalString
        self.cfb = try CompoundFileBinary(url: url, mode: mode, sectorSize: sectorSize)
        self.manager = AAFObjectManager(root: self)
        self.create = AAFFactory(root: self)
        try readReferenceProperties()
        if mode == .write {
            try setupEmpty()
        } else if try cfb.find("/MetaDictionary-1") != nil {
            self.metaDictionary = try AAFMetaDictionary(root: self)
        }
    }

    public convenience init(path: String, mode: CFBFileMode = .read, sectorSize: Int = 4096) throws {
        try self.init(url: URL(fileURLWithPath: path), mode: mode, sectorSize: sectorSize)
    }

    public convenience init(url: URL, mode: String, sectorSize: Int = 4096) throws {
        try self.init(url: url, mode: try Self.cfbMode(forAAFMode: mode), sectorSize: sectorSize)
    }

    public convenience init(path: String, mode: String, sectorSize: Int = 4096) throws {
        try self.init(url: URL(fileURLWithPath: path), mode: mode, sectorSize: sectorSize)
    }

    public static func cfbMode(forAAFMode mode: String) throws -> CFBFileMode {
        switch mode {
        case "r", "rb":
            return .read
        case "r+", "rb+", "rw":
            return .readWrite
        case "w", "w+", "wb+":
            return .write
        default:
            throw AAFError.invalidValue("invalid mode: \(mode)")
        }
    }

    public func object(at path: String) throws -> AAFObject? {
        guard let directory = try cfb.find(path), directory.isDirectory else {
            return nil
        }
        return try manager.readObject(directory)
    }

    public var writeable: Bool {
        mode != .read
    }

    public var root: AAFObject {
        get throws {
            try rootObject()
        }
    }

    public var header: AAFObject {
        get throws {
            guard let property = try rootObject().get(0x0002) as? AAFStrongReferenceProperty,
                  let value = try property.objectValue() else {
                throw AAFError.property("AAF root has no Header property")
            }
            return value
        }
    }

    public var content: AAFObject {
        get throws {
            guard let property = try header.get("Content", allKeys: false) as? AAFStrongReferenceProperty,
                  let value = try property.objectValue() else {
                throw AAFError.property("AAF Header has no Content property")
            }
            return value
        }
    }

    public var dictionary: AAFObject {
        get throws {
            guard let property = try header.get("Dictionary", allKeys: false) as? AAFStrongReferenceProperty,
                  let value = try property.objectValue() else {
                throw AAFError.property("AAF Header has no Dictionary property")
            }
            return value
        }
    }

    public func save() throws {
        if mode != .read {
            try writeReferenceProperties()
            try manager.writeObjects(validate: true)
        }
    }

    public func close() throws {
        guard isOpen else {
            return
        }
        try save()
        try manager.removeTemp()
        try cfb.close()
        isOpen = false
    }

    public func rootObject() throws -> AAFObject {
        try manager.readObject(at: "/")
    }

    public func dumpString() throws -> String {
        try rootObject().dumpString()
    }

    public func dump() throws {
        try rootObject().dump()
    }

    public var metadict: AAFMetaDictionary? {
        metaDictionary
    }

    public func setupEmpty() throws {
        let now = Date()
        let metaDictionaryClassID = try AUID("0d010101-0225-0000-060e-2b3402060101")
        _ = try cfb.makedir("/MetaDictionary-1", classID: metaDictionaryClassID)
        self.metaDictionary = try AAFMetaDictionary(root: self)
        _ = weakReferenceIndex([0x0001, 0x0003])
        _ = weakReferenceIndex([0x0001, 0x0004])
        try materializeBaseMetaDictionary()

        let root = try rootObject()
        try (root.get("MetaDictionary") as? AAFStrongReferenceProperty)?.setObjectValue(metaDictionary?.object)

        let header = try create.Header()
        try (root.get("Header") as? AAFStrongReferenceProperty)?.setObjectValue(header)

        let dictionary = try create.Dictionary()
        try (header.get("Dictionary") as? AAFStrongReferenceProperty)?.setObjectValue(dictionary)
        try setupDictionaryDefaults(dictionary)

        let content = try create.ContentStorage()
        try (header.get("Content") as? AAFStrongReferenceProperty)?.setObjectValue(content)
        try (content.get("Mobs") as? AAFStrongReferenceSetProperty)?.setObjects([])

        try header.get("OperationalPattern")?.setDecodedValue(AUID("0d011201-0100-0000-060e-2b3404010105"))
        try header.get("ObjectModelVersion")?.setDecodedValue(UInt32(1))
        try header.get("Version")?.setDecodedValue(["major": Int8(1), "minor": Int8(2)])
        try header.get("LastModified")?.setDecodedValue(now)
        try header.get("ByteOrder")?.setDecodedValue(UInt16(0x4949))

        let identification = try create.Identification()
        try identification.get("ProductName")?.setDecodedValue("PyAAF")
        try identification.get("CompanyName")?.setDecodedValue("CompanyName")
        try identification.get("ProductVersionString")?.setDecodedValue("2.0.0")
        try identification.get("ProductID")?.setDecodedValue(AUID("97e04c67-dbe6-4d11-bcd7-3a3a4253a2ef"))
        try identification.get("Date")?.setDecodedValue(now)
        try identification.get("Platform")?.setDecodedValue(ProcessInfo.processInfo.operatingSystemVersionString)
        try identification.get("GenerationAUID")?.setDecodedValue(AUID(uuid: UUID()))
        try (header.get("IdentificationList") as? AAFStrongReferenceVectorProperty)?.setObjects([identification])
    }

    private func materializeBaseMetaDictionary() throws {
        guard let metaDictionaryObject = metaDictionary?.object else {
            throw AAFError.property("MetaDictionary is unavailable")
        }

        let classDefinitions = addStrongRefSetProperty(
            parent: metaDictionaryObject,
            pid: AAFMetaDictionary.pidClassDefinitions,
            propertyName: "ClassDefinitions",
            uniquePID: AAFMetaDictionary.pidAUID
        )
        let typeDefinitions = addStrongRefSetProperty(
            parent: metaDictionaryObject,
            pid: AAFMetaDictionary.pidTypeDefinitions,
            propertyName: "TypeDefinitions",
            uniquePID: AAFMetaDictionary.pidAUID
        )

        for model in AAFBuiltinModel.classDefinitions where model.name != "Root" {
            try classDefinitions.append(makeClassDefinitionObject(model))
        }

        for model in baseTypeDefinitionOrder() {
            try typeDefinitions.append(makeTypeDefinitionObject(model))
        }
    }

    private func makeClassDefinitionObject(_ model: AAFBuiltinClassDefinition) throws -> AAFObject {
        let classDefinitionClassID = try AUID("0d010101-0201-0000-060e-2b3402060101")
        let object = AAFObject(classID: classDefinitionClassID, root: self, directory: nil)
        addStringProperty(parent: object, pid: AAFMetaDictionary.pidName, value: model.name)
        addAUIDProperty(parent: object, pid: AAFMetaDictionary.pidAUID, value: model.auid)
        addBoolProperty(parent: object, pid: AAFMetaDictionary.pidConcrete, value: model.concrete)
        try addClassDefWeakRefProperty(parent: object, pid: AAFMetaDictionary.pidParent, value: model.parentID ?? model.auid)

        let properties = addStrongRefSetProperty(
            parent: object,
            pid: AAFMetaDictionary.pidProperties,
            propertyName: "Properties",
            uniquePID: AAFMetaDictionary.pidAUID
        )
        for property in model.properties {
            try properties.append(makePropertyDefinitionObject(property))
        }
        return object
    }

    private func makePropertyDefinitionObject(_ model: AAFBuiltinPropertyDefinition) throws -> AAFObject {
        let propertyDefinitionClassID = try AUID("0d010101-0202-0000-060e-2b3402060101")
        let object = AAFObject(classID: propertyDefinitionClassID, root: self, directory: nil)
        addStringProperty(parent: object, pid: AAFMetaDictionary.pidName, value: model.name)
        addAUIDProperty(parent: object, pid: AAFMetaDictionary.pidAUID, value: model.auid)
        addAUIDProperty(parent: object, pid: AAFMetaDictionary.pidType, value: model.typeID)
        addBoolProperty(parent: object, pid: AAFMetaDictionary.pidOptional, value: model.optional)
        addUInt16LEProperty(parent: object, pid: AAFMetaDictionary.pidPID, value: model.pid)
        addBoolProperty(parent: object, pid: AAFMetaDictionary.pidUnique, value: model.unique)
        return object
    }

    private func makeTypeDefinitionObject(_ model: AAFBuiltinTypeDefinition) throws -> AAFObject {
        let object = AAFObject(classID: model.classID, root: self, directory: nil)
        addStringProperty(parent: object, pid: AAFMetaDictionary.pidName, value: model.name)
        addAUIDProperty(parent: object, pid: AAFMetaDictionary.pidAUID, value: model.auid)

        switch model.kind {
        case .int:
            addUInt8Property(parent: object, pid: 0x000f, value: UInt8(model.intSize ?? 0))
            addBoolProperty(parent: object, pid: 0x0010, value: model.signed ?? false)
        case .strongReference:
            if let referencedClassID = model.referencedClassID {
                try addClassDefWeakRefProperty(parent: object, pid: 0x0011, value: referencedClassID)
            }
        case .weakReference:
            if let referencedClassID = model.referencedClassID {
                try addClassDefWeakRefProperty(parent: object, pid: 0x0012, value: referencedClassID)
            }
            addAUIDArrayProperty(parent: object, pid: 0x0013, values: model.weakReferenceTargetSetPath)
        case .enumeration:
            if let elementTypeID = model.elementTypeID {
                try addTypeDefWeakRefProperty(parent: object, pid: 0x0014, value: elementTypeID)
            }
            let elements = model.enumElements.sorted { lhs, rhs in lhs.key < rhs.key }
            addUTF16ArrayProperty(parent: object, pid: 0x0015, values: elements.map(\.value))
            addInt64LEArrayProperty(parent: object, pid: 0x0016, values: elements.map(\.key))
        case .fixedArray:
            if let elementTypeID = model.elementTypeID {
                try addTypeDefWeakRefProperty(parent: object, pid: 0x0017, value: elementTypeID)
            }
            addUInt32LEProperty(parent: object, pid: 0x0018, value: UInt32(model.fixedCount ?? 0))
        case .variableArray:
            if let elementTypeID = model.elementTypeID {
                try addTypeDefWeakRefProperty(parent: object, pid: 0x0019, value: elementTypeID)
            }
        case .set:
            if let elementTypeID = model.elementTypeID {
                try addTypeDefWeakRefProperty(parent: object, pid: 0x001a, value: elementTypeID)
            }
        case .string:
            if let elementTypeID = model.elementTypeID {
                try addTypeDefWeakRefProperty(parent: object, pid: 0x001b, value: elementTypeID)
            }
        case .record:
            let names = model.recordFields.map(\.name)
            let typeIDs = model.recordFields.map(\.typeID)
            try addTypeDefWeakRefVectorProperty(parent: object, pid: 0x001c, propertyName: "MemberTypes", values: typeIDs)
            addUTF16ArrayProperty(parent: object, pid: 0x001d, values: names)
        case .rename:
            if let elementTypeID = model.elementTypeID {
                try addTypeDefWeakRefProperty(parent: object, pid: 0x001e, value: elementTypeID)
            }
        case .extendibleEnumeration:
            let elements = model.extendibleEnumElements.sorted { lhs, rhs in
                lhs.key.bytesLE.lexicographicallyPrecedes(rhs.key.bytesLE)
            }
            addUTF16ArrayProperty(parent: object, pid: 0x001f, values: elements.map(\.value))
            addAUIDArrayProperty(parent: object, pid: 0x0020, values: elements.map(\.key))
        case .genericCharacter:
            addUInt8Property(parent: object, pid: 0xffbc, value: UInt8(model.genericCharacterSize ?? 0))
        case .stream, .opaque, .indirect, .character, .base:
            break
        }
        return object
    }

    private func baseTypeDefinitionOrder() -> [AAFBuiltinTypeDefinition] {
        let rootTypeNames = Set(["HeaderStrongRefence", "MetaDictionaryStrongReference"])
        var result: [AAFBuiltinTypeDefinition] = []
        for name in ["HeaderStrongRefence", "MetaDictionaryStrongReference"] {
            if let model = AAFBuiltinModel.typeDefinitionsByName[name] {
                result.append(model)
            }
        }
        result.append(contentsOf: AAFBuiltinModel.typeDefinitions.filter { !rootTypeNames.contains($0.name) })
        return result
    }

    public func weakReferenceProperty(index: UInt16) throws -> (parent: AAFObject, property: AAFProperty) {
        guard Int(index) < weakReferenceTable.count else {
            throw AAFError.property("weak-reference index out of range: \(index)")
        }
        let pidPath = weakReferenceTable[Int(index)]
        guard let finalPID = pidPath.last else {
            throw AAFError.property("weak-reference path is empty")
        }

        var object = try rootObject()
        for pid in pidPath.dropLast() {
            guard let property = object.get(pid) else {
                throw AAFError.property("weak-reference path missing pid \(pid)")
            }
            guard let strongReference = property as? AAFStrongReferenceProperty,
                  let nextObject = try strongReference.objectValue() else {
                throw AAFError.property("weak-reference path pid \(pid) is not a strong object reference")
            }
            object = nextObject
        }

        guard let property = object.get(finalPID) else {
            throw AAFError.property("weak-reference target missing pid \(finalPID)")
        }
        return (object, property)
    }

    public func weakrefProp(_ index: UInt16) throws -> (parent: AAFObject, property: AAFProperty) {
        try weakReferenceProperty(index: index)
    }

    public func resolveWeakReference(index: UInt16, keyPID: UInt16, key: AAFReferenceKey) throws -> AAFObject? {
        let (_, property) = try weakReferenceProperty(index: index)
        switch property {
        case let strongSet as AAFStrongReferenceSetProperty:
            if let setKeyPID = strongSet.keyPID, setKeyPID != keyPID {
                throw AAFError.property("weak-reference key pid \(keyPID) does not match target key pid \(setKeyPID)")
            }
            return try strongSet.object(for: key)
        default:
            throw AAFError.property("unsupported weak-reference target property: \(property.formatName)")
        }
    }

    public func resovleWeakref(index: UInt16, refPID: UInt16, ref: AAFReferenceKey) throws -> AAFObject? {
        try resolveWeakReference(index: index, keyPID: refPID, key: ref)
    }

    public func weakReferenceIndex(_ pidPath: [UInt16]) -> UInt16 {
        if let index = weakReferenceTable.firstIndex(of: pidPath) {
            return UInt16(index)
        }
        weakReferenceTable.append(pidPath)
        return UInt16(weakReferenceTable.count - 1)
    }

    public func weakrefIndex(_ pidPath: [UInt16]) -> UInt16 {
        weakReferenceIndex(pidPath)
    }

    private func setupDictionaryDefaults(_ dictionary: AAFObject) throws {
        guard let dataDefinitions = dictionary.get("DataDefinitions") as? AAFStrongReferenceSetProperty,
              let containerDefinitions = dictionary.get("ContainerDefinitions") as? AAFStrongReferenceSetProperty,
              let codecDefinitions = dictionary.get("CodecDefinitions") as? AAFStrongReferenceSetProperty else {
            throw AAFError.property("Dictionary default definition properties are unavailable")
        }

        var dataDefinitionsByName: [String: AAFObject] = [:]
        for record in AAFDefaultDefinitions.dataDefinitions {
            let object = try makeDefinitionObject(className: "DataDefinition", record: record)
            try dataDefinitions.append(object)
            dataDefinitionsByName[record.name] = object
            dataDefinitionsByName[Self.shortDefinitionName(record.name)] = object
        }

        for record in AAFDefaultDefinitions.containerDefinitions {
            let object = try makeDefinitionObject(className: "ContainerDefinition", record: record)
            try containerDefinitions.append(object)
        }

        for record in AAFDefaultDefinitions.codecDefinitions {
            let object = try makeDefinitionObject(className: "CodecDefinition", record: AAFDefaultDefinitionRecord(
                id: record.id,
                name: record.name,
                description: record.description
            ))
            if let classID = metaDictionary?.lookupClassDefinition(named: record.fileDescriptorClass)?.auid {
                _ = try addClassDefWeakRefProperty(parent: object, pid: 0x2301, value: classID)
            }
            let referencedDataDefinitions = record.dataDefinitionNames.compactMap { dataDefinitionsByName[$0] }
            try (object.get("DataDefinitions") as? AAFWeakReferenceVectorProperty)?.setObjects(referencedDataDefinitions)
            try codecDefinitions.append(object)
        }
    }

    private func makeDefinitionObject(className: String, record: AAFDefaultDefinitionRecord) throws -> AAFObject {
        let object = try create.createInstance(className)
        try object.get("Identification")?.setDecodedValue(AUID(record.id))
        try object.get("Name")?.setDecodedValue(record.name)
        try object.get("Description")?.setDecodedValue(record.description)
        return object
    }

    private static func shortDefinitionName(_ name: String) -> String {
        name
            .replacingOccurrences(of: "DataDef_", with: "")
            .replacingOccurrences(of: "ContainerDef_", with: "")
    }

    public func readReferenceProperties() throws {
        weakReferenceTable = []
        guard try cfb.find("/referenced properties") != nil else {
            return
        }

        let stream = try cfb.open("/referenced properties")
        let bytes = try stream.read()
        guard !bytes.isEmpty else {
            return
        }

        var reader = EndianDataReader(data: bytes)
        let byteOrder = try reader.readUInt8()
        guard byteOrder == 0x4c else {
            throw AAFError.property("big-endian reference-property streams are not supported")
        }

        let pathCount = Int(try reader.readUInt16LE())
        let pidCount = Int(try reader.readUInt32LE())
        var path: [UInt16] = []
        for _ in 0..<pidCount {
            let pid = try reader.readUInt16LE()
            if pid == 0 {
                weakReferenceTable.append(path)
                path = []
            } else {
                path.append(pid)
            }
        }

        guard path.isEmpty, weakReferenceTable.count == pathCount else {
            throw AAFError.property("referenced properties stream path count mismatch")
        }
    }

    public func writeReferenceProperties() throws {
        let stream = try cfb.open("/referenced properties", mode: .write)
        var writer = EndianDataWriter()
        writer.writeUInt8(0x4c)
        writer.writeUInt16LE(UInt16(weakReferenceTable.count))

        var pidCount = 0
        for path in weakReferenceTable {
            pidCount += path.count + 1
        }
        writer.writeUInt32LE(UInt32(pidCount))

        for path in weakReferenceTable {
            for pid in path {
                writer.writeUInt16LE(pid)
            }
            writer.writeUInt16LE(0)
        }

        try stream.write(writer.data)
        try stream.truncate(UInt64(writer.data.count))
    }
}

public func openAAF(_ path: String, mode: CFBFileMode = .read, sectorSize: Int = 4096) throws -> AAFFile {
    try AAFFile(path: path, mode: mode, sectorSize: sectorSize)
}

public func openAAF(_ path: String, mode: String = "r", sectorSize: Int = 4096) throws -> AAFFile {
    try AAFFile(path: path, mode: mode, sectorSize: sectorSize)
}

private extension CFBFileMode {
    var aafCanonicalString: String {
        switch self {
        case .read:
            return "rb"
        case .readWrite:
            return "rb+"
        case .write:
            return "wb+"
        }
    }
}
