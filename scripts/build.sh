#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
build_uninstaller() {
    local uninstaller="卸载夏目桌宠.app"
    mkdir -p "$uninstaller/Contents/MacOS"
    swiftc -module-cache-path /tmp/natsume-swift-cache Tools/Uninstaller/*.swift -o "$uninstaller/Contents/MacOS/UninstallNatsume"
    cp Tools/Uninstaller/Info.plist "$uninstaller/Contents/Info.plist"
    codesign --force --sign - "$uninstaller"
    printf '已生成：%s\n' "$uninstaller"
}
if [[ "${1:-}" == "--uninstaller-only" ]]; then
    build_uninstaller
    exit 0
fi
# A clone made without Git LFS contains text pointers instead of animation data.
for asset in Assets/Motions/*/*.lzfse Assets/Stroll/{Flow,Reference047}.lzfse; do
    if [[ ! -s "$asset" ]] || head -c 42 "$asset" | LC_ALL=C grep -aqF 'version https://git-lfs.github.com/spec/v1'; then
        printf '缺少动画资源 %s，请先运行 git lfs pull --include="Assets/**"\n' "$asset" >&2
        exit 1
    fi
done
APP="${NATSUME_BUILD_APP:-夏目桌宠.app}"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" /tmp/natsume-swift-cache
cp Sources/Voice/paraformer.py "$APP/Contents/Resources/"
cp Sources/Voice/close-folder.js "$APP/Contents/Resources/"
touch "$APP/Contents/Resources/listen-once.natsumevoice"
clang -O3 -c Sources/Raster/SpringMotion.c -o /tmp/natsume-swift-cache/SpringMotion.o
clang -O3 -c Sources/Raster/PetWarp.c -o /tmp/natsume-swift-cache/PetWarp.o
swiftc -O -module-cache-path /tmp/natsume-swift-cache -import-objc-header Sources/Raster/PetWarp.h Sources/*.swift Tools/Uninstaller/PetRemoval.swift /tmp/natsume-swift-cache/SpringMotion.o /tmp/natsume-swift-cache/PetWarp.o -o "$APP/Contents/MacOS/Natsume"
mkdir -p "$APP/Contents/Resources/Looks" "$APP/Contents/Resources/Stroll"
stroll=(Assets/Stroll/[0-9][0-9][0-9].png)
[[ ${#stroll[@]} == 240 ]] || { echo "春日散步需要 240 帧" >&2; exit 1; }
cp "${stroll[@]}" "$APP/Contents/Resources/Stroll/"
# Refine the repeated turn drawings and add half frames for sitting down.
cp Assets/Stroll/{Flow,Reference047}.lzfse Assets/Stroll/Inbetweens/*.png "$APP/Contents/Resources/Stroll/"
mkdir -p "$APP/Contents/Resources/Stroll/Steps"
cp Assets/Stroll/Steps/*.png "$APP/Contents/Resources/Stroll/Steps/"
mkdir -p "$APP/Contents/Resources/Stroll/Walk22"
cp Assets/Stroll/Walk22/*.png "$APP/Contents/Resources/Stroll/Walk22/"
mkdir -p "$APP/Contents/Resources/Stroll/Gait"
cp Assets/Stroll/Gait/*.png "$APP/Contents/Resources/Stroll/Gait/"
cp Assets/Looks/{spring,summer,autumn,winter}-{1,2,3,4}.png "$APP/Contents/Resources/Looks/"
mkdir -p "$APP/Contents/Resources/Motions"
cp Assets/Motions/Summer/{AppleFestival.lzfse,WaterSpirit.lzfse,WatermelonGuard.lzfse,WatermelonGuard.hit} "$APP/Contents/Resources/Motions/"
cp Assets/Motions/Winter/{WinterPickup,WinterWalk,WinterSnowball,WinterSnowman,WinterSpirit}.{lzfse,hit} "$APP/Contents/Resources/Motions/"
cp Assets/Motions/Autumn/AutumnSweep.{lzfse,hit} "$APP/Contents/Resources/Motions/"
cp Assets/Motions/Autumn/{AcornSwap,AutumnBook,AutumnPotato,AutumnLeaves}.lzfse "$APP/Contents/Resources/Motions/"
# An in-place update may still have the former separate cat layer.
rm -f "$APP/Contents/Resources/Cats"/{autumn-3,autumn-4,winter-3}.png
rm -f "$APP/Contents/Resources/Motions"/winter-3-{scene,breath}.png
# Drop only the twelve generated panels left by an in-place 0.60 upgrade.
legacy="$APP/Contents/Resources/Motions/WatermelonGuard"
if [[ -d "$legacy" && ! -L "$legacy" ]]; then
    rm -f "$legacy"/{01,02,03,04,05,06,07,08,09,10,11,12}.png
    rmdir "$legacy" 2>/dev/null || true
fi
swiftc -O -module-cache-path /tmp/natsume-swift-cache Tools/SeparateScenery.swift -o /tmp/natsume-swift-cache/SeparateScenery
/tmp/natsume-swift-cache/SeparateScenery "$APP/Contents/Resources"
cp Assets/Scenery/{maple,ginkgo,green-leaf,snow,snowflake}.png "$APP/Contents/Resources/Scenery/"
swiftc -O -module-cache-path /tmp/natsume-swift-cache Tools/PrepareSpringSprites.swift -o /tmp/natsume-swift-cache/PrepareSpringSprites
/tmp/natsume-swift-cache/PrepareSpringSprites Assets/Motions "$APP/Contents/Resources"
clang -O3 -c Tools/SpringTracks.c -o /tmp/natsume-swift-cache/SpringTracks.o
swiftc -O -module-cache-path /tmp/natsume-swift-cache -import-objc-header Tools/SpringTracks.h Sources/{SpritePlay,SpringPose,SpringStride,SpringCat,SpringAtlas}.swift Tools/BakeSpring.swift /tmp/natsume-swift-cache/SpringTracks.o -o /tmp/natsume-swift-cache/BakeSpring
/tmp/natsume-swift-cache/BakeSpring "$APP/Contents/Resources/SpriteActions"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Natsume</string>
<key>CFBundleIdentifier</key><string>local.natsume.desktoppet</string>
<key>CFBundleName</key><string>夏目桌宠</string>
<key>CFBundleVersion</key><string>94</string>
<key>CFBundleShortVersionString</key><string>0.94</string>
<key>NSMicrophoneUsageDescription</key><string>按你的选择听一句或连续听取语音。连续语音中可说「结束」或点「现在关麦」关闭麦克风。</string>
<key>NSAppleEventsUsageDescription</key><string>在你要求关闭文件夹时，请访达关上匹配的文件夹窗口。</string>
<key>NSDesktopFolderUsageDescription</key><string>夏目按你说出的名称查找桌面上的文件、文件夹和快捷方式。</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
if [[ "${1:-}" == "--pet-only" ]]; then
    printf '已生成：%s\n' "$APP"
    exit 0
fi
CALL="呼叫夏目.app"
mkdir -p "$CALL/Contents/MacOS"
swiftc -O -module-cache-path /tmp/natsume-swift-cache Tools/CallNatsume/main.swift -o "$CALL/Contents/MacOS/CallNatsume"
cp Tools/CallNatsume/Info.plist "$CALL/Contents/Info.plist"
codesign --force --sign - "$CALL"
printf '已生成：%s\n' "$APP"
build_uninstaller
