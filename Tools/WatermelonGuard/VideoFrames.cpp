// 0.75: new filmed opening followed by the untouched 0.74 ending.
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <algorithm>
#include <compression.h>
#include <vector>
#include <array>
#include <sys/mman.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/stat.h>
using namespace std;
constexpr int W=1280,H=720,N=W*H,w=912,h=512,n=w*h,frameCount=1026;
using Pixel=array<unsigned char,4>;
using V=float __attribute__((ext_vector_type(2)));
using F=float __attribute__((ext_vector_type(4)));
using Short=short __attribute__((ext_vector_type(2)));
template<class T> const T* readMap(const char* path,size_t size){
 int f=open(path,O_RDONLY);struct stat st;
 if(f<0||fstat(f,&st)||st.st_size!=sizeof(T)*size)abort();
 auto ptr=mmap(nullptr,st.st_size,PROT_READ,MAP_PRIVATE,f,0);close(f);
 if(ptr==MAP_FAILED)abort();
 return (const T*)ptr;
}
static Pixel paper[N],sprite[n],frames[2][N];
static V motion[N/4];
static int q[N];
static unsigned char seen[N];
constexpr int sourceCount=193, lastNew=300, resume=314;
static V shifts[sourceCount];
// Morphological closing is applied only to the flood barrier. Grow the
// exterior back by exactly the same radius, preserving the painted pixels.
static unsigned char temp[N],mask[N];
void grow(unsigned char *out,const unsigned char *src,int r){
 for(int y=0;y<H;y++){
   int sum=0;
   for(int x=-r;x<W;x++){
     if(x+r<W)sum+=src[y*W+x+r];
     if(x>r)sum-=src[y*W+x-r-1];
     if(x>=0)temp[y*W+x]=sum>0;
   }
 }
 for(int x=0;x<W;x++){
   int sum=0;
   for(int y=-r;y<H;y++){
     if(y+r<H)sum+=temp[(y+r)*W+x];
     if(y>r)sum-=temp[(y-r-1)*W+x];
     if(y>=0)out[y*W+x]=sum>0;
   }
 }
}
void registerFrames(const Pixel* film){
 for(int i=0;i<sourceCount;i++){
   const Pixel* p=film+size_t(i)*N;
   int best=INT_MAX,s=0,t=0;
   for(int dy=-3;dy<=3;dy++)for(int dx=-3;dx<=3;dx++){
     int e=0;
     for(int y=599;y<652;y+=2)for(int x=322;x<491;x+=3)
       e+=abs(p[(y+dy)*W+x+dx][1]-film[y*W+x][1]);
     if(e<best)best=e,s=dx,t=dy;
   }
   int heel=0;
   for(int y=636;y<654;y++)for(int x=320;x<375;x++)
     if(p[y*W+x+s][1]<138)heel=y;
   if(heel<638||heel>652)abort();
   shifts[i]=V{float(s),float(heel-646)};
   if(i%20==0||i==(sourceCount-1))fprintf(stderr,"%d offset %d,%d\n",i,s,heel-646);
 }
 float smooth[sourceCount];
 for(int i=0;i<sourceCount;i++){
   float s=0;
   for(int j=-2;j<=2;j++)s+=shifts[clamp(i+j,0,(sourceCount-1))].x*(3-abs(j));
   smooth[i]=s/9;
 }
 for(int i=0;i<sourceCount;i++)shifts[i].x=smooth[i];
}
// An edge-connected flood only removes light paper and the gray floor wash.
// Close pinholes in fine outlines for the flood, not in the artwork.
void matte(const Pixel *p,Pixel *dst){
 fill_n(seen,N,0);
 for(int i=0;i<N;i++){
   auto a=p[i];int l=min({a[0],a[1],a[2]}),r=max({a[0],a[1],a[2]});
   if(l<232 && !(i>W*515&&l>158&&r-l<34&&!(i%W>670&&i%W<830&&i/W<597)))seen[i]=1;
 }
 copy_n(seen,N,mask);
 grow(seen,mask,4);
 int m=0;
 auto visit=[&](int i){if(!seen[i]){seen[i]=2;q[m++]=i;}};
 for(int x=0;x<W;x++){visit(x);visit(N-1-x);}
 for(int y=0;y<H;y++){visit(y*W);visit(y*W+W-1);}
 for(int k=0;k<m;k++){
   int i=q[k];
   if(i>=W)visit(i-W);
   if(i<N-W)visit(i+W);
   if(i>0)visit(i-1);
   if(i<N-1)visit(i+1);
 }
 for(int i=0;i<N;i++){
   seen[i]=seen[i]==2;
 }
 grow(seen,seen,4);
 for(int i=0;i<N;i++){
   // Keep disconnected motion strokes, but not the paper between them.
   bool marks=(i%W>1140 && i/W<379);
   seen[i]=mask[i]?1:seen[i]||marks?2:0;
 }
 for(int i=0;i<N;i++){
   if(seen[i]==2){dst[i]={0,0,0,0};continue;}
   auto a=p[i];
   if(i<=W||i>=N-W-1)abort();
   if(seen[i-1]==2||seen[i+1]==2||seen[i-W]==2||seen[i+W]==2){
     int near=min({int(p[i-1][1]),int(p[i+1][1]),int(p[i-W][1]),int(p[i+W][1]),133});
     int alpha=clamp(255*(255-a[1])/(255-near),0,255);
     for(int c=0;c<3;c++)a[c]=max(0,int(a[c])+alpha-255);
     a[3]=alpha;
   }
   dst[i]=a;
 }
}
inline V field(const Short* a,V p){
 int x=clamp(int(p.x+.5f),0,W/2-1),y=clamp(int(p.y+.5f),0,H/2-1);
 return __builtin_convertvector(a[y*(W/2)+x],V)*V{2.8f/64,2.45f/64}; // calibrated x/y displacement at 1280 x 720
}
void midpoint(const Short *f){
 const Short *g=f+N/4;
 for(int y=0;y<H/2;y++)for(int x=0;x<W/2;x++){
   V p={float(x),float(y)},a=field(f,p),b=field(g,p);
   for(int j=0;j<2;j++){
     a=field(f,p-a*.25f);
     b=field(g,p-b*.25f);
   }
   motion[y*(W/2)+x]=(a-b)*.5f;
 }
}
// A smooth print or a white coat can have little signal in the interior.
// Refine the network's field against the actual outlines, from broad
// shapes down to pencil lines. Resolve both exposures about their midpoint.
constexpr int G=W/2, M=N/4;
static float gray[2][M],blurred[2][M],buf[M];
static V correction[M],smooth[M];
void box(const float *a,float *b,int r){
 for(int y=0;y<H/2;y++){
   float s=0;
   for(int x=-r;x<G;x++){
     if(x+r<G)s+=a[y*G+x+r];
     if(x>r)s-=a[y*G+x-r-1];
     if(x>=0)buf[y*G+x]=s/(2*r+1);
   }
 }
 for(int x=0;x<G;x++){
   float s=0;
   for(int y=-r;y<H/2;y++){
     if(y+r<H/2)s+=buf[(y+r)*G+x];
     if(y>r)s-=buf[(y-r-1)*G+x];
     if(y>=0)b[y*G+x]=s/(2*r+1);
   }
 }
}
inline float lookup(const float *a,float x,float y){
 int k=int(y)*G+int(x);
 float u=x-int(x),v=y-int(y);
 return (a[k]+u*(a[k+1]-a[k]))*(1-v)+(a[k+G]+u*(a[k+G+1]-a[k+G]))*v;
}
void refine(const Pixel *a,const Pixel *b){
 for(int i=0;i<M;i++){
   int pos=(i/G)*2*W+2*(i%G);
   auto ink=[&](const Pixel *p){
     float sum=0;
     for(int k:{pos,pos+1,pos+W,pos+W+1})sum+=int(p[k][3])-int(p[k][1]);
     return sum*.25f;
   };
   gray[0][i]=ink(a);gray[1][i]=ink(b);
   correction[i]=V{};
 }
 for(int level:{4,2,1,0}){
   if(level)for(int k=0;k<2;k++)box(gray[k],blurred[k],level);
   auto A=level?blurred[0]:gray[0],B=level?blurred[1]:gray[1];
   for(int pass=0;pass<2;pass++){
     for(int y=8;y<H/2-8;y+=2)for(int x=68;x<G-8;x+=2){
       int i=G*y+x;
       auto d=motion[i]+correction[i];
       V step=d*.25f;
       float u=x-step.x,v=y-step.y,s=x+step.x,t=y+step.y;
       if(min(u,s)<7||min(v,t)<7||max(u,s)>=G-8||max(v,t)>=H/2-8)continue;
       const int spacing=level>=2?2:1;
       float xx=0,xy=0,yy=0,bx=0,by=0;
       for(int dy=-2*spacing;dy<=2*spacing;dy+=spacing)for(int dx=-2*spacing;dx<=2*spacing;dx+=spacing){
         float err=lookup(A,u+dx,v+dy)-lookup(B,s+dx,t+dy);
         auto both=[&](int xx,int yy){
           return lookup(A,u+xx,v+yy)+lookup(B,s+xx,t+yy);
         };
         float ix=(both(dx+1,dy)-both(dx-1,dy))*.25f;
         float iy=(both(dx,dy+1)-both(dx,dy-1))*.25f;
         xx+=ix*ix;xy+=ix*iy;yy+=iy*iy;bx+=ix*err;by+=iy*err;
       }
       float reg=.016f*(xx+yy)+(level==4?32:160);
       xx+=reg;yy+=reg;
       V delta=V{yy*bx-xy*by,xx*by-xy*bx}*(1.66f/(xx*yy-xy*xy));
       float limit=level+.8f;
       float length2=delta.x*delta.x+delta.y*delta.y;
       if(length2>limit*limit)delta*=limit/sqrtf(length2);
       correction[i]+=delta;
     }
     for(int y=6;y<H/2-5;y+=2)for(int x=66;x<G-5;x+=2){
       int k=y*G+x;
       smooth[k]=.5f*correction[k]+.125f*(correction[k-2]+correction[k+2]+correction[k-2*G]+correction[k+2*G]);
     }
     for(int y=6;y<H/2-5;y++)for(int x=66;x<G-5;x++){
       int k=(y&~1)*G+(x&~1),l=k+(y%2)*2*G,r=(x%2)*2;
       correction[y*G+x]=(smooth[k]+smooth[l]+smooth[k+r]+smooth[l+r])*.25f;
     }
   }
 }
 for(int i=0;i<M;i++)motion[i]+=correction[i];
}
inline V velocity(V p){
 float x=clamp((p.x-.5f)*.5f,0.f,float(W/2-2)),y=clamp((p.y-.5f)*.5f,0.f,float(H/2-2));
 int i=int(y)*(W/2)+int(x);x-=int(x);y-=int(y);
 return (motion[i]*(1-x)+motion[i+1]*x)*(1-y)+(motion[i+W/2]*(1-x)+motion[i+W/2+1]*x)*y;
}
inline F pix(const Pixel* a,int i){
 auto p=a[i];return F{float(p[0]),float(p[1]),float(p[2]),float(p[3])};
}
inline F sample(const Pixel* a,V p){
 if(p.x<0||p.x>=W-1||p.y<0||p.y>=H-1)return F{};
 int i=int(p.y)*W+int(p.x);
 float x=p.x-int(p.x),y=p.y-int(p.y);
 return (pix(a,i)*(1-x)+pix(a,i+1)*x)*(1-y)+(pix(a,i+W)*(1-x)+pix(a,i+W+1)*x)*y;
}
// At the join the ears flatten and the near paw rises. Follow their
// painted outlines where optical flow loses the white-on-white contours.
// Points are (start x, start y, end x, end y) in the two video frames.
void alignJoin(){
 constexpr int marks[][4]={
   {762,347,768,351},{760,416,772,403},{813,367,817,366},
   {893,368,918,366},{949,343,987,368},{955,412,961,424},
   {745,467,754,470},{784,460,793,457},{877,462,882,465},
   {835,561,847,554},{780,528,797,518},{963,457,968,464},
   {878,533,880,529},{823,492,830,496},{958,550,963,558},
   {777,564,753,559},{810,633,771,611},{821,628,789,603},
   {833,617,826,589},{902,639,886,646},{928,622,924,635},
   {1000,398,1007,403},{1112,531,1119,523},{1083,602,1085,607},
   {1053,633,1028,635},{1128,561,1174,567},{1100,637,1162,612},
   {990,622,987,624},{1010,573,1002,580}
 };
 for(int y=153;y<H/2;y++)for(int x=350;x<W/2;x++){
   float sum=0;V v{};
   for(const auto& p:marks){
     float dx=2*x-.5f*(p[0]+p[2]),dy=2*y-.5f*(p[1]+p[3]);
     float r=100+dx*dx+dy*dy,weight=1/(r*r);
     v+=weight*V{float(p[2]-p[0]),float(p[3]-p[1])};
     sum+=weight;
   }
   auto &field=motion[y*G+x];
   field+=clamp((y*2-484.f)/43,0.f,1.f)*(v/sum-field);
 }
}
inline Pixel blend(const Pixel*a,const Pixel*b,V p,float u,bool joining){
 if(joining&&p.x>709 && p.y<439){
   float ear=clamp((439.f-p.y)/36,0.f,1.f);
   u+=ear*(clamp((u-.47f)/.21f,0.f,1.f)-u);
 }
 if(joining && p.x>985 && p.y>495){
   float tail=clamp((p.x-985.f)/54,0.f,1.f)*clamp((p.y-495.f)/54,0.f,1.f);
   u+=tail*(clamp((u-.47f)/.21f,0.f,1.f)-u);
 }
 auto d=velocity(p);
 if(d.x*d.x+d.y*d.y>2){
   d=velocity(p+d*(.5f-u));
   d=velocity(p+d*(.5f-u));
 }
 if(joining){
   // The two fan centres are 38px apart. Guide the flow around the
   // rim and handle as one rotational field, leaving the face alone.
   V at=p+d*(.5f-u);
   V fixed={-38.f+.34f*(at.y-341),-1.f-.34f*(at.x-529)};
   V mid=p+fixed*(.5f-u);
   float r=hypotf(mid.x-529,mid.y-341);
   float weight=clamp((72.f-r)/10,0.f,1.f);
   d+=weight*(fixed-d);
 }
 auto A=sample(a,p-d*u),B=sample(b,p+d*(1-u));
 // At occlusion boundaries avoid leaving a semi-transparent second outline.
 float k=min(1.f,(abs(A.w-B.w)+abs(A.y-B.y))/120);
 float v=u+(u*u*(3-2*u)-u)*(.33f*k);
 if(joining&&p.x>709){
   // The curled tail becomes hidden as the cat raises its paw.
   // Switch the occlusion in a single beat rather than doubling limbs.
   float limb=max(clamp((p.y-488.f)/45,0.f,1.f),clamp((427.f-p.y)/33,0.f,1.f));
   v+=limb*(clamp((u-.505f)/.09f,0.f,1.f)-v);
 }
 auto s=A+(B-A)*v+.5f;
 return Pixel{(unsigned char)s.x,(unsigned char)s.y,(unsigned char)s.z,(unsigned char)s.w};
}

