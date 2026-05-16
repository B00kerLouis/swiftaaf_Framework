import Foundation

public enum AAFDictionarySupport {
    public static func shortName(_ name: String) -> String {
        name
            .replacingOccurrences(of: "DataDef_", with: "")
            .replacingOccurrences(of: "ContainerDef_", with: "")
    }
}

private struct AAFDefinitionCollection {
    let propertyName: String
    let className: String
    let classID: AUID
}

public extension AAFObject {
    var definitionAUID: AUID? {
        get throws {
            try get("Identification", allKeys: false)?.decodedValue() as? AUID
        }
    }

    var definitionUUID: UUID? {
        get throws {
            try definitionAUID?.uuid
        }
    }

    var definitionName: String? {
        get throws {
            try get("Name", allKeys: false)?.decodedValue() as? String
        }
    }

    var definitionShortName: String? {
        get throws {
            guard let name = try definitionName else {
                return nil
            }
            return AAFDictionarySupport.shortName(name)
        }
    }

    var definitionDescription: String? {
        get throws {
            try get("Description", allKeys: false)?.decodedValue() as? String
        }
    }

    func setDefinitionAUID(_ value: AUID) throws {
        try get("Identification")?.setDecodedValue(value)
    }

    func setDefinitionUUID(_ value: UUID) throws {
        try setDefinitionAUID(AUID(uuid: value))
    }

    func setDefinitionName(_ value: String?) throws {
        try get("Name")?.setDecodedValue(value)
    }

    func setDefinitionDescription(_ value: String?) throws {
        try get("Description")?.setDecodedValue(value)
    }

    func lookupTypeDefinition(_ value: Any) throws -> AAFTypeDefinition? {
        guard let metaDictionary = root?.metaDictionary else {
            throw AAFError.property("Dictionary has no MetaDictionary")
        }
        if let typedef = value as? AAFTypeDefinition {
            return typedef
        }
        if let auid = value as? AUID {
            return metaDictionary.lookupTypeDefinition(auid)
        }
        if let uuid = value as? UUID {
            return metaDictionary.lookupTypeDefinition(AUID(uuid: uuid))
        }
        if let name = value as? String {
            return metaDictionary.lookupTypeDefinition(named: name)
        }
        throw AAFError.invalidValue("unsupported typedef lookup value: \(type(of: value))")
    }

    func lookup_typedef(_ value: Any) throws -> AAFTypeDefinition? {
        try lookupTypeDefinition(value)
    }

    func lookupTypeDefinitionObject(_ value: Any) throws -> AAFObject? {
        guard let typedef = try lookupTypeDefinition(value) else {
            return nil
        }
        if let object = typedef.object {
            return object
        }
        guard let typeDefinitions = root?.metaDictionary?.object.get("TypeDefinitions", allKeys: false) as? AAFStrongReferenceSetProperty else {
            return nil
        }
        return try typeDefinitions.object(for: .auid(typedef.auid))
    }

    func lookup_typedef_object(_ value: Any) throws -> AAFObject? {
        try lookupTypeDefinitionObject(value)
    }

    func parameterTypeDefinition() throws -> AAFTypeDefinition? {
        guard let property = get("Type", allKeys: false) as? AAFWeakReferenceProperty,
              let object = try property.objectValue() else {
            return nil
        }
        return try AAFTypeDefinition(object: object, metaDictionary: try requireMetaDictionary())
    }

    func setParameterTypeDefinition(_ value: Any) throws {
        guard let typeObject = try lookupTypeDefinitionObject(value) else {
            throw AAFError.invalidValue("unable to find typedef: \(value)")
        }
        guard let property = get("Type") as? AAFWeakReferenceProperty else {
            throw AAFError.property("ParameterDefinition has no Type property")
        }
        try property.setObjectValue(typeObject)
    }

    func operationDataDefinition() throws -> AAFObject? {
        guard let property = get("DataDefinition", allKeys: false) as? AAFWeakReferenceProperty else {
            return nil
        }
        return try property.objectValue()
    }

    func setOperationDataDefinition(_ value: AAFObject?) throws {
        guard let property = get("DataDefinition") as? AAFWeakReferenceProperty else {
            throw AAFError.property("OperationDefinition has no DataDefinition property")
        }
        try property.setObjectValue(value)
    }

    func operationMediaKind() throws -> String? {
        try operationDataDefinition()?.definitionShortName
    }

    func setOperationMediaKind(_ value: Any) throws {
        guard let dictionary = try root?.dictionary,
              let dataDefinition = try dictionary.lookupDataDefinition(value) else {
            throw AAFError.invalidValue("No Definition: \(value)")
        }
        try setOperationDataDefinition(dataDefinition)
    }

    func operationParametersDefined() throws -> AAFWeakReferenceSetProperty? {
        get("ParametersDefined") as? AAFWeakReferenceSetProperty
    }

    func operationNumberInputs() throws -> Int32? {
        try get("NumberInputs", allKeys: false)?.decodedValue() as? Int32
    }

    func setOperationNumberInputs(_ value: Int32) throws {
        try get("NumberInputs")?.setDecodedValue(value)
    }

    func registerDefinition(_ object: AAFObject) throws {
        let collections = try Self.definitionCollections()
        for collection in collections where object.isInstance(ofClassID: collection.classID) {
            guard let property = get(collection.propertyName) as? AAFStrongReferenceSetProperty else {
                throw AAFError.property("Dictionary has no \(collection.propertyName) property")
            }
            try property.append(object)
            return
        }
        throw AAFError.invalidValue("unknown definitions type: \(object.name)")
    }

    func register_def(_ object: AAFObject) throws {
        try registerDefinition(object)
    }

