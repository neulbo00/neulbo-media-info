# Work Log

Project: neulbo MEDIA INFO  
Repository: https://github.com/neulbo00/neulbo-media-info  
Target: macOS 14+, Apple Silicon primary  
Last updated: 2026-11-28 (JST)

## 2026-11-28 - MediaInfo CLI dependency and distribution review

### Goal

Ship a macOS app that can use the full MediaInfo engine on another supported Mac without requiring the user to install Homebrew or MediaInfo separately.

### Repository baseline verified

- Default branch: `main`.
- Baseline commit: `e43876553d65b2d256c4d965f3bdf3d09c65d3e8` (`Document MediaInfo CLI adapter setup`).
- The README documents a SwiftUI macOS shell, a MediaInfo CLI JSON adapter, and an AVFoundation fallback.
- The adapter looks for a bundled executable in app Resources, then local paths `/opt/homebrew/bin/mediainfo` and `/usr/local/bin/mediainfo`.
- The repository README explicitly states that the CLI executable is not yet bundled and a local MediaInfo installation is currently required for the full engine during development.
- Minimum deployment target is macOS 14.0; Apple Silicon is the primary target.

### Local environment evidence supplied by the user

The user's terminal output reports:

- `/opt/homebrew/bin/mediainfo`
- MediaInfo CLI / MediaInfoLib version `26.10`
- The executable's `otool -L` output includes:
  - `/opt/homebrew/opt/libmediainfo/lib/libmediainfo.0.dylib`
  - `/opt/homebrew/opt/libzen/lib/libzen.0.dylib`

This confirms that the current local CLI binary has Homebrew-prefix dynamic-library dependencies. Copying only the `mediainfo` executable into an app bundle is therefore not a safe standalone-distribution strategy.

### Technical assessment

The next investigation should evaluate an app-bundled dependency closure before choosing the final packaging approach.

For a bundled CLI approach, inspect direct and transitive dylib dependencies, architecture slices, install names, and runtime library lookup paths. If the required dylibs are bundled, update the executable and library install names / load paths appropriately, then verify execution from inside the app bundle on a clean machine without Homebrew.

A statically linked or independently reproducible build remains an alternative, but should not be selected until build complexity, licensing, and maintenance costs are compared.

Code signing, hardened runtime, notarization, and distribution packaging are later release requirements and must be tested after the runtime dependency layout is stable.

### Pending evidence / next actions

1. Obtain the user's output for:
   - `otool -L /opt/homebrew/opt/libmediainfo/lib/libmediainfo.0.dylib`
   - `otool -L /opt/homebrew/opt/libzen/lib/libzen.0.dylib`
   - `file /opt/homebrew/bin/mediainfo`
   - `file /opt/homebrew/opt/libmediainfo/lib/libmediainfo.0.dylib`
   - `file /opt/homebrew/opt/libzen/lib/libzen.0.dylib`
   - `brew list --versions mediainfo libmediainfo libzen`
2. Inspect the complete transitive dependency tree and identify any non-system Homebrew libraries.
3. Inspect the repository's Swift adapter and XcodeGen configuration to confirm the expected bundled executable path and resource-copy behavior.
4. Choose and implement the smallest reproducible bundling strategy.
5. Build and test on Apple Silicon, then verify on a Mac environment without Homebrew / MediaInfo.
6. Add automated checks so CI verifies that the packaged app contains the executable and its runtime dependencies.

### CI status note

The earlier conversation mentioned a GitHub Actions run marked `cancelled`. That specific run has not been independently re-verified in this work-log update. The commit-scoped workflow-run lookup available during this review returned no runs; it is not sufficient evidence to conclude that no workflow ran or that a particular run was cancelled. Re-check the Actions run history and logs when the relevant run ID or workflow context is available.

### Current status

- [x] Confirm repository and baseline commit.
- [x] Confirm README's documented CLI adapter and that the executable is not yet bundled.
- [x] Record the user's local MediaInfo 26.10 / Homebrew dependency evidence.
- [x] Record the standalone-distribution risk.
- [ ] Inspect transitive dylib dependencies.
- [ ] Inspect and test app-resource bundling.
- [ ] Implement and verify Homebrew-independent packaging.
- [ ] Verify signing, notarization, and release artifact.

No application source code or packaging configuration was changed in this entry; this commit adds the investigation log only.
