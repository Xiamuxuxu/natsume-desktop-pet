// Six-second motion drawing, in the 2048 x 2048 coordinates of the supplied artwork.
// The original palette, ink and paper texture are sampled in each joint's local space.
#include <algorithm>
#include <cstdio>
#include <cstring>
#include <cmath>
#include <cstdlib>
#include <vector>
#include <array>
#include <dispatch/dispatch.h>
using namespace std;
constexpr int W=2048;
using P=float __attribute__((ext_vector_type(2)));
using C=float __attribute__((ext_vector_type(4)));
constexpr C white={255,255,255,1};
constexpr float pi=3.14159265359f;
C rgb(float r,float g,float b){return C{r,g,b,1};}
float saturate(float x){return min(1.f,max(0.f,x));}
float sq(float x){return x*x;}
float cubic(float v){v=saturate(v);return v*v*(3-2*v);}
float smooth(float a,float b,float v){return cubic((v-a)/(b-a));}
float ease(float a,float b,float t){float x=saturate((t-a)/(b-a));return x*x*x*(10+x*(6*x-15));}
float pulse(float t,float a,float b,float c,float d){return ease(a,b,t)*ease(d,c,t);}
float beat(float t,float a,float b,float c){return pulse(t,a,b,b,c);}
template<class T>T mix(T a,T b,float x){return a+(b-a)*x;}
float dot(P a,P b){return a.x*b.x+a.y*b.y;}
float gauss(P p,float x,float y,float w,float h){
    float d=sq((p.x-x)/w)+sq((p.y-y)/h);
    return d<6.f?expf(-d):0;
}
C light(C col,C hue,float strength){return mix(col,hue,saturate(strength));}
struct Rotation{
    float c,s;
    Rotation(float deg=0):c(cosf(deg*pi/180)),s(sinf(deg*pi/180)){}
    P apply(P a)const{return P{c*a.x-s*a.y,s*a.x+c*a.y};}
    P inv(P a)const{return P{c*a.x+s*a.y,c*a.y-s*a.x};}
};
struct Joint {
    P rest,world;
    Rotation r;
    P out(P q)const{return world+r.apply(q-rest);}
    P in(P q)const{return rest+r.inv(q-world);}
};
inline C interpolate(C a,C b,C c,C d,float x) {
    return b+0.5f*x*((c-a)+x*(2*a-5*b+4*c-d+x*(3*(b-c)+d-a)));
}
struct Paint {
    int left,top,w,h;
    vector<C> pixels;
    Paint(int l=0,int t=0,int width=W,int height=W):left(l),top(t),w(width),h(height),pixels(w*h){}
    C &at(int x,int y){return pixels[(y-top)*w+x-left];}
    inline C read(P p)const{
        int x=int(p.x)-left,y=int(p.y)-top;
        if(x<1||x>w-3||y<1||y>h-3)return C{};
        float u=p.x-int(p.x),v=p.y-int(p.y);
        const C *base=pixels.data()+y*w+x;
        auto row=[u](const C* r){return interpolate(r[-1],r[0],r[1],r[2],u);};
        return interpolate(row(base-w),row(base),row(base+w),row(base+w*2),v);
    }
};
Paint page,under(1080,1200,620,780),nearPaw(1320,1540,168,183),farPaw(1110,1490,160,203);
C over(C dst,C src,float opacity=1.f){
    if(src.w<.0001f)return dst;
    return dst+(src-dst*src.w)*opacity;
}
template<size_t N>float curve(float x,const P (&nodes)[N]){
    if(x<=nodes[0].x)return nodes[0].y;
    for(int i=1;i<int(N);i++)if(x<nodes[i].x)
        return mix(nodes[i-1].y,nodes[i].y,(x-nodes[i-1].x)/(nodes[i].x-nodes[i-1].x));
    return nodes[N-1].y;
}
float rimY(float x) {
    const P chin[]={{1189,1510},{1196,1531},{1205,1549},{1219,1566},{1238,1581},{1255,1591},{1279,1601},{1305,1609},{1336,1615},{1365,1616},{1392,1616},{1416,1614},{1439,1610},{1455,1604},{1475,1594},{1497,1578}};
    return curve(x,chin);
}
float rimX(float y){
    const P edge[]={{1490,1188},{1510,1190},{1530,1196},{1540,1200},{1550,1205.5},{1560,1213.5},{1570,1223.5},{1580,1236},{1590,1253},{1600,1276}};
    return curve(y,edge);
}
float rump(float y){
    const P right[]={{1700,1534},{1725,1538},{1745,1540.4},{1763,1540.9},{1778,1539.7},{1790,1537.8},{1800,1535.2},{1810,1532.4},{1820,1528.8},{1830,1523.3},{1840,1516.8},{1850,1508.8},{1860,1499.3},{1872,1482}};
    return curve(y,right);
}
void loadArt(const char* file) {
    vector<unsigned char> bytes(W*W*3);
    auto input=fopen(file,"rb");
    if(!input||fread(bytes.data(),1,bytes.size(),input)!=bytes.size())exit(3);
    fclose(input);
    // Only whiten paper connected to the outside. Leave the enclosed dry-brush texture intact.
    vector<int> edge{0};vector<unsigned char> sky(W*W,0);sky[0]=1;
    for(size_t j=0;j<edge.size();j++){
        for(int i:{edge[j]-1,edge[j]+1,edge[j]-W,edge[j]+W}){
            if(i<0||i>=W*W||sky[i])continue;
            auto col=&bytes[3*i];
            if(min({col[0],col[1],col[2]})>=248){sky[i]=1;edge.push_back(i);}
        }
    }
    for(int i=0;i<W*W;i++)page.pixels[i]=sky[i]?white:rgb(bytes[i*3],bytes[i*3+1],bytes[i*3+2]);
    // Restore the narrow portion of collar and cheek behind the foreground paw.
    const P pawL[]={{1571,1377},{1574,1372},{1580,1369},{1585,1363},{1590,1361},{1597,1360},{1605,1360.7},{1615,1363.5},{1625,1366},{1635,1368},{1645,1369.5},{1655,1373},{1665,1377},{1675,1382},{1683,1389},{1694,1396}};
    const P pawR[]={{1571,1385},{1575,1401},{1580,1408},{1587,1412},{1595,1417},{1600,1422},{1605,1427},{1610,1432},{1615,1437},{1620,1441},{1627,1447},{1634,1452},{1640,1456},{1655,1454},{1683,1433},{1707,1411}};
    for(int iy=1200;iy<1980;iy++)for(int ix=1080;ix<1700;ix++){
        float x=ix,y=iy; C src=page.at(ix,iy),col=src;
        if(x>1324&&x<1484&&y>1546&&y<1714) {
            float l=curve(y,pawL),r=curve(y,pawR);
            float a=smooth(l-1.2f,l+.16f,x)*smooth(r+.62f,r-.72f,x)*smooth(1568,1571,y)*smooth(1703,1684,y);
            if(y<1583)a=max(a,smooth(1371,1375,x)*smooth(1402,1399,x)*smooth(1568,1570,y)*smooth(1583,1577,y));
            if(y<1587)a*=smooth(1569,1571,y);
            if(y>1638)a*=mix(1.f,smooth(r+1,r-15,x),smooth(1639,1650,y));
            float dy=y-rimY(x);
            C shadow=mix(rgb(252,251,246),rgb(230,219,221),smooth(-26,-22,dy));
            C band=mix(rgb(169,68,61),rgb(199,86,74),smooth(4,22,dy));
            band=mix(band,rgb(102,51,41),smooth(14,16,dy));
            band=mix(band,rgb(229,218,214),smooth(20,21.5,dy));
            band=mix(band,rgb(253,252,247),smooth(31,35,dy));
            C patch=mix(shadow,band,smooth(-1,2,dy));
            patch=mix(patch,rgb(99,56,42),smooth(3.7f,2.25f,abs(dy)));
            // Extend the existing painted shadow and bell band along the chin contour.
            float side=smooth(1364,1444,x);
            float sx=1347.2f+5.8f*sinf((x-1348)*.14f);
            float sy=1615.6f+dy*(1.f+side*(dy<0?-.16f:.238f));
            C swatch=page.read({sx,sy});
            patch=mix(patch,swatch,smooth(1451,1410,x));
            if(y>1638&&x>1440)patch=mix(patch,rgb(249,247,240),smooth(1440,1460,x));
            nearPaw.at(ix,iy)=src*a;
            float clean=smooth(l-5,l-2.5f,x)*smooth(r+2,r-.25f,x)*smooth(1563,1568,y)*smooth(1708,1690,y);
            if(y<1584)clean=max(clean,smooth(1367,1372,x)*smooth(1410,1403,x)*smooth(1566,1570,y)*smooth(1584,1579,y));
            if(y>1647)clean=max(clean,smooth(l-24,l-10,x)*smooth(r-5,r-13,x)*smooth(1647,1655,y)*smooth(1703,1688,y));
            clean=max(clean,smooth(l-11,l-3,x)*smooth(1366,1371,x)*smooth(1699,1680,y)*smooth(1562,1570,y)*smooth(r+1,r-6,x));
            col=mix(src,patch,max(a,clean));
        }
        if(x>1115&&x<1266&&y>1493&&y<1690){
            // The far paw tucks behind the jaw. Its inner side continues under the cheek.
            float e=rimX(y),expose=smooth(e-1.2f,e-3.f,x);
            float foot=1204.f-.397f*(y-1658.f);
            float a=smooth(1664,1656,y)*smooth(1522,1527,y)*smooth(1253,1231,x);
            C limb=src;
            if(y<1597){
                float border=1174.f+1.11f*(y-1529.f);
                float mask=smooth(e-7.f,e-2.f,x)*smooth(1545,1555,y);
                C inner=mix(rgb(252,250,244),rgb(115,71,49),smooth(border-5,border-2,x));
                inner=mix(inner,white,smooth(border+1,border+2.7f,x));
                limb=mix(src,inner,mask);
                a*=smooth(border+5,border+2,x);
            } else if(y>1617) a*=mix(1.f,smooth(foot+20,foot+4,x),smooth(1617,1642,y));
            farPaw.at(ix,iy)=limb*a;
            C behind=mix(white,rgb(253,252,248),smooth(foot-1,foot+3,x));
            behind=mix(behind,rgb(111,70,49),smooth(3.6f,2.f,abs(x-foot)));
            if(y<1597){
                float neckEdge=1235.f+.61f*(y-1585.f);
                C chest=mix(rgb(245,238,232),rgb(111,64,45),smooth(neckEdge-3,neckEdge-.5f,x));
                float join=1227-.40f*(y-1597.f);
                chest=mix(chest,rgb(111,70,49),smooth(3.5f,1.6f,abs(x-join)));
                behind=mix(white,chest,smooth(join-3.6f,join-1.2f,x)*smooth(1546,1578,y));
                behind=mix(behind,rgb(112,70,50),smooth(e-3.9f,e-2.2f,x));
            }
            float clean=smooth(1141,1145,x)*smooth(1522,1527,y)*smooth(e-.7f,e-2.8f,x)*smooth(1597,1592,y)*smooth(1245,1234,x);
            col=mix(col,behind,max(a*expose,clean));
        }
        under.at(ix,iy)=col;
    }
}


