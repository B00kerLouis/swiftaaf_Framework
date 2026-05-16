import Foundation
import XCTest
import swiftaaf_Framework

final class AAFPropertyTests: XCTestCase {
    private let fixtureRoot = "/Volumes/HP_SSD_FX900_Pro /Xcode_WorkSpace/" + "pyaaf" + "2-main/tests/test_files"

    func testReadRawPropertiesFromFixtureObjects() throws {
        let file = try AAFFile(path: "\(fixtureRoot)/empty.aaf")
        XCTAssertEqual(file.weakReferenceTable, [[0x0001, 0x0003], [0x0001, 0x0004]])

        let header = try XCTUnwrap(try file.object(at: "/Header-2"))
        XCTAssertEqual(header.propertyEntries.count, 7)
        XCTAssertEqual(header.get(0x3b07)?.format, AAFPropertyFormats.sfData)
        XCTAssertEqual(header.get(0x3b07)?.data?.count, 4)

        let identificationList = try XCTUnwrap(header.get(0x3b06) as? AAFStrongReferenceVectorProperty)
        XCTAssertEqual(identificationList.indexName, "Identifi-ionList-3b06")
        XCTAssertEqual(identificationList.references, [0, 1])
        XCTAssertEqual(identificationList.nextFreeKey, 2)
        XCTAssertEqual(try identificationList.indexReferenceName(at: 1), "Identifi-ionList-3b06{1}")

        let metaDictionary = try XCTUnwrap(try file.object(at: "/MetaDictionary-1"))
        XCTAssertEqual(metaDictionary.propertyEntries.count, 2)
        XCTAssertTrue(metaDictionary.propertyEntries.values.contains { $0.format == AAFPropertyFormats.sfStrongObjectReferenceSet })

        let classDefinitions = try XCTUnwrap(metaDictionary.get(0x0003) as? AAFStrongReferenceSetProperty)
        let classDefAUID = try AUID("0d010101-0101-0100-060e-2b3402060101")
        XCTAssertEqual(classDefinitions.indexName, "ClassDefinitions-3")
        XCTAssertEqual(classDefinitions.count, 44)
        XCTAssertEqual(classDefinitions.nextFreeKey, 44)
        XCTAssertEqual(classDefinitions.lastFreeKey, 0xffff_ffff)
        XCTAssertEqual(classDefinitions.keyPID, 0x0005)
        XCTAssertEqual(classDefinitions.keySize, 16)
        XCTAssertEqual(classDefinitions.localKey(for: .auid(classDefAUID)), 3)
        XCTAssertEqual(try classDefinitions.indexReferenceName(for: .auid(classDefAUID)), "ClassDefinitions-3{3}")
    }

    func testWriteAndReopenRawProperties() throws {
        let url = makeTempURL("raw_properties.aaf")
        let cfb = try CompoundFileBinary(url: url, mode: .write)
        let directory = try cfb.makedir("/Object")
        let object = AAFObject(directory: directory)

        let property = AAFProperty(parent: object, pid: 0x1234, format: AAFPropertyFormats.sfData)
        property.data = Data([1, 2, 3, 4])
        property.addPIDEntry()
        try object.writeProperties(validate: false)
        try cfb.close()

        let reopened = try AAFFile(url: url)
        let reopenedObject = try XCTUnwrap(try reopened.object(at: "/Object"))
        XCTAssertEqual(reopenedObject.propertyEntries.count, 1)
        XCTAssertEqual(reopenedObject.get(0x1234)?.format, AAFPropertyFormats.sfData)
        XCTAssertEqual(reopenedObject.get(0x1234)?.data, Data([1, 2, 3, 4]))
    }

    func testReferenceIndexesRoundTrip() throws {
        let url = makeTempURL("reference_indexes.aaf")
        let a = try AUID("0d010101-0101-0100-060e-2b3402060101")
        let b = try AUID("0d010101-0203-0000-060e-2b3402060101")
        let c = try AUID("01010100-0000-0000-060e-2b3401040101")

        let file = try AAFFile(url: url, mode: .write)
        XCTAssertEqual(file.weakReferenceIndex([0x0001, 0x0003]), 0)
        XCTAssertEqual(file.weakReferenceIndex([0x0001, 0x0004]), 1)
        try file.writeReferenceProperties()

        let directory = try file.cfb.makedir("/Object")
        let object = AAFObject(root: file, directory: directory)

        let vector = AAFStrongReferenceVectorProperty(parent: object, pid: 0x1001, format: AAFPropertyFormats.sfStrongObjectReferenceVector)
        vector.setIndexName("VectorRefs-1001")
        vector.references = [4, 9, 10]
        vector.nextFreeKey = 11
        vector.addPIDEntry()

        let strongSet = AAFStrongReferenceSetProperty(parent: object, pid: 0x1002, format: AAFPropertyFormats.sfStrongObjectReferenceSet)
        strongSet.setIndexName("SetRefs-1002")
        strongSet.keyPID = 0x0005
        strongSet.keySize = 16
        strongSet.setReference(.auid(a), localKey: 4)
        strongSet.setReference(.auid(b), localKey: 9)

        let weakVector = AAFWeakReferenceVectorProperty(parent: object, pid: 0x1003, format: AAFPropertyFormats.sfWeakObjectReferenceVector)
        weakVector.setIndexName("WeakRefs-1003")
        weakVector.weakReferenceIndex = 1
        weakVector.keyPID = 0x0005
        weakVector.keySize = 16
        weakVector.appendReference(.auid(c))

        try object.writeProperties(validate: false)
        try file.close()

        let reopened = try AAFFile(url: url)
        XCTAssertEqual(reopened.weakReferenceTable, [[0x0001, 0x0003], [0x0001, 0x0004], [0x0002, 0x3b04, 0x2605]])

        let reopenedObject = try XCTUnwrap(try reopened.object(at: "/Object"))
        let reopenedVector = try XCTUnwrap(reopenedObject.get(0x1001) as? AAFStrongReferenceVectorProperty)
        XCTAssertEqual(reopenedVector.indexName, "VectorRefs-1001")
        XCTAssertEqual(reopenedVector.references, [4, 9, 10])
        XCTAssertEqual(reopenedVector.nextFreeKey, 11)
        XCTAssertEqual(try reopenedVector.indexReferenceName(at: 2), "VectorRefs-1001{a}")

        let reopenedSet = try XCTUnwrap(reopenedObject.get(0x1002) as? AAFStrongReferenceSetProperty)
        XCTAssertEqual(reopenedSet.keyPID, 0x0005)
        XCTAssertEqual(reopenedSet.keySize, 16)
        XCTAssertEqual(reopenedSet.referenceOrder, [.auid(a), .auid(b)])
        XCTAssertEqual(reopenedSet.localKey(for: .auid(a)), 4)
        XCTAssertEqual(reopenedSet.localKey(for: .auid(b)), 9)

        let reopenedWeakVector = try XCTUnwrap(reopenedObject.get(0x1003) as? AAFWeakReferenceVectorProperty)
        XCTAssertEqual(reopenedWeakVector.weakReferenceIndex, 1)
        XCTAssertEqual(reopenedWeakVector.keyPID, 0x0005)
        XCTAssertEqual(reopenedWeakVector.keySize, 16)
        XCTAssertEqual(reopenedWeakVector.references, [.auid(c)])
    }

    func testStrongReferencesResolveRawObjectsThroughManager() throws {
        let file = try AAFFile(path: "\(fixtureRoot)/empty.aaf")
        let header = try XCTUnwrap(try file.object(at: "/Header-2"))

        let dictionaryReference = try XCTUnwrap(header.get(0x3b04) as? AAFStrongReferenceProperty)
        let dictionary = try XCTUnwrap(try dictionaryReference.objectValue())
        XCTAssertEqual(dictionary.directory?.path(), "/Header-2/Dictionary-3b04")
        XCTAssertTrue(dictionary === file.manager["/Header-2/Dictionary-3b04"])

        let contentReference = try XCTUnwrap(header.get(0x3b03) as? AAFStrongReferenceProperty)
        let content = try XCTUnwrap(try contentReference.objectValue())
        XCTAssertEqual(content.directory?.path(), "/Header-2/Content-3b03")

        let identificationList = try XCTUnwrap(header.get(0x3b06) as? AAFStrongReferenceVectorProperty)
        let identifications = try identificationList.objects()
        XCTAssertEqual(identifications.map { $0.directory?.path() }, [
            "/Header-2/Identifi-ionList-3b06{0}",
            "/Header-2/Identifi-ionList-3b06{1}"
        ])

        let metaDictionary = try XCTUnwrap(try file.object(at: "/MetaDictionary-1"))
        let classDefinitions = try XCTUnwrap(metaDictionary.get(0x0003) as? AAFStrongReferenceSetProperty)
        let rootClassAUID = try AUID("0d010101-0101-0100-060e-2b3402060101")
        let rootClass = try XCTUnwrap(try classDefinitions.object(for: .auid(rootClassAUID)))
        XCTAssertEqual(rootClass.directory?.path(), "/MetaDictionary-1/ClassDefinitions-3{3}")
    }

