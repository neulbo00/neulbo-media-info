#!/bin/bash
set -euo pipefail

APP_BUNDLE="${1:?Usage: stage-mediainfo.sh /path/to/Application.app}"
EXPECTED_MEDIAINFO_VERSION="26.10"
EXPECTED_LIBMEDIAINFO_VERSION="26.10"
EXPECTED_LIBZEN_VERSION="0.4.41_1"

if [[ "$(uname -m)" != "arm64" ]]; then
  echo "error: MediaInfo staging must run on Apple Silicon (arm64); found $(uname -m)." >&2
  exit 1
fi

if [[ ! -d "$APP_BUNDLE/Contents" ]]; then
  echo "error: app bundle not found: $APP_BUNDLE" >&2
  exit 1
fi

if ! command -v brew >/dev/null 2>&1; then
  echo "error: Homebrew is required to stage the development MediaInfo runtime." >&2
  exit 1
fi

CLI_SOURCE="$(command -v mediainfo || true)"
if [[ -z "$CLI_SOURCE" ]]; then
  echo "error: MediaInfo CLI not found. Install the Homebrew formula: brew install media-info" >&2
  exit 1
fi

assert_formula_version() {
  local formula="$1"
  local expected="$2"
  local actual
  actual="$(brew list --versions "$formula" | awk '{print $2}')"
  if [[ "$actual" != "$expected" ]]; then
    echo "error: expected $formula $expected, found ${actual:-not installed}." >&2
    exit 1
  fi
}

assert_formula_version "media-info" "$EXPECTED_MEDIAINFO_VERSION"
assert_formula_version "libmediainfo" "$EXPECTED_LIBMEDIAINFO_VERSION"
assert_formula_version "libzen" "$EXPECTED_LIBZEN_VERSION"

LIBMEDIAINFO_SOURCE="$(brew --prefix libmediainfo)/lib/libmediainfo.0.dylib"
LIBZEN_SOURCE="$(brew --prefix libzen)/lib/libzen.0.dylib"

for source in "$CLI_SOURCE" "$LIBMEDIAINFO_SOURCE" "$LIBZEN_SOURCE"; do
  if [[ ! -f "$source" ]]; then
    echo "error: required MediaInfo runtime file not found: $source" >&2
    exit 1
  fi
  architectures="$(lipo -archs "$source")"
  if [[ "$architectures" != "arm64" ]]; then
    echo "error: expected an arm64-only binary: $source (found: $architectures)" >&2
    exit 1
  fi
done

version_output="$("$CLI_SOURCE" --Version 2>&1)"
if ! grep -Fq "v$EXPECTED_MEDIAINFO_VERSION" <<<"$version_output"; then
  echo "error: unexpected MediaInfo CLI version:" >&2
  printf '%s\n' "$version_output" >&2
  exit 1
fi

if ! otool -L "$CLI_SOURCE" | grep -Fq "$LIBMEDIAINFO_SOURCE"; then
  echo "error: CLI does not reference the expected libmediainfo path: $LIBMEDIAINFO_SOURCE" >&2
  exit 1
fi
if ! otool -L "$CLI_SOURCE" | grep -Fq "$LIBZEN_SOURCE"; then
  echo "error: CLI does not reference the expected libzen path: $LIBZEN_SOURCE" >&2
  exit 1
fi
if ! otool -L "$LIBMEDIAINFO_SOURCE" | grep -Fq "$LIBZEN_SOURCE"; then
  echo "error: libmediainfo does not reference the expected libzen path: $LIBZEN_SOURCE" >&2
  exit 1
fi

RESOURCES_DIR="$APP_BUNDLE/Contents/Resources"
FRAMEWORKS_DIR="$APP_BUNDLE/Contents/Frameworks"
mkdir -p "$RESOURCES_DIR" "$FRAMEWORKS_DIR"

CLI_DEST="$RESOURCES_DIR/mediainfo"
LIBMEDIAINFO_DEST="$FRAMEWORKS_DIR/libmediainfo.0.dylib"
LIBZEN_DEST="$FRAMEWORKS_DIR/libzen.0.dylib"

cp -L "$CLI_SOURCE" "$CLI_DEST"
cp -L "$LIBMEDIAINFO_SOURCE" "$LIBMEDIAINFO_DEST"
cp -L "$LIBZEN_SOURCE" "$LIBZEN_DEST"
chmod 755 "$CLI_DEST"
chmod 644 "$LIBMEDIAINFO_DEST" "$LIBZEN_DEST"

install_name_tool -change "$LIBMEDIAINFO_SOURCE" \
  "@executable_path/../Frameworks/libmediainfo.0.dylib" "$CLI_DEST"
install_name_tool -change "$LIBZEN_SOURCE" \
  "@executable_path/../Frameworks/libzen.0.dylib" "$CLI_DEST"
install_name_tool -change "$LIBZEN_SOURCE" \
  "@loader_path/libzen.0.dylib" "$LIBMEDIAINFO_DEST"

install_name_tool -id "@rpath/libmediainfo.0.dylib" "$LIBMEDIAINFO_DEST"
install_name_tool -id "@rpath/libzen.0.dylib" "$LIBZEN_DEST"

# install_name_tool changes Mach-O load commands and invalidates any signature
# copied from the Homebrew binaries. Re-sign each modified nested code object
# after all binary edits so macOS AMFI can validate it at launch.
codesign --force --sign - --timestamp=none "$LIBZEN_DEST"
codesign --force --sign - --timestamp=none "$LIBMEDIAINFO_DEST"
codesign --force --sign - --timestamp=none "$CLI_DEST"

echo "Staged and ad-hoc signed MediaInfo CLI and dylibs into:"
echo "  $APP_BUNDLE"
bash "$(dirname "$0")/verify-bundled-mediainfo.sh" "$APP_BUNDLE"
