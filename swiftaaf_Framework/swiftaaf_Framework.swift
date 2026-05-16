import Foundation

/// Public module metadata for the native Swift AAF framework.
public enum SwiftAAF {
    public static let version = "0.1.0"
    public static let implementation = "native-swift"
    public static let license = "AGPL-3.0-or-later"

    public static func open(_ path: String, mode: String = "r", sectorSize: Int = 4096) throws -> AAFFile {
        try AAFFile(path: path, mode: mode, sectorSize: sectorSize)
    }

    public static func open(_ url: URL, mode: String = "r", sectorSize: Int = 4096) throws -> AAFFile {
        try AAFFile(url: url, mode: mode, sectorSize: sectorSize)
    }
}