    func testWeakReferencesResolveThroughReferencedPropertiesTable() throws {
        let file = try AAFFile(path: "\(fixtureRoot)/empty.aaf")

        let typedef = try XCTUnwrap(try file.object(at: "/MetaDictionary-1/TypeDefinitions-4{4a}"))
        let weakReference = try XCTUnwrap(typedef.get(0x0011) as? AAFWeakReferenceProperty)
        XCTAssertEqual(weakReference.weakReferenceIndex, 0)
        XCTAssertEqual(weakReference.keyPID, 0x0005)
        XCTAssertEqual(weakReference.referenceAUID, try AUID("0d010101-0101-1800-060e-2b3402060101"))

        let resolved = try XCTUnwrap(try weakReference.objectValue())
        XCTAssertEqual(resolved.directory?.path(), "/MetaDictionary-1/ClassDefinitions-3{6}")
    }

    func testWeakReferenceVectorsResolveThroughReferencedPropertiesTable() throws {
        let file = try AAFFile(path: "\(fixtureRoot)/test_file_01.aaf")

        let typedef = try XCTUnwrap(try file.object(at: "/MetaDictionary-1/TypeDefinitions-4{8f}"))
        let memberTypes = try XCTUnwrap(typedef.get(0x001c) as? AAFWeakReferenceVectorProperty)
        XCTAssertEqual(memberTypes.weakReferenceIndex, 1)
        XCTAssertEqual(memberTypes.keyPID, 0x0005)
        XCTAssertEqual(memberTypes.references.count, 2)

        let values = try memberTypes.objects()
        XCTAssertEqual(values.map { $0.directory?.path() }, [
            "/MetaDictionary-1/TypeDefinitions-4{8e}",
            "/MetaDictionary-1/TypeDefinitions-4{0}"
        ])
    }

    func testStreamPropertyOpensBackingCFBStream() throws {
        let file = try AAFFile(path: "\(fixtureRoot)/test_file_01.aaf")
        let objectPath = "/Header-2/Content-3b03/Mobs-1901{8b}/Slots-4403{9}/Segment-4803/Slots-c01{0}/Components-1001{37}"
        let object = try XCTUnwrap(try file.object(at: objectPath))
        let streamProperty = try XCTUnwrap(object.get(0xffc7) as? AAFStreamProperty)

        XCTAssertEqual(streamProperty.streamName, "OpGroupGraphicsParamStream-ffc7")
        let entry = try XCTUnwrap(try streamProperty.streamEntry())
        XCTAssertEqual(entry.byteSize, 375_496)

        let stream = try streamProperty.open()
        XCTAssertEqual(try stream.read(16), Data([0xc8, 0xba, 0x00, 0x00, 0x00, 0x00, 0x38, 0x04, 0x80, 0x07, 0x00, 0x11, 0x02, 0xff, 0x0c, 0x00]))
    }

    func testMetaDictionaryReadsClassPropertyAndTypeDefinitions() throws {
        let file = try AAFFile(path: "\(fixtureRoot)/empty.aaf")
        let metaDictionary = try XCTUnwrap(file.metaDictionary)
        XCTAssertEqual(metaDictionary.classDefinitionsByAUID.count, 116)
        XCTAssertEqual(metaDictionary.typeDefinitionsByAUID.count, 164)

        let root = try file.rootObject()
        XCTAssertEqual(root.name, "Root")
        XCTAssertEqual(root.get("MetaDictionary")?.pid, 0x0001)

        let header = try XCTUnwrap(try file.object(at: "/Header-2"))
        XCTAssertEqual(header.name, "Header")

        let headerClass = try XCTUnwrap(header.classDefinition)
        XCTAssertEqual(headerClass.className, "Header")
        XCTAssertEqual(headerClass.parent?.className, "InterchangeObject")

        let dictionaryProperty = try XCTUnwrap(headerClass.propertyDefinition(pid: 0x3b04))
        XCTAssertEqual(dictionaryProperty.propertyName, "Dictionary")
        XCTAssertEqual(dictionaryProperty.storeFormat, AAFPropertyFormats.sfStrongObjectReference)
        XCTAssertEqual(dictionaryProperty.typeDefinition?.referencedClassDefinition?.className, "Dictionary")
        XCTAssertEqual(header.get("Dictionary")?.pid, 0x3b04)

        let objectModelVersion = try XCTUnwrap(header.get(0x3b07))
        XCTAssertEqual(objectModelVersion.name, "ObjectModelVersion")
        XCTAssertEqual(objectModelVersion.typeDefinition?.typeName, "aafUInt32")
        XCTAssertEqual(try objectModelVersion.decodedValue() as? UInt32, 1)

        XCTAssertEqual(try header.get("ByteOrder")?.decodedValue() as? Int16, 0x4949)
        let version = try XCTUnwrap(try header.get("Version")?.decodedValue() as? [String: Any])
        XCTAssertEqual(version["major"] as? Int8, 1)
        XCTAssertEqual(version["minor"] as? Int8, 1)
    }

    func testOpenEntryPointsAndAAFFileConveniences() throws {
        let path = "\(fixtureRoot)/empty.aaf"
        let file = try SwiftAAF.open(path, mode: "r")
        XCTAssertEqual(file.canonicalMode, "rb")
        XCTAssertFalse(file.writeable)

        XCTAssertEqual(try file.header.directory?.path(), "/Header-2")
        XCTAssertEqual(try file.content.directory?.path(), "/Header-2/Content-3b03")
        XCTAssertEqual(try file.dictionary.directory?.path(), "/Header-2/Dictionary-3b04")

        XCTAssertEqual(try AAFFile.cfbMode(forAAFMode: "rb+"), .readWrite)
        XCTAssertEqual(try AAFFile.cfbMode(forAAFMode: "rw"), .readWrite)
        XCTAssertEqual(try AAFFile.cfbMode(forAAFMode: "wb+"), .write)
        XCTAssertThrowsError(try AAFFile.cfbMode(forAAFMode: "bad"))
    }

    func testDumpStringTraversesStrongReferenceGraph() throws {
        let file = try AAFFile(path: "\(fixtureRoot)/empty.aaf")
        let dump = try file.dumpString()

        XCTAssertTrue(dump.contains("MetaDictionary MetaDictionaryStrongReference"))
        XCTAssertTrue(dump.contains("Header HeaderStrongRefence"))
        XCTAssertTrue(dump.contains("Dictionary kAAFTypeID_DictionaryStrongReference"))
        XCTAssertTrue(dump.contains("IdentificationList kAAFTypeID_IdentificationStrongReferenceVector"))
    }

    func testObjectNameLookupAndPropertyValueSetterMatchReference() throws {
        let source = URL(fileURLWithPath: "\(fixtureRoot)/empty.aaf")
        let url = makeTempURL("object_name_lookup.aaf")
        try FileManager.default.copyItem(at: source, to: url)

        let file = try AAFFile(url: url, mode: "r+")
        let header = try file.header
        XCTAssertTrue(header.contains("ObjectModelVersion", allKeys: false))
        XCTAssertFalse(header.contains("PrimaryMob", allKeys: false))

        let primaryMobShell = try XCTUnwrap(header.get("PrimaryMob"))
        XCTAssertEqual(primaryMobShell.pid, 0x3b08)
        XCTAssertEqual(primaryMobShell.format, AAFPropertyFormats.sfWeakObjectReference)
        XCTAssertFalse(header.contains("PrimaryMob", allKeys: false))

        let objectModelVersion = try XCTUnwrap(header.get("ObjectModelVersion", allKeys: false))
        try objectModelVersion.setDecodedValue(UInt32(2))
        try file.close()

        let reopened = try AAFFile(url: url)
        XCTAssertEqual(try reopened.header.getValue("ObjectModelVersion") as? UInt32, 2)
    }

    func testWriteModeCreatesReferenceStyleEmptyAAF() throws {
        let url = makeTempURL("setup_empty.aaf")
        let file = try AAFFile(url: url, mode: "w")

        XCTAssertEqual(file.weakReferenceTable, [[0x0001, 0x0003], [0x0001, 0x0004], [0x0002, 0x3b04, 0x2605]])
        let metaDictionary = try XCTUnwrap(file.metaDictionary?.object)
        let classDefinitions = try XCTUnwrap(metaDictionary.get("ClassDefinitions", allKeys: false) as? AAFStrongReferenceSetProperty)
        let typeDefinitions = try XCTUnwrap(metaDictionary.get("TypeDefinitions", allKeys: false) as? AAFStrongReferenceSetProperty)
        XCTAssertEqual(classDefinitions.count, 115)
        XCTAssertEqual(typeDefinitions.count, 164)

        let header = try file.header
        XCTAssertEqual(try header.value(for: "ObjectModelVersion") as? UInt32, 1)
        XCTAssertEqual(try header.value(for: "ByteOrder") as? Int16, 0x4949)

        let dictionary = try file.dictionary
        let dataDefinitions = try XCTUnwrap(dictionary.get("DataDefinitions", allKeys: false) as? AAFStrongReferenceSetProperty)
        let containerDefinitions = try XCTUnwrap(dictionary.get("ContainerDefinitions", allKeys: false) as? AAFStrongReferenceSetProperty)
        let codecDefinitions = try XCTUnwrap(dictionary.get("CodecDefinitions", allKeys: false) as? AAFStrongReferenceSetProperty)
        XCTAssertEqual(dataDefinitions.count, 13)
        XCTAssertEqual(containerDefinitions.count, 93)
        XCTAssertEqual(codecDefinitions.count, 1)
        let codecDefinition = try XCTUnwrap(try codecDefinitions.values().first)
        let fileDescriptorClass = try XCTUnwrap(codecDefinition.get("FileDescriptorClass", allKeys: false) as? AAFWeakReferenceProperty)
        let fileDescriptorClassObject = try XCTUnwrap(try fileDescriptorClass.objectValue())
        XCTAssertEqual(fileDescriptorClassObject.stringProperty(AAFMetaDictionary.pidName), "CDCIDescriptor")

        let content = try file.content
        let mobs = try XCTUnwrap(content.get("Mobs", allKeys: false) as? AAFStrongReferenceSetProperty)
        XCTAssertEqual(mobs.count, 0)

        try file.close()

        let reopened = try AAFFile(url: url)
        XCTAssertEqual(reopened.weakReferenceTable, [[0x0001, 0x0003], [0x0001, 0x0004], [0x0002, 0x3b04, 0x2605]])
        let reopenedMetaDictionary = try XCTUnwrap(reopened.metaDictionary?.object)
        let reopenedClassDefinitions = try XCTUnwrap(reopenedMetaDictionary.get("ClassDefinitions", allKeys: false) as? AAFStrongReferenceSetProperty)
        let reopenedTypeDefinitions = try XCTUnwrap(reopenedMetaDictionary.get("TypeDefinitions", allKeys: false) as? AAFStrongReferenceSetProperty)
        XCTAssertEqual(reopenedClassDefinitions.count, 115)
        XCTAssertEqual(reopenedTypeDefinitions.count, 164)

        let reopenedDictionary = try reopened.dictionary
        let reopenedDataDefinitions = try XCTUnwrap(reopenedDictionary.get("DataDefinitions", allKeys: false) as? AAFStrongReferenceSetProperty)
        XCTAssertEqual(reopenedDataDefinitions.count, 13)
        XCTAssertNotNil(try reopenedDataDefinitions.object(for: .auid(AUID("01030202-0100-0000-060e-2b3404010101"))))
    }

