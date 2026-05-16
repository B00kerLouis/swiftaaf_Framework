# SwiftAAF Framework

SwiftAAF Framework is a native Swift framework for reading, writing, and generating AAF files on macOS. It includes Compound File Binary storage, AAF metadata and property handling, and linked-media AAF writers for Avid Media Composer workflows.

## Build

```sh
xcodebuild -project swiftaaf_Framework.xcodeproj -scheme swiftaaf_Framework -configuration Debug -destination 'platform=macOS' build
```

## Test

```sh
xcodebuild -project swiftaaf_Framework.xcodeproj -scheme swiftaaf_Framework -configuration Debug -destination 'platform=macOS' test
```

## Basic Usage

Import `swiftaaf_Framework.framework` in an Xcode project, then use `AAFFile` to read or write AAF files. Use `AAFMXFSequenceWriter` for linked MXF sequence delivery.

```swift
import swiftaaf_Framework

let file = try AAFFile(url: URL(fileURLWithPath: "/path/to/file.aaf"))
let mobs = try file.content.mobs.objects()
```

For Media Composer delivery, prefer OP-Atom MXF linked AAF output and validate the result with `xcodebuild` plus a real Media Composer import/link test.

## License

This project is licensed under AGPL-3.0-or-later.
