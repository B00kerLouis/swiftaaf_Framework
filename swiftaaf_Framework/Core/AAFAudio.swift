import Foundation

public struct AAFPCMProfile: Equatable {
    public let sampleFormat: String
    public let sampleRate: Int
}

public final class AAFWaveReader {
    public static let waveExtensiblePCM: UInt16 = 0xfffe

    private let bytes: [UInt8]
    private let dataRange: Range<Int>
    private var framePosition = 0

    public let channels: Int
    public let frameRate: Int
    public let sampleWidth: Int
    public let blockAlign: Int
    public let frameCount: Int

    public convenience init(path: String) throws {
        try self.init(url: URL(fileURLWithPath: path))
    }

    public init(url: URL) throws {
        self.bytes = Array(try Data(contentsOf: url))
        guard bytes.count >= 12,
              String(bytes: bytes[0..<4], encoding: .ascii) == "RIFF",
              String(bytes: bytes[8..<12], encoding: .ascii) == "WAVE" else {
            throw AAFError.invalidValue("not a RIFF/WAVE file")
        }

        var offset = 12
        var parsedChannels: Int?
        var parsedFrameRate: Int?
        var parsedSampleWidth: Int?
        var parsedBlockAlign: Int?
        var parsedDataRange: Range<Int>?

        while offset + 8 <= bytes.count {
            let chunkID = String(bytes: bytes[offset..<(offset + 4)], encoding: .ascii) ?? ""
            let chunkSize = Int(Self.readUInt32LE(bytes, offset + 4))
            let chunkStart = offset + 8
            let chunkEnd = chunkStart + chunkSize
            guard chunkEnd <= bytes.count else {
                throw AAFError.invalidValue("truncated WAVE chunk: \(chunkID)")
            }

            if chunkID == "fmt " {
                guard chunkSize >= 16 else {
                    throw AAFError.invalidValue("WAVE fmt chunk is too small")
                }
                let formatTag = Self.readUInt16LE(bytes, chunkStart)
                guard formatTag == 1 || formatTag == Self.waveExtensiblePCM else {
                    throw AAFError.invalidValue("unknown WAVE format: \(formatTag)")
                }
                let channels = Int(Self.readUInt16LE(bytes, chunkStart + 2))
                let frameRate = Int(Self.readUInt32LE(bytes, chunkStart + 4))
                let blockAlign = Int(Self.readUInt16LE(bytes, chunkStart + 12))
                let bitsPerSample = Int(Self.readUInt16LE(bytes, chunkStart + 14))
                let sampleWidth = (bitsPerSample + 7) / 8
                guard sampleWidth == 2 || sampleWidth == 3 else {
                    throw AAFError.invalidValue("unsupported sample width: \(sampleWidth)")
                }
                parsedChannels = channels
                parsedFrameRate = frameRate
                parsedSampleWidth = sampleWidth
                parsedBlockAlign = blockAlign
            } else if chunkID == "data" {
                parsedDataRange = chunkStart..<chunkEnd
            }

            offset = chunkEnd + (chunkSize & 1)
        }

        guard let parsedChannels,
              let parsedFrameRate,
              let parsedSampleWidth,
              let parsedBlockAlign,
              let parsedDataRange else {
            throw AAFError.invalidValue("WAVE file is missing fmt or data chunk")
        }

        self.channels = parsedChannels
        self.frameRate = parsedFrameRate
        self.sampleWidth = parsedSampleWidth
        self.blockAlign = parsedBlockAlign
        self.dataRange = parsedDataRange
        self.frameCount = parsedDataRange.count / parsedBlockAlign
    }

    public func readFrames(_ count: Int) -> Data {
        let clampedCount = max(0, count)
        let start = dataRange.lowerBound + framePosition * blockAlign
        let byteCount = min(clampedCount * blockAlign, dataRange.upperBound - start)
        guard byteCount > 0 else {
            return Data()
        }
        framePosition += byteCount / blockAlign
        return Data(bytes[start..<(start + byteCount)])
    }

