#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="${1:-release}"
APP_NAME="Meeqat"
OUT_DIR="$ROOT_DIR/build"
APP_BUNDLE="$OUT_DIR/${APP_NAME}.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RES_DIR="$CONTENTS/Resources"

echo "==> Building Meeqat ($CONFIG)..."
CLANG_CACHE="${CLANG_MODULE_CACHE_PATH:-/tmp/meeqat-clang-cache}"
SWIFT_CACHE="${SWIFT_MODULE_CACHE_PATH:-/tmp/meeqat-swift-cache}"
SPM_CACHE="${SPM_CACHE_PATH:-/tmp/meeqat-spm-cache}"

SDK_FLAGS=()
if [ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" ] && ! xcode-select -p 2>/dev/null | grep -q "Xcode.app"; then
  export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
  SDK_FLAGS=(-Xswiftc -sdk -Xswiftc "$SDKROOT")
fi

CLANG_MODULE_CACHE_PATH="$CLANG_CACHE" \
SWIFT_MODULE_CACHE_PATH="$SWIFT_CACHE" \
swift build \
  --package-path "$ROOT_DIR" \
  -c "$CONFIG" \
  --cache-path "$SPM_CACHE" \
  --disable-sandbox \
  "${SDK_FLAGS[@]}" \
  -Xswiftc -module-cache-path -Xswiftc "$CLANG_CACHE" \
  -Xcc "-fmodules-cache-path=$CLANG_CACHE"

BIN_DIR="$(
  CLANG_MODULE_CACHE_PATH="$CLANG_CACHE" \
  SWIFT_MODULE_CACHE_PATH="$SWIFT_CACHE" \
  swift build \
    --package-path "$ROOT_DIR" \
    -c "$CONFIG" \
    --cache-path "$SPM_CACHE" \
    --disable-sandbox \
    "${SDK_FLAGS[@]}" \
    --show-bin-path
)"

echo "==> Assembling ${APP_BUNDLE}..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RES_DIR"

cp "$BIN_DIR/$APP_NAME" "$MACOS_DIR/$APP_NAME"

# Copy SwiftPM resource bundle into Contents/Resources so codesign and MeeqatResources.bundle stay Apple-compliant
if [ -d "$BIN_DIR/Meeqat_MeeqatCore.bundle" ]; then
  cp -R "$BIN_DIR/Meeqat_MeeqatCore.bundle" "$RES_DIR/"
fi

# Generate macOS .icns AppIcon directly
CLANG_MODULE_CACHE_PATH="$CLANG_CACHE" \
SWIFT_MODULE_CACHE_PATH="$SWIFT_CACHE" \
swift -module-cache-path "$CLANG_CACHE" "$ROOT_DIR/scripts/generate_icon.swift" "$RES_DIR/AppIcon.icns"

# Write Info.plist
cat > "$CONTENTS/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>Meeqat</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.meeqat.macos</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Meeqat</string>
    <key>CFBundleDisplayName</key>
    <string>Meeqat</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.24</string>
    <key>CFBundleVersion</key>
    <string>5</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSLocationUsageDescription</key>
    <string>Meeqat uses your location on this Mac to calculate accurate local prayer times and Qibla direction.</string>
    <key>NSCalendarsFullAccessUsageDescription</key>
    <string>Meeqat creates a dedicated local calendar for your synced prayer times.</string>
    <key>NSCalendarsUsageDescription</key>
    <string>Meeqat creates a dedicated local calendar for your synced prayer times.</string>
    <key>NSUserNotificationAlertStyle</key>
    <string>alert</string>
</dict>
</plist>
PLIST

echo "==> Ad-hoc code signing ${APP_BUNDLE}..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "==> Done! App bundle ready at: $APP_BUNDLE"