    func testFactoryCreatesConcreteObjectsFromMetaDictionary() throws {
        let file = try AAFFile(path: "\(fixtureRoot)/empty.aaf")

        let header = try file.create.fromName("Header")
        XCTAssertEqual(header.name, "Header")
        XCTAssertNil(header.directory)
        XCTAssertEqual(header.classID, file.metaDictionary?.lookupClassDefinition(named: "Header")?.auid)

        let dictionary = try file.create.Dictionary()
        XCTAssertEqual(dictionary.name, "Dictionary")
        XCTAssertNil(dictionary.directory)

        XCTAssertThrowsError(try file.create.fromName("InterchangeObject"))
        XCTAssertThrowsError(try file.create.fromName("NoSuchClass"))
    }

    func testWalkReferencesAndDetachCacheStrongReferences() throws {
        let file = try AAFFile(path: "\(fixtureRoot)/empty.aaf")
        let header = try file.header

        let frames = try header.walkReferences()
        XCTAssertTrue(frames.first?.object === header)
        XCTAssertTrue(frames.contains { $0.object.directory?.path() == "/Header-2/Content-3b03" })
        XCTAssertTrue(frames.contains { $0.object.directory?.path() == "/Header-2/Dictionary-3b04" })

        let topDownFrames = try header.walkReferences(topDown: true)
        XCTAssertTrue(topDownFrames.last?.object === header)

        let contentReference = try XCTUnwrap(header.get("Content", allKeys: false) as? AAFStrongReferenceProperty)
        XCTAssertNotNil(try contentReference.objectValue()?.directory)
        try header.detach()

        XCTAssertNil(header.directory)
        let detachedContent = try XCTUnwrap(try contentReference.objectValue())
        XCTAssertEqual(detachedContent.name, "ContentStorage")
        XCTAssertNil(detachedContent.directory)
    }

    func testStrongReferenceCollectionsAppendAndAttachObjects() throws {
        let source = URL(fileURLWithPath: "\(fixtureRoot)/empty.aaf")
        let url = makeTempURL("strong_ref_append.aaf")
        try FileManager.default.copyItem(at: source, to: url)

        let file = try AAFFile(url: url, mode: "r+")
        let header = try file.header
        let identificationList = try XCTUnwrap(header.get("IdentificationList", allKeys: false) as? AAFStrongReferenceVectorProperty)
        let identification = try file.create.Identification()
        try identificationList.append(identification)

        XCTAssertEqual(identificationList.references, [0, 1, 2])
        XCTAssertEqual(identificationList.nextFreeKey, 3)
        XCTAssertEqual(identification.directory?.path(), "/Header-2/Identifi-ionList-3b06{2}")
        XCTAssertTrue(try identificationList.object(at: 2) === identification)

        let dictionary = try file.dictionary
        let dataDefinitions = try XCTUnwrap(dictionary.get("DataDefinitions", allKeys: false) as? AAFStrongReferenceSetProperty)
        let dataDefinition = try file.create.DataDefinition()
        let dataDefinitionID = try AUID("0d010102-0101-9999-060e-2b3404010101")
        try dataDefinition.get("Identification")?.setDecodedValue(dataDefinitionID)
        try dataDefinition.get("Name")?.setDecodedValue("SwiftAAF Test")
        try dataDefinitions.append(dataDefinition)

        let key = AAFReferenceKey.auid(dataDefinitionID)
        XCTAssertTrue(dataDefinitions.contains(key))
        XCTAssertNotNil(dataDefinitions.localKey(for: key))
        XCTAssertTrue(try dataDefinitions.object(for: key) === dataDefinition)
        XCTAssertTrue(dataDefinition.directory?.path().contains("/Header-2/Dictionary-3b04/DataDefinitions-2605{") == true)
    }

    func testWeakReferenceSettersUseTypedefPIDPathAndUniqueKeys() throws {
        let source = URL(fileURLWithPath: "\(fixtureRoot)/empty.aaf")
        let url = makeTempURL("weak_ref_setters.aaf")
        try FileManager.default.copyItem(at: source, to: url)

        let file = try AAFFile(url: url, mode: "r+")
        let dataDefinitionWeakReference = try XCTUnwrap(file.metaDictionary?.lookupTypeDefinition(named: "DataDefinitionWeakReference"))
        XCTAssertEqual(dataDefinitionWeakReference.weakReferencePIDPath, [0x0002, 0x3b04, 0x2605])

        let dictionary = try file.dictionary
        let dataDefinitions = try XCTUnwrap(dictionary.get("DataDefinitions", allKeys: false) as? AAFStrongReferenceSetProperty)
        let dataDefinition = try XCTUnwrap(try dataDefinitions.values().first)
        let dataDefinitionID = try XCTUnwrap(try dataDefinition.uniqueKey as? AUID)
        let key = AAFReferenceKey.auid(dataDefinitionID)

        let operation = try file.create.OperationDefinition()
        let weakProperty = try XCTUnwrap(operation.get("DataDefinition") as? AAFWeakReferenceProperty)
        try weakProperty.setObjectValue(dataDefinition)

        XCTAssertEqual(weakProperty.weakReferenceIndex, 2)
        XCTAssertEqual(weakProperty.keyPID, 0x1b01)
        XCTAssertEqual(weakProperty.keySize, 16)
        XCTAssertEqual(weakProperty.referenceKey, key)
        XCTAssertEqual(file.weakReferenceTable[2], [0x0002, 0x3b04, 0x2605])
        XCTAssertTrue(try weakProperty.objectValue() === dataDefinition)

        let codec = try file.create.CodecDefinition()
        let weakVector = try XCTUnwrap(codec.get("DataDefinitions") as? AAFWeakReferenceVectorProperty)
        try weakVector.append(dataDefinition)

        XCTAssertEqual(weakVector.weakReferenceIndex, 2)
        XCTAssertEqual(weakVector.keyPID, 0x1b01)
        XCTAssertEqual(weakVector.keySize, 16)
        XCTAssertEqual(weakVector.references, [key])
        XCTAssertEqual(weakVector.indexName, BinaryPrimitives.mangleName("DataDefinitions", pid: 0x2302, size: 22))
        XCTAssertTrue(try weakVector.object(for: key) === dataDefinition)
    }

    func testDictionaryLookupAndRegisterDefinitionMatchReference() throws {
        let url = makeTempURL("dictionary_lookup.aaf")
        let file = try AAFFile(url: url, mode: "w")
        let dictionary = try file.dictionary

        let picture = try XCTUnwrap(try dictionary.lookupDataDefinition("Picture"))
        XCTAssertEqual(try picture.definitionName, "DataDef_Picture")
        XCTAssertEqual(try picture.definitionShortName, "Picture")
        XCTAssertTrue(try dictionary.lookupDataDefinition("DataDef_Picture") === picture)
        XCTAssertTrue(try dictionary.lookupDataDefinition(try XCTUnwrap(picture.definitionAUID)) === picture)
        XCTAssertTrue(try dictionary.lookupDataDefinition(try XCTUnwrap(picture.definitionUUID)) === picture)
        XCTAssertTrue(try dictionary.lookupDataDefinition(picture) === picture)

        let aafContainer = try XCTUnwrap(try dictionary.lookupContainerDefinition("AAF"))
        XCTAssertEqual(try aafContainer.definitionName, "ContainerDef_AAF")

        let codec = try XCTUnwrap(try dictionary.lookupCodecDefinition("CodecDef_DNxHD"))
        XCTAssertEqual(try codec.definitionName, "CodecDef_DNxHD")

        let uint32Type = try XCTUnwrap(try dictionary.lookupTypeDefinition("aafUInt32"))
        XCTAssertEqual(uint32Type.typeName, "aafUInt32")

        let custom = try file.create.DataDefinition()
        let customID = try AUID("0d010102-0101-8888-060e-2b3404010101")
        try custom.setDefinitionAUID(customID)
        try custom.setDefinitionName("DataDef_SwiftLookup")
        try custom.setDefinitionDescription("Swift dictionary lookup test")
        try dictionary.registerDefinition(custom)

        XCTAssertTrue(try dictionary.lookupDataDefinition("SwiftLookup") === custom)
        XCTAssertTrue(try dictionary.lookup_datadef(customID) === custom)
        try file.close()

        let reopened = try AAFFile(url: url)
        let reopenedCustom = try XCTUnwrap(try reopened.dictionary.lookupDataDefinition("SwiftLookup"))
        XCTAssertEqual(try reopenedCustom.definitionAUID, customID)
        XCTAssertEqual(try reopenedCustom.definitionDescription, "Swift dictionary lookup test")
    }

