# Work Log

Project: neulbo MEDIA INFO  
Repository: https://github.com/neulbo00/neulbo-media-info  
Target: macOS 14+, Apple Silicon (arm64) only for initial release  
Last updated: 2026-11-29 (JST)

## 2026-11-28 - MediaInfo CLI dependency and distribution review

### Goal

Ship a macOS app that can use the full MediaInfo engine on another supported Mac without requiring the user to install Homebrew or MediaInfo separately.

### Repository baseline verified

- Default branch: `main`.
- Baseline commit: `e43876553d65b2d256c4d965f3bdf3d09c65d3e8` (`Document MediaInfo CLI adapter setup`).
- The README documents a SwiftUI macOS shell, a MediaInfo CLI JSON adapter, and an AVFoundation fallback.
- The adapter looks for a bundled executable in app Resources, then local paths `/opt/homebrew/bin/mediainfo` and `/usr/local/bin/mediainfo`.
- The repository README explicitly states that the CLI executable is not yet bundled and a local MediaInfo installation is currently required for the full engine during development.
- Minimum deployment target is macOS 14.0; Apple Silicon is the initial release target.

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


## 2026-11-28 - Dependency inspection results received

### User-provided terminal results

The user supplied the requested dependency inspection output for MediaInfo 26.10:

- `mediainfo`: Mach-O 64-bit executable, `arm64`.
- `libmediainfo.0.dylib`: Mach-O 64-bit dynamically linked shared library, `arm64`, current version `0.26.10`.
- `libzen.0.dylib`: Mach-O 64-bit dynamically linked shared library, `arm64`, current version `0.4.41`.
- Installed formula versions: `libmediainfo 26.10`, `libzen 0.4.41_1`, `media-info 26.10`.

### Dependency graph observed with otool

`libmediainfo.0.dylib` directly loads:

- `/opt/homebrew/opt/libzen/lib/libzen.0.dylib` (Homebrew dependency)
- `/usr/lib/libcurl.4.dylib` (macOS system library)
- `/usr/lib/libz.1.dylib` (macOS system library)
- `/usr/lib/libc++.1.dylib` (macOS system library)
- `/usr/lib/libSystem.B.dylib` (macOS system library)

`libzen.0.dylib` directly loads:

- `/usr/lib/libc++.1.dylib` (macOS system library)
- `/usr/lib/libSystem.B.dylib` (macOS system library)

The user's initial `file` command for `liblibzen.0.dylib` contained a filename typo and returned not found. The corrected command for `libzen.0.dylib` succeeded and confirmed ARM64.

### Updated assessment

The observed direct non-system dylib dependency chain is currently:

`mediainfo` -> `libmediainfo.0.dylib` -> `libzen.0.dylib`

The inspected `libmediainfo` and `libzen` dependencies do not show further Homebrew dylib dependencies in their reported load commands. This is a direct-load-command inspection, not yet a complete runtime closure proof. The CLI executable's own complete `otool -L` output is still required to confirm its direct dependencies.

The two Homebrew dylibs are strong candidates for app-bundle inclusion. System libraries under `/usr/lib` should remain system-provided and should not be copied into the app.

### Next validation steps

1. Run `otool -L /opt/homebrew/bin/mediainfo` to confirm the CLI's direct dependencies.
2. Inspect the repository's Swift CLI adapter, project-generation configuration, and resource-copy build phases.
3. Confirm whether the adapter launches the executable by a bundle-relative path and whether it uses a process environment compatible with relocated dylibs.4. Prototype bundling and rewrite install names / loader paths (for example, `@executable_path/../Frameworks` or a suitable `@rpath`) only after the actual bundle layout is confirmed.
5. Verify `codesign --verify --deep --strict` and run the bundled CLI on a clean macOS account or machine without Homebrew.
6. Keep signing/notarization as a separate release validation stage.

No app source or packaging configuration was modified in this entry.


## 2026-11-28 - App adapter and build configuration review

### Repository files inspected

- `Sources/NeulboMediaInfo/MediaInfoCLIInspector.swift`
- `project.yml`
- `.github/workflows/macos-build.yml`
- `THIRD_PARTY_NOTICES.md`

### Findings

1. The Swift adapter already checks `Bundle.main.resourceURL/mediainfo` first, then local Homebrew / local executable paths. Therefore the intended bundled executable location is currently the app's top-level `Contents/Resources/mediainfo`.
2. The XcodeGen `project.yml` currently declares only the Swift source directory. It has no resource declaration or copy phase for the MediaInfo executable or dylibs.
3. The GitHub Actions workflow currently installs XcodeGen only, generates the project, and builds the app. It does not install MediaInfo, stage runtime dependencies, package a distributable app, or test a clean Homebrew-free runtime.
4. The current app adapter does not explicitly set a process environment for dynamic library lookup. A bundled CLI must have valid Mach-O install names / run paths; merely copying dylibs into `Contents/Frameworks` will not resolve absolute Homebrew load commands.
5. `THIRD_PARTY_NOTICES.md` still describes MediaInfoLib as planned and not bundled/linked. This must be revised once the actual pinned binaries and license notices are selected.

### Packaging implications

A compatible implementation should preserve the adapter's existing Resources lookup or deliberately update it together with project configuration. A likely bundle layout is:

- `Contents/Resources/mediainfo`
- `Contents/Frameworks/libmediainfo.0.dylib`
- `Contents/Frameworks/libzen.0.dylib`

The executable and both dylibs need corrected load commands. For example, the executable may need a loader-relative reference to `../Frameworks/libmediainfo.0.dylib`; libmediainfo may need a loader-relative reference to `libzen.0.dylib`. Exact commands depend on the executable's actual `otool -L` and `otool -l` output and must be verified after staging. Do not change install names speculatively.

### Remaining blocker

The user's output for `otool -L /opt/homebrew/bin/mediainfo` has not yet been provided. This is needed to confirm the CLI's own direct dylib dependencies before finalizing the staging and rewrite script.

No application source, project configuration, or workflow file was changed in this entry.


## 2026-11-28 - MediaInfo executable dependency output received

### User-provided terminal results

The user supplied:

`file /opt/homebrew/opt/libzen/lib/libzen.0.dylib`:

- `libzen.0.dylib` is a Mach-O 64-bit dynamically linked shared library for `arm64`.

`otool -L /opt/homebrew/bin/mediainfo` reports these direct load commands:

- `/System/Library/Frameworks/CoreFoundation.framework/Versions/A/CoreFoundation`
- `/opt/homebrew/opt/libmediainfo/lib/libmediainfo.0.dylib`
- `/usr/lib/libz.1.dylib`
- `/opt/homebrew/opt/libzen/lib/libzen.0.dylib`
- `/usr/lib/libSystem.B.dylib`
- `/usr/lib/libc++.1.dylib`

### Updated dependency assessment

The CLI's direct Homebrew dependencies are confirmed as:

- `libmediainfo.0.dylib`
- `libzen.0.dylib`

Combined with the previously inspected `libmediainfo` load commands, the observed non-system dependency chain remains:

`mediainfo` -> `libmediainfo.0.dylib` -> `libzen.0.dylib`

The CLI also loads CoreFoundation and standard macOS libraries from system locations. These are expected to be supplied by macOS and should not be copied into the app bundle.

This confirms the direct load-command picture, but it does not by itself prove the complete runtime closure. The Mach-O load commands and dylib IDs / run paths still need inspection before choosing exact `install_name_tool` rewrites.

### Next validation steps

1. Inspect `LC_RPATH` and related load-command metadata for the CLI and both dylibs using `otool -l`; inspect each dylib's install ID using `otool -D`.
2. Confirm the bundle-relative load-command strategy for the intended layout:
   - `Contents/Resources/mediainfo`
   - `Contents/Frameworks/libmediainfo.0.dylib`
   - `Contents/Frameworks/libzen.0.dylib`
3. Implement reproducible staging and load-command rewriting only after those values are confirmed.
4. Build and run the bundled CLI from the app bundle, then verify on a macOS environment without Homebrew.
5. Validate code signing separately after the runtime layout is stable.

No application source, project configuration, or workflow file was changed in this entry; this entry records the newly received dependency evidence only.


## 2026-11-28 - Initial distribution scope agreed

### User-approved product and release direction

The user approved the following initial distribution scope for `neulbo MEDIA INFO`:

- **Distribution channel:** GitHub Releases, with a downloadable DMG.
- **Supported architecture:** Apple Silicon only (`arm64`) for the initial release. Intel support is out of scope for now.
- **Minimum OS:** macOS 14.0 or later.
- **Runtime model:** A standalone app that does not require end users to install Homebrew or MediaInfo separately.
- **MediaInfo runtime:** Bundle the MediaInfo CLI and its required non-system dynamic libraries inside the app. The currently observed candidate layout is:
  - `Contents/Resources/mediainfo`
  - `Contents/Frameworks/libmediainfo.0.dylib`
  - `Contents/Frameworks/libzen.0.dylib`
  This layout remains subject to load-command inspection and clean-environment runtime verification.
- **Updates:** Manual updates through GitHub Releases for the initial release. An in-app update framework such as Sparkle may be considered later, but is not part of the initial scope.
- **Future architecture expansion:** Keep implementation choices as architecture-neutral as practical so a future Intel or Universal build can be considered without promising or implementing it now.

### Release engineering implications

- GitHub Releases is the chosen distribution channel; the release artifact is intended to be a DMG containing the standalone `.app`.
- The build and packaging workflow must produce an ARM64 app and stage the required MediaInfo runtime dependencies reproducibly.
- Code signing, hardened runtime, and Apple notarization remain release-readiness tasks to investigate and validate after the bundle layout works. They are not yet completed or assumed to be available.
- The app's source code, XcodeGen configuration, CI workflow, and release packaging have not yet been changed to implement this decision.

### Current status update

- [x] Agree on initial distribution channel and artifact format (GitHub Releases / DMG).
- [x] Agree on initial architecture and OS scope (Apple Silicon arm64 / macOS 14+).
- [x] Agree on standalone runtime goal and bundled MediaInfo dependencies.
- [x] Agree on manual GitHub Releases updates for the initial release.- [ ] Inspect Mach-O install IDs and `LC_RPATH` values.
- [ ] Implement reproducible ARM64 runtime staging and packaging.
- [ ] Verify the app on a Mac environment without Homebrew / MediaInfo.
- [ ] Complete signing, hardened runtime, notarization, and release validation.

This entry records a product/distribution decision only; it does not claim that the app bundle, DMG, signing, notarization, or release workflow has been implemented.



## 2026-11-28 - Mach-O install IDs and run-path inspection received

### User-provided terminal results
The user ran `otool -D` and inspected `LC_RPATH` / `LC_ID_DYLIB` load commands for the CLI executable and both dylibs.

- `mediainfo`: `otool -D` returned only the file heading and no install ID. This is expected for an executable rather than a dylib.
- `libmediainfo.0.dylib`: its `LC_ID_DYLIB` is currently `/opt/homebrew/opt/libmediainfo/lib/libmediainfo.0.dylib`.
- `libzen.0.dylib`: its `LC_ID_DYLIB` is currently `/opt/homebrew/opt/libzen/lib/libzen.0.dylib`.
- The supplied filtered `otool -l` output contained no `LC_RPATH` entries for these three files.

### Assessment

Both dylib install IDs are absolute Homebrew paths. This confirms that copying the files unchanged into an app bundle would retain Homebrew-specific Mach-O metadata. The candidate bundle layout will require rewriting the dylib IDs and all corresponding dependent load commands to bundle-relative locations, then validating the result with `otool -L` and an actual launch.

No `LC_RPATH` entry was observed in the filtered output. A run-path-based strategy is therefore not currently evidenced; prefer a clear loader-relative install-name strategy unless later inspection or a packaging tool demonstrates a better approach.

The executable having no `LC_ID_DYLIB` is normal and does not indicate an error.

### Next steps

1. Inspect the exact current repository state and prepare a reproducible staging script for the ARM64 CLI and its two confirmed Homebrew dylibs.
2. Stage the files into the app bundle and rewrite:
   - CLI load commands for the bundled `libmediainfo` and `libzen`.
   - `libmediainfo` load command for bundled `libzen`.
   - Each dylib's `LC_ID_DYLIB` to a stable bundle-relative install name.
3. Verify all resulting load commands and architectures with `otool -L`, `otool -D`, and `file`.
4. Execute the bundled CLI from its final Resources location and test the app's adapter.
5. Verify in an environment without Homebrew before claiming standalone operation.

No application binary, source file, project configuration, or packaging workflow was changed in this entry.



## 2026-11-28 - Mach-O results and current packaging source review

### Current repository files re-checked

- `Sources/NeulboMediaInfo/MediaInfoCLIInspector.swift`
- `project.yml`
- `.github/workflows/macos-build.yml`
- `THIRD_PARTY_NOTICES.md`

### Confirmed implementation details

1. The adapter checks `Bundle.main.resourceURL/mediainfo` before local development paths. The executable should therefore remain at `Contents/Resources/mediainfo` for the first packaging implementation.
2. The adapter launches the CLI using Foundation `Process` and does not set a custom environment. The runtime must resolve all non-system dylibs through Mach-O load commands without relying on inherited shell variables such as `DYLD_LIBRARY_PATH`.
3. `project.yml` still has no resource declarations or dependency-staging build phase.
4. The current macOS workflow only generates and builds the app; it does not stage MediaInfo, package a DMG, or run a bundled CLI smoke test.
5. `THIRD_PARTY_NOTICES.md` still marks MediaInfoLib as planned. The binary version and exact notices must be pinned and checked before public distribution.

### Updated Mach-O inspection status

The user-provided `otool -D` / filtered `otool -l` results confirm:

- The CLI executable has no dylib install ID, as expected.
- `libmediainfo.0.dylib` has the absolute Homebrew install ID `/opt/homebrew/opt/libmediainfo/lib/libmediainfo.0.dylib`.
- `libzen.0.dylib` has the absolute Homebrew install ID `/opt/homebrew/opt/libzen/lib/libzen.0.dylib`.
- No `LC_RPATH` entries appeared in the supplied filtered output for these three files.

This supersedes the earlier note that the CLI's `otool -L` output and install-name inspection were still outstanding. The direct dependency graph and dylib IDs are now known. Runtime closure and actual relocation behavior remain unverified.

### Implementation direction

For the agreed layout:

- `Contents/Resources/mediainfo`
- `Contents/Frameworks/libmediainfo.0.dylib`
- `Contents/Frameworks/libzen.0.dylib`

