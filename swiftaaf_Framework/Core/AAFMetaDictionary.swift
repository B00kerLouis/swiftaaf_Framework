import Foundation

public enum AAFTypeKind: String {
    case base
    case int
    case strongReference
    case weakReference
    case enumeration
    case fixedArray
    case variableArray
    case set
    case string
    case stream
    case record
    case rename
    case extendibleEnumeration
    case indirect
    case opaque
    case character
    case genericCharacter
}

public final class AAFMetaDictionary {
    public static let pidName: UInt16 = 0x0006
    public static let pidAUID: UInt16 = 0x0005
    public static let pidType: UInt16 = 0x000b
    public static let pidOptional: UInt16 = 0x000c
    public static let pidPID: UInt16 = 0x000d
    public static let pidUnique: UInt16 = 0x000e
    public static let pidParent: UInt16 = 0x0008
    public static let pidProperties: UInt16 = 0x0009
    public static let pidConcrete: UInt16 = 0x000a
    public static let pidClassDefinitions: UInt16 = 0x0003
    public static let pidTypeDefinitions: UInt16 = 0x0004

    public unowned let root: AAFFile
    public let object: AAFObject
    public private(set) var classDefinitionsByName: [String: AAFClassDefinition] = [:]
    public private(set) var classDefinitionsByAUID: [AUID: AAFClassDefinition] = [:]
    public private(set) var typeDefinitionsByName: [String: AAFTypeDefinition] = [:]
    public private(set) var typeDefinitionsByAUID: [AUID: AAFTypeDefinition] = [:]

    public init(root: AAFFile) throws {
        self.root = root
        self.object = try root.manager.readObject(at: "/MetaDictionary-1")
        registerBuiltinDefinitions()
        try readDefinitions()
    }

    public func lookupClassDefinition(_ key: AUID?) -> AAFClassDefinition? {
        guard let key else {
            return nil
        }
        return classDefinitionsByAUID[key]
    }

    public func lookupClassDefinition(named name: String) -> AAFClassDefinition? {
        classDefinitionsByName[name]
    }

    public func lookupTypeDefinition(_ key: AUID?) -> AAFTypeDefinition? {
        guard let key else {
            return nil
        }
        return typeDefinitionsByAUID[key]
    }

    public func lookupTypeDefinition(named name: String) -> AAFTypeDefinition? {
        typeDefinitionsByName[name]
    }

    private func readDefinitions() throws {
        try readTypeDefinitions()
        try readClassDefinitions()
        registerRootClassDefinition()
        applyClassAliases()
    }

    private func registerBuiltinDefinitions() {
        for model in AAFBuiltinModel.typeDefinitions {
            registerTypeDefinition(AAFTypeDefinition(builtin: model, metaDictionary: self))
        }

        for model in AAFBuiltinModel.classDefinitions {
            registerClassDefinition(AAFClassDefinition(builtin: model, metaDictionary: self))
        }

        applyClassAliases()
    }

    private func registerTypeDefinition(_ definition: AAFTypeDefinition) {
        typeDefinitionsByName[definition.typeName] = definition
        typeDefinitionsByAUID[definition.auid] = definition
    }

    private func registerClassDefinition(_ definition: AAFClassDefinition) {
        classDefinitionsByName[definition.className] = definition
        classDefinitionsByAUID[definition.auid] = definition
    }

    private func applyClassAliases() {
        for (alias, target) in AAFBuiltinModel.classAliases {
            if let definition = classDefinitionsByName[target] {
                classDefinitionsByName[alias] = definition
            }
        }
    }

    private func readTypeDefinitions() throws {
        guard let typeSet = object.get(Self.pidTypeDefinitions) as? AAFStrongReferenceSetProperty else {
            return
        }

        for key in typeSet.referenceOrder {
            guard let typeObject = try typeSet.object(for: key),
                  let definition = try AAFTypeDefinition(object: typeObject, metaDictionary: self) else {
                continue
            }
            registerTypeDefinition(definition)
        }
    }

    private func readClassDefinitions() throws {
        guard let classSet = object.get(Self.pidClassDefinitions) as? AAFStrongReferenceSetProperty else {
            return
        }

        for key in classSet.referenceOrder {
            guard let classObject = try classSet.object(for: key),
                  let definition = try AAFClassDefinition(object: classObject, metaDictionary: self) else {
                continue
            }
            registerClassDefinition(definition)
        }
    }

    private func registerRootClassDefinition() {
        let rootAUID = try! AUID("b3b398a5-1c90-11d4-8053-080036210804")
        guard classDefinitionsByAUID[rootAUID] == nil else {
            return
        }

        let headerType = try! AUID("05022800-0000-0000-060e-2b3401040101")
        let metaDictionaryType = try! AUID("05022700-0000-0000-060e-2b3401040101")
        let headerProperty = AAFPropertyDefinition(
            auid: try! AUID("0d010301-0102-0100-060e-2b3401010102"),
            propertyName: "Header",
            pid: 0x0002,
            typeID: headerType,
            optional: false,
            unique: false,
            object: nil,
            metaDictionary: self
        )
        let metaDictionaryProperty = AAFPropertyDefinition(
            auid: try! AUID("0d010301-0101-0100-060e-2b3401010102"),
            propertyName: "MetaDictionary",
            pid: 0x0001,
            typeID: metaDictionaryType,
            optional: false,
            unique: false,
            object: nil,
            metaDictionary: self
        )
        let rootClass = AAFClassDefinition(
            auid: rootAUID,
            className: "Root",
            parentID: nil,
            concrete: true,
            propertyDefinitions: [metaDictionaryProperty, headerProperty],
            object: nil,
            metaDictionary: self
        )
        registerClassDefinition(rootClass)
    }
}

