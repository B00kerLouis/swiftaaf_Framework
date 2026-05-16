import Foundation

public enum CFBConstants {
    public static let difSect: UInt32 = 0xffff_fffc
    public static let fatSect: UInt32 = 0xffff_fffd
    public static let endOfChain: UInt32 = 0xffff_fffe
    public static let freeSect: UInt32 = 0xffff_ffff
    public static let rangeLockSect: UInt32 = (0x7fff_ff00 / 4096) - 1
    public static let maxRegularSect: UInt32 = 0xffff_fffa
    public static let maxRegularSID: UInt32 = 0xffff_fffa
    public static let maxDirectoryEntries: UInt32 = 0x00ff_ffff

    public static func isSpecialSector(_ sid: UInt32) -> Bool {
        sid == difSect || sid == fatSect || sid == endOfChain || sid == freeSect
    }

    public static func prettySector(_ sid: UInt32) -> String {
        switch sid {
        case difSect:
            return "DIFSECT"
        case fatSect:
            return "FATSECT"
        case endOfChain:
            return "ENDOFCHAIN"
        case freeSect:
            return "FREESECT"
        default:
            return "\(sid)"
        }
    }
}

public enum CFBDirectoryType: UInt8, CustomStringConvertible, Equatable {
    case empty = 0x00
    case storage = 0x01
    case stream = 0x02
    case lockBytes = 0x03
    case property = 0x04
    case rootStorage = 0x05
    case unknown = 0xff

    public init(rawByte: UInt8) {
        self = CFBDirectoryType(rawValue: rawByte) ?? .unknown
    }

    public var description: String {
        switch self {
        case .empty:
            return "empty"
        case .storage:
            return "storage"
        case .stream:
            return "stream"
        case .lockBytes:
            return "lock bytes"
        case .property:
            return "property"
        case .rootStorage:
            return "root storage"
        case .unknown:
            return "unknown"
        }
    }
}

public enum CFBDirectoryColor: UInt8, Equatable {
    case red = 0x00
    case black = 0x01
}
