// Bake the supplied 1080px white-paper animation as random-access premultiplied RGBA.
#include <compression.h>
#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>
using Pixel = std::array<uint8_t,4>;
constexpr int size=1080, width=400, height=496, frames=600, left=220, top=50;
static Pixel image[size*size], tile[width*height];
static uint8_t exterior[size*size];
static int queue[size*size];
static int tone(Pixel p) { return 255-std::min({p[0],p[1],p[2]}); }

static bool matte() {
    // Only remove paper connected to the outside, preserving white fur and clothes.
    for (int i=0; i<size*size; ++i) {
        Pixel p=image[i];
        // The raised paw meets the cheek along a faint line. Protect the fur
        // there without thickening the wash of the spirit or the floor shadow.
        const bool fur = i%size > 554 && i/size > 568 && i/size < 945;
        const int threshold = p[2]>p[0]+14 ? 58 : (fur ? 43 : 76);
        exterior[i]=tone(p)>=threshold ? 0 : 1;
    }
    int tail=1;
    queue[0]=0;exterior[0]=2;
    for(int head=0;head<tail;++head){
        int i=queue[head];
        for(int n:{i-1,i+1,i-size,i+size}){
            if(unsigned(n)<size*size && exterior[n]==1){exterior[n]=2;queue[tail++]=n;}
        }
    }
    // Check points inside both the seated and airborne silhouettes.
    return exterior[763*size+724]!=2 && exterior[822*size+739]!=2 &&
           exterior[791*size+703]!=2 && exterior[838*size+742]!=2 &&
           exterior[255*size+464]!=2 && exterior[521*size+384]!=2;
}
static Pixel extract(int i) {
    Pixel p=image[i];
    const int t=tone(p);
    const bool outside=exterior[i]==2;
    if(!outside && exterior[i-1]!=2 && exterior[i+1]!=2 &&
       exterior[i-size]!=2 && exterior[i+size]!=2)return p;
    if(t<=4)return {};
    const bool blue=p[2]>p[0]+6 && p[1]>p[0]+3;
    const int alpha=blue ? std::min(255,(t-3)*3) : std::min(255,(t-4)*255/169);
    auto pigment=[&](int k){return uint8_t(std::clamp(alpha-255+int(p[k]),0,alpha));};
    return {pigment(0),pigment(1),pigment(2),uint8_t(alpha)};
}
int main(int argc,char **argv) {
    if(argc!=3)return 1;
    FILE *out=fopen(argv[1],"wb");
    if(!out)return 1;
    uint32_t header[]={width,height,frames,60},offsets[frames+1]={};
    fwrite(header,sizeof(header),1,out);fwrite(offsets,sizeof(offsets),1,out);
    std::vector<uint8_t> work(compression_encode_scratch_buffer_size(COMPRESSION_LZFSE));
    std::vector<uint8_t> compressed(sizeof(tile)+4096);
    for(int frame=0;frame<frames;++frame) {
        if(fread(image,sizeof(image),1,stdin)!=1 || !matte()){
            fprintf(stderr,"missing frame or open outline at %d\n",frame);return 2;
        }
        for(int y=0;y<height;++y)for(int x=0;x<width;++x){
            const int i=(top+2*y)*size+left+2*x;
            const Pixel a=extract(i),b=extract(i+1),c=extract(i+size),d=extract(i+size+1);
            auto &dst=tile[y*width+x];
            for(int k=0;k<4;k++)dst[k]=(a[k]+b[k]+c[k]+d[k]+2)/4;
            if((!x||x==width-1||!y||y==height-1) && dst[3]>16){
                fprintf(stderr,"clipping at %d: %d,%d\n",frame,x,y);return 3;
            }
        }
        if(frame==0){
            FILE *still=fopen(argv[2],"wb");
            if(!still||fwrite(tile,sizeof(tile),1,still)!=1||fclose(still))return 4;
        }
        offsets[frame]=ftell(out);
        size_t n=compression_encode_buffer(compressed.data(),compressed.size(),
            reinterpret_cast<uint8_t*>(tile),sizeof(tile),work.data(),COMPRESSION_LZFSE);
        if(!n||fwrite(compressed.data(),n,1,out)!=1)return 5;
    }
    offsets[frames]=ftell(out);
    fseek(out,sizeof(header),SEEK_SET);
    if(fwrite(offsets,sizeof(offsets),1,out)!=1)return 6;
    return fclose(out);
}
