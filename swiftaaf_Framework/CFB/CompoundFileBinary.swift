import Foundation

public enum CFBFileMode: Equatable {
    case read
    case readWrite
    case write
}

public final class CompoundFileBinary {
    public private(set) var data: Data
    public private(set) var mode: CFBFileMode
    private let fileURL: URL?

    public private(set) var magic: Data = Data()
    public private(set) var classID: AUID!
    public private(set) var minorVersion: UInt16 = 0
    public private(set) var majorVersion: UInt16 = 0
    public private(set) var byteOrder = "le"
    public private(set) var sectorSize: Int = 0
    public private(set) var miniStreamSectorSize: Int = 0
    public private(set) var directorySectorCount: UInt32 = 0
    public private(set) var fatSectorCount: UInt32 = 0
    public private(set) var directorySectorStart: UInt32 = CFBConstants.freeSect
    public private(set) var transactionSignature: UInt32 = 0
    public private(set) var minStreamMaxSize: UInt32 = 4096
    public private(set) var miniFATSectorStart: UInt32 = CFBConstants.freeSect
    public private(set) var miniFATSectorCount: UInt32 = 0
    public private(set) var difatSectorStart: UInt32 = CFBConstants.freeSect
    public private(set) var difatSectorCount: UInt32 = 0

    public private(set) var difat: [[UInt32]] = [[]]
    public private(set) var difatChain: [UInt32] = []
    public private(set) var fat: [UInt32] = []
    public private(set) var miniFAT: [UInt32] = []
    public private(set) var miniFATChain: [UInt32] = []
    public private(set) var directoryFATChain: [UInt32] = []
    public private(set) var miniStreamChain: [UInt32] = []
    public private(set) var root: CFBDirectoryEntry!

    private var directoryCache: [UInt32: CFBDirectoryEntry] = [:]
    private var childrenCache: [UInt32: [String: CFBDirectoryEntry]] = [:]
    private let sectorCache = LRUCache<UInt32, Data>(capacity: 512)
    private var modifiedDirectoryEntries: [UInt32: CFBDirectoryEntry] = [:]
    private var fatFreelist: [UInt32] = []
    private var miniFATFreelist: [UInt32] = []
    private var directoryFreelist: [UInt32] = []

    public convenience init(url: URL, mode: CFBFileMode = .read, sectorSize: Int = 4096) throws {
        switch mode {
        case .read, .readWrite:
            try self.init(data: Data(contentsOf: url), mode: mode, fileURL: url)
        case .write:
            try self.init(mode: .write, sectorSize: sectorSize, fileURL: url)
        }
    }

    public convenience init(path: String, mode: CFBFileMode = .read, sectorSize: Int = 4096) throws {
        try self.init(url: URL(fileURLWithPath: path), mode: mode, sectorSize: sectorSize)
    }

    public convenience init(data: Data) throws {
        try self.init(data: data, mode: .read, fileURL: nil)
    }

    public init(data: Data, mode: CFBFileMode = .read, fileURL: URL? = nil) throws {
        self.data = data
        self.mode = mode
        self.fileURL = fileURL
        try readHeader()
        try readFAT()
        _ = try readMiniFAT()

        directoryFATChain = try fatChain(startingAt: directorySectorStart)
        if directoryFATChain.count != Int(directorySectorCount) {
            directorySectorCount = UInt32(directoryFATChain.count)
        }

        root = try readDirectoryEntry(0, parent: nil)
        directoryCache[0] = root

        if miniFATSectorCount > 0, let rootSectorID = root.sectorID {
            miniStreamChain = try fatChain(startingAt: rootSectorID)
        }
    }

    public init(mode: CFBFileMode, sectorSize: Int = 4096, fileURL: URL? = nil) throws {
        guard mode != .read else {
            throw AAFError.compoundFileBinary("read mode requires existing CFB data")
        }

        self.data = Data()
        self.mode = mode
        self.fileURL = fileURL
        try setupEmpty(sectorSize: sectorSize)
        try writeHeader()
        try writeModifiedDirectoryEntries()
        try writeFAT()
    }

    public func open(_ path: String, mode: CFBStreamMode = .read) throws -> CFBStream {
        var entry = try find(path)

        if entry == nil {
            guard mode.canWrite else {
                throw AAFError.compoundFileBinary("stream does not exists: \(path)")
            }
            entry = try createDirectoryEntry(path: path, type: .stream, classID: nil)
        } else if mode == .write, let existing = entry {
            guard existing.isFile else {
                throw AAFError.compoundFileBinary("can only open stream type DirEntry's")
            }
            try freeFATChain(startingAt: existing.sectorID, miniFAT: existing.byteSize < UInt64(minStreamMaxSize))
            existing.sectorID = nil
            existing.byteSize = 0
            existing.classID = nil
        }

        return try open(entry!, mode: mode)
    }

