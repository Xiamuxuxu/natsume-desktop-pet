#include "PetWarp.h"
#include <math.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>

// Interpolate two pairs of premultiplied channels at once, retaining alpha at fuzzy edges.
static inline uint32_t blend(uint32_t a, uint32_t b, uint32_t weight) {
    const uint32_t mask = 0x00ff00ff;
    uint32_t low = (((a & mask) * (256 - weight) + (b & mask) * weight) >> 8) & mask;
    uint32_t highA = (a >> 8) & mask, highB = (b >> 8) & mask;
    uint32_t high = (highA * (256 - weight) + highB * weight) & ~mask;
    return low | high;
}

static inline void warpCells(const uint32_t *source, uint32_t *output, int width, int height,
                             const float *offset, int cols, int rows, int firstCol, int firstY) {
    float cellWidth = (float)width / cols;
    for (int y = firstY; y < height; y++) {
        float gridY = (y + 0.5f) * rows / height;
        int row = (int)gridY;
        float fy = gridY - row;
        for (int col = firstCol; col < cols; col++) {
            int start = (int)ceilf(col * cellWidth - 0.5f);
            int end = col + 1 == cols ? width : (int)ceilf((col + 1) * cellWidth - 0.5f);
            int i = 2 * (row * (cols + 1) + col);
            int below = i + 2 * (cols + 1);
            float leftX = offset[i] + (offset[below] - offset[i]) * fy;
            float leftY = offset[i+1] + (offset[below+1] - offset[i+1]) * fy;
            float rightX = offset[i+2] + (offset[below+2] - offset[i+2]) * fy;
            float rightY = offset[i+3] + (offset[below+3] - offset[i+3]) * fy;
            float dx = (rightX - leftX) / cellWidth, dy = (rightY - leftY) / cellWidth;
            float local = start + 0.5f - col * cellWidth;
            float sx = start - leftX - local * dx, sy = y - leftY - local * dy;
            for (int x = start; x < end; x++, sx += 1 - dx, sy -= dy) {
                if (sx < 0 || sy < 0 || sx >= width-1 || sy >= height-1) {
                    output[y*width+x] = 0;
                    continue;
                }
                int ix = (int)sx, iy = (int)sy;
                const uint32_t *p = source + iy*width + ix;
                uint32_t fx = (uint32_t)((sx-ix)*256), fyPixel = (uint32_t)((sy-iy)*256);
                output[y*width+x] = blend(blend(p[0],p[1],fx),blend(p[width],p[width+1],fx),fyPixel);
            }
        }
    }
}

void drawPetWarp(const uint32_t *source, uint32_t *output, int width, int height,
                 const float *offset, int cols, int rows) {
    warpCells(source, output, width, height, offset, cols, rows, 0, 0);
}

void drawIsolatedPetWarp(const uint32_t *source, uint32_t *output, int width, int height,
                         const float *offset, int cols, int rows, float left, float top) {
    // The interpolated offset cannot exceed the extrema at mesh vertices.
    // Include the antialiased edge and a bilinear sample on its outside.
    float dx = 0, dy = 0;
    for (int i = 0; i < (cols + 1) * (rows + 1); i++) {
        dx = fminf(dx, offset[2*i]);
        dy = fminf(dy, offset[2*i+1]);
    }
    int firstCol = (int)fmaxf(0, (left + dx - 3) * cols / width);
    int firstY = (int)fmaxf(0, top + dy - 3);
    memset(output, 0, (size_t)width * height * sizeof(*output));
    warpCells(source, output, width, height, offset, cols, rows, firstCol, firstY);
}

static inline float unit(float v) { return fminf(1, fmaxf(0, v)); }
static inline uint32_t mixPixel(uint32_t a, uint32_t b, float t) {
    return blend(a, b, (uint32_t)(unit(t) * 256));
}
static inline uint32_t sample(const uint32_t *p, int w, int h, float x, float y) {
    x = fminf(w-2, fmaxf(0,x));
    y = fminf(h-2, fmaxf(0,y));
    int ix = (int)x, iy = (int)y;
    const uint32_t *s = p + iy*w + ix;
    uint32_t fx = (uint32_t)((x-ix)*256);
    return mixPixel(blend(s[0],s[1],fx), blend(s[w],s[w+1],fx), y-iy);
}