    func testDefinitionFactoryOperationAndParameterHelpersMatchReference() throws {
        let url = makeTempURL("operation_parameter_defs.aaf")
        let file = try AAFFile(url: url, mode: "w")
        let dictionary = try file.dictionary

        let parameterID = UUID()
        let operationID = UUID()
        let rationalType = try XCTUnwrap(try dictionary.lookupTypeDefinition("Rational"))

        let parameter = try file.create.ParameterDef(parameterID, "AvidEffectID", "avid effect id", rationalType)
        try dictionary.registerDefinition(parameter)
        XCTAssertEqual(try parameter.parameterTypeDefinition()?.typeName, "Rational")

        let operation = try file.create.OperationDef(operationID, "MatteKey_2", "matte key def")
        try operation.setOperationMediaKind("Picture")
        try operation.setOperationNumberInputs(3)
        try operation.get("IsTimeWarp")?.setDecodedValue(false)
        try operation.get("Bypass")?.setDecodedValue(UInt32(2))
        try operation.get("OperationCategory")?.setDecodedValue("OperationCategory_Effect")
        try operation.operationParametersDefined()?.append(parameter)
        try dictionary.registerDefinition(operation)

        XCTAssertEqual(try operation.operationMediaKind(), "Picture")
        XCTAssertEqual(try operation.operationNumberInputs(), 3)
        XCTAssertEqual(try operation.operationParametersDefined()?.objects().first?.definitionAUID, try parameter.definitionAUID)
        try file.close()

        let reopened = try AAFFile(url: url)
        let reopenedParameter = try XCTUnwrap(try reopened.dictionary.lookupParameterDefinition("AvidEffectID"))
        XCTAssertEqual(try reopenedParameter.definitionUUID, parameterID)
        XCTAssertEqual(try reopenedParameter.parameterTypeDefinition()?.typeName, "Rational")

        let reopenedOperation = try XCTUnwrap(try reopened.dictionary.lookupOperationDefinition("MatteKey_2"))
        XCTAssertEqual(try reopenedOperation.definitionUUID, operationID)
        XCTAssertEqual(try reopenedOperation.operationMediaKind(), "Picture")
        XCTAssertEqual(try reopenedOperation.operationNumberInputs(), 3)
        XCTAssertEqual(try reopenedOperation.get("OperationCategory")?.decodedValue() as? String, "OperationCategory_Effect")
        XCTAssertEqual(try reopenedOperation.operationParametersDefined()?.objects().first?.definitionUUID, parameterID)
    }

    func testMobContentAndSequenceConvenienceMatchReference() throws {
        let url = makeTempURL("mob_content_sequence.aaf")
        let file = try AAFFile(url: url, mode: "w")
        var expectedMobs: [MobID: String] = [:]

        for index in 0..<10 {
            let mob = try file.create.MasterMob("TestMob\(index)")
            let mobID = try XCTUnwrap(try mob.mobID)
            try file.content.mobs.append(mob)
            expectedMobs[mobID] = "TestMob\(index)"
        }

        let sourceMob = try file.create.SourceMob("Source")
        try sourceMob.setSourceMobDescriptor(try file.create.TapeDescriptor())
        let sourceSlot = try sourceMob.createPictureSlot("25")
        let sourceSequence = try XCTUnwrap(try sourceSlot.segment)
        try sourceSequence.components.append(try file.create.Filler(mediaKind: "picture", length: 180))
        try file.content.mobs.append(sourceMob)

        let compMob = try file.create.CompositionMob("Comp")
        let compSlot = try compMob.createTimelineSlot(" 30000/1001")
        let compSequence = try file.create.Sequence(mediaKind: "picture")
        try compSlot.setSegment(compSequence)
        try compSequence.components.append(try file.create.Filler(mediaKind: "picture", length: 100))

        let clip = try sourceMob.createSourceClip(slotID: 1)
        XCTAssertEqual(try clip.componentLength, 180)
        XCTAssertTrue(try clip.sourceMob === sourceMob)
        XCTAssertTrue(try clip.sourceSlot === sourceSlot)
        try compSequence.components.append(clip)
        try file.content.mobs.append(compMob)

        XCTAssertEqual(try compSlot.slotLength, 280)
        XCTAssertEqual(try file.content.masterMobs().count, 10)
        XCTAssertEqual(try file.content.sourceMobs().count, 1)
        XCTAssertEqual(try file.content.compositionMobs().count, 1)
        try file.close()

        let reopened = try AAFFile(url: url)
        XCTAssertEqual(try reopened.content.mobs.count, 12)
        XCTAssertEqual(try reopened.content.masterMobs().count, 10)
        for mob in try reopened.content.masterMobs() {
            let mobID = try XCTUnwrap(try mob.mobID)
            XCTAssertEqual(try mob.mobName, expectedMobs[mobID])
        }

        let reopenedComposition = try XCTUnwrap(try reopened.content.compositionMobs().first)
        let reopenedSlot = try reopenedComposition.slot(at: 1)
        XCTAssertEqual(try reopenedSlot.editRate, try AAFRational("30000/1001"))
        XCTAssertEqual(try reopenedSlot.slotLength, 280)

        let reopenedSequence = try XCTUnwrap(try reopenedSlot.segment)
        XCTAssertEqual(try reopenedSequence.components.count, 2)
        let reopenedClip = try XCTUnwrap(try reopenedSequence.component(at: 120))
        XCTAssertEqual(try reopenedClip.componentLength, 180)
        XCTAssertEqual(try reopenedClip.sourceMob?.mobName, "Source")
        XCTAssertEqual(try reopenedClip.sourceSlot?.slotID, 1)
    }

    func testSourceClipWalkAndDependantMobsMatchReference() throws {
        let url = makeTempURL("source_walk_dependants.aaf")
        let file = try AAFFile(url: url, mode: "w")

        let sourceMob = try file.create.SourceMob("Source")
        try sourceMob.setSourceMobDescriptor(try file.create.TapeDescriptor())
        let sourceSlot = try sourceMob.createTimelineSlot("25")
        try sourceSlot.setSegment(try file.create.Filler(mediaKind: "picture", length: 64))
        try file.content.mobs.append(sourceMob)

        let masterMob = try file.create.MasterMob("Master")
        let masterSlot = try masterMob.createTimelineSlot("25")
        let masterClip = try sourceMob.createSourceClip(slotID: 1)
        try masterSlot.setSegment(masterClip)
        try file.content.mobs.append(masterMob)

        let compMob = try file.create.CompositionMob("Comp")
        let compSlot = try compMob.createTimelineSlot("25")
        let compClip = try masterMob.createSourceClip(slotID: 1)
        try compSlot.setSegment(compClip)
        try file.content.mobs.append(compMob)

        XCTAssertEqual(try masterClip.walkSourceClip().map(\.name), ["Filler"])
        XCTAssertEqual(try compClip.walkSourceClip().map(\.name), ["SourceClip", "Filler"])
        XCTAssertEqual(try compMob.dependantMobs().compactMap { try $0.mobName }, ["Source", "Master"])
        try file.close()

        let reopened = try AAFFile(url: url)
        let reopenedComp = try XCTUnwrap(try reopened.content.compositionMobs().first)
        XCTAssertEqual(try reopenedComp.dependantMobs().compactMap { try $0.mobName }, ["Source", "Master"])
        let reopenedClip = try XCTUnwrap(try reopenedComp.slot(at: 1).segment)
        XCTAssertEqual(try reopenedClip.walkSourceClip().map(\.name), ["SourceClip", "Filler"])
    }

    func testTaggedValueAndCommentsHelperMatchReference() throws {
        let url = makeTempURL("tagged_value_comments.aaf")
        let file = try AAFFile(url: url, mode: "w")

        let t1 = try file.create.TaggedValue("name1", 3221)
        XCTAssertEqual(try t1.taggedValueTypeDefinition()?.typeName, "aafInt32")
        XCTAssertEqual(try t1.taggedValue as? Int32, 3221)

        let t2 = try file.create.TaggedValue("name2", 45, "aafInt64")
        XCTAssertEqual(try t2.taggedValueTypeDefinition()?.typeName, "aafInt64")
        XCTAssertEqual(try t2.taggedValue as? Int64, 45)

        let t3 = try file.create.TaggedValue()
        try t3.setTaggedName("name3")
        try t3.encodeTaggedValue("24000/1001", valueType: "Rational")
        XCTAssertEqual(try t3.taggedValueTypeDefinition()?.typeName, "Rational")
        XCTAssertEqual(try t3.taggedValue as? AAFRational, try AAFRational("24000/1001"))

        let mob = try file.create.MasterMob("Tagged Mob")
        try mob.comments.set("Value", for: "Test")
        try mob.comments.append(try file.create.TaggedValue("Test2", 42))
        XCTAssertEqual(try mob.comments.value(for: "Test") as? String, "Value")
        XCTAssertEqual(try mob.comments.value(for: "Test2") as? Int32, 42)
        try file.content.mobs.append(mob)
        try file.close()

        let reopened = try AAFFile(url: url)
        let reopenedMob = try XCTUnwrap(try reopened.content.masterMobs().first)
        XCTAssertEqual(try reopenedMob.comments.value(for: "Test") as? String, "Value")
        XCTAssertEqual(try reopenedMob.comments.value(for: "Test2") as? Int32, 42)
        let items = try reopenedMob.comments.items()
        XCTAssertEqual(items.map(\.name).sorted(), ["Test", "Test2"])
    }

