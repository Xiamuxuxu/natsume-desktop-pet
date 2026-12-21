// 动作2.mp4. Anchor the two boots and the leaf pile during the slow pan.
constexpr int w=400, sourceCount=193, top=200, originX=-28, W=720, H=1280, sourceFPS=24;
constexpr float step=2;
#include "../AutumnFrames/Pixels.hpp"
struct Anchor {float frame,up;};
static Anchor camera(float time) {return {time,0};}
static float mix(float a,float b,float t){return a+(b-a)*clamp(t,0.f,1.f);}
static float shift(Anchor a,float x) {
    return a.frame*mix(33.f,32.f,(x-240)/300)/192;
}
static const Pixel* fixedGround(float x,float y) {
    return x>669 && y>912 ? endFrame : nullptr;
}
static bool insideCat(int x,int y) {return x>=265 && x<=315 && y>=278 && y<=380;}

// One or two scarf tassels briefly leave the left side of the camera.
// Continue their local slope and taper each clipped strand to a dark tip.
static Color leftFringe(const Pixel *p,V at) {
    if(at.x < -13 || at.y<628 || at.y>768) return {};
    int y=int(at.y+at.x*.72f+.5f);
    if (!p[y*W][3]) return {};
    int lo=y,hi=y;
    while (y-lo<12 && p[(lo-1)*W][3]>95) --lo;
    while (hi-y<12 && p[(hi+1)*W][3]>95) ++hi;
    float length=min(12.f,(hi-lo+1)*.83f);
    float coverage=clamp(length+at.x+0.5f,0.f,1.f);
    float k=clamp((length+at.x)/3,0.f,1.f);
    auto c=p[y*W];
    return Color{mix(80,c[0],k),mix(47,c[1],k),mix(26,c[2],k),255}*(coverage*c[3]/255);
}

