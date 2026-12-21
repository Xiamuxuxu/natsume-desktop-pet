#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/../.."
input="${1:-动作试片/给小雪妖围围巾/素材/随机.mp4}"
job="$(mktemp -d "${TMPDIR:-/tmp}/natsume-spirit.XXXXXX")"
trap 'rm -rf -- "$job"' EXIT
mkdir -p /tmp/natsume-swift-cache Assets/Motions/Winter
swiftc -O -module-cache-path /tmp/natsume-swift-cache Tools/WatermelonGuard/Decode.swift -o "$job/decode"
clang++ -std=c++17 -O3 -lcompression Tools/WinterSpirit/Bake.cpp -o "$job/bake"
"$job/decode" "$input" "$job/src" | tee "$job/metadata"
grep -Fq '(720.0, 960.0) 24.0 ' "$job/metadata" &&
    [[ $(stat -f %z "$job/src") == $((720 * 960 * 4 * 217)) ]] || {
    echo '请使用 720 × 960、24 帧/秒、共 217 帧的给小雪妖围围巾原片' >&2
    exit 1
}
"$job/bake" "$job/src" "$job/WinterSpirit.lzfse" "$job/WinterSpirit.hit" "$job/frames"
cp "$job"/WinterSpirit.{lzfse,hit} Assets/Motions/Winter/
