#pragma once
// Fit the low leather shoes from the snow-spirit film to the three films
// drawn with tall lace-up boots. All coordinates are in the 720px source.
// Preserve ground contact and the cat hit maps.
namespace tailoring {
struct Ankle {
    float x=0,y=0,angle=0,dir=1,reach=0;
    int area=0;
    float along(float dx,float dy) const {return dy*cosf(angle)-dx*sinf(angle);}
    float across(float dx,float dy) const {return dx*cosf(angle)+dy*sinf(angle);}
};

struct Loafers {
    Ankle foot[2];
    int look,t,x0,y0;
    int gloveBottom[100]={};
    static bool fabric(int i) {
        auto [b,g,r,a]=raw[i];
        return g<165 || (r-g>3 && g-b>4 && g<248);
    }
    // Track each pale turned-down cuff separately. Its centroid and principal
    // axis provide an ankle frame even when the heel lifts off the ground.
    Loafers(int style,int frame):look(style),t(frame),
        x0(style==1?190:style==2?180:86),y0(style==1?714:style==2?655:475){
        constexpr int stride=400;
        uint8_t band[160*stride]={};
        int begin=style==1?51:30;
        int end=style==4?130:style==1?112:150;
        int right=style==4?210:style==1?280:385;
        for(int y=begin;y<end;y++)for(int x=30;x<right;x++){
            auto [b,g,r,a]=raw[(y+y0)*720+x+x0];
            band[y*stride+x]=g>(style==2?132:153) && g-b>=9 && r-g>=7 &&
                r-g<42 && g-b<44 && r<255 && g<238;
        }
        vector<int> q;
        for(int y=begin;y<end;y++)for(int x=30;x<right;x++){
            int start=y*stride+x;
            if(!band[start])continue;
            band[start]=0;
            q.clear();q.push_back(start);
            double sx=0,sy=0,xx=0,xy=0,yy=0;
            for(size_t j=0;j<q.size();j++){
                int i=q[j],u=i%stride,v=i/stride;
                sx+=u;sy+=v;xx+=u*u;xy+=u*v;yy+=v*v;
                for(int step:{-1,1,-stride,stride}){
                    if(!band[i+step])continue;
                    band[i+step]=0;q.push_back(i+step);
                }
            }
            int n=int(q.size());
            if(n<300)continue;
            sx/=n;sy/=n;
            if(style==1 && sy<68)continue; // mittens during the lift
            float theta=.5*atan2(2*(xy/n-sx*sy),xx/n-sx*sx-yy/n+sy*sy);
            Ankle a;
            a.x=x0+sx;a.y=y0+sy;a.angle=theta;a.area=n;
            if(n>foot[0].area){foot[1]=foot[0];foot[0]=a;}
            else if(n>foot[1].area)foot[1]=a;
        }
        if(style==1 && t>=14 && t<=38){
            // The mitten descends in front of the right shin. Follow the
            // lower ink stroke above the light cuff, one column at a time.
            for(int col=0;col<100;col++){
                int x=x0+155+col;
                for(int y=81;y>=52;y--){
                    auto [b,g,r,a]=raw[(y+y0)*720+x];
                    if(g<64 || r-g>28){
                        gloveBottom[col]=y+y0-1;
                        break;
                    }
                }
            }
        }
        if(style==4){
            // The second shin is behind the snow sculpture.
            foot[1]={x0+max(180.f,foot[0].x-x0+67),y0+82.f,.24f,1,0,600};
        }
        if(style==2){
            // During three crossovers the moving heel goes behind the front
            // shin. Only a sliver of the lining remains to sample.
            for(int cross:{50,118,178}){
                int offset=t-cross;
                if(offset< -4 || offset>3)continue;
                float progress=(offset+4)/7.f;
                foot[1]={x0+294-67*progress,y0+98+progress*6,
                         -.69f+progress*.46f,1,0,850};
            }
        }
        for(auto& a:foot){
            if(style==1){
                bool left=a.x<x0+165;
                float turn=clamp((t-(left?102:115))/float(left?9:10),0.f,1.f);
                a.dir=left?.42f-turn*1.17f:.93f-turn*1.29f;
                a.angle*=.34f;
                a.reach=91-10*abs(a.dir);
            }else if(style==2){
                // Partly occluded cuffs have a steeper apparent angle.
                a.angle=clamp(a.angle,-.76f,.43f);
                if(a.area<1000 && a.angle>0)a.angle=0;
                a.dir=-clamp(1.f+min(a.angle,0.f)*.96f,.32f,1.f);
                a.reach=83-6*abs(a.dir);
            }else{
                a.angle*=.52f;
                a.dir=.72f;
                a.reach=70;
            }
        }
    }
    void draw(int x,int y,uint8_t& r,uint8_t& g,uint8_t& b,int& alpha) const {
        if(y<y0+32 || x<x0+30 || x>x0+(look==2?390:look==1?295:226))return;
        int i=y*720+x;
        bool lining=look==4 && y<y0+125 && x<x0+183 && g<252 && r>b+5 && g>=120;
        if(alpha>=240 && !fabric(i) && !(look==2 && g<228 && r>=g) && !lining)return;
        float best=1e8f,u=0,v=0;
        const Ankle* fit=nullptr;
        for(const auto& a:foot){
            if(!a.area)continue;
            float dx=x-a.x,dy=y-a.y;
            float ax=a.across(dx,dy),ay=a.along(dx,dy);
            float run=clamp((ay-25)/48,0.f,1.f);
            float off=ax-a.dir*run*17;
            float cost=abs(off)+max(0.f,-ay)*.53f+max(0.f,ay-a.reach)*1.5f;
            if(&a==foot+1 && look==2)cost+=7;
            if(cost<best){best=cost;fit=&a;u=ax;v=ay;}
        }
        if(!fit || best>88 || v< -48)return;
        const auto& a=*fit;
        float dir=a.dir,L=a.reach;
        if(alpha<240){
            // Suppress only antialiased remnants beyond the trimmed rim.
            if(look==1 && abs(v)<20 && abs(u)>33 && abs(u)<44 &&
               (t>=40 || x<x0+231) && g>155)alpha=0;
            return;
        }
        if(look==4){
            // The bent knee and blue coat cover the rear ankle. Their
            // existing linework separates the two legs as the pose changes.
            auto [B,G,R,A]=raw[i];
            if(B>R || y<y0+53 || (y<y0+122 && R-G<7 && G<125))return;
            if(v< -22 && !lining && G<120)return;
        }
        if(look==1){
            if(x>=x0+155 && x<x0+255 && y<=gloveBottom[x-x0-155])return;
            if(t<38 && x>x0+235 && y<y0+130)return;
            if(t<38 && x>x0+230 && y>y0+121 && r-g<18)return;
            if(t<38 && x>x0+246 && y>y0+160)return;
            if(t>=14 && t<=38 && x>x0+160 && y<y0+58)return;
        }
        auto sat=[](float v){return clamp(v,0.f,1.f);};
        auto sq=[](float v){return v*v;};
        // Locate ink near the real outer edge. Interior boot laces and the
        // original wool seam are replaced completely by trouser fabric.
        bool edge=false;
        for(int d:{-3,3,-2160,2160}){
            if(i+d>=0 && i+d<N && !fabric(i+d)){edge=true;break;}
        }
        if(edge && g<66 && v>24)return;
        float hem=L*.405f-1.9f*cosf(u*.095f)+u*.037f;
        float crease=v-hem;
        float value;
        if(crease<0){
            float fade=sat((v+39)/16);
            if(look==4)fade=sat((v+24)/20)*sat((y-y0-56)/24.f);
            if(g>128 || lining)fade=1;
            // Trim the protruding fleecy rim only on a free edge. Where feet
            // cross, the far trouser or the sculpture must remain opaque.
            float side=abs(u)-(look==1?33.f:look==2?32.f:30.f);
            int outward=u>0?1:-1;
            bool open=abs(v)<26 && !fabric(i+outward*10) && raw[i+outward*10][1]>235;
            if(open && side>0 && (look!=1 || t>=40 || x<x0+231) && (look!=4 || u<0)){
                float cut=sat((side-.1f)/2)*sat((26-abs(v))/7);
                alpha=int(alpha*(1-cut)+.5f);
                if(!alpha)return;
            }
            float seam=abs(u+15*dir-.11f*v);
            float line=abs(v-hem+11+.32f*u);
            value=68-13*sq(u/37)+7*cosf(.13f*u+.35f)+5*sinf(.09f*u+.07f*v)
                -18*expf(-seam*.32f)-23*expf(-line*.32f)*sat((u+24)/20)
                -12*sat(1-abs(v-2-u*.23f)/7)*sat((8-u)/20)
                -20*sat((crease+3)/2);
            if(look==2 && fit==foot+1)value-=9;
            if(look==4)value-=3;
            value=clamp(value,22.f,82.f);
            if(edge || (open && side> -1.8f && side<2))value=25;
            auto blend=[&](int old,float n){return uint8_t(old+(n-old)*fade+.5f);};
            r=blend(r,value+10);g=blend(g,value+1);b=blend(b,value-4);
            return;
        }
        // Curved leather strap and apron seam follow the toe. Preserve the
        // sole's perspective by measuring down to the ink at the snowline.
        float toe=dir*(look==4?20.f:26.f);
        float z=u-toe;
        float t=crease/(L-hem);
        float mid=u-toe*(.44f+.50f*t);
        float strap=crease-8-.010f*mid*mid+.115f*dir*mid;
        float toeY=v-L+23;
        float arch=hypotf(z/24,toeY/13);
        float shine=expf(-sq((z+6)/14)-sq((toeY+1)/4));
        float shade=61+13*cosf(mid*.057f)-23*sat(-mid*dir/40)-21*expf(-crease*.16f);
        value=shade+shine*50;
        if(abs(mid)<24 && abs(strap)<4)value+=13;
        if(abs(mid)<25 && abs(abs(strap)-4)<1.05f)value-=36;
        if(abs(mid)<24 && abs(strap)<1)value-=13;
        if(arch<1.09f && arch>.94f && toeY> -5)value-=26;
        if(arch<.94f && arch>.84f && toeY> -5)value+=13;
        if(crease<2)value=18;
        int bottom=14;
        if(v>45){
            for(int k=1;k<=13 && y+k<H;k++)if(!fabric(i+k*720)){bottom=k;break;}
        }
        if(bottom<=9)value=bottom<3 || bottom>=8?16:34;
        if(edge)value=min(value,35.f);
        value=clamp(value,14.f,146.f);
        r=uint8_t(value+min(28.f,value*.39f));
        g=uint8_t(value);b=uint8_t(value*.73f);
    }
};
}
