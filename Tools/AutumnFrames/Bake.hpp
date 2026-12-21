// The shot supplies its own matte, camera track and edge repairs.
static Color pixel(Pixel p){return Color{float(p[0]),float(p[1]),float(p[2]),float(p[3])};}
static Color sample(const Pixel *p,V at) {
    if (at.x<0) return leftFringe(p,at);
    if (at.x>=W-1 || at.y<0 || at.y>=H-1) return {};
    int i=int(at.y)*W+int(at.x);
    float x=at.x-int(at.x),y=at.y-int(at.y);
    return (pixel(p[i])*(1-x)+pixel(p[i+1])*x)*(1-y)
         + (pixel(p[i+W])*(1-x)+pixel(p[i+W+1])*x)*y;
}
static V field(const Flow *map,V at) {
    float x=clamp((at.x-0.5f)*0.5f,0.f,float(W/2-2));
    float y=clamp((at.y-0.5f)*0.5f,0.f,float(H/2-2));
    int i=int(y)*(W/2)+int(x);
    auto val=[&](int k){return __builtin_convertvector(map[k],V);};
    x-=int(x);y-=int(y);
    // Calibrated for the long and short axes of the Vision revision 2 field.
    constexpr V scale=W>H ? V{2.8f/64,2.45f/64} : V{2.5f/64,2.8f/64};
    return ((val(i)*(1-x)+val(i+1)*x)*(1-y)
          +(val(i+W/2)*(1-x)+val(i+W/2+1)*x)*y)*scale;
}
static Color interpolate(const Pixel *a,const Pixel *b,V p,float u) {
    if (u==0) return sample(a,p);
    if (u==1) return sample(b,p);
    V d=field(flow[0],p)*(1-u)-field(flow[1],p)*u;
    V f=field(flow[0],p-d*u),g=field(flow[1],p+d*(1-u));
    d=f*(1-u)-g*u;
    auto s=sample(a,p-d*u),e=sample(b,p+d*(1-u));
    // Prefer the nearest exposure at occlusions, especially crossed mittens.
    float error=abs(s.w-e.w)+abs(s.y-e.y)+4*(abs(f.x+g.x)+abs(f.y+g.y));
    float k=mix(u,u*u*(3-2*u),error/105);
    // On the 30 Hz edit the eyelids change drawing within one exposure.
    // Preserve a single contour at the midpoint of these fast changes.
    if constexpr(sourceFPS==30) k=mix(k,0,(error-40)/85);
    return s+(e-s)*k;
}
static Pixel convert(Color c) {
    return __builtin_bit_cast(Pixel,__builtin_convertvector(c+0.5f,unsigned char __attribute__((ext_vector_type(4)))));
}
static void render(const Pixel *a,const Pixel *b,float time,float u) {
    auto motion=camera(time);
    for (int x=0;x<w;x++) {
        float cx=originX+step*(x+0.5f)-0.5f;
        float sx=cx-shift(motion,cx);
        for (int y=0;y<h;y++) {
            float cy=top+step*(y+0.5f)-0.5f;
            if (const auto edge=fixedGround(cx,cy)) {tile[y*w+x]=edge[y*w+x];continue;}
            V p={sx,cy-motion.up};
            float phase=u;
            // During takeoff and landing the maple overlaps the white ears.
            // Hold the source exposure for that region rather than doubling it.
            if constexpr(sourceFPS==30 && w==400) {
                if(cx>685 && cx<852 && cy>288 && cy<431 &&
                   ((time>106 && time<119) || (time>145 && time<157)))phase=0;
            }
            Color value={};
            for (float dy:{-0.5f,0.5f}) for (float dx:{-0.5f,0.5f})
                value+=interpolate(a,b,p+V{dx,dy}*(step/2),phase);
            tile[y*w+x]=convert(value*0.25f);
        }
    }
}
static void still(Pixel *dest,int frame) {
    matte(frames[0],frame);
    auto c=camera(frame);
    for (int y=0;y<h;y++) for (int x=0;x<w;x++) {
        float cx=originX+step*(x+0.5f)-0.5f;
        V p={cx-shift(c,cx),top+step*(y+0.5f)-0.5f-c.up};
        Color value={};
        for (float dy:{-0.5f,0.5f}) for (float dx:{-0.5f,0.5f})
            value+=sample(frames[0],p+V{dx,dy}*(step/2));
        dest[y*w+x]=convert(value*0.25f);
    }
}
// Focus out and back into the
// first exposure, keeping feet and leaves registered and in focus.
static void returnToIdle(float progress) {
    static Color a[n],b[n];
    float k=clamp((progress-.32f)/.36f,0.f,1.f);
    k=k*k*(3-2*k);
    float strength=sin(progress*3.14159265f);
    float radius=3.6f*strength*strength;
    int r=int(radius);
    float fraction=radius-r;
    for(int i=0;i<n;i++) a[i]=pixel(endFrame[i])*(1-k)+pixel(first[i])*k;
    for(int pass=0;pass<3;pass++) {
        for(int i=0;i<n;i++){
            Color sum={};
            if (i%w>r && i%w<w-r-1) {
                for(int dx=-r;dx<=r;dx++) sum+=a[i+dx];
                sum+=fraction*(a[i-r-1]+a[i+r+1]);
            }
            b[i]=sum/(1+2*radius);
        }
        for(int i=w*(r+1);i<n-w*(r+1);i++){
            Color sum={};
            for(int dy=-r;dy<=r;dy++) sum+=b[i+dy*w];
            sum+=fraction*(b[i-w*(r+1)]+b[i+w*(r+1)]);
            a[i]=sum/(1+2*radius);
        }
    }
    for(int i=0;i<n;i++) {
        float weight=clamp((433.f-i/w)/65,0.f,1.f);
        Color focus=pixel(endFrame[i])*(1-k)+pixel(first[i])*k;
        tile[i]=convert(focus+(a[i]-focus)*weight);
    }
}
int main(int argc,char **argv) {
    if (argc!=5) return 1;
    auto src=fopen(argv[1],"rb"),maps=fopen(argv[2],"rb"),out=fopen(argv[3],"wb"),preview=fopen(argv[4],"wb");
    if (!src || !maps || !out || !preview) return 2;
    uint32_t header[]={w,h,total,60},offsets[total+1]={},ids[sourceCount];
    if(fread(ids,sizeof ids,1,maps)!=1) return 3;
    for (int i=0;i<sourceCount;i++) if (ids[i]!=i) return 3;
    fwrite(header,sizeof header,1,out);
    fwrite(offsets,sizeof offsets,1,out);
    vector<uint8_t> work(compression_encode_scratch_buffer_size(COMPRESSION_LZFSE)),z(sizeof(tile)+8192);
    if (fseek(src,(sourceCount-1)*sizeof raw,SEEK_SET) || fread(raw,sizeof raw,1,src)!=1) return 4;
    still(endFrame,sourceCount-1);
    rewind(src);
    if (fread(raw,sizeof raw,1,src)!=1) return 4;
    still(first,0);
    int prev=-1;
    for(int j=0;j<total;j++){
        if (j<last) {
            float t=min(float(sourceCount-1),j*sourceFPS/60.f);
            int i=min(int(t),sourceCount-2);
            if(i!=prev) {
                if(fread(raw,sizeof raw,1,src)!=1 || fread(flow,sizeof flow,1,maps)!=1) return 5;
                matte(frames[1-i%2],i+1);
                prev=i;
            }
            render(frames[i%2],frames[1-i%2],t,t-i);
            #ifdef AUTUMN_FRAME_FILTER
            AUTUMN_FRAME_FILTER(tile,j);
            #endif
            if (j==0) copy_n(tile,n,first);
        } else {
            if (j==last) {
                auto finalPixels=frames[(sourceCount-1)%2];
                render(finalPixels,finalPixels,sourceCount-1,0);
                #ifdef AUTUMN_FRAME_FILTER
                AUTUMN_FRAME_FILTER(tile,j);
                #endif
                copy_n(tile,n,endFrame);
            }
            returnToIdle((j-last)/float(total-last-1));
        }
        for (int y=0;y<h;y++) for (int x=0;x<w;x++) {
            int alpha=tile[y*w+x][3];
            if (((x<4 || x>=w-4 || y<3 || y>=h-3) && alpha>10) ||
                (insideCat(x,y) && alpha<245)) {
                fprintf(stderr,"check frame %d at %d,%d alpha %d\n",j,x,y,alpha);
                return 6;
            }
        }
        if (j==total-1 && !equal(tile,tile+n,first)) return 6;
        if (fwrite(tile,sizeof tile,1,preview)!=1) return 6;
        offsets[j]=ftell(out);
        size_t len=compression_encode_buffer(z.data(),z.size(),(uint8_t*)tile,sizeof tile,work.data(),COMPRESSION_LZFSE);
        if (!len || fwrite(z.data(),1,len,out)!=len) return 7;
        if (j%100==0) fprintf(stderr,"baked %d\n",j);
    }
    offsets[total]=ftell(out);
    if (fseek(out,sizeof header,SEEK_SET) || fwrite(offsets,sizeof offsets,1,out)!=1) return 8;
    return fclose(out) || fclose(preview);
}
