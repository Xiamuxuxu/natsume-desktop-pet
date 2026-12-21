#!/bin/zsh
# 非破坏性生成 60 fps 丝滑优化版：动作试片/扫落叶/扫落叶-丝滑优化版.mp4
# 使用原素材 动作试片/扫落叶/素材/扫落叶.mp4 (1280×720, 24fps, 121帧, 5.04s)
# 通过 Apple Vision 双向光流插帧升频至 60fps（302帧），去掉跳跃时的硬切限制，保留原声。
set -euo pipefail
cd "${0:A:h}/../.."

input="${1:-动作试片/扫落叶/素材/扫落叶.mp4}"
output="${2:-动作试片/扫落叶/扫落叶-丝滑优化版.mp4}"

job="$(mktemp -d "${TMPDIR:-/tmp}/natsume-sweep-smooth.XXXXXX")"
trap 'rm -rf -- "$job"' EXIT
cache=/tmp/natsume-swift-cache
mkdir -p "$cache"

cat > "$job/interp60.cpp" << 'EOF'
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdio>
#include <cstdint>
using namespace std;

constexpr int W = 1280, H = 720, N = W * H;
constexpr int srcFrames = 121;
constexpr int outFrames = 302; // 60 fps, ~5.033 s (1:1 match with original audio)

using Pixel = array<uint8_t, 4>; // BGRA
using V = float __attribute__((ext_vector_type(2)));
using Color = float __attribute__((ext_vector_type(4)));
using Flow = short __attribute__((ext_vector_type(2)));

static Pixel frames[2][N];
static Pixel outBuf[N];
static Flow flow[2][N / 4];

static inline float ramp(float x) { return clamp(x, 0.f, 1.f); }
static inline float ease(float x) { x = ramp(x); return x * x * (3.f - 2.f * x); }

static inline Color toColor(Pixel p) {
    return {float(p[0]), float(p[1]), float(p[2]), float(p[3])};
}

static inline Color sample(const Pixel *p, V pt) {
    float cx = clamp(pt.x, 0.f, float(W - 1));
    float cy = clamp(pt.y, 0.f, float(H - 1));
    int x0 = int(cx), y0 = int(cy);
    int x1 = min(x0 + 1, W - 1), y1 = min(y0 + 1, H - 1);
    float fx = cx - x0, fy = cy - y0;
    Color c00 = toColor(p[y0 * W + x0]);
    Color c10 = toColor(p[y0 * W + x1]);
    Color c01 = toColor(p[y1 * W + x0]);
    Color c11 = toColor(p[y1 * W + x1]);
    return (c00 * (1.f - fx) + c10 * fx) * (1.f - fy)
         + (c01 * (1.f - fx) + c11 * fx) * fy;
}

static inline V field(const Flow *p, V pt) {
    float qx = clamp(pt.x * 0.5f - 0.25f, 0.f, float(W / 2 - 2));
    float qy = clamp(pt.y * 0.5f - 0.25f, 0.f, float(H / 2 - 2));
    int x0 = int(qx), y0 = int(qy);
    float fx = qx - x0, fy = qy - y0;
    int i = y0 * (W / 2) + x0;
    auto fv = [&](int k) -> V { return __builtin_convertvector(p[k], V); };
    V res = (fv(i) * (1.f - fx) + fv(i + 1) * fx) * (1.f - fy)
          + (fv(i + W / 2) * (1.f - fx) + fv(i + W / 2 + 1) * fx) * fy;
    return res * V{2.8f / 64.f, 2.45f / 64.f};
}

static void renderInterp(const Pixel *a, const Pixel *b, float u, FILE *out) {
    for (int y = 0; y < H; y++) {
        for (int x = 0; x < W; x++) {
            V p = {float(x), float(y)};
            Color res;
            if (u <= 0.0001f) {
                res = toColor(a[y * W + x]);
            } else if (u >= 0.9999f) {
                res = toColor(b[y * W + x]);
            } else {
                V f = field(flow[0], p);
                V g = field(flow[1], p);
                V d = f * (1.f - u) - g * u;
                V f2 = field(flow[0], p - u * d);
                V g2 = field(flow[1], p + (1.f - u) * d);
                d = f2 * (1.f - u) - g2 * u;

                Color s = sample(a, p - d * u);
                Color e = sample(b, p + d * (1.f - u));

                // 遮挡感知平滑混合（去掉原先猫咪跳跃时硬切的限制）
                float lumaDiff = abs((s[0] + 2.f * s[1] + s[2]) - (e[0] + 2.f * e[1] + e[2])) * 0.25f;
                float flowErr = abs(f2.x + g2.x) + abs(f2.y + g2.y);
                float mismatch = ramp((lumaDiff - 18.f) / 60.f + (flowErr - 4.f) / 16.f);
                float k = u * (1.f - mismatch * 0.45f) + ease(u) * (mismatch * 0.45f);
                res = s * (1.f - k) + e * k;
            }
            outBuf[y * W + x] = {
                uint8_t(clamp(res[0] + 0.5f, 0.f, 255.f)),
                uint8_t(clamp(res[1] + 0.5f, 0.f, 255.f)),
                uint8_t(clamp(res[2] + 0.5f, 0.f, 255.f)),
                255
            };
        }
    }
    fwrite(outBuf, sizeof(outBuf), 1, out);
}

