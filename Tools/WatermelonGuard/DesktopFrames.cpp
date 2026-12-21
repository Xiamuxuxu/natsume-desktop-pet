// Input: two 2x premultiplied RGBA surfaces per sample, in top-left order.
// Output: SummerFrames' seekable LZFSE stream and visible hit spans per row.
#include <algorithm>
#include <array>
#include <compression.h>
#include <cstdint>
#include <cstdio>
#include <vector>

constexpr int width = 592, height = 512, count = 576, fps = 60;
// Keep individual coverage changes at the antialiased paw, fruit and fan.
constexpr int hitEdges = 7; // WatermelonGuard.hitStride / sizeof(uint16_t)
using Pixel = std::array<uint8_t, 4>;
static Pixel actor[width*height*4], cat[width*height*4], tile[width*height];

int main(int argc, char **argv) {
    if (argc != 3) return 1;
    FILE *out = fopen(argv[1], "wb"), *hit = fopen(argv[2], "wb");
    if (!out || !hit) return 1;
    uint32_t header[] = {width, height, count, fps}, offsets[count+1] = {};
    if (fwrite(header,sizeof(header),1,out)!=1 || fwrite(offsets,sizeof(offsets),1,out)!=1) return 2;
    std::vector<uint8_t> work(compression_encode_scratch_buffer_size(COMPRESSION_LZFSE));
    std::vector<uint8_t> compressed(sizeof(tile)+4096);
    int left=width, top=height, right=0, bottom=0;
    for (int frame=0; frame<count; ++frame) {
        if (fread(actor,sizeof(actor),1,stdin)!=1 || fread(cat,sizeof(cat),1,stdin)!=1) return 3;
        // A protruding paw can wrap below the fan. Visible ownership across
        // a row can alternate from Natsume to paw, fan, then cat again.
        uint16_t boundary[height][hitEdges];
        int crown=height, sole=0;
        for (int y=0; y<height; ++y) {
            std::fill_n(boundary[y],hitEdges,width);
            int transitions=0;
            for (int x=0; x<width; ++x) {
                int sum[4]={}, catAlpha=0;
                const int p=4*y*width+2*x;
                for (int i : {p,p+1,p+2*width,p+2*width+1}) {
                    const auto &a=actor[i], &b=cat[i];
                    for (int k=0; k<4; ++k)
                        sum[k]+=a[k]+((255-a[3])*b[k]+127)/255;
                    catAlpha+=(255-a[3])*b[3];
                }
                auto &pixel=tile[y*width+x];
                for (int k=0; k<4; ++k) pixel[k]=(sum[k]+2)/4;
                if (pixel[3]<=64) continue;
                if ((catAlpha*2>sum[3]*255) != bool(transitions%2)) {
                    if (transitions==hitEdges) {
                        fprintf(stderr,"Too many hit spans at frame %d, %d,%d\n",frame,x,y);
                        return 4;
                    }
                    boundary[y][transitions++]=x;
                }
                left=std::min(left,x); top=std::min(top,y);
                right=std::max(right,x); bottom=std::max(bottom,y);
                if (pixel[3]>=128 && x>110 && x<248) {
                    crown=std::min(crown,y);
                    // The fan now sweeps in front of the other sandal.
                    // Measure the exposed, stationary heel on every sample.
                    if (x<171) sole=y+1;
                }
            }
        }
        if (frame==0 || frame==count-1)
            printf("frame %d: crown %d, sole %d\n",frame,crown,sole);
        if (left<4 || top<4 || right>=width-4 || bottom>=height-4 || sole!=489 ||
            tile[316*width+162][3]<250 || tile[401*width+444][3]<250) {
            fprintf(stderr,"Unsafe bounds, baseline or interior alpha at frame %d, sole %d\n",frame,sole);
            return 5;
        }
        if (fwrite(boundary,sizeof(boundary),1,hit)!=1) return 6;
        offsets[frame]=ftell(out);
        const size_t n=compression_encode_buffer(compressed.data(),compressed.size(),
            reinterpret_cast<const uint8_t*>(tile),sizeof(tile),work.data(),COMPRESSION_LZFSE);
        if (!n || fwrite(compressed.data(),n,1,out)!=1) return 7;
    }
    if (getchar()!=EOF) return 8;
    offsets[count]=ftell(out);
    if (fseek(out,sizeof(header),SEEK_SET)!=0 || fwrite(offsets,sizeof(offsets),1,out)!=1) return 9;
    printf("%d frames @ %d fps, bounds %d,%d to %d,%d\n",count,fps,left,top,right,bottom);
    return fclose(out) || fclose(hit);
}
