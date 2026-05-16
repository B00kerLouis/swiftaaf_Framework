import Foundation

public extension AAFObject {
    var mobs: AAFStrongReferenceSetProperty {
        get throws {
            try strongReferenceSet(named: "Mobs")
        }
    }

    var essenceData: AAFStrongReferenceSetProperty {
        get throws {
            try strongReferenceSet(named: "EssenceData")
        }
    }

    var essencedata: AAFStrongReferenceSetProperty {
        get throws {
            try essenceData
        }
    }

    func topLevelMobs() throws -> [AAFObject] {
        try compositionMobs().filter { try $0.mobUsage == "Usage_TopLevel" }
    }

    func masterMobs() throws -> [AAFObject] {
        try mobs(ofClassNamed: "MasterMob")
    }

    func compositionMobs() throws -> [AAFObject] {
        try mobs(ofClassNamed: "CompositionMob")
    }

    func sourceMobs() throws -> [AAFObject] {
        try mobs(ofClassNamed: "SourceMob")
    }

    func mob(for mobID: MobID) throws -> AAFObject? {
        try mobs.object(for: .mobID(mobID))
    }

    var mobName: String? {
        get throws {
            try decoded("Name") as? String
        }
    }

    func setMobName(_ value: String?) throws {
        try setDecoded("Name", value)
    }

    var mobID: MobID? {
        get throws {
            try decoded("MobID") as? MobID
        }
    }

    func setMobID(_ value: MobID) throws {
        try setDecoded("MobID", value)
    }

    var mobUsage: String? {
        get throws {
            try decoded("UsageCode") as? String
        }
    }

    func setMobUsage(_ value: String?) throws {
        try setDecoded("UsageCode", value)
    }

    var slots: AAFStrongReferenceVectorProperty {
        get throws {
            try strongReferenceVector(named: "Slots")
        }
    }

    func slot(at slotID: UInt32) throws -> AAFObject {
        for slot in try slots.objects() {
            if try slot.slotID == slotID {
                return slot
            }
        }
        throw AAFError.invalidValue("No SlotID: \(slotID)")
    }

    func createTimelineSlot(_ editRate: Any = 25, slotID requestedSlotID: UInt32? = nil) throws -> AAFObject {
        guard let root else {
            throw AAFError.property("Mob has no root")
        }

        let existing = try slots.objects().compactMap { try $0.slotID }.sorted()
        let slotID: UInt32
        if let requestedSlotID {
            guard !existing.contains(requestedSlotID) else {
                throw AAFError.invalidValue("slot id: \(requestedSlotID) already exists")
            }
            slotID = requestedSlotID
        } else {
            let start: UInt32 = existing.first == 0 ? 0 : 1
            var candidate = start
            for value in existing {
                if candidate != value {
                    break
                }
                candidate += 1
            }
            slotID = candidate
        }

        let slot = try root.create.TimelineMobSlot(slotID, editRate: editRate)
        try slots.append(slot)
        return slot
    }

    func createEmptySequenceSlot(_ editRate: Any = 25, slotID: UInt32? = nil, mediaKind: Any? = nil) throws -> AAFObject {
        guard let root else {
            throw AAFError.property("Mob has no root")
        }
        let slot = try createTimelineSlot(editRate, slotID: slotID)
        let sequence = try root.create.Sequence(mediaKind: mediaKind)
        try sequence.components.setObjects([])
        try slot.setSegment(sequence)
        return slot
    }

    func createPictureSlot(_ editRate: Any = 25) throws -> AAFObject {
        try createEmptySequenceSlot(editRate, mediaKind: "picture")
    }

    func createSoundSlot(_ editRate: Any = 25) throws -> AAFObject {
        try createEmptySequenceSlot(editRate, mediaKind: "sound")
    }

    func createEmptySlot(_ editRate: Any? = nil, mediaKind: Any? = "picture", slotID: UInt32? = nil) throws -> AAFObject {
        guard let root else {
            throw AAFError.property("Mob has no root")
        }
        let slot = try createTimelineSlot(editRate ?? 25, slotID: slotID)
        let clip = try root.create.SourceClip(mediaKind: mediaKind)
        try slot.setSegment(clip)
        return slot
    }

