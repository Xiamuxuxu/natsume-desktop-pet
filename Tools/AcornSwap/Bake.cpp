// swap2.mp4
constexpr int w=400, sourceCount=241, top=196, originX=-20, W=720, H=1280, sourceFPS=24;
constexpr float step=2;
#include "../AutumnFrames/Pixels.hpp"
static float vapour[N];

// The steam has broken, translucent contours. Estimate coverage from its
// pencil wash, excluding ink close to the knitted scarf and the outlines.
static void steam(int frame) {
    static int integral[N];
    int x0=frame<83 ? 5 : 285, x1=frame<83 ? 190 : 570;
    int y0=frame<83 ? 395 : 495, y1=frame<83 ? 627 : 875;
    fill_n(vapour,N,0.f);
    auto box=[](int i,int r) {
        return integral[i+r*W+r]-integral[i+r*W-r-1]
             - integral[i-(r+1)*W+r]+integral[i-(r+1)*W-r-1];
    };
    for(int y=350;y<918;y++) {
        int sum=0;
        for(int x=0;x<W;x++) {
            int i=y*W+x;
            sum+=paper[i]!=2;
            integral[i]=integral[i-W]+sum;
        }
    }
    for(int y=y0;y<y1;y++) for(int x=x0;x<x1;x++) {
        int i=y*W+x;
        if(!box(i,4)) vapour[i]=clamp((248.f-raw[i][0])/11,0.f,1.f);
    }
    for(int y=350;y<918;y++) {
        int sum=0;
        for(int x=0;x<W;x++) {
            int i=y*W+x;
            sum+=int(100*vapour[i]);
            integral[i]=integral[i-W]+sum;
        }
    }
    for(int y=y0;y<y1;y++) for(int x=max(16,x0);x<x1;x++) {
        int i=y*W+x;
        float density=box(i,14)/84100.f;
        vapour[i]=clamp((density-.025f)*405,0.f,145.f)+vapour[i]*65;
    }
}

// The paper is almost white. The watercolour shadow under the boots is
// warmer. Flood only from the outside so the cat's coat stays opaque.
static void matte(Pixel *out, int index) {
    int tail=0;
    for (int i=0;i<N;i++) {
        auto [b,g,r,a]=raw[i];
        int x=i%W,y=i/W;
        bool floor=y>=925;
        bool light=floor ? (g>132 && r-b<90 && g-b<56 && r-g<53) :
                           (g>216 && b>202 && r-b<34);
        // Steam temporarily erases the ink around the left ear. Seal the
        // flood at the ear and cheek, using their pre-steam silhouette.
        if (index>=110 && index<=144 && y>=689 && y<=830) {
            float ear=abs(x-487.f);
            if ((y<733 && ear<(y-687)*0.63f) ||
                (y>=719 && x>max(428.f,478.f-(y-719)*0.70f) && x<545)) light=false;
        }
        paper[i]=light;
        if (light && (x==0 || x==W-1 || y==0 || y==H-1)) {
            paper[i]=2;
            pending[tail++]=i;
        }
    }
    auto visit=[&](int k) {
        if (paper[k]==1) {paper[k]=2;pending[tail++]=k;}
    };
    for (int j=0;j<tail;j++) {
        int i=pending[j];
        if (i>=W) visit(i-W);
        if (i<N-W) visit(i+W);
        if (i%W>0) visit(i-1);
        if (i%W<W-1) visit(i+1);
    }
    // Remove pockets of trapped paper between the boots, arms and leaf pile.
    for(int i=0;i<N;i++) if(paper[i]==1) {
        int length=1, x0=W, x1=0, y0=i/W, y1=0;
        pending[0]=i;
        paper[i]=3;
        for(int j=0;j<length;j++) {
            int k=pending[j];
            x0=min(x0,k%W);x1=max(x1,k%W);y1=max(y1,k/W);
            for(auto next:{k-1,k+1,k-W,k+W}) if(paper[next]==1) {
                paper[next]=3;pending[length++]=next;
            }
        }
        if((x1<380 && y0>680 && y0<990 && y1>758 && length>55) ||
           (x0<370 && x1<462 && y0>840 && y0<945 && y1>955) ||
           (x0>350 && x1<420 && y0>690 && y1<810 && index<85))
            for(int j=0;j<length;j++)paper[pending[j]]=2;
    }
    steam(index);
    for (int i=0;i<N;i++) {
        auto [b,g,r,a]=raw[i];
        int x=i%W,y=i/W;
        bool edge=x && x<W-1 && y && y<H-1 &&
             (paper[i-1]==2 || paper[i+1]==2 || paper[i-W]==2 || paper[i+W]==2);
        if (paper[i]==2 || edge) {
            if (paper[i]==2 && vapour[i]>1) {
                int a=min(255,int(vapour[i]));
                out[i]={uint8_t(r*a/255),uint8_t(g*a/255),uint8_t(b*a/255),uint8_t(a)};
                continue;
            }
            // Recover edge coverage and subtract the baked-in white.
            int alpha=0;
            if (y>=925) {
                int contrast=max({(r-b-62)*3,(171-g)*3,(r-g-38)*5});
                alpha=clamp(contrast,0,255);
                if (paper[i]==2) alpha=0;
            } else {
                alpha=clamp((248-min({int(b),int(g),int(r)}))*255/164,0,255);
            }
            if (!alpha) {out[i]={};continue;}
            auto channel=[&](int k){return uint8_t(max(0,k+alpha-255));};
            out[i]={channel(r),channel(g),channel(b),uint8_t(alpha)};
        } else out[i]={r,g,b,255};
    }
}

// Camera drift measured on the left maple, loose acorn and right leaf pile.
// Independent tracks account for the slight change in perspective.
struct Anchor { float frame,maple,acorn,pile,up; };
static constexpr Anchor registration[]={
    {0,0,0,0,0},{12,1,1,2,0},{24,2,3,5,0},{36,4,6,8,0},
    {48,7,9,12,0},{60,11,13,15,0},{72,18,19,21,0},{78,24,24,24,0},
    {84,31,29,26,0.35},{90,36,34,29,0.65},{96,41,37,31,1},
    {108,44,40,32,1},{240,44,40,32,1}
};
static float mix(float a,float b,float t){return a+(b-a)*clamp(t,0.f,1.f);}
static Anchor camera(float time) {
    auto p=registration;
    while(p[1].frame<time) ++p;
    float k=(time-p[0].frame)/(p[1].frame-p[0].frame);
    return {time,mix(p[0].maple,p[1].maple,k),mix(p[0].acorn,p[1].acorn,k),
            mix(p[0].pile,p[1].pile,k),mix(p[0].up,p[1].up,k)};
}
static float shift(Anchor a,float x) {
    return x<320 ? mix(a.maple,a.acorn,(x-90)/230) : mix(a.acorn,a.pile,(x-320)/255);
}

static const Pixel* fixedGround(float x,float y) {
    return y>935 ? (x<140 ? first : (x>685 ? endFrame : nullptr)) : nullptr;
}
static Color leftFringe(const Pixel*,V) { return {}; }
static bool insideCat(int x,int y) {return x>=268 && x<=319 && y>=279 && y<=388;}
#include "../AutumnFrames/Bake.hpp"