    public func readframes(_ count: Int) -> Data {
        readFrames(count)
    }

    public func getframerate() -> Int {
        frameRate
    }

    public func getnchannels() -> Int {
        channels
    }

    public func getsampwidth() -> Int {
        sampleWidth
    }

    public func getblockalign() -> Int {
        blockAlign
    }

    public func getnframes() -> Int {
        frameCount
    }

    private static func readUInt16LE(_ bytes: [UInt8], _ offset: Int) -> UInt16 {
        UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
    }

    private static func readUInt32LE(_ bytes: [UInt8], _ offset: Int) -> UInt32 {
        UInt32(bytes[offset])
            | (UInt32(bytes[offset + 1]) << 8)
            | (UInt32(bytes[offset + 2]) << 16)
            | (UInt32(bytes[offset + 3]) << 24)
    }
}

public enum AAFAudio {
    public static let pcmProfiles: [String: AAFPCMProfile] = [
        "pcm_32000_s16le": AAFPCMProfile(sampleFormat: "pcm_s16le", sampleRate: 32_000),
        "pcm_32000_s24le": AAFPCMProfile(sampleFormat: "pcm_s24le", sampleRate: 32_000),
        "pcm_44100_s16le": AAFPCMProfile(sampleFormat: "pcm_s16le", sampleRate: 44_100),
        "pcm_44100_s24le": AAFPCMProfile(sampleFormat: "pcm_s24le", sampleRate: 44_100),
        "pcm_48000_s16le": AAFPCMProfile(sampleFormat: "pcm_s16le", sampleRate: 48_000),
        "pcm_48000_s24le": AAFPCMProfile(sampleFormat: "pcm_s24le", sampleRate: 48_000)
    ]

    public static let audioFormatSizes: [String: (bits: Int, bytes: Int)] = [
        "s16": (16, 2),
        "s32": (32, 4),
        "flt": (32, 4),
        "dbl": (64, 8),
        "u8p": (8, 1),
        "s16p": (16, 2),
        "s32p": (32, 4),
        "fltp": (32, 4),
        "dblp": (64, 8),
        "s64": (64, 8),
        "s64p": (64, 8)
    ]

    public static func writeWAV(url: URL, channels: Int, sampleRate: Int, sampleWidth: Int, pcmData: Data) throws {
        guard channels > 0, sampleRate > 0, sampleWidth == 2 || sampleWidth == 3 else {
            throw AAFError.invalidValue("unsupported PCM WAVE format")
        }
        let blockAlign = channels * sampleWidth
        let byteRate = sampleRate * blockAlign
        let dataSize = pcmData.count
        let riffSize = 4 + (8 + 16) + (8 + dataSize)

        var output = Data()
        output.append(contentsOf: Array("RIFF".utf8))
        output.append(contentsOf: UInt32(riffSize).littleEndianBytes)
        output.append(contentsOf: Array("WAVE".utf8))
        output.append(contentsOf: Array("fmt ".utf8))
        output.append(contentsOf: UInt32(16).littleEndianBytes)
        output.append(contentsOf: UInt16(1).littleEndianBytes)
        output.append(contentsOf: UInt16(channels).littleEndianBytes)
        output.append(contentsOf: UInt32(sampleRate).littleEndianBytes)
        output.append(contentsOf: UInt32(byteRate).littleEndianBytes)
        output.append(contentsOf: UInt16(blockAlign).littleEndianBytes)
        output.append(contentsOf: UInt16(sampleWidth * 8).littleEndianBytes)
        output.append(contentsOf: Array("data".utf8))
        output.append(contentsOf: UInt32(dataSize).littleEndianBytes)
        output.append(pcmData)
        if dataSize % 2 == 1 {
            output.append(0)
        }
        try output.write(to: url, options: .atomic)
    }
}
