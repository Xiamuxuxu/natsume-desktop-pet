// Snowball fight. Input is 720 x 960 BGRA from WatermelonGuard/Decode.swift.
#include <algorithm>
#include <array>
#include <cmath>
#include <compression.h>
#include <cstdint>
#include <cstdio>
#include <vector>
using namespace std;
constexpr int W=720,H=960,N=W*H,w=W/2,h=H/2,countFrames=193;
using Pixel=array<uint8_t,4>;
static Pixel raw[N],tile[h][w];
static int pending[N],integral[H+1][W+1];
static uint8_t outside[N];
static uint16_t catSpan[h][2];

// Coordinates on a 216 x 288 guide. Track the head separately from the
// torso as the cat leans off the shoulder, throws, then settles down.
struct Pose { int t; float x,y,bx,by; };
static Pose pose(int t){
    static constexpr Pose keys[]={
        {0,172,102,183,128},{15,171,102,182,128},{18,165,96,171,128},
        {22,165,92,169,127},{34,163,93,169,127},{38,159,91,167,124},
        {40,153,93,159,119},{42,135,93,151,110},{44,125,113,146,112},
        {46,120,121,144,119},{48,116,130,140,121},{51,118,136,142,125},
        {64,119,130,141,122},{68,121,124,142,123},{72,122,124,143,125},
        {76,118,133,138,132},{78,111,146,127,148},{80,115,153,116,173},
        {86,116,153,114,176},{89,122,146,114,174},{92,125,139,115,170},
        {98,129,130,114,169},{110,128,130,112,169},{120,127,132,113,169},
        {130,126,133,112,170},{138,124,136,111,172},{145,124,138,111,174},
        {192,124,138,111,174}
    };
    auto k=keys;
    while(k[1].t<t)++k;
    float u=float(t-k->t)/(k[1].t-k->t);
    auto mix=[&](float a,float b){ return a+(b-a)*u; };
    return {t,mix(k->x,k[1].x),mix(k->y,k[1].y),mix(k->bx,k[1].bx),mix(k->by,k[1].by)};
}
static void trackCat(Pose p,int y){
    auto& s=catSpan[y];s[0]=w;s[1]=0;
    auto ellipse=[&](float x,float cy,float rx,float ry){
        float v=((y+.5f)*216/w-cy)/ry;
        if(abs(v)>=1)return;
        float dx=rx*sqrt(1-v*v);
        s[0]=min<int>(s[0],(x-dx)*w/216);
        s[1]=max<int>(s[1],(x+dx)*w/216);
    };
    ellipse(p.x,p.y,19,17);
    ellipse(p.bx,p.by,18,p.t>=80?23:17);
    ellipse((p.x+p.bx)/2,(p.y+p.by)/2,16,14);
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
static uint8_t solid[N];
static void flood(int frame,bool effects){
    constexpr int radius=2;
    for(int y=0;y<H;y++)for(int x=0;x<W;x++){
        int i=y*W+x;
        auto [b,g,r,a]=raw[i];
        int threshold=y>550 && x<325 ? 216 : 193;
        outside[i]=g<threshold || b<145 || r-b>25;
        if(effects && (b-r>16 || (y>535 && r<220) ||
                      (frame>=112 && x<345 && y>300 && y<460 && r-b>7)))outside[i]=1;
    }
    prefixSum();
    for(int y=radius;y<H-radius;y++)for(int x=radius;x<W-radius;x++)
        outside[y*W+x]=box(x,y,radius)>0;
    int tail=0;
    auto visit=[&](int i){
        if(!outside[i]){outside[i]=2;pending[tail++]=i;}
    };
    visit(0);
    // The snow around the boots can enclose the space between the legs.
    if(frame<80 || frame>116) for(int y=719;y<823;y++)for(int x=310;x<500;x++) if(raw[y*W+x][1]>246)visit(y*W+x);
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
struct Key {int t;float x,y,rx,ry,alpha;};
template<size_t n>
static float cloud(const Key (&keys)[n],int t,float x,float y){
    if(t<keys[0].t || t>keys[n-1].t)return 0;
    auto k=keys;
    while(k[1].t<t)++k;
    float u=float(t-k->t)/(k[1].t-k->t);
    auto mix=[&](float a,float b){return a+(b-a)*u;};
    float dx=(x-mix(k->x,k[1].x))/mix(k->rx,k[1].rx);
    float dy=(y-mix(k->y,k[1].y))/mix(k->ry,k[1].ry);
    return mix(k->alpha,k[1].alpha)*clamp(1.65f-1.55f*(dx*dx+dy*dy),0.f,1.f);
}
static int opacity(int t,int i,int x,int y){
    // Fade the very last wisp before the pet holds its resting pose.
    if(t>=188 && x<311 && y>334 && y<417 && raw[i][1]>110){
            float u=x*.3f,v=y*.3f;
            static constexpr Key closing[]={{188,91,117,10,7,175},{190,86,115,11,8,128},{192,83,114,12,9,0}};
            return int(cloud(closing,t,u,v));
        }
    if(solid[i])return 255;
    if(!outside[i]){
        if(y<470 && x<345 && t>=112)return t>=182?min(200,(192-t)*45):clamp(210-(t-126)*7,20,210);
        if(y>525 && t>=81 && t<110)return clamp(238-(t-92)*6,140,238);
        return 225;
    }
    auto [b,g,r,a]=raw[i];
    int d=252-min({r,g,b});
    float u=x*.3f,v=y*.3f;
    int alpha=clamp((d-5)*3,0,255);
    if(y>530 && g>180){
        // Keep the pale blue snow, with a soft edge over the desktop.
        // Smooth near-white JPEG blocks before estimating mist opacity.
        if(t>=5 && t<149 && x>=9 && x<W-9 && y<H-9){
            int level=box(x,y,9)/361;
            float fade=clamp((y-530)/56.f,0.f,1.f)*clamp((149-t)/7.f,0.f,1.f);
            if(t<=78 || t>=121)fade*=clamp((x-316)/70.f,0.f,1.f);
            alpha=max(alpha,int(fade*clamp((level-11)*4,0,205)));
        }
        if(t>=81 && t<=110 && u>86 && u<143 && v>195 && v<256){
            static constexpr Key legs[]={{81,110,225,23,36,0},{88,112,225,24,37,225},
               {98,112,225,26,37,244},{110,112,226,27,38,0}};
            alpha=max(alpha,int(cloud(legs,t,u,v)));
        }
        if(t>=80 && t<=115){
            static constexpr Key mist[]={{80,59,225,8,7,0},{87,62,224,45,20,188},
                {91,86,225,80,26,181},{97,78,219,99,33,147},{105,87,224,111,39,69},{115,90,224,119,43,0}};
            alpha=max(alpha,int(cloud(mist,t,u,v)));
        }
        static constexpr Key snow[]={{79,60,226,10,8,0},{82,59,228,37,16,221},
            {86,60,237,59,26,230},{90,63,240,66,28,226},{98,60,245,66,18,191},
            {109,57,257,61,13,161},{130,57,257,61,13,204},{146,57,257,56,10,0}};
        alpha=max(alpha,int(cloud(snow,t,u,v)));
    }
    if(x<342 && y>252 && y<505 && g>191){
        static constexpr Key puff[]={{113,96,118,3,4,0},{119,90,119,9,7,215},
            {126,78,120,14,11,199},{137,70,120,19,15,185},{146,62,121,19,16,75},
            {154,59,121,20,17,0}};
        static constexpr Key end[]={{185,96,118,3,4,0},{189,89,116,9,7,199},{192,83,114,11,8,184}};
        alpha=max({alpha,int(cloud(puff,t,u,v)),int(cloud(end,t,u,v))});
    }
    return alpha;
}
#include "../Winter/Overcoat.hpp"
static void render(int frame){
    tailoring::weave.update(false,.92f);
    auto coat=tailoring::fit(false,frame);
    flood(frame,false);
    for(int i=0;i<N;i++)solid[i]=!outside[i];
    flood(frame,true);
    // A separate integral image keeps the thin pale trails soft.
    for(int y=0;y<H;y++){
        int sum=0;
        for(int x=0;x<W;x++){
            auto [b,g,r,a]=raw[y*W+x];
            integral[y+1][x+1]=integral[y][x+1]+(sum+=clamp((b-r)*5+250-r,0,90));
        }
    }
    auto cat=pose(frame);
    for(int y=0;y<h;y++){
        trackCat(cat,y);
        for(int x=0;x<w;x++){
            int rgba[4]={};
            for(int dy=0;dy<2;dy++)for(int dx=0;dx<2;dx++){
                int sx=2*x+dx,sy=2*y+dy,i=sy*W+sx;
                auto [b,g,r,a]=raw[i];
                int alpha=opacity(frame,i,sx,sy);
                if(alpha>=240)tailoring::dye(false,coat,sx,sy,r,g,b);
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