public final class AAFClassDefinition {
    public let auid: AUID
    public let className: String
    public let parentID: AUID?
    public let concrete: Bool
    public let object: AAFObject?
    public unowned let metaDictionary: AAFMetaDictionary
    public private(set) var propertyDefinitions: [AAFPropertyDefinition]
    public private(set) var propertyDefinitionsByPID: [UInt16: AAFPropertyDefinition]

    public convenience init?(object: AAFObject, metaDictionary: AAFMetaDictionary) throws {
        guard let auid = try object.auidProperty(AAFMetaDictionary.pidAUID),
              let name = object.stringProperty(AAFMetaDictionary.pidName) else {
            return nil
        }
        let builtinModel = AAFBuiltinModel.classDefinitionsByAUID[auid] ?? AAFBuiltinModel.classDefinitionsByName[name]
        let parentID = (object.get(AAFMetaDictionary.pidParent) as? AAFWeakReferenceProperty)?.referenceAUID ?? builtinModel?.parentID
        let concrete = object.boolProperty(AAFMetaDictionary.pidConcrete) ?? builtinModel?.concrete ?? false

        var filePropertyDefinitions: [AAFPropertyDefinition] = []
        if let propertySet = object.get(AAFMetaDictionary.pidProperties) as? AAFStrongReferenceSetProperty {
            for key in propertySet.referenceOrder {
                if let propertyObject = try propertySet.object(for: key),
                   let propertyDefinition = try AAFPropertyDefinition(object: propertyObject, metaDictionary: metaDictionary) {
                    filePropertyDefinitions.append(propertyDefinition)
                }
            }
        }

        let builtinPropertyDefinitions = builtinModel?.properties.map {
            AAFPropertyDefinition(builtin: $0, metaDictionary: metaDictionary)
        } ?? []

        self.init(
            auid: auid,
            className: name,
            parentID: parentID,
            concrete: concrete,
            propertyDefinitions: Self.mergeProperties(builtinPropertyDefinitions, overridingWith: filePropertyDefinitions),
            object: object,
            metaDictionary: metaDictionary
        )
    }

    convenience init(builtin: AAFBuiltinClassDefinition, metaDictionary: AAFMetaDictionary) {
        let propertyDefinitions = builtin.properties.map {
            AAFPropertyDefinition(builtin: $0, metaDictionary: metaDictionary)
        }
        self.init(
            auid: builtin.auid,
            className: builtin.name,
            parentID: builtin.parentID,
            concrete: builtin.concrete,
            propertyDefinitions: propertyDefinitions,
            object: nil,
            metaDictionary: metaDictionary
        )
    }

    public init(
        auid: AUID,
        className: String,
        parentID: AUID?,
        concrete: Bool,
        propertyDefinitions: [AAFPropertyDefinition],
        object: AAFObject?,
        metaDictionary: AAFMetaDictionary
    ) {
        self.auid = auid
        self.className = className
        self.parentID = parentID
        self.concrete = concrete
        self.object = object
        self.metaDictionary = metaDictionary
        self.propertyDefinitions = propertyDefinitions
        self.propertyDefinitionsByPID = Dictionary(uniqueKeysWithValues: propertyDefinitions.map { ($0.pid, $0) })
    }

    public var parent: AAFClassDefinition? {
        guard parentID != auid else {
            return nil
        }
        return metaDictionary.lookupClassDefinition(parentID)
    }

    public var uniqueKeyPID: UInt16? {
        let parameterClass = try! AUID("0d010101-0101-3c00-060e-2b3402060101")
        if isInstance(of: parameterClass) {
            return 0x4c01
        }
        return allPropertyDefinitions().first(where: \.unique)?.pid
    }

    public var uniqueKeySize: UInt8 {
        let mobClass = try! AUID("0d010101-0101-3400-060e-2b3402060101")
        let essenceDataClass = try! AUID("0d010101-0101-2300-060e-2b3402060101")
        if isInstance(of: mobClass) || isInstance(of: essenceDataClass) {
            return 32
        }
        return 16
    }

    public func isInstance(of other: AAFClassDefinition) -> Bool {
        isInstance(of: other.auid)
    }

    public func isInstance(of otherAUID: AUID) -> Bool {
        if auid == otherAUID {
            return true
        }
        var next = parent
        while let current = next {
            if current.auid == otherAUID {
                return true
            }
            next = current.parent
        }
        return false
    }

    public func relatives() -> [AAFClassDefinition] {
        var result = [self]
        var next = parent
        while let current = next {
            result.append(current)
            next = current.parent
        }
        return result
    }

    public func allPropertyDefinitions() -> [AAFPropertyDefinition] {
        relatives().flatMap(\.propertyDefinitions)
    }

    public func propertyDefinition(pid: UInt16) -> AAFPropertyDefinition? {
        for classDefinition in relatives() {
            if let propertyDefinition = classDefinition.propertyDefinitionsByPID[pid] {
                return propertyDefinition
            }
        }
        return nil
    }

    private static func mergeProperties(
        _ builtinProperties: [AAFPropertyDefinition],
        overridingWith fileProperties: [AAFPropertyDefinition]
    ) -> [AAFPropertyDefinition] {
        var byPID = Dictionary(uniqueKeysWithValues: builtinProperties.map { ($0.pid, $0) })
        var orderedPIDs = builtinProperties.map(\.pid)
        for property in fileProperties {
            if byPID[property.pid] == nil {
                orderedPIDs.append(property.pid)
            }
            byPID[property.pid] = property
        }
        return orderedPIDs.compactMap { byPID[$0] }
    }
}

public final class AAFPropertyDefinition {
    public let auid: AUID
    public let propertyName: String
    public let pid: UInt16
    public let typeID: AUID
    public let optional: Bool
    public let unique: Bool
    public let object: AAFObject?
    public unowned let metaDictionary: AAFMetaDictionary

