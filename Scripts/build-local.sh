#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "error: XcodeGen is required. Install it with: brew install xcodegen" >&2
  exit 1
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "error: run this script from a Git working copy." >&2
  exit 1
fi

# The commit count is reproducible for a given source revision.
BUILD_NUMBER="$(git rev-list --count HEAD)"
if [[ ! "$BUILD_NUMBER" =~ ^[0-9]{1,4}$ ]]; then
  echo "error: generated build number is outside Apple’s supported range." >&2
  exit 1
fi

swift Scripts/generate-app-icon.swift
xcodegen generate

xcodebuild \
  -project neulbo-media-info.xcodeproj \
  -scheme NeulboMediaInfo \
  -configuration Release \
  -destination 'platform=macOS' \
  -derivedDataPath build/DerivedData \
  ARCHS=arm64 \
  ONLY_ACTIVE_ARCH=YES \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  build

APP_PATH="build/DerivedData/Build/Products/Release/neulbo MEDIA INFO.app"
test -d "$APP_PATH"
APP_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_PATH/Contents/Info.plist")"
APP_BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP_PATH/Contents/Info.plist")"
echo "Built: $APP_PATH"
echo "Version: $APP_VERSION ($APP_BUILD)"
