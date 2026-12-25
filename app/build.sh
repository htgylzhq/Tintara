#!/bin/bash
# 生成本机运行用的 Tintara.app，临时签名，未公证。
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release --product Tintara
app=build/Tintara.app/Contents
mkdir -p "$app/MacOS"
cp "$(swift build -c release --show-bin-path)/Tintara" "$app/MacOS/Tintara"
rm -rf "$app/Resources"; mkdir -p "$app/Resources/claude-mod/.claude-plugin"
cp ../claude-mod/README*.md "$app/Resources/claude-mod/"
cp ../claude-mod/.claude-plugin/{plugin,marketplace}.json "$app/Resources/claude-mod/.claude-plugin/"
rsync -a --exclude "*.test.ts" ../claude-mod/hooks "$app/Resources/claude-mod/"
cp ../LICENSE ../THIRD_PARTY_NOTICES.md "$app/Resources/"
cat > "$app/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>dev.tintara.Tintara</string>
<key>CFBundleName</key><string>Tintara</string>
<key>CFBundleExecutable</key><string>Tintara</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.4.6</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>zh-Hans</string><string>ja</string></array>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
codesign --force --sign - build/Tintara.app