    public convenience init?(object: AAFObject, metaDictionary: AAFMetaDictionary) throws {
        guard let auid = try object.auidProperty(AAFMetaDictionary.pidAUID),
              let name = object.stringProperty(AAFMetaDictionary.pidName),
              let pid = try object.uint16Property(AAFMetaDictionary.pidPID),
              let typeID = try object.auidProperty(AAFMetaDictionary.pidType) else {
            return nil
        }
        self.init(
            auid: auid,
            propertyName: name,
            pid: pid,
            typeID: typeID,
            optional: object.boolProperty(AAFMetaDictionary.pidOptional) ?? false,
            unique: object.boolProperty(AAFMetaDictionary.pidUnique) ?? false,
            object: object,
            metaDictionary: metaDictionary
        )
    }

    public init(
        auid: AUID,
        propertyName: String,
        pid: UInt16,
        typeID: AUID,
        optional: Bool,
        unique: Bool,
        object: AAFObject?,
        metaDictionary: AAFMetaDictionary
    ) {
        self.auid = auid
        self.propertyName = propertyName
        self.pid = pid
        self.typeID = typeID
        self.optional = optional
        self.unique = unique
        self.object = object
        self.metaDictionary = metaDictionary
    }

    convenience init(builtin: AAFBuiltinPropertyDefinition, metaDictionary: AAFMetaDictionary) {
        self.init(
            auid: builtin.auid,
            propertyName: builtin.name,
            pid: builtin.pid,
            typeID: builtin.typeID,
            optional: builtin.optional,
            unique: builtin.unique,
            object: nil,
            metaDictionary: metaDictionary
        )
    }

    public var typeDefinition: AAFTypeDefinition? {
        metaDictionary.lookupTypeDefinition(typeID)
    }

    public var storeFormat: UInt16? {
        typeDefinition?.storeFormat
    }
}

public final class AAFTypeDefinition {
    public let auid: AUID
    public let typeName: String
    public let classID: AUID?
    public let kind: AAFTypeKind
    public let object: AAFObject?
    public unowned let metaDictionary: AAFMetaDictionary
    let builtin: AAFBuiltinTypeDefinition?

    public init?(object: AAFObject, metaDictionary: AAFMetaDictionary) throws {
        guard let auid = try object.auidProperty(AAFMetaDictionary.pidAUID),
              let typeName = object.stringProperty(AAFMetaDictionary.pidName) else {
            return nil
        }
        let builtin = AAFBuiltinModel.typeDefinitionsByAUID[auid] ?? AAFBuiltinModel.typeDefinitionsByName[typeName]
        self.auid = auid
        self.typeName = typeName
        self.classID = object.classID ?? builtin?.classID
        self.kind = builtin?.kind ?? Self.kind(for: object.classID)
        self.object = object
        self.metaDictionary = metaDictionary
        self.builtin = builtin
    }

    init(builtin: AAFBuiltinTypeDefinition, metaDictionary: AAFMetaDictionary) {
        self.auid = builtin.auid
        self.typeName = builtin.name
        self.classID = builtin.classID
        self.kind = builtin.kind
        self.object = nil
        self.metaDictionary = metaDictionary
        self.builtin = builtin
    }

    public var storeFormat: UInt16 {
        switch kind {
        case .strongReference:
            return AAFPropertyFormats.sfStrongObjectReference
        case .weakReference:
            return AAFPropertyFormats.sfWeakObjectReference
        case .variableArray:
            let elementFormat = elementTypeDefinition?.storeFormat
            if elementFormat == AAFPropertyFormats.sfWeakObjectReference {
                return AAFPropertyFormats.sfWeakObjectReferenceVector
            }
            if elementFormat == AAFPropertyFormats.sfStrongObjectReference {
                return AAFPropertyFormats.sfStrongObjectReferenceVector
            }
            return AAFPropertyFormats.sfData
        case .set:
            let elementFormat = elementTypeDefinition?.storeFormat
            if elementFormat == AAFPropertyFormats.sfWeakObjectReference {
                return AAFPropertyFormats.sfWeakObjectReferenceSet
            }
            if elementFormat == AAFPropertyFormats.sfStrongObjectReference {
                return AAFPropertyFormats.sfStrongObjectReferenceSet
            }
            return AAFPropertyFormats.sfData
        case .stream:
            return AAFPropertyFormats.sfDataStream
        default:
            return AAFPropertyFormats.sfData
        }
    }

    public var elementTypeID: AUID? {
        let objectTypeID: AUID?
        switch kind {
        case .enumeration:
            objectTypeID = weakTypeReference(pid: 0x0014)
        case .fixedArray:
            objectTypeID = weakTypeReference(pid: 0x0017)
        case .variableArray:
            objectTypeID = weakTypeReference(pid: 0x0019)
        case .set:
            objectTypeID = weakTypeReference(pid: 0x001a)
        case .string:
            objectTypeID = weakTypeReference(pid: 0x001b)
        case .rename:
            objectTypeID = weakTypeReference(pid: 0x001e)
        default:
            objectTypeID = nil
        }
        return objectTypeID ?? builtin?.elementTypeID
    }

    public var elementTypeDefinition: AAFTypeDefinition? {
        metaDictionary.lookupTypeDefinition(elementTypeID)
    }

    public var referencedClassID: AUID? {
        let objectClassID: AUID?
        switch kind {
        case .strongReference:
            objectClassID = (object?.get(0x0011) as? AAFWeakReferenceProperty)?.referenceAUID
        case .weakReference:
            objectClassID = (object?.get(0x0012) as? AAFWeakReferenceProperty)?.referenceAUID
        default:
            objectClassID = nil
        }
        return objectClassID ?? builtin?.referencedClassID
    }

    public var referencedClassDefinition: AAFClassDefinition? {
        metaDictionary.lookupClassDefinition(referencedClassID)
    }

    public var weakReferenceTargetSetPath: [AUID] {
        guard kind == .weakReference else {
            return []
        }
        if let data = object?.get(0x0013)?.data,
           let values = try? Self.auidArray(from: data),
           !values.isEmpty {
            return values
        }
        return builtin?.weakReferenceTargetSetPath ?? []
    }

