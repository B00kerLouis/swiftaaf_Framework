import Foundation

public final class AAFObject: CustomStringConvertible {
    public var classID: AUID?
    public weak var root: AAFFile?
    public var directory: CFBDirectoryEntry?
    public var propertyEntries: [UInt16: AAFProperty]

    public init(classID: AUID? = nil, root: AAFFile? = nil, directory: CFBDirectoryEntry? = nil) {
        self.classID = classID ?? directory?.classID
        self.root = root
        self.directory = directory
        self.propertyEntries = [:]
    }

    public var name: String {
        classDefinition?.className ?? directory?.name ?? String(describing: Self.self)
    }

    public var description: String {
        "<AAFObject \(name)>"
    }

    public var classDefinition: AAFClassDefinition? {
        root?.metaDictionary?.lookupClassDefinition(classID)
    }

    public var uniqueProperty: AAFProperty {
        get throws {
            guard let pid = classDefinition?.uniqueKeyPID,
                  let property = propertyEntries[pid] else {
                throw AAFError.property("Object has no unique property")
            }
            return property
        }
    }

    public var uniqueKey: Any? {
        get throws {
            try uniqueProperty.decodedValue()
        }
    }

    public var properties: [AAFProperty] {
        Array(propertyEntries.values)
    }

    public func allKeys() -> [UInt16] {
        Array(propertyEntries.keys).sorted()
    }

    public func allPropertyNames() -> [String] {
        classDefinition?.allPropertyDefinitions().map(\.propertyName) ?? []
    }

    public func propertyNames() -> [String] {
        properties.compactMap(\.name)
    }

    public func keys() -> [UInt16] {
        allKeys()
    }

    public func get(_ pid: UInt16) -> AAFProperty? {
        propertyEntries[pid]
    }

    public func get(_ key: String, allKeys: Bool = true) -> AAFProperty? {
        if let property = propertyEntries.values.first(where: { $0.name == key }) {
            return property
        }

        guard allKeys,
              let propertyDefinition = classDefinition?.allPropertyDefinitions().first(where: { $0.propertyName == key }) else {
            return nil
        }

        let format = resolvedStoreFormat(for: propertyDefinition)
        return AAFProperty.make(parent: self, pid: propertyDefinition.pid, format: format, version: AAFPropertyFormats.propertyVersion)
    }

    public subscript(pid: UInt16) -> AAFProperty? {
        get {
            propertyEntries[pid]
        }
        set {
            propertyEntries[pid] = newValue
        }
    }

    public subscript(key: String) -> AAFProperty? {
        get {
            get(key)
        }
        set {
            if let newValue {
                newValue.parent = self
                propertyEntries[newValue.pid] = newValue
            } else if let property = get(key, allKeys: false) {
                propertyEntries.removeValue(forKey: property.pid)
            }
        }
    }

    public func contains(_ pid: UInt16) -> Bool {
        propertyEntries[pid] != nil
    }

    public func contains(_ key: String, allKeys: Bool = false) -> Bool {
        get(key, allKeys: allKeys) != nil
    }

    public func value(for key: String, default defaultValue: Any? = nil) throws -> Any? {
        guard let property = get(key, allKeys: false) else {
            return defaultValue
        }
        return try property.decodedValue()
    }

    public func getValue(_ key: String, default defaultValue: Any? = nil) throws -> Any? {
        try value(for: key, default: defaultValue)
    }

    public func remove(_ key: String) throws {
        guard let property = get(key, allKeys: false) else {
            throw AAFError.property("property not found: \(key)")
        }
        propertyEntries.removeValue(forKey: property.pid)
        try markModifiedIfAttached()
    }

    public func stringProperty(_ pid: UInt16) -> String? {
        guard let data = propertyEntries[pid]?.data else {
            return nil
        }
        return BinaryPrimitives.decodeUTF16LE(data)
    }

    public func boolProperty(_ pid: UInt16) -> Bool? {
        guard let byte = propertyEntries[pid]?.data?.first else {
            return nil
        }
        return byte == 1
    }

    public func auidProperty(_ pid: UInt16) throws -> AUID? {
        guard let data = propertyEntries[pid]?.data else {
            return nil
        }
        return try AUID(bytesLE: data)
    }

