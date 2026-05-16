import Foundation
import XCTest
import swiftaaf_Framework

final class AAFMXFSequenceWriterTests: XCTestCase {
    private let sampleOP1AMXFPath = "/Volumes/HP_SSD_FX900_Pro /testj2k/ARI_Water-Textless_SDR_UHD_24_ProRes-422HQ.2f.OP-1A.180.mxf"
    private let sampleOP1ASourceMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.13000000.e38c8f67.0dd54044.8306d40b.9033df84"
    private let sampleOP1AMasterMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.13000000.e8823a00.62194c23.a5253718.60721a27"
    private let sampleOP1ACompression = "04010202-0301-0312-060e-2b3404010107"
    private let waterOP1AMXFPath = "/Volumes/HP_SSD_FX900_Pro /DLB_Water/ARI_Water-Textless_SDR_UHD_24_ProRes-422HQ.OP1a.mxf"
    private let waterOP1ASourceMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.13a48e95.52947134.9ca48e95.00529471.349ca401"
    private let waterOP1AMasterMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.13a48e95.52947134.9ca48e95.00529471.349ca400"
    private let waterOP1ACompression = "04010202-0306-0400-060e-2b340401010d"
    private let ffOPAtomVideoPath = "/Volumes/HP_SSD_FX900_Pro /DLB_Water/SwiftAAF_FFOPAtom_v.mxf"
    private let ffOPAtomAudio1Path = "/Volumes/HP_SSD_FX900_Pro /DLB_Water/SwiftAAF_FFOPAtom_a1.mxf"
    private let ffOPAtomAudio2Path = "/Volumes/HP_SSD_FX900_Pro /DLB_Water/SwiftAAF_FFOPAtom_a2.mxf"
    private let ffOPAtomVideoSourceMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.13e90f82.52947134.d2e90f82.00529471.34d2e901"
    private let ffOPAtomVideoMasterMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.13e90f82.52947134.d2e90f82.00529471.34d2e900"
    private let ffOPAtomAudio1SourceMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.13af6809.52947134.03af6809.00529471.3403af01"
    private let ffOPAtomAudio1MasterMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.13af6809.52947134.03af6809.00529471.3403af00"
    private let ffOPAtomAudio2SourceMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.13a19645.52947134.a6a19645.00529471.34a6a101"
    private let ffOPAtomAudio2MasterMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.13a19645.52947134.a6a19645.00529471.34a6a100"
    private let avidOPAtomRoot = "/Volumes/HP_SSD_FX900_Pro /DLB_Water"
    private var avidOPAtomVideoPath: String { avidOPAtomRoot + "/SwiftAAF_MC_OPAtom_v.mxf" }
    private var avidOPAtomAudio1Path: String { avidOPAtomRoot + "/SwiftAAF_MC_OPAtom_a1.mxf" }
    private var avidOPAtomAudio2Path: String { avidOPAtomRoot + "/SwiftAAF_MC_OPAtom_a2.mxf" }
    private let avidOPAtomVideoSourceMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.1373e3fa.52947134.c573e3fa.00529471.34c57301"
    private let avidOPAtomVideoMasterMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.1373e3fa.52947134.c573e3fa.00529471.34c57300"
    private let avidOPAtomAudio1SourceMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.130dacf6.52947134.570dacf6.00529471.34570d01"
    private let avidOPAtomAudio1MasterMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.130dacf6.52947134.570dacf6.00529471.34570d00"
    private let avidOPAtomAudio2SourceMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.13d9671b.52947134.bad9671b.00529471.34bad901"
    private let avidOPAtomAudio2MasterMobID = "urn:smpte:umid:060a2b34.01010105.01010d00.13d9671b.52947134.bad9671b.00529471.34bad900"
    private let mainEncoderOPAtomRoot = "/Volumes/HP_SSD_FX900_Pro /DLB_Water/SwiftAAF_MC_OPAtom_Retry_20260516"
    private let mainEncoderOPAtomBaseName = "ARI_Water-Textless_SDR_UHD_24_ProRes-422HQ"
    private var mainEncoderOPAtomVideoPath: String { mainEncoderOPAtomRoot + "/" + mainEncoderOPAtomBaseName + "_v.mxf" }
    private var mainEncoderOPAtomAudio1Path: String { mainEncoderOPAtomRoot + "/" + mainEncoderOPAtomBaseName + "_a1.mxf" }
    private var mainEncoderOPAtomAudio2Path: String { mainEncoderOPAtomRoot + "/" + mainEncoderOPAtomBaseName + "_a2.mxf" }
    private let mainEncoderOPAtomVideoSourceMobID = "urn:smpte:umid:060a2b34.01010105.01010d12.13000000.7b2e8bf7.e9f547f9.a74c5a21.a2340dfd"
    private let mainEncoderOPAtomVideoMasterMobID = "urn:smpte:umid:060a2b34.01010105.01010d12.13000000.f3f27dae.2a41462e.b50ea2f7.b67c6ba7"
    private let mainEncoderOPAtomAudio1SourceMobID = "urn:smpte:umid:060a2b34.01010105.01010d12.13000000.0f39f694.9ef544b5.abdb2fcf.a5bf377a"
    private let mainEncoderOPAtomAudio1MasterMobID = "urn:smpte:umid:060a2b34.01010105.01010d12.13000000.4ee58aa4.eed74546.af572abe.1502ca80"
    private let mainEncoderOPAtomAudio2SourceMobID = "urn:smpte:umid:060a2b34.01010105.01010d12.13000000.94a78278.769d4e84.9efbc31a.9b2ebb78"
    private let mainEncoderOPAtomAudio2MasterMobID = "urn:smpte:umid:060a2b34.01010105.01010d12.13000000.4f2f729b.661440eb.912b6b12.e711bd4a"

