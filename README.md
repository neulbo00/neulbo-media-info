# neulbo MEDIA INFO

Professional media metadata inspector for macOS. Public-distribution architecture, dark native UI, offline-first.

## Current starter status

This repository is the initial application foundation, not a finished MediaInfo replacement.

- Native SwiftUI macOS shell
- Multi-file selection and drag & drop
- Inspector-engine abstraction
- AVFoundation starter inspector for formats supported by macOS
- Explicit unsupported-format state for MXF/MTS/M2TS and codecs not exposed by AVFoundation

## Planned analysis engine

The production engine will use MediaInfoLib for container and stream metadata, with a separately packaged FFmpeg/FFprobe-based optional QC layer. The engine integration is intentionally isolated behind `MediaInspecting` so licensing, packaging, and update strategy can be verified before distribution.

## Build

1. Install Xcode 16 or later.
2. Install XcodeGen: `brew install xcodegen`
3. From this directory run: `xcodegen generate`
4. Open `neulbo-media-info.xcodeproj` and build the `NeulboMediaInfo` scheme.

Minimum deployment target: macOS 14.0. Apple Silicon is the primary target.

## Distribution checklist

Before public release:
- Integrate and pin MediaInfoLib version.
- Review and include all third-party license notices.
- Decide whether FFmpeg is bundled, optional, or excluded.
- Add automated tests with legally distributable sample media.
- Add hardened runtime, Developer ID signing, notarization, and DMG packaging.
- Verify universal/Intel support separately; it is not promised by this starter.

## Supported target formats

MOV, MP4, MXF, MTS, M2TS, WAV, MP3, Apple ProRes, Avid DNxHD and DNxHR.

The target list is not a claim that every format is fully parsed by this starter. Full coverage depends on the MediaInfoLib integration and test corpus.
