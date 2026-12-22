#pragma once
namespace tailoring {
static float smooth(float x){x=clamp(x,0.f,1.f);return x*x*(3-2*x);}

// The two sources use different dyes. Isolate the wool before changing the
// colour of the coat. Keep snow, skin, charcoal outlines and the cat's fur
// out of the tracking image.
static float redWool(int r,int g,int b){
    return smooth((r-g-24)/29.f)*smooth((r-g-1.62f*(g-b)-3)/24)*smooth((191.f-g)/56);
}
static float blueWool(int r,int g,int b){
    return smooth((b-r-6)/12.f)*smooth((b-g-1)/7.f)*smooth((g-49)/52.f)
          *smooth((198.f-g)/27.f)*smooth((46.f-b+r)/12);
}

// Estimate motion only on the original scarf. Each sample carries two
// circular phases, so a fold can pass through the repeat boundary without
// a jump. The previous frame is in playback order, including the walk cut.
class Weave {
    static constexpr int stride=12, nx=W/stride, ny=H/stride;
    struct Phase {float c=0,s=0;};
    struct Yarn {Phase warp,weft;};
    struct Flow {float dx=0,dy=0,quality=0;};
    struct Sample {int ink=0,mask=0;};
    Sample source[2][N];
    Flow flow[ny][nx];
    Yarn yarn[2][ny][nx];
    int now=0;
    bool ready=false;
    float unit=1;
    static Phase phase(float radians){return {cosf(radians),sinf(radians)};}
    static Phase mix(Phase a,Phase b,float u){
        return {a.c+(b.c-a.c)*u,a.s+(b.s-a.s)*u};
    }
    static Yarn mix(Yarn a,Yarn b,float u){
        return {mix(a.warp,b.warp,u),mix(a.weft,b.weft,u)};
    }
    Yarn lookup(int page,float x,float y)const{
        x=clamp(x/stride,0.f,nx-1.001f);y=clamp(y/stride,0.f,ny-1.001f);
        int i=int(x),j=int(y);
        auto& field=yarn[page];
        return mix(mix(field[j][i],field[j][i+1],x-i),
                   mix(field[j+1][i],field[j+1][i+1],x-i),y-j);
    }
    Flow track(int x,int y)const{
        const auto* current=source[now]+y*W+x;
        auto loss=[&](int dx,int dy,int step){
            if(x+dx<14 || x+dx>=W-14 || y+dy<14 || y+dy>=H-14)return 100000;
            const auto* previous=source[1-now]+(y+dy)*W+x+dx;
            int err=0;
            for(int j=-12;j<=12;j+=step)for(int i=-12;i<=12;i+=step){
                int k=j*W+i;
                err+=abs(current[k].ink-previous[k].ink)+abs(current[k].mask-previous[k].mask);
            }
            return err+abs(dx)+abs(dy);
        };
        int dx=0,dy=0;
        for(int step:{6,2,1}){
            int radius=step==6?30:step==2?6:2;
            int sx=dx,sy=dy;
            int best=loss(dx,dy,6);
            if(best<35)break;
            for(int j=sy-radius;j<=sy+radius;j+=step)for(int i=sx-radius;i<=sx+radius;i+=step){
                int err=loss(i,j,6);
                if(err<best){best=err;dx=i;dy=j;}
            }
        }
        int error=loss(dx,dy,4);
        auto refine=[&](int i,int j){
            if(!error)return 0.f;
            int a=loss(dx-i,dy-j,4),b=loss(dx+i,dy+j,4);
            if(a<error || b<error || a+b==2*error)return 0.f;
            return .5f*(a-b)/(a+b-2*error);
        };
        return {dx+refine(1,0),dy+refine(0,1),1-smooth((error/49.f-9)/50)};
    }
    static Phase carry(Phase old,Phase fresh,float confidence){
        float len=hypotf(old.s,old.c);
        if(len<.15f)return fresh;
        Phase p=mix(fresh,{old.c/len,old.s/len},confidence*smooth((len-.15f)/.46f));
        float v=max(.72f,hypotf(p.s,p.c));
        return {p.c/v,p.s/v};
    }
public:
    void update(bool red,float scale){
        now=1-now;unit=scale;
        for(int i=0;i<N;i++){
            auto [b,g,r,a]=raw[i];
            float m=red?redWool(r,g,b):blueWool(r,g,b);
            source[now][i]={int((red?.46f*r+.54f*g:float(g))*m),int(m*100)};
        }
        for(int j=2;j<ny-1;j++)for(int i=2;i<nx-1;i++){
            int x=i*stride,y=j*stride;
            int weight=0;
            for(int v=-12;v<=12;v+=6)for(int u=-12;u<=12;u+=6)
                weight+=source[now][(y+v)*W+x+u].mask;
            flow[j][i]=ready && weight>180?track(x,y):Flow{};
        }
        for(int j=0;j<ny;j++)for(int i=0;i<nx;i++){
            int x=i*stride,y=j*stride;
            float u=x/unit,v=y/unit;
            // A newly exposed section starts with a gentle arc, then moves
            // with the weave instead of following the overall body position.
            Yarn fresh={phase(.094f*(u+3*sinf(v*.051f))),phase(.142f*(v+6*cosf(u*.032f)))};
            auto& out=yarn[now][j][i];
            out=fresh;
            if(!ready || i<1 || i>=nx-1 || j<1 || j>=ny-1)continue;
            auto f=flow[j][i];
            float sx=0,sy=0,w=0;
            for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){
                auto n=flow[j+dy][i+dx];
                float a=n.quality*(dx==0 && dy==0?4.f:1.f);
                if(f.quality>.6f && abs(n.dx-f.dx)+abs(n.dy-f.dy)>8)a*=.08f;
                w+=a;sx+=a*n.dx;sy+=a*n.dy;
            }
            if(w<.1f)continue;
            auto old=lookup(1-now,x+sx/w,y+sy/w);
            float keep=max(f.quality,smooth(w/5.f));
            out={carry(old.warp,fresh.warp,keep),carry(old.weft,fresh.weft,keep)};
        }
        ready=true;
    }
    float threads(int x,int y)const{
        if(x<8 || y<8 || x>=W-8 || y>=H-8)return 0;
        const auto* p=source[now]+y*W+x;
        if(p->mask<50)return 0;
        int support=0;
        for(int dy=-8;dy<=8;dy+=4)for(int dx=-8;dx<=8;dx+=4)
            support+=p[dy*W+dx].mask;
        float coverage=smooth((support-1000)/1000.f);
        if(coverage<=0)return 0;
        auto q=lookup(now,x,y);
        auto stripe=[](Phase p){
            float amp=hypotf(p.c,p.s);
            if(amp<.2f)return 0.f;
            p.c/=amp;p.s/=amp;
            float strength=smooth((p.c-.59f)/.22f);
            float pair=smooth((.23f-abs(abs(p.s)-.27f))/.195f);
            return strength*(.072f+.175f*pair)*smooth((amp-.2f)/.36f);
        };
        return coverage*min(.36f,stripe(q.warp)+stripe(q.weft));
    }
};
static Weave weave;

static void scarf(float light,float pattern,float weight,uint8_t& r,uint8_t& g,uint8_t& b){
    // Preserve the knitted shadows. A darker fold also darkens the white yarn.
    float thread=pattern*min(1.f,light/154.f);
    auto woven=[&](float base,float highlight,int original){
        float v=base+(highlight-base)*thread;
        return uint8_t(clamp(original+(v-original)*weight+.5f,0.f,255.f));
    };
    r=woven(light-20,235,r);g=woven(light-5,244,g);b=woven(light+17,251,b);
}
}