    func testOP1AWriterCreatesMediaComposerSequenceShape() throws {
        let url = makeTempURL("op1a_sequence_writer.aaf")
        let sourceMobID = try MobID(sampleOP1ASourceMobID)
        let masterMobID = try MobID(sampleOP1AMasterMobID)
        let clip = try makeSampleOP1AClip(audioTracks: [
            AAFLinkedMXFAudioTrack(
                mxfPath: "",
                sourceMobID: MobID.new(),
                lengthSamples: 4_000,
                sampleRate: 48_000,
                channelCount: 1,
                quantizationBits: 24,
                slotName: "Sound Track"
            )
        ])

        try AAFMXFSequenceWriter().write(
            clips: [clip],
            to: url,
            options: AAFMXFSequenceWriterOptions(sequenceName: "SwiftAAF OP1A Sequence")
        )

        let reopened = try AAFFile(url: url)
        XCTAssertFalse(try reopened.content.contains("EssenceData", allKeys: false))
        XCTAssertEqual(try reopened.content.sourceMobs().count, 1)
        XCTAssertEqual(try reopened.content.masterMobs().count, 1)
        XCTAssertEqual(try reopened.content.compositionMobs().count, 1)

        let composition = try XCTUnwrap(try reopened.content.compositionMobs().first)
        XCTAssertEqual(try composition.mobUsage, "Usage_TopLevel")
        XCTAssertEqual(try composition.mobName, "SwiftAAF OP1A Sequence")
        XCTAssertEqual(try composition.slots.objects().count, 3)

        let videoSequence = try XCTUnwrap(try composition.slot(at: 2).segment)
        let videoClip = try XCTUnwrap(try videoSequence.components.objects().first)
        XCTAssertEqual(try videoClip.sourceMobID, masterMobID)
        XCTAssertEqual(try videoClip.sourceSlotID, 2)

        let audioSequence = try XCTUnwrap(try composition.slot(at: 3).segment)
        let audioClip = try XCTUnwrap(try audioSequence.components.objects().first)
        XCTAssertEqual(try audioClip.sourceMobID, masterMobID)
        XCTAssertEqual(try audioClip.sourceSlotID, 3)

        let sourceMob = try XCTUnwrap(try reopened.content.mob(for: sourceMobID))
        let descriptor = try XCTUnwrap(try sourceMob.sourceMobDescriptor)
        XCTAssertTrue(descriptor.isAAFInstance(named: "MultipleDescriptor"))
        XCTAssertEqual(try descriptor.fileDescriptorLength, 2)
        XCTAssertEqual(try descriptor.sampleRate, try AAFRational("24/1"))
        XCTAssertEqual(try descriptor.mediaContainerGUID, try AUID("60eb8921-2a02-4406-891c-d9b6a6ae0645"))
        XCTAssertEqual(try descriptor.locator.objects().first?.urlString, "file://" + sampleOP1AMXFPath)

        let fileDescriptorVector = try XCTUnwrap(descriptor.get("FileDescriptors") as? AAFStrongReferenceVectorProperty)
        let fileDescriptors = try fileDescriptorVector.objects()
        XCTAssertEqual(fileDescriptors.count, 2)
        XCTAssertTrue(fileDescriptors[0].isAAFInstance(named: "RGBADescriptor"))
        XCTAssertTrue(fileDescriptors[1].isAAFInstance(named: "PCMDescriptor"))
        XCTAssertEqual(try fileDescriptors[0].get("LinkedSlotID")?.decodedValue() as? UInt32, 2)
        XCTAssertEqual(try fileDescriptors[1].get("LinkedSlotID")?.decodedValue() as? UInt32, 3)
        XCTAssertEqual(try fileDescriptors[1].locator.objects().first?.urlString, "file://" + sampleOP1AMXFPath)
    }