    public var weakReferencePIDPath: [UInt16] {
        guard kind == .weakReference else {
            return []
        }
        guard var classDefinition = metaDictionary.lookupClassDefinition(named: "Root") else {
            return []
        }

        var result: [UInt16] = []
        for propertyID in weakReferenceTargetSetPath {
            guard let propertyDefinition = classDefinition.propertyDefinitions.first(where: { $0.auid == propertyID }) else {
                return []
            }
            result.append(propertyDefinition.pid)

            if let nextClass = propertyDefinition.typeDefinition?.referencedClassDefinition {
                classDefinition = nextClass
            } else if let nextClass = propertyDefinition.typeDefinition?.elementTypeDefinition?.referencedClassDefinition {
                classDefinition = nextClass
            }
        }
        return result
    }

    public var byteSize: Int? {
        switch kind {
        case .int:
            return object?.get(0x000f)?.data?.first.map(Int.init) ?? builtin?.intSize
        case .enumeration:
            return elementTypeDefinition?.byteSize
        case .extendibleEnumeration:
            return 16
        case .record:
            if auid == Self.mobIDAUID {
                return 32
            }
            if auid == Self.auidAUID {
                return 16
            }
            let sizes = fieldDefinitions.compactMap { $0.type.byteSize }
            guard sizes.count == fieldDefinitions.count else {
                return nil
            }
            return sizes.reduce(0, +)
        case .fixedArray:
            guard let elementSize = elementTypeDefinition?.byteSize,
                  let count = fixedElementCount else {
                return nil
            }
            return elementSize * count
        case .rename:
            return elementTypeDefinition?.byteSize
        case .genericCharacter:
            return builtin?.genericCharacterSize
        default:
            return nil
        }
    }

    public func decode(_ data: Data) throws -> Any {
        switch kind {
        case .int:
            return try decodeInteger(data)
        case .enumeration:
            return try decodeEnumeration(data)
        case .fixedArray:
            return try decodeFixedArray(data)
        case .variableArray:
            return try decodeVariableArray(data)
        case .set:
            return try decodeSet(data)
        case .string:
            return BinaryPrimitives.decodeUTF16LE(data)
        case .record:
            return try decodeRecord(data)
        case .rename:
            if let elementTypeDefinition {
                return try elementTypeDefinition.decode(data)
            }
            return data
        case .extendibleEnumeration:
            return try decodeExtendibleEnumeration(data)
        case .indirect, .opaque:
            return try decodeIndirect(data)
        default:
            return data
        }
    }

    public func encode(_ value: Any, dataType: AAFTypeDefinition? = nil) throws -> Data {
        switch kind {
        case .int:
            return try encodeInteger(value)
        case .enumeration:
            return try encodeEnumeration(value)
        case .fixedArray:
            return try encodeFixedArray(value)
        case .variableArray:
            return try encodeVariableArray(value)
        case .set:
            return try encodeSet(value)
        case .string:
            guard let string = value as? String else {
                throw AAFError.property("expected string for typedef \(typeName)")
            }
            return BinaryPrimitives.encodeUTF16LE(string)
        case .record:
            return try encodeRecord(value)
        case .rename:
            guard let elementTypeDefinition else {
                throw AAFError.property("rename typedef \(typeName) has no renamed typedef")
            }
            return try elementTypeDefinition.encode(value)
        case .extendibleEnumeration:
            return try encodeExtendibleEnumeration(value)
        case .indirect, .opaque:
            return try encodeIndirect(value, dataType: dataType)
        default:
            if let data = value as? Data {
                return data
            }
            throw AAFError.property("typedef \(typeName) cannot encode \(type(of: value))")
        }
    }

    public var fieldDefinitions: [(name: String, type: AAFTypeDefinition)] {
        guard kind == .record else {
            return []
        }
        if let namesData = object?.get(0x001d)?.data,
           let memberTypes = object?.get(0x001c) as? AAFWeakReferenceArrayProperty {
            let names = Self.utf16Array(from: namesData)
            let types = memberTypes.references.compactMap { metaDictionary.lookupTypeDefinition($0.auid) }
            let fields = Array(zip(names, types))
            if !fields.isEmpty {
                return fields
            }
        }
        return builtin?.recordFields.compactMap { field in
            guard let type = metaDictionary.lookupTypeDefinition(field.typeID) else {
                return nil
            }
            return (field.name, type)
        } ?? []
    }

    public var enumElements: [Int64: String] {
        guard kind == .enumeration else {
            return [:]
        }
        if let namesData = object?.get(0x0015)?.data,
           let valuesData = object?.get(0x0016)?.data {
            let names = Self.utf16Array(from: namesData)
            let values = Self.int64Array(from: valuesData)
            let elements = Dictionary(uniqueKeysWithValues: zip(values, names))
            if !elements.isEmpty {
                return elements
            }
        }
        return builtin?.enumElements ?? [:]
    }

    public var extendibleEnumElements: [AUID: String] {
        guard kind == .extendibleEnumeration else {
            return [:]
        }
        if let namesData = object?.get(0x001f)?.data,
           let valuesData = object?.get(0x0020)?.data {
            let names = Self.utf16Array(from: namesData)
            let values = (try? Self.auidArray(from: valuesData)) ?? []
            let elements = Dictionary(uniqueKeysWithValues: zip(values, names))
            if !elements.isEmpty {
                return elements
            }
        }
        return builtin?.extendibleEnumElements ?? [:]
    }

    private func weakTypeReference(pid: UInt16) -> AUID? {
        (object?.get(pid) as? AAFWeakReferenceProperty)?.referenceAUID
    }

    private var fixedElementCount: Int? {
        if let object, let count = try? object.uint32Property(0x0018) {
            return Int(count)
        }
        return builtin?.fixedCount
    }

