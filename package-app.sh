#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$SCRIPT_DIR/Info.plist")"
APP_DIR="$SCRIPT_DIR/.build/InfraPulse.app"
ZIP_PATH="$SCRIPT_DIR/.build/InfraPulse-$VERSION.zip"
LAUNCH_AGENT_PATH="$SCRIPT_DIR/.build/com.infrapulse.plist"

SWIFT_MODULECACHE_PATH="${SWIFT_MODULECACHE_PATH:-/private/tmp/aws-login-swift-module-cache}"
CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/private/tmp/aws-login-clang-module-cache}"
export SWIFT_MODULECACHE_PATH CLANG_MODULE_CACHE_PATH

# Some toolchains use one output directory for every architecture, so each gets
# its own scratch path, and SwiftPM is asked where the binary landed.
ARM_BUILD=(swift build -c release --arch arm64 --scratch-path "$SCRIPT_DIR/.build/package-arm64")
INTEL_BUILD=(swift build -c release --arch x86_64 --scratch-path "$SCRIPT_DIR/.build/package-x86_64")
"${ARM_BUILD[@]}"
"${INTEL_BUILD[@]}"
ARM_BUILD_DIR="$("${ARM_BUILD[@]}" --show-bin-path)"
INTEL_BUILD_DIR="$("${INTEL_BUILD[@]}" --show-bin-path)"
rm -rf "$APP_DIR" "$ZIP_PATH"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
lipo -create \
    "$ARM_BUILD_DIR/InfraPulse" \
    "$INTEL_BUILD_DIR/InfraPulse" \
    -output "$APP_DIR/Contents/MacOS/InfraPulse"
cp -R "$ARM_BUILD_DIR/InfraPulse_InfraPulse.bundle" "$APP_DIR/"
cp "$SCRIPT_DIR/Sources/InfraPulse/Resources/darkAppIcon.png" "$APP_DIR/Contents/Resources/"
cp "$SCRIPT_DIR/Info.plist" "$APP_DIR/Contents/Info.plist"
chmod +x "$APP_DIR/Contents/MacOS/InfraPulse"

sed \
    -e "s|__APP_PATH__|/Applications/InfraPulse.app/Contents/MacOS/InfraPulse|g" \
    "$SCRIPT_DIR/com.infrapulse.plist.template" > "$LAUNCH_AGENT_PATH"

ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$ZIP_PATH"
(cd "$SCRIPT_DIR/.build" && zip -q "$ZIP_PATH" "$(basename "$LAUNCH_AGENT_PATH")")
shasum -a 256 "$ZIP_PATH"
echo "$ZIP_PATH"