    func lookupDataDefinition(_ value: Any) throws -> AAFObject? {
        try lookupDefinition(value, in: Self.dataDefinitions)
    }

    func lookup_datadef(_ value: Any) throws -> AAFObject? {
        try lookupDataDefinition(value)
    }

    func lookupContainerDefinition(_ value: Any) throws -> AAFObject? {
        try lookupDefinition(value, in: Self.containerDefinitions)
    }

    func lookup_containerdef(_ value: Any) throws -> AAFObject? {
        try lookupContainerDefinition(value)
    }

    func lookupCodecDefinition(_ value: Any) throws -> AAFObject? {
        try lookupDefinition(value, in: Self.codecDefinitions)
    }

    func lookup_codecdef(_ value: Any) throws -> AAFObject? {
        try lookupCodecDefinition(value)
    }

    func lookupParameterDefinition(_ value: Any) throws -> AAFObject? {
        try lookupDefinition(value, in: Self.parameterDefinitions)
    }

    func lookup_parameterdef(_ value: Any) throws -> AAFObject? {
        try lookupParameterDefinition(value)
    }

    func lookupOperationDefinition(_ value: Any) throws -> AAFObject? {
        try lookupDefinition(value, in: Self.operationDefinitions)
    }

    func lookup_operationdef(_ value: Any) throws -> AAFObject? {
        try lookupOperationDefinition(value)
    }

    func lookupInterpolationDefinition(_ value: Any) throws -> AAFObject? {
        try lookupDefinition(value, in: Self.interpolationDefinitions)
    }

    func lookup_interperlationdef(_ value: Any) throws -> AAFObject? {
        try lookupInterpolationDefinition(value)
    }

    func lookupTaggedValueDefinition(_ value: Any) throws -> AAFObject? {
        try lookupDefinition(value, in: Self.taggedValueDefinitions)
    }

    func lookup_taggedvaluedef(_ value: Any) throws -> AAFObject? {
        try lookupTaggedValueDefinition(value)
    }

    private func lookupDefinition(_ value: Any, in collection: AAFDefinitionCollection) throws -> AAFObject? {
        guard let property = get(collection.propertyName, allKeys: false) as? AAFStrongReferenceSetProperty else {
            return nil
        }

        if let auid = value as? AUID {
            return try property.object(for: .auid(auid))
        }
        if let uuid = value as? UUID {
            return try property.object(for: .auid(AUID(uuid: uuid)))
        }
        if let object = value as? AAFObject, object.isInstance(ofClassID: collection.classID) {
            return object
        }
        guard let name = value as? String else {
            throw AAFError.invalidValue("unsupported definition lookup value: \(type(of: value))")
        }

        let normalized = AAFDictionarySupport.shortName(name).lowercased()
        for object in try property.values() {
            let shortName = try object.definitionShortName ?? ""
            if normalized == shortName.lowercased() {
                return object
            }
        }
        throw AAFError.invalidValue("No Definition: \(name)")
    }

    private func isInstance(ofClassID classID: AUID) -> Bool {
        classDefinition?.isInstance(of: classID) ?? false
    }

    private func requireMetaDictionary() throws -> AAFMetaDictionary {
        guard let metaDictionary = root?.metaDictionary else {
            throw AAFError.property("object has no MetaDictionary")
        }
        return metaDictionary
    }

    private static func definitionCollections() throws -> [AAFDefinitionCollection] {
        [
            AAFDefinitionCollection(propertyName: "DataDefinitions", className: "DataDefinition", classID: try AUID("0d010101-0101-1b00-060e-2b3402060101")),
            AAFDefinitionCollection(propertyName: "ContainerDefinitions", className: "ContainerDefinition", classID: try AUID("0d010101-0101-2000-060e-2b3402060101")),
            AAFDefinitionCollection(propertyName: "CodecDefinitions", className: "CodecDefinition", classID: try AUID("0d010101-0101-1f00-060e-2b3402060101")),
            AAFDefinitionCollection(propertyName: "ParameterDefinitions", className: "ParameterDefinition", classID: try AUID("0d010101-0101-1d00-060e-2b3402060101")),
            AAFDefinitionCollection(propertyName: "OperationDefinitions", className: "OperationDefinition", classID: try AUID("0d010101-0101-1c00-060e-2b3402060101")),
            AAFDefinitionCollection(propertyName: "InterpolationDefinitions", className: "InterpolationDefinition", classID: try AUID("0d010101-0101-2100-060e-2b3402060101")),
            AAFDefinitionCollection(propertyName: "TaggedValueDefinitions", className: "TaggedValueDefinition", classID: try AUID("0d010101-0101-4c00-060e-2b3402060101")),
            AAFDefinitionCollection(propertyName: "PluginDefinitions", className: "PluginDefinition", classID: try AUID("0d010101-0101-1e00-060e-2b3402060101"))
        ]
    }

    private static var dataDefinitions: AAFDefinitionCollection {
        try! definitionCollections()[0]
    }

    private static var containerDefinitions: AAFDefinitionCollection {
        try! definitionCollections()[1]
    }

    private static var codecDefinitions: AAFDefinitionCollection {
        try! definitionCollections()[2]
    }

    private static var parameterDefinitions: AAFDefinitionCollection {
        try! definitionCollections()[3]
    }

    private static var operationDefinitions: AAFDefinitionCollection {
        try! definitionCollections()[4]
    }

    private static var interpolationDefinitions: AAFDefinitionCollection {
        try! definitionCollections()[5]
    }

    private static var taggedValueDefinitions: AAFDefinitionCollection {
        try! definitionCollections()[6]
    }
}