// The paw briefly lies on top of the fan. Route taps above the
// lower contour of the paw to the cat, and those below it to the fruit.
float splitAt(double time,V p){
 if(time>=50 && time<134){
   if(p.y>557) return 694;
   if(p.y>515) return time<61?631:638;
   return 694;
 }
 return 699;
}
int main(int argc,char**argv){
 if(argc!=10)return 1;
 const auto film=readMap<Pixel>(argv[1],sourceCount*N);
 const auto previous=readMap<Pixel>(argv[2],size_t(frameCount)*N);
 const auto maps=readMap<uint32_t>(argv[3],sourceCount+(sourceCount-1)*N/2);
 const auto bridge=readMap<uint32_t>(argv[4],2+N/2);
 for(int i=0;i<sourceCount;i++)if(maps[i]!=i)return 1;
 const auto flow=(const Short*)(maps+sourceCount);
 const auto oldHits=readMap<uint16_t>(argv[6],frameCount*h);
 auto old=fopen(argv[5],"rb");
 uint32_t index[frameCount+5];
 if(!old||fread(index,sizeof index,1,old)!=1||index[0]!=w||index[1]!=h||index[2]!=frameCount||index[3]!=60)return 1;
 registerFrames(film);
 auto video=fopen(argv[7],"wb"),app=fopen(argv[8],"wb"),hit=fopen(argv[9],"wb");
 if(!app||!hit||!video)return 2;
 uint32_t hdr[]={w,h,frameCount,60},offsets[frameCount+1]={};
 fwrite(hdr,sizeof hdr,1,app);fwrite(offsets,sizeof offsets,1,app);
 vector<unsigned char> work(compression_encode_scratch_buffer_size(COMPRESSION_LZFSE)),compressed(sizeof(sprite)+8192);
 int last=-1,minX=w,maxX=0,minY=h,maxY=0;
 matte(film,frames[0]);
 for(int j=0;j<resume;j++){
   // Keep the quick downswing on original exposures. Optical flow
   // cannot track the fan edge as it crosses the paw in these eight frames.
   const double time=j<92?j*58./92:j<=100?58.+j-92:
                     66.+(min(lastNew,j)-100)*126./(lastNew-100);
   int i=j>lastNew?sourceCount-1:min(int(time),sourceCount-2);
   float u=time-i;
   const bool joining=i==sourceCount-1;
   if(joining){
     u=float(j-lastNew)/(resume-lastNew);
     u=u*u*(3-2*u);
   }
   if(last!=i){
     if(joining){
       matte(previous+size_t(resume)*N,frames[1-i%2]);
       midpoint((const Short*)(bridge+2));
     }else{
       matte(film+N*(i+1),frames[1-i%2]);
       midpoint(flow+i*N/2);
     }
     refine(frames[i%2],frames[1-i%2]);last=i;
     if(joining)alignJoin();
   }
   V shift=shifts[i]*(1-u)+(joining?V{}:shifts[i+1])*u;
   auto a=frames[i%2],b=frames[1-i%2];
   auto framePixel=[&](V p){return blend(a,b,p,u,joining);};
   for(int y=0;y<H;y++)for(int x=0;x<W;x++){
     Pixel s{};
     if(x>12&&x<1278&&y>8&&y<690)
       s=framePixel(V{float(x),float(y)}+shift);
     for(int c=0;c<3;c++)s[c]=min(255,255-s[3]+s[c]);
     s[3]=255;paper[y*W+x]=s;
   }
   if(fwrite(paper,sizeof paper,1,video)!=1)return 3;
   int sole=0,crown=h;
   for(int y=0;y<h;y++){
     uint16_t edge=w;
     for(int x=0;x<w;x++){
       V p=V{400.f,647.f}+V{x+.5f-272,y+.5f-489}*(626.f/473.f)+shift-.5f;
       auto s=framePixel(p);
       swap(s[0],s[2]);sprite[y*w+x]=s;
       if(s[3]<65)continue;
       minX=min(minX,x);maxX=max(maxX,x);minY=min(minY,y);maxY=max(maxY,y);
       if(s[3]>=128&&x>=213&&x<=247){sole=y+1;crown=min(y,crown);}
       float boundary=splitAt(time,p);
       if(p.x>boundary&&edge==w)edge=x;
     }
     fwrite(&edge,2,1,hit);
   }
   if(abs(sole-489)>1||minY<3||maxY>=h-3||minX<3||maxX>=w-3){
     fprintf(stderr,"check %d sole %d bounds %d %d %d %d\n",j,sole,minX,minY,maxX,maxY);return 4;
   }
   if(j%100==0||j==resume-1)fprintf(stderr,"frame %d sole %d crown %d bounds %d %d %d %d\n",j,sole,crown,minX,minY,maxX,maxY);
   offsets[j]=ftell(app);
   auto len=compression_encode_buffer(compressed.data(),compressed.size(),(uint8_t*)sprite,sizeof sprite,work.data(),COMPRESSION_LZFSE);
   if(!len||fwrite(compressed.data(),1,len,app)!=len)return 5;
 }
 // Use the original compressed frames and hit boundaries verbatim.
 if(fseek(old,index[resume+4],SEEK_SET))return 6;
 for(int j=resume;j<frameCount;j++){
   offsets[j]=ftell(app);
   size_t len=index[j+5]-index[j+4];
   if(!len||len>compressed.size()||fread(compressed.data(),1,len,old)!=len
        ||fwrite(compressed.data(),1,len,app)!=len
        ||fwrite(oldHits+j*h,2,h,hit)!=h
        ||fwrite(previous+size_t(j)*N,sizeof paper,1,video)!=1)return 7;
 }
 fclose(old);
 offsets[frameCount]=ftell(app);fseek(app,sizeof hdr,SEEK_SET);fwrite(offsets,sizeof offsets,1,app);
 fclose(app);fclose(hit);fclose(video);
}
