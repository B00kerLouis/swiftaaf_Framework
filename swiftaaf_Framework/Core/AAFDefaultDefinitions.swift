import Foundation

struct AAFDefaultDefinitionRecord {
    let id: String
    let name: String
    let description: String
}

struct AAFDefaultCodecDefinitionRecord {
    let id: String
    let name: String
    let description: String
    let fileDescriptorClass: String
    let dataDefinitionNames: [String]
}

enum AAFDefaultDefinitions {
    static let dataDefinitions: [AAFDefaultDefinitionRecord] = [
        AAFDefaultDefinitionRecord(id: "01030202-0100-0000-060e-2b3404010101", name: "DataDef_Picture", description: "Picture data"),
        AAFDefaultDefinitionRecord(id: "01030202-0200-0000-060e-2b3404010101", name: "DataDef_Sound", description: "Sound data"),
        AAFDefaultDefinitionRecord(id: "01030202-0300-0000-060e-2b3404010101", name: "DataDef_Data", description: "Data"),
        AAFDefaultDefinitionRecord(id: "6f3c8ce1-6cef-11d2-807d-006008143e6f", name: "DataDef_LegacyPicture", description: "Picture data (legacy)"),
        AAFDefaultDefinitionRecord(id: "05cba731-1daa-11d3-80ad-006008143e6f", name: "DataDef_Matte", description: "Matte data"),
        AAFDefaultDefinitionRecord(id: "05cba732-1daa-11d3-80ad-006008143e6f", name: "DataDef_PictureWithMatte", description: "Picture and Matte data"),
        AAFDefaultDefinitionRecord(id: "78e1ebe1-6cef-11d2-807d-006008143e6f", name: "DataDef_LegacySound", description: "Sound data (legacy)"),
        AAFDefaultDefinitionRecord(id: "01030201-0100-0000-060e-2b3404010101", name: "DataDef_Timecode", description: "Timecode data"),
        AAFDefaultDefinitionRecord(id: "7f275e81-77e5-11d2-807f-006008143e6f", name: "DataDef_LegacyTimecode", description: "Timecode data (legacy)"),
        AAFDefaultDefinitionRecord(id: "d2bb2af0-d234-11d2-89ee-006097116212", name: "DataDef_Edgecode", description: "Edgecode data"),
        AAFDefaultDefinitionRecord(id: "01030201-1000-0000-060e-2b3404010101", name: "DataDef_DescriptiveMetadata", description: "Descriptive metadata"),
        AAFDefaultDefinitionRecord(id: "01030203-0100-0000-060e-2b3404010105", name: "DataDef_Auxiliary", description: "Auxiliary data"),
        AAFDefaultDefinitionRecord(id: "851419d0-2e4f-11d3-8a5b-0050040ef7d2", name: "DataDef_Unknown", description: "Data kind not known"),
    ]