    func createEssence(editRate: Any? = nil, mediaKind: Any? = "picture", slotID: UInt32? = nil, offline: Bool = false) throws -> (essenceData: AAFObject?, slot: AAFObject) {
        guard let root else {
            throw AAFError.property("Mob has no root")
        }
        _ = slotID
        let slot = try createEmptySlot(editRate, mediaKind: mediaKind, slotID: 1)
        if offline {
            return (nil, slot)
        }

        let essenceData = try root.create.EssenceData()
        try essenceData.setEssenceMobID(try mobID)
        try root.content.essenceData.append(essenceData)
        return (essenceData, slot)
    }

    var essence: AAFObject? {
        get throws {
            guard let root, let mobID = try mobID else {
                return nil
            }
            return try root.content.essenceData.object(for: .mobID(mobID))
        }
    }

    func importAudioEssence(path: String, editRate: Any? = nil, tape: AAFObject? = nil, length: Int64? = nil, offline: Bool = false) throws -> AAFObject {
        guard let root else {
            throw AAFError.property("Mob has no root")
        }

        if isAAFInstance(named: "MasterMob") {
            let sourceMob = try root.create.SourceMob("\(try mobName ?? "Mob").PHYS")
            try root.content.mobs.append(sourceMob)
            let sourceSlot = try sourceMob.importAudioEssence(path: path, editRate: editRate, tape: tape, length: length, offline: offline)
            let resolvedEditRate: Any
            if let editRate {
                resolvedEditRate = editRate
            } else if let sourceEditRate = try sourceSlot.editRate {
                resolvedEditRate = sourceEditRate
            } else {
                resolvedEditRate = AAFRational(25, 1)
            }
            let slot = try createTimelineSlot(resolvedEditRate)
            guard let sourceSlotID = try sourceSlot.slotID else {
                throw AAFError.property("source slot has no SlotID")
            }
            let clip = try sourceMob.createSourceClip(slotID: sourceSlotID, mediaKind: "sound")
            try slot.setSegment(clip)
            if let sourceLength = try sourceSlot.segment?.componentLength {
                try slot.segment?.setComponentLength(sourceLength)
            }
            return slot
        }

        guard isAAFInstance(named: "SourceMob") else {
            throw AAFError.invalidValue("importAudioEssence is only valid on MasterMob or SourceMob")
        }

        let reader = try AAFWaveReader(path: path)
        let sampleRate = reader.getframerate()
        let channels = reader.getnchannels()
        let sampleWidth = reader.getsampwidth()
        let blockAlign = reader.getblockalign()
        let frames = reader.getnframes()
        let resolvedEditRate: Any = editRate ?? sampleRate

        let created = try createEssence(editRate: resolvedEditRate, mediaKind: "sound", offline: offline)
        let slot = created.slot
        if let tape {
            try slot.setSegment(tape)
        }

        let descriptor = try root.create.PCMDescriptor()
        try setSourceMobDescriptor(descriptor)
        try descriptor.get("Channels")?.setDecodedValue(UInt32(channels))
        try descriptor.get("BlockAlign")?.setDecodedValue(UInt16(blockAlign))
        try descriptor.setSampleRate(sampleRate)
        try descriptor.get("AverageBPS")?.setDecodedValue(UInt32(sampleRate * channels * sampleWidth))
        try descriptor.get("QuantizationBits")?.setDecodedValue(UInt32(sampleWidth * 8))
        try descriptor.get("AudioSamplingRate")?.setDecodedValue(sampleRate)
        try descriptor.setFileDescriptorLength(Int64(frames))

        let editRateValue = try AAFRational.value(resolvedEditRate).doubleValue
        let resolvedLength = length ?? Int64(BinaryPrimitives.rescale(value: Double(frames), currentRate: Double(sampleRate), newRate: editRateValue))
        try slot.segment?.setComponentLength(resolvedLength)

        if let essenceData = created.essenceData {
            let stream = try essenceData.open("w")
            while true {
                let data = reader.readFrames(sampleRate)
                if data.isEmpty {
                    break
                }
                try stream.write(data)
            }
        }

        return slot
    }

    func import_audio_essence(_ path: String, editRate: Any? = nil, tape: AAFObject? = nil, length: Int64? = nil, offline: Bool = false) throws -> AAFObject {
        try importAudioEssence(path: path, editRate: editRate, tape: tape, length: length, offline: offline)
    }

