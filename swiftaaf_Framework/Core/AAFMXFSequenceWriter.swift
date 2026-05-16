import Foundation

public enum AAFLinkedMXFOperation {
    case op1a
    case opAtom
}

public enum AAFVideoDescriptorKind {
    case cdci
    case rgba
}

public enum AAFMXFLocatorStyle {
    case fileURL
    case localhostFileURL
    case literal
}

public enum AAFProResCompressionAUID {
    public static let proxy = try! AUID("0d010301-027c-0112-060e-2b3404010101")
    public static let lt = try! AUID("0d010301-027c-0113-060e-2b3404010101")
    public static let standard = try! AUID("0d010301-027c-0114-060e-2b3404010101")
    public static let hq = try! AUID("0d010301-027c-0115-060e-2b3404010101")
    public static let fourByFour = try! AUID("0d010301-027c-0116-060e-2b3404010101")

    public static func from(variant: String) -> AUID? {
        switch variant.lowercased().replacingOccurrences(of: "_", with: "").replacingOccurrences(of: "-", with: "") {
        case "proxy", "proresproxy", "422proxy":
            return proxy
        case "lt", "422lt", "proreslt":
            return lt
        case "standard", "std", "422", "prores422":
            return standard
        case "hq", "422hq", "proreshq":
            return hq
        case "4444", "4x4", "fourbyfour":
            return fourByFour
        case "4444xq", "4x4xq", "fourbyfourxq":
            return fourByFour
        default:
            return nil
        }
    }
}

public struct AAFLinkedMXFAudioTrack {
    public var mxfPath: String
    public var sourceMobID: MobID
    public var masterMobID: MobID?
    public var sourceMobName: String?
    public var lengthSamples: Int64
    public var fileLengthSamples: Int64?
    public var physicalTrackNumber: UInt32?
    public var sampleRate: Int
    public var channelCount: Int
    public var quantizationBits: Int
    public var blockAlign: Int?
    public var averageBytesPerSecond: Int?
    public var timecodeEditRate: AAFRational?
    public var timecodeLengthFrames: Int64?
    public var slotName: String?

    public init(
        mxfPath: String,
        sourceMobID: MobID,
        masterMobID: MobID? = nil,
        sourceMobName: String? = nil,
        lengthSamples: Int64,
        fileLengthSamples: Int64? = nil,
        physicalTrackNumber: UInt32? = nil,
        sampleRate: Int = 48_000,
        channelCount: Int = 1,
        quantizationBits: Int = 24,
        blockAlign: Int? = nil,
        averageBytesPerSecond: Int? = nil,
        timecodeEditRate: AAFRational? = nil,
        timecodeLengthFrames: Int64? = nil,
        slotName: String? = nil
    ) {
        self.mxfPath = mxfPath
        self.sourceMobID = sourceMobID
        self.masterMobID = masterMobID
        self.sourceMobName = sourceMobName
        self.lengthSamples = lengthSamples
        self.fileLengthSamples = fileLengthSamples
        self.physicalTrackNumber = physicalTrackNumber
        self.sampleRate = sampleRate
        self.channelCount = channelCount
        self.quantizationBits = quantizationBits
        self.blockAlign = blockAlign
        self.averageBytesPerSecond = averageBytesPerSecond
        self.timecodeEditRate = timecodeEditRate
        self.timecodeLengthFrames = timecodeLengthFrames
        self.slotName = slotName
    }

    public init(
        mxfPath: String,
        sourceMobIDBytesLE: some Collection<UInt8>,
        masterMobIDBytesLE: (any Collection<UInt8>)? = nil,
        sourceMobName: String? = nil,
        lengthSamples: Int64,
        fileLengthSamples: Int64? = nil,
        physicalTrackNumber: UInt32? = nil,
        sampleRate: Int = 48_000,
        channelCount: Int = 1,
        quantizationBits: Int = 24,
        blockAlign: Int? = nil,
        averageBytesPerSecond: Int? = nil,
        timecodeEditRate: AAFRational? = nil,
        timecodeLengthFrames: Int64? = nil,
        slotName: String? = nil
    ) throws {
        let masterID: MobID?
        if let masterMobIDBytesLE {
            masterID = try MobID(bytesLE: Array(masterMobIDBytesLE))
        } else {
            masterID = nil
        }
        self.init(
            mxfPath: mxfPath,
            sourceMobID: try MobID(bytesLE: sourceMobIDBytesLE),
            masterMobID: masterID,
            sourceMobName: sourceMobName,
            lengthSamples: lengthSamples,
            fileLengthSamples: fileLengthSamples,
            physicalTrackNumber: physicalTrackNumber,
            sampleRate: sampleRate,
            channelCount: channelCount,
            quantizationBits: quantizationBits,
            blockAlign: blockAlign,
            averageBytesPerSecond: averageBytesPerSecond,
            timecodeEditRate: timecodeEditRate,
            timecodeLengthFrames: timecodeLengthFrames,
            slotName: slotName
        )
    }
}

