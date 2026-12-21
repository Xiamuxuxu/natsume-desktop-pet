#!/bin/zsh
# Rebuild the watercolor fireworks film from the copy of the supplied first frame.
# With an optional first argument, choose a new output file in any directory.
set -euo pipefail
src="${0:A:h}"
assets="${src}/../../../动作试片/夏日祭苹果糖/水彩烟花版"
out="${1:-$assets/夏日祭苹果糖-水彩烟花版.mp4}"
if [[ -e "$out" ]]; then
  echo "已存在同名文件，请指定新的输出路径。"
  exit 1
fi
runtime="$HOME/.cache/codex-runtimes/codex-primary-runtime/dependencies/node"
if [[ -x "$runtime/bin/node" ]]; then
  export NODE_PATH="$runtime/node_modules${NODE_PATH:+:$NODE_PATH}"
  export PATH="$runtime/bin:$PATH"
fi
JOB="$(mktemp -d "${TMPDIR:-/tmp}/apple-bloom.XXXXXX")"
trap 'rm -rf -- "$JOB"' EXIT
node -e 'require("sharp")(process.argv[1]).removeAlpha().raw().toBuffer().then(data=>process.stdout.write(data))' "$assets/首帧.png" > "$JOB/source.rgb"
clang++ -std=c++17 -fblocks -ffast-math -O3 -DFESTIVAL_BLOOMS "$src/../Original/Festival.cpp" -o "$JOB/film"
sed -e 's/let height=width\*5\/4/let height=width/' -e 's/24_000_000/44_000_000/' "$src/../Movie.swift" > "$JOB/MovieSquare.swift"
swiftc -O -module-cache-path "$JOB/cache" "$JOB/MovieSquare.swift" -o "$JOB/movie"
"$JOB/film" "$JOB/source.rgb" "$JOB" | "$JOB/movie" 2048 60 "$JOB/film.mp4"
mv -n "$JOB/film.mp4" "$out"
