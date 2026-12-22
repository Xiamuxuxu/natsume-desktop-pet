// 720 x 960 BGRA from WatermelonGuard/Decode.swift.
#include <algorithm>
#include <array>
#include <cmath>
#include <compression.h>
#include <cstdio>
#include <cstdint>
#include <vector>
using namespace std;
constexpr int W=720, H=960, N=W*H, w=W/2, h=H/2, countFrames=193;
using Pixel=array<uint8_t,4>;
static Pixel raw[N], tile[h][w];
static int pending[N];
static uint8_t paper[N];
static uint16_t catSpan[h][2];

// Flood the paper without keying out the white cat, the lamp or the face.
// Keep the warm beam outside the ink boundary so it stays translucent.
static void silhouette(){
    for(int i=0;i<N;i++){
        auto [b,g,r,a]=raw[i];
        int x=i%W,y=i/W;
        bool cheek=y<387 && x>314 && x<523;
        paper[i]=g<184 || b<144 || r-b>(cheek?20:65);
        if(cheek && x>364 && y>230 && y<340)paper[i]=1;
    }
    int tail=0;
    auto visit=[&](int i){
        if(!paper[i]){paper[i]=2;pending[tail++]=i;}
    };
    visit(0);
    // The opening between the knees can be enclosed when the boots cross.
    for(int y=680;y<834;y++)for(int x=343;x<492;x++)
        if(raw[y*W+x][1]>245)visit(y*W+x);
    for(int j=0;j<tail;j++){
        int i=pending[j];
        if(i>=W)visit(i-W);
        if(i<N-W)visit(i+W);
        if(i%W)visit(i-1);
        if(i%W!=W-1)visit(i+1);
    }
}