    private func decodeInteger(_ data: Data) throws -> Any {
        guard let size = byteSize, data.count == size else {
            throw AAFError.property("integer data size does not match typedef \(typeName)")
        }
        let signed = object?.boolProperty(0x0010) ?? builtin?.signed ?? false
        var reader = EndianDataReader(data: data)
        switch (size, signed) {
        case (1, false):
            return try reader.readUInt8()
        case (1, true):
            return Int8(bitPattern: try reader.readUInt8())
        case (2, false):
            return try reader.readUInt16LE()
        case (2, true):
            return Int16(bitPattern: try reader.readUInt16LE())
        case (4, false):
            return try reader.readUInt32LE()
        case (4, true):
            return Int32(bitPattern: try reader.readUInt32LE())
        case (8, false):
            return try reader.readUInt64LE()
        case (8, true):
            return Int64(bitPattern: try reader.readUInt64LE())
        default:
            throw AAFError.property("unknown integer size: \(size)")
        }
    }

    private func decodeEnumeration(_ data: Data) throws -> Any {
        if auid == Self.booleanAUID {
            return data == Data([1])
        }
        guard let elementTypeDefinition else {
            return data
        }
        let decoded = try elementTypeDefinition.decode(data)
        let key: Int64
        switch decoded {
        case let value as UInt8:
            key = Int64(value)
        case let value as Int8:
            key = Int64(value)
        case let value as UInt16:
            key = Int64(value)
        case let value as Int16:
            key = Int64(value)
        case let value as UInt32:
            key = Int64(value)
        case let value as Int32:
            key = Int64(value)
        case let value as UInt64:
            key = Int64(value)
        case let value as Int64:
            key = value
        default:
            return decoded
        }
        return enumElements[key] ?? key
    }

    private func decodeFixedArray(_ data: Data) throws -> Any {
        guard let elementTypeDefinition, let elementSize = elementTypeDefinition.byteSize else {
            return data
        }
        let count = fixedElementCount ?? 0
        var result: [Any] = []
        result.reserveCapacity(count)
        var offset = 0
        for _ in 0..<count {
            let end = offset + elementSize
            guard end <= data.count else {
                throw AAFError.endOfData(expected: elementSize, actual: max(0, data.count - offset))
            }
            result.append(try elementTypeDefinition.decode(data.subdata(in: offset..<end)))
            offset = end
        }
        return result
    }

    private func decodeVariableArray(_ data: Data) throws -> Any {
        guard let elementTypeDefinition else {
            return data
        }
        if elementTypeDefinition.auid == Self.characterAUID {
            return Self.utf16Array(from: data)
        }
        guard let elementSize = elementTypeDefinition.byteSize, elementSize > 0 else {
            return data
        }
        var result: [Any] = []
        var offset = 0
        while offset < data.count {
            let end = offset + elementSize
            guard end <= data.count else {
                throw AAFError.endOfData(expected: elementSize, actual: max(0, data.count - offset))
            }
            result.append(try elementTypeDefinition.decode(data.subdata(in: offset..<end)))
            offset = end
        }
        return result
    }

    private func decodeSet(_ data: Data) throws -> Any {
        guard let elementTypeDefinition, let elementSize = elementTypeDefinition.byteSize, elementSize > 0 else {
            return data
        }
        var result: [AnyHashable] = []
        var offset = 0
        while offset < data.count {
            let end = offset + elementSize
            guard end <= data.count else {
                throw AAFError.endOfData(expected: elementSize, actual: max(0, data.count - offset))
            }
            let value = try elementTypeDefinition.decode(data.subdata(in: offset..<end))
            if let hashable = value as? AnyHashable {
                result.append(hashable)
            }
            offset = end
        }
        return Set(result)
    }

    private func decodeRecord(_ data: Data) throws -> Any {
        if auid == Self.mobIDAUID {
            return try MobID(bytesLE: data)
        }
        if auid == Self.auidAUID {
            return try AUID(bytesLE: data)
        }

        var result: [String: Any] = [:]
        var offset = 0
        for field in fieldDefinitions {
            guard let fieldSize = field.type.byteSize else {
                return data
            }
            let end = offset + fieldSize
            guard end <= data.count else {
                throw AAFError.endOfData(expected: fieldSize, actual: max(0, data.count - offset))
            }
            result[field.name] = try field.type.decode(data.subdata(in: offset..<end))
            offset = end
        }

        if auid == Self.rationalAUID,
           let numerator = result["Numerator"] as? Int32,
           let denominator = result["Denominator"] as? Int32 {
            return AAFRational(Int64(numerator), Int64(denominator))
        }

        if auid == Self.dateStructAUID,
           let year = Self.intValue(result["year"]),
           let month = Self.intValue(result["month"]),
           let day = Self.intValue(result["day"]) {
            return DateComponents(calendar: Self.gregorianCalendar, year: year, month: month, day: day)
        }

        if auid == Self.timeStructAUID,
           let hour = Self.intValue(result["hour"]),
           let minute = Self.intValue(result["minute"]),
           let second = Self.intValue(result["second"]),
           let fraction = Self.intValue(result["fraction"]) {
            return DateComponents(
                calendar: Self.gregorianCalendar,
                hour: hour,
                minute: minute,
                second: second,
                nanosecond: fraction * 1_000
            )
        }

        if auid == Self.timeStampAUID,
           let date = result["date"] as? DateComponents,
           let time = result["time"] as? DateComponents {
            var components = DateComponents()
            components.calendar = Self.gregorianCalendar
            components.timeZone = Self.gregorianCalendar.timeZone
            components.year = date.year
            components.month = date.month
            components.day = date.day
            components.hour = time.hour
            components.minute = time.minute
            components.second = time.second
            components.nanosecond = time.nanosecond
            if let value = Self.gregorianCalendar.date(from: components) {
                return value
            }
        }

        return result
    }

