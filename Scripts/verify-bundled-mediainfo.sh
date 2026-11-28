#!/bin/bash
set -euo pipefail

APP_BUNDLE="${1:?Usage: verify-bundled-mediainfo.sh /path/to/Application.app}"
EXPECTED_MEDIAINFO_VERSION="26.10"

CLI="$APP_BUNDLE/Contents/Resources/mediainfo"
LIBMEDIAINFO="$APP_BUNDLE/Contents/Frameworks/libmediainfo.0.dylib"
LIBZEN="$APP_BUNDLE/Contents/Frameworks/libzen.0.dylib"

for file in "$CLI" "$LIBMEDIAINFO" "$LIBZEN"; do
  if [[ ! -f "$file" ]]; then
    echo "error: bundled runtime file missing: $file" >&2
    exit 1
  fi
  architectures="$(lipo -archs "$file")"
  if [[ "$architectures" != "arm64" ]]; then
    echo "error: expected arm64-only binary: $file (found: $architectures)" >&2
    exit 1
  fi
done

# Validate every bundled Mach-O signature before attempting execution. This
# catches signatures invalidated by post-copy install_name_tool edits.
for file in "$CLI" "$LIBMEDIAINFO" "$LIBZEN"; do
  if ! codesign --verify --strict --verbose=2 "$file"; then
    echo "error: invalid code signature on bundled runtime file: $file" >&2
    exit 1
  fi
done

assert_load_commands_are_relocated() {
  local binary="$1"
  local dependency
  while IFS= read -r dependency; do
    case "$dependency" in
      /System/Library/*|/usr/lib/*|@executable_path/*|@loader_path/*|@rpath/*)
        ;;
      *)
        echo "error: non-system absolute dependency remains in $binary: $dependency" >&2
        return 1
        ;;
    esac
  done < <(
    otool -L "$binary" | awk '
      NR > 1 {
        sub(/^[[:space:]]+/, "")
        sub(/ \(compatibility version.*/, "")
        print
      }
    '
  )
}

assert_load_commands_are_relocated "$CLI"
assert_load_commands_are_relocated "$LIBMEDIAINFO"
assert_load_commands_are_relocated "$LIBZEN"

if ! otool -L "$CLI" | grep -Fq "@executable_path/../Frameworks/libmediainfo.0.dylib"; then
  echo "error: CLI is not linked to the bundled libmediainfo." >&2
  exit 1
fi
if ! otool -L "$CLI" | grep -Fq "@executable_path/../Frameworks/libzen.0.dylib"; then
  echo "error: CLI is not linked to the bundled libzen." >&2
  exit 1
fi
if ! otool -L "$LIBMEDIAINFO" | grep -Fq "@loader_path/libzen.0.dylib"; then
  echo "error: libmediainfo is not linked to the bundled sibling libzen." >&2
  exit 1
fi
if [[ "$(otool -D "$LIBMEDIAINFO" | tail -n 1 | xargs)" != "@rpath/libmediainfo.0.dylib" ]]; then
  echo "error: unexpected libmediainfo install ID." >&2
  exit 1
fi
if [[ "$(otool -D "$LIBZEN" | tail -n 1 | xargs)" != "@rpath/libzen.0.dylib" ]]; then
  echo "error: unexpected libzen install ID." >&2
  exit 1
fi

version_output="$(env -u DYLD_LIBRARY_PATH "$CLI" --Version 2>&1)"
if ! grep -Fq "v$EXPECTED_MEDIAINFO_VERSION" <<<"$version_output"; then
  echo "error: bundled CLI did not report MediaInfo $EXPECTED_MEDIAINFO_VERSION:" >&2
  printf '%s\n' "$version_output" >&2
  exit 1
fi

echo "MediaInfo bundle verification passed."
printf '%s\n' "$version_output"
echo "CLI dependencies:"
otool -L "$CLI"
echo "libmediainfo dependencies:"
otool -L "$LIBMEDIAINFO"
echo "libzen dependencies:"
otool -L "$LIBZEN"
