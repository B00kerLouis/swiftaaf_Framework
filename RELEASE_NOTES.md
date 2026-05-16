# SwiftAAF Framework v1.0.0

This release publishes the SwiftAAF macOS framework together with the local
Release build output under `Build/`.

## Included Build

- `Build/Products/Release/swiftaaf_Framework.framework`
- `Build/Products/Release/swiftaaf_Framework.framework.dSYM`
- Xcode Release build intermediates under `Build/Intermediates.noindex`

The included framework binary is a macOS arm64 dynamic framework.

## What It Does

SwiftAAF Framework is a native Swift framework for reading, writing, and
generating AAF files on macOS. It includes Compound File Binary storage support,
AAF metadata/property handling, and linked-media sequence writers for editorial
workflows.

Use it when you need to:

- Open and inspect AAF files in Swift.
- Read mobs and metadata from existing AAF containers.
- Generate AAF output from Swift tooling.
- Create linked-media AAF deliveries for Avid Media Composer workflows.
- Work with MXF or QuickTime linked sequence output through the provided writer
  APIs.

## How To Use

1. Download or clone this repository.
2. In your macOS Xcode project, add:
   `Build/Products/Release/swiftaaf_Framework.framework`
3. In the target settings, add the framework to **Frameworks, Libraries, and
   Embedded Content**.
4. Import the module in Swift:

```swift
import swiftaaf_Framework
```

5. Open an AAF file with `AAFFile`:

```swift
let file = try AAFFile(url: URL(fileURLWithPath: "/path/to/file.aaf"))
let mobs = try file.content.mobs.objects()
```

For Media Composer delivery, prefer linked OP-Atom MXF workflows through
`AAFMXFSequenceWriter`, then validate the generated AAF by importing or linking
it in a real Media Composer project.

## Build From Source

The framework can also be rebuilt from source:

```sh
xcodebuild -project swiftaaf_Framework.xcodeproj \
  -scheme swiftaaf_Framework \
  -configuration Release \
  -destination 'platform=macOS' \
  build
```

## Notes

- Platform: macOS
- Architecture in this checked-in Release build: arm64
- License: AGPL-3.0-or-later
