// Pipe the Fireworks renderer's uncompressed BGRA stream here. Flood only
// outside the two ink silhouettes: white sleeves and cat fur remain opaque.
#include <algorithm>
#include <array>
#include <compression.h>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <vector>

namespace {
constexpr int sheet=2048, left=128, width=456, height=480, scale=4, count=360;
constexpr int total=sheet*sheet;
using RGBA=std::array<uint8_t,4>;
std::vector<RGBA> input(total), tile(width*height);
std::vector<int> queue;
std::vector<uint8_t> wall(total), sky(total);
int tone(const RGBA &p) { return 255-std::min({p[0],p[1],p[2]}); }

void separate() {
    // A large connected area of line or paint belongs to a character.
    // Dots, single strokes and the star glows use coverage from the paint.
    for(int i=0;i<total;i++) wall[i]=tone(input[i])>=45;
    for(int i=0;i<total;i++) if(wall[i]==1){
        wall[i]=2;queue.clear();queue.push_back(i);
        for(size_t k=0;k<queue.size();k++){
            int p=queue[k];
            for(int n:{p-sheet-1,p-sheet,p-sheet+1,p-1,p+1,p+sheet-1,p+sheet,p+sheet+1})
                if(unsigned(n)<total && wall[n]==1){wall[n]=2;queue.push_back(n);}
        }
        if(queue.size()<18000) for(int p:queue)wall[p]=0;
    }
    std::fill(sky.begin(),sky.end(),0);
    queue.clear();queue.push_back(0);sky[0]=1;
    for(size_t k=0;k<queue.size();k++){
        int p=queue[k];
        for(int n:{p-1,p+1,p-sheet,p+sheet})
            if(unsigned(n)<total && !wall[n]&&!sky[n]){sky[n]=1; queue.push_back(n);}
    }
    if(sky[1500*sheet+1340]||sky[754*sheet+927]||sky[1304*sheet+920]||!sky[1560*sheet+1112]){
            fprintf(stderr,"Unexpected silhouette or transparent gap\n");exit(2);
    }
}
RGBA pixel(int p) {
    auto c=input[p];
    int t=tone(c);
    bool edge=sky[p-sheet]||sky[p+sheet]||sky[p-1]||sky[p+1];
    if(!sky[p]&&!edge)return {c[2],c[1],c[0],255};
    if(!t)return {};
    bool ink=wall[p]||wall[p-sheet]||wall[p+sheet]||wall[p-1]||wall[p+1];
    // For the translucent light effects, recover the pigment from the white
    // paper. Keep bright saturated streaks visible after Retina downsampling.
    int a=ink ? std::min(255,(t*255+92)/185) : std::min(255,(t*17+5)/10);
    auto channel=[&](int k) {
        int v=std::max(0,a-(255-c[k]));
        return uint8_t(ink?v:std::min(a,(v*109+50)/100));
    };
    return {channel(2),channel(1),channel(0),uint8_t(a)};
}
void reduce() {
    for(int y=0;y<height;y++) for(int x=0;x<width;x++){
        int c[4]={};
        for(int j=0;j<scale;j++)for(int i=0;i<scale;i++){
            int p=(y*scale+j)*sheet+left+x*scale+i;
            if(p<sheet)continue;
            auto v=pixel(p);
            for(int k=0;k<4;k++)c[k]+=v[k];
        }
        auto &dst=tile[y*width+x];
        for(int k=0;k<4;k++)dst[k]=(c[k]+8)/16;
        if((!x||x==width-1||!y||y==height-1)&&dst[3]>16){
            fprintf(stderr,"Frame clipping at %d,%d\n",x,y);exit(3);
        }
    }
}
}
int main(int argc,char **argv){
    if(argc!=3)return 1;
    FILE *file=fopen(argv[1],"wb");
    if(!file)return 1;
    // Little-endian, four header words, then count+1 offsets. Each frame is
    // independently seekable without inflating the whole clip on outfit change.
    uint32_t header[]={width,height,count,60};
    uint32_t index[count+1]={};
    fwrite(header,sizeof(header),1,file);
    fwrite(index,sizeof(index),1,file);
    std::vector<uint8_t> scratch(compression_encode_scratch_buffer_size(COMPRESSION_LZFSE));
    std::vector<uint8_t> out(tile.size()*4+4096);
    queue.reserve(total);
    for(int frame=0;frame<count;frame++){
        if(fread(input.data(),4,total,stdin)!=total)return 4;
        separate();
        reduce();
        if(!frame){
            FILE *raw=fopen(argv[2],"wb");if(!raw)return 1;
            fwrite(tile.data(),4,tile.size(),raw);fclose(raw);
        }
        size_t length=compression_encode_buffer(out.data(),out.size(),
            reinterpret_cast<const uint8_t*>(tile.data()),tile.size()*4,
            scratch.data(),COMPRESSION_LZFSE);
        if(!length)return 5;
        index[frame]=ftell(file);
        if(fwrite(out.data(),1,length,file)!=length)return 6;
    }
    index[count]=ftell(file);
    fseek(file,sizeof(header),SEEK_SET);
    fwrite(index,sizeof(index),1,file);
    return fclose(file);
}
