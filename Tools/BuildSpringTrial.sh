#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
app="${1:-动作试片/春装四款-第七版}/春装试用.app"
resources="$app/Contents/Resources"
cache="$(mktemp -d /tmp/spring-trial.XXXXXX)"
mkdir -p "$app/Contents/MacOS" "$resources/Looks" "$cache/Looks" /tmp/natsume-swift-cache
cp Assets/Looks/{spring,autumn,winter}-{1,2,3,4}.png "$cache/Looks/"
swiftc -O -module-cache-path /tmp/natsume-swift-cache Tools/SeparateScenery.swift -o "$cache/prepare"
"$cache/prepare" "$cache"
cp Assets/Scenery/{maple,ginkgo,green-leaf,snowflake,snow}.png "$cache/Scenery/"
cp "$cache"/Looks/spring-{1,2,3,4}.png "$resources/Looks/"
cp -R "$cache/Scenery" "$resources/"
clang -O3 -c Sources/Raster/SpringMotion.c -o "$cache/SpringMotion.o"
clang -O3 -c Sources/Raster/PetWarp.c -o "$cache/PetWarp.o"
swiftc -O -D SPRING_TRIAL -module-cache-path /tmp/natsume-swift-cache -import-objc-header Sources/Raster/PetWarp.h \
    Sources/{Natsume,PetAssets,PetMotion,AcornSwap,SummerSequence,SummerActor,MotionFrames,SeasonalStory,Season,SeasonalActions,SeasonalDrift,EyeMotion,EyePair,CatZone,IdleAnimation,IdleTiming,SpritePlay,Spring*,Rest*}.swift \
    Tools/SpringTrial.swift "$cache/PetWarp.o" "$cache/SpringMotion.o" -o "$app/Contents/MacOS/SpringTrial"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>SpringTrial</string>
<key>CFBundleIdentifier</key><string>local.natsume.springtrial</string>
<key>CFBundleName</key><string>春装试用</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
if [ "${2:-}" = "--pat" ]; then
    /usr/libexec/PlistBuddy -c "Add :PreviewPatOnLaunch bool true" "$app/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier local.natsume.springtrial.pat" "$app/Contents/Info.plist"
elif [ "${2:-}" = "--snack" ]; then
    /usr/libexec/PlistBuddy -c "Add :PreviewSnackOnLaunch bool true" "$app/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier local.natsume.springtrial.snack" "$app/Contents/Info.plist"
fi
codesign --force --sign - "$app"
codesign --verify --strict "$app"
