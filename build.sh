#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="WattBar"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
MACOS_DIR="$APP_BUNDLE/Contents/MacOS"
RESOURCES_DIR="$APP_BUNDLE/Contents/Resources"

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

SOURCES=(
    "$ROOT_DIR/Sources/PowerMonitor.swift"
    "$ROOT_DIR/Sources/AppDelegate.swift"
    "$ROOT_DIR/Sources/main.swift"
)

COMMON_FLAGS=(
    -Osize
    -parse-as-library
    -framework AppKit
    -framework IOKit
    -framework ServiceManagement
)

# Build universal binary (Apple Silicon + Intel) if both targets succeed; otherwise native arch.
ARM_BIN="$BUILD_DIR/${APP_NAME}-arm64"
X86_BIN="$BUILD_DIR/${APP_NAME}-x86_64"

if swiftc -target arm64-apple-macos13.0 "${COMMON_FLAGS[@]}" "${SOURCES[@]}" -o "$ARM_BIN" 2>/dev/null \
   && swiftc -target x86_64-apple-macos13.0 "${COMMON_FLAGS[@]}" "${SOURCES[@]}" -o "$X86_BIN" 2>/dev/null; then
    lipo -create -output "$MACOS_DIR/$APP_NAME" "$ARM_BIN" "$X86_BIN"
    rm -f "$ARM_BIN" "$X86_BIN"
    echo "Built universal binary (arm64 + x86_64)"
else
    rm -f "$ARM_BIN" "$X86_BIN"
    swiftc "${COMMON_FLAGS[@]}" "${SOURCES[@]}" -o "$MACOS_DIR/$APP_NAME"
    echo "Built native binary"
fi

strip -x "$MACOS_DIR/$APP_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Done: $APP_BUNDLE"
du -sh "$APP_BUNDLE"
file "$MACOS_DIR/$APP_NAME"