    func testEssenceDescriptorAndLocatorConvenienceMatchReference() throws {
        let url = makeTempURL("essence_descriptor_locator.aaf")
        let file = try AAFFile(url: url, mode: "w")

        let sourceMob = try file.create.SourceMob("FileMob")
        let locator = try file.create.NetworkLocator("some_path.mov")
        let descriptor = try file.create.CDCIDescriptor()
        try descriptor.locator.append(locator)
        try descriptor.setSampleRate("30000/1001")
        try descriptor.setFileDescriptorLength(10)
        try descriptor.setContainerFormat("AAF")
        try descriptor.setCodecDefinition("CodecDef_DNxHD")
        try descriptor.get("ComponentWidth")?.setDecodedValue(UInt32(8))
        try descriptor.get("HorizontalSubsampling")?.setDecodedValue(UInt32(4))
        try descriptor.get("ImageAspectRatio")?.setDecodedValue("16/9")
        try descriptor.get("StoredWidth")?.setDecodedValue(UInt32(1920))
        try descriptor.get("StoredHeight")?.setDecodedValue(UInt32(1080))
        try descriptor.get("FrameLayout")?.setDecodedValue("FullFrame")
        try descriptor.get("VideoLineMap")?.setDecodedValue([Int32(42), Int32(0)])
        try sourceMob.setSourceMobDescriptor(descriptor)
        try file.content.mobs.append(sourceMob)
        try file.close()

        let reopened = try AAFFile(url: url)
        let reopenedSourceMob = try XCTUnwrap(try reopened.content.sourceMobs().first)
        let reopenedDescriptor = try XCTUnwrap(try reopenedSourceMob.sourceMobDescriptor)
        XCTAssertEqual(try reopenedDescriptor.sampleRate, try AAFRational("30000/1001"))
        XCTAssertEqual(try reopenedDescriptor.fileDescriptorLength, 10)
        XCTAssertEqual(try reopenedDescriptor.containerFormat?.definitionName, "ContainerDef_AAF")
        XCTAssertEqual(try reopenedDescriptor.codecDefinition?.definitionName, "CodecDef_DNxHD")
        XCTAssertEqual(try reopenedDescriptor.locator.objects().first?.urlString, "some_path.mov")
        XCTAssertEqual(try reopenedDescriptor.get("StoredWidth")?.decodedValue() as? UInt32, 1920)
        XCTAssertEqual(try reopenedDescriptor.get("FrameLayout")?.decodedValue() as? String, "FullFrame")
    }

    func testEssenceDataCreateAndMobLookupMatchReference() throws {
        let url = makeTempURL("create_essence.aaf")
        let testData = Data("Essence Data!!".utf8)
        let mobID = MobID(integer: 1)

        let file = try AAFFile(url: url, mode: "w")
        let mob = try file.create.SourceMob()
        try mob.setSourceMobDescriptor(try file.create.TapeDescriptor())
        try file.content.mobs.append(mob)

        let essenceData = try file.create.EssenceData()
        try essenceData.setEssenceMob(mob)
        try file.content.essenceData.append(essenceData)
        try essenceData.open("w").write(testData)

        try essenceData.setEssenceMob(mob)
        try mob.setMobID(mobID)
        try essenceData.setEssenceMobID(mobID)
        try file.close()

        let reopened = try AAFFile(url: url)
        let reopenedEssence = try XCTUnwrap(try reopened.content.essenceData.object(for: .mobID(mobID)))
        XCTAssertEqual(try reopenedEssence.essenceMob?.mobID, mobID)
        XCTAssertEqual(try reopenedEssence.open("r").read(), testData)
    }

    func testEssenceDataDetachedWriteAndReadErrorsMatchReference() throws {
        let detachedURL = makeTempURL("essencedata_detached_write.aaf")
        let cleanURL = makeTempURL("essencedata_detached_clean.aaf")
        let readErrorURL = makeTempURL("essencedata_read_exception.aaf")
        let testData = Data("Essence Data!!".utf8)
        let mobID = MobID(integer: 1)

        let detachedFile = try AAFFile(url: detachedURL, mode: "w")
        let detachedEssence = try detachedFile.create.EssenceData()
        try detachedEssence.setEssenceMobID(mobID)
        try detachedEssence.open("w").write(testData)
        try detachedFile.content.essenceData.append(detachedEssence)
        XCTAssertEqual(try detachedEssence.open("r").read(), testData)
        try detachedFile.close()

        let reopenedDetached = try AAFFile(url: detachedURL)
        let reopenedEssence = try XCTUnwrap(try reopenedDetached.content.essenceData.object(for: .mobID(mobID)))
        XCTAssertEqual(try reopenedEssence.open("r").read(), testData)

        let cleanFile = try AAFFile(url: cleanURL, mode: "w")
        let cleanEssence = try cleanFile.create.EssenceData()
        try cleanEssence.setEssenceMobID(mobID)
        try cleanEssence.open("w").write(testData)
        try cleanFile.close()

        let reopenedClean = try AAFFile(url: cleanURL)
        XCTAssertNil(try reopenedClean.cfb.find("/tmp"))
        XCTAssertFalse(try reopenedClean.content.contains("EssenceData", allKeys: false))

        let readErrorFile = try AAFFile(url: readErrorURL, mode: "w")
        let readErrorEssence = try readErrorFile.create.EssenceData()
        try readErrorEssence.setEssenceMobID(mobID)
        XCTAssertThrowsError(try readErrorEssence.open("r"))
        try readErrorFile.content.essenceData.append(readErrorEssence)
        try readErrorFile.close()

        let reopenedReadError = try AAFFile(url: readErrorURL)
        let reopenedReadErrorEssence = try XCTUnwrap(try reopenedReadError.content.essenceData.object(for: .mobID(mobID)))
        XCTAssertThrowsError(try reopenedReadErrorEssence.open("r"))
    }

    func testSourceMobCreateEssenceMatchesReference() throws {
        let onlineURL = makeTempURL("source_mob_create_essence.aaf")
        let offlineURL = makeTempURL("source_mob_create_essence_offline.aaf")

        let onlineFile = try AAFFile(url: onlineURL, mode: "w")
        let onlineMob = try onlineFile.create.SourceMob("Online")
        try onlineMob.setSourceMobDescriptor(try onlineFile.create.TapeDescriptor())
        try onlineFile.content.mobs.append(onlineMob)
        let onlineEssence = try onlineMob.createEssence(editRate: "25", mediaKind: "picture", slotID: 99, offline: false)
        XCTAssertNotNil(onlineEssence.essenceData)
        XCTAssertEqual(try onlineEssence.slot.slotID, 1)
        XCTAssertEqual(try onlineEssence.slot.segment?.mediaKind, "Picture")
        let onlineMobID = try XCTUnwrap(try onlineMob.mobID)
        XCTAssertEqual(try onlineEssence.essenceData?.essenceMobID, onlineMobID)
        try XCTUnwrap(onlineEssence.essenceData).open("w").write(Data("raw essence".utf8))
        try onlineFile.close()

        let reopenedOnline = try AAFFile(url: onlineURL)
        let reopenedOnlineMob = try XCTUnwrap(try reopenedOnline.content.sourceMobs().first)
        let reopenedOnlineMobID = try XCTUnwrap(try reopenedOnlineMob.mobID)
        XCTAssertNotNil(try reopenedOnline.content.essenceData.object(for: .mobID(reopenedOnlineMobID)))
        XCTAssertEqual(try reopenedOnlineMob.slot(at: 1).segment?.mediaKind, "Picture")

        let offlineFile = try AAFFile(url: offlineURL, mode: "w")
        let offlineMob = try offlineFile.create.SourceMob("Offline")
        try offlineMob.setSourceMobDescriptor(try offlineFile.create.TapeDescriptor())
        try offlineFile.content.mobs.append(offlineMob)
        let offlineEssence = try offlineMob.createEssence(editRate: "25", mediaKind: "sound", offline: true)
        XCTAssertNil(offlineEssence.essenceData)
        XCTAssertEqual(try offlineEssence.slot.slotID, 1)
        XCTAssertEqual(try offlineEssence.slot.segment?.mediaKind, "Sound")
        try offlineFile.close()

        let reopenedOffline = try AAFFile(url: offlineURL)
        XCTAssertFalse(try reopenedOffline.content.contains("EssenceData", allKeys: false))
    }

