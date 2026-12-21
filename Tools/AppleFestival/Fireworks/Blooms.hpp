// A transparent, time-sampled paint layer above the original character animation.
// Coordinates, exposure and grain are all fixed to the 2048 px square sheet.
namespace fireworks {
constexpr int H=1000;
struct Dye { C main,light,deep; };
const Dye amber={rgb(255,176,35),rgb(255,224,97),rgb(240,129,29)};
const Dye coral={rgb(248,92,79),rgb(255,170,95),rgb(227,49,76)};
const Dye rose ={rgb(248,148,180),rgb(255,198,194),rgb(217,91,143)};
const Dye sky  ={rgb(69,177,227),rgb(126,219,230),rgb(75,117,198)};
struct Bloom{
    P center;
    float start,duration,radius;
    Dye dye;
    int rays,seed;
    float fall;
};
const Bloom flowers[]={
    {{698,144}, .22f,2.25f,115,amber,17,118,.14f},
    {{1684,267},.71f,2.47f,222,coral,24,381,.21f},
    {{393,245},1.22f,2.24f,177,sky,19,764,.27f},
    {{1642,704},1.62f,2.02f,141,rose,15,151,.15f},
    {{1531,174},2.63f,1.87f,127,amber,16,609,.14f},
    {{368,343},3.08f,2.45f,175,rose,21,853,.17f},
    {{1679,412},3.57f,2.24f,212,sky,23,946,.28f},
    {{869,140},4.09f,1.69f,110,coral,16,302,.15f}
};
// Particle properties come from immutable per-stroke IDs, never the frame number.
inline unsigned bits(unsigned v){
    v^=v>>16;v*=0x7feb352du;v^=v>>15;v*=0x846ca68bu;return v^(v>>16);
}
inline float unit(unsigned v){return float(bits(v)&0xffffffu)*(1.f/16777216.f);}
struct Ink {
    unsigned key;
    float pick(float lo=0,float hi=1){return mix(lo,hi,unit(key++));}
};
float paper(float x,float y,unsigned key) {
    int ax=floorf(x),ay=floorf(y);
    float u=cubic(x-ax),v=cubic(y-ay);
    unsigned n=key+ax+ay*65537u;
    return mix(mix(unit(n),unit(n+1),u),mix(unit(n+65537),unit(n+65538),u),v)-.5f;
}
struct Tooth{float height,pigment;};
vector<Tooth> grain;
vector<C> pigment(W*H);
void makePaper(){
    grain.resize(W*H);
    dispatch_apply(H,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t row){
        int y=row;
        for(int x=0;x<W;x++){
            int k=y*W+x;
            float fibre=unit(k*973+91)-.5f;
            float speck=paper(x*.37f,y*.48f,381);
            float tide=paper(x*.116f,y*.113f,152);
            float wash=paper(x*.043f,y*.043f,984);
            grain[k]={.42f*fibre+.79f*speck+.85f*tide,.16f*fibre+.177f*speck+.28f*tide+.30f*wash};
        }
    });
}
inline float length(P v){return sqrtf(dot(v,v));}
inline P normal(P v){return P{-v.y,v.x};}
inline P direction(float a){return P{cosf(a),sinf(a)};}
inline void lay(int k,C color,float opacity){
    // Premultiplied density on white. Unpainted pixels remain untouched.
    pigment[k]=mix(pigment[k],white-color,saturate(opacity));
}
inline void fleck(int k,C color,float alpha,float r,float distance){
    const Tooth tooth=grain[k];
    float edge=distance-r+tooth.height*min(1.f,r*.4f);
    if(edge>1.2f)return;
    float coverage=smooth(.95f,-.86f,edge);
    float rim=1-smooth(.24f,1.7f,abs(edge+.77f));
    float glaze=.902f+.19f*rim+tooth.pigment;
    lay(k,color,alpha*coverage*glaze);
}
void dotWash(P c,float radius,C color,float opacity,float ratio=1, float angle=0) {
    if(radius<=.1f||opacity<.002f)return;
    int w=int(ceilf(radius*max(1.f,ratio)+2));
    P d=direction(angle),perp=normal(d);
    for(int y=max(0,int(c.y)-w);y<=min(H-1,int(c.y)+w);y++)
    for(int x=max(0,int(c.x)-w);x<=min(W-1,int(c.x)+w);x++){
        P v=P{float(x),float(y)}-c;
        float r=length(P{dot(d,v)/ratio,dot(perp,v)});
        fleck(y*W+x,color,opacity,radius,r);
    }
}
void glow(P c,float radius,C tint,float a) {
    if(a<.003f||radius<=.5f)return;
    int sz=int(ceilf(radius*2.18f));
    for(int y=max(0,int(c.y)-sz);y<=min(H-1,int(c.y)+sz);y++)
    for(int x=max(0,int(c.x)-sz);x<=min(W-1,int(c.x)+sz);x++){
        float d=(sq(x-c.x)+sq(y-c.y))/sq(radius);
        if(d<4.65f)lay(y*W+x,tint,a*max(0.f,expf(-d)-.0096f));
    }
}
// A round bamboo brush follows an arcing path. It gains pressure towards
// the end of each stroke, then lifts, leaving a pool of darker pigment.
void brush(P from,P to,float bow,float r0,float r1,C a,C b,float opacity,float wave=0){
    if(opacity<.003f||r1<.16f)return;
    P delta=to-from;
    float span=length(delta);
    if(span<.42f)return;
    P tangent=delta/span, ortho=normal(tangent);
    float guard=max(r0,r1)+abs(bow)+abs(wave)+2;
    int x0=max(0,int(min(from.x,to.x)-guard)),x1=min(W-1,int(max(from.x,to.x)+guard)+1);
    int y0=max(0,int(min(from.y,to.y)-guard)),y1=min(H-1,int(max(from.y,to.y)+guard)+1);
    for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){
        P local=P{float(x),float(y)}-from;
        float along=dot(local,tangent),across=dot(local,ortho);
        if(abs(across)>guard)continue;
        float u=saturate(along/span),bulge=4*u*(1-u);
        float width=mix(r0,r1,u*(.48f+.52f*u))*(1+.18f*bulge);
        float side=across-bulge*(bow+wave*(2*u-1));
        float dist=sqrtf(sq(side)+sq(along-span*u));
        if(dist>width+1.3f)continue;
        float bleed=.42f+.58f*smooth(0,.71f,u)*(.88f+.12f*smooth(-.45f,.17f,side/width));
        fleck(y*W+x,mix(a,b,smooth(0,.96f,u)),opacity*bleed,width,dist);
    }
}
void twinkle(P p,float r,float a,float angle,C color) {
    if(a<.004f)return;
    glow(p,1.14f*r,rgb(255,197,68),a*.17f);
    P d=direction(angle),n=normal(d);
    for(int y=max(0,int(p.y-r-2));y<=min(H-1,int(p.y+r+2));y++)
    for(int x=max(0,int(p.x-r-2));x<=min(W-1,int(p.x+r+2));x++){
        P t=P{float(x),float(y)}-p;
        float ax=abs(dot(t,d)),ay=abs(dot(t,n));
        float f=ax/.82f+ay+3.5f*sqrtf(ax*ay);
        float coverage=smooth(r+min(3.f,r*.24f),r-min(3.f,r*.24f),f);
        float core=smooth(.66f,.28f,f/r);
        lay(y*W+x,mix(color,rgb(255,235,142),.87f*core),a*coverage);
    }
}