int main(int argc, char **argv) {
    if (argc != 3) return 1;
    FILE *src = fopen(argv[1], "rb");
    FILE *maps = fopen(argv[2], "rb");
    if (!src || !maps) return 2;

    uint32_t ids[srcFrames];
    if (fread(ids, sizeof(ids), 1, maps) != 1) return 3;
    for (int i = 0; i < srcFrames; i++) if (ids[i] != uint32_t(i)) return 3;

    if (fread(frames[0], sizeof(frames[0]), 1, src) != 1) return 4;
    int j = 0;
    for (int i = 1; i < srcFrames; i++) {
        if (fread(frames[i % 2], sizeof(frames[i % 2]), 1, src) != 1) return 5;
        if (fread(flow, sizeof(flow), 1, maps) != 1) return 6;
        while (j < outFrames) {
            float t = j * 24.f / 60.f;
            if (t > float(i)) break;
            float u = clamp(t - float(i - 1), 0.f, 1.f);
            renderInterp(frames[(i - 1) % 2], frames[i % 2], u, stdout);
            if (j % 60 == 0) fprintf(stderr, "插帧进度: %d / %d\n", j, outFrames);
            j++;
        }
    }
    while (j < outFrames) {
        fwrite(frames[(srcFrames - 1) % 2], sizeof(frames[0]), 1, stdout);
        j++;
    }
    fprintf(stderr, "完成: %d 帧\n", j);
    return 0;
}
EOF

cat > "$job/mux.swift" << 'EOF'
import AVFoundation
import Foundation

let videoURL = URL(fileURLWithPath: CommandLine.arguments[1])
let audioSourceURL = URL(fileURLWithPath: CommandLine.arguments[2])
let outURL = URL(fileURLWithPath: CommandLine.arguments[3])

try? FileManager.default.removeItem(at: outURL)

let videoAsset = AVURLAsset(url: videoURL)
let audioAsset = AVURLAsset(url: audioSourceURL)
let comp = AVMutableComposition()

let vTrack = videoAsset.tracks(withMediaType: .video).first!
let vComp = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
try vComp.insertTimeRange(vTrack.timeRange, of: vTrack, at: .zero)

if let aTrack = audioAsset.tracks(withMediaType: .audio).first {
    let aComp = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)!
    let dur = min(vTrack.timeRange.duration, aTrack.timeRange.duration)
    try aComp.insertTimeRange(CMTimeRange(start: .zero, duration: dur), of: aTrack, at: .zero)
}

let export = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetPassthrough)!
export.outputURL = outURL
export.outputFileType = .mp4
let sem = DispatchSemaphore(value: 0)
export.exportAsynchronously { sem.signal() }
sem.wait()
guard export.status == .completed else {
    fatalError("导出失败: \(String(describing: export.error))")
}
let check = AVURLAsset(url: outURL)
let ct = check.tracks(withMediaType: .video).first!
print("已生成:", outURL.path, ct.naturalSize, "\(ct.nominalFrameRate)fps", "\(CMTimeGetSeconds(ct.timeRange.duration))s")
EOF

echo "1/4 编译处理工具..."
swiftc -O -suppress-warnings -module-cache-path "$cache" Tools/WatermelonGuard/Decode.swift -o "$job/Decode"
swiftc -O -suppress-warnings -module-cache-path "$cache" Tools/WatermelonGuard/MotionMap.swift -o "$job/MotionMap"
swiftc -O -suppress-warnings -module-cache-path "$cache" Tools/AppleFestival/Movie.swift -o "$job/Movie"
swiftc -O -suppress-warnings -module-cache-path "$cache" "$job/mux.swift" -o "$job/mux"
clang++ -std=c++17 -O3 "$job/interp60.cpp" -o "$job/interp60"

echo "2/4 解码原素材..."
"$job/Decode" "$input" "$job/src"

echo "3/4 计算 Apple Vision 双向光流..."
"$job/MotionMap" "$job/src" "$job/flow" 120

echo "4/4 渲染 60fps 丝滑帧并合成原声..."
"$job/interp60" "$job/src" "$job/flow" | "$job/Movie" 1280 60 "$job/silent.mp4" 720 302
"$job/mux" "$job/silent.mp4" "$input" "$output"
