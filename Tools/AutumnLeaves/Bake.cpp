// Keep both rows of fallen leaves on a wider, stationary portrait.
constexpr int w=512, sourceCount=240, top=-4, originX=236, W=1280, H=720, sourceFPS=30;
constexpr float step=1.5f;
#include "../AutumnFrames/Pixels.hpp"
struct Anchor { float up; };
static Anchor camera(float) {return {0};}
static float shift(Anchor,float) {return 0;}
static float mix(float a,float b,float t){return a+(b-a)*clamp(t,0.f,1.f);}
static const Pixel* fixedGround(float x,float y){
    // Flow can extrapolate the falling leaves beyond the top of the footage.
    return (y<2 || x>995 || x<243) ? first : nullptr;
}
static Color leftFringe(const Pixel*,V){return {};}
static bool insideCat(int x,int y) {return x>=171 && x<=209 && y>=299 && y<=422;}

// Small breaks in the cat's ink contour appear when its fur bristles.
// Close only the flood barrier, leaving the painted fur and whiskers intact.
static int area[N];
static void integral(int value) {
    for(int y=0;y<H;y++){
        int sum=0;
        for(int x=0;x<W;x++){
            int i=y*W+x;
            sum+=paper[i]==value;
            area[i]=sum+(y?area[i-W]:0);
        }
    }
}
static int box(int i,int r){
    return area[i+r*W+r]-area[i+r*W-r-1]-area[i-(r+1)*W+r]+area[i-(r+1)*W-r-1];
}
static void matte(Pixel *dst,int frame) {
    // A single wider break appears along the ear as the cat shakes its head.
    auto barrier=[&](int i){return box(i,frame==168 && i/W<540 && i%W<625 ? 3:1);};
    for(int i=0;i<N;i++){
        auto [b,g,r,a]=raw[i];
        int y=i/W;
        bool pigment=y>=625 ? (g<139 || r-b>82 || r-g>53) :
                              (g<190 || r-b>80 || b<148);
        paper[i]=pigment;
    }
    integral(1);
    int tail=0;
    auto visit=[&](int i) {
        if(!paper[i]) {paper[i]=2;pending[tail++]=i;}
    };
    for(int y=0;y<H;y++)for(int x=0;x<W;x++){
        int i=y*W+x;
        if(y>4 && y<H-4 && x>4 && x<W-4 && barrier(i))paper[i]=1;
        if(!y || y==H-1 || !x || x==W-1)visit(i);
    }
    for(int j=0;j<tail;j++) {
        int i=pending[j];
        if(i>=W)visit(i-W);
        if(i<N-W)visit(i+W);
        if(i%W>0)visit(i-1);
        if(i%W<W-1)visit(i+1);
    }
    integral(2);
    for(int y=5;y<H-4;y++)for(int x=244;x<1010;x++){
        int i=y*W+x;
        if(barrier(i))paper[i]=2;
    }
    // White gaps between the legs, under the scarf and next to the book.
    for(int y=276;y<650;y++)for(int x=624;x<930;x++) {
        int i=y*W+x;
        if(raw[i][0]>234 && raw[i][1]>238 &&
           ((x>638 && y>513) || (x>830 && y<423) ||
            (frame>150 && x<691 && y<454))) paper[i]=2;
    }
    for(int i=0;i<N;i++) {
        auto [b,g,r,a]=raw[i];
        int x=i%W,y=i/W;
        bool edge=x && x<W-1 && y && y<H-1 &&
            (paper[i-1]==2 || paper[i+1]==2 || paper[i-W]==2 || paper[i+W]==2);
        int alpha=255;
        if(paper[i]==2 || edge){
            alpha=y>=625 ? (paper[i]==2 ? 0 : clamp((198-g)*3,0,255))
                         : clamp((246-min({int(r),int(g),int(b)}))*255/165,0,255);
        }
        // Soften the entry from outside the source camera and the exit
        // of the solitary ginkgo on the far right, away from the scarf.
        float weight=clamp((y-3)/22.f,0.f,1.f);
        if(frame<=47 && x>941) weight*=clamp((994-x)/45.f,0.f,1.f);
        auto channel=[&](int k){return uint8_t(max(0,k+alpha-255)*weight);};
        dst[i]={channel(r),channel(g),channel(b),uint8_t(alpha*weight)};
    }
}
#include "ShortTail.hpp"
#define AUTUMN_FRAME_FILTER Bobtail::paint
#include "../AutumnFrames/Bake.hpp"