public struct AAFLinkedMXFClip {
    public var name: String
    public var operation: AAFLinkedMXFOperation
    public var videoMXFPath: String
    public var videoSourceMobID: MobID
    public var videoMasterMobID: MobID?
    public var videoSourceMobName: String?
    public var videoPhysicalTrackNumber: UInt32?
    public var videoDescriptorLength: Int64?
    public var videoDescriptorKind: AAFVideoDescriptorKind
    public var videoCompression: AUID?
    public var width: Int
    public var height: Int
    public var durationFrames: Int64
    public var editRate: AAFRational
    public var isDropFrame: Bool
    public var startTimecode: String
    public var audioTracks: [AAFLinkedMXFAudioTrack]

    public init(
        name: String,
        operation: AAFLinkedMXFOperation,
        videoMXFPath: String,
        videoSourceMobID: MobID,
        videoMasterMobID: MobID? = nil,
        videoSourceMobName: String? = nil,
        videoPhysicalTrackNumber: UInt32? = nil,
        videoDescriptorLength: Int64? = nil,
        videoDescriptorKind: AAFVideoDescriptorKind = .cdci,
        videoCompression: AUID? = AAFProResCompressionAUID.hq,
        width: Int,
        height: Int,
        durationFrames: Int64,
        editRate: AAFRational,
        isDropFrame: Bool = false,
        startTimecode: String = "00:00:00:00",
        audioTracks: [AAFLinkedMXFAudioTrack] = []
    ) {
        self.name = name
        self.operation = operation
        self.videoMXFPath = videoMXFPath
        self.videoSourceMobID = videoSourceMobID
        self.videoMasterMobID = videoMasterMobID
        self.videoSourceMobName = videoSourceMobName
        self.videoPhysicalTrackNumber = videoPhysicalTrackNumber
        self.videoDescriptorLength = videoDescriptorLength
        self.videoDescriptorKind = videoDescriptorKind
        self.videoCompression = videoCompression
        self.width = width
        self.height = height
        self.durationFrames = durationFrames
        self.editRate = editRate
        self.isDropFrame = isDropFrame
        self.startTimecode = startTimecode
        self.audioTracks = audioTracks
    }

    public init(
        name: String,
        operation: AAFLinkedMXFOperation,
        videoMXFPath: String,
        videoSourceMobIDBytesLE: some Collection<UInt8>,
        videoMasterMobIDBytesLE: (any Collection<UInt8>)? = nil,
        videoSourceMobName: String? = nil,
        videoPhysicalTrackNumber: UInt32? = nil,
        videoDescriptorLength: Int64? = nil,
        videoDescriptorKind: AAFVideoDescriptorKind = .cdci,
        videoCompression: AUID? = AAFProResCompressionAUID.hq,
        width: Int,
        height: Int,
        durationFrames: Int64,
        editRate: AAFRational,
        isDropFrame: Bool = false,
        startTimecode: String = "00:00:00:00",
        audioTracks: [AAFLinkedMXFAudioTrack] = []
    ) throws {
        let masterID: MobID?
        if let videoMasterMobIDBytesLE {
            masterID = try MobID(bytesLE: Array(videoMasterMobIDBytesLE))
        } else {
            masterID = nil
        }
        self.init(
            name: name,
            operation: operation,
            videoMXFPath: videoMXFPath,
            videoSourceMobID: try MobID(bytesLE: videoSourceMobIDBytesLE),
            videoMasterMobID: masterID,
            videoSourceMobName: videoSourceMobName,
            videoPhysicalTrackNumber: videoPhysicalTrackNumber,
            videoDescriptorLength: videoDescriptorLength,
            videoDescriptorKind: videoDescriptorKind,
            videoCompression: videoCompression,
            width: width,
            height: height,
            durationFrames: durationFrames,
            editRate: editRate,
            isDropFrame: isDropFrame,
            startTimecode: startTimecode,
            audioTracks: audioTracks
        )
    }
}

public struct AAFMXFSequenceWriterOptions {
    public var sequenceName: String
    public var locatorStyle: AAFMXFLocatorStyle
    public var productName: String
    public var companyName: String
    public var productVersion: String

    public init(
        sequenceName: String = "ProRes Sequence",
        locatorStyle: AAFMXFLocatorStyle = .fileURL,
        productName: String = "SwiftAAF",
        companyName: String = "SwiftAAF",
        productVersion: String = SwiftAAF.version
    ) {
        self.sequenceName = sequenceName
        self.locatorStyle = locatorStyle
        self.productName = productName
        self.companyName = companyName
        self.productVersion = productVersion
    }
}

