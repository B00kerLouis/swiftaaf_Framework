import Foundation
import XCTest
import swiftaaf_Framework

final class AAFMediaComposerLinkTests: XCTestCase {
    private let sourceMoviePath = "/Volumes/HP_SSD_FX900_Pro /DLB_Water/ARI_Water-Textless_SDR_UHD_24_ProRes-422HQ.mov"
    private var outputAAFURL: URL {
        URL(fileURLWithPath: sourceMoviePath)
            .deletingPathExtension()
            .appendingPathExtension("linked.aaf")
    }
    private var outputSequenceAAFURL: URL {
        URL(fileURLWithPath: sourceMoviePath)
            .deletingPathExtension()
            .appendingPathExtension("swiftAAF.sequence.aaf")
    }

    func testCreateLinkedQuickTimeAAFForMediaComposer() throws {
        guard FileManager.default.fileExists(atPath: sourceMoviePath) else {
            throw XCTSkip("Source movie is not available at \(sourceMoviePath)")
        }

        try FileManager.default.createDirectory(
            at: outputAAFURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if FileManager.default.fileExists(atPath: outputAAFURL.path) {
            try FileManager.default.removeItem(at: outputAAFURL)
        }

        try createMediaLinkAAF(movieURL: URL(fileURLWithPath: sourceMoviePath), aafURL: outputAAFURL)

        let reopened = try AAFFile(url: outputAAFURL)
        XCTAssertFalse(try reopened.content.contains("EssenceData", allKeys: false))
        XCTAssertEqual(try reopened.content.masterMobs().count, 1)
        XCTAssertEqual(try reopened.content.sourceMobs().count, 3)

        let masterMob = try XCTUnwrap(try reopened.content.masterMobs().first)
        XCTAssertEqual(try masterMob.mobName, QuickTimeMetadata.baseName + ".Exported.01")
        XCTAssertEqual(try masterMob.comments.value(for: "Video") as? String, "QTFF")
        XCTAssertEqual(try masterMob.slots.objects().count, 3)

        let sourceMobs = try reopened.content.sourceMobs()
        let videoFileMob = try XCTUnwrap(sourceMobs.first { mob in
            (try? mob.slot(at: 1).segment?.mediaKind) == "Picture"
                && ((try? mob.sourceMobDescriptor?.isAAFInstance(named: "CDCIDescriptor")) == true)
        })
        let audioFileMob = try XCTUnwrap(sourceMobs.first { mob in
            (try? mob.slot(at: 2).segment?.mediaKind) == "Sound"
                && ((try? mob.sourceMobDescriptor?.isAAFInstance(named: "PCMDescriptor")) == true)
        })
        let importedSourceMob = try XCTUnwrap(sourceMobs.first { mob in
            ((try? mob.sourceMobDescriptor?.isAAFInstance(named: "ImportDescriptor")) == true)
        })

        XCTAssertEqual(try importedSourceMob.slots.objects().count, 4)
        XCTAssertEqual(try int64Value(avidAttributeValue(on: masterMob, key: "_IMPORTED_AMA")), 1)
        XCTAssertEqual(try int64Value(avidAttributeValue(on: importedSourceMob, key: "_SAVED_AAF_AUDIO_RATE_NUM")), 48_000)

        let videoDescriptor = try XCTUnwrap(try videoFileMob.sourceMobDescriptor)
        XCTAssertTrue(videoDescriptor.isAAFInstance(named: "CDCIDescriptor"))
        XCTAssertEqual(try videoDescriptor.fileDescriptorLength, 2_234)
        XCTAssertEqual(try videoDescriptor.sampleRate, try AAFRational("24/1"))
        XCTAssertEqual(try videoDescriptor.mediaContainerGUID, QuickTimeMetadata.avidAMAContainerGUID)
        XCTAssertEqual(try videoDescriptor.containerHandlerGUID, QuickTimeMetadata.avidAMAContainerHandlerGUID)
        XCTAssertEqual(try videoDescriptor.get("Compression")?.decodedValue() as? AUID, QuickTimeMetadata.avidProResHQCompression)
        XCTAssertEqual(try videoDescriptor.locator.objects().first?.urlString, QuickTimeMetadata.avidURLString(for: URL(fileURLWithPath: sourceMoviePath)))

        let audioDescriptor = try XCTUnwrap(try audioFileMob.sourceMobDescriptor)
        XCTAssertTrue(audioDescriptor.isAAFInstance(named: "PCMDescriptor"))
        XCTAssertEqual(try audioDescriptor.fileDescriptorLength, 4_468_000)
        XCTAssertEqual(try audioDescriptor.get("AverageBPS")?.decodedValue() as? UInt32, 192_000)
        XCTAssertEqual(try audioDescriptor.get("BlockAlign")?.decodedValue() as? UInt16, 4)
        XCTAssertEqual(try audioDescriptor.get("Channels")?.decodedValue() as? UInt32, 2)
        XCTAssertEqual(try audioDescriptor.mediaContainerGUID, QuickTimeMetadata.avidAMAContainerGUID)
        XCTAssertEqual(try audioDescriptor.containerHandlerGUID, QuickTimeMetadata.avidAMAContainerHandlerGUID)
    }

    func testCreateLinkedQuickTimeSequenceAAFForMediaComposer() throws {
        guard FileManager.default.fileExists(atPath: sourceMoviePath) else {
            throw XCTSkip("Source movie is not available at \(sourceMoviePath)")
        }

        if FileManager.default.fileExists(atPath: outputSequenceAAFURL.path) {
            try FileManager.default.removeItem(at: outputSequenceAAFURL)
        }

        let metadata = try QuickTimeMetadata(movieURL: URL(fileURLWithPath: sourceMoviePath))
        let clip = try AAFQuickTimeLinkedClip(
            movieURL: metadata.movieURL,
            name: metadata.name,
            projectName: metadata.projectName,
            videoEditRate: try AAFRational(metadata.videoEditRate),
            videoLengthFrames: metadata.videoLength,
            importedSourceLength: metadata.importedSourceLength,
            timecodeStartFrames: metadata.timecodeStartFrames,
            timecodeFPS: 24,
            width: 3_840,
            height: 2_160,
            audioSampleRate: Int(metadata.audioRateNumber),
            audioSampleLength: metadata.audioSampleLength,
            audioChannels: metadata.audioChannels,
            audioQuantizationBits: 16,
            audioBlockAlign: metadata.audioBlockAlign,
            audioAverageBytesPerSecond: metadata.audioBytesPerSecond,
            fileModificationUnixTime: metadata.fileModificationUnixTime
        )

        try AAFQuickTimeSequenceWriter().write(
            clip: clip,
            to: outputSequenceAAFURL,
            options: AAFQuickTimeSequenceWriterOptions(sequenceName: "SwiftAAF ProRes Linked Sequence")
        )

        let reopened = try AAFFile(url: outputSequenceAAFURL)
        XCTAssertFalse(try reopened.content.contains("EssenceData", allKeys: false))
        XCTAssertEqual(try reopened.content.sourceMobs().count, 2)
        XCTAssertEqual(try reopened.content.masterMobs().count, 1)
        XCTAssertEqual(try reopened.content.compositionMobs().count, 1)

        let composition = try XCTUnwrap(try reopened.content.compositionMobs().first)
        XCTAssertEqual(try composition.mobUsage, "Usage_TopLevel")
        XCTAssertEqual(try composition.mobName, "SwiftAAF ProRes Linked Sequence")
        XCTAssertEqual(try composition.slots.objects().count, 4)
        XCTAssertEqual(try composition.slot(at: 1).slotName, "TC1")
        XCTAssertEqual(try composition.slot(at: 2).slotName, "V1")
        XCTAssertEqual(try composition.slot(at: 3).slotName, "A1")
        XCTAssertEqual(try composition.slot(at: 4).slotName, "A2")
        XCTAssertEqual(try composition.slot(at: 2).slotLength, metadata.videoLength)
        XCTAssertEqual(try composition.slot(at: 3).slotLength, metadata.audioSampleLength)
        XCTAssertEqual(try composition.slot(at: 4).slotLength, metadata.audioSampleLength)

        let masterMob = try XCTUnwrap(try reopened.content.masterMobs().first)
        XCTAssertEqual(try masterMob.mobName, metadata.name)
        XCTAssertEqual(try masterMob.slots.objects().count, 3)
        XCTAssertEqual(try masterMob.slot(at: 1).slotLength, metadata.videoLength)
        XCTAssertEqual(try masterMob.slot(at: 2).slotLength, metadata.audioSampleLength)
        XCTAssertEqual(try masterMob.slot(at: 3).slotLength, metadata.audioSampleLength)
        XCTAssertEqual(try masterMob.comments.value(for: "Video") as? String, "QTFF")

        let videoSequence = try XCTUnwrap(try composition.slot(at: 2).segment)
        let videoClip = try XCTUnwrap(try videoSequence.components.objects().first)
        XCTAssertEqual(try videoClip.sourceMobID, try masterMob.mobID)
        XCTAssertEqual(try videoClip.sourceSlotID, 1)

        let audioSequence = try XCTUnwrap(try composition.slot(at: 3).segment)
        let audioClip = try XCTUnwrap(try audioSequence.components.objects().first)
        XCTAssertEqual(try audioClip.sourceMobID, try masterMob.mobID)
        XCTAssertEqual(try audioClip.sourceSlotID, 2)

        let sourceMobs = try reopened.content.sourceMobs()
        let amaSourceMob = try XCTUnwrap(sourceMobs.first { mob in
            (try? mob.sourceMobDescriptor?.isAAFInstance(named: "MultipleDescriptor")) == true
        })
        let tapeMob = try XCTUnwrap(sourceMobs.first { mob in
            (try? mob.sourceMobDescriptor?.isAAFInstance(named: "ImportDescriptor")) == true
        })

        XCTAssertEqual(try amaSourceMob.comments.value(for: "Video") as? String, "prores")
        XCTAssertEqual(try tapeMob.slots.objects().count, 3)

        let multipleDescriptor = try XCTUnwrap(try amaSourceMob.sourceMobDescriptor)
        XCTAssertEqual(try multipleDescriptor.locator.objects().first?.urlString, QuickTimeMetadata.avidURLString(for: metadata.movieURL))
        let fileDescriptorVector = try XCTUnwrap(multipleDescriptor.get("FileDescriptors") as? AAFStrongReferenceVectorProperty)
        let fileDescriptors = try fileDescriptorVector.objects()
        XCTAssertEqual(fileDescriptors.count, 2)

        let videoDescriptor = try XCTUnwrap(fileDescriptors.first { $0.isAAFInstance(named: "CDCIDescriptor") })
        XCTAssertEqual(try videoDescriptor.fileDescriptorLength, metadata.videoLength)
        XCTAssertEqual(try videoDescriptor.locator.objects().first?.urlString, QuickTimeMetadata.avidURLString(for: metadata.movieURL))

        let audioDescriptor = try XCTUnwrap(fileDescriptors.first { $0.isAAFInstance(named: "PCMDescriptor") })
        XCTAssertEqual(try audioDescriptor.fileDescriptorLength, metadata.audioSampleLength)
        XCTAssertEqual(try audioDescriptor.get("Channels")?.decodedValue() as? UInt32, UInt32(metadata.audioChannels))
    }

    private func createMediaLinkAAF(movieURL: URL, aafURL: URL) throws {
        let file = try AAFFile(url: aafURL, mode: "w")
        let metadata = try QuickTimeMetadata(movieURL: movieURL)

        let sourceMob = try createImportedSourceMob(file: file, metadata: metadata)
        let videoFileMob = try createVideoFileMob(file: file, sourceMob: sourceMob, metadata: metadata)
        let audioFileMob = try createAudioFileMob(file: file, sourceMob: sourceMob, metadata: metadata)
        let masterMob = try createMasterMob(file: file, videoFileMob: videoFileMob, audioFileMob: audioFileMob, metadata: metadata)

        try file.content.mobs.append(videoFileMob)
        try file.content.mobs.append(audioFileMob)
        try file.content.mobs.append(sourceMob)
        try file.content.mobs.append(masterMob)

        try file.close()
    }

    private func createVideoFileMob(file: AAFFile, sourceMob: AAFObject, metadata: QuickTimeMetadata) throws -> AAFObject {
        let mob = try file.create.SourceMob(metadata.name)
        try applyAvidFileMobAttributes(to: mob, metadata: metadata, audioRate: 0, audioLength: 0)

        let clip = try sourceClip(file: file, sourceMob: sourceMob, slotID: 2, mediaKind: "picture", length: metadata.videoLength)
        try appendSequenceSlot(to: mob, slotID: 1, editRate: metadata.videoEditRate, mediaKind: "picture", length: metadata.videoLength, component: clip, physicalTrack: 1)
        try mob.setSourceMobDescriptor(try createVideoDescriptor(file: file, metadata: metadata))
        return mob
    }

    private func createAudioFileMob(file: AAFFile, sourceMob: AAFObject, metadata: QuickTimeMetadata) throws -> AAFObject {
        let mob = try file.create.SourceMob(metadata.name)
        try applyAvidFileMobAttributes(to: mob, metadata: metadata, audioRate: metadata.audioRateNumber, audioLength: metadata.audioSampleLength, physicalTrack: 2)
        try mobAttributeHelper(on: mob).set("__AttributeList", for: "PreservedBinData")

        let clip = try sourceClip(file: file, sourceMob: sourceMob, slotID: 0, mediaKind: "sound", length: metadata.videoLength)
        try clip.get("MonoSourceSlotIDs")?.setDecodedValue([UInt32(3), UInt32(4)])
        try appendSequenceSlot(to: mob, slotID: 2, editRate: metadata.videoEditRate, mediaKind: "sound", length: metadata.videoLength, component: clip, physicalTrack: 2)
        try mob.setSourceMobDescriptor(try createPCMDescriptor(file: file, metadata: metadata))
        return mob
    }

    private func createImportedSourceMob(file: AAFFile, metadata: QuickTimeMetadata) throws -> AAFObject {
        let mob = try file.create.SourceMob(metadata.name)
        try applyImportedSourceAttributes(to: mob, metadata: metadata)

        let timecode = try file.create.Timecode(fps: 24, drop: false, length: metadata.importedSourceLength)
        try timecode.setTimecodeStart(metadata.timecodeStartFrames)
        try appendSequenceSlot(to: mob, slotID: 1, editRate: metadata.videoEditRate, mediaKind: "Timecode", length: metadata.importedSourceLength, component: timecode, physicalTrack: 1, slotName: "TC1")

        let pictureClip = try file.create.SourceClip(start: 0, length: metadata.importedSourceLength, slotID: 0, mediaKind: "picture")
        try appendSequenceSlot(to: mob, slotID: 2, editRate: metadata.videoEditRate, mediaKind: "picture", length: metadata.importedSourceLength, component: pictureClip, physicalTrack: 1)

        for slotID in UInt32(3)...UInt32(4) {
            let soundClip = try file.create.SourceClip(start: 0, length: metadata.importedSourceLength, slotID: 0, mediaKind: "sound")
            try appendSequenceSlot(to: mob, slotID: slotID, editRate: metadata.videoEditRate, mediaKind: "sound", length: metadata.importedSourceLength, component: soundClip, physicalTrack: slotID - 2)
        }

        let descriptor = try file.create.ImportDescriptor()
        try applyAvidContainer(to: descriptor, metadata: metadata)
        try descriptor.locator.append(try createNetworkLocator(file: file, movieURL: metadata.movieURL))
        try mob.setSourceMobDescriptor(descriptor)
        return mob
    }

    private func createMasterMob(file: AAFFile, videoFileMob: AAFObject, audioFileMob: AAFObject, metadata: QuickTimeMetadata) throws -> AAFObject {
        let mob = try file.create.MasterMob(metadata.name + ".Exported.01")
        try mob.get("ConvertFrameRate")?.setDecodedValue(false)
        try applyMasterMobAttributes(to: mob, metadata: metadata)
        try mob.comments.set("QTFF", for: "Video")

        let pictureClip = try sourceClip(file: file, sourceMob: videoFileMob, slotID: 1, mediaKind: "picture", length: metadata.videoLength)
        try appendSequenceSlot(to: mob, slotID: 1, editRate: metadata.videoEditRate, mediaKind: "picture", length: metadata.videoLength, component: pictureClip, physicalTrack: 1)

        for channel in UInt32(1)...UInt32(2) {
            let soundClip = try sourceClip(file: file, sourceMob: audioFileMob, slotID: 2, mediaKind: "sound", length: metadata.videoLength)
            try soundClip.get("ChannelIDs")?.setDecodedValue([channel])
            let slot = try appendSequenceSlot(to: mob, slotID: channel + 1, editRate: metadata.videoEditRate, mediaKind: "sound", length: metadata.videoLength, component: soundClip, physicalTrack: channel)
            if channel == 2 {
                let helper = AAFTaggedValueHelper(try requireTaggedValueVector(on: slot, propertyName: "TimelineMobAttributeList"))
                try helper.set(0, for: "AudioMixerCompMute")
                try helper.set(0, for: "AudioMixerCompSolo")
            }
        }

        return mob
    }

    @discardableResult
    private func appendSequenceSlot(
        to mob: AAFObject,
        slotID: UInt32,
        editRate: Any,
        mediaKind: Any,
        length: Int64,
        component: AAFObject,
        physicalTrack: UInt32,
        slotName: String = ""
    ) throws -> AAFObject {
        guard let file = mob.root else {
            throw AAFError.property("Mob has no root")
        }
        let slot = try mob.createTimelineSlot(editRate, slotID: slotID)
        try slot.setSlotName(slotName)
        try slot.get("PhysicalTrackNumber")?.setDecodedValue(physicalTrack)
        let sequence = try file.create.Sequence(mediaKind: mediaKind, length: length)
        try sequence.components.append(component)
        try slot.setSegment(sequence)
        return slot
    }

    private func sourceClip(file: AAFFile, sourceMob: AAFObject, slotID: UInt32, mediaKind: Any, length: Int64) throws -> AAFObject {
        let mobID = try XCTUnwrap(try sourceMob.mobID)
        return try file.create.SourceClip(start: 0, length: length, mobID: mobID, slotID: slotID, mediaKind: mediaKind)
    }

    private func createVideoDescriptor(file: AAFFile, metadata: QuickTimeMetadata) throws -> AAFObject {
        let descriptor = try file.create.CDCIDescriptor()
        try descriptor.setFileDescriptorLength(metadata.videoLength)
        try descriptor.setSampleRate(metadata.videoEditRate)
        try descriptor.setContainerFormat(QuickTimeMetadata.avidContainerFormat)
        try applyAvidContainer(to: descriptor, metadata: metadata)
        try descriptor.locator.append(try createNetworkLocator(file: file, movieURL: metadata.movieURL))

        try descriptor.get("ComponentWidth")?.setDecodedValue(UInt32(10))
        try descriptor.get("HorizontalSubsampling")?.setDecodedValue(UInt32(2))
        try descriptor.get("VerticalSubsampling")?.setDecodedValue(UInt32(1))
        try descriptor.get("ColorSiting")?.setDecodedValue("CoSiting")
        try descriptor.get("FrameLayout")?.setDecodedValue("FullFrame")
        try descriptor.get("VideoLineMap")?.setDecodedValue([Int32(0), Int32(0)])
        try descriptor.get("ImageAspectRatio")?.setDecodedValue("16/9")
        try descriptor.get("StoredWidth")?.setDecodedValue(UInt32(3_840))
        try descriptor.get("StoredHeight")?.setDecodedValue(UInt32(2_160))
        try descriptor.get("SampledWidth")?.setDecodedValue(UInt32(3_840))
        try descriptor.get("SampledHeight")?.setDecodedValue(UInt32(2_160))
        try descriptor.get("SampledXOffset")?.setDecodedValue(Int32(0))
        try descriptor.get("SampledYOffset")?.setDecodedValue(Int32(0))
        try descriptor.get("DisplayWidth")?.setDecodedValue(UInt32(3_840))
        try descriptor.get("DisplayHeight")?.setDecodedValue(UInt32(2_160))
        try descriptor.get("DisplayXOffset")?.setDecodedValue(Int32(0))
        try descriptor.get("DisplayYOffset")?.setDecodedValue(Int32(0))
        try descriptor.get("BlackReferenceLevel")?.setDecodedValue(UInt32(64))
        try descriptor.get("WhiteReferenceLevel")?.setDecodedValue(UInt32(940))
        try descriptor.get("ColorRange")?.setDecodedValue(UInt32(877))
        try descriptor.get("ImageAlignmentFactor")?.setDecodedValue(UInt32(0))
        try descriptor.get("CodingEquations")?.setDecodedValue("CodingEquations_ITU709")
        try descriptor.get("ColorPrimaries")?.setDecodedValue("ColorPrimaries_ITU709")
        try descriptor.get("TransferCharacteristic")?.setDecodedValue("TransferCharacteristic_ITU709")
        try descriptor.get("Compression")?.setDecodedValue(QuickTimeMetadata.avidProResHQCompression)
        return descriptor
    }

    private func createPCMDescriptor(file: AAFFile, metadata: QuickTimeMetadata) throws -> AAFObject {
        let descriptor = try file.create.PCMDescriptor()
        try descriptor.setFileDescriptorLength(metadata.audioSampleLength)
        try descriptor.setSampleRate(metadata.audioEditRate)
        try descriptor.setContainerFormat(QuickTimeMetadata.avidContainerFormat)
        try applyAvidContainer(to: descriptor, metadata: metadata)
        try descriptor.locator.append(try createNetworkLocator(file: file, movieURL: metadata.movieURL))

        try descriptor.get("DataOffset")?.setDecodedValue(Int32(0))
        try descriptor.get("AudioSamplingRate")?.setDecodedValue(metadata.audioEditRate)
        try descriptor.get("Channels")?.setDecodedValue(UInt32(metadata.audioChannels))
        try descriptor.get("AverageBPS")?.setDecodedValue(UInt32(metadata.audioBytesPerSecond))
        try descriptor.get("QuantizationBits")?.setDecodedValue(UInt32(16))
        try descriptor.get("BlockAlign")?.setDecodedValue(UInt16(metadata.audioBlockAlign))
        try descriptor.get("SequenceOffset")?.setDecodedValue(UInt8(0))
        try descriptor.get("DialNorm")?.setDecodedValue(Int8(27))
        try descriptor.get("AudioRefLevel")?.setDecodedValue(Int8(-20))
        try descriptor.get("ElectroSpatial")?.setDecodedValue("ElectroSpatialFormulation_SingleChannelMode")
        try descriptor.get("Locked")?.setDecodedValue(false)
        return descriptor
    }

    private func applyAvidContainer(to descriptor: AAFObject, metadata: QuickTimeMetadata) throws {
        try descriptor.setMediaContainerGUID(QuickTimeMetadata.avidAMAContainerGUID)
        try descriptor.setContainerHandlerGUID(QuickTimeMetadata.avidAMAContainerHandlerGUID)
    }

    private func createNetworkLocator(file: AAFFile, movieURL: URL) throws -> AAFObject {
        try file.create.NetworkLocator(QuickTimeMetadata.avidURLString(for: movieURL))
    }

    private func applyAvidFileMobAttributes(to mob: AAFObject, metadata: QuickTimeMetadata, audioRate: Int64, audioLength: Int64, physicalTrack: Int64? = nil) throws {
        let helper = try mobAttributeHelper(on: mob)
        try helper.set(2, for: "_VERSION")
        try helper.set(audioRate, for: "_SAVED_AAF_AUDIO_RATE_NUM")
        try helper.set(1, for: "_SAVED_AAF_AUDIO_RATE_DEN")
        try helper.set(audioLength, for: "_SAVED_AAF_AUDIO_LENGTH")
        if let physicalTrack {
            try helper.set(physicalTrack, for: "_SAVED_AAF_PHYSICAL_TRACK_NUMBER")
        }
        try helper.set(metadata.fileModificationUnixTime, for: "_AMA_FILE_DATE_TIME")
        try helper.set(metadata.projectName, for: "_PJ")
    }

    private func applyImportedSourceAttributes(to mob: AAFObject, metadata: QuickTimeMetadata) throws {
        let helper = try mobAttributeHelper(on: mob)
        try helper.set(2, for: "_VERSION")
        try helper.set(metadata.audioRateNumber, for: "_SAVED_AAF_AUDIO_RATE_NUM")
        try helper.set(1, for: "_SAVED_AAF_AUDIO_RATE_DEN")
        try helper.set(0, for: "_SAVED_AAF_AUDIO_LENGTH")
        try helper.set(2, for: "_SAVED_AAF_PHYSICAL_TRACK_NUMBER")
    }

    private func applyMasterMobAttributes(to mob: AAFObject, metadata: QuickTimeMetadata) throws {
        let helper = try mobAttributeHelper(on: mob)
        try helper.set(2, for: "_VERSION")
        try helper.set(metadata.audioRateNumber, for: "_SAVED_AAF_AUDIO_RATE_NUM")
        try helper.set(1, for: "_SAVED_AAF_AUDIO_RATE_DEN")
        try helper.set(metadata.audioSampleLength, for: "_SAVED_AAF_AUDIO_LENGTH")
        try helper.set(1, for: "_IMPORTED_AMA")
        try helper.set("ST:A1A2,", for: "_ORIGINAL_CHANNEL_GROUP_LIST")
        try helper.set(0, for: "_IGNOREALPHA")
        try helper.set(1, for: "_INVERTALPHA")
        try helper.set(1, for: "_SPANNEDUSINGFILLER")
        try helper.set(metadata.projectName, for: "_PJ")
        try helper.set(1, for: "_BOUNDS_REFORMATTING_OPTION")
        try helper.set("ST:A1A2,", for: "_CHANNEL_GROUP_LIST")
        try helper.set("__AttributeList", for: "_ASOUND_FIELD_GROUP_LIST")
    }

    private func mobAttributeHelper(on mob: AAFObject) throws -> AAFTaggedValueHelper {
        AAFTaggedValueHelper(try requireTaggedValueVector(on: mob, propertyName: "MobAttributeList"))
    }

    private func requireTaggedValueVector(on object: AAFObject, propertyName: String) throws -> AAFStrongReferenceVectorProperty {
        guard let property = object.get(propertyName) as? AAFStrongReferenceVectorProperty else {
            throw AAFError.property("Object has no tagged-value vector property \(propertyName)")
        }
        return property
    }

    private func avidAttributeValue(on object: AAFObject, key: String) throws -> Any? {
        try AAFTaggedValueHelper(requireTaggedValueVector(on: object, propertyName: "MobAttributeList")).value(for: key)
    }

    private func int64Value(_ value: Any?) -> Int64? {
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

private struct QuickTimeMetadata {
    let movieURL: URL
    let name: String
    let fileModificationUnixTime: Int64

    let projectName = "TEST_250515"
    let videoEditRate = "24/1"
    let videoLength: Int64 = 2_234
    let importedSourceLength: Int64 = 4_147_200
    let timecodeStartFrames: Int64 = 86_400
    let audioEditRate = "48000"
    let audioRateNumber: Int64 = 48_000
    let audioSampleLength: Int64 = 4_468_000
    let audioChannels = 2
    let audioBlockAlign = 4
    let audioBytesPerSecond = 192_000

    static let baseName = "ARI_Water-Textless_SDR_UHD_24_ProRes-422HQ"
    static let avidContainerFormat = try! AUID("4b464141-000d-4d4f-060e-2b34010101ff")
    static let avidAMAContainerGUID = try! AUID("87a0584d-cafa-41f5-9a68-f0cadefdbb71")
    static let avidAMAContainerHandlerGUID = try! AUID("3c06dc73-0276-4c4c-ba3f-3f47120cd1e9")
    static let avidProResHQCompression = try! AUID("04010202-0306-0400-060e-2b340401010d")

    init(movieURL: URL) throws {
        self.movieURL = movieURL
        self.name = movieURL.deletingPathExtension().lastPathComponent
        let attributes = try FileManager.default.attributesOfItem(atPath: movieURL.path)
        let modificationDate = try XCTUnwrap(attributes[.modificationDate] as? Date)
        self.fileModificationUnixTime = Int64(modificationDate.timeIntervalSince1970)
    }

    static func avidURLString(for movieURL: URL) -> String {
        var path = movieURL.path
        if path.hasPrefix("/Volumes/") {
            path.removeFirst("/Volumes".count)
        }
        let encodedPath = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        return "file://\(encodedPath)"
    }
}