    static let containerDefinitions: [AAFDefaultDefinitionRecord] = [
        AAFDefaultDefinitionRecord(id: "4313b572-d8ba-11d2-809b-006008143e6f", name: "ContainerDef_External", description: ""),
        AAFDefaultDefinitionRecord(id: "4b1c1a46-03f2-11d4-80fb-006008143e6f", name: "ContainerDef_OMF", description: ""),
        AAFDefaultDefinitionRecord(id: "4313b571-d8ba-11d2-809b-006008143e6f", name: "ContainerDef_AAF", description: ""),
        AAFDefaultDefinitionRecord(id: "42464141-000d-4d4f-060e-2b34010101ff", name: "ContainerDef_AAFMSS", description: ""),
        AAFDefaultDefinitionRecord(id: "4b464141-000d-4d4f-060e-2b34010101ff", name: "ContainerDef_AAFKLV", description: ""),
        AAFDefaultDefinitionRecord(id: "58464141-000d-4d4f-060e-2b34010101ff", name: "ContainerDef_AAFXML", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-0101-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_625x50I_50Mbps_DefinedTemplate", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-0102-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_625x50I_50Mbps_ExtendedTemplate", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-017f-060e-2b3404010102", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_625x50I_50Mbps_PictureOnly", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-0201-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_525x5994I_50Mbps_DefinedTemplate", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-0202-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_525x5994I_50Mbps_ExtendedTemplate", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-027f-060e-2b3404010102", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_525x5994I_50Mbps_PictureOnly", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-0301-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_625x50I_40Mbps_DefinedTemplate", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-0302-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_625x50I_40Mbps_ExtendedTemplate", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-037f-060e-2b3404010102", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_625x50I_40Mbps_PictureOnly", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-0401-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_525x5994I_40Mbps_DefinedTemplate", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-0402-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_525x5994I_40Mbps_ExtendedTemplate", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-047f-060e-2b3404010102", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_525x5994I_40Mbps_PictureOnly", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-0501-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_625x50I_30Mbps_DefinedTemplate", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-0502-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_625x50I_30Mbps_ExtendedTemplate", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-057f-060e-2b3404010102", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_625x50I_30Mbps_PictureOnly", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-0601-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_525x5994I_30Mbps_DefinedTemplate", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-0602-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_525x5994I_30Mbps_ExtendedTemplate", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0201-067f-060e-2b3404010102", name: "ContainerDef_MXFGC_Framewrapped_SMPTE_D10_525x5994I_30Mbps_PictureOnly", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-0101-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_IECDV_525x5994I_25Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-0102-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_IECDV_525x5994I_25Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-0201-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_IECDV_625x50I_25Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-0202-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_IECDV_625x50I_25Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-0301-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_IECDV_525x5994I_25Mbps_SMPTE322M", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-0302-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_IECDV_525x5994I_25Mbps_SMPTE322M", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-0401-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_IECDV_625x50I_25Mbps_SMPTE322M", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-0402-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_IECDV_625x50I_25Mbps_SMPTE322M", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-3f01-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_IECDV_UndefinedSource_25Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-3f02-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_IECDV_UndefinedSource_25Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-4001-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_DVbased_525x5994I_25Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-4002-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_DVbased_525x5994I_25Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-4101-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_DVbased_625x50I_25Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-4102-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_DVbased_625x50I_25Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-5001-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_DVbased_525x5994I_50Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-5002-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_DVbased_525x5994I_50Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-5101-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_DVbased_625x50I_50Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-5102-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_DVbased_625x50I_50Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-6001-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_DVbased_1080x5994I_100Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-6002-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_DVbased_1080x5994I_100Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-6101-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_DVbased_1080x50I_100Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-6102-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_DVbased_1080x50I_100Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-6201-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_DVbased_720x5994P_100Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-6202-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_DVbased_720x5994P_100Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-6301-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_DVbased_720x50P_100Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-6302-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_DVbased_720x50P_100Mbps", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-7f01-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_DVbased_UndefinedSource", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0202-7f02-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_DVbased_UndefinedSource", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0204-6001-060e-2b3404010102", name: "ContainerDef_MXFGC_Framewrapped_MPEGES_VideoStream0_SID", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0204-6107-060e-2b3404010102", name: "ContainerDef_MXFGC_CustomClosedGOPwrapped_MPEGES_VideoStream1_SID", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0205-0101-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_Uncompressed_525x5994I_720_422", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0205-0102-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_Uncompressed_525x5994I_720_422", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0205-0103-060e-2b3404010101", name: "ContainerDef_MXFGC_Linewrapped_Uncompressed_525x5994I_720_422", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0205-0105-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_Uncompressed_625x50I_720_422", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0205-0106-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_Uncompressed_625x50I_720_422", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0205-0107-060e-2b3404010101", name: "ContainerDef_MXFGC_Linewrapped_Uncompressed_625x50I_720_422", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0205-0119-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_Uncompressed_525x5994P_960_422", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0205-011a-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_Uncompressed_525x5994P_960_422", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0205-011b-060e-2b3404010101", name: "ContainerDef_MXFGC_Linewrapped_Uncompressed_525x5994P_960_422", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0205-011d-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_Uncompressed_625x50P_960_422", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0205-011e-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_Uncompressed_625x50P_960_422", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0205-011f-060e-2b3404010101", name: "ContainerDef_MXFGC_Linewrapped_Uncompressed_625x50P_960_422", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0206-0100-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_Broadcast_Wave_audio_data", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0206-0200-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_Broadcast_Wave_audio_data", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0206-0300-060e-2b3404010101", name: "ContainerDef_MXFGC_Framewrapped_AES3_audio_data", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0206-0400-060e-2b3404010101", name: "ContainerDef_MXFGC_Clipwrapped_AES3_audio_data", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-020a-0100-060e-2b3404010103", name: "ContainerDef_MXFGC_Framewrapped_Alaw_Audio", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-020a-0200-060e-2b3404010103", name: "ContainerDef_MXFGC_Clipwrapped_Alaw_Audio", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-020a-0300-060e-2b3404010103", name: "ContainerDef_MXFGC_Customwrapped_Alaw_Audio", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0210-6002-060e-2b340401010a", name: "ContainerDef_MXFGC_Clipwrapped_AVCByteStream_VideoStream0_SID", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0211-0100-060e-2b340401010a", name: "ContainerDef_MXFGC_Framewrapped_VC3", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0211-0200-060e-2b340401010a", name: "ContainerDef_MXFGC_Clipwrapped_VC3", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0212-0100-060e-2b340401010a", name: "ContainerDef_MXFGC_Framewrapped_VC1", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-0212-0200-060e-2b340401010a", name: "ContainerDef_MXFGC_Clipwrapped_VC1", description: ""),
        AAFDefaultDefinitionRecord(id: "0d010301-027f-0100-060e-2b3404010103", name: "ContainerDef_MXFGC_Generic_Essence_Multiple_Mappings", description: ""),
        AAFDefaultDefinitionRecord(id: "0d011301-0101-0100-060e-2b3404010106", name: "ContainerDef_RIFFWAVE", description: ""),
        AAFDefaultDefinitionRecord(id: "0d011301-0102-0200-060e-2b3404010107", name: "ContainerDef_JFIF", description: ""),
        AAFDefaultDefinitionRecord(id: "0d011301-0104-0100-060e-2b3404010106", name: "ContainerDef_AIFFAIFC", description: ""),
        AAFDefaultDefinitionRecord(id: "0e040301-0206-0101-060e-2b3404010101", name: "ContainerDef_MXFGC_Avid_DNX_220X_1080p", description: ""),
        AAFDefaultDefinitionRecord(id: "0e040301-0206-0102-060e-2b3404010101", name: "ContainerDef_MXFGC_Avid_DNX_145_1080p", description: ""),
        AAFDefaultDefinitionRecord(id: "0e040301-0206-0103-060e-2b3404010101", name: "ContainerDef_MXFGC_Avid_DNX_220_1080p", description: ""),
        AAFDefaultDefinitionRecord(id: "0e040301-0206-0104-060e-2b3404010101", name: "ContainerDef_MXFGC_Avid_DNX_36_1080p", description: ""),
        AAFDefaultDefinitionRecord(id: "0e040301-0206-0201-060e-2b3404010101", name: "ContainerDef_MXFGC_Avid_DNX_220X_1080i", description: ""),
        AAFDefaultDefinitionRecord(id: "0e040301-0206-0202-060e-2b3404010101", name: "ContainerDef_MXFGC_Avid_DNX_145_1080i", description: ""),
        AAFDefaultDefinitionRecord(id: "0e040301-0206-0203-060e-2b3404010101", name: "ContainerDef_MXFGC_Avid_DNX_220_1080i", description: ""),
        AAFDefaultDefinitionRecord(id: "0e040301-0206-0204-060e-2b3404010101", name: "ContainerDef_MXFGC_Avid_DNX_145_1440_1080i", description: ""),
        AAFDefaultDefinitionRecord(id: "0e040301-0206-0301-060e-2b3404010101", name: "ContainerDef_MXFGC_Avid_DNX_220X_720p", description: ""),
        AAFDefaultDefinitionRecord(id: "0e040301-0206-0302-060e-2b3404010101", name: "ContainerDef_MXFGC_Avid_DNX_220_720p", description: ""),
        AAFDefaultDefinitionRecord(id: "0e040301-0206-0303-060e-2b3404010101", name: "ContainerDef_MXFGC_Avid_DNX_145_720p", description: ""),
    ]