public struct AAFMXFSequenceWriter {
    private static let timecodeSlotID: UInt32 = 1
    private static let firstEssenceSlotID: UInt32 = 2
    private static let avidMXFMediaContainerGUID = try! AUID("60eb8921-2a02-4406-891c-d9b6a6ae0645")

    public init() {}

    public func write(
        clips: [AAFLinkedMXFClip],
        to url: URL,
        options: AAFMXFSequenceWriterOptions = AAFMXFSequenceWriterOptions()
    ) throws {
        guard !clips.isEmpty else {
            throw AAFError.invalidValue("AAF MXF sequence writer requires at least one clip")
        }
        try validate(clips)

        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let file = try AAFFile(url: url, mode: "w")
        try applyIdentification(options: options, file: file)

        var compVideo: [AAFObject] = []
        var compAudio: [[AAFObject]] = []
        var compAudioRates: [AAFRational] = []

        for clip in clips {
            let binding = try buildClipBinding(file: file, clip: clip, options: options)
            compVideo.append(try sourceClip(file: file, mob: binding.videoMasterMob, slotID: binding.videoSlotID, mediaKind: "picture", length: binding.videoLength))

            for (index, audioBinding) in binding.audioBindings.enumerated() {
                let clip = try sourceClip(file: file, mob: audioBinding.masterMob, slotID: audioBinding.slotID, mediaKind: "sound", length: audioBinding.length)
                while compAudio.count <= index {
                    compAudio.append([])
                }
                while compAudioRates.count <= index {
                    compAudioRates.append(audioBinding.editRate)
                }
                compAudio[index].append(clip)
            }

            if binding.audioBindings.count < compAudio.count {
                for index in binding.audioBindings.count..<compAudio.count {
                    let length = clip.audioTracks.first?.lengthSamples ?? audioSampleLength(for: clip)
                    compAudio[index].append(try file.create.Filler(mediaKind: "sound", length: length))
                }
            }
        }

        try createCompositionMob(file: file, clips: clips, videoComponents: compVideo, audioComponents: compAudio, audioEditRates: compAudioRates, options: options)
        try file.close()
    }

    public func write(
        clips: [AAFLinkedMXFClip],
        to path: String,
        options: AAFMXFSequenceWriterOptions = AAFMXFSequenceWriterOptions()
    ) throws {
        try write(clips: clips, to: URL(fileURLWithPath: path), options: options)
    }

    private func validate(_ clips: [AAFLinkedMXFClip]) throws {
        for clip in clips {
            guard clip.durationFrames >= 0 else {
                throw AAFError.invalidValue("clip duration must not be negative: \(clip.name)")
            }
            guard clip.width > 0, clip.height > 0 else {
                throw AAFError.invalidValue("clip dimensions must be positive: \(clip.name)")
            }
            switch clip.operation {
            case .op1a:
                break
            case .opAtom:
                for track in clip.audioTracks where track.mxfPath.isEmpty {
                    throw AAFError.invalidValue("OP-Atom audio track path must not be empty: \(clip.name)")
                }
            }
            for track in clip.audioTracks {
                guard track.lengthSamples >= 0 else {
                    throw AAFError.invalidValue("audio length must not be negative: \(clip.name)")
                }
                guard track.sampleRate > 0 else {
                    throw AAFError.invalidValue("audio sample rate must be positive: \(clip.name)")
                }
                guard track.channelCount > 0 else {
                    throw AAFError.invalidValue("audio channel count must be positive: \(clip.name)")
                }
            }
        }
    }

    private func applyIdentification(options: AAFMXFSequenceWriterOptions, file: AAFFile) throws {
        let identifications = try file.header.get("IdentificationList", allKeys: false) as? AAFStrongReferenceVectorProperty
        guard let identification = try identifications?.objects().first else {
            return
        }
        try identification.get("CompanyName")?.setDecodedValue(options.companyName)
        try identification.get("ProductName")?.setDecodedValue(options.productName)
        try identification.get("ProductVersionString")?.setDecodedValue(options.productVersion)
    }

    private struct AudioBinding {
        let masterMob: AAFObject
        let slotID: UInt32
        let length: Int64
        let editRate: AAFRational
    }

    private struct ClipBinding {
        let videoMasterMob: AAFObject
        let videoSlotID: UInt32
        let videoLength: Int64
        let audioBindings: [AudioBinding]
    }

    private func buildClipBinding(file: AAFFile, clip: AAFLinkedMXFClip, options: AAFMXFSequenceWriterOptions) throws -> ClipBinding {
        switch clip.operation {
        case .op1a:
            return try buildOP1ABinding(file: file, clip: clip, options: options)
        case .opAtom:
            return try buildOPAtomBinding(file: file, clip: clip, options: options)
        }
    }

