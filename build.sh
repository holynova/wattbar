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

# Generate AppIcon.icns if missing or script is newer
ICON_ICNS="$ROOT_DIR/Resources/AppIcon.icns"
ICON_SCRIPT="$ROOT_DIR/scripts/generate_icon.swift"
if [ ! -f "$ICON_ICNS" ] || [ "$ICON_SCRIPT" -nt "$ICON_ICNS" ]; then
    ICON_TOOL="$BUILD_DIR/generate_icon"
    ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
    mkdir -p "$ROOT_DIR/assets"
    swiftc -parse-as-library -framework AppKit "$ICON_SCRIPT" -o "$ICON_TOOL"
    "$ICON_TOOL" "$ICONSET_DIR" "$ROOT_DIR/assets/app-icon.png"
    iconutil -c icns "$ICONSET_DIR" -o "$ICON_ICNS"
    rm -rf "$ICON_TOOL" "$ICONSET_DIR"
    echo "Generated $ICON_ICNS"
fi

SOURCES=(
    "$ROOT_DIR/Sources/L10n.swift"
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
cp "$ICON_ICNS" "$RESOURCES_DIR/AppIcon.icns"
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Done: $APP_BUNDLE"
du -sh "$APP_BUNDLE"
file "$MACOS_DIR/$APP_NAME"