    func exportAudio(path: String) throws {
        guard let descriptor = try sourceMobDescriptor,
              descriptor.isAAFInstance(named: "PCMDescriptor") else {
            throw AAFError.invalidValue("SourceMob has no PCMDescriptor")
        }
        guard let essenceData = try essence else {
            throw AAFError.property("SourceMob has no EssenceData")
        }

        let channels = Int(AAFObject.int64Value(try descriptor.decoded("Channels")) ?? 0)
        let sampleRate: Int
        if let descriptorSampleRate = try descriptor.sampleRate {
            sampleRate = Int(descriptorSampleRate.doubleValue)
        } else {
            sampleRate = Int(AAFObject.int64Value(try descriptor.decoded("AudioSamplingRate")) ?? 0)
        }
        let sampleWidth = Int((AAFObject.int64Value(try descriptor.decoded("QuantizationBits")) ?? 0) / 8)
        let pcmData = try essenceData.open("r").read()
        try AAFAudio.writeWAV(url: URL(fileURLWithPath: path), channels: channels, sampleRate: sampleRate, sampleWidth: sampleWidth, pcmData: pcmData)
    }

    func export_audio(_ path: String) throws {
        try exportAudio(path: path)
    }

    func createTimecodeSlot(_ editRate: Any, timecodeFPS: UInt16, dropFrame: Bool = false, length: Int64? = nil) throws -> AAFObject {
        guard let root else {
            throw AAFError.property("Mob has no root")
        }
        let timecodeSlot = try createTimelineSlot(editRate)
        try timecodeSlot.setSegment(try root.create.Timecode(fps: timecodeFPS, drop: dropFrame, length: length))
        return timecodeSlot
    }

    func createTapeSlots(tapeName: String, editRate: Any, timecodeFPS: UInt16, dropFrame: Bool = false, mediaKind: Any? = nil, length: Int64? = nil) throws -> (slot: AAFObject, timecodeSlot: AAFObject) {
        guard let root else {
            throw AAFError.property("Mob has no root")
        }
        try setMobName(tapeName)
        try setSourceMobDescriptor(try root.create.TapeDescriptor())

        let slot = try createEmptySlot(editRate, mediaKind: mediaKind, slotID: 1)
        let rate = try AAFRational.value(editRate)
        try slot.segment?.setComponentLength(Int64(rate.doubleValue * 60.0 * 60.0 * 12.0))
        let timecodeSlot = try createTimecodeSlot(editRate, timecodeFPS: timecodeFPS, dropFrame: dropFrame, length: length)
        return (slot, timecodeSlot)
    }

    func createSourceClip(slotID: UInt32, start: Int64? = nil, length: Int64? = nil, mediaKind: Any? = nil) throws -> AAFObject {
        guard let root else {
            throw AAFError.property("Mob has no root")
        }
        let sourceSlot = try slot(at: slotID)
        let slotMediaKind = try sourceSlot.mediaKind
        let resolvedMediaKind = mediaKind ?? slotMediaKind ?? "picture"
        let clip = try root.create.SourceClip(start: start ?? 0, length: 0, mediaKind: resolvedMediaKind)
        try clip.setSourceMob(self)
        try clip.setSourceSlot(sourceSlot)
        try clip.setStartTime(start ?? 0)
        let sourceLength = (try sourceSlot.slotLength) ?? 0
        let clipStart = (try clip.startTime) ?? 0
        let resolvedLength = length ?? max(sourceLength - clipStart, 0)
        try clip.setComponentLength(resolvedLength)
        return clip
    }

    func dependantMobs() throws -> [AAFObject] {
        var visited = Set<MobID>()
        var stack = [self]
        var result: [AAFObject] = []

        while let mob = stack.last {
            var childrenProcessed = true
            for (object, _) in try mob.walkReferences(topDown: true) where object.isAAFInstance(named: "SourceReference") {
                guard let referencedMob = try object.sourceMob,
                      let referencedMobID = try referencedMob.mobID,
                      !visited.contains(referencedMobID) else {
                    continue
                }
                stack.append(referencedMob)
                childrenProcessed = false
            }

            if childrenProcessed {
                _ = stack.popLast()
                if let mobID = try mob.mobID, !visited.contains(mobID) {
                    visited.insert(mobID)
                    if mob !== self {
                        result.append(mob)
                    }
                }
            }
        }

        return result
    }

    func dependentMobs() throws -> [AAFObject] {
        try dependantMobs()
    }