    private func buildOPAtomBinding(file: AAFFile, clip: AAFLinkedMXFClip, options: AAFMXFSequenceWriterOptions) throws -> ClipBinding {
        let masterTimecodeSlotID: UInt32 = 1
        let masterEssenceSlotID: UInt32 = 2

        let sourceMob = try createVideoSourceMob(file: file, clip: clip, options: options, appendToContent: false)
        let videoMasterMob = try createMasterMob(file: file, name: "Mob", mobID: clip.videoMasterMobID, editRate: clip.editRate)
        try appendTimecodeSlot(to: videoMasterMob, slotID: masterTimecodeSlotID, editRate: clip.editRate, length: clip.durationFrames, timecode: clip.startTimecode, drop: clip.isDropFrame, slotName: "", wrapInSequence: true, physicalTrackNumber: 0)
        try appendLinkedSlot(
            to: videoMasterMob,
            slotID: masterEssenceSlotID,
            slotName: "",
            editRate: clip.editRate,
            mediaKind: "picture",
            length: clip.durationFrames,
            sourceMob: sourceMob,
            sourceSlotID: Self.firstEssenceSlotID,
            physicalTrackNumber: 0
        )
        try file.content.mobs.append(videoMasterMob)
        try file.content.mobs.append(sourceMob)

        var audioBindings: [AudioBinding] = []
        for track in clip.audioTracks {
            let audioSourceMob = try createAudioSourceMob(file: file, track: track, clip: clip, options: options, appendToContent: false)
            let audioEditRate = audioRate(track)
            let audioFileLength = fileLengthSamples(track)
            let audioTimecodeEditRate = track.timecodeEditRate ?? clip.editRate
            let audioTimecodeLength = track.timecodeLengthFrames ?? clip.durationFrames
            let audioMasterMob = try createMasterMob(file: file, name: "Mob", mobID: track.masterMobID, editRate: audioEditRate)
            try appendTimecodeSlot(to: audioMasterMob, slotID: masterTimecodeSlotID, editRate: audioTimecodeEditRate, length: audioTimecodeLength, timecode: clip.startTimecode, drop: clip.isDropFrame, slotName: "", wrapInSequence: true, physicalTrackNumber: 0)
            try appendLinkedSlot(
                to: audioMasterMob,
                slotID: masterEssenceSlotID,
                slotName: "",
                editRate: audioEditRate,
                mediaKind: "sound",
                length: audioFileLength,
                sourceMob: audioSourceMob,
                sourceSlotID: Self.firstEssenceSlotID,
                physicalTrackNumber: 0
            )
            try file.content.mobs.append(audioMasterMob)
            try file.content.mobs.append(audioSourceMob)
            audioBindings.append(AudioBinding(masterMob: audioMasterMob, slotID: masterEssenceSlotID, length: audioFileLength, editRate: audioEditRate))
        }

        return ClipBinding(videoMasterMob: videoMasterMob, videoSlotID: masterEssenceSlotID, videoLength: clip.durationFrames, audioBindings: audioBindings)
    }

    private func buildOP1ABinding(file: AAFFile, clip: AAFLinkedMXFClip, options: AAFMXFSequenceWriterOptions) throws -> ClipBinding {
        let sourceMob = try createOP1ASourceMob(file: file, clip: clip, options: options)
        let masterMob = try createMasterMob(file: file, name: clip.name, mobID: clip.videoMasterMobID, editRate: clip.editRate)
        try appendTimecodeSlot(to: masterMob, editRate: clip.editRate, length: clip.durationFrames, timecode: clip.startTimecode, drop: clip.isDropFrame)
        try appendLinkedSlot(
            to: masterMob,
            slotID: Self.firstEssenceSlotID,
            slotName: "Picture Track",
            editRate: clip.editRate,
            mediaKind: "picture",
            length: clip.durationFrames,
            sourceMob: sourceMob,
            sourceSlotID: Self.firstEssenceSlotID,
            physicalTrackNumber: UInt32(1)
        )

        var audioBindings: [AudioBinding] = []
        for (index, track) in clip.audioTracks.enumerated() {
            let masterSlotID = UInt32(index) + Self.firstEssenceSlotID + 1
            try appendLinkedSlot(
                to: masterMob,
                slotID: masterSlotID,
                slotName: track.slotName ?? "Sound Track",
                editRate: clip.editRate,
                mediaKind: "sound",
                length: clip.durationFrames,
                sourceMob: sourceMob,
                sourceSlotID: masterSlotID,
                physicalTrackNumber: UInt32(index + 1)
            )
            audioBindings.append(AudioBinding(masterMob: masterMob, slotID: masterSlotID, length: clip.durationFrames, editRate: clip.editRate))
        }

        try file.content.mobs.append(masterMob)
        return ClipBinding(videoMasterMob: masterMob, videoSlotID: Self.firstEssenceSlotID, videoLength: clip.durationFrames, audioBindings: audioBindings)
    }

