#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/../.."
input="${1:-动作试片/扫落叶/素材/扫落叶.mp4}"
job="$(mktemp -d "${TMPDIR:-/tmp}/natsume-sweep.XXXXXX")"
trap 'rm -rf -- "$job"' EXIT
cache=/tmp/natsume-swift-cache
mkdir -p "$cache" Assets/Motions/Autumn
swiftc -O -module-cache-path "$cache" Tools/WatermelonGuard/Decode.swift -o "$job/Decode"
clang++ -std=c++17 -O3 -lcompression Tools/AutumnSweep/Bake.cpp -o "$job/bake"
"$job/Decode" "$input" "$job/src" | tee "$job/metadata"
grep -Fq '(1280.0, 720.0) 24.0 ' "$job/metadata" &&
    [[ $(stat -f %z "$job/src") == $((1280 * 720 * 4 * 121)) ]] || {
    echo '请使用 1280 × 720、24 帧/秒、共 121 帧的扫落叶原片' >&2
    exit 1
}
"$job/bake" "$job/src" "$job/AutumnSweep.lzfse" "$job/AutumnSweep.hit" "$job/frames"
if [[ -n "${2:-}" ]]; then
    cp Tools/AutumnFrames/Portrait.swift "$job/main.swift"
    swiftc -O -module-cache-path "$cache" Sources/MotionFrames.swift "$job/main.swift" -o "$job/portrait"
    swiftc -O -module-cache-path "$cache" Tools/AppleFestival/Movie.swift -o "$job/movie"
    swiftc -O -module-cache-path "$cache" Tools/AutumnSweep/Sync.swift -o "$job/sync"
    "$job/portrait" "$job/frames" "$job/opening.png" --sweep --white |
        "$job/movie" 912 24 "$job/silent.mp4" 512 121 RGBA
    "$job/sync" "$input" "$job/silent.mp4" "$job/preview.mp4"
    cp "$job/preview.mp4" "$2"
fi
cp "$job"/AutumnSweep.{lzfse,hit} Assets/Motions/Autumn/
