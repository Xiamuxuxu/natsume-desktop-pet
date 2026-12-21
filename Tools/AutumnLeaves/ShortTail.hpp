// In the autumn leaf clip the cat is seated on the left. Work at the
// registered desktop resolution after interpolation, before the idle dissolve.
#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>

namespace Bobtail {
using RGBA = std::array<uint8_t,4>;
using std::clamp;
using std::min;
using std::max;
constexpr int width=512;

// Trace the ink on the hip at eight-pixel intervals, from y=359 to y=439.
// The body leans towards the acorn, fluffs up and then settles back.
struct Pose { int frame; float hip[11]; float lift; };
constexpr Pose track[]={
    {0,   {153,148,144,140,137,136,135,136,137,141,149},0},
    {42,  {153,148,144,141,137,136,135,136,137,141,149},0},
    {80,  {147,143,141,138,136,135,134,135,136,140,147},-1},
    {131, {147,143,141,138,136,135,134,135,136,140,147},-1},
    {175, {142,140,138,136,134,133,133,133,135,139,147},2},
    {232, {142,140,138,136,134,133,133,134,135,139,147},1},
    {295, {143,140,138,136,134,134,133,134,135,139,146},-1},
    {330, {143,140,138,136,134,134,133,134,135,139,147},0},
    {365, {142,139,137,135,134,133,133,134,135,139,147},1},
    {401, {149,145,142,139,136,135,134,135,136,140,148},3},
    {480, {149,145,141,138,136,135,134,135,136,140,148},0}
};
inline float mix(float a,float b,float t) {return a+(b-a)*t;}
inline void paint(RGBA* pixels,int frame) {
    auto key=track;
    while(key[1].frame<frame)++key;
    float u=float(frame-key[0].frame)/(key[1].frame-key[0].frame);
    u=u*u*(3-2*u);
    auto hip=[&](int y){
        float p=clamp((y-359)/8.f,0.f,10.f);
        int i=min(9,int(p));
        auto at=[&](int k){return mix(key[0].hip[k],key[1].hip[k],u);};
        return mix(at(i),at(i+1),p-i);
    };
    // The short white tip moves as a single rounded volume tucked behind
    // the body. Keep its width constant when the cat flicks it.
    float lift=mix(key[0].lift,key[1].lift,u);
    float twitch=std::sin(frame*0.23562f)*std::pow(std::sin(frame*0.03927f),2);
    float cx=hip(413)-1.6f,cy=414-lift-1.7f*twitch;
    // Preserve the painted red maple and yellow ginkgo where they pass
    // in front of the old tail, including the dark outlines of the stems.
    bool leaf[102][90]={};
    bool maple=frame>=224 && frame<=272;
    bool ginkgo=frame>=381 && frame<=419;
    for(int y=349;y<446;y++)for(int x=72;x<hip(y)-1;x++){
        auto [r,g,b,a]=pixels[y*width+x];
        if(a>50 && (r-b>75 || r-g>51 || g-b>54 ||
                    (maple && r-g>=29 && x<120) || (ginkgo && g-b>29 && x<134))){
            for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++)
                leaf[y-347+dy][x-70+dx]=true;
        }
    }
    if(ginkgo)for(int y=429;y<458;y++)for(int x=95;x<133;x++){
        auto &p=pixels[y*width+x];
        if(p[2]>115 && p[0]-p[2]<51)p={};
    }
    for(int y=358;y<=438;y++){
        float contour=hip(y);
        // Refine the trace on the original dark line, ignoring the tuft
        // behind it. This keeps the old orange patch and body shading.
        int m=int(contour+0.5f),best=m;
        for(int x=m-2;x<=m+2;x++){
            auto p=pixels[y*width+x];
            if(p[3]>190 && p[1]<100 &&
               (pixels[y*width+best][3]<190 || p[1]<pixels[y*width+best][1]))best=x;
        }
        if(pixels[y*width+best][3]>190 && pixels[y*width+best][1]<100)
            contour=mix(contour,float(best),.70f);
        for(int x=85;x<contour+0.45f;x++){
            auto& p=pixels[y*width+x];
            auto overlay=p;
            bool keep=leaf[y-347][x-70] && x<contour-1;
            if(ginkgo && y>393 && x>contour-6 && p[1]-p[2]>40)continue;
            if(keep && p[0]-p[2]<54 && p[1]>112)keep=false;
            float dx=x-cx,dy=y-cy;
            float radius=std::sqrt(dx*dx+dy*dy*0.92f);
            float cover=clamp(15.7f-radius,0.f,1.f);
            float fill=clamp(14.1f-radius,0.f,1.f);
            float shade=clamp((dy-4.f+dx*.28f+dx*dx*.013f)/2.3f,0.f,1.f);
            float body=clamp(x-contour+1.38f,0.f,1.f);
            constexpr float ink[]={81,48,33},white[]={255,254,247},shadow[]={234,219,211};
            for(int c=0;c<3;c++){
                float fur=mix(white[c],shadow[c],shade);
                float color=mix(ink[c],fur,fill)*cover;
                p[c]=uint8_t(mix(color,ink[c],body)+.5f);
            }
            p[3]=uint8_t(255*mix(cover,1,body)+.5f);
            if(keep)for(int c=0;c<4;c++)
                p[c]=uint8_t(overlay[c]+(p[c]*(255-overlay[3])+127)/255);
        }
    }
}
}
