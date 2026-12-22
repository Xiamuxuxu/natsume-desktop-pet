// 720-square BGRA input from WatermelonGuard/Decode.swift.
#include <algorithm>
#include <array>
#include <cmath>
#include <compression.h>
#include <cstdint>
#include <cstdio>
#include <vector>
using namespace std;
constexpr int W=720, H=720, N=W*H, w=W/2, h=H/2, countFrames=193;
using Pixel=array<uint8_t,4>;
static Pixel raw[N], tile[h][w];
static int pending[N], integral[H+1][W+1];
static uint8_t outside[N];
static uint16_t catSpan[h][2];

// First close tiny breaks in the ink, flood from the edges of the paper,
// then restore the original edge. The white snow and fur are interior.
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
        int threshold=y>360 && x>240?205:178;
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
    // The cat closes the gap beside the snow figure with its paws.
    if(frame<178)visit(592*W+454);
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
// On the 225-square reference the real cat stays to the right of the
// sculpture. Follow the leading paw as it adds the face and scarf.
static void trackCat(int frame,int y){
    struct Key {int t;float edge, pawX, pawY;};
    static constexpr Key keys[]={
        {0,140,140,166},{12,140,140,166},{22,140,133,158},
        {32,144,144,144},{40,142,142,146},{49,140,134,146},
        {56,138,122,136},{66,138,123,136},{74,137,119,141},
        {90,137,120,143},{98,137,133,151},{106,135,136,168},
        {115,135,133,178},{140,135,133,178},{144,138,138,160},
        {150,140,140,140},{174,140,140,140},{180,138,139,146},
        {186,132,131,162},{192,132,131,162}
    };
    auto k=keys;
    while(k[1].t<frame)++k;
    float u=float(frame-k->t)/(k[1].t-k->t);
    auto mix=[&](float a,float b){return a+(b-a)*u;};
    float row=(y+.5f)*225/w,edge=mix(k->edge,k[1].edge);
    if(row>155)edge=max(edge,142.f);
    if(abs(row-mix(k->pawY,k[1].pawY))<7)edge=min(edge,mix(k->pawX,k[1].pawX));
    catSpan[y][0]=row<92?w:uint16_t(edge*w/225);
    catSpan[y][1]=w-1;
}
// Fill the faint rings of breath with soft white, preserving their original
// outline and fade even where the wisps overlap or touch the face.
struct Puff { int frame; float x,y,r,opacity; };
template<size_t n>
static float mist(const Puff (&keys)[n],int frame,float x,float y){
    if(frame<keys[0].frame || frame>keys[n-1].frame)return 0;
    auto k=keys;
    while(k[1].frame<frame)++k;
    float u=float(frame-k->frame)/(k[1].frame-k->frame);
    auto mix=[&](float a,float b){return a+(b-a)*u;};
    float dx=x-mix(k->x,k[1].x),dy=y-mix(k->y,k[1].y),r=mix(k->r,k[1].r);
    return mix(k->opacity,k[1].opacity)*clamp(1.6f-1.5f*(dx*dx+.85f*dy*dy)/(r*r),0.f,1.f);
}
static float vapour(int frame,int sx,int sy){
    static constexpr Puff a[]={{44,112,89,1,0},{50,121,89,6,187},{55,125,89,8,171},{60,129,89,9,112},{66,132,89,10,0}};
    static constexpr Puff b[]={{108,113,98,1,0},{114,120,99,6,179},{121,126,99,8,181},{130,133,98,9,157},{140,137,97,10,0}};
    static constexpr Puff c[]={{140,107,86,1,0},{147,112,86,6,170},{152,112,74,7,184},{158,122,67,10,182},{167,129,64,12,164},{173,134,63,13,64},{179,139,63,13,0}};
    static constexpr Puff d[]={{155,131,93,1,0},{161,125,87,7,169},{168,120,85,9,153},{174,116,83,10,98},{183,110,80,12,0}};
    static constexpr Puff e[]={{155,180,108,1,0},{161,186,105,7,171},{168,192,103,8,157},{174,197,102,9,76},{179,199,101,10,0}};
    static constexpr Puff f[]={{185,105,84,1,0},{192,111,84,6,173}};
    static constexpr Puff g[]={{188,124,101,1,0},{192,124,97,3,145}};
    float x=sx*210.f/W,y=sy*210.f/W;
    return max({mist(a,frame,x,y),mist(b,frame,x,y),mist(c,frame,x,y),mist(d,frame,x,y),
                mist(e,frame,x,y),mist(f,frame,x,y),mist(g,frame,x,y)});
}
#include "../Winter/Coat.hpp"
#include "../Winter/Loafers.hpp"
static void render(int frame){
    const tailoring::Loafers shoes(4,frame);
    tailoring::weave.update(true,0.8f);
    tailoring::prepareFront(4,frame);
    flood(frame);
    for(int y=0;y<h;y++){
        trackCat(frame,y);
        for(int x=0;x<w;x++){
            int rgba[4]={};
            for(int dy=0;dy<2;dy++)for(int dx=0;dx<2;dx++){
                int sx=2*x+dx,sy=2*y+dy,i=sy*W+sx;
                auto [b,g,r,a]=raw[i];
                int alpha=255;
                if(outside[i]){
                    int d=252-min({r,g,b});
                    alpha=clamp((d-6)*2,0,255);
                    if(sy>596 && g>182)alpha=clamp((d-5)*3,0,145);
                    if(sy>135 && sy<390 && sx>315){
                        int vapourAlpha=vapour(frame,sx,sy);
                        alpha=max({alpha,vapourAlpha,clamp((d-6)*5,0,170)});
                    }
                }
                if(alpha>=240)tailoring::shade(4,sx,sy,r,g,b);
                if(alpha>=240)shoes.draw(sx,sy,r,g,b,alpha);
                rgba[0]+=max(0,r+alpha-255);
                rgba[1]+=max(0,g+alpha-255);
                rgba[2]+=max(0,b+alpha-255);
                rgba[3]+=alpha;
            }
            for(int k=0;k<4;k++)tile[y][x][k]=(rgba[k]+2)/4;
        }
    }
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
