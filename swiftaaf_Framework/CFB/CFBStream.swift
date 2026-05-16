import Foundation

public final class CFBStream {
    public unowned let storage: CompoundFileBinary
    public let directoryEntry: CFBDirectoryEntry
    public private(set) var position: UInt64 = 0
    public private(set) var fatChain: [UInt32]
    public let mode: CFBStreamMode

    init(storage: CompoundFileBinary, directoryEntry: CFBDirectoryEntry, mode: CFBStreamMode = .read) throws {
        self.storage = storage
        self.directoryEntry = directoryEntry
        self.mode = mode
        if let sectorID = directoryEntry.sectorID {
            self.fatChain = try storage.fatChain(startingAt: sectorID, miniFAT: directoryEntry.byteSize < UInt64(storage.minStreamMaxSize) && directoryEntry.type != .rootStorage)
        } else {
            self.fatChain = []
        }
    }

    public func tell() -> UInt64 {
        position
    }

    @discardableResult
    public func seek(_ offset: Int64, whence: SeekWhence = .set) throws -> UInt64 {
        let base: Int64
        switch whence {
        case .set:
            base = 0
        case .current:
            base = Int64(position)
        case .end:
            base = Int64(directoryEntry.byteSize)
        }

        let newPosition = base + offset
        guard newPosition >= 0 else {
            throw AAFError.invalidValue("New position is before the start of the stream")
        }

        if UInt64(newPosition) > directoryEntry.byteSize, mode.canWrite {
            position = directoryEntry.byteSize
            try writeZeros(count: UInt64(newPosition) - directoryEntry.byteSize)
        }

        position = mode.canWrite ? UInt64(newPosition) : UInt64(min(newPosition, Int64(directoryEntry.byteSize)))
        return position
    }

    public var isMiniStream: Bool {
        if directoryEntry.type == .rootStorage {
            return false
        }
        return directoryEntry.byteSize < UInt64(storage.minStreamMaxSize)
    }

    public var sectorSize: Int {
        isMiniStream ? storage.miniStreamSectorSize : storage.sectorSize
    }

    public func read(_ count: Int? = nil) throws -> Data {
        let byteSize = directoryEntry.byteSize
        let requested: UInt64
        if let count {
            requested = UInt64(max(0, count))
        } else {
            requested = byteSize > position ? byteSize - position : 0
        }

        var bytesToRead = Int(min(requested, byteSize > position ? byteSize - position : 0))
        var result = Data()
        result.reserveCapacity(bytesToRead)

        let fullSectorSize = storage.sectorSize
        let miniSectorSize = storage.miniStreamSectorSize
        var previousSID: UInt32?
        var cachedSector = Data()

        if isMiniStream {
            var miniFATIndex = Int(position / UInt64(miniSectorSize))
            var miniSectorOffset = Int(position % UInt64(miniSectorSize))

            while bytesToRead > 0 {
                guard miniFATIndex < fatChain.count else {
                    throw AAFError.compoundFileBinary("mini FAT chain ended before stream data")
                }
                let miniStreamSID = fatChain[miniFATIndex]
                let miniStreamPosition = Int(miniStreamSID) * miniSectorSize + miniSectorOffset
                let miniStreamChainIndex = miniStreamPosition / fullSectorSize
                let sidOffset = miniStreamPosition % fullSectorSize
                guard miniStreamChainIndex < storage.miniStreamChain.count else {
                    throw AAFError.compoundFileBinary("mini stream chain ended before stream data")
                }
                let sid = storage.miniStreamChain[miniStreamChainIndex]

                if previousSID != sid {
                    cachedSector = try storage.readSectorData(sid)
                    previousSID = sid
                }

                let sectorOffset = miniSectorOffset
                let bytesCanRead = min(bytesToRead, miniSectorSize - sectorOffset)
                result.append(cachedSector.subdata(in: sidOffset..<(sidOffset + bytesCanRead)))

                position += UInt64(bytesCanRead)
                bytesToRead -= bytesCanRead
                miniFATIndex += 1
                miniSectorOffset = 0
            }
        } else {
            var index = Int(position / UInt64(fullSectorSize))
            var startOffset = Int(position % UInt64(fullSectorSize))

            while bytesToRead > 0 {
                guard index < fatChain.count else {
                    throw AAFError.compoundFileBinary("FAT chain ended before stream data")
                }
                let sid = fatChain[index]
                let sectorData = try storage.readSectorData(sid)
                let bytesCanRead = min(bytesToRead, fullSectorSize - startOffset)
                result.append(sectorData.subdata(in: startOffset..<(startOffset + bytesCanRead)))

                position += UInt64(bytesCanRead)
                bytesToRead -= bytesCanRead
                index += 1
                startOffset = 0
            }
        }

        return result
    }