    func testWaveReaderMatchesReferenceWaveReader() throws {
        let url = makeTempURL("reader_24bit.wav")
        let pcmData = Data((0..<24).map { UInt8($0) })
        try AAFAudio.writeWAV(url: url, channels: 2, sampleRate: 48_000, sampleWidth: 3, pcmData: pcmData)

        let reader = try AAFWaveReader(url: url)
        XCTAssertEqual(reader.getnchannels(), 2)
        XCTAssertEqual(reader.getframerate(), 48_000)
        XCTAssertEqual(reader.getsampwidth(), 3)
        XCTAssertEqual(reader.getblockalign(), 6)
        XCTAssertEqual(reader.getnframes(), 4)
        XCTAssertEqual(reader.readframes(2), pcmData.prefix(12))
        XCTAssertEqual(reader.readFrames(10), pcmData.dropFirst(12))
        XCTAssertTrue(reader.readFrames(1).isEmpty)
    }

    func testImportAndExportAudioEssenceMatchReference() throws {
        let wavURL = makeTempURL("import_audio.wav")
        let exportURL = makeTempURL("export_audio.wav")
        let aafURL = makeTempURL("import_audio.aaf")
        let sampleRate = 48_000
        let frames = sampleRate
        let pcmData = Data((0..<(frames * 2)).map { UInt8($0 & 0xff) })
        try AAFAudio.writeWAV(url: wavURL, channels: 1, sampleRate: sampleRate, sampleWidth: 2, pcmData: pcmData)

        let file = try AAFFile(url: aafURL, mode: "w")
        let tapeMob = try file.create.SourceMob("Tape")
        try file.content.mobs.append(tapeMob)
        _ = try tapeMob.createTapeSlots(tapeName: "Tape", editRate: 24, timecodeFPS: 24, mediaKind: "sound")
        let tape = try tapeMob.createSourceClip(slotID: 1, start: 240)

        let masterMob = try file.create.MasterMob("Audio")
        try file.content.mobs.append(masterMob)
        let importedSlot = try masterMob.importAudioEssence(path: wavURL.path, editRate: 24, tape: tape)
        XCTAssertEqual(try importedSlot.segment?.componentLength, 24)
        try file.close()

        let reopened = try AAFFile(url: aafURL)
        let reopenedMaster = try XCTUnwrap(try reopened.content.masterMobs().first)
        XCTAssertEqual(try reopenedMaster.slot(at: 1).segment?.componentLength, 24)

        var pcmMob: AAFObject?
        for mob in try reopened.content.sourceMobs() {
            if try mob.sourceMobDescriptor?.isAAFInstance(named: "PCMDescriptor") == true {
                pcmMob = mob
                break
            }
        }
        let reopenedPCMMob = try XCTUnwrap(pcmMob)
        let descriptor = try XCTUnwrap(try reopenedPCMMob.sourceMobDescriptor)
        XCTAssertEqual(try descriptor.fileDescriptorLength, Int64(frames))
        XCTAssertEqual(try descriptor.get("Channels")?.decodedValue() as? UInt32, 1)
        XCTAssertEqual(try descriptor.get("QuantizationBits")?.decodedValue() as? UInt32, 16)
        XCTAssertEqual(try reopenedPCMMob.essence?.open("r").read(), pcmData)

        try reopenedPCMMob.exportAudio(path: exportURL.path)
        XCTAssertEqual(try Data(contentsOf: exportURL), try Data(contentsOf: wavURL))
    }

    func testDNXFrameParsingMatchesReferenceVideoModule() throws {
        let progressive = try makeDNXFrame(cid: 1253, width: 1920, height: 1080, bitDepth: 8, interlaced: false)
        let interlaced = try makeDNXFrame(cid: 1242, width: 1920, height: 540, bitDepth: 8, interlaced: true)

        let progressiveHeader = try AAFVideo.readDNXFrameHeader(progressive)
        XCTAssertEqual(progressiveHeader, AAFDNXFrameHeader(cid: 1253, width: 1920, height: 1080, bitDepth: 8, interlaced: false))
        XCTAssertEqual(try AAFVideo.dnxFrameSize(cid: 1253, width: 1920, height: 1080), 188_416)
        XCTAssertEqual(AAFVideo.dnxCompressionAUIDs[1253], try AUID("04010202-7113-0000-060e-2b340401010a"))

        let interlacedHeader = try AAFVideo.readDNXFrameHeader(interlaced)
        XCTAssertEqual(interlacedHeader, AAFDNXFrameHeader(cid: 1242, width: 1920, height: 540, bitDepth: 8, interlaced: true))
        XCTAssertEqual(try AAFVideo.dnxFrameSize(cid: 1242, width: 1920, height: 540), 606_208)

        var stream = Data()
        stream.append(progressive)
        stream.append(interlaced)
        stream.append(Data([1, 2, 3]))
        let packets = try AAFVideo.iterDNXStream(data: stream)
        XCTAssertEqual(packets.count, 2)
        XCTAssertEqual(packets[0], progressive)
        XCTAssertEqual(packets[1], interlaced)

        XCTAssertThrowsError(try AAFVideo.readDNXFrameHeader(Data(repeating: 0, count: 640)))
    }

    func testCreateSequenceWorkflowMatchesReferenceShape() throws {
        let url = makeTempURL("create_sequence_shape.aaf")
        let file = try AAFFile(url: url, mode: "w")

        let videoRate = "30000/1001"
        let compMob = try file.create.CompositionMob("Composition")
        let sequence = try file.create.Sequence(mediaKind: "picture")
        let timelineSlot = try compMob.createTimelineSlot(videoRate)
        try timelineSlot.setSegment(sequence)
        try file.content.mobs.append(compMob)

        let length: Int64 = 60 * 30
        let fillerLength: Int64 = 100
        var mobCount = 1
        var componentCount = 0

        for index in 0..<2 {
            let tapeMob = try file.create.SourceMob("Tape")
            let tapeSlots = try tapeMob.createTapeSlots(tapeName: "tape_name", editRate: videoRate, timecodeFPS: 30)
            try tapeSlots.slot.segment?.setComponentLength(length)
            try file.content.mobs.append(tapeMob)
            mobCount += 1

            let fileMob = try file.create.SourceMob("File")
            let locator = try file.create.NetworkLocator("some_path.mov")
            let descriptor = try file.create.CDCIDescriptor()
            try descriptor.locator.append(locator)
            try descriptor.get("ComponentWidth")?.setDecodedValue(UInt32(8))
            try descriptor.get("HorizontalSubsampling")?.setDecodedValue(UInt32(4))
            try descriptor.get("ImageAspectRatio")?.setDecodedValue("16/9")
            try descriptor.get("StoredWidth")?.setDecodedValue(UInt32(1920))
            try descriptor.get("StoredHeight")?.setDecodedValue(UInt32(1080))
            try descriptor.get("FrameLayout")?.setDecodedValue("FullFrame")
            try descriptor.get("VideoLineMap")?.setDecodedValue([Int32(42), Int32(0)])
            try descriptor.setSampleRate(videoRate)
            try descriptor.setFileDescriptorLength(10)
            try descriptor.setContainerFormat("AAF")
            try fileMob.setSourceMobDescriptor(descriptor)

            let tapeClip = try tapeMob.createSourceClip(slotID: 1, length: length)
            let fileSlot = try fileMob.createPictureSlot(videoRate)
            try fileSlot.segment?.components.append(tapeClip)
            try file.content.mobs.append(fileMob)
            mobCount += 1

            let masterMob = try file.create.MasterMob("Master Mob \(index)")
            try masterMob.comments.set("Value", for: "Test")
            try masterMob.comments.append(try file.create.TaggedValue("Test2", 42))
            let fileClip = try fileMob.createSourceClip(slotID: 1)
            XCTAssertEqual(try fileClip.componentLength, length)
            let masterSlot = try masterMob.createPictureSlot(videoRate)
            try masterSlot.segment?.components.append(fileClip)
            try file.content.mobs.append(masterMob)
            mobCount += 1

            let masterClip = try masterMob.createSourceClip(slotID: 1)
            XCTAssertEqual(try masterClip.componentLength, length)
            try sequence.components.append(masterClip)
            componentCount += 1

            try sequence.components.append(try file.create.Filler(mediaKind: "picture", length: fillerLength))
            componentCount += 1
        }
        try file.close()

        let reopened = try AAFFile(url: url)
        XCTAssertEqual(try reopened.content.mobs.count, mobCount)
        let reopenedComposition = try XCTUnwrap(try reopened.content.compositionMobs().first)
        let reopenedSlot = try reopenedComposition.slot(at: 1)
        let reopenedSequence = try XCTUnwrap(try reopenedSlot.segment)
        XCTAssertEqual(try reopenedSequence.components.count, componentCount)
        XCTAssertEqual(try reopenedSlot.slotLength, Int64(2) * (length + fillerLength))
        XCTAssertEqual(try reopened.content.masterMobs().first?.comments.value(for: "Test") as? String, "Value")
    }

