# Metadata Report Re-audit

- Date: 2026-12-01 (JST)
- Status: design audit only; no application code or UI behavior changed in this document.
- Scope: determine which media properties should be immediately visible to a video-production user, which belong in technical details, and which require a separate QC engine.

## 1. Audit conclusion

The existing implementation follows a field-grouping design, but the visible report is not yet a useful production-oriented summary.

The most important gap is not font size. The current first screen emphasizes the internal analysis engine and a raw track count, then presents a large collection of per-track fields. It does not first answer the practical questions:

1. What file/container is this, how large is it, and how long is it?
2. What is the principal video essence: codec/profile, raster, frame rate, scan, bit depth/chroma, and color/HDR metadata?
3. What audio essence is present: codec, channel count/layout, sample rate, bit depth, and track multiplicity?
4. Are there separate subtitle, timecode, data, or chapter streams that matter?

The next UI design should be **overview first, track details second, exhaustive metadata last**. Do not make every MediaInfo field equally prominent.

## 2. Current-code findings

Reviewed on main:
- `Sources/NeulboMediaInfo/ContentView.swift`
- `Sources/NeulboMediaInfo/MediaModels.swift`
- `Sources/NeulboMediaInfo/MediaInfoCLIInspector.swift`
- `README.md`
- `docs/WORK_LOG.md`

Confirmed issues:

1. The first visible metrics are `ENGINE` and `TRACKS`. Engine identity is diagnostic information, not a primary media property. A total track count is less useful than a per-type summary such as Video 1 / Audio 4 / Text 1.
2. The report has no cross-track overview. A user must open individual tracks to understand the file's primary video/audio characteristics.
3. The General section does not currently make the file size, duration, container profile and overall bitrate the clear first-read summary. `MediaInspection.fileSize` is populated from file attributes but is not used by the visible summary UI.
4. `--Full` is used for MediaInfo JSON. This is appropriate for preserving detail, but the default view must curate the fields rather than expose a long report as the main experience.
5. The mapping table has concrete MediaInfo key mismatches:
   - Code expects normalized `commercialname`, while the official field name is `Format_Commercial_IfAny` (normalized `formatcommercialifany`). It therefore falls into Additional information instead of the codec group.
   - Code expects `timecodeoffirstframe` / `timecodeoflastframe`; the official field names include `TimeCode_FirstFrame` / `TimeCode_LastFrame`. These are not matched to the intended timecode group.
   - General prioritizes `WritingApplication` / `WritingLibrary`, while MediaInfo's field vocabulary includes `Encoded_Application` / `Encoded_Library`. The actual JSON key variants must be checked against version 26.10 fixtures before aliases are finalized.
   - `OverallBitRate_Mode` is defined by MediaInfo but is not in the current General priority list.
6. Audio/video field mapping is a hand-maintained partial list. Unknown fields are retained, but meaningful fields can be hidden in Additional information when the alias table is incomplete.
7. The current Other/Unknown handling has no useful type-specific grouping. This can bury MXF timecode or ancillary streams in an undifferentiated list.
8. The current field row uses fixed 178pt label width and 11pt labels/values. This is a readability constraint, but changing font sizes alone will not solve the information hierarchy.
9. The current report model preserves raw JSON and typed values, which should be retained. The presentation layer should not mutate source values or imply values that MediaInfo did not report.

## 3. Proposed information hierarchy

### A. File overview (always visible)

Show only values that actually exist:

- File name
- File size
- Container / format and profile (for example, MXF OP-1a or QuickTime)
- Duration
- Overall bit rate and mode, when reported
- Stream inventory by type (for example, 1 Video / 4 Audio / 1 Text)

The Finder-selected URL is the authoritative source for the displayed file name/path. Avoid showing the same file size and complete path twice in the primary view. Keep full path and filesystem attributes in a secondary file-details area if needed.

### B. Video summary (one summary per Video track)

Prioritize:

1. Format / commercial codec name / profile / codec ID
2. Width × height
3. Frame rate and frame-rate mode
4. Scan type and scan order
5. Display aspect ratio and pixel aspect ratio
6. Bit depth, chroma subsampling, color space/range
7. Color primaries, transfer characteristics, matrix coefficients, HDR fields
8. Bit rate / mode and frame count
9. Timecode fields when present, with source kept explicit

Do not merge multiple Video tracks. Each track must remain independently identifiable.

### C. Audio summary (one summary per Audio track)

Prioritize:

1. Format / commercial codec name / profile / codec ID
2. Track title, language, ID, Default/Forced flags when present
3. Channel count and channel layout/positions
4. Sampling rate
5. Bit depth
6. Bit rate / mode and compression mode
7. Duration and delay