    private func decodeExtendibleEnumeration(_ data: Data) throws -> Any {
        let value = try AUID(bytesLE: data)
        return extendibleEnumElements[value] ?? value
    }

    private func decodeIndirect(_ data: Data) throws -> Any {
        var reader = EndianDataReader(data: data)
        let byteOrder = try reader.readUInt8()
        guard byteOrder == 0x4c else {
            throw AAFError.property("big-endian indirect values are not supported")
        }
        let typeID = try AUID(bytesLE: try reader.readData(count: 16))
        guard let typeDefinition = metaDictionary.lookupTypeDefinition(typeID) else {
            return data
        }
        return try typeDefinition.decode(try reader.readData(count: reader.remainingCount))
    }

    private func encodeInteger(_ value: Any) throws -> Data {
        guard let size = byteSize else {
            throw AAFError.property("integer typedef \(typeName) has no byte size")
        }
        let signed = object?.boolProperty(0x0010) ?? builtin?.signed ?? false
        var writer = EndianDataWriter()
        if signed {
            guard let integer = Self.int64Value(value) else {
                throw AAFError.property("expected signed integer for typedef \(typeName)")
            }
            switch size {
            case 1:
                guard let exact = Int8(exactly: integer) else { throw AAFError.property("integer out of range for \(typeName)") }
                writer.writeUInt8(UInt8(bitPattern: exact))
            case 2:
                guard let exact = Int16(exactly: integer) else { throw AAFError.property("integer out of range for \(typeName)") }
                writer.writeUInt16LE(UInt16(bitPattern: exact))
            case 4:
                guard let exact = Int32(exactly: integer) else { throw AAFError.property("integer out of range for \(typeName)") }
                writer.writeUInt32LE(UInt32(bitPattern: exact))
            case 8:
                writer.writeUInt64LE(UInt64(bitPattern: integer))
            default:
                throw AAFError.property("unknown integer size: \(size)")
            }
        } else {
            guard let integer = Self.uint64Value(value) else {
                throw AAFError.property("expected unsigned integer for typedef \(typeName)")
            }
            switch size {
            case 1:
                guard let exact = UInt8(exactly: integer) else { throw AAFError.property("integer out of range for \(typeName)") }
                writer.writeUInt8(exact)
            case 2:
                guard let exact = UInt16(exactly: integer) else { throw AAFError.property("integer out of range for \(typeName)") }
                writer.writeUInt16LE(exact)
            case 4:
                guard let exact = UInt32(exactly: integer) else { throw AAFError.property("integer out of range for \(typeName)") }
                writer.writeUInt32LE(exact)
            case 8:
                writer.writeUInt64LE(integer)
            default:
                throw AAFError.property("unknown integer size: \(size)")
            }
        }
        return writer.data
    }

    private func encodeEnumeration(_ value: Any) throws -> Data {
        if auid == Self.booleanAUID {
            guard let bool = value as? Bool else {
                throw AAFError.property("expected bool for Boolean typedef")
            }
            return Data([bool ? 1 : 0])
        }
        guard let elementTypeDefinition else {
            throw AAFError.property("enum typedef \(typeName) has no element typedef")
        }
        if let string = value as? String {
            for (index, name) in enumElements where name == string {
                return try elementTypeDefinition.encode(index)
            }
        }
        if let index = Self.int64Value(value), enumElements[index] != nil {
            return try elementTypeDefinition.encode(index)
        }
        throw AAFError.property("invalid enum value for \(typeName): \(value)")
    }

    private func encodeFixedArray(_ value: Any) throws -> Data {
        guard let elementTypeDefinition, let elementSize = elementTypeDefinition.byteSize, let count = fixedElementCount else {
            throw AAFError.property("fixed array typedef \(typeName) is incomplete")
        }
        let values = try Self.sequenceValues(value)
        guard values.count <= count else {
            throw AAFError.property("too many elements for fixed array: expected \(count) elements")
        }
        var result = Data()
        for item in values {
            result.append(try elementTypeDefinition.encode(item))
        }
        let missing = count - values.count
        if missing > 0 {
            result.append(Data(repeating: 0, count: missing * elementSize))
        }
        return result
    }

    private func encodeVariableArray(_ value: Any) throws -> Data {
        guard let elementTypeDefinition else {
            throw AAFError.property("variable array typedef \(typeName) has no element typedef")
        }
        if elementTypeDefinition.auid == Self.characterAUID {
            guard let strings = value as? [String] else {
                throw AAFError.property("expected string array for typedef \(typeName)")
            }
            return BinaryPrimitives.encodeUTF16Array(strings)
        }
        let values = try Self.sequenceValues(value)
        var result = Data()
        for item in values {
            result.append(try elementTypeDefinition.encode(item))
        }
        return result
    }

    private func encodeSet(_ value: Any) throws -> Data {
        guard let elementTypeDefinition else {
            throw AAFError.property("set typedef \(typeName) has no element typedef")
        }
        let values = try Self.sequenceValues(value)
        var seen = Set<AnyHashable>()
        var result = Data()
        for item in values {
            if let hashable = item as? AnyHashable, seen.contains(hashable) {
                continue
            }
            if let hashable = item as? AnyHashable {
                seen.insert(hashable)
            }
            result.append(try elementTypeDefinition.encode(item))
        }
        return result
    }