    public func open(_ entry: CFBDirectoryEntry, mode: CFBStreamMode = .read) throws -> CFBStream {
        guard entry.isFile else {
            throw AAFError.compoundFileBinary("can only open stream type DirEntry's")
        }
        return try CFBStream(storage: self, directoryEntry: entry, mode: mode)
    }

    public func exists(_ path: String) throws -> Bool {
        try find(path) != nil
    }

    public func find(_ path: String) throws -> CFBDirectoryEntry? {
        if path == "/" {
            return root
        }

        let parts = path.split(separator: "/").map(String.init)
        guard !parts.isEmpty else {
            return root
        }

        var current = root!
        for (index, part) in parts.enumerated() {
            let children = try listDirectoryDictionary(current)
            guard let match = children[part] else {
                return nil
            }
            if index == parts.count - 1 {
                return match
            }
            current = match
        }
        return nil
    }

    public func listDirectory(_ path: String = "/") throws -> [CFBDirectoryEntry] {
        guard let entry = try find(path) else {
            throw AAFError.compoundFileBinary("unable to find dir: \(path)")
        }
        return try listDirectory(entry)
    }

    public func listDirectory(_ entry: CFBDirectoryEntry) throws -> [CFBDirectoryEntry] {
        Array(try listDirectoryDictionary(entry).values)
    }

    public func listDirectoryDictionary(_ entry: CFBDirectoryEntry) throws -> [String: CFBDirectoryEntry] {
        guard entry.isDirectory else {
            throw AAFError.compoundFileBinary("can only list storage types")
        }

        if let cached = childrenCache[entry.directoryID] {
            return cached
        }

        guard let child = try entry.child() else {
            childrenCache[entry.directoryID] = [:]
            return [:]
        }

        let directoryEntriesPerSector = sectorSize / 128
        let maxDirectoryEntries = Int(directorySectorCount) * directoryEntriesPerSector
        var result: [String: CFBDirectoryEntry] = [:]
        var stack = [child]
        var count = 0

        while let current = stack.popLast() {
            result[current.name] = current
            count += 1
            if count > maxDirectoryEntries {
                throw AAFError.compoundFileBinary("corrupt folder structure")
            }

            if let left = try current.left() {
                stack.append(left)
            }
            if let right = try current.right() {
                stack.append(right)
            }
        }

        childrenCache[entry.directoryID] = result
        return result
    }

    public func walk(_ path: String = "/", topDown: Bool = true) throws -> [(root: CFBDirectoryEntry, storages: [CFBDirectoryEntry], streams: [CFBDirectoryEntry])] {
        guard let start = try find(path), start.isDirectory else {
            throw AAFError.compoundFileBinary("can only walk storage types")
        }

        if topDown {
            return try walkTopDown(start)
        }
        return try walkBottomUp(start)
    }

    func readDirectoryEntry(_ directoryID: UInt32?, parent: CFBDirectoryEntry?) throws -> CFBDirectoryEntry? {
        guard let directoryID else {
            return nil
        }

        if let entry = directoryCache[directoryID] {
            if entry.parent == nil {
                entry.parent = parent
            }
            return entry
        }

        let streamPosition = Int(directoryID) * 128
        let chainIndex = streamPosition / sectorSize
        let sidOffset = streamPosition % sectorSize
        guard chainIndex < directoryFATChain.count else {
            throw AAFError.compoundFileBinary("directory FAT chain ended before directory entry \(directoryID)")
        }

        let sid = directoryFATChain[chainIndex]
        let sectorData = try readSectorData(sid)
        let entryData = Array(sectorData[sidOffset..<(sidOffset + 128)])
        let entry = CFBDirectoryEntry(storage: self, directoryID: directoryID, data: entryData, parent: parent)
        directoryCache[directoryID] = entry
        return entry
    }

    func readSectorData(_ sid: UInt32) throws -> Data {
        if let cached = sectorCache.get(sid) {
            return cached
        }

        guard sid <= CFBConstants.maxRegularSID else {
            throw AAFError.compoundFileBinary("cannot read special sector \(CFBConstants.prettySector(sid))")
        }

        let offset = (Int(sid) + 1) * sectorSize
        var sectorData = Data(repeating: 0, count: sectorSize)
        if offset < data.count {
            let available = min(sectorSize, data.count - offset)
            sectorData.replaceSubrange(0..<available, with: data[offset..<(offset + available)])
        }
        sectorCache.set(sectorData, forKey: sid)
        return sectorData
    }

