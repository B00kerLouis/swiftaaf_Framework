import Foundation

public extension AAFObject {
    var parameterAUID: AUID? {
        get throws {
            try decoded("Definition") as? AUID
        }
    }

    func setParameterAUID(_ value: AUID?) throws {
        try setDecoded("Definition", value)
    }

    func parameterDefinitionObject() throws -> AAFObject? {
        guard let auid = try parameterAUID,
              let dictionary = try root?.dictionary else {
            return nil
        }
        return try dictionary.lookupParameterDefinition(auid)
    }

    func setParameterDefinitionObject(_ value: Any) throws {
        guard let dictionary = try root?.dictionary,
              let parameterDefinition = try dictionary.lookupParameterDefinition(value),
              let auid = try parameterDefinition.definitionAUID else {
            throw AAFError.invalidValue("No Definition: \(value)")
        }
        try setParameterAUID(auid)
    }

    var parameterName: String? {
        get throws {
            try parameterDefinitionObject()?.definitionName
        }
    }

    func constantValueTypeDefinition() throws -> AAFTypeDefinition? {
        try parameterDefinitionObject()?.parameterTypeDefinition()
    }

    var constantValue: Any? {
        get throws {
            try decoded("Value")
        }
    }

    func setConstantValue(_ value: Any?) throws {
        guard let value else {
            try setDecoded("Value", nil)
            return
        }
        guard let typeDefinition = try constantValueTypeDefinition() else {
            throw AAFError.property("ConstantValue has no parameter typedef")
        }
        try get("Value")?.setDecodedValue(value, dataType: typeDefinition)
    }

    func constantValue(at time: Any? = nil) throws -> Any? {
        try constantValue
    }

    var interpolationDefinitionObject: AAFObject? {
        get throws {
            try (get("Interpolation", allKeys: false) as? AAFWeakReferenceProperty)?.objectValue()
        }
    }

    func setInterpolationDefinitionObject(_ value: Any) throws {
        guard let dictionary = try root?.dictionary,
              let interpolationDefinition = try dictionary.lookupInterpolationDefinition(value) else {
            throw AAFError.invalidValue("No Definition: \(value)")
        }
        guard let property = get("Interpolation") as? AAFWeakReferenceProperty else {
            throw AAFError.property("VaryingValue has no Interpolation property")
        }
        try property.setObjectValue(interpolationDefinition)
    }

    var pointList: AAFStrongReferenceVectorProperty {
        get throws {
            guard let property = get("PointList") as? AAFStrongReferenceVectorProperty else {
                throw AAFError.property("VaryingValue has no PointList property")
            }
            return property
        }
    }

    func varyingValueTypeDefinition() throws -> AAFTypeDefinition? {
        try parameterDefinitionObject()?.parameterTypeDefinition()
    }

    @discardableResult
    func addKeyframe(time: Any, value: Any, editHint: Any? = nil) throws -> AAFObject {
        guard let root else {
            throw AAFError.property("VaryingValue has no root")
        }
        guard let valueType = try varyingValueTypeDefinition() else {
            throw AAFError.property("VaryingValue has no parameter typedef")
        }

        let controlPoint = try root.create.ControlPoint(time: time)
        try controlPoint.get("Value")?.setDecodedValue(value, dataType: valueType)
        if let editHint {
            try controlPoint.get("EditHint")?.setDecodedValue(editHint)
        }

        let pointList = try self.pointList
        if pointList.count > 0 {
            let index = try nearestKeyframeIndex(time: time)
            guard let nearest = try pointList.object(at: index) else {
                throw AAFError.property("missing ControlPoint at index \(index)")
            }
            if try nearest.controlPointTime == Self.doubleValue(time) {
                try pointList.replaceObject(at: index, with: controlPoint)
            } else {
                try pointList.insert(controlPoint, at: index + 1)
            }
        } else {
            try pointList.append(controlPoint)
        }
        return controlPoint
    }

