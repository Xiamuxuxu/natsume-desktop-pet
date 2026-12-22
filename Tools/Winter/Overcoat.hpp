// The two films with tan coats share their garment colours. Guide points follow
// the neckline, sweater hem and both hands at the original 24 fps. Use the
// moving ink contours for the boundaries, especially with a cat in front.
#pragma once
#include "Plaid.hpp"
namespace tailoring {
struct Fit {
    int t;
    float cx,neck,waist,belt,lx,ly,rx,ry;
};
static Fit fit(bool spirit,int t){
    // 210 x 280 guide for the snow spirit. The second mitten disappears
    // behind the little visitor as the scarf is brought around its neck.
    static constexpr Fit kneel[]={
        {0,101,119,111,180,105,143,125,142},
        {20,103,120,111,180,101,147,126,146},
        {30,103,120,111,180,93,151,129,150},
        {36,102,125,103,182,73,157,133,155},
        {42,100,133,94,189,52,164,140,165},
        {48,92,147,91,196,37,174,151,178},
        {54,91,162,90,205,36,194,147,191},
        {60,93,169,93,211,46,219,130,204},
        {66,95,171,96,213,67,231,121,209},
        {72,96,171,97,214,91,227,121,210},
        {77,96,171,97,214,103,219,122,209},
        {86,96,171,97,214,104,210,123,207},
        {100,96,171,97,214,102,211,123,207},
        {109,96,171,97,214,96,205,123,205},
        {118,96,170,97,214,89,190,123,189},
        {135,96,170,97,214,89,190,123,189},
        {155,96,170,97,214,89,190,123,189},
        {162,96,168,97,213,89,190,123,189},
        {166,96,150,97,202,88,169,120,169},
        {168,96,135,97,191,87,155,119,155},
        {171,96,125,97,186,85,145,118,145},
        {175,96,122,97,181,84,143,116,142},
        {193,96,121,97,181,81,134,111,134},
        {199,97,120,97,181,81,134,111,134},
        {204,97,120,97,181,77,149,117,150},
        {208,98,119,97,181,68,164,125,165},
        {212,98,119,97,181,65,176,127,181},
        {216,98,119,97,181,65,179,127,183}
    };
    // 216 x 288 guide for the snowball fight.
    static constexpr Fit stand[]={
        {0,127,124,130,188,79,141,165,163},
        {5,127,124,130,188,79,141,165,163},
        {14,120,124,125,188,73,141,158,162},
        {18,116,124,121,188,71,143,154,161},
        {23,108,124,117,188,65,145,148,159},
        {34,104,124,115,188,62,145,143,159},
        {39,104,124,115,188,62,145,143,159},
        {42,101,125,113,188,71,159,136,163},
        {43,100,130,111,188,76,164,134,165},
        {44,99,134,110,190,81,167,131,168},
        {48,96,143,112,195,105,172,122,177},
        {64,96,139,112,195,106,169,126,173},
        {72,96,139,112,195,107,169,126,173},
        {76,96,143,112,195,107,169,126,178},
        {80,103,136,112,196,104,180,124,184},
        {86,103,136,112,196,104,180,124,184},
        {92,114,130,112,191,102,163,121,170},
        {110,114,130,112,191,102,157,121,166},
        {118,114,130,112,191,102,143,121,166},
        {128,114,130,112,191,102,137,121,166},
        {192,114,130,112,191,102,137,121,166}
    };
    auto k=spirit?kneel:stand;
    while(k[1].t<t)++k;
    float u=float(t-k->t)/(k[1].t-k->t);
    auto blend=[&](float a,float b){return a+(b-a)*u;};
    return {t,blend(k->cx,k[1].cx),blend(k->neck,k[1].neck),
        blend(k->waist,k[1].waist),blend(k->belt,k[1].belt),
        blend(k->lx,k[1].lx),blend(k->ly,k[1].ly),
        blend(k->rx,k[1].rx),blend(k->ry,k[1].ry)};
}
static void dye(bool spirit,Fit p,int sx,int sy,uint8_t& r,uint8_t& g,uint8_t& b){
    float scale=(spirit?210.f:216.f)/720;
    float x=(sx+.5f)*scale,y=(sy+.5f)*scale;
    float dx=x-p.cx,d=y-p.neck;
    if(d< -34 || y>258 || g<20 || g>237)return;
    // The rabbit enters from the left. Its cheeks and the cat's little
    // pink ears must stay warm even when the arms pass behind them.
    if(!spirit && x<80 && y>186 && (p.t<79 || p.t>=118))return;
    if(r-g>16 && g-b<9 && g>115)return;
    auto paint=[&](float R,float G,float B,float a){
        auto blend=[&](float base,float to){return uint8_t(clamp(base+(to-base)*a+.5f,0.f,255.f));};
        r=blend(r,R);g=blend(g,G);b=blend(b,B);
    };
    // Limit the check to dark, low-saturation blue. Leave the flying snow,
    // white fur and pale cyan spirit untouched.
    if(b>r+3 && b>=g && g<200){
        float coverage=blueWool(r,g,b);
        if(y>p.belt+36 && (!spirit || y>247))coverage=0;
        if(coverage>0)
            scarf(g*.94f+9,weave.threads(sx,sy),coverage,r,g,b);
        return;
    }
    float shoulder=spirit ? -clamp((-dx-14)*.6f,0.f,13.f)
                         : -clamp((dx-14)*.6f,0.f,13.f);
    if(d<shoulder-4 || g>b+68 || r<g+3 || r-g>60)return;
    if(d<3 && abs(dx)<17)return;
    float depth=clamp(d/(p.belt-p.neck),0.f,1.f);
    float center=p.cx*(1-depth)+p.waist*depth;
    float u=abs(x-center);
    float mask=smooth((r-b-9)/20.f)*smooth((64.f-r+g)/14.f)*smooth((g-26.f)/44.f);
    if(y>p.belt-4 && g<126){
        // Bring the trousers towards the charcoal brown of the reference.
        float v=g+9;
        paint(v+10,v+1,v-5,mask*smooth((119.f-g)/26));
        return;
    }
    if(y>p.belt+39 || (spirit && x>144 && y>190))return;
    if(mask==0)return;
    float left=hypotf(x-p.lx,y-p.ly);
    float right=hypotf(x-p.rx,y-p.ry);
    float hand=1-smooth((min(left,right)-7.4f)/4.1f);
    if(spirit && p.t>=56 && p.t<=110 && x>116)hand=0;
    if(spirit && p.t>208 && x>100)hand*=smooth((213-p.t)/5.f);
    float width=spirit?7.7f:10.5f;
    float sweater=(1-smooth((u-width+2.2f)/4))*smooth((p.belt+1-y)/3);
    float ivory=max(hand,sweater);
    float light=g*.92f+6;
    float cream=min(250.f,g*.66f+103);
    float shade=cream-light;
    paint(light-17+(shade+29)*ivory, light+shade*ivory,
          light+19+(shade-40)*ivory, mask);
}
}
