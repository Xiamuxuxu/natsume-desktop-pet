#include "SpringMotion.h"
#include <math.h>
#include <stdlib.h>

typedef float Vector __attribute__((ext_vector_type(2)));
static inline uint32_t mixRGBA(uint32_t a,uint32_t b,unsigned f) {
    const unsigned mask=0xff00ff;
    return ((((a&mask)*(256-f)+(b&mask)*f)>>8)&mask)
          | ((((a>>8)&mask)*(256-f)+((b>>8)&mask)*f)&~mask);
}
static inline uint32_t readPixel(const uint32_t *p,int w,int h,float x,float y) {
    if(x<0||y<0||x>=w-1||y>=h-1)return 0;
    int i=(int)x,j=(int)y;
    unsigned u=(x-i)*256,v=(y-j)*256;
    p+=j*w+i;
    return mixRGBA(mixRGBA(p[0],p[1],u),mixRGBA(p[w],p[w+1],u),v);
}
static inline Vector trackPoint(const int16_t *track, int i) {
    return (Vector){track[2*i],track[2*i+1]}*(1.f/64);
}
static Vector readTrack(const int16_t *track,int cols,int rows,Vector p) {
    float x=fminf(cols-1,fmaxf(0,p.x*.25f)),y=fminf(rows-1,fmaxf(0,p.y*.25f));
    int i=fminf(cols-2,(int)x),j=fminf(rows-2,(int)y),n=j*cols+i;
    float u=x-i,v=y-j;
    return (trackPoint(track,n)*(1-u)+trackPoint(track,n+1)*u)*(1-v)
          +(trackPoint(track,n+cols)*(1-u)+trackPoint(track,n+cols+1)*u)*v;
}
// Solve for the midpoint of each moving feature, then sample both registered
// drawings along its trajectory. Alpha is blended in premultiplied space.
void springInbetween(const uint32_t *a,const uint32_t *b,uint32_t *dst,
                      int w,int h,const int16_t *track,float t,float ink) {
    const int cols=w/4+1,rows=h/4+1;
    Vector line[2][cols];
    const unsigned mix=(unsigned)(ink*256+.5f);
    for(int j=0;j<rows;j++) {
        Vector *bottom=line[j&1],*top=line[(j+1)&1];
        for(int i=0;i<cols;i++) {
            Vector p={4*i,4*j},v=trackPoint(track,j*cols+i);
            for(int k=0;k<3;k++)v=readTrack(track,cols,rows,p+(.5f-t)*v);
            bottom[i]=v;
        }
        if(j==0)continue;
        for(int y=j*4-4;y<j*4;y++) {
            float f=((y&3)+.5f)*.25f;
            Vector left=top[0]+(bottom[0]-top[0])*f;
            for(int i=1;i<cols;i++) {
                Vector right=top[i]+(bottom[i]-top[i])*f;
                Vector d=(right-left)*.25f,v=left+.5f*d;
                for(int x=4*i-4;x<4*i;x++,v+=d){
                    float ax=x-t*v.x,ay=y-t*v.y;
                    uint32_t ca=mix<256?readPixel(a,w,h,ax,ay):0;
                    uint32_t cb=mix>0?readPixel(b,w,h,ax+v.x,ay+v.y):0;
                    dst[y*w+x]=mixRGBA(ca,cb,mix);
                }
                left=right;
            }
        }
    }
}
