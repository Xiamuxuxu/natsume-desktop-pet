#pragma once
namespace tailoring {
// Coordinates in a 180-unit crop of the torso. The collar, waist and
// bottom of the opening move independently as the character bends down.
struct Front {
    float neckX,neckY,waistX,waistY,hemX,hemY;
};
struct Arm {
    float elbowX,elbowY,cuffX,cuffY,radius;
};
template<class T> struct Key {int t; T value;};
template<size_t n> static array<float,n> sample(const Key<array<float,n>>* p,int frame){
    while(p[1].t<frame)++p;
    float t=float(frame-p->t)/(p[1].t-p->t);
    auto a=p->value;
    for(size_t i=0;i<n;i++)a[i]+=(p[1].value[i]-a[i])*t;
    return a;
}
static Front front;
static Arm arm;
static int timeIndex;
static void fitFront(int look,int frame){
    timeIndex=frame;
    if(look==2){
        // The last toggle is visible through the entire walk. Track its
        // two warm ends in the undyed source, including the loop splice.
        float sumX=0,sumY=0,total=0;
        for(int j=564;j<607;j++)for(int i=346;i<456;i++){
            auto [b,g,r,a]=raw[j*W+i];
            if(r<54 || r>128 || r-g<11 || g-b<3 || g>97)continue;
            float x=(i-260)*9.f/13,y=(j-400)*9.f/13;
            sumX+=x;sumY+=y;total++;
        }
        float x=total<30?98:clamp(sumX/total,93.f,105.f);
        float y=total<30?128:clamp(sumY/total,119.f,136.f);
        front={x-1,y-111,x-3,y+6,x-7,y+65};
        return;
    }
    static constexpr Key<array<float,6>> lift[]={
        {0,{107,22,104,131,102,191}}, {7,{108,23,105,131,102,191}},
        {14,{114,36,105,139,98,196}}, {21,{118,52,106,146,96,202}},
        {30,{119,62,108,149,96,205}}, {35,{117,60,106,148,95,204}},
        {41,{111,47,102,139,95,199}}, {46,{107,31,102,134,98,194}},
        {52,{105,24,101,131,99,191}}, {70,{106,24,105,131,104,191}},
        {100,{104,24,101,131,100,191}}, {110,{98,24,95,131,94,191}},
        {120,{90,24,88,131,87,191}}, {132,{84,24,83,131,82,191}},
        {150,{80,24,80,131,80,191}}, {192,{80,24,80,131,80,191}}
    };
    static constexpr Key<array<float,6>> kneel[]={
        {0,{98,47,72,124,78,155}}, {29,{98,47,72,124,78,155}},
        {33,{106,48,80,125,86,158}}, {37,{116,52,85,129,91,162}},
        {42,{116,52,85,129,91,162}}, {47,{111,47,88,125,92,162}},
        {80,{111,47,88,125,92,162}}, {87,{105,46,87,125,92,162}},
        {99,{105,46,87,125,92,162}}, {107,{116,64,92,133,91,162}},
        {127,{116,64,92,133,91,162}}, {131,{112,54,91,131,91,163}},
        {135,{102,46,80,124,84,163}}, {143,{94,39,76,124,82,169}},
        {180,{94,39,76,124,82,169}}, {187,{102,41,87,128,89,166}},
        {192,{105,45,92,132,96,166}}
    };
    // Keep the near sleeve in front of the opening. The ivory cuff and
    // moving mitten are segmented separately from the source colours.
    static constexpr Key<array<float,5>> carry[]={
        {0,{34,77,69,66,21}}, {4,{33,79,69,71,21}}, {7,{34,86,70,92,21}},
        {10,{35,100,72,125,20}}, {13,{43,103,76,151,21}},
        {16,{48,101,88,169,22}}, {21,{52,100,104,184,23}},
        {30,{55,97,113,192,23}}, {34,{54,104,111,181,23}},
        {38,{51,103,111,156,23}}, {41,{49,100,115,138,23}},
        {44,{44,93,107,121,23}}, {47,{42,86,105,103,22}},
        {51,{41,81,101,85,22}}, {56,{39,79,93,78,22}},
        {70,{40,79,89,82,22}}, {79,{38,80,82,89,22}},
        {105,{37,80,77,90,22}}, {112,{32,79,63,87,22}},
        {119,{23,79,42,76,22}}, {192,{17,70,28,66,21}}
    };
    static constexpr Key<array<float,5>> sculpt[]={
        {0,{30,104,76,96,22}}, {25,{30,104,76,96,22}},
        {28,{30,107,75,108,22}}, {31,{29,105,68,118,22}},
        {33,{39,102,74,123,22}}, {36,{53,97,106,129,22}},
        {38,{56,99,118,135,22}}, {41,{56,99,118,135,22}},
        {43,{55,109,97,125,22}}, {45,{44,107,82,100,22}},
        {73,{44,105,81,96,22}}, {78,{44,105,81,96,22}},
        {84,{34,83,64,69,21}}, {90,{33,77,61,57,21}},
        {96,{33,79,65,65,21}}, {100,{32,87,65,85,21}},
        {104,{47,104,79,116,21}}, {108,{54,109,85,132,22}},
        {126,{54,109,85,132,22}}, {129,{50,106,78,127,21}}, {131,{45,104,70,115,21}},
        {133,{40,101,64,95,21}}, {135,{37,101,68,74,22}}, {139,{40,89,76,64,22}},
        {145,{42,87,77,58,22}}, {180,{42,87,77,58,22}},
        {187,{49,97,82,74,22}}, {192,{49,97,82,74,22}}
    };
    auto [nx,ny,wx,wy,hx,hy]=sample(look==1?lift:kneel,frame);
    front={nx,ny,wx,wy,hx,hy};
    auto [ex,ey,cx,cy,rad]=sample(look==1?carry:sculpt,frame);
    arm={ex,ey,cx,cy,rad};
}
// Distance to the near sleeve. Snap the guide to the ink on each side so
// its cast shadow follows the hand even when the wrist changes direction.
static float sleeveDistance(float x,float y,int sx,int sy,float scale){
    float u=arm.cuffX-arm.elbowX,v=arm.cuffY-arm.elbowY;
    float dx=x-arm.elbowX,dy=y-arm.elbowY;
    float t=clamp((u*dx+v*dy)/(u*u+v*v),0.f,1.f);
    dx-=t*u;dy-=t*v;
    float len=hypotf(dx,dy),d=len-arm.radius;
    if(abs(d)>10)return d;
    float best=0,score=0;
    for(int i=-9;i<=9;i++){
        int px=sx+int(roundf(dx*i/(scale*len)));
        int py=sy+int(roundf(dy*i/(scale*len)));
        float ink=34-raw[py*W+px][1]-.22f*(i+d)*(i+d);
        if(ink>score){score=ink;best=i+d;}
    }
    return d-clamp(best,-8.f,8.f)-1;
}
static bool foreground(int look,float x,float y,int sx,int sy,float scale){
    int t=timeIndex;
    if(look==1){
        if(t>=76 && t<=119 && y<99)return true;
        if(t>=120 && t<=147 && y<85)return true;
        if(t>147 && y<100+16*smooth((t-149.f)/6))return true;
        if(t>=53 && t<76 && y<54 && x>90)return true;
        if(t>=117 && y<99+18*smooth((t-149.f)/6) && x>87)return true;
    }
    if(look==4 && t>=139 && y<74)return true;
    if(look!=2 && sleeveDistance(x,y,sx,sy,scale)<0){
        auto [b,g,r,a]=raw[sy*W+sx];
        if(!(look==1 && t>=37 && t<=44 && y<116 && x<117 && r>b+12))return true;
    }
    // Preserve fur, knit scarves and gloves along with their dark outlines.
    // A neighbourhood vote excludes individual pale pixels on old toggles.
    bool nearHand=false;
    if(look==1){
        // Neither the ivory toggle cords nor the V under the original
        // collar belong to the moving gloves.
        float hx=arm.cuffX+(t<11?24:21),hy=arm.cuffY+(t<5?-13:t<10?1:t<16?16:t<38?24:t<45?13:1);
        nearHand=hypotf((x-hx)*.85f,y-hy)<31 || (t<6 && x>114 && y>32 && y<84)
                || (t>55 && y<110);
    }else if(look==4){
        nearHand=hypotf(x-arm.cuffX-20,y-arm.cuffY+(t>=134?23:t>=79 && t<=99?7:1))<29
                || (t>=132 && y<77 && x>105) || (t>=103 && t<=133 && y>94 && x>71);
    }else nearHand=y>58 && y<117 && x>93;
    int votes=0;
    for(int j=-4;j<=4;j+=2)for(int i=-4;i<=4;i+=2){
        auto [b,g,r,a]=raw[(sy+j)*W+sx+i];
        bool wool=r-g>61 && g-b<24;
        bool fur=g>188 || (g>151 && b>159 && r>137);
        bool hand=nearHand && g>124 && r>158 && r-g>13 && g-b>10;
        if(look==4 && nearHand && g>98 && r-g>18 && g-b>10 && r>132)hand=true;
        if(look==2 && x>76 && y<100 && r>196 && r-g>45)hand=true;
        if(look==1 && y<front.neckY+12 && abs(x-front.neckX)<9 && !wool && t<46)continue;
        if(look==2 && ((y<45 && x<104 && r<195) || y>119) && !wool)continue;
        if(look==1 && t<45 && !nearHand && x<129 && y>front.neckY+7 && !wool)continue;

        if(wool || fur || hand)votes++;
        if(votes>=5)return true;
    }
    return false;
}
// Remove tiny disconnected highlights from the old cords and preserve
// coherent glove and fur contours. Store the matte only during baking.
static int visibility[H+1][W+1];
static void prepareFront(int look,int frame){
    fitFront(look,frame);
    float scale=look==1?.6f:look==2?9.f/13:.75f;
    int left=look==2?260:look==4?160:200;
    int top=look==4?280:400;
    for(int j=top;j<top+(look==4?240:360);j++){
        int sum=0;
        for(int i=left;i<left+(look==4?240:300);i++){
            float x=(i+.5f-left)*scale,y=(j+.5f-top)*scale;
            if(abs(x-front.waistX)<68 && y>=front.neckY-14 && y<=front.hemY+8)
                sum+=foreground(look,x,y,i,j,scale);
            visibility[j+1][i+1]=visibility[j][i+1]+sum;
        }
    }
}
static float coverage(int x,int y,int radius){
    int a=x-radius,b=x+radius+1,c=y-radius,d=y+radius+1;
    return float(visibility[d][b]-visibility[c][b]-visibility[d][a]+visibility[c][a])/((b-a)*(d-c));
}
static void openFront(int look,int sx,int sy,uint8_t& r,uint8_t& g,uint8_t& b){
    float scale=look==1?.6f:look==2?9.f/13:.75f;
    float x=(sx+.5f-(look==2?260:look==4?160:200))*scale;
    float y=(sy+.5f-(look==4?280:400))*scale;
    auto [nx,ny,wx,wy,hx,hy]=front;
    float d=y-ny;
    if(d< -8 || y>hy+3 || abs(x-wx)>64)return;
    float depth=clamp(d/(wy-ny),0.f,1.f);
    float lower=clamp((y-wy)/(hy-wy),0.f,1.f);
    float center=nx+(wx-nx)*depth+(hx-wx)*lower;
    float side=x-center;
    float unit=look==4?.8f:1.f;
    float width=(look==2?19.f:look==4?15.f:20.f)
               +unit*(3.8f*depth*depth+10*lower*lower-2.1f*sinf(depth*3.14f));
    if(look==2 && side<0)width*=.83f;
    float seam=(abs(side)-width)/unit;
    float bottom=hy-y-.08f*abs(side);
    if(seam>19 || bottom< -3)return;
    if(look==4){
        auto [B,G,R,A]=raw[sy*W+sx];
        if(y>134 && R>B-3 && G<112 && R-G<12 && G>42 && x<89)return;
        if(timeIndex>181 && y>134 && x<101 && B<R+5 && G>32 && R-G<12)return;
    }
    float occlusion=coverage(sx,sy,5);
    if(occlusion>.42f)return;
    float shadow=coverage(sx,sy-5,11);

    auto paint=[&](float R,float G,float B,float a=1.f){
        auto blend=[&](float base,float to){return uint8_t(clamp(base+(to-base)*a+.5f,0.f,255.f));};
        r=blend(r,R);g=blend(g,G);b=blend(b,B);
    };
    float u=side/unit;
    float hem=(wy-y)/unit-.005f*u*u;
    float belt=hem+1.2f*sinf(.11f*u+.3f);
    if(seam<=0){
        if(belt>0){
            // Curved ribbed waistband, cable-knit centre and soft shadows
            // under the scarf and turned edges of the coat.
            float yarn=u+1.4f*sinf(.064f*d)+.024f*hem;
            float stitch=cosf(yarn*.63f);
            float cable=cosf(.69f*hem+.95f*abs(remainderf(yarn,10.f)));
            float texture=3*stitch+2.8f*cable-6*smooth((-stitch-.65f)*3);
            float shade= -22*expf(seam*.21f)-18*smooth((18-d)/16)+3*sinf(u*.15f);
            if(belt<12)texture=6*cosf(u*1.27f)-3;
            if(abs(belt-12)<1)shade-=25;
            if(belt<1.25f)shade-=73;
            float value=shade+texture-23*shadow;
            paint(249+value,236+value,213+value);
        }else{
            // Model the trouser fly and separate creases as the legs move.
            float z=-belt;
            float crease=u+1.6f*sinf(z*.077f);
            float fold=abs(z-20+.68f*abs(crease));
            float shade=5*sinf(.25f*u-.045f*z)-16*expf(-abs(crease)*.64f)
                -18*expf(-fold*.6f)-19*expf(.25f*seam)-14*smooth((10-z)/4);
            if(z>18 && abs(crease)<(z-18)*.13f)shade-=22;
            float fade=smooth((bottom+3)/10);
            if(g>87 || abs(int(r)-b)>24 || bottom>1)fade=1;
            paint(79+shade,69+shade,63+shade,fade);
        }
    }else{
        // Extend the facing past the old fasteners. Blend only into
        // undisturbed cloth away from the opening and retain the pockets.
        float edge=look==4?18:look==2?19:17;
        float fill=smooth((edge-seam)/6)*smooth((bottom-1)/9);
        float value=(look==4?164:look==2?171:185)+6*sinf(d*.08f+u*.09f)
                   -16*expf(-seam*.39f)-10*smooth((18-d)/16);
        paint(value-15,value,value+21,fill);
        float h=d/unit;
        if(h>=0 && h<55){
            float lapel=h<10?10+.6f*h:h<17?16-1.36f*(h-10):15.5f-.43f*(h-17);
            if(seam<lapel)paint(value-7,value+9,value+27);
            if(abs(seam-lapel)<.86f || (abs(h-17)<.86f && seam>6 && seam<16))
                paint(54,63,82);
        }
        if(side<0 && seam<13){
            float distance=hypotf((seam-7)*1.17f,min(abs(hem-14),abs(hem-42)));
            if(distance<4.1f)paint(43,41,48);
            if(distance<2.85f)paint(110,102,97);
        }
    }
    if(abs(seam)<1.15f)paint(45,42,51);
}
}