    public func write(_ data: some Collection<UInt8>) throws {
        guard mode.canWrite else {
            throw AAFError.compoundFileBinary("stream is not writable")
        }

        let bytes = Array(data)
        guard !bytes.isEmpty else {
            return
        }

        let newSize = max(position + UInt64(bytes.count), directoryEntry.byteSize)
        if newSize > directoryEntry.byteSize {
            try allocate(byteSize: newSize)
        }

        let fullSectorSize = storage.sectorSize
        let miniSectorSize = storage.miniStreamSectorSize
        var bytesWritten = 0

        if isMiniStream {
            var miniFATIndex = Int(position / UInt64(miniSectorSize))
            var miniSectorOffset = Int(position % UInt64(miniSectorSize))

            while bytesWritten < bytes.count {
                guard miniFATIndex < fatChain.count else {
                    throw AAFError.compoundFileBinary("mini FAT chain ended before stream write")
                }
                let miniStreamSID = fatChain[miniFATIndex]
                let miniStreamPosition = Int(miniStreamSID) * miniSectorSize + miniSectorOffset
                let miniStreamChainIndex = miniStreamPosition / fullSectorSize
                let sidOffset = miniStreamPosition % fullSectorSize
                guard miniStreamChainIndex < storage.miniStreamChain.count else {
                    throw AAFError.compoundFileBinary("mini stream chain ended before stream write")
                }

                let sid = storage.miniStreamChain[miniStreamChainIndex]
                let sectorOffset = miniSectorOffset
                let writable = min(bytes.count - bytesWritten, miniSectorSize - sectorOffset)
                try storage.writeBytes(bytes[bytesWritten..<(bytesWritten + writable)], toSector: sid, offset: sidOffset)

                position += UInt64(writable)
                bytesWritten += writable
                miniFATIndex += 1
                miniSectorOffset = 0
            }
        } else {
            var index = Int(position / UInt64(fullSectorSize))
            var sidOffset = Int(position % UInt64(fullSectorSize))

            while bytesWritten < bytes.count {
                guard index < fatChain.count else {
                    throw AAFError.compoundFileBinary("FAT chain ended before stream write")
                }

                let sid = fatChain[index]
                let writable = min(bytes.count - bytesWritten, fullSectorSize - sidOffset)
                try storage.writeBytes(bytes[bytesWritten..<(bytesWritten + writable)], toSector: sid, offset: sidOffset)

                position += UInt64(writable)
                bytesWritten += writable
                index += 1
                sidOffset = 0
            }
        }
    }

    public func truncate(_ size: UInt64? = nil) throws {
        guard mode.canWrite else {
            throw AAFError.compoundFileBinary("stream is not writable")
        }

        let targetSize = size ?? position
        let currentSize = directoryEntry.byteSize
        let currentlyMini = isMiniStream

        if targetSize == 0 {
            try storage.freeFATChain(startingAt: directoryEntry.sectorID, miniFAT: currentlyMini)
            position = 0
            directoryEntry.sectorID = nil
            directoryEntry.byteSize = 0
            fatChain = []
            return
        }

        if targetSize > currentSize {
            try allocate(byteSize: targetSize)
            return
        }

        if targetSize < UInt64(storage.minStreamMaxSize), !currentlyMini, directoryEntry.type != .rootStorage {
            let originalPosition = position
            position = 0
            let preserved = try read(Int(targetSize))
            try storage.freeFATChain(startingAt: directoryEntry.sectorID, miniFAT: false)
            position = 0
            directoryEntry.sectorID = nil
            directoryEntry.byteSize = 0
            fatChain = []
            try write(preserved)
            position = min(originalPosition, targetSize)
            return
        }

        let sectorSize = currentlyMini ? storage.miniStreamSectorSize : storage.sectorSize
        let sectorCount = Int((targetSize + UInt64(sectorSize) - 1) / UInt64(sectorSize))
        if fatChain.count > sectorCount, sectorCount > 0 {
            let lastSectorID = fatChain[sectorCount - 1]
            try storage.freeFATChain(startingAt: fatChain[sectorCount], miniFAT: currentlyMini)
            storage.setFATEntry(lastSectorID, to: CFBConstants.endOfChain, miniFAT: currentlyMini)
            fatChain = Array(fatChain.prefix(sectorCount))
        }

        directoryEntry.byteSize = targetSize
        position = min(position, targetSize)
    }

    private func allocate(byteSize: UInt64) throws {
        var mini = isMiniStream
        var reallocatedData: Data?
        let originalPosition = position

        if mini, byteSize >= UInt64(storage.minStreamMaxSize) {
            position = 0
            reallocatedData = try read()
            try storage.freeFATChain(startingAt: directoryEntry.sectorID, miniFAT: true)
            directoryEntry.sectorID = nil
            mini = false
            fatChain = []
        }

        directoryEntry.byteSize = byteSize
        let requiredSectorSize = mini ? storage.miniStreamSectorSize : storage.sectorSize
        let requiredSectorCount = Int((byteSize + UInt64(requiredSectorSize) - 1) / UInt64(requiredSectorSize))

        while fatChain.count < requiredSectorCount {
            let lastSectorID = fatChain.last
            let sid = try storage.fatChainAppend(after: lastSectorID, miniFAT: mini)
            fatChain.append(sid)
            if directoryEntry.sectorID == nil {
                directoryEntry.sectorID = sid
            }
        }

        if let reallocatedData {
            position = 0
            try write(reallocatedData)
            position = min(originalPosition, UInt64(reallocatedData.count))
        }
    }

    private func writeZeros(count: UInt64) throws {
        var remaining = count
        let chunkSize = storage.sectorSize * 4
        while remaining > 0 {
            let amount = min(UInt64(chunkSize), remaining)
            try write(Array(repeating: UInt8(0), count: Int(amount)))
            remaining -= amount
        }
    }
}

public enum SeekWhence {
    case set
    case current
    case end
}

public enum CFBStreamMode {
    case read
    case write
    case readWrite

    var canWrite: Bool {
        self == .write || self == .readWrite
    }
}
