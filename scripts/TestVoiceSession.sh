#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
dir="$(mktemp -d /tmp/natsume-test-voice.XXXXXX)"
app="$dir/VoiceTest.app"
mkdir -p "$app/Contents/MacOS"
cp -cR "${1:-夏目桌宠.app}/Contents/Resources" "$app/Contents/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.natsume.test.voice</string>
<key>CFBundleExecutable</key><string>VoiceTest</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
clang -O3 -c Sources/Raster/PetWarp.c -o "$dir/PetWarp.o"
clang -O3 -c Sources/Raster/SpringMotion.c -o "$dir/SpringMotion.o"
swiftc -D VOICE_TEST -module-cache-path /tmp/natsume-swift-cache \
    -import-objc-header Sources/Raster/PetWarp.h Sources/*.swift Tools/Uninstaller/PetRemoval.swift \
    tests/TestVoiceSession.swift "$dir/PetWarp.o" "$dir/SpringMotion.o" -o "$app/Contents/MacOS/VoiceTest"
"$app/Contents/MacOS/VoiceTest"
