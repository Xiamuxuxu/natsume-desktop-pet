// 720 x 960 BGRA from WatermelonGuard/Decode.swift. Output is premultiplied RGBA.
#include <algorithm>
#include <array>
#include <cmath>
#include <compression.h>
#include <cstdint>
#include <cstdio>
#include <vector>
using namespace std;
constexpr int W=720,H=960,N=W*H,w=W/2,h=H/2,countFrames=217;
using Pixel=array<uint8_t,4>;
static Pixel raw[N],tile[h][w];
static int pending[N],integral[H+1][W+1];
static uint8_t outside[N];
static uint16_t catSpan[h][2];

// Trace the real cat in 210 x 280 guide coordinates. The spirit remains
// in front of the coat while the cat crosses to the opposite boot.
struct Pose {int t; float x,y,bx,by,tail;};
static Pose pose(int t){
    static constexpr Pose keys[]={
        {0,148,205,150,237,176},{25,149,205,151,237,177},
        {48,147,203,149,236,175},{72,146,201,148,234,174},
        {90,146,201,148,234,175},{110,146,199,146,232,170},
        {132,149,198,148,232,170},{146,146,198,145,232,170},
        {170,143,198,143,232,170},{174,139,201,144,233,172},
        {178,132,206,141,235,171},{181,125,207,136,235,166},
        {184,116,208,127,235,154},{187,111,207,121,235,150},
        {190,106,207,115,235,146},{193,100,207,109,235,140},
        {196,93,207,103,235,134},{199,84,207,96,235,126},
        {202,75,207,85,235,112},{204,71,207,76,235,99},
        {207,68,207,69,235,87},{210,69,206,67,234,48},
        {216,63,202,63,234,43}
    };
    auto k=keys;while(k[1].t<t)++k;
    float u=float(t-k->t)/(k[1].t-k->t);
    auto mix=[&](float a,float b){return a+(b-a)*u;};
    return {t,mix(k->x,k[1].x),mix(k->y,k[1].y),mix(k->bx,k[1].bx),mix(k->by,k[1].by),mix(k->tail,k[1].tail)};
}
static void trackCat(Pose p,int y){
    auto& s=catSpan[y];s[0]=w;s[1]=0;
    auto ellipse=[&](float x,float cy,float rx,float ry){
        float v=((y+.5f)*210/w-cy)/ry;
        if(abs(v)>=1)return;
        float dx=rx*sqrt(1-v*v);
        s[0]=min<int>(s[0],(x-dx)*w/210);
        s[1]=max<int>(s[1],(x+dx)*w/210);
    };
    ellipse(p.x,p.y-2,20,18);
    ellipse(p.x,p.y-12,20,7);
    ellipse(p.bx,p.by,23,24);
    ellipse(p.x,p.y+17,19,12);
    ellipse(p.tail,p.t<174?246:234,6,6);
}
static void prefixSum(){
    for(int y=0;y<H;y++){
        int sum=0;
        for(int x=0;x<W;x++)
            integral[y+1][x+1]=integral[y][x+1]+(sum+=outside[y*W+x]);
    }
}
static int box(int x,int y,int r){
    return integral[y+r+1][x+r+1]-integral[y-r][x+r+1]
         - integral[y+r+1][x-r]+integral[y-r][x-r];
}
static void flood(int frame){
    constexpr int radius=2;
    for(int y=0;y<H;y++)for(int x=0;x<W;x++){
        int i=y*W+x;
        auto [b,g,r,a]=raw[i];
        int threshold=y>635 ? 199 : 181;
        outside[i]=g<threshold || b<145 || r-b>25;
    }
    prefixSum();
    for(int y=radius;y<H-radius;y++)for(int x=radius;x<W-radius;x++)
        outside[y*W+x]=box(x,y,radius)>0;
    int tail=0;
    auto visit=[&](int i){
        if(!outside[i]){outside[i]=2;pending[tail++]=i;}
    };
    visit(0);
    // During the reach, the sleeve and the cat can enclose a wedge of paper.
    if(frame>=41 && frame<=67){
        for(int y=554;y<742;y++)for(int x=120;x<505;x++){
            if(x>189 && x<387)continue;
            if(x>=428 && y>=629)continue;
            if(x>=387 && y>704 && x<417)continue;
            auto [b,g,r,a]=raw[y*W+x];
            if(min({b,g,r})>246)visit(y*W+x);
        }
    }
    for(int j=0;j<tail;j++){
        int i=pending[j];
        if(i>=W)visit(i-W);
        if(i<N-W)visit(i+W);
        if(i%W)visit(i-1);
        if(i%W!=W-1)visit(i+1);
    }
    for(auto &v:outside)v=(v==2);
    prefixSum();
    for(int y=radius;y<H-radius;y++)for(int x=radius;x<W-radius;x++)
        outside[y*W+x]=box(x,y,radius)>0;
}
// Preserve white ice crystals on the cool blue glow. Estimate the glow
// only from background pixels, so the coat does not gain a blue fringe.
static void glow(){
    for(int y=0;y<H;y++){
        int sum=0;
        for(int x=0;x<W;x++){
            int i=y*W+x;
            auto [b,g,r,a]=raw[i];
            integral[y+1][x+1]=integral[y][x+1]+(sum+=outside[i]?clamp(b-r-5,0,105):0);
        }
    }
}
static int opacity(int i,int t,int x,int y){
    if(!outside[i])return 255;
    auto [b,g,r,a]=raw[i];
    int d=252-min({r,g,b});
    int alpha=clamp((d-5)*2,0,255);
    if(y>815 && g>183)alpha=clamp((d-4)*4,0,158);
    if(t>=138 && y>205 && y<793 && x>18 && x<W-19 && g>180 && r-b<8){
        float ice=box(x,y,12)/625.f;
        float core=clamp((ice-8)/32.f,0.f,1.f);
        alpha=max(alpha,int(min(228.f,4.7f*ice+max(0,252-b))));
        if(d<13)alpha=max(alpha,int(226*core));
    }
    // The breath briefly opens the outline of the cheek before drifting away.
    if(t>=195 && y>285 && y<422 && x>152 && x<370 && g>182){
        float u=x*210.f/W,v=y*210.f/W;
        float cx=95-1.48f*(t-195),cy=98+.48f*(t-195);
        float radius=min(9.4f,4.8f+(t-195)*.6f);
        float dx=(u-cx)*.86f,dy=v-cy;
        float cover=clamp(1.9f-1.65f*(dx*dx+dy*dy)/(radius*radius),0.f,1.f);
        alpha=max(alpha,int((t<=205?246:246-6*(t-205))*cover));
        if(t<=211 && v>95 && v<106 && u>76 && u<101){
            float tip=clamp((109-v-abs(u-87)*.36f)*.48f,0.f,1.f);
            alpha=max(alpha,int(255*tip*clamp((u-cx+3)*.5f,0.f,1.f)));
        }
    }
    return alpha;
}
// A few brilliant flake centres are fully white. Keep detached crystals
// below the interaction threshold, including antialiased edges of the ice.
static void detachedFlakes(){
    fill_n(outside,w*h,0);
    int tail=0;
    auto visit=[&](int i){
        if(outside[i] || tile[i/w][i%w][3]<240)return;
        outside[i]=1;
        pending[tail++]=i;
    };
    visit(193*w+180);
    for(int j=0;j<tail;j++){
        int i=pending[j];
        if(i>=w)visit(i-w);
        if(i<w*(h-1))visit(i+w);
        if(i%w)visit(i-1);
        if(i%w!=w-1)visit(i+1);
    }
    for(int y=0;y<300;y++)for(int x=0;x<w;x++){
        auto& p=tile[y][x];
        if(outside[y*w+x] || p[3]<240)continue;
        int alpha=p[3];
        for(auto& c:p)c=(c*234+alpha/2)/alpha;
    }
}
#include "../Winter/Overcoat.hpp"
static void render(int frame){
    tailoring::weave.update(false,.92f);
    auto coat=tailoring::fit(true,frame);
    flood(frame);
    if(frame>=138)glow();
    auto cat=pose(frame);
    for(int y=0;y<h;y++){
        trackCat(cat,y);
        for(int x=0;x<w;x++){
            int rgba[4]={};
            for(int dy=0;dy<2;dy++)for(int dx=0;dx<2;dx++){
                int sx=2*x+dx,sy=2*y+dy,i=sy*W+sx;
                auto [b,g,r,a]=raw[i];
                int alpha=opacity(i,frame,sx,sy);
                if(alpha>=240)tailoring::dye(true,coat,sx,sy,r,g,b);
                rgba[0]+=max(0,r+alpha-255);
                rgba[1]+=max(0,g+alpha-255);
                rgba[2]+=max(0,b+alpha-255);
                rgba[3]+=alpha;
            }
            for(int k=0;k<4;k++)tile[y][x][k]=(rgba[k]+2)/4;
        }
    }
    if(frame>=138)detachedFlakes();
}
int main(int argc,char**argv){
    if(argc!=5)return 1;
    auto src=fopen(argv[1],"rb"),out=fopen(argv[2],"wb"),
         hits=fopen(argv[3],"wb"),preview=fopen(argv[4],"wb");
    if(!src||!out||!hits||!preview)return 2;
    uint32_t hdr[]={w,h,countFrames,24},offsets[countFrames+1]={};
    fwrite(hdr,sizeof hdr,1,out);fwrite(offsets,sizeof offsets,1,out);
    vector<uint8_t> work(compression_encode_scratch_buffer_size(COMPRESSION_LZFSE)),z(sizeof tile+8192);
    for(int i=0;i<countFrames;i++){
        if(fread(raw,sizeof raw,1,src)!=1)return 4;
        render(i);
        if(fwrite(tile,sizeof tile,1,preview)!=1||fwrite(catSpan,sizeof catSpan,1,hits)!=1)return 6;
        offsets[i]=ftell(out);
        auto len=compression_encode_buffer(z.data(),z.size(),(uint8_t*)tile,sizeof tile,work.data(),COMPRESSION_LZFSE);
        if(!len||fwrite(z.data(),1,len,out)!=len)return 7;
    }
    offsets[countFrames]=ftell(out);
    if(fseek(out,sizeof hdr,SEEK_SET)||fwrite(offsets,sizeof offsets,1,out)!=1)return 8;
    return fclose(out)||fclose(hits)||fclose(preview);
}
