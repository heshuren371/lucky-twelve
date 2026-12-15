#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="十二灯三维弹珠台"
APP="$ROOT/$APP_NAME.app"
RELEASE="$ROOT/.build/release"
cd "$ROOT"

swift build -c release --product LuckyTwelve3D

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$RELEASE/LuckyTwelve3D" "$APP/Contents/MacOS/LuckyTwelve3D"
cp -R "$RELEASE/LuckyTwelve_LuckyTwelve3DApp.bundle" "$APP/Contents/Resources/LuckyTwelve_LuckyTwelve3DApp.bundle"
cp "$ROOT/Sources/LuckyTwelve3DApp/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>十二灯三维弹珠台</string>
    <key>CFBundleExecutable</key>
    <string>LuckyTwelve3D</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.heshuren.luckytwelve3d</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>十二灯三维弹珠台</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>2.4</string>
    <key>CFBundleVersion</key>
    <string>7</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.games</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>十二灯三维弹珠台 · 本地娱乐机台</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

printf 'APPL????' > "$APP/Contents/PkgInfo"

/usr/bin/codesign --force --deep --sign - "$APP"
/usr/bin/codesign --verify --deep --strict "$APP"

echo "$APP"