Do not infer channel assignment or content from channel count alone.

### D. Text / Image / Menu / Other

- Text: format/codec, language, title, default/forced, muxing mode, duration.
- Image: format, dimensions, aspect ratio, color and bit depth.
- Menu: chapter/menu list and title, presented as structured data where possible.
- Other: preserve timecode, data, ancillary and vendor-specific tracks with type-aware labels/groups where the source provides enough information.
- Unknown: preserve the original `@type` and all fields without silently relabeling it as a known type.

### E. Technical details and raw report (collapsed by default)

Keep all unrecognized and lower-priority MediaInfo fields accessible. Preserve:
- Original key and typed JSON value
- Exact source string precision and units
- Nested objects and arrays
- Raw MediaInfo report

The primary view is curated, not a whitelist. No source field may be discarded because it is absent from the priority table.

## 4. Metadata is not media QC

The application must distinguish **container/stream metadata** from **signal-level quality control**.

MediaInfo metadata can report properties such as codec, raster, frame rate, scan metadata, color tags, audio sample rate, channel count, and timecode metadata. Those values do not by themselves prove that the decoded picture/audio is correct.

The following checks require separate analysis and must not be presented as passed based only on metadata:
- Loudness (LUFS/LRA), true peak and clipping
- Silence, clicks, dropouts, hum/noise and channel phase
- Actual A/V synchronization
- Actual video legal levels, clipping, black frames, freeze frames, cadence or visual defects
- Timecode continuity/validity and audio/video duration match
- File corruption, decode errors or incomplete essence

A future QC area may use FFmpeg/FFprobe, QCTools or dedicated validators. It must report measured results, method, thresholds/profile and PASS/WARN/FAIL separately from MediaInfo metadata. Broadcaster requirements are profile-specific; no universal delivery pass/fail should be invented.

## 5. Layout recommendation

1. Header: filename, file size, duration, container.
2. Compact Video and Audio overview rows/cards, showing only present values.
3. Stream sections in stable order: General → Video → Audio → Text → Image → Menu → Other → Unknown.
4. Each track header should include a useful compact summary, not only “Video #1”.
5. Detailed technical fields should be grouped and collapsible. Keep Additional information and Raw JSON collapsed.
6. Move engine/version diagnostics out of the main media summary and into About/Diagnostics.
7. Increase field text to approximately 13pt values / 12pt labels as a starting point; validate with long Japanese filenames, long values, multi-audio MXF and smaller window sizes. Do not freeze a fixed label width if it causes truncation.

## 6. Validation required before finalizing the field map

Use actual MediaInfo 26.10 JSON output as fixtures, not only synthetic WAV smoke tests. Minimum corpus:

- MXF OP-1a with multiple audio tracks and timecode/Other data
- ProRes MOV
- H.264 or HEVC MP4 with AAC audio
- MTS/M2TS
- PCM WAV
- Still image
- Text/subtitle or chapter-bearing media
- HDR/color metadata sample

For each fixture, assert:
- Stream type and per-type order
- Correct alias matching against actual MediaInfo key names
- Overview values match the source exactly
- No duplicate display of a source field
- Every unrecognized field remains available in Technical details
- No invented or converted values
- Timecode remains attached to its actual source stream
- UI behavior for missing values and multiple tracks

The official MediaInfo Fields reference currently identifies itself as version 23.10. It is useful for field meanings and canonical names, but it is not proof that every key in the bundled MediaInfo 26.10 JSON is identical. Capture and test the actual bundled engine output.

## 7. External references

- MediaArea, MediaInfo Fields: https://mediaarea.net/en/MediaInfo/Support/Fields
- SVT Technical Specification for File Delivery to MAM / Archive, version 2.3 (2025-10-14): https://www.b2b.svt.se/download/18.12ba2c8119a76987fe52edf/1763392072064/Technical%20Specification%204%20-%20File%20Delivery%20to%20MAM%20%26%20Archive.pdf
- EBU QC Test Items: https://tech.ebu.ch/docs/qc/QC-table-IBC2014.pdf

These are references for field semantics and examples of professional delivery/QC concerns, not universal delivery requirements for every user or broadcaster.

## 8. Implementation order

1. Correct and test MediaInfo key aliases using real 26.10 fixtures.
2. Implement the overview-first information hierarchy and per-track summary labels.
3. Improve typography and responsive row layout.
4. Add Swift model/presentation regression tests.
5. Keep Finder Services version routing as a separate P0 issue; do not mix it into the metadata UI refactor.
6. Consider a separate QC engine only after the metadata inspector is reliable.

Decision: **RE-AUDIT COMPLETE / CURRENT PRESENTATION REQUIRES REDESIGN / NO APPLICATION CODE CHANGED YET**.
