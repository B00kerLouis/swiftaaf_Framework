import Foundation

public final class AAFTaggedValueHelper {
    public let property: AAFStrongReferenceVectorProperty

    public init(_ property: AAFStrongReferenceVectorProperty) {
        self.property = property
    }

    public func get(_ key: String) throws -> AAFObject? {
        for item in try property.objects() {
            if try item.taggedName == key {
                return item
            }
        }
        return nil
    }

    public func contains(_ key: String) throws -> Bool {
        try get(key) != nil
    }

    public func value(for key: String) throws -> Any? {
        guard let taggedValue = try get(key) else {
            throw AAFError.invalidValue(key)
        }
        return try taggedValue.taggedValue
    }

    public func items() throws -> [(name: String, value: Any?)] {
        var result: [(name: String, value: Any?)] = []
        for item in try property.objects() {
            if let name = try item.taggedName {
                result.append((name, try item.taggedValue))
            }
        }
        return result
    }

    public func append(_ value: AAFObject) throws {
        try property.append(value)
    }

    public func set(_ value: Any, for key: String, valueType: Any? = nil) throws {
        let taggedValue: AAFObject
        if let existing = try get(key) {
            taggedValue = existing
        } else {
            guard let root = property.parent?.root else {
                throw AAFError.property("TaggedValueHelper property has no root")
            }
            taggedValue = try root.create.TaggedValue(key)
            try property.append(taggedValue)
        }
        try taggedValue.encodeTaggedValue(value, valueType: valueType)
    }
}

public extension AAFObject {
    var comments: AAFTaggedValueHelper {
        get throws {
            AAFTaggedValueHelper(try strongReferenceVector(named: "UserComments"))
        }
    }

    var attributes: AAFTaggedValueHelper {
        get throws {
            AAFTaggedValueHelper(try strongReferenceVector(named: "Attributes"))
        }
    }

    var taggedName: String? {
        get throws {
            try decoded("Name") as? String
        }
    }

    func setTaggedName(_ value: String?) throws {
        try setDecoded("Name", value)
    }

    var taggedValue: Any? {
        get throws {
            try decoded("Value")
        }
    }

    func setTaggedValue(_ value: Any?) throws {
        try setDecoded("Value", value)
    }

    func taggedValueTypeDefinition() throws -> AAFTypeDefinition? {
        guard let property = get("Value", allKeys: false),
              let data = property.data,
              data.count >= 17 else {
            return nil
        }
        var reader = EndianDataReader(data: data)
        let byteOrder = try reader.readUInt8()
        guard byteOrder == 0x4c else {
            throw AAFError.property("big-endian indirect values are not supported")
        }
        let typeID = try AUID(bytesLE: try reader.readData(count: 16))
        return root?.metaDictionary?.lookupTypeDefinition(typeID)
    }

    func encodeTaggedValue(_ value: Any, valueType: Any? = nil) throws {
        let typeDefinition: AAFTypeDefinition?
        if let valueType {
            guard let dictionary = try root?.dictionary else {
                throw AAFError.property("TaggedValue has no dictionary")
            }
            typeDefinition = try dictionary.lookupTypeDefinition(valueType)
            guard typeDefinition != nil else {
                throw AAFError.invalidValue("unable to find typedef: \(valueType)")
            }
        } else {
            typeDefinition = nil
        }
        try get("Value")?.setDecodedValue(value, dataType: typeDefinition)
    }
}
