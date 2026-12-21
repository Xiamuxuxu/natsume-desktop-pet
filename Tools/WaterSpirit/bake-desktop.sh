#!/bin/zsh
# Rebuild the fourth summer portrait and alpha frames from the editable trial.
set -euo pipefail
cd "${0:A:h}/../.."
runtime="$HOME/.cache/codex-runtimes/codex-primary-runtime/dependencies/node"
if [[ -x "$runtime/bin/node" ]]; then
    export NODE_PATH="$runtime/node_modules${NODE_PATH:+:$NODE_PATH}"
    export PATH="$runtime/bin:$PATH"
fi
job="$(mktemp -d "${TMPDIR:-/tmp}/natsume-water4.XXXXXX")"
trap 'rm -rf -- "$job"' EXIT
unzip -q "动作试片/掌心逗小妖怪/落地鼓脸版/落地鼓脸-制作文件.zip" -d "$job"
(cd "$job"; mkdir final; node checksize.cjs; node movie.cjs movie)
clang++ -std=c++17 -O3 -lcompression Tools/WaterSpirit/DesktopFrames.cpp -o "$job/pack"
"$job/pack" "$job/WaterSpirit.lzfse" "$job/first.rgba" < "$job/final/out.rgba"
node Tools/WaterSpirit/portrait.cjs "$job"
cp "$job/WaterSpirit.lzfse" Assets/Motions/Summer/
cp "$job/summer-4.png" Assets/Looks/