// Estimate the lid from nearby skin, excluding hair, lashes and eye whites.
// Blending across several neighbouring samples avoids stretching a crease down the lid.
static uint32_t lidSkin(const uint32_t *src, int w, int h, float left, float y,
                        float eyeWidth, float band, float u) {
    float red=0, green=0, blue=0, weight=0;
    for (int j=0; j<3; j++) {
        for (int i=0; i<=12; i++) {
            float t=(float)i/12;
            uint32_t p=sample(src,w,h,left+t*eyeWidth,y+band*j);
            const unsigned char *c=(const unsigned char *)&p;
            if (c[3]<245 || c[0]<215 || c[1]<165 || c[2]<138 ||
                c[0]-c[1]<7 || c[0]-c[1]>64 || c[1]-c[2]<3 || c[1]-c[2]>49) continue;
            float k=1/(0.11f+(u-t)*(u-t));
            red+=c[0]*k; green+=c[1]*k; blue+=c[2]*k; weight+=k;
        }
    }
    unsigned char rgba[4]={253,224,199,255};
    if (weight>0) {
        rgba[0]=(unsigned char)(red/weight+0.5f);
        rgba[1]=(unsigned char)(green/weight+0.5f);
        rgba[2]=(unsigned char)(blue/weight+0.5f);
    }
    uint32_t result;
    __builtin_memcpy(&result,rgba,sizeof(result));
    return result;
}

void drawPetEyeDirected(const uint32_t *src, uint32_t *face, int w, int h,
                float left, float top, float ew, float eh, float tilt,
                float closure, float glance, int smiling, float down) {
    // The lash, iris and cheek texture are sampled from this particular drawing.
    int x0 = (int)fmaxf(0,ceilf(left)), x1 = (int)fminf(w-1,floorf(left+ew));
    int y0 = (int)fmaxf(0,ceilf(top)), y1 = (int)fminf(h-1,floorf(top+eh));
    for (int x=x0; x<=x1; x++) {
        float u = (x-left)/ew;
        float arch = sinf(3.141593f*u);
        float lid = 0.58f + 0.10f*arch + tilt*(u-0.5f);
        float open = 1.0f - 0.96f*closure;
        float upper = lid*(1-open), lower = upper+open;
        uint32_t upperSkin = closure>0 && !smiling ? lidSkin(src,w,h,left,top,ew,-eh*0.07f,u) : 0;
        uint32_t lowerSkin = closure>0 && !smiling ? lidSkin(src,w,h,left,top+eh,ew,eh*0.07f,u) : 0;
        float side = unit(fminf(u,1-u)*14);
        for (int y=y0; y<=y1; y++) {
            float v=(y-top)/eh;
            uint32_t orig=src[y*w+x];
            if (closure==0 && ((glance==0 && down==0) || smiling)) {
                face[y*w+x]=orig;
                continue;
            }
            float feather = side*unit(fminf(v,1-v)*14);
            if (smiling) {
                // The existing curved smile tightens briefly without opening the eyes.
                float bend=eh*0.12f*arch*closure*sinf(3.141593f*v);
                face[y*w+x]=mixPixel(orig,sample(src,w,h,x,y+bend),feather);
                continue;
            }
            uint32_t skin=mixPixel(upperSkin,lowerSkin,v);
            if (closure>0) {
                const unsigned char *a=(const unsigned char *)&skin, *b=(const unsigned char *)&orig;
                float difference=fmaxf(abs(a[0]-b[0]),fmaxf(abs(a[1]-b[1]),abs(a[2]-b[2])));
                skin=mixPixel(orig,skin,unit((difference-9)/26));
            }
            uint32_t paint=skin;
            if (v>=upper && v<=lower) {
                float sy=(v-upper)/open;
                float aperture=arch*arch*sinf(3.141593f*sy);
                float sx=x-glance*ew*0.073f*aperture;
                paint=sample(src,w,h,sx,top+(sy-0.095f*down*aperture)*eh);
            }
            // Fade the compressed iris into one gently bowed lash at full closure.
            float shut=unit((closure-0.72f)/0.26f);
            if (shut>0) {
                float line=unit(0.55f+eh*0.034f*arch-fabsf(v-lid)*eh);
                const unsigned char rgba[4]={91,64,46,255};
                uint32_t ink;
                __builtin_memcpy(&ink,rgba,sizeof(ink));
                uint32_t closed=mixPixel(skin,ink,line*unit(arch*3.5f));
                paint=mixPixel(paint,closed,shut);
            }
            face[y*w+x]=mixPixel(orig,paint,feather);
        }
    }
}

