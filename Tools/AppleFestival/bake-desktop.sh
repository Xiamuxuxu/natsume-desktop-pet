#!/bin/zsh
# Regenerate the third summer outfit and seekable transparent film from the supplied art.
set -euo pipefail
cd "${0:A:h}/../.."
runtime="$HOME/.cache/codex-runtimes/codex-primary-runtime/dependencies/node"
if [[ -x "$runtime/bin/node" ]]; then
    export NODE_PATH="$runtime/node_modules${NODE_PATH:+:$NODE_PATH}"
    export PATH="$runtime/bin:$PATH"
fi
dir=Tools/AppleFestival
export JOB="$(mktemp -d "${TMPDIR:-/tmp}/natsu-apple.XXXXXX")"
trap 'rm -rf -- "$JOB"' EXIT
node -e 'require("sharp")(process.argv[1]).removeAlpha().raw().toBuffer().then(data=>process.stdout.write(data))' "动作试片/夏日祭苹果糖/水彩烟花版/首帧.png" > "$JOB/source.rgb"
clang++ -O3 -std=c++17 -lcompression "$dir/DesktopFrames.cpp" -o "$JOB/pack"
clang++ -O3 -ffast-math -std=c++17 -fblocks -DFESTIVAL_BLOOMS "$dir/Original/Festival.cpp" -o "$JOB/blooms"
"$JOB/blooms" "$JOB/source.rgb" "$JOB" | "$JOB/pack" "$JOB/AppleFestival.lzfse" "$JOB/first.rgba"
node "$dir/portrait.cjs"
cp "$JOB/summer-3.png" Assets/Looks/
cp "$JOB/AppleFestival.lzfse" Assets/Motions/Summer/
