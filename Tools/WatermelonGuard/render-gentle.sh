#!/bin/zsh
set -euo pipefail
scene="Story.cjs"
args=()
name="原画八格版/西瓜护卫战-连贯版.mp4"
if [[ "${1:-}" == "--sheet" ]]; then
    args=(--sheet)
    name="原画八格版/西瓜护卫战-原画直连.mp4"
    shift
elif [[ "${1:-}" == "--original" ]]; then
    scene="Gentle.cjs"
    name="舒缓版/西瓜护卫战-夏日慢摇扇.mp4"
    shift
fi
output="${1:-${0:A:h}/../../动作试片/西瓜护卫战/$name}"
output="${output:a}"
cd "${0:A:h}"
if [[ -e "$output" ]]; then
    echo "已存在同名视频，请指定新的输出路径。" >&2
    exit 1
fi
runtime="$HOME/.cache/codex-runtimes/codex-primary-runtime/dependencies/node"
if [[ -x "$runtime/bin/node" ]]; then
    export NODE_PATH="$runtime/node_modules${NODE_PATH:+:$NODE_PATH}"
    export PATH="$runtime/bin:$PATH"
fi
node -e 'require("sharp");require("@napi-rs/canvas")'
job="$(mktemp -d "${TMPDIR:-/tmp}/watermelon-guard.XXXXXX")"
mkdir -p "${output:h}"
swiftc -O -module-cache-path /tmp/natsume-swift-cache ../AppleFestival/Movie.swift -o "$job/movie"
node "$scene" "${args[@]}" 1440 | "$job/movie" 1440 60 "$job/film.mp4" 1440 576 RGBA
mv -n "$job/film.mp4" "$output"
echo "$output"