static int ink[N],warmth[N];
static uint8_t resting[N];
static Pixel puffs[N];
static int box(const int *s,int i,int r) {
    return s[i+r*W+r]-s[i+r*W-r-1]-s[i-(r+1)*W+r]+s[i-(r+1)*W-r-1];
}
static void matte(Pixel *dst,int frame) {
    // Protect the white coat and the two large puffs of breath with a
    // barrier on the ink, then undo the barrier expansion after flooding.
    for(int y=0;y<H;y++) {
        int sum=0;
        for(int x=0;x<W;x++) {
            int i=y*W+x;
            auto [b,g,r,a]=raw[i];
            bool breath=frame>=149 && frame<=184 && y>694 && y<894 && x>292;
            bool pigment=g<(breath?218:185) || b<151 || r-b>98;
            // White brush strokes cross the green book. The two outer
            // corners and the sweater beneath stay solid throughout.
            if(frame>=46 && frame<=115 && y>=571 && y<=809) {
                int aligned=x-int((192-frame)*0.17f+0.5f);
                if(aligned>=98 && aligned<347 && resting[y*W+aligned]!=2)
                    pigment=true;
            }
            sum+=pigment;
            ink[i]=sum+(y?ink[i-W]:0);
            paper[i]=pigment;
        }
    }
    int size=0;
    auto visit=[&](int i){
        if(paper[i]==0){paper[i]=2;pending[size++]=i;}
    };
    for(int y=0;y<H;y++)for(int x=0;x<W;x++) {
        int i=y*W+x;
        if(x>3 && x<W-3 && y>3 && y<H-3 && box(ink,i,2))paper[i]=1;
        if(!x || x==W-1 || !y || y==H-1)visit(i);
    }
    // The left puff can touch the cardigan and enclose this gap.
    visit(918*W+359);
    for(int j=0;j<size;j++) {
        int i=pending[j];
        if(i>=W)visit(i-W);
        if(i<N-W)visit(i+W);
        if(i%W)visit(i-1);
        if(i%W<W-1)visit(i+1);
    }
    for(int y=0;y<H;y++) {
        int sum=0;
        for(int x=0;x<W;x++) {
            int i=y*W+x;
            sum+=paper[i]==2;
            warmth[i]=sum+(y?warmth[i-W]:0);
        }
    }
    for(int y=4;y<H-3;y++)for(int x=4;x<W-3;x++) {
        int i=y*W+x;
        if(box(warmth,i,2))paper[i]=2;
    }
    // The area between the scarf and the sleeve can close up mid-swing.
    // Clear trapped paper there and in the gap between the trouser legs.
    for(int y=590;y<1080;y++)for(int x=65;x<315;x++) {
        int i=y*W+x;
        if(raw[i][0]>237 && raw[i][1]>241 &&
           ((y>855 && x>153 && x<254) || (y<782 && x<146)))paper[i]=2;
    }
    // Recover the halo from the gold wash, including the nearly white line
    // inside the trail. Ignore chroma bleeding immediately beside the ink.
    for(int y=0;y<H;y++) {
        int sum=0;
        for(int x=0;x<W;x++) {
            int i=y*W+x;
            auto [b,g,r,a]=raw[i];
            if(x>4 && x<W-4 && y>300 && y<900 && paper[i]==2 && !box(ink,i,3))
                sum+=max(0,int(r)-b-5);
            warmth[i]=sum+(y?warmth[i-W]:0);
        }
    }
    // The face is stationary as the steam disperses. Its contours are
    // unobstructed at the end; the full puffs are visible on frame 167.
    if(frame==192)copy_n(paper,N,resting);
    for(int i=0;i<N;i++) {
        int x=i%W,y=i/W;
        auto [b,g,r,a]=raw[i];
        if(frame>=168 && frame<=182 && y>=651 && y<890 && x>=295) {
            int aligned=i-int((192-frame)*0.17f+0.5f);
            if(resting[aligned]!=2 && (x<339 || (x>395 && x<639))) {
                dst[i]={r,g,b,255};
                continue;
            }
            if(y>=717 && y<=880 && (x<449 || x>530) && resting[aligned]==2) {
                // As the outlines fade, take coverage from the last complete
                // silhouette and retain the source colour inside each puff.
                int dx=int((frame-167)*0.65f)*(x<449 ? 1 : -1);
                auto puff=puffs[i+dx];
                float t=(frame-167)/15.f;
                float fade=1-t*t*(3-2*t);
                int coverage=int(puff[3]*fade);
                dst[i]={uint8_t(r*coverage/255),uint8_t(g*coverage/255),uint8_t(b*coverage/255),uint8_t(coverage)};
                continue;
            }
        }
        bool outside=paper[i]==2;
        bool edge=x && x<W-1 && y && y<H-1 &&
            (paper[i-1]==2 || paper[i+1]==2 || paper[i-W]==2 || paper[i+W]==2);
        if(!outside && !edge) {dst[i]={r,g,b,255};continue;}
        float density=0;
        if(outside && x>12 && x<W-12 && y>300 && y<900)
            density=box(warmth,i,9)/361.f;
        int alpha=clamp((248-min({int(r),int(g),int(b)}))*255/173,0,255);
        if(frame>=46 && frame<=115 && y>=580 && y<=810 && x>=132 && x<366 &&
           resting[i-int((192-frame)*0.17f+0.5f)]!=2) {
            dst[i]={r,g,b,255};
            continue;
        }
        bool glow=frame>=10 && frame<119 && density>1 && g>182;
        bool steam=x>307 && x<450 && y>710 && y<890 && density>0.3f && g>186;
        if(glow || steam) {
            float core=glow ? clamp((density-12)/12,0.f,1.f)*clamp((30.f-(r-b))/16,0.f,1.f) : 0;
            alpha=max(alpha,clamp(int(density*(glow?4.4f:18)+core*160),0,250));
            int blue=glow ? clamp(255-3*(r-b),100,255) : b;
            int green=glow ? max(185,g-(r-b)/2) : g;
            dst[i]={uint8_t(r*alpha/255),uint8_t(green*alpha/255),uint8_t(blue*alpha/255),uint8_t(alpha)};
        } else {
            auto channel=[&](int k){return uint8_t(max(0,k+alpha-255));};
            dst[i]={channel(r),channel(g),channel(b),uint8_t(alpha)};
        }
    }
    if(frame==167)for(int i=4;i<N;i++)
        puffs[i]=resting[i-4]==2 && raw[i][1]>125 ? dst[i] : Pixel{};
}
#include "../AutumnFrames/Bake.hpp"