    public func fatChain(startingAt startSID: UInt32, miniFAT: Bool = false) throws -> [UInt32] {
        let table = miniFAT ? self.miniFAT : fat
        let tableName = miniFAT ? "MINIFAT" : "FAT"

        if startSID == CFBConstants.endOfChain ||
            startSID == CFBConstants.freeSect ||
            startSID == CFBConstants.difSect ||
            startSID == CFBConstants.fatSect {
            return []
        }

        var tortoise = startSID
        var hare = startSID
        var sectors: [UInt32] = []

        while hare != CFBConstants.endOfChain {
            guard Int(hare) < table.count else {
                throw AAFError.compoundFileBinary("\(tableName) chain sector \(hare) out of range")
            }
            sectors.append(hare)
            hare = table[Int(hare)]

            if tortoise != CFBConstants.endOfChain {
                guard Int(tortoise) < table.count else {
                    throw AAFError.compoundFileBinary("\(tableName) chain sector \(tortoise) out of range")
                }
                tortoise = table[Int(tortoise)]
                if tortoise != CFBConstants.endOfChain {
                    guard Int(tortoise) < table.count else {
                        throw AAFError.compoundFileBinary("\(tableName) chain sector \(tortoise) out of range")
                    }
                    tortoise = table[Int(tortoise)]
                    if tortoise == hare {
                        throw AAFError.compoundFileBinary("cyclic \(tableName) fat chain found starting at \(startSID)")
                    }
                }
            }
        }

        return sectors
    }

    public func makeDirectory(_ path: String, classID: AUID? = nil) throws -> CFBDirectoryEntry {
        try createDirectoryEntry(path: path, type: .storage, classID: classID)
    }

    public func makedir(_ path: String, classID: AUID? = nil) throws -> CFBDirectoryEntry {
        try makeDirectory(path, classID: classID)
    }

    @discardableResult
    public func makeDirectories(_ path: String) throws -> CFBDirectoryEntry {
        precondition(path.hasPrefix("/"), "CFB paths must be absolute")

        var current = ""
        for part in path.split(separator: "/").map(String.init) {
            current += "/" + part
            if try !exists(current) {
                _ = try makeDirectory(current)
            }
        }
        guard let entry = try find(path) else {
            throw AAFError.compoundFileBinary("unable to create directory: \(path)")
        }
        return entry
    }

    @discardableResult
    public func makedirs(_ path: String) throws -> CFBDirectoryEntry {
        try makeDirectories(path)
    }

    public func touch(_ path: String) throws -> CFBDirectoryEntry {
        if let entry = try find(path) {
            return entry
        }
        return try createDirectoryEntry(path: path, type: .stream, classID: nil)
    }

    public func remove(_ path: String) throws {
        guard let entry = try find(path) else {
            throw AAFError.compoundFileBinary("\(path) does not exists")
        }
        guard !entry.isRoot else {
            throw AAFError.compoundFileBinary("can not remove root entry")
        }
        if entry.type == .storage, entry.childID != nil {
            throw AAFError.compoundFileBinary("storage contains children")
        }

        try detach(entry)
        if entry.isFile {
            try freeFATChain(startingAt: entry.sectorID, miniFAT: entry.byteSize < UInt64(minStreamMaxSize))
        }
        freeDirectoryEntry(entry)
    }

    public func removeTree(_ path: String) throws {
        guard let entry = try find(path), !entry.isRoot else {
            throw AAFError.compoundFileBinary("can not remove root entry")
        }

        let frames = try walk(path, topDown: false)
        for frame in frames {
            for stream in frame.streams {
                try freeFATChain(startingAt: stream.sectorID, miniFAT: stream.byteSize < UInt64(minStreamMaxSize))
                freeDirectoryEntry(stream)
            }
            for storage in frame.storages {
                freeDirectoryEntry(storage)
            }
            frame.root.childID = nil
        }

        try remove(path)
    }

    public func rmtree(_ path: String) throws {
        try removeTree(path)
    }

    public func listdir(_ path: String = "/") throws -> [CFBDirectoryEntry] {
        try listDirectory(path)
    }

    public func listdir(_ entry: CFBDirectoryEntry) throws -> [CFBDirectoryEntry] {
        try listDirectory(entry)
    }

    public func listdirDictionary(_ entry: CFBDirectoryEntry) throws -> [String: CFBDirectoryEntry] {
        try listDirectoryDictionary(entry)
    }

    public func listdir_dict(_ entry: CFBDirectoryEntry) throws -> [String: CFBDirectoryEntry] {
        try listDirectoryDictionary(entry)
    }

    @discardableResult
    public func move(_ sourcePath: String, to destinationPath: String) throws -> CFBDirectoryEntry {
        guard let source = try find(sourcePath) else {
            throw AAFError.compoundFileBinary("src path does not exist: \(sourcePath)")
        }

        var resolvedDestination = destinationPath
        if resolvedDestination.hasSuffix("/") {
            resolvedDestination += source.name
        }

        if try exists(resolvedDestination) {
            throw AAFError.compoundFileBinary("dst path already exist: \(resolvedDestination)")
        }
        if sourcePath == "/" || resolvedDestination == "/" {
            throw AAFError.compoundFileBinary("cannot overwrite root dir")
        }

        let (dirname, basename) = splitCFBPath(resolvedDestination)
        guard let destinationParent = try find(dirname) else {
            throw AAFError.compoundFileBinary("src path does not exist: \(dirname)")
        }
        guard destinationParent.isDirectory else {
            throw AAFError.compoundFileBinary("dst dirname cannot be stream: \(dirname)")
        }

        try detach(source)
        source.name = basename
        try destinationParent.addChild(source)
        return source
    }

