// Input is the unscaled BGRA output from WatermelonGuard/Decode.swift.
#include <algorithm>
#include <array>
#include <cmath>
#include <compression.h>
#include <cstdint>
#include <cstdio>
#include <vector>
using namespace std;

constexpr int W=720, H=960, N=W*H, w=W/2, h=H/2, countFrames=193;
using Pixel=array<uint8_t,4>;
static Pixel raw[N], tile[h][w];
static int pending[N], integral[H+1][W+1];
static uint8_t outside[N];
static uint16_t catSpan[h][2];

// Cat head and lower body centres on a 210 x 280 reference, with the
// lower radius shrinking to zero as the scarf covers the cat's belly.
struct Pose { int frame; float x,y,bx,by,r; };
static Pose pose(int frame) {
    static constexpr Pose keys[]={
        {0,148,204,153,235,23}, {30,148,204,152,235,23},
        {33,149,200,149,235,23}, {36,151,191,148,229,23},
        {38,149,181,147,219,23}, {40,147,170,146,207,23},
        {42,145,158,145,195,23}, {44,141,147,141,185,23},
        {46,137,139,139,177,23}, {48,133,131,135,169,23},
        {51,127,123,130,161,23}, {54,122,119,125,157,23},
        {57,117,119,120,157,23}, {63,110,121,114,159,23},
        {72,110,122,114,159,23}, {81,113,122,117,159,23},
        {96,115,123,119,160,23}, {108,113,123,116,160,23},
        {120,101,121,102,158,22}, {126,101,119,99,156,21},
        {132,102,118,96,153,14}, {138,101,118,94,151,8},
        {144,100,118,93,150,0}, {156,96,118,90,148,0},
        {162,90,119,90,148,0}, {168,87,118,90,148,0},
        {192,81,118,90,148,0}
    };
    auto a=keys;
    while (a[1].frame<frame) ++a;
    float t=float(frame-a->frame)/(a[1].frame-a->frame);
    auto mix=[&](float p,float q){return p+(q-p)*t;};
    return {frame,mix(a->x,a[1].x),mix(a->y,a[1].y),
            mix(a->bx,a[1].bx),mix(a->by,a[1].by),mix(a->r,a[1].r)};
}
static void trackCat(Pose p,int y) {
    auto &span=catSpan[y];
    span[0]=w; span[1]=0;
    auto ellipse=[&](float x,float cy,float rx,float ry){
        if(ry<=0)return;
        float v=((y+.5f)*210/w-cy)/ry;
        if(abs(v)>1)return;
        float dx=rx*sqrt(1-v*v);
        span[0]=min<int>(span[0],(x-dx)*w/210);
        span[1]=max<int>(span[1],(x+dx)*w/210);
    };
    ellipse(p.x,p.y,21,18);
    ellipse(p.bx,p.by,p.r,p.r);
    if(p.r>16)ellipse(p.x,p.y+16,17,10);
}

