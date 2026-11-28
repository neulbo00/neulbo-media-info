#!/bin/bash
set -euo pipefail

APP_BUNDLE="${1:?Usage: sign-and-verify-app.sh /path/to/Application.app}"

if [[ ! -d "$APP_BUNDLE/Contents" ]]; then
  echo "error: app bundle not found: $APP_BUNDLE" >&2
  exit 1
fi

# This is an ad-hoc signature for the unsigned engineering artifact only.
# All bundle contents must be finalized before this script is run.
codesign --force --deep --sign - --timestamp=none "$APP_BUNDLE"

# Verify the completed outer bundle, its nested code, and its sealed resources.
codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

echo "Completed app bundle signature:"
codesign -dv --verbose=4 "$APP_BUNDLE" 2>&1
echo "App bundle signature verification passed."