    static let codecDefinitions: [AAFDefaultCodecDefinitionRecord] = [
        AAFDefaultCodecDefinitionRecord(id: "8ef593f6-9521-4344-9ede-b84e8cfdc7da", name: "CodecDef_DNxHD", description: "", fileDescriptorClass: "CDCIDescriptor", dataDefinitionNames: ["DataDef_Picture", "DataDef_LegacyPicture"]),
    ]

    static let interpolationDefinitions: [AAFDefaultDefinitionRecord] = [
        AAFDefaultDefinitionRecord(id: "5b6c85a3-0ede-11d3-80a9-006008143e6f", name: "InterpolationDef_None", description: ""),
        AAFDefaultDefinitionRecord(id: "5b6c85a4-0ede-11d3-80a9-006008143e6f", name: "InterpolationDef_Linear", description: ""),
        AAFDefaultDefinitionRecord(id: "5b6c85a5-0ede-11d3-80a9-006008143e6f", name: "InterpolationDef_Constant", description: ""),
        AAFDefaultDefinitionRecord(id: "5b6c85a6-0ede-11d3-80a9-006008143e6f", name: "InterpolationDef_BSpline", description: ""),
        AAFDefaultDefinitionRecord(id: "15829ec3-1f24-458a-960d-c65bb23c2aa1", name: "InterpolationDef_Log", description: ""),
        AAFDefaultDefinitionRecord(id: "c09153f7-bd18-4e5a-ad09-cbdd654fa001", name: "InterpolationDef_Power", description: ""),
    ]
}