void drawPetEye(const uint32_t *src, uint32_t *face, int w, int h,
                float left, float top, float ew, float eh, float tilt,
                float closure, float glance, int smiling) {
    drawPetEyeDirected(src, face, w, h, left, top, ew, eh, tilt, closure, glance, smiling, 0);
}

// One vector for both drawings, plus a small continuity correction at
// either endpoint. The two samples meet along the same moving contour.
typedef struct { int16_t dx, dy; int8_t ax, ay, bx, by; } StrollNode;
typedef float StrollPair __attribute__((ext_vector_type(4)));
enum { FilmW=450, FilmH=580, GridX=91, GridY=117, Cell=5 };
static inline StrollPair nodeMotion(StrollNode n, float phase) {
    float x=n.dx/32.f, y=n.dy/32.f;
    float cx=(n.ax+(n.bx-n.ax)*phase)/12.f, cy=(n.ay+(n.by-n.ay)*phase)/12.f;
    return (StrollPair){-phase*x-cx,-phase*y-cy,(1-phase)*x-cx,(1-phase)*y-cy};
}
static inline StrollPair interpolatedMotion(const StrollNode *grid, int x, int y, float t) {
    StrollNode n=grid[y*GridX+x];
    float u=x+((0.5f-t)*(n.dx/32.f)-(n.ax+(n.bx-n.ax)*t)/12.f)/Cell;
    float v=y+((0.5f-t)*(n.dy/32.f)-(n.ay+(n.by-n.ay)*t)/12.f)/Cell;
    u=fminf(GridX-1.001f,fmaxf(0,u));
    v=fminf(GridY-1.001f,fmaxf(0,v));
    int i=(int)u, j=(int)v;
    const StrollNode *p=grid+j*GridX+i;
    StrollPair a=nodeMotion(p[0],t), b=nodeMotion(p[GridX],t);
    a+=(nodeMotion(p[1],t)-a)*(u-i);
    b+=(nodeMotion(p[GridX+1],t)-b)*(u-i);
    return a+(b-a)*(v-j);
}
static inline uint32_t filmSample(const uint32_t *p,float x,float y) {
    if (x<0 || y<0 || x>=FilmW-1 || y>=FilmH-1) return 0;
    int ix=(int)x, iy=(int)y;
    const uint32_t *s=p+iy*FilmW+ix;
    if (!(s[0]|s[1]|s[FilmW]|s[FilmW+1])) return 0;
    uint32_t fx=(uint32_t)((x-ix)*256);
    return blend(blend(s[0],s[1],fx),blend(s[FilmW],s[FilmW+1],fx),(uint32_t)((y-iy)*256));
}
void drawStrollFrame(const uint32_t *first,const uint32_t *second,uint32_t *out,
                     const void *field,float t,int turn) {
    const StrollNode *grid=field;
    StrollPair rows[2][GridX];
    for(int x=0;x<GridX;x++) rows[0][x]=interpolatedMotion(grid,x,0,t);
    // Local translation error at the occlusion boundary of two drawings.
    // Carry it gradually across the exposure. Endpoints stay on their marks.
    float drift = (turn==3 ? 1.45f : turn==4 ? 0.90f : 0.0f)*(t<0.5f ? t:t-1);
    const uint32_t dissolve=(uint32_t)(t*256);
    const uint32_t occlusion=(uint32_t)(t*t*(3-2*t)*256);
    for(int j=0;j<GridY-1;j++) {
        StrollPair *top=rows[j%2], *bottom=rows[(j+1)%2];
        for(int i=0;i<GridX;i++) bottom[i]=interpolatedMotion(grid,i,j+1,t);
        for(int k=0;k<Cell;k++) {
            int y=j*Cell+k;
            float fy=k/(float)Cell;
            StrollPair left=top[0]+(bottom[0]-top[0])*fy;
            for(int i=0;i<GridX-1;i++) {
                StrollPair right=top[i+1]+(bottom[i+1]-top[i+1])*fy;
                StrollPair delta=(right-left)/(float)Cell;
                for(int x=i*Cell;x<(i+1)*Cell;x++,left+=delta) {
                    float sampleX=x;
                    if (turn==3 && x<200) {
                        float u=fminf(1,fmaxf(0,(y-316)/37.f))*fminf(1,fmaxf(0,(489-y)/37.f));
                        sampleX+=drift*u;
                    } else if (turn==4 && x>209) sampleX+=drift;
                    uint32_t a=filmSample(first,sampleX+left.x,y+left.y);
                    uint32_t b=filmSample(second,sampleX+left.z,y+left.w);
                    if (turn) {
                        // Already registered ink overlaps. Keep a single silhouette
                        // where the hand occludes the satchel or the paws overlap.
                        float threshold=0.5f;
                        if (turn==2) {
                            if (x<202) threshold=y<332 ? 0.53f:0.50f;
                            else threshold=0.49f;
                        }
                        out[y*FilmW+x]=t<threshold ? a:b;
                        continue;
                    }
                    uint32_t w=abs((int)(a>>24)-(int)(b>>24))>100 ? occlusion : dissolve;
                    out[y*FilmW+x]=blend(a,b,w);
                }
                left=right;
            }
        }
    }
}

