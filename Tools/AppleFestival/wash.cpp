// Fixed pigment and paper fields keep the texture registered across the exposure.
// Input: 2x RGBA. Output: 1x BGRA (or RGB for proof sheets).
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <vector>
using namespace std;
using Pixel = array<unsigned char,4>;
struct Grain {
    int pos;
    float u,v,water,light,edge;
};
inline float pixelSeed(int x, int y, int seed) {
    uint32_t a=uint32_t(x)*0x92837111u ^ uint32_t(y)*0x689b2389u ^ uint32_t(seed)*0x735a2d97u;
    a ^= a>>16; a*=0x7feb352du; a^=a>>15; a*=0x846ca68bu; a^=a>>16;
    return (a&0xffff)/32768.f-1.f;
}
inline float mix(float x,float y,float u){return x+u*(y-x);}
inline float noise(float x,float y,int seed){
    int i=floorf(x),j=floorf(y);
    float u=x-i,v=y-j; u*=u*(3-2*u);v*=v*(3-2*v);
    return mix(mix(pixelSeed(i,j,seed),pixelSeed(i+1,j,seed),u),mix(pixelSeed(i,j+1,seed),pixelSeed(i+1,j+1,seed),u),v);
}
inline float limit(float x){return clamp(x,0.f,1.f);}
void paper(int W,int H,Grain *field) {
    const float res=W/1440.f;
    for(int j=0;j<H;j++) for(int i=0;i<W;i++){
        float x=i/res,y=j/res;
        float fiber=noise(x*.49f,y*.69f,16);
        float tooth=pixelSeed(i,j,3)*.66f+fiber*.65f+pixelSeed(i,j-1,3)*.14f;
        float dx=noise(x/19,y/19,9)*1.4f+noise(x/4.3f,y/4.3f,31)*.72f+.35f*fiber;
        float dy=noise(x/19,y/19,10)*1.4f+noise(x/4.3f,y/4.3f,32)*.72f+.35f*noise(x*.54f,y*.56f,17);
        float a=noise(x/66,y/66,2)*.57f+noise(x/29,y/29,4)*.39f+noise(x/13,y/13,6)*.19f;
        float b=noise((x+dx)/10,(y+dy)/10,8)*.71f+noise(x/5,y/5,12)*.42f+noise(x/2.33f,y/2.33f,15)*.25f;
        float bloom=noise((x+4*dx)/41,(y+4*dy)/41,11)+.16f*b;
        // Thin wet-on-dry rims, granulation and lifting of the pigment on raised fibers.
        float rim=limit(1.f-abs(bloom-.14f)*8);
        float water=.097f*a+.044f*b+.046f*tooth+.059f*rim-.042f*limit(3*bloom-.64f);
        float light=6.4f*tooth+4.25f*b+6.f*a;
        float sx=clamp(2*i+.5f+res*dx,0.f,2*W-2.f);
        float sy=clamp(2*j+.5f+res*dy,0.f,2*H-2.f);
        field[j*W+i]={int(sy)*(2*W)+int(sx),sx-int(sx),sy-int(sy),water,light,.106f+.032f*tooth};
    }
}
int main(int argc,char**argv) {
    if(argc<3) return 2;
    int W=atoi(argv[1]),H=atoi(argv[2]),N=W*H,S=W*2;
    bool proof=argc>3;
    vector<Grain> field(N);paper(W,H,field.data());
    vector<Pixel> pixels(4*N);
    vector<uint8_t> result(N*(proof?3:4),255);
    while(fread(pixels.data(),sizeof(Pixel),4*N,stdin)==size_t(4*N)){
        for(int j=6;j<H-6;j++) for(int i=6;i<W-6;i++){
            int k=j*W+i;const auto &g=field[k]; const Pixel *p=pixels.data()+g.pos;
            auto *out=&result[k*(proof?3:4)];
            if(p[0][2]==255&&p[0][1]==255&&p[0][0]==255&&p[-4][2]==255&&p[4][2]==255&&p[4*S][2]==255&&p[-4*S][2]==255){
                out[0]=out[1]=out[2]=255; continue;
            }
            const float lum= .25f*p[0][0]+.5f*p[0][1]+.25f*p[0][2];
            float pigment=limit((255.f-lum)/30.f);
            float deep=limit((184.f-lum)/96.f);
            float texture=1+g.water*(1.55f-deep*1.03f);
            float paperTone=(g.light*(1.f+.15f*deep)+3.f*deep)*pigment;
            for(int c=0;c<3;c++){
                auto sample=[&](int o){return mix(mix(p[o][c],p[o+1][c],g.u),mix(p[o+S][c],p[o+S+1][c],g.u),g.v);};
                float center=sample(0);
                float wet=(sample(3)+sample(-3)+sample(3*S)+sample(-3*S))*.25f;
                float wide=(p[5+4*S][c]+p[-5+5*S][c]+p[4-5*S][c]+p[-4-5*S][c])*.25f;
                float shaded=mix(mix(center,wet,g.edge),wide,.042f);
                float color=255.f-(255.f-shaded)*texture+paperTone;
                out[proof?c:2-c]=uint8_t(clamp(color+.5f,0.f,255.f));
            }
        }
        if(fwrite(result.data(),1,result.size(),stdout)!=result.size())return 3;
    }
    return ferror(stdin)?4:0;
}