    var sourceMobDescriptor: AAFObject? {
        get throws {
            try (get("EssenceDescription", allKeys: false) as? AAFStrongReferenceProperty)?.objectValue()
        }
    }

    func setSourceMobDescriptor(_ value: AAFObject?) throws {
        try strongReference(named: "EssenceDescription").setObjectValue(value)
    }

    var slotID: UInt32? {
        get throws {
            try decoded("SlotID") as? UInt32
        }
    }

    func setSlotID(_ value: UInt32?) throws {
        try setDecoded("SlotID", value)
    }

    var slotName: String? {
        get throws {
            try decoded("SlotName") as? String
        }
    }

    func setSlotName(_ value: String?) throws {
        try setDecoded("SlotName", value ?? "")
    }

    var segment: AAFObject? {
        get throws {
            try (get("Segment", allKeys: false) as? AAFStrongReferenceProperty)?.objectValue()
        }
    }

    func setSegment(_ value: AAFObject?) throws {
        try strongReference(named: "Segment").setObjectValue(value)
    }

    var editRate: AAFRational? {
        get throws {
            try decoded("EditRate") as? AAFRational
        }
    }

    func setEditRate(_ value: Any) throws {
        try setDecoded("EditRate", value)
    }

    var origin: Int64? {
        get throws {
            AAFObject.int64Value(try decoded("Origin"))
        }
    }

    func setOrigin(_ value: Int64) throws {
        try setDecoded("Origin", value)
    }

    var slotLength: Int64? {
        get throws {
            guard let segment = try segment else {
                return 0
            }
            return try segment.computedSegmentLength()
        }
    }

    var componentLength: Int64? {
        get throws {
            AAFObject.int64Value(try decoded("Length"))
        }
    }

    func setComponentLength(_ value: Int64?) throws {
        try setDecoded("Length", value)
    }

    var dataDefinition: AAFObject? {
        get throws {
            try (get("DataDefinition", allKeys: false) as? AAFWeakReferenceProperty)?.objectValue()
        }
    }

    func setDataDefinition(_ value: AAFObject?) throws {
        guard let value else {
            try setDecoded("DataDefinition", nil)
            return
        }
        guard let property = get("DataDefinition") as? AAFWeakReferenceProperty else {
            throw AAFError.property("Object has no DataDefinition property")
        }
        try property.setObjectValue(value)
    }

    var mediaKind: String? {
        get throws {
            guard let dataDefinition = try dataDefinition else {
                return nil
            }
            return try dataDefinition.definitionShortName
        }
    }

    func setMediaKind(_ value: Any?) throws {
        guard let value else {
            try setDataDefinition(nil)
            return
        }
        guard let dictionary = try root?.dictionary,
              let dataDefinition = try dictionary.lookupDataDefinition(value) else {
            throw AAFError.invalidValue("No Definition: \(value)")
        }
        try setDataDefinition(dataDefinition)
    }

    var components: AAFStrongReferenceVectorProperty {
        get throws {
            try strongReferenceVector(named: "Components")
        }
    }

    func sequencePositions() throws -> [(index: Int, position: Int64, component: AAFObject)] {
        var length: Int64 = 0
        var result: [(index: Int, position: Int64, component: AAFObject)] = []
        for (index, component) in try components.objects().enumerated() {
            if component.isAAFInstance(named: "Transition") {
                length -= (try component.componentLength) ?? 0
                result.append((index, length, component))
            } else {
                result.append((index, length, component))
                length += (try component.componentLength) ?? 0
            }
        }
        return result
    }

    func sequenceIndex(at editUnit: Int64) throws -> Int {
        if editUnit <= 0 {
            return 0
        }

        var lastIndex = 0
        var hasLast = false
        for (index, position, component) in try sequencePositions() {
            if component.isAAFInstance(named: "Transition"),
               position <= editUnit,
               editUnit < position + ((try component.componentLength) ?? 0) {
                return index
            }
            if hasLast, position >= editUnit {
                return lastIndex
            }
            lastIndex = index
            hasLast = true
        }
        return lastIndex
    }

    func component(at editUnit: Int64) throws -> AAFObject? {
        try components.object(at: sequenceIndex(at: editUnit))
    }