    private func createMasterMob(file: AAFFile, name: String, mobID: MobID?, editRate: AAFRational) throws -> AAFObject {
        let mob = try file.create.MasterMob(name)
        if let mobID {
            try mob.setMobID(mobID)
        }
        _ = editRate
        return mob
    }

    private func createVideoSourceMob(file: AAFFile, clip: AAFLinkedMXFClip, options: AAFMXFSequenceWriterOptions, appendToContent: Bool = true) throws -> AAFObject {
        let mob = try file.create.SourceMob(clip.videoSourceMobName ?? "Mob")
        try mob.setMobID(clip.videoSourceMobID)
        try appendTimecodeSlot(to: mob, editRate: clip.editRate, length: clip.durationFrames, timecode: clip.startTimecode, drop: clip.isDropFrame, slotName: "", wrapInSequence: true, physicalTrackNumber: 0)
        try appendEssenceTerminatorSlot(
            to: mob,
            slotID: Self.firstEssenceSlotID,
            slotName: "",
            editRate: clip.editRate,
            mediaKind: "picture",
            length: clip.durationFrames,
            physicalTrackNumber: clip.videoPhysicalTrackNumber
        )
        try mob.setSourceMobDescriptor(createVideoDescriptor(file: file, clip: clip, mxfPath: clip.videoMXFPath, linkedSlotID: Self.firstEssenceSlotID, descriptorLength: clip.videoDescriptorLength ?? 0, options: options))
        if appendToContent {
            try file.content.mobs.append(mob)
        }
        return mob
    }

    private func createOP1ASourceMob(file: AAFFile, clip: AAFLinkedMXFClip, options: AAFMXFSequenceWriterOptions) throws -> AAFObject {
        let mob = try file.create.SourceMob("\(clip.name).PHYS")
        try mob.setMobID(clip.videoSourceMobID)
        try appendTimecodeSlot(to: mob, editRate: clip.editRate, length: clip.durationFrames, timecode: clip.startTimecode, drop: clip.isDropFrame)
        try appendEssenceTerminatorSlot(
            to: mob,
            slotID: Self.firstEssenceSlotID,
            slotName: "Picture Track",
            editRate: clip.editRate,
            mediaKind: "picture",
            length: clip.durationFrames,
            physicalTrackNumber: UInt32(1)
        )
        for (index, track) in clip.audioTracks.enumerated() {
            let slotID = UInt32(index) + Self.firstEssenceSlotID + 1
            try appendEssenceTerminatorSlot(
                to: mob,
                slotID: slotID,
                slotName: track.slotName ?? "Sound Track",
                editRate: clip.editRate,
                mediaKind: "sound",
                length: clip.durationFrames,
                physicalTrackNumber: UInt32(index + 1)
            )
        }
        if clip.audioTracks.isEmpty {
            try mob.setSourceMobDescriptor(createVideoDescriptor(file: file, clip: clip, mxfPath: clip.videoMXFPath, linkedSlotID: Self.firstEssenceSlotID, options: options))
        } else {
            try mob.setSourceMobDescriptor(createMultipleDescriptor(file: file, clip: clip, options: options))
        }
        try file.content.mobs.append(mob)
        return mob
    }

    private func createAudioSourceMob(file: AAFFile, track: AAFLinkedMXFAudioTrack, clip: AAFLinkedMXFClip, options: AAFMXFSequenceWriterOptions, appendToContent: Bool = true) throws -> AAFObject {
        let mob = try file.create.SourceMob(track.sourceMobName ?? "Mob")
        try mob.setMobID(track.sourceMobID)
        let timecodeEditRate = track.timecodeEditRate ?? clip.editRate
        let timecodeLength = track.timecodeLengthFrames ?? clip.durationFrames
        let audioFileLength = fileLengthSamples(track)
        try appendTimecodeSlot(to: mob, editRate: timecodeEditRate, length: timecodeLength, timecode: clip.startTimecode, drop: clip.isDropFrame, slotName: "", wrapInSequence: true, physicalTrackNumber: 0)
        try appendEssenceTerminatorSlot(
            to: mob,
            slotID: Self.firstEssenceSlotID,
            slotName: "",
            editRate: audioRate(track),
            mediaKind: "sound",
            length: audioFileLength,
            physicalTrackNumber: track.physicalTrackNumber
        )
        try mob.setSourceMobDescriptor(
            createAudioDescriptor(
                file: file,
                track: track,
                mxfPath: track.mxfPath,
                linkedSlotID: Self.firstEssenceSlotID,
                options: options,
                includeContainerFormat: false,
                duplicateLocator: true
            )
        )
        if appendToContent {
            try file.content.mobs.append(mob)
        }
        return mob
    }