    private func encodeRecord(_ value: Any) throws -> Data {
        if auid == Self.mobIDAUID {
            guard let mobID = value as? MobID else {
                throw AAFError.property("expected MobID for \(typeName)")
            }
            return Data(mobID.bytesLE)
        }
        if auid == Self.auidAUID {
            return Data(try Self.auidValue(value).bytesLE)
        }
        if auid == Self.rationalAUID {
            let rational = try Self.rationalValue(value)
            return try encodeRecordDictionary([
                "Numerator": Int32(rational.numerator),
                "Denominator": Int32(rational.denominator)
            ])
        }
        if auid == Self.dateStructAUID, !(value is [String: Any]) {
            return try encodeRecordDictionary(Self.dateDictionary(value))
        }
        if auid == Self.timeStructAUID, !(value is [String: Any]) {
            return try encodeRecordDictionary(Self.timeDictionary(value))
        }
        if auid == Self.timeStampAUID, !(value is [String: Any]) {
            let dictionary = try Self.timestampDictionary(value)
            return try encodeRecordDictionary(dictionary)
        }
        guard let dictionary = value as? [String: Any] else {
            throw AAFError.property("expected dictionary for record typedef \(typeName)")
        }
        return try encodeRecordDictionary(dictionary)
    }

    private func encodeRecordDictionary(_ dictionary: [String: Any]) throws -> Data {
        var result = Data()
        for field in fieldDefinitions {
            guard let value = dictionary[field.name] else {
                throw AAFError.property("missing record field \(field.name) for \(typeName)")
            }
            result.append(try field.type.encode(value))
        }
        return result
    }

    private func encodeExtendibleEnumeration(_ value: Any) throws -> Data {
        if let auid = try? Self.auidValue(value), extendibleEnumElements[auid] != nil {
            return Data(auid.bytesLE)
        }
        if let string = value as? String {
            for (auid, name) in extendibleEnumElements where name.lowercased() == string.lowercased() {
                return Data(auid.bytesLE)
            }
        }
        throw AAFError.property("invalid ext enum value for \(typeName): \(value)")
    }

    private func encodeIndirect(_ value: Any, dataType: AAFTypeDefinition?) throws -> Data {
        let resolvedType: AAFTypeDefinition
        if let dataType {
            resolvedType = dataType
        } else if value is String, let stringType = metaDictionary.lookupTypeDefinition(named: "aafString") {
            resolvedType = stringType
        } else if value is AAFRational, let rationalType = metaDictionary.lookupTypeDefinition(Self.rationalAUID) {
            resolvedType = rationalType
        } else if Self.int64Value(value) != nil, let intType = metaDictionary.lookupTypeDefinition(named: "aafInt32") {
            resolvedType = intType
        } else {
            throw AAFError.property("indirect typedef cannot infer data type for \(type(of: value))")
        }
        var result = Data([0x4c])
        result.append(contentsOf: resolvedType.auid.bytesLE)
        result.append(try resolvedType.encode(value))
        return result
    }

    private static func int64Value(_ value: Any) -> Int64? {
        switch value {
        case let value as Int:
            return Int64(value)
        case let value as Int8:
            return Int64(value)
        case let value as Int16:
            return Int64(value)
        case let value as Int32:
            return Int64(value)
        case let value as Int64:
            return value
        case let value as UInt8:
            return Int64(value)
        case let value as UInt16:
            return Int64(value)
        case let value as UInt32:
            return Int64(value)
        case let value as UInt64:
            return Int64(exactly: value)
        default:
            return nil
        }
    }

    private static func uint64Value(_ value: Any) -> UInt64? {
        switch value {
        case let value as UInt:
            return UInt64(value)
        case let value as UInt8:
            return UInt64(value)
        case let value as UInt16:
            return UInt64(value)
        case let value as UInt32:
            return UInt64(value)
        case let value as UInt64:
            return value
        case let value as Int:
            return value >= 0 ? UInt64(value) : nil
        case let value as Int8:
            return value >= 0 ? UInt64(value) : nil
        case let value as Int16:
            return value >= 0 ? UInt64(value) : nil
        case let value as Int32:
            return value >= 0 ? UInt64(value) : nil
        case let value as Int64:
            return value >= 0 ? UInt64(value) : nil
        default:
            return nil
        }
    }

    private static func intValue(_ value: Any?) -> Int? {
        switch value {
        case let value as UInt8:
            return Int(value)
        case let value as Int8:
            return Int(value)
        case let value as UInt16:
            return Int(value)
        case let value as Int16:
            return Int(value)
        case let value as UInt32:
            return Int(value)
        case let value as Int32:
            return Int(value)
        case let value as UInt64:
            return Int(exactly: value)
        case let value as Int64:
            return Int(exactly: value)
        case let value as UInt:
            return Int(exactly: value)
        case let value as Int:
            return value
        default:
            return nil
        }
    }

    private static func sequenceValues(_ value: Any) throws -> [Any] {
        switch value {
        case let value as Data:
            return value.map { $0 }
        case let value as [Any]:
            return value
        case let value as [UInt8]:
            return value.map { $0 }
        case let value as [UInt16]:
            return value.map { $0 }
        case let value as [UInt32]:
            return value.map { $0 }
        case let value as [UInt64]:
            return value.map { $0 }
        case let value as [Int8]:
            return value.map { $0 }
        case let value as [Int16]:
            return value.map { $0 }
        case let value as [Int32]:
            return value.map { $0 }
        case let value as [Int64]:
            return value.map { $0 }
        case let value as [Int]:
            return value.map { $0 }
        case let value as [String]:
            return value.map { $0 }
        case let value as [AUID]:
            return value.map { $0 }
        case let value as [MobID]:
            return value.map { $0 }
        case let value as [AAFRational]:
            return value.map { $0 }
        case let value as Set<AnyHashable>:
            return value.map { $0.base }
        case let value as Set<AUID>:
            return value.map { $0 }
        case let value as Set<UInt32>:
            return value.map { $0 }
        case let value as Set<String>:
            return value.map { $0 }
        default:
            throw AAFError.property("expected sequence for array/set typedef")
        }
    }

    private static func auidValue(_ value: Any) throws -> AUID {
        if let auid = value as? AUID {
            return auid
        }
        if let uuid = value as? UUID {
            return AUID(uuid: uuid)
        }
        if let string = value as? String {
            return try AUID(string)
        }
        if let data = value as? Data {
            return try AUID(bytesLE: data)
        }
        throw AAFError.property("expected AUID-compatible value")
    }