    func computedSegmentLength() throws -> Int64? {
        if isAAFInstance(named: "Sequence") {
            var length: Int64 = 0
            for component in try components.objects() {
                if component.isAAFInstance(named: "Transition") {
                    length -= (try component.componentLength) ?? 0
                } else {
                    length += (try component.componentLength) ?? 0
                }
            }
            return length
        }
        if isAAFInstance(named: "NestedScope") {
            var length: Int64 = 0
            for segment in try nestedScopeSlots.objects() {
                length = max(length, (try segment.computedSegmentLength()) ?? 0)
            }
            return length
        }
        return try componentLength
    }

    var transitionOperationGroup: AAFObject? {
        get throws {
            try (get("OperationGroup", allKeys: false) as? AAFStrongReferenceProperty)?.objectValue()
        }
    }

    func setTransitionOperationGroup(_ value: AAFObject?) throws {
        try strongReference(named: "OperationGroup").setObjectValue(value)
    }

    var cutPoint: Int64? {
        get throws {
            AAFObject.int64Value(try decoded("CutPoint"))
        }
    }

    func setCutPoint(_ value: Int64?) throws {
        try setDecoded("CutPoint", value)
    }

    var nestedScopeSlots: AAFStrongReferenceVectorProperty {
        get throws {
            try strongReferenceVector(named: "Slots")
        }
    }

    var selectorSelected: AAFObject? {
        get throws {
            try (get("Selected", allKeys: false) as? AAFStrongReferenceProperty)?.objectValue()
        }
    }

    func setSelectorSelected(_ value: AAFObject?) throws {
        try strongReference(named: "Selected").setObjectValue(value)
    }

    var selectorAlternates: AAFStrongReferenceVectorProperty {
        get throws {
            try strongReferenceVector(named: "Alternates")
        }
    }

    var essenceGroupChoices: AAFStrongReferenceVectorProperty {
        get throws {
            try strongReferenceVector(named: "Choices")
        }
    }

    var essenceGroupStillFrame: AAFObject? {
        get throws {
            try (get("StillFrame", allKeys: false) as? AAFStrongReferenceProperty)?.objectValue()
        }
    }

    func setEssenceGroupStillFrame(_ value: AAFObject?) throws {
        try strongReference(named: "StillFrame").setObjectValue(value)
    }

    var relativeScope: UInt32? {
        get throws {
            try decoded("RelativeScope") as? UInt32
        }
    }

    func setRelativeScope(_ value: UInt32?) throws {
        try setDecoded("RelativeScope", value)
    }

    var relativeSlot: UInt32? {
        get throws {
            try decoded("RelativeSlot") as? UInt32
        }
    }

    func setRelativeSlot(_ value: UInt32?) throws {
        try setDecoded("RelativeSlot", value)
    }

    var pulldownInputSegment: AAFObject? {
        get throws {
            try (get("InputSegment", allKeys: false) as? AAFStrongReferenceProperty)?.objectValue()
        }
    }

    func setPulldownInputSegment(_ value: AAFObject?) throws {
        try strongReference(named: "InputSegment").setObjectValue(value)
    }

    var pulldownKind: String? {
        get throws {
            try decoded("PulldownKind") as? String
        }
    }

    func setPulldownKind(_ value: Any) throws {
        try setDecoded("PulldownKind", value)
    }

    var pulldownDirection: String? {
        get throws {
            try decoded("PulldownDirection") as? String
        }
    }

    func setPulldownDirection(_ value: Any) throws {
        try setDecoded("PulldownDirection", value)
    }

    var phaseFrame: Int64? {
        get throws {
            AAFObject.int64Value(try decoded("PhaseFrame"))
        }
    }

    func setPhaseFrame(_ value: Any) throws {
        try setDecoded("PhaseFrame", value)
    }

    var sourceMobID: MobID? {
        get throws {
            try decoded("SourceID") as? MobID
        }
    }

    func setSourceMobID(_ value: MobID?) throws {
        try setDecoded("SourceID", value)
    }

    var sourceSlotID: UInt32? {
        get throws {
            try decoded("SourceMobSlotID") as? UInt32
        }
    }

    func setSourceSlotID(_ value: UInt32?) throws {
        try setDecoded("SourceMobSlotID", value)
    }

    var sourceMob: AAFObject? {
        get throws {
            guard let mobID = try sourceMobID, mobID.integer != AAFBigUInt(0) else {
                return nil
            }
            guard let root else {
                return nil
            }
            let content = try root.content
            return try content.mobs.object(for: .mobID(mobID))
        }
    }