    func value(at time: Any) throws -> Double {
        let t = try Self.doubleValue(time)
        let pointList = try self.pointList
        guard pointList.count > 0 else {
            throw AAFError.property("VaryingValue has no keyframes")
        }

        let index = try nearestKeyframeIndex(time: t)
        guard let p1 = try pointList.object(at: index) else {
            throw AAFError.property("missing ControlPoint at index \(index)")
        }

        if try t < p1.controlPointTime || index + 1 >= pointList.count {
            return try p1.controlPointValue
        }

        guard let interpolationAUID = try interpolationDefinitionObject?.definitionAUID else {
            throw AAFError.property("VaryingValue has no interpolation definition")
        }

        if interpolationAUID == AAFInterpolationIDs.constant {
            return try p1.controlPointValue
        }

        guard let p2 = try pointList.object(at: index + 1) else {
            throw AAFError.property("missing ControlPoint at index \(index + 1)")
        }

        if interpolationAUID == AAFInterpolationIDs.linear {
            let tLength = try p2.controlPointTime - p1.controlPointTime
            let tDifference = try t - p1.controlPointTime
            let tMix = tDifference / tLength
            return try AAFInterpolation.lerp(p1.controlPointValue, p2.controlPointValue, tMix)
        }

        if interpolationAUID == AAFInterpolationIDs.bezier {
            let t0 = try p1.controlPointTime
            let v0 = try p1.controlPointValue
            let t3 = try p2.controlPointTime
            let v3 = try p2.controlPointValue

            let outTangent = try p1.controlPointTangents.out
            let t1 = t0 + outTangent.x
            let v1 = v0 + outTangent.y

            let inTangent = try p2.controlPointTangents.in
            let t2 = t3 + inTangent.x
            let v2 = v3 + inTangent.y

            return try AAFInterpolation.bezierInterpolate((t0, v0), (t1, v1), (t2, v2), (t3, v3), t)
        }

        if interpolationAUID == AAFInterpolationIDs.cubic {
            let t1 = try p1.controlPointTime
            let v1 = try p1.controlPointValue
            let t2 = try p2.controlPointTime
            let v2 = try p2.controlPointValue

            let p0: AAFInterpolationPoint
            if index - 1 >= 0, let previous = try pointList.object(at: index - 1) {
                p0 = try (previous.controlPointTime, previous.controlPointValue)
            } else {
                p0 = (t1 - ((t2 - t1) * 0.5), v1)
            }

            let p3: AAFInterpolationPoint
            if index + 2 < pointList.count, let next = try pointList.object(at: index + 2) {
                p3 = try (next.controlPointTime, next.controlPointValue)
            } else {
                p3 = (t2 + ((t2 - t1) * 0.5), v2)
            }

            return try AAFInterpolation.cubicInterpolate(p0, (t1, v1), (t2, v2), p3, t)
        }

        let name = try interpolationDefinitionObject?.definitionName ?? "<unnamed>"
        throw AAFError.invalidValue("Interpolation not implemented for \(name) \(interpolationAUID)")
    }

    func nearestKeyframeIndex(time: Any) throws -> Int {
        let t = try Self.doubleValue(time)
        let pointList = try self.pointList
        var start = 0
        var end = pointList.count - 1
        while true {
            if end < start {
                return max(0, end)
            }

            let middle = (start + end) / 2
            guard let point = try pointList.object(at: middle) else {
                throw AAFError.property("missing ControlPoint at index \(middle)")
            }
            let pointTime = try point.controlPointTime
            if pointTime < t {
                start = middle + 1
            } else if pointTime > t {
                end = middle - 1
            } else {
                return middle
            }
        }
    }

    func generateOffsetMap(start: Int = 0, end: Int? = nil) throws -> [(time: Double, value: Double)] {
        let pointList = try self.pointList
        guard pointList.count > 0,
              let first = try pointList.object(at: 0) else {
            throw AAFError.property("VaryingValue has no keyframes")
        }

        let center = Int(try first.controlPointTime)
        let resolvedEnd: Int
        if let end {
            resolvedEnd = end
        } else {
            guard let last = try pointList.object(at: pointList.count - 1) else {
                throw AAFError.property("missing last ControlPoint")
            }
            resolvedEnd = Int(try last.controlPointTime)
        }

        guard start <= resolvedEnd else {
            throw AAFError.invalidValue("start needs to be less then end")
        }

        let integrationStart = min(start, center)
        let integrationEnd = max(center, resolvedEnd + 1)
        let integrated = try AAFInterpolation.integrateIter({ try self.value(at: $0) }, start: integrationStart, end: integrationEnd)

        guard let offsetIndex = integrated.firstIndex(where: { $0.time == Double(center) }) else {
            throw AAFError.property("unable to find center offset")
        }

        var centerOffset = integrated[offsetIndex].position
        centerOffset -= try Self.doubleValue(first.controlPointBaseFrame)

        var result: [(time: Double, value: Double)] = []
        for item in integrated {
            if item.time > Double(resolvedEnd) {
                break
            }
            if item.time >= Double(start) {
                result.append((item.time, item.position - centerOffset))
            }
        }
        return result
    }

    var controlPointTime: Double {
        get throws {
            try Self.doubleValue(decoded("Time"))
        }
    }

    func setControlPointTime(_ value: Any) throws {
        try setDecoded("Time", value)
    }