the packaging script should copy the pinned ARM64 binaries, rewrite the CLI's Homebrew load commands to a loader-relative Frameworks path, rewrite libmediainfo's libzen dependency to a loader-relative sibling path, and assign stable non-Homebrew dylib IDs. It must then inspect all load commands and run the bundled CLI. Exact `install_name_tool` commands should be encoded in a repeatable script and tested, not applied manually as an undocumented one-off.

### Next work

1. Confirm the GitHub Actions runner architecture and choose an ARM64 runner/build environment.
2. Add a pinned, reproducible MediaInfo staging script and wire it into XcodeGen / CI.
3. Add a smoke test that invokes the staged executable using only the app-bundle paths.
4. Update third-party notices for the exact shipped binary versions and licenses.
5. Build and test the app and verify it without Homebrew before creating a release artifact.

No application source, project configuration, binary, or CI workflow was modified in this review entry.



## 2026-11-28 - GitHub Actions ARM64 runner selection

### Current runner documentation checked

GitHub's current hosted-runner reference lists `macos-15` as an ARM64 Apple M1 standard runner label. The repository's existing workflow uses `macos-14`, which is not listed among the current standard labels in that reference.

### Decision for the upcoming CI update

Use `runs-on: macos-15` for the ARM64 build and packaging workflow, while keeping the app's minimum deployment target at macOS 14.0. Add an explicit architecture assertion (for example, `uname -m` and `file` / `lipo -archs` checks) so the build fails if the runner or staged MediaInfo artifacts are not ARM64.

Source: https://docs.github.com/en/actions/reference/runners/github-hosted-runners

This is a runner-selection finding only. The workflow has not yet been changed.



## 2026-11-28 - ARM64 MediaInfo staging and CI integration implemented

### Added scripts

- `Scripts/stage-mediainfo.sh`
  - Requires an Apple Silicon host and an existing app bundle.
  - Checks the installed Homebrew formula versions before copying.
  - Copies the MediaInfo CLI into `Contents/Resources/mediainfo`.
  - Copies `libmediainfo.0.dylib` and `libzen.0.dylib` into `Contents/Frameworks`.
  - Rewrites the CLI and dylib load commands to loader-relative paths and assigns stable dylib IDs.
  - Invokes the independent verification script after staging.- `Scripts/verify-bundled-mediainfo.sh`
  - Checks that all three binaries are present and ARM64-only.
  - Rejects non-system absolute dylib dependencies.
  - Checks the expected relocated load commands and dylib IDs.
  - Executes the bundled CLI and checks its reported MediaInfo version.

### Version pins

The staging script currently expects these Homebrew formula versions, matching the user's supplied environment and the current Homebrew formula listings:

- `media-info 26.10`
- `libmediainfo 26.10`
- `libzen 0.4.41_1` (Homebrew formula revision; the dylib's Mach-O current version reported by the user is `0.4.41`).

The CLI runtime is checked for MediaInfoLib version `26.10`. A future formula update will intentionally fail staging until the pins and dependency inspection are reviewed.

### CI workflow updated

- Runner changed to `macos-15`, the GitHub-hosted Apple Silicon ARM64 runner label.
- CI now installs XcodeGen and the Homebrew `media-info` formula.
- The Xcode build is explicitly constrained to `arm64`.
- After the build, CI stages the runtime into the generated app bundle and runs the standalone dependency verification.

### Validation performed in this change

- Both shell scripts passed local `bash -n` syntax checks in the development container.
- Repository contents were re-fetched after writing and reviewed.
- The actual macOS build, Mach-O rewriting, CLI launch, and GitHub Actions run have **not yet been executed or verified** in this change. Those require the Apple Silicon macOS runner (or the user's Mac).

### Remaining work

1. Confirm the GitHub Actions run succeeds and inspect its logs.
2. If CI fails, adjust the script based on the actual runner's Homebrew paths and Mach-O output; do not weaken the dependency checks without evidence.
3. Verify the resulting app on a separate Mac or macOS environment without Homebrew.
4. Complete third-party license/notice packaging before public distribution.
5. Design and agree on the UI separately; no visual design decision has been made.

Sources checked:
- GitHub-hosted runner labels and architecture: https://docs.github.com/en/actions/reference/runners/github-hosted-runners
- Homebrew MediaInfo formula: https://formulae.brew.sh/formula/media-info
- Homebrew MediaInfoLib formula: https://formulae.brew.sh/formula/libmediainfo
- Homebrew ZenLib formula: https://formulae.brew.sh/formula/libzen

This entry records code and workflow changes; it does not claim that a standalone app has already been built or run successfully.

## 2026-11-28 - Run #28 passed; release-engineering follow-up

### Verified CI result

GitHub Actions Run #28 (`850e616b98af3034cbe4bcda7d57344161eed0d4`) completed successfully.

- Apple Silicon runner assertion passed.
- Homebrew MediaInfo runtime installation and version checks passed.
- XcodeGen project generation passed.
- ARM64 app build passed (`** BUILD SUCCEEDED **`).
- Runtime staging and independent verification passed.
- Bundled CLI reported MediaInfoLib 26.10.
- `otool -L` showed the CLI using app-relative paths to the bundled `libmediainfo` and `libzen`; `libmediainfo` used `@loader_path/libzen.0.dylib`.

The run did not upload an artifact. The artifact listing for Run #28 was empty. This run proves the CI build and bundled CLI smoke test on a GitHub-hosted Apple Silicon runner, not launch of the SwiftUI app on a separate Homebrew-free Mac.

### Follow-up changes

- Switch the CI build configuration to Release.
- Verify the app executable, bundle identifier, and ARM64 architecture.
- Create and upload a ZIP containing the standalone `.app` as a 14-day CI artifact.
- Run the bundled CLI smoke test with `DYLD_LIBRARY_PATH` explicitly unset.
- Replace the stale README statement that the CLI is not bundled.
- Include the BSD 2-Clause MediaInfo/MediaInfoLib notice and zlib ZenLib notice, with pinned component versions.

### Remaining release gates

- Validate the new Release workflow and artifact upload in the next Actions run.
- Install and launch the ZIP app on a Mac without Homebrew; inspect real media samples across MOV/MP4/MXF/MTS/M2TS/audio.
- Verify application signing, hardened runtime, notarization, and DMG creation before a public release.

The CI artifact is an unsigned engineering build, not a public release candidate.


## 2026-11-28 - Run #34 passed; metadata smoke test and UI race fix added

### Verified Release build and artifact

GitHub Actions Run #34 (`46086090993`) completed successfully on the Apple Silicon `macos-15` runner.

- Release ARM64 build passed.
- MediaInfo CLI and its two non-system dylib dependencies were staged into the app bundle.
- Relocated Mach-O dependency checks passed.
- Bundled MediaInfo CLI launched with `DYLD_LIBRARY_PATH` unset and reported MediaInfoLib 26.10.
- App executable, Bundle ID (`com.neulbo.media-info`), and ARM64 architecture checks passed.
- Third-party notices were copied into the app bundle.
- ZIP artifact `neulbo-media-info-arm64` was uploaded successfully (3,390,044 bytes; artifact ID `15239406247`; expires 2026-12-12).

Artifact checksum reported by GitHub:
`sha256:b6e2dd216ebcbd7cf4f6a1976626bd1e593795ef02b9da960c1a00e2a8f01e2a`

This is an unsigned engineering artifact. The artifact metadata and CI checks are verified; a separate Homebrew-free Mac installation and GUI launch have not yet been performed.

### Additional engineering changes queued for CI validation

- Added `Scripts/test-bundled-mediainfo.sh`. It generates a one-second stereo 48 kHz / 16-bit PCM WAV file, runs the bundled CLI with `DYLD_LIBRARY_PATH` unset, parses its JSON output, and asserts General and Audio tracks plus sampling rate, channel count, and bit depth.
- Added the synthetic WAV smoke test to the macOS workflow before ZIP creation.
- Fixed a SwiftUI selection race: when users select another file before the previous inspection finishes, the earlier result can no longer overwrite the currently selected file's report or clear its loading state.
- Updated the README to describe the new automated media-analysis smoke test.

### Next verification

The commits above trigger a new Actions run. Confirm the new synthetic WAV test and Release artifact upload both pass before treating this added test as validated. The remaining external gate is still a real app launch and media inspection on a Mac without Homebrew, followed by signing, notarization, and DMG release work.


### Raw metadata report added

- Extended `MediaInspection` to retain the full parsed MediaInfo JSON document.
- The MediaInfo CLI adapter now preserves a pretty-printed, key-sorted copy of the complete JSON report.
- Added a collapsed, expandable, selectable raw JSON section to the inspector UI.
- The AVFoundation fallback explicitly has no raw MediaInfo JSON payload.
- Updated the README to document this capability.

These changes are committed but still require the next macOS Actions run to validate compilation and packaging.

## 2026-11-28 - Run #45 passed; media-analysis smoke test verified

GitHub Actions Run #45 (`46088185066`) completed successfully on the latest implementation commit at the time (`8c20389394d4bbebd43de27b2b0fc376156cecb2`).

Verified steps:

- Apple Silicon runner assertion.
- Homebrew tool/runtime installation and version pins.
- XcodeGen project generation.
- Release ARM64 SwiftUI app build, including the raw JSON UI/model changes.
- MediaInfo CLI and dylib staging plus relocated Mach-O checks.
- Synthetic WAV test using the bundled CLI with `DYLD_LIBRARY_PATH` unset.
- JSON assertions for General and Audio tracks, 48,000 Hz sampling rate, 2 channels, and 16-bit depth.
- App executable, Bundle ID, and ARM64 architecture checks.
- Third-party notice inclusion, ZIP creation, and artifact upload.

Artifact:
- Name: `neulbo-media-info-arm64`
- Artifact ID: `15240435530`
- Size: 3,396,850 bytes
- Expires: 2026-12-12
- SHA-256: `4738a413049b06937bab5264b84fe5660982dfe3dfda4e69f4ac240ce2e94d49`
This confirms the build, bundled runtime, raw-report implementation compilation, and synthetic audio metadata test on GitHub's Apple Silicon runner. It does **not** replace a GUI launch or real-world media test on a separate Mac without Homebrew.

### Remaining release gates

1. Install and launch the artifact on a Homebrew-free Mac.
2. Test representative MOV/MP4/ProRes/MXF/MTS/M2TS/WAV/MP3 files, including files with multiple audio/video tracks and timecode.
3. Verify file-open and drag/drop permission behavior with real user-selected files.
4. Configure Developer ID signing credentials, sign the app and bundled Mach-O files, enable hardened runtime, notarize, and package a DMG.
5. Publish a GitHub Release only after those checks pass.


## 2026-11-28 - Local Mac bundled MediaInfo process termination under investigation

### User-provided reproduction

The user tested the downloaded app:

`/Users/neulbo/Downloads/neulbo MEDIA INFO.app`

The app launches and its UI opens, but invoking the bundled executable at:

`Contents/Resources/mediainfo`

results in the shell reporting:

`zsh: killed`

The same termination was observed when invoking the bundled CLI with JSON output against a local MP4 file. The media file itself is not established as the cause.

In the user's local development environment, the Homebrew-installed CLI was previously confirmed to exist at:

`/opt/homebrew/bin/mediainfo`

and to report MediaInfo CLI / MediaInfoLib version `26.10`. This makes the bundled executable/runtime path the current investigation focus, rather than a general inability of the Mac to run MediaInfo.

### Current interpretation

- `zsh: killed` is consistent with the process being terminated by SIGKILL (signal 9).
- This message alone does **not** identify who or what initiated the termination.
- A macOS code-signature / AMFI execution-policy issue is one hypothesis, not a confirmed root cause.
- Other possible causes remain open until the executable metadata and macOS unified logs are inspected.
- The MP4 analysis result remains unverified because the CLI did not complete.

### Diagnostic commands requested

The user has been asked to run the following checks against the downloaded app bundle:

```bash
APP="/Users/neulbo/Downloads/neulbo MEDIA INFO.app"
CLI="$APP/Contents/Resources/mediainfo"

echo "===== ARCHITECTURE ====="
file "$CLI"

echo "===== CODE SIGNATURE ====="
codesign -dv --verbose=4 "$CLI" 2>&1

echo "===== SIGNATURE VERIFY ====="
codesign --verify --verbose=4 "$CLI" 2>&1

echo "===== QUARANTINE ====="
xattr -l "$CLI"

echo "===== BUNDLED LIBRARIES ====="
ls -l "$APP/Contents/Frameworks/"
```

And to inspect recent macOS diagnostics:

```bash
log show --last 10m --style compact \
  --predicate 'eventMessage CONTAINS[c] "mediainfo" OR eventMessage CONTAINS[c] "AMFI" OR eventMessage CONTAINS[c] "code signature"' \
  2>/dev/null | tail -60
```

### Next actions after diagnostic output arrives

1. Inspect the executable architecture, signature metadata, signature verification result, quarantine attributes, and bundled Frameworks contents.
2. Correlate those results with the macOS unified log to identify the actual termination reason.
3. Only after evidence is available, decide whether the packaging workflow, Mach-O dependency handling, signing, or another part of the runtime needs correction.
4. Add a CI regression check that tests the packaged executable under conditions representative of the downloaded app. CI success alone must not be treated as proof of successful execution on the user's Mac.
5. Rebuild and retest the downloaded app after the root cause is addressed.

### Current status

- [x] Confirm the app UI launches on the user's Mac.
- [x] Record that the bundled CLI is terminated with `zsh: killed`.
- [x] Record that the Homebrew CLI was previously confirmed working at `/opt/homebrew/bin/mediainfo`.
- [x] Request executable, signature, quarantine, library, and macOS log diagnostics.
- [ ] Receive and analyze the requested diagnostic output.
- [ ] Confirm the root cause; code-signature failure remains unproven.
- [ ] Implement the evidence-based fix and add regression coverage.
- [ ] Verify the rebuilt downloaded app on the user's Mac.

No source code, build script, workflow, or app binary was changed as part of this investigation entry. This commit records the reproduction and diagnostic plan only.


## 2026-11-28 - Bundled MediaInfo signature failure confirmed and packaging fix applied

### User-provided macOS diagnostic evidence

The downloaded app's bundled CLI was reported as:

- ARM64 Mach-O executable.
- Ad-hoc signed (Signature=adhoc, no TeamIdentifier).
- codesign --verify --verbose=4 failed with invalid signature (code or signature have been modified).
- No quarantine attribute was printed for the CLI by xattr -l.
- Both expected bundled dylibs were present in Contents/Frameworks.

The unified log explicitly reported:

- AMFI classified the CLI as ad-hoc signed.
- amfid rejected it as invalid (error -423).
- Kernel logged code signature validation failed.
- Kernel rejected an invalid executable page and generated a crash report.

### Root cause

The staging script copied already-signed Homebrew Mach-O files and then changed their load commands / dylib IDs with install_name_tool. Those post-signing Mach-O modifications invalidate the embedded code signatures. The script did not re-sign the modified CLI and dylibs afterward.

This matches the local signature-verification failure and AMFI launch rejection. The failure is in the packaging/signature sequence, not evidence of a malformed MP4 or a missing dylib.

### Fix applied to the repository

- Scripts/stage-mediainfo.sh now ad-hoc signs the two dylibs first and the CLI last, after all install_name_tool modifications are complete.
- Scripts/verify-bundled-mediainfo.sh now runs codesign --verify --strict on all three bundled Mach-O files before its CLI execution smoke test.
- The existing GitHub Actions workflow invokes these scripts, so its next run will exercise the new signature checks and launch test.

### Validation status and release distinction

- Repository script changes have been committed, but the next macOS GitHub Actions run must still validate the actual signing and launch behavior.
- The ad-hoc signatures are appropriate for this unsigned engineering artifact and are not Developer ID distribution signatures.
- Developer ID signing, hardened runtime, notarization, and final app-bundle signing remain separate release tasks. For a notarized release, nested code must be signed with the intended Developer ID identity before the outer app bundle is signed.

### Current status

- [x] Receive and analyze local architecture, signature, quarantine, dylib, and unified-log diagnostics.
- [x] Identify the post-install_name_tool re-signing omission.
- [x] Add post-rewrite ad-hoc signing for bundled CLI and dylibs.
- [x] Add strict signature verification to the bundle verification script.
- [ ] Confirm the next GitHub Actions run passes the new signature checks and CLI smoke test.
- [ ] Download that new artifact and verify it on the user's Mac.
- [ ] Complete Developer ID signing, hardened runtime, notarization, and DMG release validation.

This entry records the source-script fix. It does not claim that the new CI run or local Mac retest has passed.

## 2026-11-29 - Downloaded app bundle signature failure confirmed

The user tested `~/Downloads/neulbo MEDIA INFO 3.app` and supplied these results:

- ARM64 main executable; CodeDirectory flags `adhoc,linker-signed`.
- `Signature=adhoc`, no TeamIdentifier.
- `Info.plist=not bound`, `Sealed Resources=none`.
- Both `codesign --verify --deep --strict` and `spctl --assess --type execute` fail with `code has no resources but signature indicates they must be present`.
- Chrome quarantine attributes are present on the downloaded app and its contents.

Assessment: the completed outer .app bundle has not received a valid bundle-level code signature. The main executable's linker-generated ad-hoc signature is not a substitute for signing the completed app bundle and sealing its resources. Chrome quarantine is expected download provenance metadata, not proof of damage by itself.

The packaging sequence must finish all bundle modifications and nested-code signing first, then sign the outer .app last. Ad-hoc signing can be used for engineering verification but is not sufficient for a Gatekeeper-accepted GitHub Release. Public distribution requires Developer ID Application signing, hardened runtime, Apple notarization, and verification/stapling. Do not remove quarantine attributes as a workaround.

Next: inspect the XcodeGen project and Actions workflow, add outer-bundle signing and strict verification after MediaInfo staging, and determine whether Developer ID/notarization credentials are available. No source or workflow change is made in this entry.


## 2026-11-29 - Add completed app-bundle signing to CI

### Confirmed failure

The downloaded app's outer bundle reported an ad-hoc linker signature on its main executable, but the bundle itself had no valid resource seal:

- Info.plist=not bound
- Sealed Resources=none
- codesign --verify --deep --strict failed with: code has no resources but signature indicates they must be present.
- spctl --assess --type execute also rejected the unsigned engineering artifact.

The nested MediaInfo CLI and dylib signing fix does not sign the completed .app bundle. The workflow also copies ThirdPartyNotices.md into the app after runtime staging, so the outer bundle must be signed only after all bundle contents are final.

### Changes committed

- Added Scripts/sign-and-verify-app.sh.
- The script ad-hoc signs the completed app bundle (including nested code) and runs codesign --verify --deep --strict.
- Updated .github/workflows/macos-build.yml to run the script after copying third-party notices and before ZIP creation.

### Scope and limitations

- This ad-hoc signature is for engineering validation only. It does not satisfy Gatekeeper distribution requirements.
- Developer ID Application signing, hardened runtime configuration, notarization, and stapling remain release tasks requiring the appropriate Apple Developer credentials.
- Do not remove quarantine attributes as a workaround.
- The workflow change is committed but has not yet been validated by a new GitHub Actions run. A downloaded artifact must still be tested on the user's Mac.

### Next steps

- [ ] Confirm GitHub Actions passes the new outer-bundle signing and strict verification step.
- [ ] Download the new artifact and verify the app bundle with codesign --verify --deep --strict.
- [ ] Launch the app and test the bundled MediaInfo CLI on the user's Mac.
- [ ] Plan Developer ID signing and notarization separately for public distribution.

## 2026-11-29 - Local Xcode development environment prepared

### User-provided terminal verification

The user confirmed the following local Mac development environment:

- Xcode application exists at `/Applications/Xcode.app`.
- Installed Xcode version: `Xcode 27.2`, build `27B52`.
- The active developer directory was initially `/Library/Developer/CommandLineTools`.
- The user switched the active developer directory to `/Applications/Xcode.app/Contents/Developer` using `sudo xcode-select --switch`.
- After the switch, `xcode-select -p` returned `/Applications/Xcode.app/Contents/Developer`.
- `xcodebuild -version` successfully returned Xcode 27.2 / build 27B52.
- Homebrew version: `7.0.17`.
- XcodeGen was installed with `brew install xcodegen`; installed version: `2.49.0`.

### Assessment

The local machine now has the Xcode command-line build tools pointed at the installed Xcode application, and XcodeGen is available. No Xcode reinstall is needed based on the supplied output.

This confirms toolchain setup only. It does not yet confirm that the local repository clone exists, that its working tree is clean, that XcodeGen project generation succeeds, or that the app builds locally.

### Next steps

1. Locate the existing local clone of `neulbo-media-info`.
2. Inspect its Git branch, latest commit, and working-tree status before changing any files.
3. Compare the local checkout with the GitHub `main` branch and preserve any uncommitted local work.
4. Run `xcodegen generate` only after confirming the correct project directory and reviewing the existing project files.
5. Build the existing `NeulboMediaInfo` scheme for Apple Silicon and record the actual result.
6. Continue investigating the downloaded app's bundled MediaInfo execution and app-bundle signature behavior; do not treat local toolchain readiness as proof that those issues are fixed.

### Current status

- [x] Confirm Xcode 27.2 is installed.
- [x] Set the active developer directory to the installed Xcode application.
- [x] Confirm `xcodebuild -version` works.
- [x] Install and verify XcodeGen 2.49.0.
- [ ] Locate and inspect the local repository clone.
- [ ] Check local Git status and synchronize safely with GitHub.
- [ ] Generate the Xcode project and complete a local ARM64 build.
- [ ] Verify the rebuilt app and bundled MediaInfo CLI on the user's Mac.

No repository source code, XcodeGen configuration, build workflow, or app binary was changed as part of this environment-setup entry.


## 2026-11-29 - Local app comparison and decision to continue in Xcode

### User clarification and development decision

The user clarified that `neulbo MEDIA INFO 3.app` is the newest of the three downloaded app bundles, but it does not run. The decision is to stop treating the downloaded `.app` as the working development base and continue development through the repository's Xcode-based native macOS project.

Important distinction:

- `3.app` is the newest local packaged artifact by its displayed modification time.
- It is **not** a confirmed working build and must not be treated as the development baseline.
- The repository is the source-of-truth for application development. Its current project setup is SwiftUI/macOS with XcodeGen configuration in `project.yml`; XcodeGen generates the `.xcodeproj` used by Xcode.
- Do not overwrite or delete any of the three downloaded app bundles during investigation.

### Local terminal checks completed in this conversation

The user first reported that a prior `find` command appeared to do nothing. A basic terminal test then succeeded:

```text
echo "TERMINAL_OK"
TERMINAL_OK
```

The following commands were subsequently run successfully:

- `pwd` -> `/Users/neulbo`
- `ls -ld ~/Downloads` -> Downloads directory metadata returned successfully.
- `find ~/Downloads -maxdepth 1 -name "*.app" -print` -> found all three app bundles.

This establishes that the shell and these basic filesystem commands are responsive. It does not establish that every terminal command or macOS privacy permission is working.

### Downloaded app bundle comparison

The user ran a read-only inspection of each app bundle's main executable and bundled MediaInfo CLI.

| App bundle | Displayed modification time | Main app executable size | Bundled MediaInfo CLI size |
|---|---:|---:|---:|
| `neulbo MEDIA INFO.app` | 2026-11-28 09:30 | 555,520 bytes | 106,752 bytes |
| `neulbo MEDIA INFO 2.app` | 2026-11-28 09:30-09:31 | 555,520 bytes | 106,752 bytes |
| `neulbo MEDIA INFO 3.app` | 2026-11-28 23:58 | 555,520 bytes | 124,752 bytes |

All three app bundles contain a main executable named `neulbo MEDIA INFO` at `Contents/MacOS/` and a CLI at `Contents/Resources/mediainfo`. The latest bundle's CLI has a different file size. File size alone does not prove correctness or explain the launch failure.

### Current diagnostic interpretation

- The terminal itself is responsive for the commands tested.
- The three app bundles are present in Downloads.
- The latest `3.app` still fails to run, per the user's clarification.
- Previous work-log evidence already identified invalid outer app-bundle signing on the downloaded artifact. The current conversation did not run a new signature check, so no new signature result is claimed.
- The follow-up `xattr -l` and `file` comparison command was proposed but its output has **not** been received. Quarantine attributes and architecture differences between these three local bundles remain unverified in this conversation.

### Repository/project facts re-confirmed

The current repository README and `project.yml` describe:

- Native SwiftUI macOS application target: `NeulboMediaInfo`.
- Product name: `neulbo MEDIA INFO`.
- Bundle identifier: `com.neulbo.media-info`.
- Minimum deployment target: macOS 14.0.
- Swift language version setting: 5.10.
- Source directory: `Sources/NeulboMediaInfo`.
- XcodeGen project specification: root `project.yml`.
- XcodeGen generates the Xcode project; the app should then be opened/built in Xcode or with `xcodebuild`.

The local machine's Xcode 27.2 and XcodeGen 2.49.0 setup was recorded in the preceding entry. The local repository clone path, local Git working-tree status, project generation result, and local Xcode build result are still unknown.

### Next session: resume from the repository, not from the downloaded app

1. Locate the existing local clone of `neulbo-media-info`; do not create a second clone until the existing location is checked.
2. Inspect `git status --short --branch`, current branch, and latest commit before pulling or modifying anything. Preserve uncommitted work.
3. Compare the local checkout with GitHub `main` and review any divergence before syncing.
4. Inspect `project.yml`, `Sources/NeulboMediaInfo`, and `Scripts/` as the source of truth.
5. Generate the Xcode project with the installed XcodeGen only after confirming the repository directory and clean/preserved working state.
6. Build the `NeulboMediaInfo` scheme in Xcode and capture the actual build result.
7. Separately diagnose the downloaded artifact's signature/runtime issue; do not assume a successful CI build means the downloaded GUI app launches on this Mac.
8. Keep the user informed and append verified milestones to this work log as the work proceeds.

### Status at end of this conversation

- [x] Confirm terminal responsiveness with `echo`, `pwd`, `ls`, and `find`.
- [x] Locate three downloaded app bundles.
- [x] Confirm `3.app` is the newest local artifact by displayed modification time.
- [x] Record the user's clarification that `3.app` does not run and is not the working development baseline.
- [x] Re-confirm repository XcodeGen/SwiftUI project configuration and target metadata.
- [ ] Inspect local repository clone and Git working-tree state.
- [ ] Generate/open the Xcode project locally.
- [ ] Complete a local Xcode ARM64 build.
- [ ] Verify GUI launch and MediaInfo CLI behavior on the user's Mac.
- [ ] Resolve signing/runtime issue and re-test a newly built artifact.

No source code, project configuration, app bundle, or local macOS security setting was modified during this conversation. This work-log entry records investigation results and the agreed next-session plan only.

## 2026-11-29 - Local repository clone verified

### User-provided terminal results

The user cloned the GitHub repository to:

`/Users/neulbo/Developer/neulbo-media-info`

The subsequent read-only Git inspection returned:

- Working branch: `main`.
- Tracking status: local `main` is up to date with `origin/main`.
- Working tree: clean; no pending changes to commit.
- Latest commit: `e58f13e` (`docs: record Xcode transition and local app investigation`).
- Remote fetch/push URL: `https://github.com/neulbo00/neulbo-media-info.git`.

### Repository structure confirmed

The GitHub repository root contains:

- `Sources/` - application source.
- `Scripts/` - build and packaging scripts.
- `.github/workflows/` - GitHub Actions workflows.
- `docs/WORK_LOG.md` - ongoing project work log.
- `project.yml` - XcodeGen project specification.
- `README.md` and `THIRD_PARTY_NOTICES.md`.

The existing work log is therefore the canonical place to append subsequent verified development milestones. Continue updating it as work proceeds; do not create a parallel log unless the existing structure becomes unsuitable.

### Assessment and next actions

- [x] Clone the intended repository into `~/Developer/neulbo-media-info`.
- [x] Verify the current branch is `main`.
- [x] Verify local `main` matches `origin/main`.
- [x] Verify the working tree is clean.
- [x] Confirm the existing canonical work log at `docs/WORK_LOG.md`.
- [ ] Inspect the source, scripts, XcodeGen configuration, and workflow before choosing the next implementation step.
- [ ] Generate the Xcode project and run a local build only after reviewing the repository and confirming the local toolchain state.

No application source, project configuration, build script, or workflow was changed in this step. This entry records repository setup and verification only.


## 2026-11-29 - Local project, packaging scripts, and Swift source review

### User-provided local repository inspection

The user supplied read-only terminal output from the local clone at `/Users/neulbo/Developer/neulbo-media-info`.

- `git status --short` returned no entries, confirming the working tree was clean at the time of inspection.
- `project.yml` defines the `NeulboMediaInfo` macOS application target, bundle identifier `com.neulbo.media-info`, product/display name `neulbo MEDIA INFO`, minimum macOS 14.0, Swift 5.10, and Hardened Runtime build setting.
- The XcodeGen target lists `Sources/NeulboMediaInfo` as its source directory. It does not declare a MediaInfo resource or a build phase to stage MediaInfo runtime files.

### Repository file inventory

Six Swift source files were confirmed:

- `AVFoundationInspector.swift`
- `ContentView.swift`
- `MediaInfoCLIInspector.swift`
- `MediaInspecting.swift`
- `MediaModels.swift`
- `NeulboMediaInfoApp.swift`

Four shell scripts were confirmed:

- `Scripts/stage-mediainfo.sh`
- `Scripts/verify-bundled-mediainfo.sh`
- `Scripts/test-bundled-mediainfo.sh`
- `Scripts/sign-and-verify-app.sh`

The workflow file is `.github/workflows/macos-build.yml`.

### Static review findings

1. **Runtime lookup:** `MediaInfoCLIInspector` checks `Bundle.main.resourceURL/mediainfo` first, then local executable paths including Homebrew. This preserves the intended packaged path while allowing development on a machine with Homebrew.
2. **Analysis engine selection:** `PreferredMediaInspector` falls back to AVFoundation only for `InspectorError.engineUnavailable`. Launch failures, non-zero CLI exits, and invalid JSON are surfaced as errors rather than silently switching engines. This is current behavior, not yet classified as a defect; the desired fallback policy remains a product decision.
3. **Fallback scope:** `AVFoundationInspector` accepts MOV, MP4, M4V, WAV, and MP3, and explicitly marks its report incomplete. It warns that MXF/MTS/M2TS and several detailed broadcast/video metadata fields require MediaInfoLib.
4. **UI behavior:** `ContentView` provides file import, multi-file selection, drag-and-drop, an analysis progress indicator, stream/field display, warnings, and expandable raw MediaInfo JSON. The UI displays the selected engine name and warnings.
5. **Bundling sequence:** `stage-mediainfo.sh` checks ARM64 and exact formula versions, copies the CLI and two dylibs, rewrites load commands/install IDs, signs the modified nested Mach-O files, and invokes the verifier. The verifier checks signatures, architecture, relocated dependencies, install IDs, and CLI version. A synthetic WAV smoke test validates JSON parsing and basic audio metadata.
6. **Outer app signing:** `sign-and-verify-app.sh` ad-hoc signs the completed app bundle and performs strict deep verification. The workflow runs it after copying third-party notices and before creating the ZIP artifact.
7. **CI reproducibility risk:** the staging script requires exact versions (`media-info 26.10`, `libmediainfo 26.10`, `libzen 0.4.41_1`), while the workflow installs unpinned Homebrew formulae. A future formula update could make CI fail at the version assertion. This is a maintenance risk to address with an explicit dependency pinning strategy; no change has been made yet.
8. **Local-vs-CI distinction:** the workflow stages MediaInfo after the Xcode build. Since `project.yml` has no corresponding resource-copy phase, a plain local Xcode build does not by itself prove that the app contains a standalone MediaInfo runtime. On this development Mac the adapter may instead find the Homebrew CLI. A separate local staging/test step or an Xcode build phase will be needed to validate the packaged runtime locally.

### Validation boundaries

This was a source/configuration review only.

- No source code, project configuration, scripts, workflow, generated Xcode project, or app bundle was modified.
- No `xcodegen generate`, local `xcodebuild`, GUI launch, or new GitHub Actions run was performed in this review.
- The supplied clean Git status was observed before any proposed implementation changes.
- The script logic was read, but its current behavior has not been re-executed locally in this step.
- Ad-hoc signing remains engineering validation only; Developer ID signing, notarization, stapling, and DMG release validation remain outstanding.

### Next steps

1. Inspect the README and third-party notices against the current implementation.
2. Decide the intended fallback policy for MediaInfo launch/analysis errors.
3. Choose a reproducible Homebrew dependency pinning approach for CI.
4. Decide how local Xcode builds should stage MediaInfo, without weakening the clean standalone packaging checks.
5. Generate the Xcode project and perform a local ARM64 build only after checking Git status again.
6. Record actual build, GUI, media-file, and bundled-runtime test results separately.


## 2026-11-29 - GitHub remote audit and workflow verification

### Remote repository state checked directly

- GitHub repository access is connected with read/write permission.
- Default branch: `main`.
- Remote `main` HEAD at the time of this check: `e7b0348dfaf7921e447d6937469c21936521018f` (`docs: record source and packaging review`).
- The latest remote commit is authored and committed as `neulbo00 <tokyocamera.an@gmail.com>`.
- The local amended commit reported in the terminal, `85786ca` (`docs: clarify CI ad-hoc signing status`), was not found in the remote commit history. Its full SHA and exact changed-file contents have not yet been independently confirmed, so no remote branch ref was moved and no replacement commit was fabricated.

### GitHub Actions verification

- Latest workflow run observed: macOS Build, run #58.
- Trigger: push to `main`.
- Commit: `e7b0348`.
- Result: `completed / success`.
- This confirms the current remote `main` passed the repository's ARM64 build, MediaInfo staging/verification, synthetic WAV smoke test, and ad-hoc app-bundle signature verification workflow as configured at that commit.
- It does not confirm a successful GUI launch or media-file test on the user's Mac, and the artifact remains an unsigned-for-distribution engineering build using ad-hoc signing.

### Current decision and next actions

1. Preserve the remote `main` history; do not force-update it based only on the abbreviated local SHA.
2. On the Mac, inspect `git status --short --branch`, `git rev-parse HEAD`, and `git show --stat --oneline --decorate HEAD` so the exact local commit and any working-tree changes can be reconciled safely.
3. If the local HEAD is exactly the reported amended commit and its parent is the current remote HEAD, push it normally after confirming the diff. If the parent or branch differs, compare histories before choosing a safe integration method.
4. Continue with the local Xcode project generation/build and then test the app's GUI and bundled MediaInfo runtime separately from the CI result.
5. Keep app-bundle ad-hoc signing clearly separate from Developer ID signing, notarization, stapling, and DMG release readiness.

### Status

- [x] Confirm GitHub repository connection and write permission.
- [x] Confirm current remote `main` commit.
- [x] Verify latest GitHub Actions run #58 succeeded.
- [x] Record that the locally amended commit is not yet present in remote history.
- [ ] Reconcile the exact local HEAD and diff with remote `main`.
- [ ] Complete local Xcode generation/build and GUI/runtime tests.
- [ ] Address remaining public-distribution signing and notarization requirements.

This entry records remote GitHub evidence only. No application source, build script, project configuration, or local Mac file was changed in this step.

## 2026-11-29 - Product direction consolidated: Finder-first media information

### Purpose of this entry

This entry consolidates the product goal and the verified project state so that future sessions use one consistent source of truth. It supersedes any earlier assumption that the primary product experience is to launch the main app and then import files. Historical investigation notes remain valid as records of what was known at the time; this section defines the current product direction.

### Product goal (current source of truth)

Build **neulbo MEDIA INFO for macOS** so that a user can inspect media files directly from Finder, in the manner of the familiar MediaInfo desktop workflow.

The intended user experience is:

1. The user selects one or more media files in Finder.
2. The user opens the Finder contextual menu.
3. A neulbo MEDIA INFO action is available from that context-menu flow.
4. Choosing the action opens a focused media-information window for the selected file(s).
5. The user does not have to launch the main application first, open an import dialog, or manually drag files into an already-running app.

The application may launch a helper, extension, or background process internally when macOS invokes the action. “The app does not need to be launched first” describes the user experience; it does not mean no application code runs.

A direct, first-level Finder contextual-menu item is the desired interaction. A Quick Action shown under Finder's Quick Actions submenu may be a viable first implementation, but it is not automatically equivalent to a direct contextual-menu item. The exact macOS integration mechanism is **not yet decided or implemented**. Before choosing it, compare the supported Finder integration approaches and their limitations (including any folder/extension scope restrictions). Do not promise a system-wide direct menu item until a working prototype proves it.

### Product requirements

- **Primary entry point:** Finder contextual menu, not the app's file-import screen.
- **Launch behavior:** no manual app launch required before invoking the Finder action.
- **Result:** a dedicated information window appears for the selected media.
- **Selection:** support one file first; design for multiple selected files.
- **Analysis engine:** official MediaInfo CLI / MediaInfoLib JSON output, using a bundled runtime in the distributed app. End users must not need Homebrew or a separate MediaInfo installation.
- **Metadata presentation:** clear General, Video, Audio, and Other stream sections, with access to the raw MediaInfo report. Do not invent metadata that the source file or engine does not provide.
- **Fallback:** AVFoundation may provide limited information when appropriate, but incomplete analysis must be identified clearly. It must not be presented as equivalent to a complete MediaInfo report.
- **Initial platform scope:** macOS 14+, Apple Silicon arm64. Intel/Universal support is not part of the initial commitment.
- **Distribution direction:** GitHub Releases with a DMG remains the previously agreed target. Public distribution requires Developer ID signing, hardened runtime as appropriate, notarization, and stapling. An ad-hoc signature is engineering validation only.
- **Offline behavior:** local file inspection should not require an online service.

### Existing implementation that can be reused

The repository already contains a native SwiftUI macOS application foundation and a metadata-analysis layer:

- Six Swift source files under `Sources/NeulboMediaInfo`.
- A `MediaInspecting` abstraction.
- A MediaInfo CLI adapter that prefers `Contents/Resources/mediainfo`, with local Homebrew paths intended for development.
- An AVFoundation fallback for a limited set of formats.
- A current SwiftUI screen supporting file import, multiple files, drag-and-drop, progress, stream/field display, warnings, and expandable raw JSON.
- Packaging scripts under `Scripts/` to stage and verify the ARM64 MediaInfo CLI and its required dylibs.
- A GitHub Actions workflow that builds the ARM64 app, stages the MediaInfo runtime, runs a synthetic WAV smoke test, verifies the app bundle, and uploads an engineering ZIP artifact.

These components are reusable foundations, not proof that the Finder-first product is complete. The current app UI is centered on opening/importing files inside the app. Finder integration and the dedicated Finder-invoked information-window flow have not been implemented or verified.

### Metadata and format scope

The target formats remain MOV, MP4, MXF, MTS, M2TS, WAV, MP3, Apple ProRes, Avid DNxHD, and DNxHR. This is a product target list, not a claim that every format and every field is already implemented or tested.

The intended report includes:
- General: container, file size, duration, stream counts.
- Video: codec/profile, dimensions, frame rate, field order, pixel aspect ratio, color primaries/transfer/matrix, bit depth, chroma subsampling, frame count, and time base.
- Audio: codec, sample rate, channel layout, bit depth, bitrate, and duration.
- Other: timecode, captions, data, and menu tracks where present.
- Raw metadata: the complete MediaInfo engine report where available.

Project-only settings (such as an NLE project's working audio format or input LUT) must remain separate and must only be shown when an actual project file or application integration supplies them.

### Verified status as of this entry

**Repository and source**
- Canonical repository: https://github.com/neulbo00/neulbo-media-info
- Local clone path reported by the user: `~/Developer/neulbo-media-info`.
- Canonical ongoing log: `docs/WORK_LOG.md`.
- The source/configuration review found the SwiftUI shell, MediaInfo adapter, AVFoundation fallback, and packaging scripts described above.
- The current project configuration does not yet implement the Finder action or its launch-to-information-window lifecycle.

**Build and CI**
- GitHub Actions macOS Build run #59 was reported as completed/successful.
- The run validates the ARM64 build, bundled MediaInfo staging/verification, synthetic WAV smoke test, app-bundle verification, and artifact upload as configured.
- This CI result does not prove that the GUI launches successfully on the user's Mac, that Finder integration works, or that representative real-world video files produce correct complete reports.
- The generated ZIP is an engineering-validation artifact, not a public release. Its ad-hoc signing is not Developer ID signing or notarization.
- The user showed macOS Gatekeeper's “cannot verify this app is free of malware” warning for the downloaded “neulbo MEDIA INFO 4”. The exact local signing/quarantine diagnosis has not yet been established. Do not advise bypassing the warning as a substitute for fixing release signing.

**Local development and Git**
- Xcode 27.2 was reported as installed, but an earlier `xcodebuild -version` invocation failed because the active developer directory pointed to Command Line Tools rather than the full Xcode developer directory.
- XcodeGen availability and the current local toolchain selection must be checked before relying on a local build.
- The last reported local/remote Git state had diverged by one commit in each direction (local commit `85786ca`, remote commit `b9039c1`, with a common parent reported as `e7b0348`). This state must be rechecked on the Mac before pulling, pushing, merging, or rebasing. Do not force-push and do not overwrite either side's work.

### Decisions and non-decisions

**Decided**
- Finder-first interaction is the primary product goal.
- Users should not have to launch the main app before requesting media information.
- Keep and reuse the existing MediaInfo engine, model, and useful UI work where suitable.
- Maintain the existing ARM64/macOS 14+ initial platform target and GitHub Releases/DMG distribution direction.
- Keep recording verified progress in this work log.

**Not decided yet**
- Whether the correct Finder integration is a Quick Action, Finder Sync extension, another supported Services/extension route, or a combination.
- Whether macOS can provide the exact desired first-level context-menu placement for arbitrary files under the required distribution constraints.
- The final information-window presentation and behavior for multiple selected files.
- Whether the current main app remains the host for the information window or a helper/extension target is required.
- Public signing/notarization implementation and release readiness.

### Ordered next steps

1. **Freeze this product brief as the shared baseline.** Do not switch back to an app-first/import-first product description unless the user explicitly changes the requirement.
2. **Investigate Finder integration before further UI polishing.** Compare Apple's supported extension/service mechanisms, their menu placement, selection handling, lifecycle, sandbox/security implications, and distribution limitations. Cite current Apple documentation in the implementation decision.
3. **Build a minimal Finder integration prototype.** It should receive a selected media URL from Finder and open a simple information window without the user manually launching the app. Verify the actual menu placement and invocation on the user's Mac.
4. **Connect the prototype to the existing MediaInfo analysis layer.** Start with one representative MP4 or MOV, then verify a second format. Test multiple selection after the single-file flow works.
5. **Improve the information window and metadata coverage** based on actual files and the user's workflow, preserving explicit incomplete-analysis warnings.
6. **Resolve local Git divergence safely** after checking the current local working tree and exact commit graph. No force push.
7. **Fix public distribution signing and notarization** only after the Finder invocation and bundled runtime work reliably. Then package a DMG and validate on the target macOS environment.

### Session discipline

- Treat this section as the current product baseline across new conversation windows.
- At the start of a new work session, check this entry and the current repository state before proposing implementation steps.
- Separate **implemented**, **CI-verified**, **locally verified**, and **planned** features. Never use “complete” when only static review or CI build has passed.
- Do not ask the user to repeat requirements already written here.
- Do not make speculative architecture changes or start a fresh Xcode project without first explaining why the existing code cannot be reused.
- Record meaningful decisions, commands/results supplied by the user, test evidence, blockers, and the next single step in this same work log.
- Do not claim a work-log update or GitHub commit succeeded unless GitHub confirms the resulting commit SHA.

### Status checklist

- [x] Consolidate the Finder-first product goal and user workflow.
- [x] Record the current reusable app, analysis-engine, and packaging foundation.
- [x] Separate CI validation from local GUI, real-media, Finder, and public-release validation.
- [x] Record unresolved Finder integration choices instead of prematurely declaring Quick Action or Finder Sync as the final design.
- [ ] Verify the supported Finder integration mechanism and menu placement on macOS.
- [ ] Prototype Finder invocation and a dedicated information window.
- [ ] Connect Finder invocation to the existing MediaInfo analysis layer.
- [ ] Test real media files and multiple selection.
- [ ] Reconcile local and remote Git history safely.
- [ ] Complete Developer ID signing, notarization, stapling, and DMG release validation.

This entry records the consolidated product direction and known evidence. It does not claim that Finder integration, the Finder-invoked information window, local real-media validation, or public release signing has been implemented.

## 2026-11-29 - Full work-log audit and Finder architecture revalidation

### Audit scope

A full review was performed against the complete current `docs/WORK_LOG.md` history (all entries from 2026-11-28 through the Finder-first consolidation on 2026-11-29), plus the current `main` versions of:

- `README.md`
- `project.yml`
- `.github/workflows/macos-build.yml`
- All six files under `Sources/NeulboMediaInfo/`
- `Scripts/stage-mediainfo.sh`
- `Scripts/verify-bundled-mediainfo.sh`
- `Scripts/test-bundled-mediainfo.sh`
- `Scripts/sign-and-verify-app.sh`
- `THIRD_PARTY_NOTICES.md`

Current remote main at the time of this audit: `60de6fe834d8d7b3833f45a80cdde181fc7e419a`.

This is a documentation/source review and architecture revalidation. No app source, project configuration, script, or workflow was changed by this audit.

### Historical work-log audit summary

The chronological entries describe these phases:

1. **MediaInfo runtime investigation:** confirmed the ARM64 Homebrew CLI and its two non-system dylib dependencies (`libmediainfo` and `libzen`); inspected their Mach-O load commands and install IDs.
2. **Standalone packaging:** added scripts to stage the CLI and dylibs into the app, relocate load commands, verify architecture/dependencies/signatures, and run the CLI without `DYLD_LIBRARY_PATH`.
3. **CI automation:** moved to an Apple Silicon `macos-15` runner; added Release ARM64 builds, runtime staging, synthetic WAV metadata assertions, bundle verification, ad-hoc signing, and ZIP artifact upload.
4. **Local launch/signature investigations:** recorded the original bundled CLI invalid-signature/AMFI failure and the subsequent re-sign-after-`install_name_tool` fix; separately recorded the invalid outer app-bundle seal and the later outer-bundle ad-hoc signing step.
5. **Development environment and repository:** recorded Xcode 27.2, active developer directory correction, XcodeGen 2.49.0, local clone creation, source review, and the unresolved local/remote Git divergence.
6. **Product direction correction:** changed the product goal from an app-first file importer to a Finder-first media-information workflow.

Earlier entries are retained as historical snapshots. Their old pending checkboxes and statements such as “not yet bundled” or “workflow only builds” describe earlier commits and must not be read as the current state. Later entries supersede those earlier snapshots where explicitly stated.

### Current repository and implementation facts rechecked

- The app is currently a single SwiftUI application target named `NeulboMediaInfo`.
- `project.yml` has no Finder Sync extension target, no XPC/helper target, and no extension embedding configuration.
- `NeulboMediaInfoApp.swift` creates a normal `WindowGroup` containing `ContentView`.
- `ContentView.swift` is app-first: it starts with an empty library and offers an import dialog and drag-and-drop. It inspects one selected URL at a time; multiple imported files are listed, but the detail area displays only the selected file.
- There is no current Finder menu callback, Finder selection handoff, custom URL/document-open route, or dedicated Finder-invoked detail-window lifecycle.
- `MediaInfoCLIInspector` and `MediaInspection` are useful reusable foundations. The CLI adapter searches `Bundle.main.resourceURL/mediainfo` and then local Homebrew paths.
- The existing staging script places the CLI in the containing app's `Contents/Resources` and dylibs in its `Contents/Frameworks`. If the same adapter is executed inside a Finder Sync extension, `Bundle.main` refers to the extension process/bundle, not automatically to the containing app's resource directory. Runtime location and ownership must therefore be redesigned or explicitly resolved for the extension/helper process.
- The current CI synthetic test verifies a generated WAV report. It does not test the SwiftUI app launch, a real video corpus, Finder extension registration, Finder menu placement, extension activation, selected-file permissions, or the Finder-to-window handoff.
- The CI workflow installs current Homebrew formulae, while the staging script rejects versions other than its exact pins. This is a known reproducibility/maintenance risk.
- The outer app is ad-hoc signed in CI and passes the workflow's code-signature verification. This is not Developer ID signing or notarization. README wording that calls the CI ZIP simply “unsigned” is imprecise; the accurate distinction is “ad-hoc signed, not Developer ID-signed or notarized.”
- The latest remote Actions run observed is run #60 on commit `60de6fe`, completed successfully. It executes the current CI workflow, but it does not add Finder functionality or prove local GUI/Finder behavior.
- The last reported local branch state included a local-only commit `85786ca` while remote main was `b9039c1`. The local Mac's current HEAD/status has not been rechecked after remote main advanced to `60de6fe`. Preserve both histories and inspect the local graph before synchronizing; no force push.

### Finder integration revalidation against Apple documentation

The earlier work-log entry correctly left the Finder mechanism undecided, but the options can now be ranked more precisely.

**1. Finder Sync is the relevant mechanism for a direct Finder contextual-menu item.**

Apple documents `FIFinderSyncProtocol.menu(for:)` as the API for returning custom Finder menus. The extension can inspect selected items through `FIFinderSyncController.selectedItemURLs()`. It manages configured directories through `FIFinderSyncController.directoryURLs`, and the extension receives directory-observation callbacks for those folders and their descendants.

Apple's documentation also states that Finder Sync is designed primarily for file-synchronization products and is not intended as a general-purpose way to modify Finder. This is a real product-fit caveat, not a reason to assume the API cannot work. A minimal prototype is required.

**2. Finder Sync is scoped to monitored folders, not automatically every file on every volume.**

The containing app must provide a first-run setup experience to let the user choose folders to monitor and enable the Finder extension. Files inside those monitored folders and descendants can receive the contextual menu. A claim that the menu appears for every arbitrary file everywhere would be inaccurate until separately proven.

The reference macOS MediaInfo project by sbarex uses this same Finder Sync model: users launch its containing app to configure monitored folders and enable its Finder Sync extension; the contextual menu then appears for supported files inside those folders. Its README also describes a separate helper/XPC process for analysis and notes limitations for CloudStorage locations. This is strong evidence that Finder Sync is the closest existing implementation pattern for the requested MediaInfo-like workflow, but it is not proof that every implementation detail can be copied unchanged.

**3. Quick Actions and Services are fallbacks, not equivalents to the desired direct menu.**

Apple documents Quick Actions under Finder's “Quick Actions” submenu and Services under “Services”. They can provide a supported file action and may be useful as a broad-coverage fallback, but they do not meet a strict requirement for a first-level custom contextual-menu item.

**4. The user's requested information window differs from the reference MediaInfo menu behavior.**

The sbarex MediaInfo Finder extension describes rendering file metadata as items inside the Finder contextual menu. The user has separately specified a menu command that opens a dedicated information window. These are related but distinct UX requirements.

For neulbo MEDIA INFO, retain the user's stated preference: a Finder command such as “미디어 정보 보기” should open a dedicated information window. Do not silently replace that with a menu full of metadata rows. However, the exact handoff from a Finder Sync extension to the containing app/window must be proven in a prototype; do not assume every app-extension URL-opening API is supported by Finder Sync.

### Design verdict

**The Finder-first direction is correct, but the implementation plan needs a concrete correction before coding.**

- Keep the Finder Sync extension as the primary candidate for a direct contextual-menu command.
- Add a first-run setup/settings flow in the containing app for choosing monitored folders and enabling the extension. The app need not be manually launched for every file inspection after setup.
- Keep the Finder extension lightweight. Its menu callback should return promptly. Do not run a potentially slow full `MediaInfo --Full` scan synchronously while Finder is constructing the contextual menu.
- Prefer a single “미디어 정보 보기” menu command. When selected, hand off the selected file URL(s) to the main app or a suitable helper, open the requested information window, and run the MediaInfo scan asynchronously. The extension-to-app/helper handoff is a prototype gate, not an assumed capability.
- Reuse the existing MediaInfo parser/model and suitable SwiftUI detail UI, but refactor the analysis engine/runtime path so it works correctly outside the current main-app process.
- Do not add an always-running login item, XPC broker, or multiple helper processes pre-emptively. First prototype the smallest supported Finder Sync action-to-window path. Add a helper only if sandbox, mounted-volume, latency, or process-lifecycle tests demonstrate the need.
- Test folder scope and access on the user's actual media locations: a normal local folder, an external disk/volume, and a network-mounted volume if used. Treat CloudStorage/File Provider locations as a separate compatibility test.
- Keep the existing arm64/macOS 14+ and GitHub Releases/DMG distribution decisions. Finder extension embedding, nested signing, registration, permissions, and notarization become additional release requirements.

### Important UX clarification retained for implementation

The product requirement is not “never launch any app process.” macOS must run the Finder extension and may launch the containing app/helper when the command is selected. The requirement is that the user must not have to open the main app manually before each inspection.

The first installation/setup may require opening the containing app once to select monitored folders and enable/approve the extension. After setup, the intended per-file flow is Finder right-click → “미디어 정보 보기” → information window.

### Corrected implementation sequence

1. **Finder Sync proof of concept:** add a minimal Finder Sync extension target; configure one test folder; return one menu item for selected files; verify actual menu placement and selection URLs on the user's Mac.
2. **Cold-launch handoff proof:** with the main app not running, click the menu item and verify that the selected file reaches the containing app and a dedicated information window appears. Repeat while the app is already running. If the chosen handoff is unsupported, stop and evaluate the supported alternative before building the rest.
3. **Connect existing analysis engine:** reuse MediaInfo parsing/models, fix runtime discovery for the extension/helper bundle layout, and run analysis asynchronously after the window opens.
4. **Permission and volume tests:** local folder, external disk, multiple selection, then network and CloudStorage compatibility where relevant.
5. **Metadata/UI validation:** test real MP4/MOV first, then ProRes/MXF/MTS/M2TS and audio samples. Verify both structured fields and raw JSON.
6. **Packaging and release:** embed the extension correctly, sign nested code in the correct order, sign the containing app last, enable Developer ID/hardened runtime as required, notarize/staple, and distribute a DMG.
7. **Git reconciliation:** check the actual local Mac branch/status and compare it with current remote main before pulling, merging, rebasing, or pushing.

### Source references checked for this audit

- Apple Finder Sync overview: https://developer.apple.com/documentation/FinderSync
- Apple Finder Sync menu callback: https://developer.apple.com/documentation/findersync/fifindersyncprotocol/menu(for:)
- Apple Finder Sync selected items and monitored directories: https://developer.apple.com/documentation/findersync/fifindersynccontroller
- Apple Finder Sync monitored directories: https://developer.apple.com/documentation/findersync/fifindersynccontroller/directoryurls
- Apple AppKit App Extensions / Quick Actions: https://developer.apple.com/documentation/appkit/app-extensions
- Apple Services Info.plist key: https://developer.apple.com/documentation/bundleresources/information-property-list/nsservices
- Reference macOS MediaInfo Finder Sync implementation: https://github.com/sbarex/MediaInfo

### Audit status

- [x] Review the complete historical work log and identify superseded snapshots.
- [x] Re-check the current README, XcodeGen project, workflow, Swift sources, packaging scripts, test script, and third-party notices.
- [x] Confirm that Finder Sync is the closest candidate for a direct Finder contextual-menu item.
- [x] Confirm the monitored-folder scope and first-run setup requirement.
- [x] Distinguish the requested dedicated information window from the reference app's metadata-in-menu presentation.
- [x] Record the Finder-to-app handoff and extension runtime path as prototype gates.
- [ ] Implement and test the Finder Sync proof of concept.
- [ ] Verify cold-launch handoff and dedicated information window.
- [ ] Verify file permissions and external/network volume behavior.
- [ ] Integrate and test the existing MediaInfo engine through the Finder flow.
- [ ] Reconcile local Git history with remote main.
- [ ] Complete Developer ID signing, notarization, stapling, and DMG validation.

This audit updates the product/architecture assessment only. It does not claim that a Finder extension, first-run folder setup, app handoff, dedicated Finder-invoked information window, or any new local Mac test has been implemented.

## 2026-11-29 - Mid-project review: official macOS MediaInfo, paid features, and integration correction

### Why this review was performed

The user clarified that the project was started on the understanding that the macOS MediaInfo experience and its paid features would be studied and implemented. The user also requires a durable record of every verification, including negative results, and explicit statements when something cannot be achieved.

This entry is a corrective review. It takes precedence over the earlier 2026-11-29 entry that selected Finder Sync as the primary integration candidate. That earlier recommendation was premature and is superseded below.

### Official macOS MediaInfo rechecked

Sources checked on 2026-11-29:

- Mac App Store macOS listing: https://apps.apple.com/jp/app/mediainfo/id510620098?mt=12
- Official MediaArea macOS download page: https://mediaarea.net/en/MediaInfo/Download/Mac_OS
- Official MediaInfo source repository: https://github.com/MediaArea/MediaInfo
- Current Cocoa app Info.plist, fetched from: https://raw.githubusercontent.com/MediaArea/MediaInfo/master/Source/GUI/Cocoa/MediaInfo-Info.plist
- Apple Services property documentation: https://developer.apple.com/documentation/bundleresources/information-property-list/nsservices
- Apple archived Services properties documentation: https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/SysServices/Articles/properties.html

**Confirmed macOS product facts**

- MediaArea distributes a native macOS GUI through the Mac App Store for Intel and Apple Silicon. The official download page currently identifies the App Store GUI as the preferred, better-integrated macOS version; it separately lists an older-style free GUI, CLI, and dylib.
- The Mac App Store listing describes shell integration including drag-and-drop and a Context menu.
- The current macOS App Store listing describes display formats including text and tree, export formats including text, XML, JSON, and EBUCore, and analysis support for a broad set of containers, video, audio, subtitle, and chapter data.
- The Japanese Mac App Store listing showed a base price of ¥150 and optional in-app purchases of ¥1,300 lifetime or ¥500 yearly at the time checked. Prices may change by storefront and date.
- The listing says the in-app purchase adds more preference settings, comparison of several media files, and further features (“more to come”). It does not enumerate every additional preference or promise the details of future features. Do not invent those unspecified features.

### Critical implementation discovery: official MediaInfo uses macOS Services

The official MediaInfo Cocoa app's current `Source/GUI/Cocoa/MediaInfo-Info.plist` was fetched directly from the MediaArea GitHub source. Its `NSServices` declaration contains:

- Menu label: `Analyze with MediaInfo`
- Handler method: `analyzeService`
- Service port: `MediaInfo`
- Accepted file types: `public.movie`, `public.video`, `public.audio`, `public.image`, and `public.subtitle`
- A file-path context requirement and file-send declarations.

Apple documents `NSServices` as the native macOS mechanism for advertising app-provided Services, including a menu title, invoked method, and accepted file types. This is direct source evidence of the mechanism used by the official macOS MediaInfo GUI; it is not an inference from a third-party Finder extension.

**Correction to the previous architecture recommendation**

The previous audit promoted Finder Sync Extension as the primary implementation route. That was not sufficiently researched and was the wrong first choice for reproducing the official MediaInfo macOS integration.

The project should first prototype the same native macOS Services mechanism (`NSServices`) used by official MediaInfo. It is a much closer match, avoids assuming that Finder Sync's monitored-folder model is required, and is explicitly present in the official app's Info.plist.

Finder Sync is not deleted from consideration. It is a fallback only if a real test shows that Services cannot meet the desired Finder context-menu visibility or behavior. Finder Sync has important monitored-folder and extension lifecycle constraints and should not be added pre-emptively.

**Menu placement qualification**

The official source proves that MediaInfo registers a Services menu command named “Analyze with MediaInfo”. Apple describes this as a Services item. This review does not prove that the item is always displayed at the top level of every Finder contextual menu on every supported macOS version. Menu placement and discoverability must be tested on the user's Mac. Do not describe it as a guaranteed first-level item before testing.

### Paid macOS features: verified scope and project commitment

The paid features explicitly named by the current Mac App Store listing are:

1. **Additional preference settings.** The listing does not enumerate all settings. The project must define and record a concrete preference list based on observed app behavior and the user's workflow before claiming parity.
2. **Comparison of several media files.** This is explicitly named and is a clear implementation requirement for the project.
3. **Further features (“more to come”).** This is an open-ended store description, not a defined specification. No one can honestly promise to reproduce unknown future features. Add future features only when MediaArea documents/releases them or the user specifies them.

The user's stated project expectation is to implement the paid functionality, not merely the free/basic metadata display. This commitment is now recorded. It does not mean that every unspecified future feature is already known.

### Feasibility assessment

**Confirmed feasible in principle**
- Native macOS Services registration using `NSServices`.
- Receiving selected file URLs through the Services pasteboard mechanism.
- Launching/activating the containing application when the service is invoked, then presenting a dedicated metadata window.
- Reusing the existing MediaInfo CLI/runtime and JSON analysis layer.
- Implementing multi-file comparison in the project's own UI using multiple MediaInfo reports.
- Implementing additional preferences in the project's own settings UI.

**Not yet verified**
- That the current XcodeGen SwiftUI app can register and expose the service correctly on the user's current macOS version.
- Exact placement/visibility of the item in Finder's contextual menu and Services submenu.
- Whether the service launches the app from a cold state and delivers one or multiple selected file URLs correctly.
- Access to files on external disks, network volumes, and provider-managed locations when invoked through Services.
- The exact set and semantics of every paid preference in the official app.
- Visual/behavioral parity of the comparison view without inspecting the official app directly.

**Not promised / cannot be claimed**
- Exact reproduction of undocumented or future “more to come” features.
- Guaranteed first-level Finder context-menu placement on all macOS versions.
- Complete parity with Windows MediaInfo or the official macOS paid version before a feature-by-feature test matrix passes.
- A successful implementation based only on a CI build or static source inspection.

### Current project status re-evaluated

The existing repository remains a useful foundation but is not yet a faithful implementation of the requested product:

- The current app is a SwiftUI app-first importer.
- The current project does not declare the official MediaInfo-style `NSServices` service.
- The current project does not contain Finder Sync extension code either.
- The existing MediaInfo CLI adapter and JSON parsing path are reusable.
- The existing UI does not yet provide verified paid multi-file comparison or the full paid preference set.
- The CI run validates build/package and a synthetic WAV analysis path, not Finder Services, paid features, or real-world media parity.

No app source code was changed during this review. No Finder integration or paid feature is marked implemented by this documentation entry.

### Verification ledger: required format for future work

Every meaningful test must be recorded in `docs/WORK_LOG.md` with:

- Test ID and date/time.
- Question/hypothesis being tested.
- Environment: macOS version, Mac architecture, Xcode/tool versions, app build/commit.
- Exact steps or command executed.
- Expected result.
- Actual result, including full error text or screenshot reference where available.
- Outcome: PASS, FAIL, BLOCKED, or NOT TESTED.
- What the result proves.
- What it does not prove.
- Next action and responsible party.

A build passing is not proof that the app launches. A CLI test passing is not proof that Finder Services works. A single WAV test is not proof of video/MXF/MTS support. A static code review is not a runtime test. Never upgrade a result beyond the evidence.

### Ordered next steps after this review

1. Inspect the official MediaInfo App Store screenshots and, if possible, the installed app's actual Preferences and Compare screens. Record only observable settings and behaviors; do not guess.
2. Implement a minimal `NSServices` prototype in the existing project, using the official menu label “Analyze with neulbo MEDIA INFO” or the final agreed wording.
3. Verify on the user's Mac that Finder's contextual menu exposes the service and that selecting it cold-launches the app and opens a dedicated information window with the selected file.
4. Test one file, multiple files, local folder, external disk, and network/provider-managed locations separately.
5. Connect the existing MediaInfo CLI analysis layer to the service flow.
6. Define the preference parity checklist and implement the verified settings.
7. Implement multi-file comparison and test with files that differ in codec, frame rate, dimensions, audio layout, duration, and container.
8. Update CI with a build-time check for the service declaration and add automated tests for argument parsing/comparison logic where possible. Runtime Finder UI tests remain manual on macOS.
9. Reconcile the local/remote Git histories only after inspecting the current local repository state.

### Audit status

- [x] Recheck the official macOS MediaInfo App Store listing.
- [x] Recheck the official MediaArea macOS download page.
- [x] Fetch the official Cocoa `MediaInfo-Info.plist` from the MediaArea source repository.
- [x] Confirm the official macOS app registers `NSServices` with “Analyze with MediaInfo”.
- [x] Confirm the App Store listing names multi-file comparison and additional preferences as in-app purchase features.
- [x] Correct the previous premature Finder Sync-first recommendation.
- [x] Define a verification-ledger format for future work.
- [ ] Inspect and document the official app's actual paid Preferences and Compare screens.
- [ ] Prototype and runtime-test `NSServices` on the user's Mac.
- [ ] Verify cold launch, selected-file handoff, and information window.
- [ ] Implement and test paid multi-file comparison.
- [ ] Define, implement, and test the verified additional preferences.
- [ ] Test representative video/audio formats and external media storage.
- [ ] Complete release signing, notarization, and DMG validation.

This entry supersedes the prior Finder Sync-first recommendation. The new primary path is to reproduce the official macOS MediaInfo app's `NSServices` integration first. Finder Sync remains a fallback only if testing demonstrates that Services cannot satisfy the required menu behavior.


## 2026-11-29 - Official macOS Preferences and Compare source inspection

### Purpose

Continue the official macOS MediaInfo feature review before implementing paid-feature parity. This inspection uses the current MediaArea Cocoa source, not assumptions based only on the App Store description.

### Sources inspected

- Official Mac App Store listing: https://apps.apple.com/jp/app/mediainfo/id510620098?mt=12
- Official MediaInfo change log: https://mediaarea.net/MediaInfo/ChangeLog
- Official Cocoa source repository:
  - `Source/GUI/Cocoa/PreferencesWindowController.m`
  - `Source/GUI/Cocoa/PreferencesWindowController.h`
  - `Source/GUI/Cocoa/CompareView.m`
  - `Source/GUI/Cocoa/CompareView.h`
  - `Source/GUI/Cocoa/AppController.m`
  - `Source/GUI/Cocoa/MediaInfo-Info.plist`

### Preferences findings from source

The current Preferences controller exposes or initializes these settings:

1. **Language**: language selector; selected value is stored as `prefLanguage`. The UI note indicates a restart is required for the language change.
2. **Default view**: selector with Easy, Tree, Compare, Text, HTML, XML, JSON, Graph, MPEG-7 variants, PBCore variants, EBUCore variants, FIMS variants, reVTMD, and NISO Z39.87. The selected value is stored as `defaultView`.
3. **Text size**: selector stored as `textSize`; the source clamps the saved value to -3 through +3.
4. **Caption display mode**: selector with Content, Command, and Stream; stored as `displayCaptions`.
5. **ADM graph options**:
   - Show Track UIDs, stored as `graphAdmShowTrackUIDs`.
   - Show Channel Formats, stored as `graphAdmShowChannelFormats`.

The controller's `enableSubscription` method enables the default-view selector after subscription activation. This is source evidence that the default-view preference is gated by the paid subscription in this implementation. The source inspected does not establish that every other preference listed above is paid-only.

**Limitation:** the controller source references a Preferences nib and outlets, but the visual layout and exact grouping of all controls have not yet been independently verified from a running app or screenshot. Treat this as a source-derived control inventory, not a completed visual audit.

### Compare view findings from source

The official Compare implementation:

- Builds one column for each loaded media file, with the file name in the column header.
- Groups metadata fields by stream kind and stream number.
- Shows each field's value for each file in aligned columns.
- Tracks whether values are equal across the compared files.
- Provides three display modes:
  - All fields
  - Only differing fields
  - Only identical fields
- Uses visual text-color distinction for equal and differing values.
- Allows closing a file from its column header; the current source also includes a close glyph in the header.
- Uses the shared text-size preference for table cells and headers.

The implementation's comparison model reads values from the MediaInfo list by stream kind, stream number, and field name. This is more specific than a simple filename-level comparison and should guide the project's comparison data model.

The MediaInfo 26.10 change log separately confirms that the macOS GUI added a close button in the Compare view header.

### Product implications for neulbo MEDIA INFO

The confirmed preference inventory to reproduce or consciously scope is:

- Language
- Default information view
- Text size
- Caption display mode
- ADM graph Track UID visibility
- ADM graph Channel Format visibility

The confirmed Compare baseline is:

- Multiple file columns
- Shared field/stream alignment
- All / differing-only / identical-only filters
- Equal-versus-different value indication
- Per-file removal from the comparison view

These are implementation references from the current official source. They do not prove that every setting is part of the paid tier. The App Store description only broadly identifies “more preference settings” as an in-app purchase feature; the source controller shows subscription gating specifically on the default-view selector.

### Verification status

- [x] Inspect official Preferences controller source.
- [x] Inventory preference controls and stored keys visible in source.
- [x] Identify the subscription-gated default-view selector in source.
- [x] Inspect official Compare view source and its comparison modes.
- [x] Confirm current Compare header close-button change in MediaInfo 26.10 change log.
- [ ] Inspect the running official macOS app's actual Preferences screen.
- [ ] Inspect the running official macOS app's actual Compare screen with representative files.
- [ ] Verify which individual preferences are paywalled through actual UI behavior.
- [ ] Convert the verified findings into the neulbo MEDIA INFO feature specification.

### Outcome and limitations

- Outcome: **PASS** for source-code inspection and feature inventory.
- Outcome: **NOT TESTED** for actual UI appearance, interaction, and paywall behavior.
- No claim is made that neulbo MEDIA INFO implements these preferences or comparison features.
- No application source code was changed in this review; this entry records official-source findings only.

### Next action

Before implementing the preference UI, inspect the official app's actual Preferences window and Compare window. If the app is installed on the user's Mac, capture screenshots of those two screens. Then reconcile the visible controls with this source-derived inventory and mark each setting as free, paid, or not yet verified. After that, implement the minimal `NSServices` prototype in the existing project and test the Finder-to-window flow.


## 2026-11-29 - Finder NSServices prototype implementation

### Goal

Implement the first Finder-first interaction in the existing SwiftUI application: select one or more media files in Finder, choose the Services command, and have the application open and inspect those files without requiring the user to open the app first.

### Implementation

- Added a custom app `Info.plist` with an `NSServices` registration named **미디어 정보 보기**.
- Registered the service message `analyzeService` and a service provider port name matching the app display name.
- Added `MediaInfoAppDelegate`, registered it with `NSApp.servicesProvider = self`, and implemented the service callback.
- The callback accepts Finder filename pasteboard data, file URL objects, and a file URL string fallback.
- Added a shared observable app state to pass service-selected URLs into the existing SwiftUI window.
- Updated `ContentView` to receive incoming files, add them to the library, select the first file, and invoke the existing MediaInfo inspection pipeline.
- Added ordinary macOS open-file event handling as a secondary path.
- Updated XcodeGen to use the explicit app Info.plist.

### Design decision

This is a native macOS Services integration, following the official MediaInfo macOS implementation's use of `NSServices` and a pasteboard service callback. It is not a Finder Sync extension. The intended interaction is Finder > Services > 미디어 정보 보기; contextual-menu placement and visibility can vary by macOS version and Services settings.

### Verification

- [x] Source implementation committed to the repository.
- [ ] Xcode project generation on macOS.
- [ ] Swift compilation on macOS 14+.
- [ ] App bundle contains the expected `NSServices` entry.
- [ ] Service command appears for selected media files in Finder.
- [ ] Service launches the app when it is not running.
- [ ] Selected file paths arrive in the app.
- [ ] Single-file and multi-file inspection works from Finder.

### Status

**IMPLEMENTED / NOT TESTED ON MACOS.** The source and Info.plist are in place, but this environment cannot execute Xcode, register macOS Services, or verify Finder UI behavior. Do not mark Finder integration PASS until the user's Mac confirms the end-to-end flow.

### Next action

Run the GitHub Actions macOS build. If compilation passes, install the generated app on the user's Mac and test the Services command from Finder with one MP4/MOV file and then multiple selected files. If the menu does not appear, inspect the built app's `Info.plist`, register the service with Launch Services, and check System Settings > Keyboard > Keyboard Shortcuts > Services.

## 2026-11-29 - GitHub Actions run #71 failure analysis and Services API correction

### Test record

- Test ID: CI-071
- Commit tested: `2d12cdcb778f2306f2ab82a2325ba7ff2bc37a6b`
- Workflow run: https://github.com/neulbo00/neulbo-media-info/actions/runs/46168254238
- Job: `build` (job ID `141052025570`)
- Environment: GitHub-hosted macOS 15.8.2, Apple Silicon arm64 runner, Xcode 16.4, XcodeGen 2.48.0
- Commands reached:
  - `brew install xcodegen media-info`: PASS
  - `xcodegen generate`: PASS
  - `xcodebuild -project neulbo-media-info.xcodeproj -scheme NeulboMediaInfo -configuration Release -destination 'platform=macOS' -derivedDataPath build/DerivedData ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO build`: FAIL
- Actual compiler error:
  - `MediaInfoAppDelegate.swift:22:15: error: value of type 'NSApplication' has no member 'setServicesProvider'`
  - The call `NSApp.setServicesProvider(self)` does not import as a Swift instance method in the current AppKit SDK.
- Non-blocking warnings also appeared in `AVFoundationInspector.swift` because conditional casts from `CMFormatDescription` to its video/audio type aliases always succeed. They were not the build-stopping error.

### Root cause and correction

The Services provider registration was written using the Objective-C selector spelling as if it were a Swift-imported instance method. Current Apple AppKit documentation exposes this API to Swift as the `NSApplication.servicesProvider` settable property:

https://developer.apple.com/documentation/appkit/nsapplication/servicesprovider

Corrected `MediaInfoAppDelegate.applicationDidFinishLaunching` to:

```swift
NSApp.servicesProvider = self
```

The correction is committed separately as:
- Commit: `db61de43eaeb09392abab93c2a4fc426e25778f8`
- Message: `fix: use AppKit servicesProvider property`

### Verification status

- [x] Retrieve run #71 job log and identify the exact compiler error.
- [x] Confirm the Swift API spelling against Apple's AppKit documentation.
- [x] Replace the invalid method call with the documented settable property.
- [ ] Re-run the macOS CI build on the correction commit.
- [ ] Confirm the service provider callback is invoked by a real Services request.
- [ ] Confirm Finder cold-launch, file handoff, and information-window behavior.

### Outcome and limits

- Run #71 outcome: **FAIL** at Swift compilation.
- API correction: **IMPLEMENTED**, but not yet compiled in a subsequent CI run.
- No claim is made that Finder Services works at runtime. The next CI run must first prove compilation; Finder interaction still requires an installed app and a real macOS user session.

### Next action

Verify the new commit's GitHub Actions run. If the build passes, continue with a macOS runtime test of Finder Services before implementing comparison or preference features.


## 2026-11-29 - GitHub Actions run #72 bundle metadata failure and correction

### Test record

- Test ID: CI-072
- Commit tested: `db61de43eaeb09392abab93c2a4fc426e25778f8`
- Workflow run: https://github.com/neulbo00/neulbo-media-info/actions/runs/46170960655
- Job: `build` (job ID `141059047048`)
- Environment: GitHub-hosted macOS 15.8.2, Apple Silicon arm64 runner, Xcode 16.4, XcodeGen 2.48.0, MediaInfo 26.10
- Overall result: **FAIL**
- Completed steps:
  - Checkout and Apple Silicon runner assertion: PASS
  - Install XcodeGen and MediaInfo runtime: PASS
  - Xcode project generation: PASS
  - ARM64 app compilation: PASS (`** BUILD SUCCEEDED **`)
  - Stage and verify bundled MediaInfo CLI/dylibs: PASS
  - Synthetic WAV metadata analysis: PASS
  - App bundle verification: FAIL
  - Signing and artifact upload: SKIPPED because bundle verification failed

### Exact failure and root cause

The failing assertion was:

```text
/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' .../Contents/Info.plist
Print: Entry, ":CFBundleIdentifier", Does Not Exist
```

The explicit `Sources/NeulboMediaInfo/Info.plist` contained the Services declaration and display name, but omitted required standard app-bundle metadata. Because XcodeGen sets `GENERATE_INFOPLIST_FILE: NO`, the expected `CFBundleIdentifier` was not synthesized into the built app's Info.plist.

This was a packaging metadata failure, not a Swift compilation failure and not a MediaInfo engine failure.

### Corrective changes committed

1. Added standard app bundle metadata to `Sources/NeulboMediaInfo/Info.plist`:
   - `CFBundleIdentifier` = `$(PRODUCT_BUNDLE_IDENTIFIER)`
   - `CFBundleExecutable` = `$(EXECUTABLE_NAME)`
   - `CFBundleName` = `$(PRODUCT_NAME)`
   - `CFBundlePackageType` = `APPL`
   - `CFBundleShortVersionString` = `$(MARKETING_VERSION)`
   - `CFBundleVersion` = `$(CURRENT_PROJECT_VERSION)`
   - `LSMinimumSystemVersion` = `$(MACOSX_DEPLOYMENT_TARGET)`
   - Existing `NSServices` declaration retained.
   - Commit: `b1b627c6530552bc5c2492877723e71aba79c79b`
   - Message: `fix: add required app bundle metadata to Info.plist`

2. Strengthened `.github/workflows/macos-build.yml` to verify the built app bundle's:
   - Bundle identifier
   - Application package type
   - Executable name
   - Finder Services message selector
   - Services port name
   - Services menu label
   - ARM64 executable architecture
   - Commit: `afeea21b00b9a7d8ee6f15cc617a1460ef42751d`
   - Message: `test: verify app bundle metadata and Finder Services registration`

### What run #72 proves and does not prove

- PASS: the corrected Swift AppKit Services provider property compiles on the CI runner.
- PASS: the app can be built for arm64.
- PASS: the bundled MediaInfo 26.10 CLI and dylibs pass the bundle verification script.
- PASS: the bundled CLI analyzes the synthetic WAV fixture.
- FAIL: the app bundle metadata check found the missing bundle identifier.
- NOT TESTED: actual Finder Services menu visibility, cold launch, selected-file handoff, and information-window presentation.
- NOT TESTED: real-world MXF, MTS/M2TS, ProRes, DNxHD/DNxHR media analysis from Finder.

### Verification status after correction

- [x] Identify exact run #72 failure from job logs.
- [x] Confirm that compilation, runtime staging, and synthetic WAV smoke test passed.
- [x] Add standard app bundle metadata to the explicit Info.plist.
- [x] Add CI assertions for app identity and Finder Services registration metadata.
- [ ] Re-run CI on the corrected main branch and inspect every step.
- [ ] Verify signing and ZIP artifact creation.
- [ ] Install/run the app on the user's Mac and test Finder Services end-to-end.

### Current status

- App source compilation: **PASS** on run #72.
- Bundled MediaInfo runtime smoke test: **PASS** on run #72.
- App bundle packaging: **FIX IMPLEMENTED / CI PENDING**.
- Finder Services runtime: **NOT TESTED**.
- Do not proceed to paid comparison/preferences implementation until the Finder-to-information-window flow has been tested on macOS.



## 2026-11-29 - GitHub Actions run #76 passed; prepare Finder runtime test

### Test record

- Test ID: CI-076
- Workflow run: https://github.com/neulbo00/neulbo-media-info/actions/runs/46264058016
- Run ID: `46264058016`
- Job ID: `141349987560`
- Tested commit: `22c6da876d8b311ecf939b022bc2d25322b493e1`
- Runner: GitHub-hosted macOS 15, Apple Silicon arm64
- Overall conclusion: **SUCCESS**
- Artifact: `neulbo-media-info-arm64`
- Artifact ID: `15311575361`
- Artifact size: 3,415,116 bytes (Actions wrapper ZIP)
- Artifact expiration: 2026-12-13T12:48:16Z
- GitHub Actions artifact wrapper ZIP SHA-256: `0cb6f224f3266a7a6ba9e8e0e9cc493ef50cd344d429ad54c448c249a910fd76`\n- Inner app ZIP SHA-256: `65a7015b2293829c14bb59f634513f59dede715fd7fbde7ce1928728a62d3e5a`

### Step results

- [x] Checkout
- [x] Assert Apple Silicon runner
- [x] Install XcodeGen and pinned MediaInfo runtime
- [x] Generate Xcode project
- [x] Build ARM64 app
- [x] Stage and verify standalone MediaInfo CLI and dylibs
- [x] Analyze synthetic WAV with bundled MediaInfo
- [x] Verify app bundle metadata and Finder Services Info.plist entry
- [x] Sign and verify completed app bundle
- [x] Upload standalone app ZIP artifact

### Signing clarification

The CI script `Scripts/sign-and-verify-app.sh` uses an **ad-hoc signature** (`codesign --sign -`) and verifies the sealed app bundle. This is not Developer ID signing, does not establish a notarized distribution build, and does not complete the public-release signing/notarization checklist. The artifact is an engineering test build only.

### What this result proves

- PASS: ARM64 app build and package assembly on CI.
- PASS: bundled MediaInfo CLI and its dylib dependencies are staged and verified.
- PASS: bundled MediaInfo parses the generated WAV fixture.
- PASS: built app contains the expected bundle metadata and Services declaration.
- PASS: ad-hoc code signature verification and artifact upload.

### What remains unverified

- NOT TESTED: Finder displays the service for actual selected media files.
- NOT TESTED: Finder launches the app from a cold state.
- NOT TESTED: Finder passes one or multiple selected file URLs successfully.
- NOT TESTED: the information window appears and shows correct metadata after service invocation.
- NOT TESTED: representative production MXF, MTS/M2TS, ProRes, DNxHD/DNxHR files.

### Next user-Mac test

1. Download the `neulbo-media-info-arm64.zip` app artifact from this run (the downloaded engineering ZIP is also provided in the project conversation).
2. Extract the ZIP and move `neulbo MEDIA INFO.app` to `/Applications`.
3. Open the app once directly. If macOS blocks the ad-hoc signed engineering build, use Finder > Control-click > Open and confirm only if the displayed app identity is `neulbo MEDIA INFO`.
4. Quit the app.
5. In Finder, select one local MP4 or MOV file, then inspect Finder > Services > `미디어 정보 보기` (or the equivalent Services entry in the context menu).
6. Confirm cold launch, file handoff, and metadata window. Repeat with two selected files.
7. Record screenshots or exact observed behavior and update this log. Do not claim Finder runtime PASS based on CI metadata checks alone.

### Current project status

- CI build/package: **PASS** (run #76).
- Bundled MediaInfo synthetic WAV smoke test: **PASS**.
- App signing: **AD-HOC SIGNED / VERIFIED**; Developer ID and notarization remain pending.
- Finder Services runtime: **NOT TESTED**.
- Cold-launch/file-handoff/information-window flow: **NOT TESTED**.
- Paid comparison/preferences implementation remains deferred until the core Finder-to-information-window flow is verified on a real Mac.


## 2026-11-29 - Real Finder test: MOV JSON parsing failure

### User-observed result

- The user invoked the app by right-clicking a video file in Finder and selecting the app's Finder Services command.
- The previously tested MP4 opened successfully and displayed metadata in the app.
- A separate MOV file, `KOUGEI EXPO_DAY1_05高校生花イケパフォーマンス PGM.MOV`, triggered the app alert:
  `MediaInfo returned an unreadable JSON report.`
- The app window showed the selected MOV filename, but no metadata was displayed.

### What is verified

- Finder Services invocation and file handoff: **PASS** for the user's tested MP4 path.
- MediaInfo analysis and metadata display: **PASS** for the tested MP4.
- MOV analysis for this specific file: **FAIL / unresolved** at the app's JSON-output decoding/parsing stage.
- Universal format compatibility: **NOT ESTABLISHED**. The successful MP4 test and CI-generated WAV smoke test do not prove all MOV/MXF/MTS/ProRes/DNx formats work.

### Source-code assessment

The current `MediaInfoCLIInspector`:

1. Runs the bundled CLI with `--Output=JSON --Full --Language=raw`.
2. Discards standard error by directing it to `FileHandle.nullDevice`.
3. Requires stdout to decode as UTF-8 JSON with a root `media` object and a `track` array.
4. Maps any failure in those checks to the generic `invalidEngineOutput` error.

Consequently, the current alert does not distinguish malformed/non-JSON stdout, UTF-8 decoding failure, unexpected JSON shape, or another report-generation issue. The exact root cause for the user's MOV has **not** been identified.

### Next diagnostic and corrective work

1. Re-run the bundled MediaInfo CLI directly against the exact MOV and capture stdout, stderr, and exit status without discarding diagnostics.
2. Validate the captured stdout independently as JSON and inspect its top-level shape.
3. Compare the result with the successful MP4 report.
4. Fix the adapter based on the observed output; improve error reporting so future failures identify the failing stage rather than displaying a generic unreadable-JSON message.
5. Add a representative MOV fixture or a reproducible sanitized test case to CI where licensing and file size permit.
6. Retest the same MOV from Finder and retain the MP4 regression test.

### Current status

- Finder Services handoff: **PASS** for the tested MP4; MOV handoff appears to reach the app but requires further validation.
- MP4 metadata display: **PASS**.
- Report parsing for the reported MOV: **BLOCKED pending CLI stdout/stderr diagnostics**.
- Broad format compatibility: **NOT TESTED** beyond the individual fixtures/results recorded above.
- No claim is made that all MOV files, MXF, MTS/M2TS, ProRes, or DNxHD/DNxHR are currently supported.


## 2026-11-29 - MOV diagnostic setup check and cross-conversation continuity

### User-provided terminal results

- Current shell directory: `/Users/neulbo`.
- The expected diagnostic output directory `$HOME/Desktop/MediaInfo-Diagnostic` does not exist.
- The expected archive `$HOME/Desktop/MediaInfo-Diagnostic.zip` does not exist.
- The app bundle exists at:
  - `/Users/neulbo/Downloads/neulbo MEDIA INFO.app`
- The alternative `/Applications/neulbo MEDIA INFO.app` path does not exist.
- The bundled executable exists and is executable at:
  - `/Users/neulbo/Downloads/neulbo MEDIA INFO.app/Contents/Resources/mediainfo`
- The user's pasted terminal output showed no visible version text after invoking `--Version`; that command's exit status was not captured, so executable health is not yet established.
- The Desktop directory exists at `/Users/neulbo/Desktop`.

### Assessment

- The diagnostic collection script has not yet produced its expected output folder or ZIP archive. The evidence does not establish whether the script was never run, stopped before creating the folder, or failed for another reason.
- Shell working directory is not the cause of the missing output: the script uses absolute paths under `$HOME/Desktop`.
- The app bundle and bundled MediaInfo executable are present at the Downloads path. A direct version/exit-status check is still required before collecting the MOV and MP4 reports.
- No source code was changed and no application behavior was modified during this check.

### Cross-conversation recordkeeping clarification

- The user raised concern that project progress across multiple ChatGPT conversations may not be durably recorded.
- This entry confirms the current status in the repository's canonical `docs/WORK_LOG.md`.
- Going forward, distinguish clearly between (1) notes summarized in a conversation, (2) changes actually written to this work log, and (3) changes committed/pushed to GitHub. Only report GitHub persistence after verifying the repository write/commit result.
- The agreed product goal remains Finder-first operation: invoke a media-information command from Finder without manually opening the app first, then show the selected file's information window. Do not silently change this product direction.

### Next actions

1. Run the bundled MediaInfo executable's version check with stdout, stderr, and exit status captured explicitly.
2. If it runs successfully, collect stdout, stderr, and exit status for the reported MOV and known-good MP4.
3. Inspect the reports and update the Swift adapter only after the failure mode is evidenced.
4. Retest the MOV and MP4 through Finder.
5. Keep this log updated at each meaningful milestone and verify each GitHub write.

### Current status

- [x] Confirm app bundle path.
- [x] Confirm bundled MediaInfo executable path and executable permission.
- [x] Confirm diagnostic output folder and ZIP are absent.
- [ ] Confirm bundled MediaInfo version command and exit status.
- [ ] Capture MOV and MP4 stdout/stderr/exit statuses.
- [ ] Identify and correct the MOV report parsing failure.
- [ ] Re-run Finder regression tests for MP4 and MOV.


## 2026-11-29 - Bundled MediaInfo executable killed during version check

### User-provided terminal result

The user ran the version check against the executable inside the downloaded app bundle:

```text
zsh: killed "$BIN" --Version
종료 코드: 137
표준 출력: empty
오류 출력: empty
```

Target executable:
`$HOME/Downloads/neulbo MEDIA INFO.app/Contents/Resources/mediainfo`

### Assessment

- The bundled MediaInfo process is terminated even for the lightweight `--Version` invocation.
- Exit status 137 is consistent with termination by signal 9 (SIGKILL) in the shell's reported status; the shell output alone does not identify which macOS subsystem or policy caused the kill.
- This failure occurs before any MOV/MP4 JSON report is produced. Therefore the current diagnostic blocker is executable launch/termination, not yet the Swift JSON parser.
- The stdout and stderr capture files were created by shell redirection, but both are empty.
- Do not modify the JSON parser or claim a MOV-specific parser root cause until the bundled executable can be run and its report captured.

### Next diagnostics

1. Inspect the executable's file type and architecture using `file`.
2. Inspect extended attributes and quarantine metadata using `xattr -l`.
3. Inspect code-signing metadata and verification using `codesign -dv --verbose=4` and `codesign --verify --deep --strict` (capture errors).
4. Inspect Gatekeeper assessment using `spctl --assess --type execute -vv` where applicable.
5. Compare the bundled executable's hash and metadata with the known-good Homebrew executable at `/opt/homebrew/bin/mediainfo`, without assuming they are identical.
6. Review relevant macOS crash/termination logs only if the preceding checks do not explain the kill.

### Current status

- [x] Confirm bundled executable exists and has executable permission.
- [x] Run bundled executable version check and capture exit status.
- [x] Confirm the process is killed with shell exit status 137 and produces no output.
- [ ] Identify the macOS cause of termination.
- [ ] Restore a runnable bundled MediaInfo executable.
- [ ] Capture MOV and MP4 JSON/stderr and resume parser investigation.
- [ ] Retest Finder workflow.

No application source code or parser implementation was changed in this diagnostic step.


## 2026-11-29 - Local bundled MediaInfo signature verification failure

### User-provided terminal results

For `$HOME/Downloads/neulbo MEDIA INFO.app/Contents/Resources/mediainfo`:

- `file`: Mach-O 64-bit executable, arm64.
- `xattr -l`: no extended attributes were listed for the executable.
- `codesign -dv --verbose=4`: reports an ad-hoc signature, no TeamIdentifier, and an embedded CodeDirectory.
- `codesign --verify --deep --strict`: fails with:
  `invalid signature (code or signature have been modified)`.
- `spctl --assess --type execute -vv`: also reports invalid signature; exit status 1.

### Repository implementation reviewed

The current `Scripts/stage-mediainfo.sh`:
- Copies the pinned Homebrew CLI and dylibs into the app.
- Rewrites Mach-O load commands with `install_name_tool`.
- Re-signs the modified libzen, libmediainfo, and CLI with ad-hoc signatures after those edits.
- Calls `Scripts/verify-bundled-mediainfo.sh`, which verifies each nested runtime signature before running `mediainfo --Version`.

The CI workflow then runs `Scripts/sign-and-verify-app.sh`, which applies an ad-hoc deep signature to the completed app bundle and verifies the bundle.

### Assessment

- The executable has the expected ARM64 architecture, so architecture mismatch is not indicated by the `file` result.
- No extended attributes were reported on the executable; this does not establish the absence of attributes on every item in the app bundle.
- The local nested executable's signature verification failure is a concrete integrity/signing problem. An ad-hoc signature by itself is not proof of validity; the cryptographic verification must pass.
- `spctl` rejection alone is not a reliable diagnosis of a broken binary because this engineering build is ad-hoc signed and has no Developer ID identity. However, the separate `codesign --verify` failure is not expected and must be investigated.
- The shell's earlier exit status 137 shows the process was killed, but the present results do not conclusively establish that the signature failure caused the kill.
- CI run #76 previously passed its bundle verification and smoke test. The local downloaded copy now failing signature verification means the local artifact must be compared against a fresh CI artifact or original Homebrew binary before changing packaging code.

### Next diagnostic steps

1. Verify the outer app bundle signature separately from the nested CLI signature.
2. Run `codesign --verify --strict --verbose=4` on the CLI and each bundled dylib to identify the exact failing code object.
3. Record SHA-256 hashes for the bundled CLI and the local Homebrew CLI; run the Homebrew CLI's `--Version` as a control.
4. Inspect extended attributes on the app bundle recursively, without removing or changing them.
5. If necessary, download a fresh CI artifact and compare hashes before making any packaging changes.

### Current status

- [x] Confirm bundled CLI is arm64.
- [x] Confirm no extended attributes are listed on the CLI itself.
- [x] Confirm the CLI is ad-hoc signed.
- [x] Confirm CLI signature verification fails locally.
- [ ] Determine whether the outer app bundle and bundled dylibs also fail verification.
- [ ] Compare local bundled CLI against Homebrew CLI and a fresh CI artifact.
- [ ] Identify why the local binary's signature is invalid and why the process is killed.
- [ ] Restore a verified runnable bundled runtime and resume MOV/MP4 diagnostics.

No source code or packaging script was changed in this diagnostic step.


## 2026-11-29 - Full app and nested runtime signature checks

### User-provided terminal results

For `~/Downloads/neulbo MEDIA INFO.app`:

- Outer app: `codesign --verify --deep --strict --verbose=4` failed with `code has no resources but signature indicates they must be present`.
- Bundled `Contents/Resources/mediainfo`: failed with `invalid signature (code or signature have been modified)`.
- Bundled `Contents/Frameworks/libmediainfo.0.dylib`: same invalid-signature result.
- Bundled `Contents/Frameworks/libzen.0.dylib`: same invalid-signature result.
- Local Homebrew `/opt/homebrew/bin/mediainfo --Version`: succeeded and reported MediaInfoLib v26.10.
- SHA-256:
  - Bundled CLI: `3620b142ffa57996e675c414f040b3018c9553a461b462a971a454d1e33bc2ca`
  - Homebrew CLI path: `c2384f09444e14c9a31b1fc774e798c9e5183ba301e551bdc6fb6e2ab3259e05`

### Assessment

- The Homebrew CLI runs successfully, so the local Homebrew installation is a working control.
- All three bundled Mach-O code objects fail strict signature verification. This points to a bundle staging, signing, artifact transfer, or post-sign modification issue affecting the packaged runtime; the exact stage is not yet known.
- The bundled CLI hash is expected to differ from the Homebrew source if the staging script's `install_name_tool` rewrites its load commands. Hash inequality alone does not prove corruption.
- The outer app's resource-seal error is an additional bundle-level signature problem.
- These results still do not prove which macOS component sent SIGKILL (exit status 137), nor whether signature verification failure is the direct cause of termination.
- No parser diagnosis or source-code change is justified yet.

### Repository implementation already reviewed

- `Scripts/stage-mediainfo.sh` copies the CLI and dylibs, modifies load commands, then ad-hoc signs each nested file.
- `Scripts/verify-bundled-mediainfo.sh` verifies each nested signature before running the CLI.
- `Scripts/sign-and-verify-app.sh` applies an ad-hoc deep signature to the app and verifies the completed bundle.
- The workflow runs the staging verification and later the app signing verification before creating the ZIP artifact.

### Next steps

1. Establish how the user obtained and extracted the app artifact, and whether any post-download operation modified bundle contents.
2. Inspect signatures and hashes directly on a freshly downloaded CI artifact before copying or moving the app.
3. Inspect recursive extended attributes and the app's resource layout.
4. Compare the CI artifact's verification output with the local downloaded copy.
5. If the CI artifact itself fails, fix signing/archive order in the workflow; if it passes, isolate the download/extraction/transfer step.

### Current status

- [x] Verify local Homebrew MediaInfo runs.
- [x] Verify all three bundled runtime code objects fail signature verification.
- [x] Verify outer app signature fails resource-seal validation.
- [ ] Determine whether the original CI artifact is valid before local extraction/transfer.
- [ ] Identify the stage that invalidates the code signatures.
- [ ] Produce and test a locally runnable standalone app.
- [ ] Resume MOV metadata diagnostics after runtime launch works.

No repository source or packaging script was changed in this diagnostic step.


## 2026-11-29 - Downloaded app has no resource seal; CI artifact signature verified

### User-provided local inspection

For `~/Downloads/neulbo MEDIA INFO.app`:

- `Contents/_CodeSignature` does not exist.
- `Contents` contains `Frameworks`, `Info.plist`, `MacOS`, `PkgInfo`, and `Resources`.
- Recursive `xattr -lr` output lists only app-root `com.apple.macl` and `com.apple.provenance`; it does not list `com.apple.quarantine`.
- `codesign -dvvv` identifies the main executable as arm64 and reports an ad-hoc linker signature, `Sealed Resources=none`, and no TeamIdentifier.

### GitHub Actions artifact verification

Inspected GitHub Actions run #76 for commit `22c6da876d8b311ecf939b022bc2d25322b493e1`:

- Run conclusion: success.
- Artifact `neulbo-media-info-arm64` exists, artifact ID `15311575361`, SHA-256 digest `0cb6f224f3266a7a6ba9e8e0e9cc493ef50cd344d429ad54c448c249a910fd76`.
- CI logs show the bundled CLI, libmediainfo, and libzen all passed signature verification (valid on disk / satisfies designated requirement).
- CI logs show the bundled CLI successfully ran and reported MediaInfoLib v26.10.
- CI logs show the completed outer app had `Sealed Resources version=2 rules=13 files=4` and printed `App bundle signature verification passed.`
- Artifact upload completed successfully.

### Assessment

- The local Downloads app's signature metadata is materially different from the app that CI logged immediately before artifact upload: local app has no `_CodeSignature` resource seal, while the CI-built app had a sealed resource directory and passed strict verification.
- This strongly suggests the inspected Downloads app is not an untouched extraction of the verified run #76 artifact, or that some later copy/packaging operation changed which app contents were retained. The exact cause is not established.
- `com.apple.macl` and `com.apple.provenance` are the only attributes shown at the app root; no quarantine attribute was shown. These results do not establish that extended attributes caused the missing resource seal.
- The CI artifact is still available at the time of inspection (artifact ID `15311575361`, expiry 2026-12-13T12:48:16Z).
- No source code or packaging script was changed.

### Next steps

1. Confirm exactly where the currently inspected Downloads app came from (Actions artifact, Release, local Xcode build, or another copy).
2. If it came from another source, download the exact run #76 artifact `neulbo-media-info-arm64` from the Actions run page and extract it directly.
3. Before launching the fresh copy, run `codesign --verify --deep --strict --verbose=2` on the extracted app and `codesign --verify --strict --verbose=2` on the bundled CLI and dylibs.
4. Compare its app signature metadata with the current Downloads copy. Do not strip signatures or disable Gatekeeper.
5. Only after confirming a valid extracted artifact, retest `mediainfo --Version` and the Finder Services workflow.

### Current status

- [x] Local app lacks `Contents/_CodeSignature` and reports no sealed resources.
- [x] CI run #76's nested runtime and outer app signature verification passed in recorded logs.
- [x] CI artifact identity and ZIP SHA-256 digest recorded.
- [ ] Confirm provenance of the local Downloads app.
- [ ] Test a fresh extraction of the exact verified CI artifact.
- [ ] Resume runtime and MOV metadata investigation using the verified package.
