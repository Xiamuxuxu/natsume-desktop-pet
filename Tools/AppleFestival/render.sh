#!/bin/zsh
# Rerender from the project's original second summer illustration.
# Usage: ./render.sh /path/to/new-output.mp4
set -euo pipefail
output="${1:-${0:A:h}/../../动作试片/夏日祭苹果糖/夏日祭苹果糖.mp4}"
output="${output:a}"
cd "${0:A:h}"
if [[ -e "$output" ]]; then
  echo "已存在同名文件，请指定新的输出路径。"
  exit 1
fi
runtime="$HOME/.cache/codex-runtimes/codex-primary-runtime/dependencies/node"
if [[ -x "$runtime/bin/node" ]]; then
  export NODE_PATH="$runtime/node_modules${NODE_PATH:+:$NODE_PATH}"
  export PATH="$runtime/bin:$PATH"
fi
node -e "require('sharp');require('xml-js')"
export JOB="$(mktemp -d "${TMPDIR:-/tmp}/candy.XXXXXX")"
trap 'rm -rf -- "$JOB"' EXIT
clang++ -std=c++17 -ffast-math -O3 wash.cpp -o "$JOB/wash"
swiftc -O -module-cache-path "$JOB/swift-cache" Movie.swift -o "$JOB/movie"
node frames.cjs 1440 60 | "$JOB/movie" 1440 60 "$JOB/render.mp4"
mv -n "$JOB/render.mp4" "$output"

