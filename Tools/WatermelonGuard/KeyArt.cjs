// The eight supplied panels have printed frames and captions. Read only paper
// inside the borders. Use the sandal baseline for registration on the pet.
const sharp=require('sharp')
const {loadImage,createCanvas}=require('@napi-rs/canvas')
const path=require('node:path')
const input=path.resolve(__dirname,'../../动作试片/西瓜护卫战/关健1.jpeg')
const w=614,h=561,clamp=x=>Math.max(0,Math.min(1,x))
function alpha(rgb) {
  const n=w*h, outer=new Uint8Array(n), q=new Int32Array(n)
  let count=0
  function visit(i){
    if(outer[i])return
    const r=rgb[3*i],g=rgb[3*i+1],b=rgb[3*i+2], low=Math.min(r,g,b)
    if(low>232 || (i>w*472 && low>=150 && Math.max(r,g,b)-low<35)){
      outer[i]=1;q[count++]=i
    }
  }
  for(let x=0;x<w;x++){visit(x);visit(n-1-x)}
  for(let y=0;y<h;y++){visit(y*w);visit((y+1)*w-1)}
  for(let k=0;k<count;k++){
    const i=q[k]
    if(i>=w)visit(i-w)
    if(i<n-w)visit(i+w)
    if(i%w)visit(i-1)
    if(i%w!==w-1)visit(i+1)
  }
  const dst=Buffer.alloc(4*n),nb=[-w-1,-w,-w+1,-1,1,w-1,w,w+1]
  for(let i=0;i<n;i++){
    if(outer[i])continue
    let a=1
    if(nb.some(j=>outer[i+j])){
      const min=Math.min(153,...nb.map(j=>rgb[(i+j)*3+1]))
      a=clamp((255-rgb[i*3+1])/(255-min))
      if(a<.13)continue
    }
    for(let c=0;c<3;c++)dst[i*4+c]=Math.max(0,Math.round(255-(255-rgb[i*3+c])/a))
    dst[i*4+3]=Math.round(255*a)
  }
  return dst
}
async function panels(){
  const photo=sharp(input).removeAlpha()
  return Promise.all(Array.from({length:8},async(_,i)=>{
    const left=[58,721,1385,2048][i%4],top=i<4?174:853
    const rgb=await photo.clone().extract({left,top,width:w,height:h}).raw().toBuffer()
    const src=alpha(rgb)
    // Exclude the printed KF label in the white margin, clear of the hat.
    for(let y=0;y<51;y++)for(let x=0;x<101;x++)src[(y*w+x)*4+3]=0
    const frame=await loadImage(await sharp(src,{raw:{width:w,height:h,channels:4}}).resize(w*3,h*3).png().toBuffer())
    const c=createCanvas(560*3,512*3),g=c.getContext('2d')
    g.scale(3,3)
    g.imageSmoothingQuality='high'
    const s=473/514
    g.drawImage(frame,-4, -4-(i>3?1:0),w*s,h*s)
    return c
  }))
}
module.exports={panels}
if(require.main===module)panels().then(async list=>Promise.all(list.map(async(c,i)=>{
  await sharp(c.toBuffer('image/png')).resize(560).toFile(path.join(process.env.JOB,'k'+(i+1)+'.png'))
})))