// Lock the supporting foot to a world-space point while the other leg
// passes behind it. The hip and hem stay on their original path.
void plantStrollFoot(uint32_t *out,float centre,float weight) {
    int bottom=0, mass=0,total=0;
    for (int y=576;y>551;y--) {
        if (bottom && bottom-y>4) break;
        for (int x=1;x<197;x++) if ((out[y*FilmW+x]>>24)>128) {
            if (!bottom) bottom=y;
            total+=x;
            ++mass;
        }
    }
    if (mass<10) return;
    float offset=weight*fmaxf(-10,fminf(10,centre-(float)total/mass));
    uint32_t row[206];
    for (int y=463;y<FilmH;y++) {
        uint32_t *src=out+y*FilmW;
        memcpy(row,src,sizeof(row));
        float u=fminf(1,(y-463)/73.f);
        float d=offset*u*u*(3-2*u);
        for (int x=10;x<195;x++) {
            float at=x-d;
            int j=(int)at;
            src[x]=blend(row[j],row[j+1],(uint32_t)((at-j)*256));
        }
    }
}

// Sample the registered head along its own clock, joining at the collar
// over a short band of unmarked skin. No second head is composited.
void followStrollGaze(uint32_t *out, const uint32_t *glance, float lift) {
    for(int y=168;y<334;y++){
        float q=fminf(1,fmaxf(0,(334-y)/15.f));
        uint32_t w=(uint32_t)(256*q*q*(3-2*q));
        for(int x=5;x<197;x++){
            uint32_t a=filmSample(glance,x,y-lift);
            int i=y*FilmW+x;
            out[i]=w==256?a:blend(out[i],a,w);
        }
    }
}

// Both buffers are premultiplied. A linear combination keeps opaque
// overlaps opaque and avoids a pulse in brightness at the handoff.
void mixStrollPoses(uint32_t *film, const uint32_t *walk, float fraction) {
    const uint32_t w = (uint32_t)(fraction*256.f+0.5f);
    for (int i=0;i<FilmW*FilmH;i++) film[i]=blend(film[i],walk[i],w);
}
