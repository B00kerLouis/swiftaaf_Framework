import Foundation

@dynamicMemberLookup
public final class AAFFactory {
    public unowned let root: AAFFile

    public init(root: AAFFile) {
        self.root = root
    }

    public subscript(dynamicMember className: String) -> () throws -> AAFObject {
        {
            try self.fromName(className)
        }
    }

    public func fromName(_ name: String) throws -> AAFObject {
        guard let classDefinition = root.metadict?.lookupClassDefinition(named: name) else {
            throw AAFError.invalidValue("no class found with name: \(name)")
        }
        guard classDefinition.concrete else {
            throw AAFError.invalidValue("cannot initialize abstract class: \(name)")
        }
        return AAFObject(classID: classDefinition.auid, root: root, directory: nil)
    }

    public func createInstance(_ name: String) throws -> AAFObject {
        try fromName(name)
    }

    public func mob(className: String, name: String? = nil) throws -> AAFObject {
        let object = try fromName(className)
        try object.initializeMob(name: name)
        return object
    }

    public func CompositionMob(_ name: String? = nil) throws -> AAFObject {
        try mob(className: "CompositionMob", name: name)
    }

    public func MasterMob(_ name: String? = nil) throws -> AAFObject {
        try mob(className: "MasterMob", name: name)
    }

    public func SourceMob(_ name: String? = nil) throws -> AAFObject {
        try mob(className: "SourceMob", name: name)
    }

    public func TimelineMobSlot(_ slotID: UInt32? = nil, name: String? = nil, segment: AAFObject? = nil, origin: Int64 = 0, editRate: Any = 25) throws -> AAFObject {
        let object = try fromName("TimelineMobSlot")
        try object.initializeTimelineMobSlot(slotID: slotID, name: name, segment: segment, origin: origin, editRate: editRate)
        return object
    }

    public func EventMobSlot(_ slotID: UInt32? = nil, name: String? = nil, segment: AAFObject? = nil, editRate: Any = 25) throws -> AAFObject {
        let object = try fromName("EventMobSlot")
        try object.initializeEventMobSlot(slotID: slotID, name: name, segment: segment, editRate: editRate)
        return object
    }

    public func StaticMobSlot(_ slotID: UInt32? = nil, name: String? = nil, segment: AAFObject? = nil) throws -> AAFObject {
        let object = try fromName("StaticMobSlot")
        try object.initializeMobSlot(slotID: slotID, name: name, segment: segment)
        return object
    }

    public func Sequence(mediaKind: Any? = nil, length: Int64? = nil) throws -> AAFObject {
        let object = try fromName("Sequence")
        try object.initializeSequence(mediaKind: mediaKind, length: length)
        return object
    }

    public func Transition(mediaKind: Any? = nil, length: Int64? = nil, cutPoint: Int64? = nil, operationGroup: AAFObject? = nil) throws -> AAFObject {
        let object = try fromName("Transition")
        try object.initializeTransition(mediaKind: mediaKind, length: length, cutPoint: cutPoint, operationGroup: operationGroup)
        return object
    }

    public func NestedScope(mediaKind: Any? = nil, length: Int64? = nil) throws -> AAFObject {
        let object = try fromName("NestedScope")
        try object.initializeNestedScope(mediaKind: mediaKind, length: length)
        return object
    }

    public func Selector(mediaKind: Any? = nil, length: Int64? = nil, selected: AAFObject? = nil, alternates: [AAFObject] = []) throws -> AAFObject {
        let object = try fromName("Selector")
        try object.initializeSelector(mediaKind: mediaKind, length: length, selected: selected, alternates: alternates)
        return object
    }

    public func EssenceGroup(mediaKind: Any? = nil, length: Int64? = nil, choices: [AAFObject] = [], stillFrame: AAFObject? = nil) throws -> AAFObject {
        let object = try fromName("EssenceGroup")
        try object.initializeEssenceGroup(mediaKind: mediaKind, length: length, choices: choices, stillFrame: stillFrame)
        return object
    }

    public func ScopeReference(mediaKind: Any? = nil, length: Int64? = nil, relativeScope: UInt32 = 0, relativeSlot: UInt32 = 0) throws -> AAFObject {
        let object = try fromName("ScopeReference")
        try object.initializeScopeReference(mediaKind: mediaKind, length: length, relativeScope: relativeScope, relativeSlot: relativeSlot)
        return object
    }

    public func Pulldown(mediaKind: Any? = nil, length: Int64? = nil, inputSegment: AAFObject? = nil, kind: Any = "TwoThreePD", direction: Any = "TapeToFilmSpeed", phaseFrame: Any = 0) throws -> AAFObject {
        let object = try fromName("Pulldown")
        try object.initializePulldown(mediaKind: mediaKind, length: length, inputSegment: inputSegment, kind: kind, direction: direction, phaseFrame: phaseFrame)
        return object
    }

    public func Filler(mediaKind: Any? = nil, length: Int64? = nil) throws -> AAFObject {
        let object = try fromName("Filler")
        try object.initializeComponent(mediaKind: mediaKind, length: length)
        return object
    }