struct Shot {
    float t,z,breath,lift,look,breeze,hem,smile,blink,focus,shine,alert,lean,lick,light1,light2;
    P chest,apple;
    Joint shoulder,elbow,grip,head,idle,catHead,far,near,wag;
    Shot(float now):t(now) {
        z=t*pi/3;
        breath=.5f-.5f*cosf(2*z);
        lift=pulse(t,.43,1.91,3.45,5.73)-.052f*beat(t,.03,.43,.87);
        look=pulse(t,.08,1.76,3.41,5.93);
        breeze=.62f*sinf(2*z)+.26f*sinf(5*z)+.98f*beat(t,1.84,2.9,4.15);
        hem=.62f*sinf(2*z)+.22f*sinf(4*z)+.96f*beat(t,2.04,3.17,4.51);
        smile=pulse(t,.31,1.61,2.8,5.62);
        blink=pulse(t,3.79,3.905,3.959,4.122);
        focus=pulse(t,.02,1.26,3.59,5.98);
        shine=beat(t,.67,1.43,2.11)+beat(t,2.05,2.46,3.05)+.6f*beat(t,4.03,4.79,5.44);
        chest=P{3.8f*look+1.9f*sinf(z*2),-8.2f*breath-3.6f*lift};
        float sway=-beat(t,1.27,1.78,2.2)+.86f*beat(t,1.78,2.24,2.78)-.15f*beat(t,2.32,2.79,3.32);
        float follow=-beat(t,1.4,1.9,2.33)+.95f*beat(t,1.9,2.35,2.91)-.23f*beat(t,2.4,2.96,3.53);
        float a1=-7.8f*lift+.72f*sway+.2f*breath;
        float a2=a1-4.3f*lift+1.18f*sway;
        P arm={1037,1018},joint={1175,940},hand={1301,816};
        shoulder={arm,arm+chest,Rotation(a1)};
        elbow={joint,shoulder.out(joint),Rotation(a2)};
        grip={hand,elbow.out(hand),Rotation(-.36f*lift+4.85f*follow+.22f*breath)};
        apple=grip.out({1357,552});
        P neck={920,925},rest={755,1041};
        head={neck,neck+chest,Rotation(-3.21f*look-.18f*sinf(z*2))};
        idle={rest,rest+chest,Rotation(2.46f*breath+.93f*lift-.45f*sinf(z*2))};
        alert=pulse(t,.54,1.63,3.4,5.66);
        lean=pulse(t,.68,1.86,3.19,5.51);
        float excitement=beat(t,1.13,1.56,1.97)+.85f*beat(t,1.89,2.23,2.76);
        P chin={1340,1610};
        P reach={-5.2f*lean+.119f*(apple.x-1357),-14.f*alert-2.8f*(1-cosf(z*3))-3.3f*excitement};
        catHead={chin,chin+reach,Rotation(3.15f*lean+.035f*(apple.x-1357)+.55f*sinf(z*2))};
        auto forepaw=[&](bool front){
            float dt=t-(front?.319f:0);
            float up=beat(dt,1.02,1.43,1.83)+.94f*beat(dt,1.79,2.16,2.61);
            float down=beat(dt,.68,1.02,1.39)+beat(dt,1.42,1.8,2.16)+.66f*beat(dt,2.16,2.61,3.08);
            P pivot=front?P{1420,1676}:P{1220,1642};
            float loss=down*8;
            P shift={reach.x*.32f+up*(front?4.f:-4.f),reach.y*.40f-24.4f*up+loss};
            float angle=(front?10.5f:9.0f)*up-7.2f*down+(front?.8f:-.8f)*sinf(z*2);
            return Joint{pivot,pivot+shift,Rotation(angle)};
        };
        far=forepaw(false);near=forepaw(true);
        P base={1518,1831};
        float wave=sinf(4*z)+.23f*sinf(8*z)+.47f*alert*sinf(6*z);
        wag={base,base+P{4.8f*wave,-8.f*sq(wave)},Rotation(18*wave+3.7f*alert)};
        lick=beat(t,3.06,3.57,4.01);
        light1=beat(t,.48,1.39,2.35)+.62f*beat(t,3.08,3.98,5.08);
        light2=beat(t,1.74,2.53,3.61)+.43f*beat(t,4.39,5.06,5.78);
    }
    // The eyes keep their illustrated irises behind moving upper and lower lids.
    C eye(P p,C base,bool right)const{
        float x=p.x,y=p.y;
        float u=(x-(right?1051.f:831.f))/(right?45.f:59.f);
        float center=right?692.f-13*u:729.f-24*u;
        float v=y-center;
        if(abs(u)>1.27f||v< -66||v>74)return base;
        float top=right?(-49+42*u*u+11*u):(-45+40*u*u+3*u);
        float lower=right?(49-40*u*u+10*u):(54-47*u*u+6*u);
        float interior=smooth(1,.62,abs(u))*smooth(top+2,top+22,v)*smooth(lower+4,lower-17,v);
        if(interior>0)base=page.read(p+P{-2.6f*focus,5.4f*focus}*interior);
        if(blink<=.0001f)return base;
        float closure=right?17-11*u*u+4*u:21-14*u*u+5*u;
        float lid=mix(top,closure,blink);
        float thick=(right?6.4f:7.8f)*(1-.36f*blink)*sqrtf(max(0.f,1.f-u*u));
        float bottom=mix(lower+5,closure,blink*blink);
        float grain=(page.read({927+x*.029f,730+y*.041f}).y-232)*.33f;
        C skin=mix(rgb(254,233,206),rgb(253,215,181),smooth(14,85,v)*(right?.62f:.76f));
        skin+=C{grain,grain,grain,0};
        const P ltop[]={{765,722},{779,709},{797,690},{812,681},{835,673},{859,672},{880,677},{893,683},{902,691}};
        const P rtop[]={{1001,668},{1012,658},{1028,647},{1042,640},{1064,637},{1080,643},{1097,658},{1104,676}};
        const P lbottom[]={{766,752},{780,763},{797,781},{815,788},{835,791},{858,787},{878,781},{888,771},{895,752}};
        const P rbottom[]={{1002,696},{1015,724},{1029,746},{1046,750},{1062,749},{1078,745},{1090,728},{1101,684}};
        float y0=right?curve(x,rtop):curve(x,ltop),y1=right?curve(x,rbottom):curve(x,lbottom);
        float erase=smooth(1.176f,1.043f,abs(u))*smooth(y0-5,y0+3,y)*smooth(y1+4,y1-3,y);
        float m=max(smooth(lid+4,lid-.4,v),smooth(bottom+2,bottom+6,v));
        m=max(m,smooth(.82f,.967f,blink));
        C out=mix(base,skin,erase*m*smooth(0,.26,blink));
        float ink=smooth(thick+1.4f,thick-.5f,abs(v-lid))*smooth(1.025,.964,abs(u));
        out=mix(out,rgb(89,53,35),ink*smooth(0,.34,blink));
        return out;
    }
    C candy(P p)const{
        P h=grip.in(p),e=elbow.in(p);
        float bend=smooth(51,-5,dot(h-grip.rest,P{-.735f,.679f}));
        P q=mix(e,h,bend);
        P sleeve=shoulder.in(p);
        float relax=smooth(1120,1236,q.x);
        q=mix(sleeve,q,relax);
        float shift=smooth(1030,1128,q.x)*smooth(1100,1034,p.y);
        q=mix(p-chest,q,shift);
        if(q.y<443|| (q.x<1241-1.02f*max(0.f,q.y-775)&&q.y<879))return white;
        C mark=page.read(q);
        if(q.y<645&&q.x>1266&&shine>.001f) {
            float s=grip.r.s*146;
            float d=gauss(q,1313-s,520+3*lift,23,25);
            float hot=gauss(q,1305-s,530,6,8)+.76f*gauss(q,1412+s*.46f,529,7,10);
            float line=gauss(q,1399+s*.47f,607,14,8);
            mark=light(mark,rgb(255,247,216),shine*(d*.42f+hot*.42f+line*.42f));
        }
        return mark;
    }
    C boy(P p)const{
        float x=p.x,y=p.y;
        P q=p;
        if(y>=1464)return page.read(p);
        if(y<975){
            P h=head.in(p);
            float right=smooth(969,1052,h.x);
            float nape=smooth(873,788,h.x);
            float f=smooth(956-36*right+15*nape,921-36*right,h.y);
            q=mix(p-chest,h,f);
            if(q.y<550||q.x<780||q.x>1106) {
                float a=gauss(q,1139,375,104,49);
                float b=gauss(q,1212,595,79,62)+gauss(q,1171,704,46,75);
                float c=gauss(q,506,745,86,85)+.65f*gauss(q,583,838,58,73);
                float d=gauss(q,830,657,24,62)+.68f*gauss(q,771,804,27,49);
                q-=P{7.3f*a+9.f*b+10.f*c+5.f*d,-10.f*a-8.3f*b+5.f*c+1.2f*d}*breeze;
            }
            if(q.y>=803&&q.y<909&&q.x>894&&q.x<1050){
                float m=gauss(q,916,844,23,29)+gauss(q,1010,827,23,26);
                q+=P{(964-q.x)*.064f*m,4.1f*m-1.5f*gauss(q,961,873,33,29)}*smile;
            }
            if(q.y<305|| (q.x>1149&&q.y<443)||(q.x>1170&&q.y<490)||
               (q.x>1241-1.02f*max(0.f,q.y-775)&&q.y<879))return white;
            C col=page.read(q);
            if(q.y>630&&q.y<802){
                if(q.x>756&&q.x<906)col=eye(q,col,false);
                if(q.x>995&&q.x<1106)col=eye(q,col,true);
            }
            return col;
        }
        q=p-chest*smooth(1422,1065,y);
        if(y>1130){
            float wind=smooth(1152,1414,y)*smooth(1465,1415,y);
            float left=gauss(q,811,1410,142,150),right=gauss(q,1095,1385,87,114);
            q-=P{(left*9.8f+right*10.4f)*hem,(right*-7.75f-left*4.7f)*hem}*wind;
        }
        if(x<848) {
            P arm=idle.in(p);
            float split=smooth(848,754,x)*smooth(1002,1190,y);
            if(q.y>1210){
                const P divide[]={{1210,751},{1220,754},{1230,751},{1240,749},{1260,745},{1280,737},{1320,718},{1350,705},{1380,694},{1440,687}};
                P limb=mix(q,arm,smooth(1208,1290,q.y));
                float side=curve(limb.y,divide);
                float separation=smooth(side+1.7f,side-1.7f,limb.x);
                if(q.x>curve(q.y,divide))separation=0;
                if(q.y>1243&&limb.x>side&&q.x<curve(q.y,divide))return white;
                float pivot=smooth(1218,1277,q.y);
                P rest=mix(q,arm,split*.36f);
                q=mix(rest,mix(q,arm,separation),pivot);
            }else q=mix(q,arm,split*mix(1.f,.36f,smooth(1151,1210,q.y)));
        }
        return page.read(q);
    }