    public func close() throws {
        guard mode != .read else {
            return
        }

        if root.sectorID != nil {
            var lastUsedSector = 0
            for (index, value) in miniFAT.enumerated() where value != CFBConstants.freeSect {
                lastUsedSector = index + 1
            }
            let miniStreamByteSize = UInt64(lastUsedSector * miniStreamSectorSize)
            root.byteSize = miniStreamByteSize
            let stream = try CFBStream(storage: self, directoryEntry: root, mode: .readWrite)
            try stream.truncate(miniStreamByteSize)
        }

        try writeHeader()
        try writeDIFAT()
        try writeFAT()
        try writeMiniFAT()
        try writeDirectoryEntries()

        var lastUsedSector = 0
        for (index, value) in fat.enumerated() where value != CFBConstants.freeSect {
            lastUsedSector = index + 1
        }
        let byteCount = (lastUsedSector + 1) * sectorSize
        if data.count > byteCount {
            data = data.subdata(in: 0..<byteCount)
        }

        if let fileURL {
            try data.write(to: fileURL, options: .atomic)
        }
    }

    public func save(to url: URL) throws {
        try close()
        try data.write(to: url, options: .atomic)
    }

    func markDirectoryEntryModified(_ entry: CFBDirectoryEntry) {
        guard mode != .read else {
            return
        }
        modifiedDirectoryEntries[entry.directoryID] = entry
    }

    func cacheChild(_ entry: CFBDirectoryEntry, under parent: CFBDirectoryEntry) {
        if childrenCache[parent.directoryID] != nil {
            childrenCache[parent.directoryID]?[entry.name] = entry
        }
    }

    func writeBytes(_ bytes: some Collection<UInt8>, toSector sid: UInt32, offset: Int) throws {
        guard sid <= CFBConstants.maxRegularSID else {
            throw AAFError.compoundFileBinary("cannot write special sector \(CFBConstants.prettySector(sid))")
        }
        guard offset >= 0, offset <= sectorSize else {
            throw AAFError.invalidValue("sector offset out of range")
        }
        guard offset + bytes.count <= sectorSize else {
            throw AAFError.invalidValue("write exceeds sector boundary")
        }

        let absoluteOffset = (Int(sid) + 1) * sectorSize + offset
        writeBytes(bytes, at: absoluteOffset)
        sectorCache.removeValue(forKey: sid)
    }

    func fatChainAppend(after lastSectorID: UInt32?, miniFAT: Bool = false) throws -> UInt32 {
        let sector = try (miniFAT ? nextFreeMiniFATSector() : nextFreeSector())
        setFATEntry(sector, to: CFBConstants.endOfChain, miniFAT: miniFAT)

        if let lastSectorID {
            setFATEntry(lastSectorID, to: sector, miniFAT: miniFAT)
        }

        return sector
    }

    func freeFATChain(startingAt startSID: UInt32?, miniFAT: Bool = false) throws {
        guard let startSID else {
            return
        }

        for sid in try fatChain(startingAt: startSID, miniFAT: miniFAT) {
            setFATEntry(sid, to: CFBConstants.freeSect, miniFAT: miniFAT)
            if miniFAT {
                miniFATFreelist.insert(sid, at: 0)
            } else {
                fatFreelist.insert(sid, at: 0)
            }
        }
    }

    func setFATEntry(_ sid: UInt32, to value: UInt32, miniFAT: Bool = false) {
        if miniFAT {
            self.miniFAT[Int(sid)] = value
        } else {
            fat[Int(sid)] = value
        }
    }

    private func createDirectoryEntry(path: String, type: CFBDirectoryType, classID: AUID?) throws -> CFBDirectoryEntry {
        if try exists(path) {
            throw AAFError.compoundFileBinary("\(path) already exists")
        }

        let (dirname, basename) = splitCFBPath(path)
        guard !basename.isEmpty else {
            throw AAFError.compoundFileBinary("invalid CFB path: \(path)")
        }
        guard let parent = try find(dirname) else {
            throw AAFError.compoundFileBinary("parent dirname does not exist: \(dirname)")
        }
        guard parent.isDirectory else {
            throw AAFError.compoundFileBinary("can not add entry to non storage type")
        }

        let directoryID = try nextFreeDirectoryID()
        let entry = CFBDirectoryEntry(storage: self, directoryID: directoryID, data: Array(repeating: 0, count: 128), parent: parent)
        entry.leftID = nil
        entry.rightID = nil
        entry.childID = nil
        entry.sectorID = nil
        entry.name = basename
        entry.type = type
        entry.classID = classID

        directoryCache[directoryID] = entry
        try parent.addChild(entry)
        return entry
    }