    func testOperationGroupAndConstantValueMatchReference() throws {
        let url = makeTempURL("operation_group_constant_value.aaf")
        let file = try AAFFile(url: url, mode: "w")
        let dictionary = try file.dictionary

        let parameterID = UUID()
        let operationID = UUID()
        let rationalType = try XCTUnwrap(try dictionary.lookupTypeDefinition("Rational"))
        let parameter = try file.create.ParameterDef(parameterID, "AvidEffectID", "avid effect id", rationalType)
        try dictionary.registerDefinition(parameter)

        let operationDefinition = try file.create.OperationDef(operationID, "MatteKey_2", "matte key def")
        try operationDefinition.setOperationMediaKind("Picture")
        try operationDefinition.setOperationNumberInputs(3)
        try operationDefinition.operationParametersDefined()?.append(parameter)
        try dictionary.registerDefinition(operationDefinition)

        let operationGroup = try file.create.OperationGroup(operationDefinition, 100)
        let constantValue = try file.create.ConstantValue(parameter, try AAFRational("1/2"))
        try operationGroup.operationGroupParameters?.append(constantValue)

        let mob = try file.create.MasterMob("Operation Mob")
        try file.content.mobs.append(mob)
        let slot = try mob.createPictureSlot()
        try slot.segment?.components.append(operationGroup)
        try file.close()

        let reopened = try AAFFile(url: url)
        let reopenedOperationDefinition = try XCTUnwrap(try reopened.dictionary.lookupOperationDefinition("MatteKey_2"))
        let reopenedMob = try XCTUnwrap(try reopened.content.masterMobs().first)
        let reopenedSlot = try reopenedMob.slot(at: 1)
        let reopenedOperationGroup = try XCTUnwrap(try reopenedSlot.segment?.components.objects().first)
        XCTAssertEqual(try reopenedOperationGroup.componentLength, 100)
        XCTAssertEqual(try reopenedOperationGroup.operationDefinitionObject?.definitionAUID, try reopenedOperationDefinition.definitionAUID)

        let reopenedParameter = try XCTUnwrap(try reopenedOperationGroup.operationGroupParameters?.values().first)
        XCTAssertEqual(try reopenedParameter.parameterName, "AvidEffectID")
        XCTAssertEqual(try reopenedParameter.constantValue as? AAFRational, try AAFRational("1/2"))
    }

    func testInterpolationDefinitionFactoryAndMathMatchReference() throws {
        let url = makeTempURL("interpolation_defs.aaf")
        let file = try AAFFile(url: url, mode: "w")
        let dictionary = try file.dictionary
        XCTAssertFalse(dictionary.contains("InterpolationDefinitions", allKeys: false))

        let interpolation = try file.create.InterpolationDef(AAFInterpolationIDs.linear, "InterpolationDef_Linear", "")
        try dictionary.registerDefinition(interpolation)
        let interpolationDefinitions = try XCTUnwrap(dictionary.get("InterpolationDefinitions", allKeys: false) as? AAFStrongReferenceSetProperty)
        XCTAssertEqual(interpolationDefinitions.count, 1)
        let linear = try XCTUnwrap(try dictionary.lookupInterpolationDefinition(AAFInterpolationIDs.linear))
        XCTAssertEqual(try linear.definitionName, "InterpolationDef_Linear")
        XCTAssertTrue(try dictionary.lookupInterpolationDefinition("InterpolationDef_Linear") === linear)

        XCTAssertEqual(AAFInterpolation.lerp(0, 10, 0.5), 5)
        XCTAssertEqual(try AAFInterpolation.bezierInterpolate((0, 0), (0.25, 0), (0.75, 1), (1, 1), 0.5), 0.5, accuracy: 0.000001)
        XCTAssertEqual(try AAFInterpolation.cubicInterpolate((-5, 0), (0, 0), (10, 20), (15, 20), 5), 10, accuracy: 0.000001)
    }

    func testVaryingValueControlPointInterpolationMatchesReference() throws {
        let url = makeTempURL("varying_value_linear.aaf")
        let file = try AAFFile(url: url, mode: "w")
        let dictionary = try file.dictionary

        let parameterID = UUID()
        let operationID = UUID()
        let rationalType = try XCTUnwrap(try dictionary.lookupTypeDefinition("Rational"))
        let parameter = try file.create.ParameterDef(parameterID, "AvidOpacity", "opacity", rationalType)
        try dictionary.registerDefinition(parameter)
        try dictionary.registerDefinition(try file.create.InterpolationDef(AAFInterpolationIDs.linear, "InterpolationDef_Linear", ""))

        let operationDefinition = try file.create.OperationDef(operationID, "OpacityOperation", "opacity operation")
        try operationDefinition.setOperationMediaKind("Picture")
        try operationDefinition.setOperationNumberInputs(1)
        try operationDefinition.operationParametersDefined()?.append(parameter)
        try dictionary.registerDefinition(operationDefinition)

        let varyingValue = try file.create.VaryingValue(parameter, AAFInterpolationIDs.linear)
        try varyingValue.addKeyframe(time: 0, value: AAFRational(0, 1))
        try varyingValue.addKeyframe(time: 10, value: AAFRational(20, 1))
        try varyingValue.addKeyframe(time: 5, value: AAFRational(10, 1))
        try varyingValue.addKeyframe(time: 5, value: AAFRational(12, 1))

        XCTAssertEqual(try varyingValue.pointList.count, 3)
        XCTAssertEqual(try varyingValue.nearestKeyframeIndex(time: 6), 1)
        XCTAssertEqual(try varyingValue.value(at: -1), 0, accuracy: 0.000001)
        XCTAssertEqual(try varyingValue.value(at: 2.5), 6, accuracy: 0.000001)
        XCTAssertEqual(try varyingValue.value(at: 7.5), 16, accuracy: 0.000001)
        XCTAssertEqual(try varyingValue.value(at: 12), 20, accuracy: 0.000001)

        let operationGroup = try file.create.OperationGroup(operationDefinition, 10)
        try operationGroup.operationGroupParameters?.append(varyingValue)
        let mob = try file.create.MasterMob("Varying Mob")
        try file.content.mobs.append(mob)
        let slot = try mob.createPictureSlot()
        try slot.segment?.components.append(operationGroup)
        try file.close()

        let reopened = try AAFFile(url: url)
        let reopenedMob = try XCTUnwrap(try reopened.content.masterMobs().first)
        let reopenedSlot = try reopenedMob.slot(at: 1)
        let reopenedOperationGroup = try XCTUnwrap(try reopenedSlot.segment?.components.objects().first)
        let reopenedVaryingValue = try XCTUnwrap(try reopenedOperationGroup.operationGroupParameters?.values().first)
        XCTAssertEqual(try reopenedVaryingValue.parameterName, "AvidOpacity")
        XCTAssertEqual(try reopenedVaryingValue.interpolationDefinitionObject?.definitionAUID, AAFInterpolationIDs.linear)
        XCTAssertEqual(try reopenedVaryingValue.pointList.count, 3)
        XCTAssertEqual(try reopenedVaryingValue.value(at: 2.5), 6, accuracy: 0.000001)
        XCTAssertEqual(try reopenedVaryingValue.value(at: 7.5), 16, accuracy: 0.000001)
    }

    func testGenerateOffsetMapMatchesReferenceIntegrationShape() throws {
        let file = try AAFFile(url: makeTempURL("offset_map.aaf"), mode: "w")
        let dictionary = try file.dictionary
        let rationalType = try XCTUnwrap(try dictionary.lookupTypeDefinition("Rational"))
        let parameter = try file.create.ParameterDef(UUID(), "SpeedRatio", "speed ratio", rationalType)
        try dictionary.registerDefinition(parameter)
        try dictionary.registerDefinition(try file.create.InterpolationDef(AAFInterpolationIDs.linear, "InterpolationDef_Linear", ""))

        let speedMap = try file.create.VaryingValue(parameter, AAFInterpolationIDs.linear)
        try speedMap.addKeyframe(time: 0, value: AAFRational(1, 1))
        try speedMap.addKeyframe(time: 2, value: AAFRational(1, 1))

        let offsetMap = try speedMap.generateOffsetMap(start: 0, end: 2)
        XCTAssertEqual(offsetMap.count, 5)
        XCTAssertEqual(offsetMap.map(\.time), [0.0, 0.5, 1.0, 1.5, 2.0])
        XCTAssertEqual(offsetMap.map(\.value), [0.0, 0.5, 1.0, 1.5, 2.0])
    }

