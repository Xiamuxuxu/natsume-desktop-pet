// Preserve every supplied exposure once at its original 24 fps.
#include <algorithm>
#include <array>
#include <cmath>
#include <compression.h>
#include <cstdio>
#include <cstdint>
#include <vector>
using namespace std;
constexpr int W=1280,H=720,N=W*H,w=912,h=512,frameCount=121;
using Pixel=array<uint8_t,4>;
using V=float __attribute__((ext_vector_type(2)));
using Color=float __attribute__((ext_vector_type(4)));
static Pixel raw[N],frame[N],tile[w*h];
static int area[N],pending[N];
static uint8_t paper[N];
static float ramp(float x){return clamp(x,0.f,1.f);}
static float ease(float x){x=ramp(x);return x*x*(3-2*x);}
static void integral(int val){
    for(int y=0;y<H;y++){
        int s=0;
        for(int i=y*W;i<(y+1)*W;i++)area[i]=(s+=paper[i]==val)+(y?area[i-W]:0);
    }
}
static int box(int i,int r){
    return area[i+r*W+r]-area[i+r*W-r-1]-area[i-(r+1)*W+r]+area[i-(r+1)*W-r-1];
}
// Head centre, body centre and radii, in half-resolution source coordinates
// relative to (630,160). Ground leaves are outside the interactive silhouette.
struct Pose {int frame; V head,body,radius;};
constexpr Pose keys[]={
 {0,{142,130},{190,142},{45,28}}, {12,{139,123},{187,141},{45,30}},
 {13,{138,96},{183,133},{42,36}}, {14,{137,94},{180,133},{43,36}},
 {15,{130,89},{170,135},{50,39}}, {16,{124,69},{157,122},{48,48}},
 {18,{124,69},{157,122},{48,48}}, {19,{98,87},{138,104},{39,38}},
 {21,{92,88},{135,104},{39,38}}, {22,{79,135},{124,121},{42,39}},
 {24,{79,135},{124,121},{42,39}}, {25,{81,148},{123,133},{36,36}},
 {28,{81,148},{123,133},{36,36}}, {29,{83,147},{124,137},{35,30}},
 {36,{86,146},{125,144},{36,27}}, {37,{89,135},{125,144},{36,27}}, {39,{89,135},{125,144},{36,27}}, {40,{93,120},{128,144},{37,29}},
 {42,{93,120},{128,144},{37,29}}, {43,{96,103},{130,141},{36,32}},
 {45,{96,103},{130,141},{36,33}}, {46,{99,89},{133,138},{36,39}},
 {90,{99,89},{133,138},{36,39}}, {91,{92,95},{131,138},{36,39}}, {93,{92,95},{133,138},{36,39}}, {94,{76,110},{120,141},{39,32}},
 {96,{76,110},{120,141},{39,32}}, {97,{63,130},{111,147},{45,30}}, {99,{63,130},{111,147},{45,30}},
 {100,{55,147},{104,150},{45,29}}, {102,{55,147},{104,150},{45,29}},
 {103,{49,157},{101,151},{46,29}}, {120,{49,157},{101,151},{46,29}}
};
static Pose at(float t){
    auto k=keys;
    while(k[1].frame<t)++k;
    float u=ramp((t-k->frame)/(k[1].frame-k->frame));
    return {int(t), k->head+(k[1].head-k->head)*u,k->body+(k[1].body-k->body)*u,
            k->radius+(k[1].radius-k->radius)*u};
}
static void matte(Pixel *dest,int frame){
    // Close thin breaks in the ink before flooding the pale paper, then
    // restore the original edge. The white coat and paws stay opaque.
    for(int i=0;i<N;i++){
        auto [b,g,r,a]=raw[i];
        paper[i]=g<((frame==17 || frame==18 || (frame>=22 && frame<=24)) && i%W>652 ? 215:185) || r-b>73 || b<148;
    }
    auto cat=at(frame);
    int radius=(frame==17 || frame==18 || (frame>=22 && frame<=24))?5:2;
    // The chest outline breaks at takeoff. Close only the flood barrier.
    if(frame==17 || frame==18)for(int y=362;y<=437;y++)
        paper[y*W+846+(y-362)/10]=1;
    integral(1);
    int tail=0;
    auto add=[&](int i){if(!paper[i]){paper[i]=2;pending[tail++]=i;}};
    for(int y=0;y<H;y++)for(int x=0;x<W;x++){
        int i=y*W+x;
        if(x>8 && y>8 && x<W-8 && y<H-8 && box(i,radius))paper[i]=1;
        if(!x || !y || x==W-1 || y==H-1)add(i);
    }
    for(int j=0;j<tail;j++){
        int i=pending[j];
        if(i>=W)add(i-W);
        if(i<N-W)add(i+W);
        if(i%W)add(i-1);
        if(i%W<W-1)add(i+1);
    }
    integral(2);
    for(int y=0;y<H;y++)for(int x=0;x<W;x++){
        int i=y*W+x;
        auto [b,g,r,a]=raw[i];
        if(x<190 || x>=1210 || y>=623){dest[i]={};continue;}
        bool open=y<9 || box(i,radius);
        V p={(x-630)*.5f,(y-160)*.5f};
        auto near=[&](V center,V radius){
            V q=(p-center)/radius;
            return q.x*q.x+q.y*q.y<1;
        };
        bool coat=near(cat.head,V{42,45}) || near(cat.body,cat.radius+12) || near((cat.head+cat.body)*.5f,V{45,52});
        
        if(frame>=19 && frame<=21 && y>378 && y<505 && x>=748 && x<883)coat=true;
        if(frame>=40 && x>(frame<94?720:668) && x<936 && y>345 && y<526)coat=true;
        if(frame>=22 && frame<=24 && x>743 && x<962 && y>340 && y<527)coat=true;
        if(x>540 && !coat)open=true;
        if(frame>=16 && frame<=18 && y>=363 && y<438 && x>=854 && x<880)open=false;
        if(x<646 && (y>400 || (x<345 && y>295)) && b>174 && g>172)open=true;
        if(x<646 && y>505 && g>154 && b>135)open=true;
        if(!coat && x>541 && y>430 && g>177 && r-b<58)open=true;
        int alpha=open?clamp((242-min({int(r),int(g),int(b)}))*255/157,0,255):255;
        if(open && g>149 && y>442 && r-b<59)alpha=min(alpha,clamp((181-g)*255/47,0,255));
        float fade=ease((y-1)/22.f);
        auto channel=[&](int k){return uint8_t(max(0,k+alpha-255)*fade+.5f);};
        dest[i]={channel(r),channel(g),channel(b),uint8_t(alpha*fade+.5f)};
    }
}
static Color pixel(Pixel p){return {float(p[0]),float(p[1]),float(p[2]),float(p[3])};}
static Color sample(const Pixel *p,V pt){
    if(pt.x<0 || pt.y<0 || pt.x>=W-1 || pt.y>=H-1)return {};
    int i=int(pt.y)*W+int(pt.x);
    float x=pt.x-int(pt.x),y=pt.y-int(pt.y);
    return (pixel(p[i])*(1-x)+pixel(p[i+1])*x)*(1-y)
          +(pixel(p[i+W])*(1-x)+pixel(p[i+W+1])*x)*y;
}
constexpr float step=1.25f,ox=130,oy=-14;
static uint16_t spans[h][3];
// Use the tracked spans as a search region. Clip them to the actual
// white or grey fur so the bordering orange leaves pass through.
static void trimSpans(){
    for(int y=0;y<h;y++){
        int lo=spans[y][1],hi=spans[y][2];
        if(lo>hi)continue;
        auto fur=[&](int x){
            auto [r,g,b,a]=tile[y*w+x];
            return a>175 && b>91 && int(r)-b<62 && int(g)-b<40;
        };
        while(lo<=hi && !fur(lo))lo++;
        while(hi>=lo && !fur(hi))hi--;
        if(lo>hi){spans[y][1]=w;spans[y][2]=0;}
        else {spans[y][1]=lo-2;spans[y][2]=hi+2;}
    }
}
static void render(int i){
    auto cat=at(i);
    for(int y=0;y<h;y++){
        float sy=oy+(y+.5f)*step-.5f;
        float left=1280,right=0;
        auto ellipse=[&](V center,V r){
            float dy=((sy-160)/2-center.y)/r.y;
            if(abs(dy)>1)return;
            float x=630+center.x*2,dx=2*r.x*sqrt(1-dy*dy);
            left=min(left,x-dx);right=max(right,x+dx);
        };
        ellipse(cat.head,V{33,33});ellipse(cat.body,cat.radius);
        ellipse((cat.head+cat.body)*.5f,V{27,26});
        auto screen=[](float x){return uint16_t(clamp(int((x-ox)/step),0,w));};
        spans[y][0]=screen(sy<403?526:481);
        spans[y][1]=screen(left); spans[y][2]=screen(right);
        for(int x=0;x<w;x++){
            V p={ox+(x+.5f)*step-.5f,sy};
            auto &dst=tile[y*w+x];
            if(sy<1 || sy>623 || p.x<190 || p.x>=1210){dst={};continue;}
            auto c=sample(frame,p);
            dst=__builtin_bit_cast(Pixel,__builtin_convertvector(c+.5f,unsigned char __attribute__((ext_vector_type(4)))));
        }
    }
}
int main(int argc,char**argv){
    if(argc!=5)return 1;
    auto src=fopen(argv[1],"rb"),out=fopen(argv[2],"wb"),
         hits=fopen(argv[3],"wb"),preview=fopen(argv[4],"wb");
    if(!src||!out||!hits||!preview)return 2;
    uint32_t hdr[]={w,h,frameCount,24},offsets[frameCount+1]={};
    fwrite(hdr,sizeof hdr,1,out);fwrite(offsets,sizeof offsets,1,out);
    vector<uint8_t> work(compression_encode_scratch_buffer_size(COMPRESSION_LZFSE)),z(sizeof tile+8192);
    for(int i=0;i<frameCount;i++){
        if(fread(raw,sizeof raw,1,src)!=1)return 4;
        matte(frame,i);
        render(i);
        trimSpans();
        if(fwrite(tile,sizeof tile,1,preview)!=1||fwrite(spans,sizeof spans,1,hits)!=1)return 6;
        offsets[i]=ftell(out);
        auto len=compression_encode_buffer(z.data(),z.size(),(uint8_t*)tile,sizeof tile,work.data(),COMPRESSION_LZFSE);
        if(!len||fwrite(z.data(),1,len,out)!=len)return 7;
    }
    offsets[frameCount]=ftell(out);
    if(!offsets[frameCount-1]||fseek(out,sizeof hdr,SEEK_SET)||fwrite(offsets,sizeof offsets,1,out)!=1)return 8;
    return fclose(out)||fclose(hits)||fclose(preview);
}