    private func createVideoDescriptor(
        file: AAFFile,
        clip: AAFLinkedMXFClip,
        mxfPath: String,
        linkedSlotID: UInt32,
        descriptorLength: Int64? = nil,
        options: AAFMXFSequenceWriterOptions
    ) throws -> AAFObject {
        let descriptor: AAFObject
        switch clip.videoDescriptorKind {
        case .cdci:
            descriptor = try file.create.CDCIDescriptor()
            try descriptor.get("ComponentWidth")?.setDecodedValue(UInt32(10))
            try descriptor.get("HorizontalSubsampling")?.setDecodedValue(UInt32(2))
            try descriptor.get("VerticalSubsampling")?.setDecodedValue(UInt32(1))
            try descriptor.get("ColorSiting")?.setDecodedValue("CoSiting")
        case .rgba:
            descriptor = try file.create.RGBADescriptor()
            try descriptor.get("PixelLayout")?.setDecodedValue([
                ["Code": UInt8(82), "Size": UInt8(12)],
                ["Code": UInt8(71), "Size": UInt8(12)],
                ["Code": UInt8(66), "Size": UInt8(12)]
            ])
        }

        try descriptor.setFileDescriptorLength(descriptorLength ?? clip.durationFrames)
        try descriptor.setSampleRate(clip.editRate)
        try descriptor.setContainerFormat("AAFKLV")
        try descriptor.setMediaContainerGUID(Self.avidMXFMediaContainerGUID)
        try descriptor.get("LinkedSlotID")?.setDecodedValue(linkedSlotID)
        try descriptor.locator.append(try file.create.NetworkLocator(locator(for: mxfPath, style: options.locatorStyle)))

        try descriptor.get("StoredWidth")?.setDecodedValue(UInt32(clip.width))
        try descriptor.get("StoredHeight")?.setDecodedValue(UInt32(clip.height))
        try descriptor.get("SampledWidth")?.setDecodedValue(UInt32(clip.width))
        try descriptor.get("SampledHeight")?.setDecodedValue(UInt32(clip.height))
        try descriptor.get("SampledXOffset")?.setDecodedValue(Int32(0))
        try descriptor.get("SampledYOffset")?.setDecodedValue(Int32(0))
        try descriptor.get("DisplayWidth")?.setDecodedValue(UInt32(clip.width))
        try descriptor.get("DisplayHeight")?.setDecodedValue(UInt32(clip.height))
        try descriptor.get("DisplayXOffset")?.setDecodedValue(Int32(0))
        try descriptor.get("DisplayYOffset")?.setDecodedValue(Int32(0))
        try descriptor.get("FrameLayout")?.setDecodedValue("FullFrame")
        try descriptor.get("VideoLineMap")?.setDecodedValue([Int32(0), Int32(0)])
        try descriptor.get("ImageAspectRatio")?.setDecodedValue(reducedAspectRatio(width: clip.width, height: clip.height))
        try descriptor.get("ImageAlignmentFactor")?.setDecodedValue(UInt32(0))
        if let videoCompression = clip.videoCompression {
            try descriptor.get("Compression")?.setDecodedValue(videoCompression)
        }
        return descriptor
    }

    private func createAudioDescriptor(
        file: AAFFile,
        track: AAFLinkedMXFAudioTrack,
        mxfPath: String,
        linkedSlotID: UInt32,
        options: AAFMXFSequenceWriterOptions,
        includeContainerFormat: Bool = true,
        duplicateLocator: Bool = false
    ) throws -> AAFObject {
        let descriptor = try file.create.PCMDescriptor()
        let bytesPerSample = max(track.quantizationBits / 8, 1)
        let blockAlign = track.blockAlign ?? (track.channelCount * bytesPerSample)
        let averageBPS = track.averageBytesPerSecond ?? (track.sampleRate * blockAlign)

        try descriptor.setFileDescriptorLength(fileLengthSamples(track))
        try descriptor.setSampleRate(audioRate(track))
        if includeContainerFormat {
            try descriptor.setContainerFormat("AAFKLV")
        }
        try descriptor.setMediaContainerGUID(Self.avidMXFMediaContainerGUID)
        try descriptor.get("LinkedSlotID")?.setDecodedValue(linkedSlotID)
        let locatorURL = locator(for: mxfPath, style: options.locatorStyle)
        try descriptor.locator.append(try file.create.NetworkLocator(locatorURL))
        if duplicateLocator {
            try descriptor.locator.append(try file.create.NetworkLocator(locatorURL))
        }
        try descriptor.get("AudioSamplingRate")?.setDecodedValue(audioRate(track))
        try descriptor.get("Channels")?.setDecodedValue(UInt32(track.channelCount))
        try descriptor.get("QuantizationBits")?.setDecodedValue(UInt32(track.quantizationBits))
        try descriptor.get("BlockAlign")?.setDecodedValue(UInt16(blockAlign))
        try descriptor.get("AverageBPS")?.setDecodedValue(UInt32(averageBPS))
        return descriptor
    }

