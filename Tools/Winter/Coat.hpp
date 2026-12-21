// Match the camel overcoat, cable knit and slate scarves from WinterSnowball.
// Retain the original moving contours, occlusion, cuff folds and lighting.
// Work in source resolution, before antialiasing and premultiplication.
#pragma once
namespace tailoring {
struct Front {int t; float center,collar,hem,lean;};
static Front pose(int look,int t){
    if(look==2)return {t,149,157,256,-.036f};
    if(look==4)return {t,86,106,150,-.046f};
    static constexpr Front keys[]={
        {0,140,163,270,-.016f},{8,141,165,270,-.03f},
        {14,144,174,273,-.044f},{21,147,185,277,-.058f},
        {31,147,190,277,-.054f},{38,146,183,277,-.05f},
        {45,141,172,273,-.05f},{52,139,166,271,-.021f},
        {66,142,164,270,-.012f},{85,140,164,270,-.02f},
        {106,136,164,270,-.015f},{115,133,164,270,0},
        {121,128,164,270,0},{130,123,164,270,0},
        {140,121,164,270,0},{152,120,164,270,0},{192,120,164,270,0}
    };
    auto k=keys;while(k[1].t<t)++k;
    float u=float(t-k->t)/(k[1].t-k->t);
    auto mix=[&](float a,float b){return a+(b-a)*u;};
    return {t,mix(k->center,k[1].center),mix(k->collar,k[1].collar),
        mix(k->hem,k[1].hem),mix(k->lean,k[1].lean)};
}
static float smooth(float v){v=clamp(v,0.f,1.f);return v*v*(3-2*v);}
static void shade(int look,Front p,int sx,int sy,uint8_t& r,uint8_t& g,uint8_t& b){
    float scale=look==4?225.f/720:270.f/720;
    float x=(sx+.5f)*scale,y=(sy+.5f)*scale;
    if(y<(look==4?67:116))return;
    auto paint=[&](float R,float G,float B,float a){
        auto blend=[&](float base,float to){return uint8_t(clamp(base+(to-base)*a+.5f,0.f,255.f));};
        r=blend(r,R);g=blend(g,G);b=blend(b,B);
    };
    // Wool. Reject the warmer ochre of fur, cheeks and mittens.
    float wool=smooth((r-g-27)/29.f)*smooth((r-g-1.68f*(g-b)-4)/25)*smooth((180.f-g)/55);
    if(wool>0){
        float l=.37f*r+.63f*g;
        paint(l*.81f-5,l*.93f+5,l*.97f+16,wool);
        if(wool>.35f)return;
    }
    if(y<(look==4?86:140))return;
    float d=y-p.collar,dx=x-p.center-p.lean*d,u=abs(dx);
    float hem=p.hem-y;
    float leg=smooth((y-(look==4?132:look==2?241:258))/9);
    if(leg>0 && g<112 && r>=b-5 && r-g<15 && g-b<22){
        float mix=leg*smooth((14.f-r+g)/10)*smooth((r-b+7.f)/9);
        paint(g*1.04f+14,g*.84f+2,g*.70f-1,mix);
    }
    if(y>p.hem+(look==4?24:6) || g>166)return;
    float blue=smooth((b-r+.5f)/11)*smooth((145.f-g)/32);
    float grey=g;
    if(blue>0){
        // Map the navy cloth's compressed shadows back to warm camel.
        float l=grey+(look==4?4:0);
        float light=clamp((l-24)/48,0.f,1.f);
        float edge=smooth((l-15)/29);
        float v=32+edge*(91+light*66)+.39f*(l-60);
        paint(v+22*edge+14,v,v-22*edge-5,blue);
    }
    if(u>33 || d< -6)return;
    // Protect the outline of a mitten, paw or the snow figure whenever it
    // passes across the front. The old toggles have lower, neutral highlights.
    int occlusion=0;
    for(int oy=-6;oy<=6;oy+=3)for(int ox=-6;ox<=6;ox+=3){
        auto [B,G,R,A]=raw[(sy+oy)*720+sx+ox];
        if((G>169 && R>196) || (R>=172 && R-G>26 && G>125 && G-B>16) ||
           (R-G>68 && G-B<23))occlusion++;
        if(occlusion>=4)return;
    }
    // The crouch exposes just the V of the sweater between both arms.
    if(look==4){
        float front=p.t<125 ? 87 : 85;
        if(x<front-16 || x>front+13 || y<99 || y>151)return;
        bool trim=blue>.5f || (r<134 && g<96 && b<84 && r-g<42);
        float dist=abs(x-front+.05f*d);
        if(!trim || (p.t<137 && y>116 && y<141))return;
        if(p.t>=137 && y<117)return;
        if(d>=0 && d<41 && dist<8){
            float v=8*cos(1.6f*x)+5*cos(1.7f*y)-13*dist/8;
            if(dist>7)v-=107;
            if(d>31)v-=30;
            paint(226+v,197+v,158+v,.98f);
        } else if(d>26 && dist>=8 && dist<13 && r<130 && g<96 && b<84){
            paint(205,172,140,.96f);
        }
        return;
    }
    if(d< -5 || hem<1.3f || u>29)return;
    // Only the area under the hands is exposed after the lift.
    float top=-4;
    if(look==1){
        if(p.t<=6 && d<36)top=36;
        if(p.t>=46)top=clamp(212.f+(p.t-46)*3,212.f,226.f)-p.collar;
        if(p.t>=11 && p.t<=46 && d>9){
            float edge=.58f*d-33+max(0,p.t-39)*2;
            float lower=278-max(0,p.t-32)*4.f;
            if(dx<edge && y<lower+.32f*dx && dx>edge-34)return;
        }
        if(p.t>=46 && p.t<115 && d<50)return;
    }
    if(d<top)return;
    float depth=clamp((d-18)/(p.hem-p.collar-18),0.f,1.f);
    float width=(look==2?11.f:14.5f)+depth*3+max(0.f,32-hem)*.21f;
    if(look==2 && dx<0)width*=.72f;
    float seam=u-width;
    // Erase the old horizontal duffle fasteners in the exposed placket.
    bool fastener=(u<(look==2?22:26) && d>3 && hem>24 && r<198 && g<167 && b<160 && r-g<57 && r-b<97);
    if(look==2 && dx< -11 && d<56)fastener=false;
    if(look==1 && p.t>=125 && dx< -11 && hem>30)fastener=false;
    if(u<12 && d>4 && hem>24 && r-g<53 && r-b<80 && g<171)fastener=true;
    if(blue<.48f && !fastener)return;
    if(seam<0){
        if(hem<35){
            float crease=11*expf(-abs(dx)*.7f)+5*sinf(.34f*dx+.12f*hem);
            float band=hem>28?17:0;
            paint(96-crease-band,67-crease-band,49-crease-band,1);
        }else{
            float border=abs(hem-44);
            float cord=sin(.91f*dx+.8f*cos(.5f*d));
            float twist=cos(.79f*d+.72f*abs(remainderf(dx,9.f)));
            float stitch=hem<44?10*cos(1.6f*dx):10*cord+9*twist;
            float shade=stitch-19*expf(seam*.38f)-17*smooth((8-d)/10);
            if(border<.55f || hem<36)shade-=53;
            paint(239+shade,213+shade,176+shade,1);
        }
    }else if(seam<12.f && fastener && blue<.94f){
        paint(205,174,141,1);
    }
    // Folded notch lapels and tiny horn buttons along the left opening.
    if(d<36 && seam>=0){
        float edge=d<6?7+.52f*d:d<10?10-1.4f*(d-6):10.7f-.39f*(d-10);
        if(seam<edge)paint(231,201,167,.9f);
        if(abs(seam-edge)<.62f)paint(87,58,44,.85f);
    }
    if(abs(seam)<.7f)paint(73,49,38,.96f);
    if(dx<0 && seam>1 && seam<10){
        float yb=min(abs(hem-40),abs(hem-59));
        float rad=hypotf((seam-5)*1.22f,yb*.82f);
        if(rad<2.35f)paint(85,55,42,1);
        if(rad<1.38f)paint(160,116,82,1);
    }
}
}
