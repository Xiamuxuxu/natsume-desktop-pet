// Shared BGRA input and premultiplied RGBA desktop surfaces.
#include <algorithm>
#include <array>
#include <cmath>
#include <compression.h>
#include <cstdio>
#include <cstdint>
#include <vector>
using namespace std;
using Pixel = array<uint8_t,4>;
using V = float __attribute__((ext_vector_type(2)));
using Color = float __attribute__((ext_vector_type(4)));
using Flow = short __attribute__((ext_vector_type(2)));
constexpr int N=W*H;
constexpr int h=488, n=w*h;
// Portrait masters include the closing exposure, the 30 fps edit does not.
constexpr int last=(sourceCount-(sourceFPS==24 ? 1 : 0))*60/sourceFPS, total=last+48;
static Pixel raw[N], frames[2][N], first[n], tile[n], endFrame[n];
static Flow flow[2][N/4];
static uint8_t paper[N];
static int pending[N];
