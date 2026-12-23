#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/../build/Siltlog.app"
SDK="$(xcrun --sdk macosx --show-sdk-path)"
CACHE="$ROOT/../build/module-cache"

rm -rf "$APP"
rm -rf "$CACHE"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$CACHE"

if [[ -f "$ROOT/Resources/Siltlog.icns" ]]; then
  cp "$ROOT/Resources/Siltlog.icns" "$APP/Contents/Resources/Siltlog.icns"
fi
if [[ -f "$ROOT/Resources/menu_icon.png" ]]; then
  cp "$ROOT/Resources/menu_icon.png" "$APP/Contents/Resources/menu_icon.png"
fi

SWIFT_FILES=("$ROOT"/Sources/**/*.swift)

swiftc \
  -target x86_64-apple-macos13.0 \
  -sdk "$SDK" \
  -module-cache-path "$CACHE" \
  -O \
  -framework SwiftUI \
  -framework AppKit \
  -framework Carbon \
  -framework AVFoundation \
  "${SWIFT_FILES[@]}" \
  -o "$APP/Contents/MacOS/Siltlog"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>Siltlog</string>
    <key>CFBundleDisplayName</key>
    <string>Siltlog</string>
    <key>CFBundleIdentifier</key>
    <string>com.charseki.siltlog</string>
    <key>CFBundleExecutable</key>
    <string>Siltlog</string>
    <key>CFBundleIconFile</key>
    <string>Siltlog</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.1</string>
    <key>CFBundleVersion</key>
    <string>1.0.1</string>
    <key>NSHumanReadableCopyright</key>
    <string>© 2026 Charseki.Chen</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.education</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
PLIST

echo "构建完成：$APP"

DMG="$ROOT/../build/Siltlog-1.0.1.dmg"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

cp -R "$APP" "$STAGE/Siltlog.app"
ln -s /Applications "$STAGE/Applications"

rm -f "$DMG"
hdiutil create \
  -volname "Siltlog" \
  -srcfolder "$STAGE" \
  -ov \
  -format UDZO \
  "$DMG" >/dev/null

echo "打包完成：$DMG"