    private func detach(_ entry: CFBDirectoryEntry) throws {
        guard let parent = entry.parent else {
            throw AAFError.compoundFileBinary("entry has no parent")
        }

        let remaining = try listDirectory(parent).filter { $0 !== entry }
        parent.childID = nil
        childrenCache[parent.directoryID] = [:]

        for child in remaining {
            child.leftID = nil
            child.rightID = nil
            try parent.addChild(child)
        }

        entry.leftID = nil
        entry.rightID = nil
        entry.parent = nil
    }

    private func freeDirectoryEntry(_ entry: CFBDirectoryEntry) {
        directoryFreelist.append(entry.directoryID)
        directoryCache.removeValue(forKey: entry.directoryID)
        childrenCache.removeValue(forKey: entry.directoryID)
        modifiedDirectoryEntries.removeValue(forKey: entry.directoryID)
    }

    private func splitCFBPath(_ path: String) -> (dirname: String, basename: String) {
        let trimmed = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !trimmed.isEmpty else {
            return ("/", "")
        }
        let parts = trimmed.split(separator: "/").map(String.init)
        let basename = parts.last ?? ""
        if parts.count <= 1 {
            return ("/", basename)
        }
        return ("/" + parts.dropLast().joined(separator: "/"), basename)
    }

    private func setupEmpty(sectorSize: Int) throws {
        guard sectorSize == 4096 || sectorSize == 512 else {
            throw AAFError.invalidValue("sector size must be 4096 or 512")
        }

        classID = try sectorSize == 4096
            ? AUID("0d010201-0200-0000-060e-2b3403020101")
            : AUID("42464141-000d-4d4f-060e-2b34010101ff")
        minorVersion = 62
        majorVersion = 4
        byteOrder = "le"
        self.sectorSize = sectorSize
        miniStreamSectorSize = 64
        directorySectorCount = 1
        fatSectorCount = 1
        directorySectorStart = 0
        transactionSignature = 1
        minStreamMaxSize = 4096
        miniFATSectorStart = CFBConstants.freeSect
        miniFATSectorCount = 0
        difatSectorStart = CFBConstants.freeSect
        difatSectorCount = 0

        difat = [Array(repeating: CFBConstants.freeSect, count: 109)]
        difat[0][0] = 1
        difatChain = []
        miniFATChain = []
        directoryFATChain = [0]
        miniStreamChain = []

        fat = Array(repeating: CFBConstants.freeSect, count: sectorSize / 4)
        fat[0] = CFBConstants.endOfChain
        fat[1] = CFBConstants.fatSect
        fatFreelist = Array(2..<UInt32(sectorSize / 4))
        miniFAT = []
        miniFATFreelist = []
        directoryFreelist = []

        let rootEntry = CFBDirectoryEntry(storage: self, directoryID: 0, data: Array(repeating: 0, count: 128))
        root = rootEntry
        directoryCache[0] = rootEntry
        rootEntry.leftID = nil
        rootEntry.rightID = nil
        rootEntry.childID = nil
        rootEntry.name = "Root Entry"
        rootEntry.sectorID = nil
        rootEntry.type = .rootStorage
        rootEntry.classID = try AUID("b3b398a5-1c90-11d4-8053-080036210804")
    }

    private func nextFreeDirectoryID() throws -> UInt32 {
        if !directoryFreelist.isEmpty {
            return directoryFreelist.removeFirst()
        }

        let last = directoryFATChain.last
        let sector = try fatChainAppend(after: last)
        directoryFATChain.append(sector)
        directorySectorCount += 1
        try clearSector(sector)

        let firstDirectoryID = UInt32((directoryFATChain.count - 1) * sectorSize / 128)
        let lastDirectoryID = firstDirectoryID + UInt32(sectorSize / 128)
        directoryFreelist.append(contentsOf: firstDirectoryID..<lastDirectoryID)
        return try nextFreeDirectoryID()
    }

    private func nextFreeMiniFATSector() throws -> UInt32 {
        let miniSectorsPerFullSector = sectorSize / miniStreamSectorSize
        let streamSectors = miniStreamChain.count * miniSectorsPerFullSector

        if !miniFATFreelist.isEmpty {
            let sid = miniFATFreelist.removeFirst()
            if Int(sid) + 1 > streamSectors {
                try growMiniStream()
            }
            return sid
        }

        let sid = try nextFreeSector()
        let start = miniFAT.count
        let end = start + sectorSize / 4
        miniFAT.append(contentsOf: Array(repeating: CFBConstants.freeSect, count: end - start))
        miniFATFreelist.append(contentsOf: (start..<end).map(UInt32.init))

        if miniFATSectorCount == 0 {
            miniFATSectorCount = 1
            miniFATSectorStart = sid
        } else {
            miniFATSectorCount += 1
            if let last = miniFATChain.last {
                fat[Int(last)] = sid
            }
        }

        miniFATChain.append(sid)
        fat[Int(sid)] = CFBConstants.endOfChain
        return try nextFreeMiniFATSector()
    }

