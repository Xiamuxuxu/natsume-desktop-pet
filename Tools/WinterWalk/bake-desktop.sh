#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/../.."
input="${1:-动作试片/冬夜散步/素材/natsume_walk_v4.mp4}"
job="$(mktemp -d "${TMPDIR:-/tmp}/natsume-winter-walk.XXXXXX")"
trap 'rm -rf -- "$job"' EXIT
mkdir -p /tmp/natsume-swift-cache Assets/Motions/Winter
swiftc -O -module-cache-path /tmp/natsume-swift-cache Tools/WatermelonGuard/Decode.swift -o "$job/decode"
clang++ -std=c++17 -O3 -lcompression Tools/WinterWalk/Bake.cpp -o "$job/bake"
"$job/decode" "$input" "$job/src" | tee "$job/metadata"
grep -Fq '(720.0, 960.0) 24.0 ' "$job/metadata" &&
    [[ $(stat -f %z "$job/src") == $((720 * 960 * 4 * 193)) ]] || {
    echo '请使用 720 × 960、24 帧/秒、共 193 帧的冬夜散步原片' >&2
    exit 1
}
"$job/bake" "$job/src" "$job/WinterWalk.lzfse" "$job/WinterWalk.hit" "$job/frames"
swiftc -O -module-cache-path /tmp/natsume-swift-cache Sources/MotionFrames.swift Tools/WinterPickup/Portrait.swift -o "$job/portrait"
"$job/portrait" "$job/frames" Assets/Looks/winter-2.png --walk
cp "$job"/WinterWalk.{lzfse,hit} Assets/Motions/Winter/
