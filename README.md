# neulbo MEDIA INFO

Professional media metadata inspector for macOS. Public-distribution architecture, dark native UI, offline-first.

## Current implementation status

This repository is the initial application foundation, not a finished MediaInfo replacement.

- Native SwiftUI macOS shell
- Finder Services integration prototype (`NSServices`) with multi-file pasteboard handoff into the app
- Multi-file selection and drag & drop
- Inspector-engine abstraction
- MediaInfo CLI adapter that reads the official MediaInfoLib JSON report when a bundled or locally installed executable is available
- AVFoundation fallback inspector for formats exposed by macOS
- File path, size, duration and video/audio track counts
- Basic video dimensions, nominal frame rate and codec FourCC
- Basic audio sample rate, channel count, bit depth and codec FourCC
- Security-scoped file access during inspection
- Explicit incomplete-analysis warnings
- Expandable, selectable raw MediaInfo JSON report for preserving and reviewing the full engine output

The MediaInfo adapter prefers the bundled `Contents/Resources/mediainfo` executable. For local development, it can also use `/opt/homebrew/bin/mediainfo` or `/usr/local/bin/mediainfo`. The GitHub Actions workflow installs pinned Homebrew runtime components, stages the CLI and required dylibs into the app bundle, verifies their relocated Mach-O dependencies, and uploads an ARM64 app ZIP artifact. The CI artifact is ad-hoc code-signed and signature-verified for engineering validation only. It is not Developer ID signed or notarized and is not suitable for public distribution.

The fallback engine does not provide a full technical report. In particular, MXF/MTS/M2TS, timecode tracks, field order, pixel aspect ratio, complete color metadata, and detailed codec/profile data remain unimplemented.

## Target metadata report

The intended report is organized into:

- **General:** container, file size, duration, stream counts
- **Video:** codec/profile, dimensions, frame rate, field order, pixel aspect ratio, color primaries/transfer/matrix, bit depth, chroma subsampling, frame count and time base
- **Audio:** codec, sample rate, channel layout, bit depth, bitrate and duration
- **Other streams:** timecode, captions, data and menu tracks where present
- **Raw metadata:** full engine report, preserving fields that do not yet have a dedicated UI field

Project-only settings (for example, an NLE project's working audio format or input LUT) must be shown separately and only when the project file or application integration actually provides them. They must not be inferred from the media file.

## Analysis engine

MediaInfoLib is accessed through the official MediaInfo CLI JSON interface. The Swift adapter is implemented behind the `MediaInspecting` abstraction, with AVFoundation as a fallback when the CLI is unavailable. The CI packaging step currently bundles MediaInfo CLI 26.10, libmediainfo 26.10, and libzen 0.4.41_1 for ARM64. The CI verifies the bundled CLI with `DYLD_LIBRARY_PATH` unset and now exercises a generated PCM WAV file to check parsed audio metadata. A separate Homebrew-free Mac test is still required.

A separate FFmpeg/FFprobe-based QC layer may be added for signal-level checks. Container/stream metadata and actual media QC results will remain distinct.

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for the current licensing review note. The exact MediaInfoLib release must be pinned and its complete dependency notices verified before distribution.

## Build

1. Install Xcode 16 or later.
2. Install XcodeGen and MediaInfo for local development: `brew install xcodegen media-info`
3. From the repository root, run `bash Scripts/build-local.sh`. This generates the Xcode project and builds an ARM64 Release app with a build number derived from the current Git revision.
4. The local development app uses the installed `mediainfo` command when available. The standalone MediaInfo runtime packaging and signature checks are performed by the GitHub Actions workflow.

Minimum deployment target: macOS 14.0. Apple Silicon is the primary target.

## App version and icon

The app uses two separate version fields:

- **Marketing version** (`MARKETING_VERSION`, currently `0.1.0`): the user-facing release version. Bump this deliberately when preparing a feature, fix, or release; semantic version changes should not be guessed automatically.
- **Build number** (`CURRENT_PROJECT_VERSION`): generated automatically. GitHub Actions uses the workflow run number, so each CI build receives a new increasing number. Local Release builds use the current Git commit count through `Scripts/build-local.sh`. Rebuilding the same commit intentionally keeps the same build number.

Both values are embedded in `Info.plist`, shown in the About panel, and available in Finder's Get Info panel. The custom macOS AppIcon asset catalog is generated from `Sources/NeulboMediaInfo/Resources/AppIcon.svg` by `Scripts/generate-app-icon.swift`.

For a local Apple Silicon Release build:

```bash
bash Scripts/build-local.sh
```

Use the script rather than the Xcode GUI's default build number when creating a uniquely identified test build.

## Distribution checklist

Before public release:
- Keep the MediaInfo runtime versions pinned and review updates before changing them.
- Include the complete third-party license notices in the app/distribution materials.
- Decide whether FFmpeg is bundled, optional, or excluded.
- Add automated tests with legally distributable sample media.
- Add Developer ID signing, hardened runtime, notarization, and DMG packaging. The current CI ZIP is unsigned and is not a release build.
- Verify universal/Intel support separately; it is not promised by this starter.

## Supported target formats

MOV, MP4, MXF, MTS, M2TS, WAV, MP3, Apple ProRes, Avid DNxHD and DNxHR.

The target list is not a claim that every format is fully parsed by this starter. Full coverage depends on MediaInfoLib integration and a representative test corpus.