    private func nextFreeSector() throws -> UInt32 {
        while !fatFreelist.isEmpty {
            let sid = fatFreelist.removeFirst()
            guard Int(sid) < fat.count, fat[Int(sid)] == CFBConstants.freeSect else {
                continue
            }
            if sid == CFBConstants.rangeLockSect, sectorSize == 4096 {
                fat[Int(sid)] = CFBConstants.endOfChain
                continue
            }
            return sid
        }

        var slot = firstFreeDIFATSlot()
        var newDIFATSector: UInt32?

        if slot == nil {
            let difatSID = UInt32(fat.count + 1)
            newDIFATSector = difatSID
            if difatSectorCount == 0 {
                difatSectorStart = difatSID
                difatSectorCount = 1
            } else {
                difat[difat.count - 1][difat[difat.count - 1].count - 1] = difatSID
                difatSectorCount += 1
            }

            var table = Array(repeating: CFBConstants.freeSect, count: sectorSize / 4)
            table[table.count - 1] = CFBConstants.endOfChain
            difat.append(table)
            slot = firstFreeDIFATSlot()
        }

        guard let (difatTable, difatIndex) = slot else {
            throw AAFError.compoundFileBinary("unable to allocate DIFAT slot")
        }

        let newFATSector = UInt32(fat.count)
        difat[difatTable][difatIndex] = newFATSector

        let start = fat.count
        let end = start + sectorSize / 4
        fat.append(contentsOf: Array(repeating: CFBConstants.freeSect, count: end - start))

        var nonFree = Set<UInt32>([newFATSector])
        if let newDIFATSector {
            nonFree.insert(newDIFATSector)
        }
        if CFBConstants.rangeLockSect > UInt32(start),
           CFBConstants.rangeLockSect < UInt32(end),
           sectorSize == 4096 {
            nonFree.insert(CFBConstants.rangeLockSect)
            fat[Int(CFBConstants.rangeLockSect)] = CFBConstants.endOfChain
        }

        fatFreelist.append(contentsOf: (UInt32(start)..<UInt32(end)).filter { !nonFree.contains($0) })
        fat[Int(newFATSector)] = CFBConstants.fatSect
        fatSectorCount += 1
        if let newDIFATSector {
            fat[Int(newDIFATSector)] = CFBConstants.difSect
        }

        return try nextFreeSector()
    }

    private func firstFreeDIFATSlot() -> (table: Int, index: Int)? {
        for tableIndex in difat.indices {
            let end = tableIndex == 0 ? difat[tableIndex].count : difat[tableIndex].count - 1
            for index in 0..<end where difat[tableIndex][index] == CFBConstants.freeSect {
                return (tableIndex, index)
            }
        }
        return nil
    }

    private func growMiniStream() throws {
        let sid = try nextFreeSector()
        if let last = miniStreamChain.last {
            fat[Int(last)] = sid
            miniStreamChain.append(sid)
        } else {
            miniStreamChain = [sid]
            root.sectorID = sid
        }
        fat[Int(sid)] = CFBConstants.endOfChain
        try clearSector(sid)
    }

    private func clearSector(_ sid: UInt32) throws {
        try writeBytes(Array(repeating: UInt8(0), count: sectorSize), toSector: sid, offset: 0)
    }

    private func writeBytes(_ bytes: some Collection<UInt8>, at offset: Int) {
        let byteArray = Array(bytes)
        ensureDataSize(offset + byteArray.count)
        data.replaceSubrange(offset..<(offset + byteArray.count), with: byteArray)
    }

    private func ensureDataSize(_ count: Int) {
        if data.count < count {
            data.append(contentsOf: Array(repeating: UInt8(0), count: count - data.count))
        }
    }

    private func writeHeader() throws {
        var writer = EndianDataWriter()
        writer.writeData(Data([0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1]))
        writer.writeData(Data(classID.bytesLE))
        writer.writeUInt16LE(minorVersion)
        writer.writeUInt16LE(majorVersion)
        writer.writeUInt16LE(0xfffe)
        writer.writeUInt16LE(UInt16(log2(Double(sectorSize))))
        writer.writeUInt16LE(UInt16(log2(Double(miniStreamSectorSize))))
        writer.writeData(Data(repeating: 0, count: 6))
        writer.writeUInt32LE(directorySectorCount)
        writer.writeUInt32LE(fatSectorCount)
        writer.writeUInt32LE(directorySectorStart)
        writer.writeUInt32LE(transactionSignature)
        writer.writeUInt32LE(minStreamMaxSize)
        writer.writeUInt32LE(miniFATSectorStart)
        writer.writeUInt32LE(miniFATSectorCount)
        writer.writeUInt32LE(difatSectorStart)
        writer.writeUInt32LE(difatSectorCount)

        for index in 0..<109 {
            writer.writeUInt32LE(difat[0][index])
        }

        if writer.data.count < sectorSize {
            writer.writeData(Data(repeating: 0, count: sectorSize - writer.data.count))
        }
        writeBytes(writer.data, at: 0)
    }