    func setSourceMob(_ value: AAFObject) throws {
        guard let mobID = try value.mobID else {
            throw AAFError.property("source mob has no MobID")
        }
        try setSourceMobID(mobID)
    }

    var sourceSlot: AAFObject? {
        get throws {
            guard let slotID = try sourceSlotID,
                  let mob = try sourceMob else {
                return nil
            }
            return try mob.slot(at: slotID)
        }
    }

    func setSourceSlot(_ value: AAFObject) throws {
        guard let slotID = try value.slotID else {
            throw AAFError.property("source slot has no SlotID")
        }
        try setSourceSlotID(slotID)
    }

    func walkSourceClip() throws -> [AAFObject] {
        guard let slot = try sourceSlot,
              let segment = try slot.segment else {
            return []
        }

        if segment.isAAFInstance(named: "SourceClip") {
            return [segment] + (try segment.walkSourceClip())
        }

        if segment.isAAFInstance(named: "Sequence") {
            let editUnit = (try startTime) ?? 0
            guard let clip = try segment.component(at: editUnit) else {
                return []
            }
            if clip.isAAFInstance(named: "SourceClip") {
                return [clip] + (try clip.walkSourceClip())
            }
            throw AAFError.invalidValue("Sequence returned \(clip.name) not implemented")
        }

        for className in ["EssenceGroup", "Filler", "OperationGroup", "Pulldown"] where segment.isAAFInstance(named: className) {
            return [segment]
        }

        throw AAFError.invalidValue("Walking \(segment.name) not implemented")
    }

    func walkSourceReferences() throws -> [AAFObject] {
        try walkSourceClip()
    }

    var startTime: Int64? {
        get throws {
            AAFObject.int64Value(try decoded("StartTime"))
        }
    }

    func setStartTime(_ value: Int64) throws {
        try setDecoded("StartTime", value)
    }

    var timecodeStart: Int64? {
        get throws {
            AAFObject.int64Value(try decoded("Start"))
        }
    }

    func setTimecodeStart(_ value: Int64) throws {
        try setDecoded("Start", value)
    }

    var timecodeFPS: UInt16? {
        get throws {
            try decoded("FPS") as? UInt16
        }
    }

    func setTimecodeFPS(_ value: UInt16) throws {
        try setDecoded("FPS", value)
    }

    var timecodeDrop: Bool? {
        get throws {
            try decoded("Drop") as? Bool
        }
    }

    func setTimecodeDrop(_ value: Bool) throws {
        try setDecoded("Drop", value)
    }
}

extension AAFObject {
    func initializeMob(name: String?) throws {
        try setMobName(name ?? "Mob")
        try setMobID(MobID.new())
        let now = Date()
        try setDecoded("CreationTime", now)
        try setDecoded("LastModified", now)
        let slots = try strongReferenceVector(named: "Slots")
        _ = try slots.ensureIndexName()
        try slots.setObjects([])
    }

    func initializeMobSlot(slotID: UInt32?, name: String?, segment: AAFObject?) throws {
        try setSlotID(slotID)
        try setSlotName(name ?? "")
        try setSegment(segment)
    }

    func initializeTimelineMobSlot(slotID: UInt32?, name: String?, segment: AAFObject?, origin: Int64, editRate: Any) throws {
        try initializeMobSlot(slotID: slotID, name: name, segment: segment)
        try setOrigin(origin)
        try setEditRate(editRate)
    }

    func initializeEventMobSlot(slotID: UInt32?, name: String?, segment: AAFObject?, editRate: Any) throws {
        try initializeMobSlot(slotID: slotID, name: name, segment: segment)
        try setEditRate(editRate)
    }

    func initializeComponent(mediaKind: Any?, length: Int64?) throws {
        try setMediaKind(mediaKind ?? "picture")
        try setComponentLength(length ?? 0)
    }

    func initializeSequence(mediaKind: Any?, length: Int64?) throws {
        try initializeComponent(mediaKind: mediaKind, length: length)
        let components = try strongReferenceVector(named: "Components")
        _ = try components.ensureIndexName()
        try components.setObjects([])
    }

    func initializeTransition(mediaKind: Any?, length: Int64?, cutPoint: Int64?, operationGroup: AAFObject?) throws {
        try initializeComponent(mediaKind: mediaKind, length: length)
        if let cutPoint {
            try setCutPoint(cutPoint)
        }
        if let operationGroup {
            try setTransitionOperationGroup(operationGroup)
        }
    }

