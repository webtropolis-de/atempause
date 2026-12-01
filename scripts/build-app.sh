#!/bin/bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_DIR"

# Prefer the separately installed Command Line Tools. No full Xcode is needed.
if [ -z "${DEVELOPER_DIR:-}" ] && [ -x /Library/Developer/CommandLineTools/usr/bin/swift ]; then
    export DEVELOPER_DIR=/Library/Developer/CommandLineTools
fi
export CLANG_MODULE_CACHE_PATH="$PROJECT_DIR/.build/clang-cache"
export SWIFT_MODULECACHE_PATH="$PROJECT_DIR/.build/swift-cache"
mkdir -p "$PROJECT_DIR/.build/cache/configuration" "$PROJECT_DIR/.build/cache/security"
BUILD_ARGS=(--disable-sandbox --build-system native --cache-path "$PROJECT_DIR/.build/cache"
    --config-path "$PROJECT_DIR/.build/cache/configuration" --security-path "$PROJECT_DIR/.build/cache/security")
XCODE_DIR="$(/usr/bin/xcode-select -p)"
MACRO_PLUGINS_DIR="$XCODE_DIR/Platforms/MacOSX.platform/Developer/usr/lib/swift/host/plugins"
if [ ! -d "$MACRO_PLUGINS_DIR" ]; then
    MACRO_PLUGINS_DIR="/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/usr/lib/swift/host/plugins"
fi
if [ -d "$MACRO_PLUGINS_DIR" ]; then
    BUILD_ARGS+=(-Xswiftc -plugin-path -Xswiftc "$MACRO_PLUGINS_DIR")
fi

swift build -c release "${BUILD_ARGS[@]}"
BIN_DIR="$(swift build -c release --show-bin-path "${BUILD_ARGS[@]}")"
STAGING_DIR="$(mktemp -d "${TMPDIR:-/tmp}/atempause-build.XXXXXX")"
trap 'rm -rf "$STAGING_DIR"' EXIT
APP_DIR="$STAGING_DIR/Atempause.app"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$BIN_DIR/Atempause" "$APP_DIR/Contents/MacOS/Atempause"
cp Resources/Info.plist "$APP_DIR/Contents/Info.plist"
swift scripts/make-icon.swift "$APP_DIR/Contents/Resources/AppIcon.icns"
# Synced Documents folders can attach Finder metadata to newly created bundles.
# Remove only metadata forbidden by codesign from this generated build artifact.
xattr -dr com.apple.FinderInfo "$APP_DIR" 2>/dev/null || true
xattr -dr com.apple.ResourceFork "$APP_DIR" 2>/dev/null || true
codesign --force --sign - "$APP_DIR"
codesign --verify --strict "$APP_DIR"
mkdir -p "$PROJECT_DIR/dist"
ditto --norsrc "$APP_DIR" "$PROJECT_DIR/dist/Atempause.app"
# Package the pristine signed bundle before cloud providers can attach metadata.
ditto -c -k --keepParent --norsrc "$APP_DIR" "$PROJECT_DIR/dist/Atempause.zip"
printf 'Fertig: %s\n' "$PROJECT_DIR/dist/Atempause.app"
printf 'Paket: %s\n' "$PROJECT_DIR/dist/Atempause.zip"
