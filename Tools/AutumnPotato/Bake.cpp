// Landscape 8-second edit, showing the full vertical field at desktop scale.
constexpr int w=400, sourceCount=240, top=0, originX=345, W=1280, H=720, sourceFPS=30;
constexpr float step=720.f/488;
#include "../AutumnFrames/Pixels.hpp"
struct Anchor { float up; };
static Anchor camera(float) {return {0};}
static float shift(Anchor,float) {return 0;}
static float mix(float a,float b,float t){return a+(b-a)*clamp(t,0.f,1.f);}
static const Pixel* fixedGround(float,float){return nullptr;}
static Color leftFringe(const Pixel*,V){return {};}
static bool insideCat(int x,int y) {return x>=249 && x<=308 && y>=289 && y<=423;}

// Only flood light pixels connected to the paper. The inside of the
// cat's white coat remains solid, even during the opening of its mouth.
static void matte(Pixel *dst,int) {
    int tail=0;
    for(int i=0;i<N;i++) {
        auto [b,g,r,a]=raw[i];
        int y=i/W;
        bool floor=y>625;
        paper[i]=floor ? (g>133 && r-b<81 && r-g<48) : (g>191 && b>154 && r-b<75);
        if(paper[i] && (y==0 || y==H-1 || i%W==0 || i%W==W-1)){
            paper[i]=2;pending[tail++]=i;
        }
    }
    auto visit=[&](int i){if(paper[i]==1){paper[i]=2;pending[tail++]=i;}};
    visit(580*W+535);
    for(int j=0;j<tail;j++) {
        int i=pending[j];
        if(i>=W)visit(i-W);
        if(i<N-W)visit(i+W);
        if(i%W>0)visit(i-1);
        if(i%W<W-1)visit(i+1);
    }
    // Recover the soft steam above the potato without picking up a white
    // fringe along the cheek or scarf. Estimate density from the pale wash.
    static int ink[N],vapour[N];
    auto box=[](const int *s,int i,int r){
        return s[i+r*W+r]-s[i+r*W-r-1]-s[i-(r+1)*W+r]+s[i-(r+1)*W-r-1];
    };
    for(int y=165;y<389;y++){
        int sum=0;
        for(int x=530;x<772;x++){
            int i=y*W+x;
            sum+=paper[i]!=2;
            ink[i]=ink[i-W]+sum;
        }
    }
    for(int y=180;y<374;y++){
        int sum=0;
        for(int x=545;x<750;x++){
            int i=y*W+x;
            if(!box(ink,i,3))sum+=clamp(248-raw[i][0],0,20);
            vapour[i]=vapour[i-W]+sum;
        }
    }
    for(int i=0;i<N;i++){
        auto [b,g,r,a]=raw[i];
        int x=i%W,y=i/W;
        bool edge=x && x<W-1 && y && y<H-1 &&
            (paper[i-1]==2 || paper[i+1]==2 || paper[i-W]==2 || paper[i+W]==2);
        if(paper[i]!=2 && !edge){dst[i]={r,g,b,255};continue;}
        if(paper[i]==2 && x>580 && x<730 && y>216 && y<355){
            float density=box(vapour,i,11)/529.f;
            int alpha=clamp(int((density-.28f)*21+max(0,246-b)),0,170);
            if(alpha>4){
                dst[i]={uint8_t(r*alpha/255),uint8_t(g*alpha/255),uint8_t(b*alpha/255),uint8_t(alpha)};
                continue;
            }
        }
        int alpha=y>625 ? (paper[i]==2 ? 0 : clamp((189-g)*3,0,255))
                        : clamp((246-min({int(r),int(g),int(b)}))*255/163,0,255);
        auto channel=[&](int k){return uint8_t(max(0,k+alpha-255));};
        dst[i]={channel(r),channel(g),channel(b),uint8_t(alpha)};
    }
}
#include "../AutumnFrames/Bake.hpp"