    public func SourceClip(start: Int64 = 0, length: Int64 = 0, mobID: MobID = MobID(), slotID: UInt32 = 0, mediaKind: Any? = nil) throws -> AAFObject {
        let object = try fromName("SourceClip")
        try object.initializeSourceClip(start: start, length: length, mobID: mobID, slotID: slotID, mediaKind: mediaKind)
        return object
    }

    public func Timecode(fps: UInt16 = 25, drop: Bool = false, length: Int64? = nil) throws -> AAFObject {
        let object = try fromName("Timecode")
        try object.initializeTimecode(fps: fps, drop: drop, length: length)
        return object
    }

    public func TaggedValue(_ name: String? = nil, _ value: Any? = nil, _ valueType: Any? = nil) throws -> AAFObject {
        let object = try fromName("TaggedValue")
        try object.setTaggedName(name)
        if let value {
            try object.encodeTaggedValue(value, valueType: valueType)
        }
        return object
    }

    public func NetworkLocator(_ urlString: String? = nil) throws -> AAFObject {
        let object = try fromName("NetworkLocator")
        try object.setURLString(urlString)
        return object
    }

    public func EssenceData() throws -> AAFObject {
        try fromName("EssenceData")
    }

    public func ConstantValue(_ parameterDefinition: Any? = nil, _ value: Any? = nil) throws -> AAFObject {
        let object = try fromName("ConstantValue")
        try object.initializeConstantValue(parameterDefinition: parameterDefinition, value: value)
        return object
    }

    public func VaryingValue(_ parameterDefinition: Any? = nil, _ interpolationDefinition: Any? = nil) throws -> AAFObject {
        let object = try fromName("VaryingValue")
        try object.initializeVaryingValue(parameterDefinition: parameterDefinition, interpolationDefinition: interpolationDefinition)
        return object
    }

    public func ControlPoint(time: Any? = nil, value: Any? = nil, valueType: Any? = nil, editHint: Any? = nil) throws -> AAFObject {
        let object = try fromName("ControlPoint")
        try object.initializeControlPoint(time: time, value: value, valueType: valueType, editHint: editHint)
        return object
    }

    public func OperationGroup(_ operationDefinition: Any, _ length: Int64? = nil, mediaKind: Any? = nil) throws -> AAFObject {
        let object = try fromName("OperationGroup")
        try object.initializeOperationGroup(operationDefinition: operationDefinition, length: length, mediaKind: mediaKind)
        return object
    }

    public func definitionObject(className: String, id: Any, name: String, description: String? = nil) throws -> AAFObject {
        let object = try fromName(className)
        try object.setDefinitionAUID(Self.auidValue(id))
        try object.setDefinitionName(name)
        if let description {
            try object.setDefinitionDescription(description)
        }
        return object
    }

    public func dataDefinition(id: Any, name: String, description: String? = nil) throws -> AAFObject {
        try definitionObject(className: "DataDefinition", id: id, name: name, description: description)
    }

    public func DataDef(_ id: Any, _ name: String, _ description: String? = nil) throws -> AAFObject {
        try dataDefinition(id: id, name: name, description: description)
    }

    public func containerDefinition(id: Any, name: String, description: String? = nil) throws -> AAFObject {
        try definitionObject(className: "ContainerDefinition", id: id, name: name, description: description)
    }

    public func ContainerDef(_ id: Any, _ name: String, _ description: String? = nil) throws -> AAFObject {
        try containerDefinition(id: id, name: name, description: description)
    }

    public func parameterDefinition(id: Any, name: String, description: String? = nil, type: Any) throws -> AAFObject {
        let object = try definitionObject(className: "ParameterDefinition", id: id, name: name, description: description)
        try object.setParameterTypeDefinition(type)
        return object
    }

    public func ParameterDef(_ id: Any, _ name: String, _ description: String? = nil, _ type: Any) throws -> AAFObject {
        try parameterDefinition(id: id, name: name, description: description, type: type)
    }

    public func operationDefinition(id: Any, name: String, description: String? = nil, dataDefinition: Any? = nil, numberInputs: Int32? = nil) throws -> AAFObject {
        let object = try definitionObject(className: "OperationDefinition", id: id, name: name, description: description)
        if let dataDefinition {
            try object.setOperationMediaKind(dataDefinition)
        }
        if let numberInputs {
            try object.setOperationNumberInputs(numberInputs)
        }
        return object
    }

    public func OperationDef(_ id: Any, _ name: String, _ description: String? = nil) throws -> AAFObject {
        try operationDefinition(id: id, name: name, description: description)
    }

    public func interpolationDefinition(id: Any, name: String, description: String? = nil) throws -> AAFObject {
        try definitionObject(className: "InterpolationDefinition", id: id, name: name, description: description)
    }

    public func InterpolationDef(_ id: Any, _ name: String, _ description: String? = nil) throws -> AAFObject {
        try interpolationDefinition(id: id, name: name, description: description)
    }

    public func taggedValueDefinition(id: Any, name: String, description: String? = nil) throws -> AAFObject {
        try definitionObject(className: "TaggedValueDefinition", id: id, name: name, description: description)
    }

    public func TaggedValueDef(_ id: Any, _ name: String, _ description: String? = nil) throws -> AAFObject {
        try taggedValueDefinition(id: id, name: name, description: description)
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
        throw AAFError.invalidValue("expected AUID, UUID, or UUID string")
    }
}