    private func writeDIFAT() throws {
        guard difatSectorCount > 0 else {
            return
        }

        var sid = difatSectorStart
        for table in difat.dropFirst() {
            guard sid <= CFBConstants.maxRegularSID else {
                throw AAFError.compoundFileBinary("bad DIFAT sector type")
            }
            var writer = EndianDataWriter()
            for value in table {
                writer.writeUInt32LE(value)
            }
            try writeBytes(writer.data, toSector: sid, offset: 0)
            sid = table.last ?? CFBConstants.endOfChain
        }
    }

    private func writeFAT() throws {
        let fatSectors = iterDIFAT().filter { $0 <= CFBConstants.maxRegularSID }
        let requiredSectorCount = fat.count * 4 / sectorSize
        guard fatSectors.count == requiredSectorCount else {
            throw AAFError.compoundFileBinary("DIFAT does not have enough FAT sector entries")
        }

        let entriesPerSector = sectorSize / 4
        for (sectorIndex, sid) in fatSectors.enumerated() {
            var writer = EndianDataWriter()
            let start = sectorIndex * entriesPerSector
            let end = start + entriesPerSector
            for value in fat[start..<end] {
                writer.writeUInt32LE(value)
            }
            try writeBytes(writer.data, toSector: sid, offset: 0)
        }
    }

    private func writeMiniFAT() throws {
        guard miniFATSectorCount > 0 else {
            return
        }

        let entriesPerSector = sectorSize / 4
        for (sectorIndex, sid) in (try fatChain(startingAt: miniFATSectorStart)).enumerated() {
            var writer = EndianDataWriter()
            let start = sectorIndex * entriesPerSector
            let end = min(start + entriesPerSector, miniFAT.count)
            for value in miniFAT[start..<end] {
                writer.writeUInt32LE(value)
            }
            if writer.data.count < sectorSize {
                writer.writeData(Data(repeating: 0xff, count: sectorSize - writer.data.count))
            }
            try writeBytes(writer.data, toSector: sid, offset: 0)
        }
    }

    private func writeModifiedDirectoryEntries() throws {
        for directoryID in modifiedDirectoryEntries.keys.sorted() {
            guard let entry = modifiedDirectoryEntries[directoryID] else {
                continue
            }

            let position = try directoryEntryPosition(directoryID)
            writeBytes(entry.data, at: position)
            if let sid = try? directoryEntrySIDOffset(directoryID).sid {
                sectorCache.removeValue(forKey: sid)
            }
        }
        modifiedDirectoryEntries = [:]
    }

    private func writeDirectoryEntries() throws {
        try writeModifiedDirectoryEntries()
        let empty = Array(repeating: UInt8(0), count: 128)
        for directoryID in directoryFreelist.sorted() {
            let position = try directoryEntryPosition(directoryID)
            writeBytes(empty, at: position)
        }
    }

    private func directoryEntrySIDOffset(_ directoryID: UInt32) throws -> (sid: UInt32, offset: Int) {
        let streamPosition = Int(directoryID) * 128
        let chainIndex = streamPosition / sectorSize
        let sidOffset = streamPosition % sectorSize
        guard chainIndex < directoryFATChain.count else {
            throw AAFError.compoundFileBinary("directory FAT chain ended before directory entry \(directoryID)")
        }
        return (directoryFATChain[chainIndex], sidOffset)
    }

    private func directoryEntryPosition(_ directoryID: UInt32) throws -> Int {
        let pair = try directoryEntrySIDOffset(directoryID)
        return (Int(pair.sid) + 1) * sectorSize + pair.offset
    }

