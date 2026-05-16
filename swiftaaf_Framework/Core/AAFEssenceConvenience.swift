import Foundation

public extension AAFObject {
    var locator: AAFStrongReferenceVectorProperty {
        get throws {
            try strongReferenceVector(named: "Locator")
        }
    }

    var fileDescriptorLength: Int64? {
        get throws {
            AAFObject.int64Value(try decoded("Length"))
        }
    }

    func setFileDescriptorLength(_ value: Int64?) throws {
        try setDecoded("Length", value)
    }

    var sampleRate: AAFRational? {
        get throws {
            try decoded("SampleRate") as? AAFRational
        }
    }

    func setSampleRate(_ value: Any) throws {
        try setDecoded("SampleRate", value)
    }

    var containerFormat: AAFObject? {
        get throws {
            try (get("ContainerFormat", allKeys: false) as? AAFWeakReferenceProperty)?.objectValue()
        }
    }

    func setContainerFormat(_ value: Any?) throws {
        guard let value else {
            try setDecoded("ContainerFormat", nil)
            return
        }
        guard let dictionary = try root?.dictionary,
              let container = try dictionary.lookupContainerDefinition(value) else {
            throw AAFError.invalidValue("No Definition: \(value)")
        }
        guard let property = get("ContainerFormat") as? AAFWeakReferenceProperty else {
            throw AAFError.property("Object has no ContainerFormat property")
        }
        try property.setObjectValue(container)
    }

    var codecDefinition: AAFObject? {
        get throws {
            try (get("CodecDefinition", allKeys: false) as? AAFWeakReferenceProperty)?.objectValue()
        }
    }

    func setCodecDefinition(_ value: Any?) throws {
        guard let value else {
            try setDecoded("CodecDefinition", nil)
            return
        }
        guard let dictionary = try root?.dictionary,
              let codec = try dictionary.lookupCodecDefinition(value) else {
            throw AAFError.invalidValue("No Definition: \(value)")
        }
        guard let property = get("CodecDefinition") as? AAFWeakReferenceProperty else {
            throw AAFError.property("Object has no CodecDefinition property")
        }
        try property.setObjectValue(codec)
    }

    var mediaContainer: String? {
        get throws {
            try decoded("MediaContainer") as? String
        }
    }

    func setMediaContainer(_ value: String?) throws {
        try setDecoded("MediaContainer", value)
    }

    var mediaContainerGUID: AUID? {
        get throws {
            try decoded("MediaContainerGUID") as? AUID
        }
    }

    func setMediaContainerGUID(_ value: AUID?) throws {
        try setDecoded("MediaContainerGUID", value)
    }

    var containerHandlerGUID: AUID? {
        get throws {
            try decoded("ContainerHandlerGUID") as? AUID
        }
    }

    func setContainerHandlerGUID(_ value: AUID?) throws {
        try setDecoded("ContainerHandlerGUID", value)
    }

    var urlString: String? {
        get throws {
            try decoded("URLString") as? String
        }
    }

    func setURLString(_ value: String?) throws {
        try setDecoded("URLString", value)
    }

    var essenceMobID: MobID? {
        get throws {
            try decoded("MobID") as? MobID
        }
    }

    func setEssenceMobID(_ value: MobID?) throws {
        try setDecoded("MobID", value)
    }

    var essenceMob: AAFObject? {
        get throws {
            guard let mobID = try essenceMobID else {
                return nil
            }
            guard let root else {
                return nil
            }
            return try root.content.mobs.object(for: .mobID(mobID))
        }
    }

    func setEssenceMob(_ value: AAFObject?) throws {
        guard let value else {
            try setEssenceMobID(nil)
            return
        }
        try setEssenceMobID(try value.mobID)
    }

    func openEssenceData(mode: CFBStreamMode = .read) throws -> CFBStream {
        guard let property = get("Data") as? AAFStreamProperty else {
            throw AAFError.property("EssenceData has no Data stream property")
        }
        if property.streamName == nil {
            property.setStreamName("Data")
        }
        return try property.open(mode: mode)
    }

    func open(_ mode: CFBStreamMode = .read) throws -> CFBStream {
        try openEssenceData(mode: mode)
    }

    func open(_ mode: String) throws -> CFBStream {
        switch mode {
        case "r", "rb":
            return try openEssenceData(mode: .read)
        case "w", "wb":
            return try openEssenceData(mode: .write)
        case "r+", "rb+", "rw", "w+", "wb+":
            return try openEssenceData(mode: .readWrite)
        default:
            throw AAFError.invalidValue("invalid stream mode: \(mode)")
        }
    }
}