    private static func rationalValue(_ value: Any) throws -> AAFRational {
        if let rational = value as? AAFRational {
            return rational
        }
        if let string = value as? String {
            return try AAFRational(string)
        }
        if let double = value as? Double {
            return AAFRational(double)
        }
        if let float = value as? Float {
            return AAFRational(Double(float))
        }
        if let integer = int64Value(value) {
            return AAFRational(integer, 1)
        }
        if let pair = value as? (Int64, Int64) {
            return AAFRational(pair.0, pair.1)
        }
        if let pair = value as? [Int64], pair.count == 2 {
            return AAFRational(pair[0], pair[1])
        }
        throw AAFError.property("expected AAFRational-compatible value")
    }

    private static func dateDictionary(_ value: Any) throws -> [String: Any] {
        let components: DateComponents
        if let date = value as? Date {
            components = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        } else if let value = value as? DateComponents {
            components = value
        } else {
            throw AAFError.property("expected Date or DateComponents")
        }
        guard let year = components.year, let month = components.month, let day = components.day else {
            throw AAFError.property("date components require year, month, and day")
        }
        return ["year": Int16(year), "month": UInt8(month), "day": UInt8(day)]
    }

    private static func timeDictionary(_ value: Any) throws -> [String: Any] {
        let components: DateComponents
        if let date = value as? Date {
            components = Calendar(identifier: .gregorian).dateComponents([.hour, .minute, .second, .nanosecond], from: date)
        } else if let value = value as? DateComponents {
            components = value
        } else {
            throw AAFError.property("expected Date or DateComponents")
        }
        guard let hour = components.hour, let minute = components.minute, let second = components.second else {
            throw AAFError.property("time components require hour, minute, and second")
        }
        return [
            "hour": UInt8(hour),
            "minute": UInt8(minute),
            "second": UInt8(second),
            "fraction": UInt8((components.nanosecond ?? 0) / 10_000_000)
        ]
    }

    private static func timestampDictionary(_ value: Any) throws -> [String: Any] {
        if let date = value as? Date {
            return [
                "date": try dateDictionary(date),
                "time": try timeDictionary(date)
            ]
        }
        if let components = value as? DateComponents {
            return [
                "date": try dateDictionary(components),
                "time": try timeDictionary(components)
            ]
        }
        throw AAFError.property("expected Date or DateComponents")
    }

    private static var booleanAUID: AUID {
        try! AUID("01040100-0000-0000-060e-2b3401040101")
    }

    private static var characterAUID: AUID {
        try! AUID("01100100-0000-0000-060e-2b3401040101")
    }

    private static var mobIDAUID: AUID {
        try! AUID("01030200-0000-0000-060e-2b3401040101")
    }

    private static var auidAUID: AUID {
        try! AUID("01030100-0000-0000-060e-2b3401040101")
    }

    private static var rationalAUID: AUID {
        try! AUID("03010100-0000-0000-060e-2b3401040101")
    }

    private static var dateStructAUID: AUID {
        try! AUID("03010500-0000-0000-060e-2b3401040101")
    }

    private static var timeStructAUID: AUID {
        try! AUID("03010600-0000-0000-060e-2b3401040101")
    }

    private static var timeStampAUID: AUID {
        try! AUID("03010700-0000-0000-060e-2b3401040101")
    }

    private static var gregorianCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private static func utf16Array(from data: Data) -> [String] {
        var result: [String] = []
        var start = 0
        var index = 0
        while index + 1 < data.count {
            if data[index] == 0, data[index + 1] == 0 {
                result.append(BinaryPrimitives.decodeUTF16LE(data.subdata(in: start..<index)))
                start = index + 2
            }
            index += 2
        }
        return result
    }

    private static func int64Array(from data: Data) -> [Int64] {
        var reader = EndianDataReader(data: data)
        var values: [Int64] = []
        while reader.remainingCount >= 8 {
            if let value = try? reader.readInt64LE() {
                values.append(value)
            }
        }
        return values
    }

    private static func auidArray(from data: Data) throws -> [AUID] {
        var reader = EndianDataReader(data: data)
        var values: [AUID] = []
        while reader.remainingCount > 0 {
            values.append(try AUID(bytesLE: try reader.readData(count: 16)))
        }
        return values
    }

    private static func kind(for classID: AUID?) -> AAFTypeKind {
        guard let classID else {
            return .base
        }
        switch classID.description.lowercased() {
        case "0d010101-0204-0000-060e-2b3402060101":
            return .int
        case "0d010101-0205-0000-060e-2b3402060101":
            return .strongReference
        case "0d010101-0206-0000-060e-2b3402060101":
            return .weakReference
        case "0d010101-0207-0000-060e-2b3402060101":
            return .enumeration
        case "0d010101-0208-0000-060e-2b3402060101":
            return .fixedArray
        case "0d010101-0209-0000-060e-2b3402060101":
            return .variableArray
        case "0d010101-020a-0000-060e-2b3402060101":
            return .set
        case "0d010101-020b-0000-060e-2b3402060101":
            return .string
        case "0d010101-020c-0000-060e-2b3402060101":
            return .stream
        case "0d010101-020d-0000-060e-2b3402060101":
            return .record
        case "0d010101-020e-0000-060e-2b3402060101":
            return .rename
        case "0d010101-0220-0000-060e-2b3402060101":
            return .extendibleEnumeration
        case "0d010101-0221-0000-060e-2b3402060101":
            return .indirect
        case "0d010101-0222-0000-060e-2b3402060101":
            return .opaque
        case "0d010101-0223-0000-060e-2b3402060101":
            return .character
        case "0e040101-0000-0000-060e-2b3402060101":
            return .genericCharacter
        default:
            return .base
        }
    }
}
