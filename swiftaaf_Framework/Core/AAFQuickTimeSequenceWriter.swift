import Foundation

public struct AAFQuickTimeLinkedClip {
    public var movieURL: URL
    public var name: String
    public var projectName: String
    public var videoEditRate: AAFRational
    public var videoLengthFrames: Int64
    public var importedSourceLength: Int64
    public var timecodeStartFrames: Int64
    public var timecodeFPS: UInt16
    public var width: Int
    public var height: Int
    public var audioSampleRate: Int
    public var audioSampleLength: Int64
    public var audioChannels: Int
    public var audioQuantizationBits: Int
    public var audioBlockAlign: Int
    public var audioAverageBytesPerSecond: Int
    public var fileModificationUnixTime: Int64
    public var videoCompression: AUID?

    public init(
        movieURL: URL,
        name: String? = nil,
        projectName: String = "",
        videoEditRate: AAFRational,
        videoLengthFrames: Int64,
        importedSourceLength: Int64? = nil,
        timecodeStartFrames: Int64 = 0,
        timecodeFPS: UInt16 = 24,
        width: Int,
        height: Int,
        audioSampleRate: Int = 48_000,
        audioSampleLength: Int64,
        audioChannels: Int,
        audioQuantizationBits: Int = 16,
        audioBlockAlign: Int? = nil,
        audioAverageBytesPerSecond: Int? = nil,
        fileModificationUnixTime: Int64? = nil,
        videoCompression: AUID? = AAFQuickTimeSequenceWriter.proResHQCompressionAUID
    ) throws {
        let attributes = try? FileManager.default.attributesOfItem(atPath: movieURL.path)
        let modificationDate = attributes?[.modificationDate] as? Date
        let bytesPerSample = max(audioQuantizationBits / 8, 1)
        let resolvedBlockAlign = audioBlockAlign ?? max(1, audioChannels * bytesPerSample)

        self.movieURL = movieURL
        self.name = name ?? movieURL.deletingPathExtension().lastPathComponent
        self.projectName = projectName
        self.videoEditRate = videoEditRate
        self.videoLengthFrames = videoLengthFrames
        self.importedSourceLength = importedSourceLength ?? AAFQuickTimeLinkedClip.defaultImportedSourceLength(frames: videoLengthFrames, editRate: videoEditRate)
        self.timecodeStartFrames = timecodeStartFrames
        self.timecodeFPS = timecodeFPS
        self.width = width
        self.height = height
        self.audioSampleRate = audioSampleRate
        self.audioSampleLength = audioSampleLength
        self.audioChannels = audioChannels
        self.audioQuantizationBits = audioQuantizationBits
        self.audioBlockAlign = resolvedBlockAlign
        self.audioAverageBytesPerSecond = audioAverageBytesPerSecond ?? audioSampleRate * resolvedBlockAlign
        self.fileModificationUnixTime = fileModificationUnixTime ?? Int64(modificationDate?.timeIntervalSince1970 ?? 0)
        self.videoCompression = videoCompression
    }

    private static func defaultImportedSourceLength(frames: Int64, editRate: AAFRational) -> Int64 {
        let numerator = max(Int64(editRate.numerator), 1)
        let denominator = max(Int64(editRate.denominator), 1)
        return frames * 48_000 * denominator / numerator
    }
}

public struct AAFQuickTimeSequenceWriterOptions {
    public var sequenceName: String
    public var productName: String
    public var companyName: String
    public var productVersion: String

    public init(
        sequenceName: String = "QuickTime Sequence",
        productName: String = "SwiftAAF",
        companyName: String = "SwiftAAF",
        productVersion: String = SwiftAAF.version
    ) {
        self.sequenceName = sequenceName
        self.productName = productName
        self.companyName = companyName
        self.productVersion = productVersion
    }
}

public struct AAFQuickTimeSequenceWriter {
    public static let proResHQCompressionAUID = try! AUID("04010202-0306-0400-060e-2b340401010d")

    private static let avidContainerFormat = try! AUID("4b464141-000d-4d4f-060e-2b34010101ff")
    private static let avidAMAContainerGUID = try! AUID("87a0584d-cafa-41f5-9a68-f0cadefdbb71")
    private static let avidAMAContainerHandlerGUID = try! AUID("3c06dc73-0276-4c4c-ba3f-3f47120cd1e9")