// Estimate the small head bob from the white cheek between the two scarves.
static void trackCat(){
    int sx=0,sy=0,n=0;
    for(int y=379;y<489;y++)for(int x=413;x<548;x++){
        auto [b,g,r,a]=raw[y*W+x];
        if(b>188 && g>205 && r>209 && r-b<42 && paper[y*W+x]!=2){
            sx+=x;sy+=y;n++;
        }
    }
    float cx=n?float(sx)/n/2:240,cy=n?float(sy)/n/2:218;
    for(int y=0;y<h;y++){
        auto &span=catSpan[y];
        span[0]=w;span[1]=0;
        auto ellipse=[&](float x,float mid,float rx,float ry){
            float t=(y-mid)/ry;
            if(abs(t)>1)return;
            float dx=rx*sqrt(1-t*t);
            span[0]=min<int>(span[0],x-dx);
            span[1]=max<int>(span[1],x+dx);
        };
        ellipse(cx,cy-2,28,27);
        ellipse(cx-14,cy+20,28,15);
        ellipse(cx-36,cy+31,17,19);
        ellipse(cx-52,cy+46,8,8);
    }
}
// Locate the brass rim, then soften the original cone with a smooth falloff.
static float lampX,lampY;
static void trackLamp(){
    int sx=0,sy=0,n=0;
    for(int y=545;y<650;y++)for(int x=200;x<304;x++){
        auto [b,g,r,a]=raw[y*W+x];
        if(g>157 && g<233 && r-b>62 && r>205){sx+=x;sy+=y;n++;}
    }
    lampX=n?float(sx)/n:254;
    lampY=n?float(sy)/n+8:597;
}
static float smooth(float x){x=clamp(x,0.f,1.f);return x*x*(3-2*x);}
// The white centres of three exhalations briefly obscure the cheek.
// Positions are keyed to the original video, before shifting the cycle.
static int breath(int frame,int x,int y){
    struct Key{int frame; float x,y,r,alpha;};
    static constexpr Key keys[]={
        {85,177,179,2,0},{89,166,180,10,222},{95,144,178,14,148},
        {101,120,177,15,97},{111,92,177,15,0},
        {133,184,179,2,0},{136,180,178,10,255},{138,174,175,12,255},
        {141,164,174,13,217},{145,138,170,14,142},{152,106,163,16,101},
        {162,74,159,16,0},
        {192,78,157,15,0}
    };
    static constexpr Key last[]={
        {149,188,180,3,0},{153,183,183,12,255},{156,180,179,16,255},
        {159,175,175,17,255},{162,167,174,17,228},{165,159,178,18,174},
        {172,137,179,20,120},{178,116,176,21,74},{184,105,176,21,0}
    };
    auto sample=[&](const auto &track){
        if(frame<track[0].frame || frame>track[size(track)-1].frame)return 0;
        auto k=track;
        while(k[1].frame<frame)++k;
        float u=float(frame-k->frame)/(k[1].frame-k->frame);
        auto blend=[&](float a,float b){return a+(b-a)*u;};
        float dx=(x*.5f-blend(k->x,k[1].x))*.85f,dy=y*.5f-blend(k->y,k[1].y);
        float r=blend(k->r,k[1].r);
        return int(blend(k->alpha,k[1].alpha)*smooth(2.5f-2*(dx*dx+dy*dy)/(r*r)));
    };
    return max(sample(keys),sample(last));
}
static int opacity(int x,int y,int i,int frame){
    if(paper[i]!=2)return 255;
    auto [b,g,r,a]=raw[i];
    int d=252-min({r,g,b});
    int alpha=clamp((d-6)*2,0,255);
    if(y>810 && g>180)return clamp((d-5)*3,0,147);
    if(y>548 && y<823 && x<300 && g>180){
        float dx=lampX-x,dy=y-lampY;
        float along=.634f*dx+.774f*dy,side=.774f*dx-.634f*dy;
        float cone=smooth((28+.283f*along-abs(side))/(11+.055f*max(0.f,along)))
                  *smooth((along+13)/16)*smooth((220-along)/165);
        if(g>215 && b>=185 && along>18)return int(163*cone);
        alpha=max(alpha,int(163*cone));
    }
    if(frame>=85 && x<410 && y>215 && y<402 && g>191 && r-b<22){
        int sum=0;
        for(int dy=-3;dy<=3;dy++)for(int dx=-3;dx<=3;dx++){
            auto &p=raw[i+dy*W+dx];
            sum+=clamp(254-int(p[1]),0,14);
        }
        alpha=max({alpha,clamp((sum-80)/2,0,170),breath(frame,x,y)});
        if((frame>=135 && frame<=139) || (frame>=152 && frame<=163)){
            if(y>315 && y<380)alpha=max(alpha,int(255*smooth((x-329)/28.f)));
        }

    }
    return alpha;
}
#include "../Winter/Coat.hpp"
#include "../Winter/Loafers.hpp"
static void render(int frame){
    const tailoring::Loafers shoes(2,frame);
    tailoring::weave.update(true,1.f);
    tailoring::prepareFront(2,frame);
    silhouette();
    trackCat();
    trackLamp();
    for(int y=0;y<h;y++)for(int x=0;x<w;x++){
        int rgba[4]={};
        for(int dy=0;dy<2;dy++)for(int dx=0;dx<2;dx++){
            int sx=2*x+dx,sy=2*y+dy,i=sy*W+sx;
            if(sx<8 || sx>=W-8)continue;
            auto [b,g,r,a]=raw[i];
            int alpha=opacity(sx,sy,i,frame);
            if(sy>548 && sy<823 && sx<300 && paper[i]==2 && g>215 && b>=185){
                rgba[0]+=alpha;
                rgba[1]+=alpha*231/255;
                rgba[2]+=alpha*177/255;
                rgba[3]+=alpha;
                continue;
            }
            if(alpha>=240)tailoring::shade(2,sx,sy,r,g,b);
            if(alpha>=240)shoes.draw(sx,sy,r,g,b,alpha);
            rgba[0]+=max(0,r+alpha-255);
            rgba[1]+=max(0,g+alpha-255);
            rgba[2]+=max(0,b+alpha-255);
            rgba[3]+=alpha;
        }
        for(int k=0;k<4;k++)tile[y][x][k]=(rgba[k]+2)/4;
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
        // The source is a walk cycle. End at the planted stance on frame 186.
        if(i==0 && fseek(src,187L*sizeof raw,SEEK_SET))return 3;
        if(i==countFrames-187)rewind(src);
        if(fread(raw,sizeof raw,1,src)!=1)return 4;
        render((i+187)%countFrames);
        if(fwrite(tile,sizeof tile,1,preview)!=1||fwrite(catSpan,sizeof catSpan,1,hits)!=1)return 6;
        offsets[i]=ftell(out);
        auto len=compression_encode_buffer(z.data(),z.size(),(uint8_t*)tile,sizeof tile,work.data(),COMPRESSION_LZFSE);
        if(!len||fwrite(z.data(),1,len,out)!=len)return 7;
    }
    offsets[countFrames]=ftell(out);
    if(fseek(out,sizeof hdr,SEEK_SET)||fwrite(offsets,sizeof offsets,1,out)!=1)return 8;
    return fclose(out)||fclose(hits)||fclose(preview);
}