// Close narrow gaps in the ink for the flood only. The white face, paws,
// and hair highlights inside the contour must stay opaque on dark desktops.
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
static void flood(Pose cat){
    for(int i=0;i<N;i++) outside[i]=raw[i][1]<185 || raw[i][0]<145 || raw[i][2]-raw[i][0]>24;
    // The outline opens briefly at the hem during the lift and where
    // breath crosses the cheek. Seal these areas before the flood.
    if(cat.frame>=100){
        for(int y=345;y<490;y++)for(int x=190;x<470;x++){
            float dx=(x*210.f/W-cat.x)/19,dy=(y*210.f/W-cat.y)/14;
            if(dx*dx+dy*dy<1 || (abs(dx)<1.02f && dy>0 && dy<1.4f))outside[y*W+x]=1;
        }
    }
    if(cat.frame>=36 && cat.frame<=46)
        for(int y=500;y<860;y++)for(int x=355;x<624;x++)
            if(raw[y*W+x][1]<221)outside[y*W+x]=1;
    prefixSum();
    constexpr int radius=2;
    for(int y=radius;y<H-radius;y++)for(int x=radius;x<W-radius;x++)
        outside[y*W+x]=box(x,y,radius)>0;
    int tail=0;
    auto visit=[&](int i){
        if(!outside[i]){outside[i]=2;pending[tail++]=i;}
    };
    visit(0);
    // The reaching arm encloses a triangular patch of background.
    if(cat.frame>=12 && cat.frame<=39){
        for(int y=536;y<int(cat.y*W/210)-70;y++)for(int x=420;x<495;x++)
            if(raw[y*W+x][1]>245)visit(y*W+x);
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
static int contrast(int i){
    auto [b,g,r,a]=raw[i];
    return max(0,252-min({r,g,b}));
}
// The original white vapour has a fine grey outline and a white centre.
// Track its extent separately so it fades even against a dark desktop.
struct Puff {int frame; float x,y,r,opacity;};
static float mist(const Puff *key,int frame,float x,float y,float sign){
    if(frame<key->frame)return 0;
    while(key[1].frame<frame)++key;
    float t=float(frame-key[0].frame)/(key[1].frame-key[0].frame);
    auto mix=[&](float p,float q){return p+(q-p)*t;};
    float r=mix(key->r,key[1].r);
    if(r<.1f)return 0;
    float dx=sign*(x-mix(key->x,key[1].x))/r,dy=(y-mix(key->y,key[1].y))/r;
    float u=(dx-dy)*.5f,v=(dx+dy)*.69f;
    return mix(key->opacity,key[1].opacity)*clamp(1.38f-1.1f*(u*u+v*v),0.f,1.f);
}
static float vapour(int frame,int x,int y){
    static constexpr Puff a[]={{100,143,135,0,0},{104,148,131,6,185},{108,155,122,10,195},
        {116,165,116,13,195},{124,171,109,15,183},{132,174,101,16,143},
        {140,178,94,17,43},{144,178,91,18,0},{192,0,0,0,0}};
    static constexpr Puff b[]={{130,86,125,0,0},{136,79,125,7,185},{144,68,119,11,195},
        {152,58,111,13,195},{160,50,104,14,190},{168,43,98,14,153},
        {176,38,92,16,68},{182,36,89,17,0},{192,0,0,0,0}};
    static constexpr Puff c[]={{146,126,128,0,0},{152,135,122,8,175},{160,147,113,11,184},
        {168,157,106,13,180},{176,164,99,15,141},{183,168,95,16,0},{192,0,0,0,0}};
    static constexpr Puff d[]={{181,81,123,0,0},{185,77,121,6,140},{192,69,112,8,175}};
    float u=x*228.f/W,v=y*228.f/W;
    return max({mist(a,frame,u,v,1),mist(b,frame,u,v,-1),mist(c,frame,u,v,1),mist(d,frame,u,v,-1)});
}
#include "../Winter/Coat.hpp"
#include "../Winter/Loafers.hpp"
static void render(int frame){
    const tailoring::Loafers shoes(1,frame);
    tailoring::weave.update(true,1.f);
    tailoring::prepareFront(1,frame);
    const auto cat=pose(frame);
    flood(cat);
    for(int y=0;y<h;y++){
        trackCat(cat,y);
        for(int x=0;x<w;x++){
            int rgba[4]={};
            for(int dy=0;dy<2;dy++)for(int dx=0;dx<2;dx++){
                int sx=2*x+dx, sy=2*y+dy, i=sy*W+sx;
                auto [b,g,r,a]=raw[i];
                int alpha=255;
                // Keep the portion of the last puff over the scarf opaque,
                // with a feathered transition at the shoulder contour.
                bool shoulder=frame>=150 && frame<=183 && sy>280 && sy<425 && sx>330 && sx<565;
                if(outside[i] || (shoulder && g>195 && r-b<26)){
                    int d=contrast(i);
                    alpha=clamp((d-5)*2,0,255);
                    if(sy>815 && g>183)alpha=clamp((d-3)*3,0,145);
                    if(frame>=100 && sy>130 && sy<455 && sx>16 && sx<W-17){
                        int puff=vapour(frame,sx,sy);
                        alpha=max(alpha,min(163,d*6)+puff*(255-min(163,d*6))/255);
                        if(shoulder){
                            float visible=clamp((sx-440.f)/60,0.f,1.f);
                            alpha=255-(255-alpha)*visible;
                        }
                    }
                }
                // Remove the white backing before area averaging to 2x desktop size.
                if(alpha>=240)tailoring::shade(1,sx,sy,r,g,b);
                // The pale red seen through the last breath is too dilute
                // for the wool mask. Cool that tint without drawing yarn
                // on the vapour, or changing the warm skin above the scarf.
                if(shoulder && g>105 && r>g && g-b<14){
                    float fog=tailoring::smooth((14.f-g+b)/8)*tailoring::smooth((g-105.f)/40);
                    float tint=(r-g)*fog;
                    r=uint8_t(r-.89f*tint+.5f);
                    g=uint8_t(g+.21f*tint+.5f);
                    b=uint8_t(min(255.f,b+.44f*tint+.5f));
                }
                if(alpha>0)shoes.draw(sx,sy,r,g,b,alpha);
                rgba[0]+=max(0,r+alpha-255);
                rgba[1]+=max(0,g+alpha-255);
                rgba[2]+=max(0,b+alpha-255);
                rgba[3]+=alpha;
            }
            for(int k=0;k<4;k++)tile[y][x][k]=(rgba[k]+2)/4;
        }
    }
    // Remove isolated remnants of the old boot trim only in the cuff band.
    for(int y=368;y<414;y++)for(int x=100;x<237;x++){
        if(!tile[y][x][3])continue;
        bool attached=false;
        for(int j=y-1;j<=y+1;j++)
            for(int i=x-2;i<=x+2;i++)
                if(tile[j][i][3]>96 && tile[j][i+1][3]>96 && tile[j][i+2][3]>96)
                    attached=true;
        if(!attached)tile[y][x]={};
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