    var controlPointValue: Double {
        get throws {
            try Self.doubleValue(decoded("Value"))
        }
    }

    func setControlPointValue(_ value: Any) throws {
        try get("Value")?.setDecodedValue(AAFRational.value(value))
    }

    var controlPointPointProperties: [String: Any] {
        get throws {
            guard let property = get("ControlPointPointProperties", allKeys: false) as? AAFStrongReferenceVectorProperty else {
                return [:]
            }
            var result: [String: Any] = [:]
            for item in try property.objects() {
                guard let name = try item.taggedName else {
                    continue
                }
                result[name] = try item.taggedValue
            }
            return result
        }
    }

    var controlPointBaseFrame: Any {
        get throws {
            try controlPointPointProperties["PP_BASE_FRAME_U"] ?? 0
        }
    }

    var controlPointTangents: (in: AAFInterpolationPoint, out: AAFInterpolationPoint) {
        get throws {
            let properties = try controlPointPointProperties
            return (
                (try Self.doubleValue(properties["PP_IN_TANGENT_POS_U"], default: 0.0),
                 try Self.doubleValue(properties["PP_IN_TANGENT_VAL_U"], default: 0.0)),
                (try Self.doubleValue(properties["PP_OUT_TANGENT_POS_U"], default: 0.0),
                 try Self.doubleValue(properties["PP_OUT_TANGENT_VAL_U"], default: 0.0))
            )
        }
    }

    var operationDefinitionObject: AAFObject? {
        get throws {
            try (get("Operation", allKeys: false) as? AAFWeakReferenceProperty)?.objectValue()
        }
    }

    func setOperationDefinitionObject(_ value: Any) throws {
        guard let dictionary = try root?.dictionary,
              let operationDefinition = try dictionary.lookupOperationDefinition(value) else {
            throw AAFError.invalidValue("No Definition: \(value)")
        }
        guard let property = get("Operation") as? AAFWeakReferenceProperty else {
            throw AAFError.property("OperationGroup has no Operation property")
        }
        try property.setObjectValue(operationDefinition)
    }

    var operationGroupParameters: AAFStrongReferenceSetProperty? {
        get throws {
            get("Parameters") as? AAFStrongReferenceSetProperty
        }
    }

    var operationGroupSegments: AAFStrongReferenceVectorProperty? {
        get throws {
            get("InputSegments") as? AAFStrongReferenceVectorProperty
        }
    }
}

extension AAFObject {
    func initializeConstantValue(parameterDefinition: Any?, value: Any?) throws {
        if let parameterDefinition {
            try setParameterDefinitionObject(parameterDefinition)
        }
        if let value {
            guard parameterDefinition != nil else {
                throw AAFError.invalidValue("need parameterdef to initialize value")
            }
            try setConstantValue(value)
        }
    }

    func initializeOperationGroup(operationDefinition: Any, length: Int64?, mediaKind: Any?) throws {
        try initializeComponent(mediaKind: mediaKind, length: length)
        try setOperationDefinitionObject(operationDefinition)
    }

    func initializeVaryingValue(parameterDefinition: Any?, interpolationDefinition: Any?) throws {
        if let parameterDefinition {
            try setParameterDefinitionObject(parameterDefinition)
        }
        if let interpolationDefinition {
            try setInterpolationDefinitionObject(interpolationDefinition)
        }
    }

    func initializeControlPoint(time: Any?, value: Any?, valueType: Any?, editHint: Any?) throws {
        if let time {
            try setControlPointTime(time)
        }
        if let value {
            if let valueType {
                guard let typeDefinition = try root?.dictionary.lookupTypeDefinition(valueType) else {
                    throw AAFError.invalidValue("unable to find typedef: \(valueType)")
                }
                try get("Value")?.setDecodedValue(value, dataType: typeDefinition)
            } else {
                try setControlPointValue(value)
            }
        }
        if let editHint {
            try get("EditHint")?.setDecodedValue(editHint)
        }
    }

    private static func doubleValue(_ value: Any?, default defaultValue: Double? = nil) throws -> Double {
        guard let value else {
            if let defaultValue {
                return defaultValue
            }
            throw AAFError.invalidValue("expected numeric value")
        }
        if let double = value as? Double {
            return double
        }
        if let float = value as? Float {
            return Double(float)
        }
        if let rational = value as? AAFRational {
            return rational.doubleValue
        }
        if let integer = AAFObject.int64Value(value) {
            return Double(integer)
        }
        if let string = value as? String {
            return try AAFRational(string).doubleValue
        }
        throw AAFError.invalidValue("expected numeric value, got \(type(of: value))")
    }
}