    public func uint16Property(_ pid: UInt16) throws -> UInt16? {
        guard let data = propertyEntries[pid]?.data else {
            return nil
        }
        var reader = EndianDataReader(data: data)
        return try reader.readUInt16LE()
    }

    public func uint32Property(_ pid: UInt16) throws -> UInt32? {
        guard let data = propertyEntries[pid]?.data else {
            return nil
        }
        var reader = EndianDataReader(data: data)
        return try reader.readUInt32LE()
    }

    public func detach(delete: Bool = false) throws {
        let frames = try walkReferences(topDown: true)
        for frame in frames {
            let object = frame.object
            for property in object.properties {
                switch property {
                case is AAFStrongReferenceProperty,
                     is AAFStrongReferenceVectorProperty,
                     is AAFStrongReferenceSetProperty,
                     is AAFStreamProperty:
                    try property.detach()
                default:
                    break
                }
            }

            if let directory = object.directory {
                let owner = object.root
                let path = directory.path()
                _ = owner?.manager.pop(path)
                if delete {
                    try owner?.cfb.removeTree(path)
                }
                object.directory = nil
            }
        }

        if let directory {
            let path = directory.path()
            _ = root?.manager.pop(path)
            self.directory = nil
        }
    }

    public func attach(to directory: CFBDirectoryEntry) throws {
        if let current = self.directory {
            throw AAFError.attach("cannot attach object to \(directory.path()); already attached to \(current.path())")
        }
        guard let root else {
            throw AAFError.attach("cannot attach object without root AAFFile")
        }

        self.directory = directory
        directory.classID = classID
        try root.manager.addModified(self)

        for property in propertyEntries.values {
            switch property {
            case is AAFStrongReferenceProperty,
                 is AAFStrongReferenceVectorProperty,
                 is AAFStrongReferenceSetProperty,
                 is AAFStreamProperty:
                try property.attach()
            default:
                break
            }
        }
    }

    public func attach(_ directory: CFBDirectoryEntry) throws {
        try attach(to: directory)
    }

    public func walkReferences(topDown: Bool = false) throws -> [(object: AAFObject, streams: [AAFStreamProperty])] {
        var references: [AAFObject] = []
        var streams: [AAFStreamProperty] = []

        for property in properties {
            switch property {
            case let strongReference as AAFStrongReferenceProperty:
                if let object = try strongReference.objectValue() {
                    references.append(object)
                }
            case let vector as AAFStrongReferenceVectorProperty:
                references.append(contentsOf: try vector.objects())
            case let set as AAFStrongReferenceSetProperty:
                references.append(contentsOf: try set.values())
            case let stream as AAFStreamProperty:
                streams.append(stream)
            default:
                break
            }
        }

        var result: [(object: AAFObject, streams: [AAFStreamProperty])] = []
        if !topDown {
            result.append((self, streams))
        }
        for object in references {
            result.append(contentsOf: try object.walkReferences(topDown: topDown))
        }
        if topDown {
            result.append((self, streams))
        }
        return result
    }

    public func dumpString(space: String = "") throws -> String {
        let indent = "  "
        var lines: [String] = []

        for property in properties.sorted(by: { $0.pid < $1.pid }) {
            let propertyName = property.name ?? String(format: "0x%04x", property.pid)
            let typeName = property.typeDefinition?.typeName ?? "UnknownType"

            switch property {
            case let strongReference as AAFStrongReferenceProperty:
                lines.append("\(space)\(propertyName) \(typeName)")
                if let object = try strongReference.objectValue() {
                    lines.append(try object.dumpString(space: space + indent))
                }
            case let vector as AAFStrongReferenceVectorProperty:
                lines.append("\(space)\(propertyName) \(typeName)")
                for object in try vector.objects() {
                    lines.append("\(space + indent)\(object)")
                    lines.append(try object.dumpString(space: space + indent + indent))
                }
            case let set as AAFStrongReferenceSetProperty:
                lines.append("\(space)\(propertyName) \(typeName)")
                for (_, object) in try set.items() {
                    lines.append("\(space + indent)\(object)")
                    lines.append(try object.dumpString(space: space + indent + indent))
                }
            default:
                let value = try property.decodedValue().map { String(describing: $0) } ?? "nil"
                lines.append("\(space)\(propertyName) \(typeName) \(value)")
            }
        }

        guard !lines.isEmpty else {
            return ""
        }
        return lines.joined(separator: "\n") + "\n"
    }