    public init() {}

    public func write(
        clip: AAFQuickTimeLinkedClip,
        to url: URL,
        options: AAFQuickTimeSequenceWriterOptions = AAFQuickTimeSequenceWriterOptions()
    ) throws {
        try validate(clip)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)

        let file = try AAFFile(url: url, mode: "w")
        try applyIdentification(options: options, file: file)

        let tapeMob = try createTapeSourceMob(file: file, clip: clip)
        let sourceMob = try createAMASourceMob(file: file, tapeMob: tapeMob, clip: clip)
        let masterMob = try createMasterMob(file: file, sourceMob: sourceMob, clip: clip)
        let compositionMob = try createCompositionMob(file: file, masterMob: masterMob, clip: clip, options: options)

        try file.content.mobs.append(tapeMob)
        try file.content.mobs.append(sourceMob)
        try file.content.mobs.append(masterMob)
        try file.content.mobs.append(compositionMob)

        try file.close()
    }

    public func write(
        clip: AAFQuickTimeLinkedClip,
        to path: String,
        options: AAFQuickTimeSequenceWriterOptions = AAFQuickTimeSequenceWriterOptions()
    ) throws {
        try write(clip: clip, to: URL(fileURLWithPath: path), options: options)
    }

    private func validate(_ clip: AAFQuickTimeLinkedClip) throws {
        guard clip.videoLengthFrames > 0 else {
            throw AAFError.invalidValue("QuickTime sequence writer requires a positive video length")
        }
        guard clip.width > 0, clip.height > 0 else {
            throw AAFError.invalidValue("QuickTime sequence writer requires positive dimensions")
        }
        guard clip.audioChannels > 0 else {
            throw AAFError.invalidValue("QuickTime sequence writer requires at least one audio channel")
        }
        guard clip.audioSampleLength > 0, clip.audioSampleRate > 0 else {
            throw AAFError.invalidValue("QuickTime sequence writer requires positive audio length and sample rate")
        }
    }

    private func applyIdentification(options: AAFQuickTimeSequenceWriterOptions, file: AAFFile) throws {
        let identifications = try file.header.get("IdentificationList", allKeys: false) as? AAFStrongReferenceVectorProperty
        guard let identification = try identifications?.objects().first else {
            return
        }
        try identification.get("CompanyName")?.setDecodedValue(options.companyName)
        try identification.get("ProductName")?.setDecodedValue(options.productName)
        try identification.get("ProductVersionString")?.setDecodedValue(options.productVersion)
    }

    private func createTapeSourceMob(file: AAFFile, clip: AAFQuickTimeLinkedClip) throws -> AAFObject {
        let mob = try file.create.SourceMob(clip.name + " <TAPE MOB>")
        try applyImportedSourceAttributes(to: mob, clip: clip)

        let pictureClip = try file.create.SourceClip(start: 0, length: clip.videoLengthFrames, slotID: 0, mediaKind: "picture")
        try appendSequenceSlot(to: mob, slotID: 1, editRate: clip.videoEditRate, mediaKind: "picture", length: clip.videoLengthFrames, component: pictureClip, physicalTrack: 1)

        let audioRate = AAFRational(Int64(clip.audioSampleRate), 1)
        for channel in 1...clip.audioChannels {
            let soundClip = try file.create.SourceClip(start: 0, length: clip.audioSampleLength, slotID: 0, mediaKind: "sound")
            try appendSequenceSlot(to: mob, slotID: UInt32(channel + 1), editRate: audioRate, mediaKind: "sound", length: clip.audioSampleLength, component: soundClip, physicalTrack: UInt32(channel))
        }

        try mob.setSourceMobDescriptor(try file.create.ImportDescriptor())
        return mob
    }

    private func createAMASourceMob(file: AAFFile, tapeMob: AAFObject, clip: AAFQuickTimeLinkedClip) throws -> AAFObject {
        let mob = try file.create.SourceMob(clip.name + " <SOURCE MOB>")
        try applyAvidFileMobAttributes(to: mob, clip: clip, audioRate: Int64(clip.audioSampleRate), audioLength: clip.audioSampleLength)
        try mob.comments.set("prores", for: "Video")

        let pictureClip = try sourceClip(file: file, sourceMob: tapeMob, slotID: 1, mediaKind: "picture", length: clip.videoLengthFrames)
        try appendSequenceSlot(to: mob, slotID: 1, editRate: clip.videoEditRate, mediaKind: "picture", length: clip.videoLengthFrames, component: pictureClip, physicalTrack: 1)

        let audioRate = AAFRational(Int64(clip.audioSampleRate), 1)
        for channel in 1...clip.audioChannels {
            let soundClip = try sourceClip(file: file, sourceMob: tapeMob, slotID: UInt32(channel + 1), mediaKind: "sound", length: clip.audioSampleLength)
            try appendSequenceSlot(to: mob, slotID: UInt32(channel + 1), editRate: audioRate, mediaKind: "sound", length: clip.audioSampleLength, component: soundClip, physicalTrack: UInt32(channel))
        }

        try mob.setSourceMobDescriptor(try createMultipleDescriptor(file: file, clip: clip))
        return mob
    }

    private func createMasterMob(file: AAFFile, sourceMob: AAFObject, clip: AAFQuickTimeLinkedClip) throws -> AAFObject {
        let mob = try file.create.MasterMob(clip.name)
        try mob.get("ConvertFrameRate")?.setDecodedValue(false)
        try applyMasterMobAttributes(to: mob, clip: clip)
        try mob.comments.set("QTFF", for: "Video")

        let pictureClip = try sourceClip(file: file, sourceMob: sourceMob, slotID: 1, mediaKind: "picture", length: clip.videoLengthFrames)
        try appendSequenceSlot(to: mob, slotID: 1, editRate: clip.videoEditRate, mediaKind: "picture", length: clip.videoLengthFrames, component: pictureClip, physicalTrack: 1)

        let audioRate = AAFRational(Int64(clip.audioSampleRate), 1)
        for channel in 1...clip.audioChannels {
            let soundClip = try sourceClip(file: file, sourceMob: sourceMob, slotID: UInt32(channel + 1), mediaKind: "sound", length: clip.audioSampleLength)
            try soundClip.get("ChannelIDs")?.setDecodedValue([UInt32(channel)])
            let slot = try appendSequenceSlot(to: mob, slotID: UInt32(channel + 1), editRate: audioRate, mediaKind: "sound", length: clip.audioSampleLength, component: soundClip, physicalTrack: UInt32(channel))
            if channel > 1 {
                let helper = AAFTaggedValueHelper(try requireTaggedValueVector(on: slot, propertyName: "TimelineMobAttributeList"))
                try helper.set(0, for: "AudioMixerCompMute")
                try helper.set(0, for: "AudioMixerCompSolo")
            }
        }

        return mob
    }

    private func createCompositionMob(file: AAFFile, masterMob: AAFObject, clip: AAFQuickTimeLinkedClip, options: AAFQuickTimeSequenceWriterOptions) throws -> AAFObject {
        let mob = try file.create.CompositionMob(options.sequenceName)
        try mob.setMobUsage("Usage_TopLevel")

        let timecode = try file.create.Timecode(fps: clip.timecodeFPS, drop: false, length: clip.videoLengthFrames)
        try timecode.setTimecodeStart(clip.timecodeStartFrames)
        try appendSequenceSlot(to: mob, slotID: 1, editRate: clip.videoEditRate, mediaKind: "Timecode", length: clip.videoLengthFrames, component: timecode, physicalTrack: 1, slotName: "TC1")

        let pictureClip = try sourceClip(file: file, sourceMob: masterMob, slotID: 1, mediaKind: "picture", length: clip.videoLengthFrames)
        try appendSequenceSlot(to: mob, slotID: 2, editRate: clip.videoEditRate, mediaKind: "picture", length: clip.videoLengthFrames, component: pictureClip, physicalTrack: 1, slotName: "V1")

        let audioRate = AAFRational(Int64(clip.audioSampleRate), 1)
        for channel in 1...clip.audioChannels {
            let soundClip = try sourceClip(file: file, sourceMob: masterMob, slotID: UInt32(channel + 1), mediaKind: "sound", length: clip.audioSampleLength)
            try appendSequenceSlot(to: mob, slotID: UInt32(channel + 2), editRate: audioRate, mediaKind: "sound", length: clip.audioSampleLength, component: soundClip, physicalTrack: UInt32(channel), slotName: "A\(channel)")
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
        guard let mobID = try sourceMob.mobID else {
            throw AAFError.property("source mob has no MobID")
        }
        return try file.create.SourceClip(start: 0, length: length, mobID: mobID, slotID: slotID, mediaKind: mediaKind)
    }

    private func createVideoDescriptor(file: AAFFile, clip: AAFQuickTimeLinkedClip) throws -> AAFObject {
        let descriptor = try file.create.CDCIDescriptor()
        try descriptor.setFileDescriptorLength(clip.videoLengthFrames)
        try descriptor.setSampleRate(clip.videoEditRate)
        try descriptor.setContainerFormat(Self.avidContainerFormat)
        try applyAvidContainer(to: descriptor)
        try descriptor.locator.append(try createNetworkLocator(file: file, movieURL: clip.movieURL))

        try descriptor.get("ComponentWidth")?.setDecodedValue(UInt32(10))
        try descriptor.get("HorizontalSubsampling")?.setDecodedValue(UInt32(2))
        try descriptor.get("VerticalSubsampling")?.setDecodedValue(UInt32(1))
        try descriptor.get("ColorSiting")?.setDecodedValue("CoSiting")
        try descriptor.get("FrameLayout")?.setDecodedValue("FullFrame")
        try descriptor.get("VideoLineMap")?.setDecodedValue([Int32(0), Int32(0)])
        try descriptor.get("ImageAspectRatio")?.setDecodedValue(reducedAspectRatio(width: clip.width, height: clip.height))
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
        try descriptor.get("BlackReferenceLevel")?.setDecodedValue(UInt32(64))
        try descriptor.get("WhiteReferenceLevel")?.setDecodedValue(UInt32(940))
        try descriptor.get("ColorRange")?.setDecodedValue(UInt32(877))
        try descriptor.get("ImageAlignmentFactor")?.setDecodedValue(UInt32(0))
        try descriptor.get("CodingEquations")?.setDecodedValue("CodingEquations_ITU709")
        try descriptor.get("ColorPrimaries")?.setDecodedValue("ColorPrimaries_ITU709")
        try descriptor.get("TransferCharacteristic")?.setDecodedValue("TransferCharacteristic_ITU709")
        if let videoCompression = clip.videoCompression {
            try descriptor.get("Compression")?.setDecodedValue(videoCompression)
        }
        return descriptor
    }

    private func createAudioDescriptor(file: AAFFile, clip: AAFQuickTimeLinkedClip) throws -> AAFObject {
        let descriptor = try file.create.PCMDescriptor()
        try descriptor.setFileDescriptorLength(clip.audioSampleLength)
        try descriptor.setSampleRate(AAFRational(Int64(clip.audioSampleRate), 1))
        try descriptor.setContainerFormat(Self.avidContainerFormat)
        try applyAvidContainer(to: descriptor)
        try descriptor.locator.append(try createNetworkLocator(file: file, movieURL: clip.movieURL))

        try descriptor.get("DataOffset")?.setDecodedValue(Int32(0))
        try descriptor.get("AudioSamplingRate")?.setDecodedValue(AAFRational(Int64(clip.audioSampleRate), 1))
        try descriptor.get("Channels")?.setDecodedValue(UInt32(clip.audioChannels))
        try descriptor.get("AverageBPS")?.setDecodedValue(UInt32(clip.audioAverageBytesPerSecond))
        try descriptor.get("QuantizationBits")?.setDecodedValue(UInt32(clip.audioQuantizationBits))
        try descriptor.get("BlockAlign")?.setDecodedValue(UInt16(clip.audioBlockAlign))
        try descriptor.get("SequenceOffset")?.setDecodedValue(UInt8(0))
        try descriptor.get("DialNorm")?.setDecodedValue(Int8(27))
        try descriptor.get("AudioRefLevel")?.setDecodedValue(Int8(-20))
        try descriptor.get("ElectroSpatial")?.setDecodedValue("ElectroSpatialFormulation_SingleChannelMode")
        try descriptor.get("Locked")?.setDecodedValue(false)
        return descriptor
    }

    private func createMultipleDescriptor(file: AAFFile, clip: AAFQuickTimeLinkedClip) throws -> AAFObject {
        let descriptor = try file.create.MultipleDescriptor()
        try descriptor.setFileDescriptorLength(clip.videoLengthFrames)
        try descriptor.setSampleRate(clip.videoEditRate)
        try descriptor.setContainerFormat(Self.avidContainerFormat)
        try applyAvidContainer(to: descriptor)
        try descriptor.locator.append(try createNetworkLocator(file: file, movieURL: clip.movieURL))
        try descriptor.strongReferenceVector(named: "FileDescriptors").setObjects([
            try createVideoDescriptor(file: file, clip: clip),
            try createAudioDescriptor(file: file, clip: clip)
        ])
        return descriptor
    }

    private func applyAvidContainer(to descriptor: AAFObject) throws {
        try descriptor.setMediaContainerGUID(Self.avidAMAContainerGUID)
        try descriptor.setContainerHandlerGUID(Self.avidAMAContainerHandlerGUID)
    }

    private func createNetworkLocator(file: AAFFile, movieURL: URL) throws -> AAFObject {
        try file.create.NetworkLocator(Self.avidURLString(for: movieURL))
    }

    private static func avidURLString(for movieURL: URL) -> String {
        var path = movieURL.path
        if path.hasPrefix("/Volumes/") {
            path.removeFirst("/Volumes".count)
        }
        let encodedPath = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        return "file://\(encodedPath)"
    }

    private func applyAvidFileMobAttributes(to mob: AAFObject, clip: AAFQuickTimeLinkedClip, audioRate: Int64, audioLength: Int64, physicalTrack: Int64? = nil) throws {
        let helper = try mobAttributeHelper(on: mob)
        try helper.set(2, for: "_VERSION")
        try helper.set(audioRate, for: "_SAVED_AAF_AUDIO_RATE_NUM")
        try helper.set(1, for: "_SAVED_AAF_AUDIO_RATE_DEN")
        try helper.set(audioLength, for: "_SAVED_AAF_AUDIO_LENGTH")
        if let physicalTrack {
            try helper.set(physicalTrack, for: "_SAVED_AAF_PHYSICAL_TRACK_NUMBER")
        }
        try helper.set(clip.fileModificationUnixTime, for: "_AMA_FILE_DATE_TIME")
        if !clip.projectName.isEmpty {
            try helper.set(clip.projectName, for: "_PJ")
        }
    }

    private func applyImportedSourceAttributes(to mob: AAFObject, clip: AAFQuickTimeLinkedClip) throws {
        let helper = try mobAttributeHelper(on: mob)
        try helper.set(2, for: "_VERSION")
        try helper.set(Int64(clip.audioSampleRate), for: "_SAVED_AAF_AUDIO_RATE_NUM")
        try helper.set(1, for: "_SAVED_AAF_AUDIO_RATE_DEN")
        try helper.set(0, for: "_SAVED_AAF_AUDIO_LENGTH")
        try helper.set(2, for: "_SAVED_AAF_PHYSICAL_TRACK_NUMBER")
    }

    private func applyMasterMobAttributes(to mob: AAFObject, clip: AAFQuickTimeLinkedClip) throws {
        let helper = try mobAttributeHelper(on: mob)
        let channelList = "ST:" + (1...clip.audioChannels).map { "A\($0)" }.joined() + ","
        try helper.set(2, for: "_VERSION")
        try helper.set(Int64(clip.audioSampleRate), for: "_SAVED_AAF_AUDIO_RATE_NUM")
        try helper.set(1, for: "_SAVED_AAF_AUDIO_RATE_DEN")
        try helper.set(clip.audioSampleLength, for: "_SAVED_AAF_AUDIO_LENGTH")
        try helper.set(1, for: "_IMPORTED_AMA")
        try helper.set(channelList, for: "_ORIGINAL_CHANNEL_GROUP_LIST")
        try helper.set(0, for: "_IGNOREALPHA")
        try helper.set(1, for: "_INVERTALPHA")
        try helper.set(1, for: "_SPANNEDUSINGFILLER")
        if !clip.projectName.isEmpty {
            try helper.set(clip.projectName, for: "_PJ")
        }
        try helper.set(1, for: "_BOUNDS_REFORMATTING_OPTION")
        try helper.set(channelList, for: "_CHANNEL_GROUP_LIST")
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
}
