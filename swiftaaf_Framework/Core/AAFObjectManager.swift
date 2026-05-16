import Foundation

public final class AAFObjectManager {
    public unowned let root: AAFFile
    private var pathCache: [String: AAFObject] = [:]
    public private(set) var modified: [String: AAFObject] = [:]

    public init(root: AAFFile) {
        self.root = root
    }

    public subscript(path: String) -> AAFObject? {
        get {
            pathCache[path]
        }
        set {
            pathCache[path] = newValue
        }
    }

    public func createTempDirectory() throws -> CFBDirectoryEntry {
        let path = "/tmp/" + UUID().uuidString.replacingOccurrences(of: "-", with: "/")
        return try root.cfb.makeDirectories(path)
    }

    public func create_temp_dir() throws -> CFBDirectoryEntry {
        try createTempDirectory()
    }

    public func removeTemp() throws {
        if try root.cfb.exists("/tmp") {
            try root.cfb.removeTree("/tmp")
        }
    }

    public func remove_temp() throws {
        try removeTemp()
    }

    public func addModified(_ object: AAFObject) throws {
        guard root.mode != .read else {
            throw AAFError.property("cannot modify read only file")
        }
        guard let directory = object.directory else {
            throw AAFError.property("cannot mark detached object as modified")
        }
        let path = directory.path()
        modified[path] = object
        pathCache[path] = object
    }

    public func add_modified(_ object: AAFObject) throws {
        try addModified(object)
    }

    @discardableResult
    public func pop(_ path: String) -> AAFObject? {
        let cached = pathCache.removeValue(forKey: path)
        let changed = modified.removeValue(forKey: path)
        return changed ?? cached
    }

    public func readObject(at path: String) throws -> AAFObject {
        if let object = pathCache[path] {
            return object
        }
        guard let directory = try root.cfb.find(path) else {
            throw AAFError.invalidValue("cannot find path: \(path)")
        }
        return try readObject(directory)
    }

    public func read_object(_ path: String) throws -> AAFObject {
        try readObject(at: path)
    }

    public func readObject(_ directory: CFBDirectoryEntry) throws -> AAFObject {
        let path = directory.path()
        if let object = pathCache[path] {
            return object
        }

        let object = AAFObject(classID: directory.classID, root: root, directory: directory)
        pathCache[path] = object
        try object.readProperties()
        return object
    }

    public func read_object(_ directory: CFBDirectoryEntry) throws -> AAFObject {
        try readObject(directory)
    }

    public func writeObjects(validate: Bool = true) throws {
        let paths = Array(modified.keys)
        for path in paths {
            guard let object = modified[path] else {
                continue
            }
            try object.writeProperties(validate: validate)
            modified.removeValue(forKey: path)
        }
    }

    public func write_objects() throws {
        try writeObjects()
    }
}
