#pragma once
#include "Plaid.hpp"
#include "OpenFront.hpp"

namespace tailoring {
static void dyeBase(int look,int sx,int sy,uint8_t& r,uint8_t& g,uint8_t& b){
    float scale=look==4?225.f/720:270.f/720;
    float x=(sx+.5f)*scale,y=(sy+.5f)*scale;
    if(y<(look==4?65:110))return;
    auto paint=[&](float R,float G,float B,float a){
        auto blend=[&](float base,float to){return uint8_t(clamp(base+(to-base)*a+.5f,0.f,255.f));};
        r=blend(r,R);g=blend(g,G);b=blend(b,B);
    };
    float wool=redWool(r,g,b);
    if(wool>0){
        float light=.46f*r+.54f*g;
        scarf(light+20,weave.threads(sx,sy),wool,r,g,b);
        if(wool>.20f)return;
    }
    if(y<(look==4?85:137))return;
    float leg=smooth((y-(look==4?132:look==2?241:258))/9);
    if(leg>0 && g<112 && r>=b-5 && r-g<15 && g-b<22){
        float amount=leg*smooth((14.f-r+g)/10)*smooth((r-b+7.f)/9);
        paint(g+10,g+2,g,amount);
    }
    float hem=look==4?176:look==2?265:283;
    float reach=look==1?306:look==4?163:223;
    if(y>max(hem,reach))return;
    // Map dark blue to powder blue along the illustrated value ramp. Keep
    // the ink at the edge and roll off the brightest highlights gradually.
    float blue=smooth((b-r-1.f)/12)*smooth((148.f-g)/42)*smooth((hem-y)/10);
    if(blue>0){
        float l=g+(look==4?3:0);
        float edge=smooth((l-14)/35);
        float v=24+.54f*l+edge*(89+48*smooth((l-31)/53));
        paint(v-16*edge,v+1,v+19*edge+3,blue);
        return;
    }
    float sleeve=smooth((reach-y)/10);
    if(look==4)sleeve*=smooth((135-x)/9);
    if(look==2)sleeve*=1-smooth((118-x)/8)*smooth((y-207)/8);
    // Lift the mitten midtones without turning the fastening cords white.
    float glove=smooth((r-g-11.f)/14)*smooth((g-b-5.f)/10)*
        smooth((64.f-r+g)/17)*smooth((g-72.f)/58)*smooth((229.f-g)/36)*sleeve;
    if(glove>0){
        float v=g*.76f+89;
        paint(v+14,v,v-20,glove);
    }
}
static void shade(int look,int sx,int sy,uint8_t& r,uint8_t& g,uint8_t& b){
    dyeBase(look,sx,sy,r,g,b);
    openFront(look,sx,sy,r,g,b);
}
}