    private func createMultipleDescriptor(
        file: AAFFile,
        clip: AAFLinkedMXFClip,
        options: AAFMXFSequenceWriterOptions
    ) throws -> AAFObject {
        let descriptor = try file.create.MultipleDescriptor()
        try descriptor.setFileDescriptorLength(clip.durationFrames)
        try descriptor.setSampleRate(clip.editRate)
        try descriptor.setContainerFormat("AAFKLV")
        try descriptor.setMediaContainerGUID(Self.avidMXFMediaContainerGUID)
        try descriptor.locator.append(try file.create.NetworkLocator(locator(for: clip.videoMXFPath, style: options.locatorStyle)))

        var fileDescriptors = [
            try createVideoDescriptor(
                file: file,
                clip: clip,
                mxfPath: clip.videoMXFPath,
                linkedSlotID: Self.firstEssenceSlotID,
                options: options
            )
        ]
        for (index, track) in clip.audioTracks.enumerated() {
            let slotID = UInt32(index) + Self.firstEssenceSlotID + 1
            let path = track.mxfPath.isEmpty ? clip.videoMXFPath : track.mxfPath
            fileDescriptors.append(
                try createAudioDescriptor(
                    file: file,
                    track: track,
                    mxfPath: path,
                    linkedSlotID: slotID,
                    options: options
                )
            )
        }
        try descriptor.strongReferenceVector(named: "FileDescriptors").setObjects(fileDescriptors)
        return descriptor
    }

    private func createCompositionMob(
        file: AAFFile,
        clips: [AAFLinkedMXFClip],
        videoComponents: [AAFObject],
        audioComponents: [[AAFObject]],
        audioEditRates: [AAFRational],
        options: AAFMXFSequenceWriterOptions
    ) throws {
        let first = clips[0]
        let comp = try file.create.CompositionMob(options.sequenceName)
        try comp.setMobUsage("Usage_TopLevel")
        let totalFrames = clips.reduce(Int64(0)) { $0 + $1.durationFrames }

        try appendTimecodeSlot(to: comp, editRate: first.editRate, length: totalFrames, timecode: first.startTimecode, drop: first.isDropFrame, slotName: "TC1")
        try appendSequenceSlot(to: comp, slotID: 2, slotName: "V1", editRate: first.editRate, mediaKind: "picture", components: videoComponents, physicalTrackNumber: nil)

        for (index, components) in audioComponents.enumerated() {
            let rate = index < audioEditRates.count ? audioEditRates[index] : AAFRational(48_000, 1)
            try appendSequenceSlot(
                to: comp,
                slotID: UInt32(index + 3),
                slotName: "A\(index + 1)",
                editRate: rate,
                mediaKind: "sound",
                components: components,
                physicalTrackNumber: nil
            )
        }

        try file.content.mobs.append(comp)
    }

    private func appendTimecodeSlot(
        to mob: AAFObject,
        slotID: UInt32 = Self.timecodeSlotID,
        editRate: AAFRational,
        length: Int64,
        timecode: String,
        drop: Bool,
        slotName: String = "TC1",
        wrapInSequence: Bool = false,
        physicalTrackNumber: UInt32? = nil
    ) throws {
        let fps = UInt16(max(1, Int(round(Double(editRate.numerator) / Double(editRate.denominator)))))
        let timecodeComponent = try mob.root!.create.Timecode(fps: fps, drop: drop, length: length)
        try timecodeComponent.setTimecodeStart(Int64(Self.timecodeFrames(timecode, fps: Int(fps), drop: drop)))
        let slot = try mob.createTimelineSlot(editRate, slotID: slotID)
        try slot.setSlotName(slotName)
        if let physicalTrackNumber {
            try slot.get("PhysicalTrackNumber")?.setDecodedValue(physicalTrackNumber)
        }
        if wrapInSequence {
            let sequence = try mob.root!.create.Sequence(mediaKind: "Timecode")
            try sequence.components.setObjects([timecodeComponent])
            try sequence.setComponentLength(length)
            try slot.setSegment(sequence)
        } else {
            try slot.setSegment(timecodeComponent)
        }
    }

