// Offline, symmetric Lucas-Kanade registration. Work in midpoint coordinates
// so the same solution can be played backwards. Pins are authored pairs of
// locations (A.x,A.y,B.x,B.y), e.g. wrists, soles, the book and the cat.
#include "SpringTracks.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

typedef float V2 __attribute__((ext_vector_type(2)));
typedef float V4 __attribute__((ext_vector_type(4)));
typedef struct { int w,h; V4 *v; } Plane;
static float dot2(V2 a,V2 b) { return a.x*b.x+a.y*b.y; }
static float dot4(V4 a,V4 b) { V4 p=a*b;return p.x+p.y+p.z+p.w; }
static int bound(int x, int n) { return x<0?0:x>=n?n-1:x; }
static V4 pixel(Plane p,int x,int y){return p.v[bound(y,p.h)*p.w+bound(x,p.w)];}
static V4 readAt(Plane p, float x, float y){
    int i=(int)floorf(x),j=(int)floorf(y);
    float u=x-i,v=y-j;
    return (pixel(p,i,j)*(1-u)+pixel(p,i+1,j)*u)*(1-v)
         + (pixel(p,i,j+1)*(1-u)+pixel(p,i+1,j+1)*u)*v;
}
static Plane downsample(const uint32_t *rgba, int w,int h,int step){
    Plane p={(w+step-1)/step,(h+step-1)/step,NULL};
    p.v=calloc(p.w*p.h,sizeof(V4));
    for(int y=0;y<h;y++)for(int x=0;x<w;x++){
        const uint8_t *c=(const uint8_t*)(rgba+y*w+x);
        float alpha=c[3], luma=(c[0]+2*c[1]+c[2])*0.25f;
        // Retain linework, color and silhouette separately, irrespective of wallpaper.
        p.v[(y/step)*p.w+x/step]+=(V4){luma-0.65f*alpha,0.60f*alpha,c[0]-c[1],c[1]-c[2]};
    }
    for(int i=0;i<p.w*p.h;i++)p.v[i]/=(float)(step*step);
    return p;
}
static V2 pinAt(float x,float y,const float *pins,int n,float *weight) {
    V2 sum=0;float total=0,closest=1e9f;
    for(int i=0;i<n;i++,pins+=4) {
        V2 a={pins[0],pins[1]},b={pins[2],pins[3]};
        V2 delta=(a+b)*0.5f-(V2){x,y};
        float d=dot2(delta,delta);closest=fminf(d,closest);
        float k=1/(d+144); k*=k;
        sum+=k*(b-a);total+=k;
    }
    *weight=n?expf(-closest/900):0;
    return n?sum/total:sum;
}
static V2 readFlow(V2 *flow,int w,int h,float x,float y) {
    x=fminf(w-1,fmaxf(0,x));y=fminf(h-1,fmaxf(0,y));
    int i=fminf(w-2,(int)x),j=fminf(h-2,(int)y);
    V2 *p=flow+j*w+i;float u=x-i,v=y-j;
    return (p[0]*(1-u)+p[1]*u)*(1-v)+(p[w]*(1-u)+p[w+1]*u)*v;
}
void fitSpringTrack(const uint32_t *a,const uint32_t *b,int w,int h,
                    const float *pins, int n,int16_t *track) {
    V2 *field=NULL;
    int pw=0,ph=0;
    for(int step=16;step>=2;step/=2) {
        Plane A=downsample(a,w,h,step), B=downsample(b,w,h,step);
        int W=A.w,H=A.h,N=W*H;
        V2 *v=calloc(N,sizeof(V2)),*tmp=calloc(N,sizeof(V2)),*guide=calloc(N,sizeof(V2));
        float *strength=calloc(N,sizeof(float));
        V4 *m=calloc(N,sizeof(V4)); V2 *res=calloc(N,sizeof(V2));
        for(int y=0;y<H;y++)for(int x=0;x<W;x++) {
            int i=y*W+x;
            guide[i]=pinAt((x+.5f)*step,(y+.5f)*step,pins,n,strength+i)/step;
            v[i]=field?2*readFlow(field,pw,ph,x*.5f-.25f,y*.5f-.25f):guide[i];
        }
        free(field);
        // Iteratively match contours while the smoothness term transports
        // displacements into flat colors and unpainted parts of the cell.
        int rounds=step>=8?14:8;
        for(int it=0;it<rounds;it++) {
            for(int y=0;y<H;y++)for(int x=0;x<W;x++) {
                int i=y*W+x;
                V2 ca=(V2){x,y}-.5f*v[i],cb=ca+v[i];
                V4 s=readAt(A,ca.x,ca.y),t=readAt(B,cb.x,cb.y);
                if(s.y==0 && t.y==0) {m[i]=0;res[i]=0;continue;}
                V4 dx=(readAt(A,ca.x+1,ca.y)-readAt(A,ca.x-1,ca.y)
                    +readAt(B,cb.x+1,cb.y)-readAt(B,cb.x-1,cb.y))*.25f;
                V4 dy=(readAt(A,ca.x,ca.y+1)-readAt(A,ca.x,ca.y-1)
                    +readAt(B,cb.x,cb.y+1)-readAt(B,cb.x,cb.y-1))*.25f;
                V4 d=s-t;
                float k=1/sqrtf(1+dot4(d,d)/2800);
                m[i]=k*(V4){dot4(dx,dx),dot4(dx,dy),dot4(dy,dy),0};
                res[i]=k*(V2){dot4(dx,d),dot4(dy,d)};
            }
            for(int y=0;y<H;y++)for(int x=0;x<W;x++) {
                int i=y*W+x;
                V4 M=0;V2 R=0,mean=0;
                for(int yy=-1;yy<=1;yy++)for(int xx=-1;xx<=1;xx++) {
                    int j=bound(y+yy,H)*W+bound(x+xx,W);
                    float k=(xx==0?2:1)*(yy==0?2:1)/16.f;
                    M+=m[j]*k;R+=res[j]*k;mean+=v[j]*k;
                }
                float reg=step>4?175:320;
                float pin=strength[i]*(step>=8?150:step==4?17:1.5f);
                V2 estimate=(reg*mean+pin*guide[i])/(reg+pin);
                V2 bias=estimate-v[i];
                R-=(V2){M.x*bias.x+M.y*bias.y,M.y*bias.x+M.z*bias.y};
                float a=M.x+reg+pin,c=M.z+reg+pin,b=M.y;
                V2 dv=(V2){c*R.x-b*R.y,a*R.y-b*R.x}/(a*c-b*b);
                tmp[i]=estimate+dv*fminf(.74f,.58f/sqrtf(1e-6f+dot2(dv,dv)));
            }
            V2 *swap=v;v=tmp;tmp=swap;
        }
        field=v;pw=W;ph=H;
        free(A.v);free(B.v);free(tmp);free(guide);free(strength);free(m);free(res);
    }
    for(int y=0;y<=h;y+=4) for(int x=0;x<=w;x+=4) {
        V2 f=readFlow(field,pw,ph,x*.5f-.5f,y*.5f-.5f);
        *track++=(int16_t)lroundf(f.x*128);*track++=(int16_t)lroundf(f.y*128);
    }
    free(field);
}