    func testGenerateMediaComposerValidationAAFForSampleMXF() throws {
        guard FileManager.default.fileExists(atPath: waterOP1AMXFPath) else {
            throw XCTSkip("Sample MXF is not available at \(waterOP1AMXFPath)")
        }

        let outputURL = waterValidationAAFURL()
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        try AAFMXFSequenceWriter().write(
            clips: [try makeWaterOP1AClip()],
            to: outputURL,
            options: AAFMXFSequenceWriterOptions(sequenceName: "SwiftAAF Media Composer OP1A Sequence")
        )

        XCTAssertTrue(FileManager.default.fileExists(atPath: outputURL.path))
        let reopened = try AAFFile(url: outputURL)
        XCTAssertFalse(try reopened.content.contains("EssenceData", allKeys: false))
        let composition = try XCTUnwrap(try reopened.content.compositionMobs().first)
        XCTAssertEqual(try composition.mobUsage, "Usage_TopLevel")
        XCTAssertEqual(try composition.mobName, "SwiftAAF Media Composer OP1A Sequence")
        XCTAssertEqual(try composition.slot(at: 2).slotName, "V1")
        XCTAssertEqual(try composition.slot(at: 3).slotName, "A1")
        XCTAssertEqual(try composition.slot(at: 2).slotLength, 2_234)
        XCTAssertEqual(try composition.slot(at: 3).slotLength, 2_234)
        XCTAssertEqual(try composition.slot(at: 3).editRate, try AAFRational("24/1"))

        let sourceMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(waterOP1ASourceMobID)))
        XCTAssertEqual(try sourceMob.slot(at: 3).slotLength, 2_234)
        XCTAssertEqual(try sourceMob.slot(at: 3).editRate, try AAFRational("24/1"))
        let multipleDescriptor = try XCTUnwrap(try sourceMob.sourceMobDescriptor)
        let fileDescriptorVector = try XCTUnwrap(multipleDescriptor.get("FileDescriptors") as? AAFStrongReferenceVectorProperty)
        let audioDescriptor = try XCTUnwrap(try fileDescriptorVector.objects().first { $0.isAAFInstance(named: "PCMDescriptor") })
        XCTAssertEqual(try audioDescriptor.fileDescriptorLength, 4_468_000)
        XCTAssertEqual(try audioDescriptor.sampleRate, try AAFRational("48000/1"))
        XCTAssertEqual(try audioDescriptor.get("Channels")?.decodedValue() as? UInt32, 2)
        XCTAssertEqual(try audioDescriptor.get("QuantizationBits")?.decodedValue() as? UInt32, 16)
    }

    func testGenerateMediaComposerValidationAAFForFFmpegOPAtomMXFs() throws {
        guard FileManager.default.fileExists(atPath: ffOPAtomVideoPath),
              FileManager.default.fileExists(atPath: ffOPAtomAudio1Path),
              FileManager.default.fileExists(atPath: ffOPAtomAudio2Path) else {
            throw XCTSkip("FFmpeg OP-Atom validation MXFs are not available")
        }

        let outputURL = ffOPAtomValidationAAFURL()
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        try AAFMXFSequenceWriter().write(
            clips: [try makeFFOPAtomClip()],
            to: outputURL,
            options: AAFMXFSequenceWriterOptions(sequenceName: "SwiftAAF Media Composer OPAtom Sequence")
        )

        XCTAssertTrue(FileManager.default.fileExists(atPath: outputURL.path))
        let reopened = try AAFFile(url: outputURL)
        XCTAssertFalse(try reopened.content.contains("EssenceData", allKeys: false))
        XCTAssertEqual(try reopened.content.sourceMobs().count, 3)
        XCTAssertEqual(try reopened.content.masterMobs().count, 3)

        let composition = try XCTUnwrap(try reopened.content.compositionMobs().first)
        XCTAssertEqual(try composition.mobName, "SwiftAAF Media Composer OPAtom Sequence")
        XCTAssertEqual(try composition.slots.objects().count, 4)
        XCTAssertEqual(try composition.slot(at: 2).slotName, "V1")
        XCTAssertEqual(try composition.slot(at: 3).slotName, "A1")
        XCTAssertEqual(try composition.slot(at: 4).slotName, "A2")
        XCTAssertEqual(try composition.slot(at: 2).slotLength, 2_234)
        XCTAssertEqual(try composition.slot(at: 3).slotLength, 4_468_000)
        XCTAssertEqual(try composition.slot(at: 4).slotLength, 4_468_000)
        XCTAssertEqual(try composition.slot(at: 3).editRate, try AAFRational("48000/1"))
        XCTAssertEqual(try composition.slot(at: 4).editRate, try AAFRational("48000/1"))

        let videoMasterMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(ffOPAtomVideoMasterMobID)))
        XCTAssertEqual(try videoMasterMob.slots.objects().count, 2)
        XCTAssertEqual(try videoMasterMob.slot(at: 1).slotName, "")
        XCTAssertEqual(try videoMasterMob.slot(at: 2).slotName, "")
        let audio1MasterMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(ffOPAtomAudio1MasterMobID)))
        XCTAssertEqual(try audio1MasterMob.slot(at: 2).slotName, "")
        let audio2MasterMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(ffOPAtomAudio2MasterMobID)))
        XCTAssertEqual(try audio2MasterMob.slot(at: 2).slotName, "")

        let videoClip = try XCTUnwrap(try composition.slot(at: 2).segment?.components.objects().first)
        XCTAssertEqual(try videoClip.sourceMobID, try videoMasterMob.mobID)
        XCTAssertEqual(try videoClip.sourceSlotID, 2)
        let audio2Clip = try XCTUnwrap(try composition.slot(at: 4).segment?.components.objects().first)
        XCTAssertEqual(try audio2Clip.sourceMobID, try audio2MasterMob.mobID)
        XCTAssertEqual(try audio2Clip.sourceSlotID, 2)

        let videoSourceMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(ffOPAtomVideoSourceMobID)))
        XCTAssertEqual(try videoSourceMob.sourceMobDescriptor?.locator.objects().first?.urlString, "file://" + ffOPAtomVideoPath)
        let audioSourceMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(ffOPAtomAudio1SourceMobID)))
        let audioDescriptor = try XCTUnwrap(try audioSourceMob.sourceMobDescriptor)
        XCTAssertEqual(try audioDescriptor.fileDescriptorLength, 4_468_000)
        XCTAssertEqual(try audioDescriptor.get("Channels")?.decodedValue() as? UInt32, 1)
        XCTAssertEqual(try audioDescriptor.get("QuantizationBits")?.decodedValue() as? UInt32, 24)
    }

    func testGenerateMediaComposerValidationAAFForAvidOPAtomMXFs() throws {
        guard FileManager.default.fileExists(atPath: avidOPAtomVideoPath),
              FileManager.default.fileExists(atPath: avidOPAtomAudio1Path),
              FileManager.default.fileExists(atPath: avidOPAtomAudio2Path) else {
            throw XCTSkip("Avid OP-Atom validation MXFs are not available")
        }

        let outputURL = avidOPAtomValidationAAFURL()
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        try AAFMXFSequenceWriter().write(
            clips: [try makeAvidOPAtomClip()],
            to: outputURL,
            options: AAFMXFSequenceWriterOptions(sequenceName: "SwiftAAF Media Composer OPAtom Sequence")
        )

        XCTAssertTrue(FileManager.default.fileExists(atPath: outputURL.path))
        let reopened = try AAFFile(url: outputURL)
        XCTAssertFalse(try reopened.content.contains("EssenceData", allKeys: false))

        let composition = try XCTUnwrap(try reopened.content.compositionMobs().first)
        XCTAssertEqual(try composition.mobUsage, "Usage_TopLevel")
        XCTAssertEqual(try composition.slot(at: 1).slotName, "TC1")
        XCTAssertEqual(try composition.slot(at: 2).slotName, "V1")
        XCTAssertEqual(try composition.slot(at: 3).slotName, "A1")
        XCTAssertEqual(try composition.slot(at: 4).slotName, "A2")
        XCTAssertEqual(try composition.slot(at: 2).slotLength, 2_234)
        XCTAssertEqual(try composition.slot(at: 3).slotLength, 4_469_760)
        XCTAssertEqual(try composition.slot(at: 4).slotLength, 4_469_760)

        XCTAssertEqual(try reopened.content.masterMobs().count, 3)
        let videoMasterMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(avidOPAtomVideoMasterMobID)))
        XCTAssertEqual(try videoMasterMob.slots.objects().count, 2)
        XCTAssertEqual(try videoMasterMob.slot(at: 1).slotName, "")
        XCTAssertEqual(try videoMasterMob.slot(at: 2).slotName, "")
        let audio1MasterMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(avidOPAtomAudio1MasterMobID)))
        XCTAssertEqual(try audio1MasterMob.slots.objects().count, 2)
        XCTAssertEqual(try audio1MasterMob.slot(at: 1).slotName, "")
        XCTAssertEqual(try audio1MasterMob.slot(at: 1).slotLength, 2_328)
        XCTAssertEqual(try audio1MasterMob.slot(at: 1).editRate, try AAFRational("25/1"))
        XCTAssertEqual(try audio1MasterMob.slot(at: 2).slotName, "")
        XCTAssertEqual(try audio1MasterMob.slot(at: 2).slotLength, 4_469_760)
        let audio2MasterMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(avidOPAtomAudio2MasterMobID)))
        XCTAssertEqual(try audio2MasterMob.slots.objects().count, 2)
        XCTAssertEqual(try audio2MasterMob.slot(at: 2).slotName, "")
        XCTAssertEqual(try audio2MasterMob.slot(at: 2).slotLength, 4_469_760)

        let videoClip = try XCTUnwrap(try composition.slot(at: 2).segment?.components.objects().first)
        XCTAssertEqual(try videoClip.sourceMobID, try videoMasterMob.mobID)
        XCTAssertEqual(try videoClip.sourceSlotID, 2)
        let audio1Clip = try XCTUnwrap(try composition.slot(at: 3).segment?.components.objects().first)
        XCTAssertEqual(try audio1Clip.sourceMobID, try audio1MasterMob.mobID)
        XCTAssertEqual(try audio1Clip.sourceSlotID, 2)
        let audio2Clip = try XCTUnwrap(try composition.slot(at: 4).segment?.components.objects().first)
        XCTAssertEqual(try audio2Clip.sourceMobID, try audio2MasterMob.mobID)
        XCTAssertEqual(try audio2Clip.sourceSlotID, 2)

        let videoSourceMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(avidOPAtomVideoSourceMobID)))
        XCTAssertEqual(try videoSourceMob.slot(at: 1).get("PhysicalTrackNumber")?.decodedValue() as? UInt32, 0)
        XCTAssertEqual(try videoSourceMob.slot(at: 2).get("PhysicalTrackNumber")?.decodedValue() as? UInt32, 352_392_960)
        let videoDescriptor = try XCTUnwrap(try videoSourceMob.sourceMobDescriptor)
        XCTAssertEqual(try videoDescriptor.locator.objects().first?.urlString, "file://" + avidOPAtomVideoPath)
        XCTAssertEqual(try videoDescriptor.mediaContainerGUID, try AUID("60eb8921-2a02-4406-891c-d9b6a6ae0645"))
        let audioSourceMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(avidOPAtomAudio1SourceMobID)))
        XCTAssertEqual(try audioSourceMob.slot(at: 1).slotLength, 2_328)
        XCTAssertEqual(try audioSourceMob.slot(at: 1).editRate, try AAFRational("25/1"))
        XCTAssertEqual(try audioSourceMob.slot(at: 1).get("PhysicalTrackNumber")?.decodedValue() as? UInt32, 0)
        XCTAssertEqual(try audioSourceMob.slot(at: 2).slotLength, 4_469_760)
        XCTAssertEqual(try audioSourceMob.slot(at: 2).get("PhysicalTrackNumber")?.decodedValue() as? UInt32, 369_164_544)
        let audioDescriptor = try XCTUnwrap(try audioSourceMob.sourceMobDescriptor)
        XCTAssertEqual(try audioDescriptor.fileDescriptorLength, 4_469_760)
        XCTAssertEqual(try audioDescriptor.locator.objects().first?.urlString, "file://" + avidOPAtomAudio1Path)
        XCTAssertEqual(try audioDescriptor.locator.objects().map { try $0.urlString }, [
            "file://" + avidOPAtomAudio1Path,
            "file://" + avidOPAtomAudio1Path
        ])
        XCTAssertFalse(audioDescriptor.contains("ContainerFormat", allKeys: false))
    }

    func testGenerateMediaComposerValidationAAFForMainEncoderOPAtomMXFs() throws {
        guard FileManager.default.fileExists(atPath: mainEncoderOPAtomVideoPath),
              FileManager.default.fileExists(atPath: mainEncoderOPAtomAudio1Path),
              FileManager.default.fileExists(atPath: mainEncoderOPAtomAudio2Path) else {
            throw XCTSkip("Main encoder OP-Atom validation MXFs are not available")
        }

        let outputURL = mainEncoderOPAtomValidationAAFURL()
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        try AAFMXFSequenceWriter().write(
            clips: [try makeMainEncoderOPAtomClip()],
            to: outputURL,
            options: AAFMXFSequenceWriterOptions(sequenceName: "SwiftAAF Main Encoder OPAtom Sequence")
        )

        XCTAssertTrue(FileManager.default.fileExists(atPath: outputURL.path))
        let reopened = try AAFFile(url: outputURL)
        XCTAssertFalse(try reopened.content.contains("EssenceData", allKeys: false))

        let composition = try XCTUnwrap(try reopened.content.compositionMobs().first)
        XCTAssertEqual(try composition.mobUsage, "Usage_TopLevel")
        XCTAssertEqual(try composition.mobName, "SwiftAAF Main Encoder OPAtom Sequence")
        XCTAssertEqual(try composition.slot(at: 1).slotLength, 2_234)
        XCTAssertEqual(try composition.slot(at: 2).slotLength, 2_234)
        XCTAssertEqual(try composition.slot(at: 3).slotLength, 4_468_000)
        XCTAssertEqual(try composition.slot(at: 4).slotLength, 4_468_000)
        XCTAssertEqual(try composition.slot(at: 3).editRate, try AAFRational("48000/1"))

        let videoMasterMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(mainEncoderOPAtomVideoMasterMobID)))
        let audio1MasterMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(mainEncoderOPAtomAudio1MasterMobID)))
        let videoClip = try XCTUnwrap(try composition.slot(at: 2).segment?.components.objects().first)
        let audio1Clip = try XCTUnwrap(try composition.slot(at: 3).segment?.components.objects().first)
        XCTAssertEqual(try videoClip.sourceMobID, try videoMasterMob.mobID)
        XCTAssertEqual(try videoClip.sourceSlotID, 2)
        XCTAssertEqual(try audio1Clip.sourceMobID, try audio1MasterMob.mobID)
        XCTAssertEqual(try audio1Clip.sourceSlotID, 2)

        let videoSourceMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(mainEncoderOPAtomVideoSourceMobID)))
        XCTAssertEqual(try videoSourceMob.mobName, mainEncoderOPAtomBaseName + "_v")
        XCTAssertEqual(try videoSourceMob.slot(at: 2).slotLength, 2_234)
        let videoDescriptor = try XCTUnwrap(try videoSourceMob.sourceMobDescriptor)
        XCTAssertEqual(try videoDescriptor.fileDescriptorLength, 2_234)
        XCTAssertEqual(try videoDescriptor.locator.objects().first?.urlString, "file://" + mainEncoderOPAtomVideoPath)

        let audioSourceMob = try XCTUnwrap(try reopened.content.mob(for: try MobID(mainEncoderOPAtomAudio1SourceMobID)))
        XCTAssertEqual(try audioSourceMob.mobName, mainEncoderOPAtomBaseName + "_a1")
        XCTAssertEqual(try audioSourceMob.slot(at: 1).slotLength, 2_234)
        XCTAssertEqual(try audioSourceMob.slot(at: 1).editRate, try AAFRational("24/1"))
        XCTAssertEqual(try audioSourceMob.slot(at: 2).slotLength, 4_468_000)
        let audioDescriptor = try XCTUnwrap(try audioSourceMob.sourceMobDescriptor)
        XCTAssertEqual(try audioDescriptor.fileDescriptorLength, 4_468_000)
        XCTAssertEqual(try audioDescriptor.locator.objects().map { try $0.urlString }, [
            "file://" + mainEncoderOPAtomAudio1Path,
            "file://" + mainEncoderOPAtomAudio1Path
        ])
        XCTAssertFalse(audioDescriptor.contains("ContainerFormat", allKeys: false))
    }

    private func makeSampleOP1AClip(audioTracks: [AAFLinkedMXFAudioTrack] = []) throws -> AAFLinkedMXFClip {
        AAFLinkedMXFClip(
            name: "ARI_Water-Textless_SDR_UHD_24_ProRes-422HQ.2f.OP-1A.180",
            operation: .op1a,
            videoMXFPath: sampleOP1AMXFPath,
            videoSourceMobID: try MobID(sampleOP1ASourceMobID),
            videoMasterMobID: try MobID(sampleOP1AMasterMobID),
            videoDescriptorKind: .rgba,
            videoCompression: try AUID(sampleOP1ACompression),
            width: 3_840,
            height: 2_160,
            durationFrames: 2,
            editRate: try AAFRational("24/1"),
            isDropFrame: false,
            startTimecode: "00:00:00:00",
            audioTracks: audioTracks
        )
    }

    private func validationAAFURL() -> URL {
        URL(fileURLWithPath: sampleOP1AMXFPath)
            .deletingPathExtension()
            .deletingLastPathComponent()
            .appendingPathComponent("ARI_Water-Textless_SDR_UHD_24_ProRes-422HQ.2f.OP-1A.180.swiftAAF.sequence.aaf")
    }

    private func makeWaterOP1AClip() throws -> AAFLinkedMXFClip {
        AAFLinkedMXFClip(
            name: "ARI_Water-Textless_SDR_UHD_24_ProRes-422HQ.OP1a",
            operation: .op1a,
            videoMXFPath: waterOP1AMXFPath,
            videoSourceMobID: try MobID(waterOP1ASourceMobID),
            videoMasterMobID: try MobID(waterOP1AMasterMobID),
            videoDescriptorKind: .cdci,
            videoCompression: try AUID(waterOP1ACompression),
            width: 3_840,
            height: 2_160,
            durationFrames: 2_234,
            editRate: try AAFRational("24/1"),
            isDropFrame: false,
            startTimecode: "01:00:00:00",
            audioTracks: [
                AAFLinkedMXFAudioTrack(
                    mxfPath: "",
                    sourceMobID: try MobID(waterOP1ASourceMobID),
                    lengthSamples: 4_468_000,
                    sampleRate: 48_000,
                    channelCount: 2,
                    quantizationBits: 16,
                    blockAlign: 4,
                    averageBytesPerSecond: 192_000,
                    slotName: "Sound Track"
                )
            ]
        )
    }

    private func waterValidationAAFURL() -> URL {
        URL(fileURLWithPath: waterOP1AMXFPath)
            .deletingPathExtension()
            .deletingLastPathComponent()
            .appendingPathComponent("ARI_Water-Textless_SDR_UHD_24_ProRes-422HQ.OP1a.swiftAAF.sequence.aaf")
    }

    private func makeFFOPAtomClip() throws -> AAFLinkedMXFClip {
        AAFLinkedMXFClip(
            name: "SwiftAAF_FFOPAtom",
            operation: .opAtom,
            videoMXFPath: ffOPAtomVideoPath,
            videoSourceMobID: try MobID(ffOPAtomVideoSourceMobID),
            videoMasterMobID: try MobID(ffOPAtomVideoMasterMobID),
            videoDescriptorKind: .cdci,
            videoCompression: try AUID(waterOP1ACompression),
            width: 3_840,
            height: 2_160,
            durationFrames: 2_234,
            editRate: try AAFRational("24/1"),
            isDropFrame: false,
            startTimecode: "01:00:00:00",
            audioTracks: [
                AAFLinkedMXFAudioTrack(
                    mxfPath: ffOPAtomAudio1Path,
                    sourceMobID: try MobID(ffOPAtomAudio1SourceMobID),
                    masterMobID: try MobID(ffOPAtomAudio1MasterMobID),
                    lengthSamples: 4_468_000,
                    sampleRate: 48_000,
                    channelCount: 1,
                    quantizationBits: 24,
                    blockAlign: 3,
                    averageBytesPerSecond: 144_000,
                    slotName: "Sound Track"
                ),
                AAFLinkedMXFAudioTrack(
                    mxfPath: ffOPAtomAudio2Path,
                    sourceMobID: try MobID(ffOPAtomAudio2SourceMobID),
                    masterMobID: try MobID(ffOPAtomAudio2MasterMobID),
                    lengthSamples: 4_468_000,
                    sampleRate: 48_000,
                    channelCount: 1,
                    quantizationBits: 24,
                    blockAlign: 3,
                    averageBytesPerSecond: 144_000,
                    slotName: "Sound Track"
                )
            ]
        )
    }

    private func ffOPAtomValidationAAFURL() -> URL {
        URL(fileURLWithPath: ffOPAtomVideoPath)
            .deletingLastPathComponent()
            .appendingPathComponent("SwiftAAF_FFOPAtom.swiftAAF.sequence.aaf")
    }

    private func makeAvidOPAtomClip() throws -> AAFLinkedMXFClip {
        AAFLinkedMXFClip(
            name: "ARI_Water-Textless_SDR_UHD_24_ProRes-422HQ",
            operation: .opAtom,
            videoMXFPath: avidOPAtomVideoPath,
            videoSourceMobID: try MobID(avidOPAtomVideoSourceMobID),
            videoMasterMobID: try MobID(avidOPAtomVideoMasterMobID),
            videoPhysicalTrackNumber: 352_392_960,
            videoDescriptorKind: .cdci,
            videoCompression: try AUID(waterOP1ACompression),
            width: 3_840,
            height: 2_160,
            durationFrames: 2_234,
            editRate: try AAFRational("24/1"),
            isDropFrame: false,
            startTimecode: "01:00:00:00",
            audioTracks: [
                AAFLinkedMXFAudioTrack(
                    mxfPath: avidOPAtomAudio1Path,
                    sourceMobID: try MobID(avidOPAtomAudio1SourceMobID),
                    masterMobID: try MobID(avidOPAtomAudio1MasterMobID),
                    lengthSamples: 4_468_000,
                    fileLengthSamples: 4_469_760,
                    physicalTrackNumber: 369_164_544,
                    sampleRate: 48_000,
                    channelCount: 1,
                    quantizationBits: 24,
                    blockAlign: 3,
                    averageBytesPerSecond: 144_000,
                    timecodeEditRate: try AAFRational("25/1"),
                    timecodeLengthFrames: 2_328,
                    slotName: "Sound Track"
                ),
                AAFLinkedMXFAudioTrack(
                    mxfPath: avidOPAtomAudio2Path,
                    sourceMobID: try MobID(avidOPAtomAudio2SourceMobID),
                    masterMobID: try MobID(avidOPAtomAudio2MasterMobID),
                    lengthSamples: 4_468_000,
                    fileLengthSamples: 4_469_760,
                    physicalTrackNumber: 369_164_544,
                    sampleRate: 48_000,
                    channelCount: 1,
                    quantizationBits: 24,
                    blockAlign: 3,
                    averageBytesPerSecond: 144_000,
                    timecodeEditRate: try AAFRational("25/1"),
                    timecodeLengthFrames: 2_328,
                    slotName: "Sound Track"
                )
            ]
        )
    }

    private func avidOPAtomValidationAAFURL() -> URL {
        URL(fileURLWithPath: "/Volumes/HP_SSD_FX900_Pro /DLB_Water")
            .appendingPathComponent("SwiftAAF_MC_OPAtom_Enc.swiftAAF.sequence.aaf")
    }

    private func makeMainEncoderOPAtomClip() throws -> AAFLinkedMXFClip {
        AAFLinkedMXFClip(
            name: mainEncoderOPAtomBaseName,
            operation: .opAtom,
            videoMXFPath: mainEncoderOPAtomVideoPath,
            videoSourceMobID: try MobID(mainEncoderOPAtomVideoSourceMobID),
            videoMasterMobID: try MobID(mainEncoderOPAtomVideoMasterMobID),
            videoSourceMobName: mainEncoderOPAtomBaseName + "_v",
            videoPhysicalTrackNumber: 352_392_960,
            videoDescriptorLength: 2_234,
            videoDescriptorKind: .cdci,
            videoCompression: try AUID(waterOP1ACompression),
            width: 3_840,
            height: 2_160,
            durationFrames: 2_234,
            editRate: try AAFRational("24/1"),
            isDropFrame: false,
            startTimecode: "01:00:00:00",
            audioTracks: [
                AAFLinkedMXFAudioTrack(
                    mxfPath: mainEncoderOPAtomAudio1Path,
                    sourceMobID: try MobID(mainEncoderOPAtomAudio1SourceMobID),
                    masterMobID: try MobID(mainEncoderOPAtomAudio1MasterMobID),
                    sourceMobName: mainEncoderOPAtomBaseName + "_a1",
                    lengthSamples: 4_468_000,
                    fileLengthSamples: 4_468_000,
                    physicalTrackNumber: 369_164_544,
                    sampleRate: 48_000,
                    channelCount: 1,
                    quantizationBits: 24,
                    blockAlign: 3,
                    averageBytesPerSecond: 144_000,
                    timecodeEditRate: try AAFRational("24/1"),
                    timecodeLengthFrames: 2_234,
                    slotName: "Audio"
                ),
                AAFLinkedMXFAudioTrack(
                    mxfPath: mainEncoderOPAtomAudio2Path,
                    sourceMobID: try MobID(mainEncoderOPAtomAudio2SourceMobID),
                    masterMobID: try MobID(mainEncoderOPAtomAudio2MasterMobID),
                    sourceMobName: mainEncoderOPAtomBaseName + "_a2",
                    lengthSamples: 4_468_000,
                    fileLengthSamples: 4_468_000,
                    physicalTrackNumber: 369_164_544,
                    sampleRate: 48_000,
                    channelCount: 1,
                    quantizationBits: 24,
                    blockAlign: 3,
                    averageBytesPerSecond: 144_000,
                    timecodeEditRate: try AAFRational("24/1"),
                    timecodeLengthFrames: 2_234,
                    slotName: "Audio"
                )
            ]
        )
    }

    private func mainEncoderOPAtomValidationAAFURL() -> URL {
        URL(fileURLWithPath: mainEncoderOPAtomRoot)
            .appendingPathComponent(mainEncoderOPAtomBaseName + ".swiftAAF.sequence.aaf")
    }

    private func makeTempURL(_ filename: String) -> URL {
        let root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("swiftaaf_mxf_sequence_writer_tests", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root.appendingPathComponent(filename)
    }
}
