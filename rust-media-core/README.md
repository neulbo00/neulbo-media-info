# neulbo-media-core

Platform-independent Rust core for parsing and normalizing the official MediaInfo CLI JSON report.

## Scope

This crate is the first isolated Rust component of **neulbo MEDIA INFO**. It does not replace the macOS SwiftUI application, Finder Services integration, or the official MediaInfoLib analysis engine.

The current implementation:

- Parses the MediaInfo JSON report.
- Preserves the complete parsed root and each original track object.
- Preserves original field keys and JSON value types.
- Classifies General, Video, Audio, Text, Image, Menu, Other, and unknown track types.
- Uses MediaInfo `@typeorder` when available and per-type fallback numbering otherwise.
- Groups sections in a deterministic order while preserving source order inside each track type.
- Orders known fields with a partial priority map and retains every unrecognized field as additional information.
- Keeps null and empty values in the data model; the UI can decide whether to hide them.
- Provides unit tests for classification, ordering, numbering, and data preservation.

## Deliberate boundaries

- MediaInfoLib remains the authoritative media parser. This crate only consumes its JSON output.
- No metadata values are inferred, rounded, or unit-converted.
- The priority map is not an allow-list. Unknown fields are retained.
- The Rust crate is not yet connected to Swift. The public data model and tests are being stabilized first.
- UniFFI or a small C ABI will be evaluated only after the parser contract is stable and tested against real reports.

## Development

Requires stable Rust and Cargo.

```sh
cargo fmt --all -- --check
cargo test --all-targets
cargo build --release
```

Run these commands from this directory.
