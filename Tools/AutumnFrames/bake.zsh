#!/bin/zsh
# Rebuild an autumn portrait and its 60 Hz motion.
set -euo pipefail
cd "${0:A:h}/../.."
look="$1"
shift
flags=()
width=720
height=1280
fps=24
outWidth=400
case "$look" in
    1) name=AcornSwap; title=橡果换烤薯; sourceName=swap2.mp4; intervals=240 ;;
    2) name=AutumnBook; title=抱书看猫咪; sourceName=动作2.mp4; intervals=192; flags=(--book) ;;
    3) name=AutumnPotato; title=烤红薯与枫叶; sourceName=夏目与猫咪老师_烤红薯_0-8s.mp4
       width=1280; height=720; fps=30; intervals=239; flags=(--potato) ;;
    4) name=AutumnLeaves; title=猫咪追枫叶; sourceName=夏目与猫咪老师_秋风落叶_0-8s.mp4
       width=1280; height=720; fps=30; intervals=239; flags=(--leaves); outWidth=512 ;;
    *) exit 1 ;;
esac
input="${1:-动作试片/$title/素材/$sourceName}"
job="$(mktemp -d "${TMPDIR:-/tmp}/natsume-autumn.XXXXXX")"
trap 'rm -rf -- "$job"' EXIT
cache=/tmp/natsume-swift-cache
mkdir -p "$cache" Assets/Motions/Autumn
for stage in Decode MotionMap; do
    swiftc -O -module-cache-path "$cache" "Tools/WatermelonGuard/$stage.swift" -o "$job/$stage"
done
clang++ -std=c++17 -O3 -lcompression "Tools/$name/Bake.cpp" -o "$job/bake"
cp Tools/AutumnFrames/Portrait.swift "$job/main.swift"
swiftc -O -module-cache-path "$cache" Sources/MotionFrames.swift "$job/main.swift" -o "$job/portrait"
"$job/Decode" "$input" "$job/source" | tee "$job/decode.log"
grep -Fq "($width.0, $height.0) $fps.0 " "$job/decode.log" &&
    [[ $(stat -f %z "$job/source") == $((width * height * 4 * (intervals + 1))) ]] || {
        echo "请使用 $width × $height、$fps 帧/秒、共 $((intervals + 1)) 帧的 $sourceName" >&2
        exit 1
    }
"$job/MotionMap" "$job/source" "$job/flow" "$intervals" "$width" "$height"
"$job/bake" "$job/source" "$job/flow" "$job/$name.lzfse" "$job/frames"
if [[ -n "${2:-}" ]]; then
    swiftc -O -module-cache-path "$cache" Tools/AppleFestival/Movie.swift -o "$job/write"
    "$job/portrait" "$job/frames" "$job/idle.png" "${flags[@]}" --white |
        "$job/write" "$outWidth" 60 "$job/preview.mp4" 488 $(($(stat -f %z "$job/frames") / (outWidth * 488 * 4))) RGBA
    cp "$job/preview.mp4" "$2"
else
    "$job/portrait" "$job/frames" "$job/idle.png" "${flags[@]}"
fi
cp "$job/idle.png" "Assets/Looks/autumn-$look.png"
cp "$job/$name.lzfse" Assets/Motions/Autumn/
