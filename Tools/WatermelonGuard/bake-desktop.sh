#!/bin/zsh
# Master the new 193-exposure opening followed by the registered 0.74 footage.
set -euo pipefail
cd "${0:A:h}/../.."
story="动作试片/西瓜护卫战"
input="${1:-$story/直接使用新版/素材/西瓜.mp4}"
old="$story/原片握扇版"
previous="$old/西瓜-原片握扇.mp4"
job="$(mktemp -d "${TMPDIR:-/tmp}/watermelon-video.XXXXXX")"
trap 'rm -rf -- "$job"' EXIT
src=Tools/WatermelonGuard
for stage in Decode MotionMap; do
    swiftc -O -module-cache-path /tmp/natsume-swift-cache "$src/$stage.swift" -o "$job/$stage"
done
clang++ -std=c++17 -O3 -lcompression "$src/VideoFrames.cpp" -o "$job/pack"
"$job/Decode" "$input" "$job/source"
"$job/Decode" "$previous" "$job/previous"
frameBytes=$((1280*720*4))
[[ $(stat -f %z "$job/source") == $((frameBytes*193)) &&
   $(stat -f %z "$job/previous") == $((frameBytes*1026)) ]] || {
    echo "请使用配套的 193 帧新片和 1026 帧旧版成片" >&2
    exit 1
}
"$job/MotionMap" "$job/source" "$job/flow" 192
dd if="$job/source" bs=$frameBytes skip=192 count=1 > "$job/ends"
dd if="$job/previous" bs=$frameBytes skip=314 count=1 >> "$job/ends"
"$job/MotionMap" "$job/ends" "$job/transition" 1
"$job/pack" "$job/source" "$job/previous" "$job/flow" "$job/transition" \
    "$old/素材"/WatermelonGuard.{lzfse,hit} "$job/frames" \
    "$job/WatermelonGuard.lzfse" "$job/WatermelonGuard.hit"
if [[ -n "${2:-}" ]]; then
    swiftc -O -module-cache-path /tmp/natsume-swift-cache Tools/AppleFestival/Movie.swift -o "$job/write"
    swiftc -O -module-cache-path /tmp/natsume-swift-cache "$src/RetimedAudio.swift" -o "$job/sync"
    "$job/write" 1280 60 "$job/silent.mp4" 720 1026 < "$job/frames"
    "$job/sync" "$input" "$previous" "$job/silent.mp4" "$2"
fi
cp "$job"/WatermelonGuard.{lzfse,hit} Assets/Motions/Summer/
