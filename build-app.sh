#!/bin/sh
set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
app_path="$HOME/Applications/ChatGPT Power Menu.app"
contents="$app_path/Contents"
binary="$contents/MacOS/ChatGPTPowerMenu"
resources="$contents/Resources"
helpers="$contents/Helpers"

mkdir -p "$contents/MacOS" "$resources" "$helpers"
swiftc -parse-as-library -O -target "$(uname -m)-apple-macosx13.0" \
  -framework AppKit \
  -framework SwiftUI \
  -o "$binary" \
  "$repo_root/app/ChatGPTPowerMenu.swift"

swiftc -parse-as-library -O -target "$(uname -m)-apple-macosx13.0" \
  -framework AppKit \
  -o "$helpers/CodexPowerMenuMonitor" \
  "$repo_root/app/CodexPowerMenuMonitor.swift"

cat > "$contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>ChatGPTPowerMenu</string>
  <key>CFBundleIdentifier</key>
  <string>local.codex.chatgpt-power-menu</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>ChatGPT Power Menu</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>0.0.2</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
</dict>
</plist>
PLIST

rsync -a --delete "$repo_root/Resources/" "$resources/"

/usr/bin/codesign --force --deep --sign - "$app_path"
printf '%s\n' "Built: $app_path"
printf '%s\n' 'Launch it with: open "$HOME/Applications/ChatGPT Power Menu.app"'