    func initializeNestedScope(mediaKind: Any?, length: Int64?) throws {
        try initializeComponent(mediaKind: mediaKind, length: length)
        let slots = try strongReferenceVector(named: "Slots")
        _ = try slots.ensureIndexName()
        try slots.setObjects([])
    }

    func initializeSelector(mediaKind: Any?, length: Int64?, selected: AAFObject?, alternates: [AAFObject]) throws {
        try initializeComponent(mediaKind: mediaKind, length: length)
        try setSelectorSelected(selected)
        if !alternates.isEmpty {
            try selectorAlternates.setObjects(alternates)
        }
    }

    func initializeEssenceGroup(mediaKind: Any?, length: Int64?, choices: [AAFObject], stillFrame: AAFObject?) throws {
        try initializeComponent(mediaKind: mediaKind, length: length)
        let choicesProperty = try essenceGroupChoices
        _ = try choicesProperty.ensureIndexName()
        try choicesProperty.setObjects(choices)
        if let stillFrame {
            try setEssenceGroupStillFrame(stillFrame)
        }
    }

    func initializeScopeReference(mediaKind: Any?, length: Int64?, relativeScope: UInt32, relativeSlot: UInt32) throws {
        try initializeComponent(mediaKind: mediaKind, length: length)
        try setRelativeScope(relativeScope)
        try setRelativeSlot(relativeSlot)
    }

    func initializePulldown(mediaKind: Any?, length: Int64?, inputSegment: AAFObject?, kind: Any, direction: Any, phaseFrame: Any) throws {
        try initializeComponent(mediaKind: mediaKind, length: length)
        if let inputSegment {
            try setPulldownInputSegment(inputSegment)
        }
        try setPulldownKind(kind)
        try setPulldownDirection(direction)
        try setPhaseFrame(phaseFrame)
    }

    func initializeSourceClip(start: Int64, length: Int64, mobID: MobID, slotID: UInt32, mediaKind: Any?) throws {
        try initializeComponent(mediaKind: mediaKind, length: length)
        try setStartTime(start)
        try setSourceMobID(mobID)
        try setSourceSlotID(slotID)
    }

    func initializeTimecode(fps: UInt16, drop: Bool, length: Int64?) throws {
        let resolvedLength = length ?? Int64(fps) * 60 * 60 * 12
        try initializeComponent(mediaKind: "Timecode", length: resolvedLength)
        try setTimecodeStart(0)
        try setTimecodeFPS(fps)
        try setTimecodeDrop(drop)
    }

    public func isAAFInstance(named className: String) -> Bool {
        guard let target = root?.metaDictionary?.lookupClassDefinition(named: className),
              let actual = classDefinition else {
            return false
        }
        return actual.isInstance(of: target)
    }

    func strongReference(named name: String) throws -> AAFStrongReferenceProperty {
        guard let property = get(name) as? AAFStrongReferenceProperty else {
            throw AAFError.property("Object has no strong-reference property \(name)")
        }
        return property
    }

    func strongReferenceVector(named name: String) throws -> AAFStrongReferenceVectorProperty {
        guard let property = get(name) as? AAFStrongReferenceVectorProperty else {
            throw AAFError.property("Object has no strong-reference-vector property \(name)")
        }
        return property
    }

    func strongReferenceSet(named name: String) throws -> AAFStrongReferenceSetProperty {
        guard let property = get(name) as? AAFStrongReferenceSetProperty else {
            throw AAFError.property("Object has no strong-reference-set property \(name)")
        }
        return property
    }

    func decoded(_ name: String) throws -> Any? {
        try get(name, allKeys: false)?.decodedValue()
    }

    func setDecoded(_ name: String, _ value: Any?) throws {
        try get(name)?.setDecodedValue(value)
    }

    func mobs(ofClassNamed className: String) throws -> [AAFObject] {
        try mobs.values().filter { $0.isAAFInstance(named: className) }
    }

    static func int64Value(_ value: Any?) -> Int64? {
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
}

extension AAFRational {
    static func value(_ value: Any) throws -> AAFRational {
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
        if let integer = AAFObject.int64Value(value) {
            return AAFRational(integer, 1)
        }
        throw AAFError.invalidValue("expected AAFRational-compatible value")
    }
}
