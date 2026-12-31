#!/bin/bash
set -euo pipefail

export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="/Applications/FMBPManager.app"

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

echo "[1/5] Compiling NativeBridge.c ..."
xcrun clang -O2 -Wall -Wextra -target x86_64-apple-macosx14.0 \
    -c "$ROOT_DIR/Sources/NativeBridge.c" \
    -o "$BUILD_DIR/NativeBridge.o"

echo "[2/5] Compiling SwiftUI app ..."
xcrun swiftc -O -swift-version 5 \
    -target x86_64-apple-macosx14.0 \
    -import-objc-header "$ROOT_DIR/Sources/NativeBridge.h" \
    "$ROOT_DIR/Sources/Models.swift" \
    "$ROOT_DIR/Sources/SystemCollector.swift" \
    "$ROOT_DIR/Sources/Components.swift" \
    "$ROOT_DIR/Sources/SidebarView.swift" \
    "$ROOT_DIR/Sources/DetailViews.swift" \
    "$ROOT_DIR/Sources/FMBPManagerApp.swift" \
    "$BUILD_DIR/NativeBridge.o" \
    -framework SwiftUI \
    -framework AppKit \
    -framework IOKit \
    -framework Metal \
    -framework Foundation \
    -o "$BUILD_DIR/FMBPManager"

echo "[3/5] Generating AppIcon.icns ..."
ICONSET="$BUILD_DIR/AppIcon.iconset"
mkdir -p "$ICONSET"
if [ -f "$ROOT_DIR/assets/AppIcon-1024.png" ]; then
    cp "$ROOT_DIR/assets/AppIcon-1024.png" "$BUILD_DIR/icon_1024.png"
else
    xcrun swift "$ROOT_DIR/gen_icon.swift" "$BUILD_DIR/icon_1024.png" || true
fi
if [ -f "$BUILD_DIR/icon_1024.png" ]; then
    sips -z 16 16     "$BUILD_DIR/icon_1024.png" --out "$ICONSET/icon_16x16.png" >/dev/null
    sips -z 32 32     "$BUILD_DIR/icon_1024.png" --out "$ICONSET/icon_16x16@2x.png" >/dev/null
    sips -z 32 32     "$BUILD_DIR/icon_1024.png" --out "$ICONSET/icon_32x32.png" >/dev/null
    sips -z 64 64     "$BUILD_DIR/icon_1024.png" --out "$ICONSET/icon_32x32@2x.png" >/dev/null
    sips -z 128 128   "$BUILD_DIR/icon_1024.png" --out "$ICONSET/icon_128x128.png" >/dev/null
    sips -z 256 256   "$BUILD_DIR/icon_1024.png" --out "$ICONSET/icon_128x128@2x.png" >/dev/null
    sips -z 256 256   "$BUILD_DIR/icon_1024.png" --out "$ICONSET/icon_256x256.png" >/dev/null
    sips -z 512 512   "$BUILD_DIR/icon_1024.png" --out "$ICONSET/icon_256x256@2x.png" >/dev/null
    sips -z 512 512   "$BUILD_DIR/icon_1024.png" --out "$ICONSET/icon_512x512.png" >/dev/null
    cp "$BUILD_DIR/icon_1024.png" "$ICONSET/icon_512x512@2x.png"
    iconutil -c icns "$ICONSET" -o "$BUILD_DIR/AppIcon.icns"
else
    echo "  (icon source unavailable, packaging without custom icon)"
fi

echo "[4/5] Assembling $APP_BUNDLE ..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$BUILD_DIR/FMBPManager" "$APP_BUNDLE/Contents/MacOS/FMBPManager"
cp "$ROOT_DIR/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
if [ -f "$BUILD_DIR/AppIcon.icns" ]; then cp "$BUILD_DIR/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"; fi
chmod +x "$APP_BUNDLE/Contents/MacOS/FMBPManager"

echo "[5/5] Ad-hoc codesign & verify ..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "BUILD_AND_SIGN_OK: $APP_BUNDLE"