    private func appendEssenceTerminatorSlot(
        to mob: AAFObject,
        slotID: UInt32,
        slotName: String,
        editRate: AAFRational,
        mediaKind: String,
        length: Int64,
        physicalTrackNumber: UInt32?
    ) throws {
        guard let file = mob.root else {
            throw AAFError.property("Mob has no root")
        }
        let clip = try file.create.SourceClip(start: 0, length: length, mobID: MobID(), slotID: 0, mediaKind: mediaKind)
        try appendSequenceSlot(to: mob, slotID: slotID, slotName: slotName, editRate: editRate, mediaKind: mediaKind, components: [clip], physicalTrackNumber: physicalTrackNumber)
    }

    private func appendLinkedSlot(
        to mob: AAFObject,
        slotID: UInt32,
        slotName: String,
        editRate: AAFRational,
        mediaKind: String,
        length: Int64,
        sourceMob: AAFObject,
        sourceSlotID: UInt32,
        physicalTrackNumber: UInt32?
    ) throws {
        guard let file = mob.root else {
            throw AAFError.property("Mob has no root")
        }
        let clip = try sourceClip(file: file, mob: sourceMob, slotID: sourceSlotID, mediaKind: mediaKind, length: length)
        try appendSequenceSlot(to: mob, slotID: slotID, slotName: slotName, editRate: editRate, mediaKind: mediaKind, components: [clip], physicalTrackNumber: physicalTrackNumber)
    }

    private func appendSequenceSlot(
        to mob: AAFObject,
        slotID: UInt32,
        slotName: String,
        editRate: AAFRational,
        mediaKind: String,
        components: [AAFObject],
        physicalTrackNumber: UInt32?
    ) throws {
        guard let file = mob.root else {
            throw AAFError.property("Mob has no root")
        }
        let slot = try mob.createTimelineSlot(editRate, slotID: slotID)
        try slot.setSlotName(slotName)
        if let physicalTrackNumber {
            try slot.get("PhysicalTrackNumber")?.setDecodedValue(physicalTrackNumber)
        }
        let sequence = try file.create.Sequence(mediaKind: mediaKind)
        try sequence.components.setObjects(components)
        let length = try components.reduce(Int64(0)) { partial, component in
            partial + ((try component.componentLength) ?? 0)
        }
        try sequence.setComponentLength(length)
        try slot.setSegment(sequence)
    }

    private func sourceClip(file: AAFFile, mob: AAFObject, slotID: UInt32, mediaKind: String, length: Int64) throws -> AAFObject {
        guard let mobID = try mob.mobID else {
            throw AAFError.property("Mob has no MobID")
        }
        return try file.create.SourceClip(start: 0, length: length, mobID: mobID, slotID: slotID, mediaKind: mediaKind)
    }

    private func audioRate(_ track: AAFLinkedMXFAudioTrack) -> AAFRational {
        AAFRational(Int64(track.sampleRate), 1)
    }

    private func fileLengthSamples(_ track: AAFLinkedMXFAudioTrack) -> Int64 {
        track.fileLengthSamples ?? track.lengthSamples
    }

    private func audioSampleLength(for clip: AAFLinkedMXFClip) -> Int64 {
        let sampleRate = Int64(clip.audioTracks.first?.sampleRate ?? 48_000)
        return (clip.durationFrames * sampleRate * Int64(clip.editRate.denominator) + Int64(clip.editRate.numerator) / 2) / Int64(clip.editRate.numerator)
    }

    private func locator(for path: String, style: AAFMXFLocatorStyle) -> String {
        switch style {
        case .literal:
            return path
        case .localhostFileURL:
            if path.hasPrefix("/") {
                return "file://localhost" + path
            }
            return path
        case .fileURL:
            if path.hasPrefix("file://") {
                return path
            }
            return "file://" + path
        }
    }

    private func trackBaseName(_ path: String) -> String {
        URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
    }

    private func reducedAspectRatio(width: Int, height: Int) -> String {
        let divisor = Self.gcd(abs(width), abs(height))
        guard divisor > 0 else {
            return "\(width)/\(height)"
        }
        return "\(width / divisor)/\(height / divisor)"
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int {
        b == 0 ? a : gcd(b, a % b)
    }

    private static func timecodeFrames(_ timecode: String, fps: Int, drop: Bool) -> Int {
        let parts = timecode.replacingOccurrences(of: ";", with: ":").split(separator: ":").map { Int($0) ?? 0 }
        guard parts.count == 4 else {
            return 0
        }
        let hours = parts[0]
        let minutes = parts[1]
        let seconds = parts[2]
        let frames = parts[3]
        var total = ((hours * 60 + minutes) * 60 + seconds) * fps + frames
        if drop {
            let dropFrames = fps == 60 ? 4 : (fps == 30 ? 2 : 0)
            let totalMinutes = hours * 60 + minutes
            total -= dropFrames * (totalMinutes - totalMinutes / 10)
        }
        return total
    }
}