    func testTransitionSelectorNestedScopeAndPulldownConvenienceMatchReference() throws {
        let url = makeTempURL("component_variants.aaf")
        let file = try AAFFile(url: url, mode: "w")
        let dictionary = try file.dictionary

        let operationDefinition = try file.create.OperationDef(UUID(), "VideoDissolve_2", "")
        try operationDefinition.setOperationMediaKind("Picture")
        try operationDefinition.setOperationNumberInputs(2)
        try dictionary.registerDefinition(operationDefinition)

        let operationGroup = try file.create.OperationGroup(operationDefinition, 20, mediaKind: "picture")
        let transition = try file.create.Transition(mediaKind: "picture", length: 20, cutPoint: 10, operationGroup: operationGroup)
        XCTAssertEqual(try transition.cutPoint, 10)
        XCTAssertTrue(try transition.transitionOperationGroup === operationGroup)

        let selected = try file.create.Filler(mediaKind: "picture", length: 30)
        let alternate = try file.create.Filler(mediaKind: "picture", length: 30)
        let selector = try file.create.Selector(mediaKind: "picture", length: 30, selected: selected, alternates: [alternate])
        XCTAssertTrue(try selector.selectorSelected === selected)
        XCTAssertEqual(try selector.selectorAlternates.count, 1)

        let nestedScope = try file.create.NestedScope(mediaKind: "picture", length: 24)
        try nestedScope.nestedScopeSlots.append(try file.create.Filler(mediaKind: "picture", length: 12))
        try nestedScope.nestedScopeSlots.append(try file.create.Filler(mediaKind: "picture", length: 24))
        XCTAssertEqual(try nestedScope.computedSegmentLength(), 24)

        let input = try file.create.Filler(mediaKind: "picture", length: 48)
        let pulldown = try file.create.Pulldown(mediaKind: "picture", length: 48, inputSegment: input, kind: "TwoThreePD", direction: "TapeToFilmSpeed", phaseFrame: 1)
        XCTAssertTrue(try pulldown.pulldownInputSegment === input)
        XCTAssertEqual(try pulldown.pulldownKind, "TwoThreePD")
        XCTAssertEqual(try pulldown.pulldownDirection, "TapeToFilmSpeed")
        XCTAssertEqual(try pulldown.phaseFrame, 1)

        let sequence = try file.create.Sequence(mediaKind: "picture")
        try sequence.components.append(try file.create.Filler(mediaKind: "picture", length: 50))
        try sequence.components.append(transition)
        try sequence.components.append(selector)
        try sequence.components.append(nestedScope)
        try sequence.components.append(pulldown)

        XCTAssertEqual(try sequence.sequencePositions().map(\.position), [0, 30, 30, 60, 84])
        XCTAssertTrue(try sequence.component(at: 30) === transition)
        XCTAssertTrue(try sequence.component(at: 50) === selector)

        let mob = try file.create.CompositionMob("Component Variants")
        try file.content.mobs.append(mob)
        let slot = try mob.createPictureSlot()
        try slot.setSegment(sequence)
        XCTAssertEqual(try slot.slotLength, 132)
        try file.close()

        let reopened = try AAFFile(url: url)
        let reopenedMob = try XCTUnwrap(try reopened.content.compositionMobs().first)
        let reopenedSlot = try reopenedMob.slot(at: 1)
        XCTAssertEqual(try reopenedSlot.slotLength, 132)
        let reopenedSequence = try XCTUnwrap(try reopenedSlot.segment)
        let reopenedTransition = try XCTUnwrap(try reopenedSequence.component(at: 30))
        XCTAssertEqual(try reopenedTransition.cutPoint, 10)
        XCTAssertEqual(try reopenedTransition.transitionOperationGroup?.operationDefinitionObject?.definitionName, "VideoDissolve_2")
    }

    func testTypeDefinitionsEncodeValuesWithReferenceSemantics() throws {
        let file = try AAFFile(path: "\(fixtureRoot)/empty.aaf")
        let metaDictionary = try XCTUnwrap(file.metaDictionary)

        let int16 = try XCTUnwrap(metaDictionary.lookupTypeDefinition(named: "aafInt16"))
        XCTAssertEqual(try int16.encode(Int16(-2)), Data([0xfe, 0xff]))
        XCTAssertEqual(try int16.decode(Data([0xfe, 0xff])) as? Int16, -2)

        let boolean = try XCTUnwrap(metaDictionary.lookupTypeDefinition(named: "Boolean"))
        XCTAssertEqual(try boolean.encode(true), Data([1]))
        XCTAssertEqual(try boolean.decode(Data([1])) as? Bool, true)

        let versionType = try XCTUnwrap(metaDictionary.lookupTypeDefinition(named: "VersionType"))
        let versionData = try versionType.encode(["major": Int8(1), "minor": Int8(2)])
        XCTAssertEqual(versionData, Data([1, 2]))
        let version = try XCTUnwrap(try versionType.decode(versionData) as? [String: Any])
        XCTAssertEqual(version["major"] as? Int8, 1)
        XCTAssertEqual(version["minor"] as? Int8, 2)

        let dateType = try XCTUnwrap(metaDictionary.lookupTypeDefinition(named: "DateStruct"))
        let dateComponents = try XCTUnwrap(try dateType.decode(try dateType.encode([
            "year": Int16(2026),
            "month": UInt8(5),
            "day": UInt8(15)
        ])) as? DateComponents)
        XCTAssertEqual(dateComponents.year, 2026)
        XCTAssertEqual(dateComponents.month, 5)
        XCTAssertEqual(dateComponents.day, 15)

        let timeType = try XCTUnwrap(metaDictionary.lookupTypeDefinition(named: "TimeStruct"))
        let timeComponents = try XCTUnwrap(try timeType.decode(try timeType.encode([
            "hour": UInt8(12),
            "minute": UInt8(34),
            "second": UInt8(56),
            "fraction": UInt8(7)
        ])) as? DateComponents)
        XCTAssertEqual(timeComponents.hour, 12)
        XCTAssertEqual(timeComponents.minute, 34)
        XCTAssertEqual(timeComponents.second, 56)
        XCTAssertEqual(timeComponents.nanosecond, 7_000)

        let timestampType = try XCTUnwrap(metaDictionary.lookupTypeDefinition(named: "TimeStamp"))
        let timestampData = try timestampType.encode([
            "date": ["year": Int16(2026), "month": UInt8(5), "day": UInt8(15)],
            "time": ["hour": UInt8(12), "minute": UInt8(34), "second": UInt8(56), "fraction": UInt8(0)]
        ])
        let timestamp = try XCTUnwrap(try timestampType.decode(timestampData) as? Date)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let timestampComponents = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: timestamp)
        XCTAssertEqual(timestampComponents.year, 2026)
        XCTAssertEqual(timestampComponents.month, 5)
        XCTAssertEqual(timestampComponents.day, 15)
        XCTAssertEqual(timestampComponents.hour, 12)
        XCTAssertEqual(timestampComponents.minute, 34)
        XCTAssertEqual(timestampComponents.second, 56)

        let rationalType = try XCTUnwrap(metaDictionary.lookupTypeDefinition(named: "Rational"))
        let rationalData = try rationalType.encode(AAFRational(24, 1))
        XCTAssertEqual(try rationalType.decode(rationalData) as? AAFRational, AAFRational(24, 1))

        let stringType = try XCTUnwrap(metaDictionary.lookupTypeDefinition(named: "aafString"))
        XCTAssertEqual(try stringType.decode(try stringType.encode("SwiftAAF")) as? String, "SwiftAAF")

        let fixedArray = try XCTUnwrap(metaDictionary.lookupTypeDefinition(named: "aafUInt8Array8"))
        XCTAssertEqual(try fixedArray.encode([UInt8(1), UInt8(2), UInt8(3)]), Data([1, 2, 3, 0, 0, 0, 0, 0]))

        let variableArray = try XCTUnwrap(metaDictionary.lookupTypeDefinition(named: "aafUInt32Array"))
        let variableData = try variableArray.encode([UInt32(1), UInt32(2), UInt32(3)])
        let variableValues = try XCTUnwrap(try variableArray.decode(variableData) as? [Any])
        XCTAssertEqual(variableValues.compactMap { $0 as? UInt32 }, [1, 2, 3])

        let extEnum = try XCTUnwrap(metaDictionary.lookupTypeDefinition(named: "OperationCategoryType"))
        let effectAUID = try AUID("0d010102-0101-0100-060e-2b3404010101")
        XCTAssertEqual(try extEnum.encode("OperationCategory_Effect"), Data(effectAUID.bytesLE))
        XCTAssertEqual(try extEnum.decode(Data(effectAUID.bytesLE)) as? String, "OperationCategory_Effect")

        let indirect = try XCTUnwrap(metaDictionary.lookupTypeDefinition(named: "aafIndirect"))
        let indirectData = try indirect.encode("hello")
        XCTAssertEqual(indirectData.first, 0x4c)
        XCTAssertEqual(try indirect.decode(indirectData) as? String, "hello")
    }

    private func makeTempURL(_ filename: String) -> URL {
        let root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("swiftaaf_property_tests", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root.appendingPathComponent(filename)
    }

    private func makeDNXFrame(cid: Int, width: Int, height: Int, bitDepth: Int, interlaced: Bool) throws -> Data {
        let size = try AAFVideo.dnxFrameSize(cid: cid, width: width, height: height)
        var bytes = Array(repeating: UInt8(0), count: size)
        bytes[0] = 0x00
        bytes[1] = 0x00
        bytes[2] = 0x02
        bytes[3] = 0x80
        bytes[4] = 0x01
        bytes[5] = interlaced ? 0x02 : 0x00
        writeInt16BE(Int16(height), to: &bytes, at: 24)
        writeInt16BE(Int16(width), to: &bytes, at: 26)
        switch bitDepth {
        case 8:
            bytes[33] = 1 << 5
        case 10:
            bytes[33] = 2 << 5
        case 12:
            bytes[33] = 3 << 5
        default:
            throw AAFError.invalidValue("unsupported test DNx bit depth")
        }
        writeInt32BE(Int32(cid), to: &bytes, at: 40)
        return Data(bytes)
    }

    private func writeInt16BE(_ value: Int16, to bytes: inout [UInt8], at offset: Int) {
        let raw = UInt16(bitPattern: value)
        bytes[offset] = UInt8((raw >> 8) & 0xff)
        bytes[offset + 1] = UInt8(raw & 0xff)
    }

    private func writeInt32BE(_ value: Int32, to bytes: inout [UInt8], at offset: Int) {
        let raw = UInt32(bitPattern: value)
        bytes[offset] = UInt8((raw >> 24) & 0xff)
        bytes[offset + 1] = UInt8((raw >> 16) & 0xff)
        bytes[offset + 2] = UInt8((raw >> 8) & 0xff)
        bytes[offset + 3] = UInt8(raw & 0xff)
    }
}
