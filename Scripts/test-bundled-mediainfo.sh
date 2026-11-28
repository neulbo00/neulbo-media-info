#!/bin/bash
set -euo pipefail

APP_BUNDLE="${1:?Usage: test-bundled-mediainfo.sh /path/to/Application.app}"
CLI="$APP_BUNDLE/Contents/Resources/mediainfo"
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT
SAMPLE="$TEMP_DIR/mediainfo-smoke-test.wav"
REPORT="$TEMP_DIR/report.json"

if [[ ! -x "$CLI" ]]; then
  echo "error: bundled MediaInfo CLI is missing or not executable: $CLI" >&2
  exit 1
fi

python3 - "$SAMPLE" <<'PY'
import sys
import wave

path = sys.argv[1]
with wave.open(path, "wb") as wav:
    wav.setnchannels(2)
    wav.setsampwidth(2)
    wav.setframerate(48000)
    wav.writeframes(b"\x00\x00\x00\x00" * 48000)
PY

env -u DYLD_LIBRARY_PATH "$CLI" --Output=JSON --Full --Language=raw "$SAMPLE" > "$REPORT"

python3 - "$REPORT" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as report_file:
    report = json.load(report_file)

tracks = report.get("media", {}).get("track", [])
assert any(track.get("@type") == "General" for track in tracks), "General track missing"
audio = next((track for track in tracks if track.get("@type") == "Audio"), None)
assert audio is not None, "Audio track missing"

def numeric_value(key):
    value = audio.get(key)
    if value is None:
        raise AssertionError(f"{key} missing from Audio track")
    digits = "".join(character for character in str(value) if character.isdigit())
    if not digits:
        raise AssertionError(f"{key} is not numeric: {value!r}")
    return int(digits)

assert numeric_value("SamplingRate") == 48000, audio
assert numeric_value("Channels") == 2, audio
assert numeric_value("BitDepth") == 16, audio
print("Synthetic WAV metadata assertions passed.")
PY

echo "Bundled MediaInfo media-analysis smoke test passed."