    C stars(P p)const{
        struct Star{float x,y,r,grow,bloom;};
        const Star set[]={
          {1129,243,61,.19f*light2+.083f*sinf(2*z),light2},
          {1247,341,69,.14f*light1+.061f*sinf(2*z),light1},
          {1209,448,43,.20f*light2+.14f*sinf(3*z),light2},
          {1038,261,19, .18f*sinf(3*z),0},
          {1154,317,17, -.18f*sinf(2*z),0},
          {1307,251,22, .13f*sinf(2*z),0},
          {1376,326,17, -.16f*sinf(3*z),0},
          {1318,391,26, -.16f*sinf(2*z),0}
        };
        C color=white;
        int i=0;
        for(auto s:set){
            const float drift[]={8,35,23,6,9,13,15,35};
            P d=p-P{s.x-(i==2?13.f:0.f)*look,s.y-drift[i]*look};float dd=dot(d,d);
            if(dd<sq(s.r*1.45f)) {
                float growth=1+s.grow;
                float radius=sqrtf(dd);
                float alpha=smooth(s.r*1.14f,s.r*.79f,radius/growth);
                C art=page.read(P{s.x,s.y}+d/growth);
                float strength=1+1.96f*s.grow;
                if(i==1)strength+=.12f*light1;
                color-=(white-art)*(alpha*strength);
                color=light(color,rgb(255,222,126),s.bloom*.34f*expf(-dd/sq(s.r*.82f)));
                if(i==1||i==0){
                    float u=saturate((t-(i?1.13f:2.27f))/1.65f);
                    float amp=sq(sinf(pi*u));
                    float ring=(i?76.f:61.f)*(1-sq(1-u))+12;
                    float a=atan2f(d.y,d.x)*12.f;
                    float fire=expf(-sq((radius-ring)/7))*.20f+.56f*expf(-sq((radius-ring-3)/5)-sq(sinf(.5f*a)*5.f));
                    color=light(color,rgb(254,187,73),amp*fire);
                }
            }
            i++;
        }
        return color;
    }
    // A curved stroke of pink follows the moving corner of the mouth.
    C tongue(P p,C art)const{
        if(lick<.00001f||p.y<1488||p.y>1557||p.x<1293||p.x>1365)return art;
        float u=lick;
        P a={1313,1535},b={1316+26*u,1535-22*u},c={1327+13*u,1541-8*u};
        float ds=1e6f;
        for(int i=0;i<12;i++){
            float step=i/12.f;
            auto bez=[&](float f){return mix(mix(a,c,f),mix(c,b,f),f);};
            P p1=bez(step),v=bez(step+1.f/12);
            P vec=v-p1;
            P delta=p-p1-vec*saturate(dot(p-p1,vec)/dot(vec,vec));
            ds=min(ds,dot(delta,delta));
        }
        float d=sqrtf(ds);
        C pink=light(rgb(242,151,149),rgb(255,208,188),.9f*gauss(p,b.x+2,b.y-3,4.7,3));
        C base=mix(art,rgb(125,71,54),smooth(11.8f,9.3f,d));
        return mix(art,mix(base,pink,smooth(8.5f,7.f,d)),smooth(.04,.46,u));
    }
    C cat(P p)const {
        P h=catHead.in(p);
        float follow=smooth(1730,1612,h.y);
        P q=mix(p,h,follow);
        if(q.y<1598){
            float f=gauss(q,1350,1481,163,86);
            q+=P{(1357-apple.x)*.108f,9.3f*alert}*f;
            float turn=gauss(q,1280,1303,41,59);
            float tip=beat(t,.38,.72,1.13)+.67f*beat(t,3.2,3.5,3.89);
            q-=P{-3.8f,4.1f}*(tip*turn);
        }
        if(q.x<1150.f&&q.y<1450)return white;
        float glimmer=0;
        if(q.y>=1415&&q.y<1512){
            float dx=(1357-apple.x)*.061f;
            for(P centre:{P{1266,1450},P{1398,1476}}){
                float iris=gauss(q,centre.x,centre.y,21,18);
                q+=P{dx,2.9f*alert}*iris;
                glimmer+=gauss(q,centre.x-5,centre.y-8,10,10);
            }
        }
        C col=under.read(q);
        if(glimmer>0)col=light(col,rgb(255,247,211),glimmer*(.37f*shine+.17f*alert));
        col=tongue(q,col);
        if(p.y>1712&&p.y<1890&&p.x>1470&&p.x<1624){
            float d=q.x-rump(q.y);
            if(d>0){
                float k=smooth(0,4,d);
                float turn=wag.r.s;
                float height=(19*turn-52*sq(turn))+(d-21)*turn*.82f;
                float sy=p.y-height*smooth(1715,1753,p.y)*smooth(1879,1847,p.y)*smooth(0,23,d);
                float sx=rump(sy)+d/(1+.7f*turn);
                P local={sx,sy};
                C tailInk=page.read(local);
                col=mix(col,tailInk,k*smooth(1715,1735,p.y)*smooth(1885,1865,p.y)*smooth(1624,1599,p.x)*smooth(.1,.9,tailInk.w));
            }
        }
        if(p.x<1290&&p.y>1450&&p.y<1700){
            P local=far.in(p);
            float fade=smooth(1674,1614,local.y);
            local=mix(q,local,fade);
            float edge=smooth(rimX(q.y)-1.2f,rimX(q.y)-4.5f,q.x);
            if(q.y>1591)edge=mix(edge,1.f,smooth(1591,1616,q.y));
            col=over(col,farPaw.read(local),edge);
        }
        if(p.x>=1300&&p.y>1490&&p.y<1735){
            P local=near.in(p);
            col=over(col,nearPaw.read(local));
        }
        return col;
    }
    C draw(int x,int y)const{
        P p={float(x),float(y)};
        if(x<413||x>1659||y<112||y>1921)return white;
        if((y>1250&&x>1134)||(y>1450&&x>1112))return cat(p);
        C out=white;
        if(y<510&&x>949&&x<1440)out=stars(p);
        if(y<276)return out;
        if(y<796){
            if(x<1260)out+=boy(p)-white;
            if(x>1100&&y>366)out+=candy(p)-white;
            return out;
        }
        const P boundary[]={{796,1183},{830,1150},{857,1114},{882,1087},{901,1067},{921,1030}};
        if(x>curve(y,boundary)&&y<1100)return candy(p);
        return boy(p);
    }
    C render(int x,int y)const{
        // A short ease into and out of the rest pose keeps every painted
        // overlap at its exact source position at the cut.
        float phase=smooth(0,.1f,min(t,6-t));
        if(phase==1)return draw(x,y);
        return mix(page.at(x,y),draw(x,y),phase);
    }
};
inline unsigned char channel8(float a){return (unsigned char)clamp(a+.5f,0.f,255.f);}
#ifdef FESTIVAL_BLOOMS
#include "../Fireworks/Blooms.hpp"
#endif
int main(int argc,char **argv){
    if(argc<3)return 2;
    loadArt(argv[1]);
    bool still=argc>3;int count=still?argc-3:360;
    vector<unsigned char> frame(W*W*4,255);
    for(int i=0;i<count;i++){
#ifdef FESTIVAL_BLOOMS
        // Fireworks can extend beyond the actor plate, including the top margin.
        fill_n(frame.data(),W*fireworks::H*4,255);
#endif
        float t=still?atof(argv[i+3]):i/60.f;
        float lead=min(t,6-t);
        float ramp=smooth(0,.22f,lead);
        Shot shot(t>3 ? 6-lead*ramp : lead*ramp);
        unsigned char *data=frame.data();
        const Shot *film=&shot;
        dispatch_apply(226,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t block){
            for(int y=112+8*block;y<120+8*block;y++)for(int x=413;x<1660;x++){
                C col=film->render(x,y);
                int pos=4*(y*W+x);
                data[pos]=channel8(col[still?0:2]);data[pos+1]=channel8(col[1]);data[pos+2]=channel8(col[still?2:0]);
            }
        });
#ifdef FESTIVAL_BLOOMS
        fireworks::paint(frame.data(),t,still);
#endif
        FILE *file=stdout;
        if(still){
            char name[1024];snprintf(name,sizeof(name),"%s/f-%s.rgba",argv[2],argv[i+3]);
            file=fopen(name,"wb");
        }
        if(!file||fwrite(frame.data(),1,frame.size(),file)!=frame.size())return 4;
        if(still)fclose(file);
        else if(i%60==0)fprintf(stderr,"frame %d / %d\n",i,count);
    }
}