void flower(const Bloom& f,float t) {
    float age=(t-f.start)/f.duration;
    if(age<=0||age>=1)return;
    const float radius=f.radius,ratio=radius/200;
    const float turn=unit(f.seed)*pi;
    const auto c=f.center;
    const auto dust=f.dye;
    float open=1-powf(1-saturate(age/.92f),4.45f);
    bool cascade=f.seed==764||f.seed==946;
    bool peony=f.seed==151||f.seed==853;
    float glowLevel=pulse(age,0,.085,.11,.465);
    glow(c,radius*(.052f+.23f*open),dust.light,.25f*glowLevel);
    glow(c,radius*(.045f+.06f*open),amber.main,.35f*glowLevel);
    // Alternating strokes give each bloom a full outer corolla, a broken
    // secondary ring and a small, warm centre. Individual traces shed droplets.
    for(int layer=0;layer<3;layer++){
        int count=layer==2?f.rays-6:f.rays;
        for(int i=0;i<count;i++){
            Ink ink{unsigned(f.seed*4127+i*271+997*layer)};
            float delay=ink.pick(.008f,.046f)+.012f*layer;
            float speed=ink.pick(.91f,1.10f);
            float u=saturate((age-delay)*speed);
            float h=1-powf(1-saturate(u/.81f),3.87f);
            float a=turn+(i+(layer==1?.5f:0.f)+ink.pick(-.208f,.208f))*2*pi/count;
            P d=direction(a),n=normal(d);
            bool pioneer=layer==0,small=layer==2;
            float range=ink.pick(.807f,1.04f)*(pioneer?1.f:small?.432f:.734f);
            float width=ink.pick(2.96f,5.43f)*(.41f+.59f*ratio)*(pioneer?1.f:small?.59f:.72f);
            if(peony)width*=1.34f;
            float drift=ink.pick(-.06f,.06f);
            float light=ink.pick(.07f,.56f);
            float wet=ink.pick(.79f,1.06f);
            float drop=f.fall*ink.pick(.78f,1.28f);
            bool gold=small?(i%4!=1):(!pioneer&&i%4==2);
            Dye palette=gold?amber:dust;
            C tip=mix(palette.main,palette.deep,ink.pick(.12f,.43f));
            C tailTone=mix(palette.main,palette.light,light);
            C baseColor=mix(palette.light,rgb(255,220,126),small?.48f:.17f);
            auto point=[&](float z){
                float fall=drop*(.48f*z*z+.74f*u*u+.28f*powf(z,3.5f));
                return c+(d*z+n*(z*z*drift)+P{.038f*z*u,fall})*radius;
            };
            float spread=smooth(.006f,.16f,u);
            float fade=smooth(.92f,.42f,u)*smooth(1,.80f,age);
            float widthFade=.35f+.65f*smooth(.91f,.52f,u);
            float omega=ink.pick(15,29);
            float tw=.85f+.15f*sinf(u*omega+turn+i);
            float reach=h*range;
            float tipRadius=width*(.62f+.43f*spread)*widthFade;
            float dark=ink.pick(.67f,.93f);
            float arc=-n.y*drop*(cascade?.45f:.32f)*radius*sq(reach);
            float swing=ink.pick(-.032f,.032f)*radius*reach;
            float body=ink.pick(.658f,.928f);
            float start=mix(ink.pick(.085f,peony?.34f:.26f),.75f,smooth(.29,.8,u));
            float trail=wet*spread*smooth(.79f,.342f,u)*smooth(1,.8f,age);
            float stop=body+ink.pick(-.017f,.036f);
            if(!pioneer&&i%4==0)trail*=.32f;
            float len=reach*radius;
            // Transparent foundation, tinted pool at the end and an occasional hairline.
            if(stop>start+.005f){
                P a0=point(start*reach),a1=point(stop*reach);
                float b=(arc+swing)*sq(stop-start)*1.74f;
                float maxr=tipRadius*(.72f+.49f*light);
                float wetness=trail*smooth(.01f,.11f,stop-start);
                brush(a0,a1,b,.39f,maxr*1.67f,baseColor,tailTone,.38f*wetness,swing*.68f);
                brush(a0,a1,b,.74f,maxr,baseColor,tip,.92f*wetness,swing*.66f);
                if(pioneer&&i%3!=0){
                    float offset=(i%2?1.f:-1.f)*.48f;
                    brush(a0+n*offset,a1+n*maxr*offset,b,.39f,.97f,baseColor,palette.light,wetness*.69f,swing*.65f);
                }
            }
            P front=point(reach);
            float alpha=tw*wet*fade*smooth(.018f,.122f,u);
            float size=tipRadius*ink.pick(.66f,1.18f);
            float head=ink.pick(.86f,1.48f);
            if(pioneer&&i%3!=1){
                float overhang=radius*sq(u)*.45f+radius*reach*.035f;
                P angle=direction(a+.15f*drift);
                float k=alpha*smooth(.07f,.28f,u);
                P end=front+angle*len*.058f+P{0,overhang};
                float bend=-n.y*overhang*.23f;
                if(cascade)brush(front,end,bend,1.15f,.48f,palette.main,palette.light,k*.56f);
                for(int j=0;j<4;j++){
                    float v=.22f*(j+1);
                    P pos=mix(front,end,v)+P{0,-v*(1-v)*overhang*.86f};
                    float r=(1-.59f*v)*(.84f+1.29f*ratio);
                    dotWash(pos,r,mix(palette.main,amber.light,v*.62f),k*(.99f-v*.51f));
                }
            }
            if(pioneer)glow(front,size*2.22f,palette.light,alpha*.157f);
            dotWash(front,size,tip,alpha*1.08f,head,a+.1f*drift);
            if(size>2.f)dotWash(front-d*size*.45f-P{1,1}*.17f*size,size*.52f,palette.light,.62f*alpha,head,a);
            if(i%3!=2&&pioneer){
                float frac=stop+(1.f-stop)*ink.pick(.28f,.64f);
                dotWash(point(frac*reach),tipRadius*.43f,tailTone,alpha*.91f,1.2f,a);
            }
            // Specks split off at different speeds and decelerate into a gentle fall.
            int nDrops=pioneer?4:small?1:2;
            for(int j=0;j<nDrops;j++){
                float e=ink.pick(.07f,.34f)+j*.021f;
                float side=ink.pick(-.078f,.078f)*sqrtf(range);
                float rr=ink.pick(1.32f,3.48f)*(.53f+.47f*ratio);
                float zeta=ink.pick(.45f,1.11f);
                float ay=ink.pick(.014f,.16f);
                float q=ink.pick(0,1);
                float end=ink.pick(.73f,1.f);
                float intensity=pulse(u,e,e+.10f,end-.31f,end)*smooth(1,.81f,age);
                P pos=point(reach*zeta)+n*side*(radius*h)+P{0,ay*u*u*radius};
                C tone=q<.2?amber.main:q<.6?tailTone:tip;
                dotWash(pos,rr*(.73f+.29f*intensity),tone,intensity*dark*(.77f+.23f*sinf(omega*u+j*6.1f)),1.19f,a);
            }
            if(pioneer&&i%6==1){
                float pulseStar=beat(u,.23f,.44f,.74f);
                twinkle(point(reach*.99f)+n*(.066f*radius*h),(.049f*radius+3)*pulseStar,pulseStar,.06f,amber.main);
            }
        }
    }
    float center=beat(age,.006f,.105f,.42f);
    twinkle(c,(7+19*ratio)*center,center,.045f,amber.main);
}
void paint(unsigned char* pixels,float t,bool rgba) {
    if(t<.16f||t>5.92f)return;
    if(grain.empty())makePaper();
    fill(pigment.begin(),pigment.end(),C{});
    for(const auto& f:flowers)flower(f,t);
    struct Wink{P p;float start,radius,tilt;};
    const Wink gleams[]={
        {{492,173},.44f,16,-.12f},{{914,213},.54f,14,.13f},
        {{1468,412},1.12f,17,-.05f},{{1546,618},1.69f,13,.08f},
        {{271,516},1.74f,18,-.07f},{{582,166},2.05f,13,.14f},
        {{1852,546},2.40f,13,.07f},{{1506,358},3.17f,13,-.19f},
        {{682,178},3.6f,18,.02f},{{355,531},3.65f,12,.1f},
        {{1772,185},3.95f,19,-.1f},{{1626,703},4.17f,15,.05f}
    };
    for(auto& w:gleams){
        float q=beat(t,w.start,w.start+.517f,w.start+1.39f);
        if(q>0)twinkle(w.p+P{0,-4*q},w.radius*(.32f+.68f*q),q,w.tilt*q,amber.main);
    }
    // Check the surface before compositing, including a margin for the softest
    // fringes of the paint. A separate pass avoids counting other droplets.
    int hits=0,near=0,minX=W,maxX=-1,minY=H,maxY=-1;
    for(int y=0;y<H;y++)for(int x=0;x<W;x++){
        int k=y*W+x;
        C ink=pigment[k];
        if(ink.x+ink.y+ink.z<.5f)continue;
        unsigned char *dst=pixels+4*k;
        if(min({dst[0],dst[1],dst[2]})<236)hits++;
        if(x>=12&&x<W-12&&y>=12){
            for(int v=-12;v<=12;v+=3){
                for(int u=-12;u<=12;u+=3){
                    const unsigned char *c=dst+4*(v*W+u);
                    if(min({c[0],c[1],c[2]})<210){
                        if(near++==0)fprintf(stderr,"closest at %d,%d ",x,y);
                    }
                }
            }
        }
        minX=min(x,minX);maxX=max(x,maxX);minY=min(y,minY);maxY=max(y,maxY);
    }
    for(int k=0;k<W*H;k++){
        C ink=pigment[k];
        if(ink.x+ink.y+ink.z<.5f)continue;
        unsigned char *dst=pixels+4*k;
        for(int j=0;j<3;j++)dst[j]=channel8(float(dst[j])-ink[rgba?j:2-j]);
    }
    if(hits||near||minY<16||minX<16||maxY>=H-2||maxX>W-16)
        fprintf(stderr,"t=%.3f overlap %d near %d x=%d..%d y=%d..%d\n",t,hits,near,minX,maxX,minY,maxY);
}
} // namespace fireworks