    public func dump(space: String = "") throws {
        print(try dumpString(space: space), terminator: "")
    }

    public func validate() throws {
        guard let classDefinition else {
            return
        }

        let missing = classDefinition.allPropertyDefinitions().filter { propertyDefinition in
            if propertyDefinition.optional {
                return false
            }
            if propertyEntries[propertyDefinition.pid] != nil {
                return false
            }
            return propertyDefinition.propertyName != "ObjClass"
        }

        guard missing.isEmpty else {
            let details = missing
                .map { "\($0.propertyName) \($0.typeDefinition?.typeName ?? String(describing: $0.typeID))" }
                .joined(separator: "\n    ")
            throw AAFError.property("\(self) missing the following required properties:\n    \(details)")
        }
    }

    public func readProperties() throws {
        propertyEntries = [:]
        guard let streamEntry = try directory?.get("properties") else {
            return
        }

        let stream = try streamEntry.open()
        var reader = EndianDataReader(data: try stream.read())
        let byteOrder = try reader.readUInt8()
        guard byteOrder == 0x4c else {
            throw AAFError.property("big-endian property streams are not supported")
        }

        let version = try reader.readUInt8()
        let entryCount = Int(try reader.readUInt16LE())
        var table: [(pid: UInt16, format: UInt16, byteSize: UInt16)] = []
        table.reserveCapacity(entryCount)

        for _ in 0..<entryCount {
            table.append((
                pid: try reader.readUInt16LE(),
                format: try reader.readUInt16LE(),
                byteSize: try reader.readUInt16LE()
            ))
        }

        for entry in table {
            let data = try reader.readData(count: Int(entry.byteSize))
            let property = AAFProperty.make(parent: self, pid: entry.pid, format: entry.format, version: version)
            property.data = data
            propertyEntries[entry.pid] = property
        }

        for property in propertyEntries.values {
            try property.decode()
        }

        for property in propertyEntries.values {
            switch property {
            case is AAFStrongReferenceSetProperty,
                 is AAFStrongReferenceVectorProperty,
                 is AAFWeakReferenceArrayProperty:
                try property.readIndex()
            default:
                break
            }
        }
    }

    public func writeProperties(validate: Bool = true) throws {
        guard let directory else {
            throw AAFError.property("object is not attached to a CFB directory")
        }
        if validate {
            try self.validate()
        }

        let stream = try directory.touch("properties").open(mode: .readWrite)
        var writer = EndianDataWriter()
        writer.writeUInt8(0x4c)
        writer.writeUInt8(AAFPropertyFormats.propertyVersion)
        writer.writeUInt16LE(UInt16(propertyEntries.count))

        let properties = propertyEntries.values.sorted { $0.pid < $1.pid }
        for property in properties {
            guard let data = property.data else {
                throw AAFError.property("property \(property.pid) has no data")
            }
            writer.writeUInt16LE(property.pid)
            writer.writeUInt16LE(property.format)
            writer.writeUInt16LE(UInt16(data.count))
        }

        for property in properties {
            writer.writeData(property.data ?? Data())
        }

        try stream.seek(0)
        try stream.write(writer.data)
        try stream.truncate(UInt64(writer.data.count))

        for property in properties {
            switch property {
            case is AAFStrongReferenceSetProperty,
                 is AAFStrongReferenceVectorProperty,
                 is AAFWeakReferenceArrayProperty:
                try property.writeIndex()
            default:
                break
            }
        }
    }

    func markModifiedIfAttached() throws {
        guard directory != nil else {
            return
        }
        try root?.manager.addModified(self)
    }

    private func resolvedStoreFormat(for propertyDefinition: AAFPropertyDefinition) -> UInt16 {
        let operationGroupParametersAUID = try! AUID("06010104-060a-0000-060e-2b3401010102")
        if propertyDefinition.auid == operationGroupParametersAUID {
            return AAFPropertyFormats.sfStrongObjectReferenceSet
        }
        return propertyDefinition.storeFormat ?? AAFPropertyFormats.sfData
    }
}