    private func readHeader() throws {
        var reader = EndianDataReader(data: data)
        magic = try reader.readData(count: 8)
        guard magic == Data([0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1]) else {
            throw AAFError.compoundFileBinary("invalid file magic signature: \(Array(magic))")
        }

        classID = try AUID(bytesLE: try reader.readData(count: 16))
        minorVersion = try reader.readUInt16LE()
        majorVersion = try reader.readUInt16LE()
        let byteOrderValue = try reader.readUInt16LE()
        guard byteOrderValue == 0xfffe else {
            throw AAFError.compoundFileBinary("endian format:0x\(String(byteOrderValue, radix: 16)) not supported")
        }
        byteOrder = "le"

        sectorSize = 1 << Int(try reader.readUInt16LE())
        miniStreamSectorSize = 1 << Int(try reader.readUInt16LE())

        guard sectorSize == 4096 || sectorSize == 512 else {
            throw AAFError.compoundFileBinary("unsupported sector size: \(sectorSize)")
        }
        guard miniStreamSectorSize == 64 else {
            throw AAFError.compoundFileBinary("unsupported mini sector size: \(miniStreamSectorSize)")
        }

        _ = try reader.readData(count: 6)

        directorySectorCount = try reader.readUInt32LE()
        fatSectorCount = try reader.readUInt32LE()
        directorySectorStart = try reader.readUInt32LE()
        transactionSignature = try reader.readUInt32LE()
        minStreamMaxSize = try reader.readUInt32LE()
        miniFATSectorStart = try reader.readUInt32LE()
        miniFATSectorCount = try reader.readUInt32LE()
        difatSectorStart = try reader.readUInt32LE()
        difatSectorCount = try reader.readUInt32LE()

        difat = [[]]
        for _ in 0..<109 {
            difat[0].append(try reader.readUInt32LE())
        }

        var sectorsLeft = difatSectorCount
        var sid = difatSectorStart
        while sectorsLeft > 0 {
            guard sid <= CFBConstants.maxRegularSID else {
                break
            }

            difatChain.append(sid)
            let sector = try readRawSector(sid)
            var sectorReader = EndianDataReader(data: sector)
            var table: [UInt32] = []
            for _ in 0..<(sectorSize / 4) {
                table.append(try sectorReader.readUInt32LE())
            }
            difat.append(table)
            sid = table.last ?? CFBConstants.endOfChain
            sectorsLeft -= 1
        }
    }

    private func iterDIFAT() -> [UInt32] {
        var result = difat.first ?? []
        for table in difat.dropFirst() {
            result.append(contentsOf: table.dropLast())
        }
        return result
    }

    private func readFAT() throws {
        var fatSectors: [UInt32] = []
        for sid in iterDIFAT() {
            if sid <= CFBConstants.maxRegularSID {
                fatSectors.append(sid)
            }
        }

        if fatSectors.count != Int(fatSectorCount) {
            fatSectorCount = UInt32(fatSectors.count)
        }

        fat = []
        for sid in fatSectors {
            let sector = try readRawSector(sid)
            var reader = EndianDataReader(data: sector)
            for _ in 0..<(sectorSize / 4) {
                fat.append(try reader.readUInt32LE())
            }
        }

        fatFreelist = []
        for (index, value) in fat.enumerated() where value == CFBConstants.freeSect {
            fatFreelist.append(UInt32(index))
        }
    }

    private func readMiniFAT() throws -> UInt64 {
        miniFAT = []
        var lastUsedSector: UInt32 = 0

        for sid in try fatChain(startingAt: miniFATSectorStart) {
            miniFATChain.append(sid)
            let sector = try readRawSector(sid)
            var reader = EndianDataReader(data: sector)
            for _ in 0..<(sectorSize / 4) {
                let value = try reader.readUInt32LE()
                miniFAT.append(value)
                if value != CFBConstants.freeSect {
                    lastUsedSector = UInt32(miniFAT.count - 1)
                } else {
                    miniFATFreelist.append(UInt32(miniFAT.count - 1))
                }
            }
        }

        return UInt64(lastUsedSector + 1) * UInt64(miniStreamSectorSize)
    }

    private func readRawSector(_ sid: UInt32) throws -> Data {
        guard sid <= CFBConstants.maxRegularSID else {
            throw AAFError.compoundFileBinary("cannot read special sector \(CFBConstants.prettySector(sid))")
        }

        let offset = (Int(sid) + 1) * sectorSize
        guard offset < data.count else {
            return Data(repeating: 0, count: sectorSize)
        }

        let available = min(sectorSize, data.count - offset)
        var sector = Data(repeating: 0, count: sectorSize)
        sector.replaceSubrange(0..<available, with: data[offset..<(offset + available)])
        return sector
    }

    private func walkTopDown(_ entry: CFBDirectoryEntry) throws -> [(root: CFBDirectoryEntry, storages: [CFBDirectoryEntry], streams: [CFBDirectoryEntry])] {
        var items: [(root: CFBDirectoryEntry, storages: [CFBDirectoryEntry], streams: [CFBDirectoryEntry])] = []
        let children = try listDirectory(entry)
        let storages = children.filter(\.isDirectory)
        let streams = children.filter { !$0.isDirectory }
        items.append((entry, storages, streams))

        for storage in storages {
            items.append(contentsOf: try walkTopDown(storage))
        }
        return items
    }

    private func walkBottomUp(_ entry: CFBDirectoryEntry) throws -> [(root: CFBDirectoryEntry, storages: [CFBDirectoryEntry], streams: [CFBDirectoryEntry])] {
        var items: [(root: CFBDirectoryEntry, storages: [CFBDirectoryEntry], streams: [CFBDirectoryEntry])] = []
        let children = try listDirectory(entry)
        let storages = children.filter(\.isDirectory)
        let streams = children.filter { !$0.isDirectory }

        for storage in storages {
            items.append(contentsOf: try walkBottomUp(storage))
        }
        items.append((entry, storages, streams))
        return items
    }
}
