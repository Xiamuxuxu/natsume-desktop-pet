// The video uses BGRA. Canvas only moves pixels and keeps this channel order.
const {createCanvas,ImageData,Path2D}=require('@napi-rs/canvas')
const fs=require('node:fs')
const [source,dest,planes]=process.argv.slice(2)
const file=fs.openSync(source,'r'),w=1280,h=720,n=w*h*4
const input=Buffer.alloc(n)
function read(i){
  if(fs.readSync(file,input,0,n,i*n)!==n)throw Error('Missing frame '+i)
  const c=createCanvas(w,h)
  c.getContext('2d').putImageData(new ImageData(new Uint8ClampedArray(input),w,h),0,0)
  return c
}
function clip(g,path,fn){
  g.save();g.clip(new Path2D(path));fn();g.restore()
}
// Recover the complete paw-print fan from its last frontal view.
const fan=read(62),clean=read(58),toes=read(61)
const rim='M536 422 L535 419 C493 415 471 383 471 351 C471 318 500 300 535 300 C579 300 601 320 601 352 C601 389 580 410 546 419 L547 423Z'
const grip=[
  // source frame, grip, angle, foreshortening and depth
  [62,541,427,-4,1,1],[63,551,445,16,1,1],[64,552,458,40,1,1],
  [65,560,472,64,1.02,1.02],[66,562,479,84,.99,1.03],
  [67,562,489,105,.95,1.04],[68,558,492,118,.98,1.05],[69,554,494,126,1.0,1.12],
  [70,550,495,132,1.01,1.15],[71,549,495,135,1.045,1.18],
  [72,548,495,136,1.06,1.18],[73,548,495,136,1.06,1.18],
  [79,546,495,136,1.06,1.18],[82,545,495,136,1.06,1.18],
  [83,545,495,133,1.04,1.14],[84,539,484,115,1.04,1.08],
  [85,538,475,82,1.02,1.05],[86,531,461,43,1.02,1.02],
  [87,529,445,7,1,1],[88,532,428,-17,1,1],[89,528,420,-17,1,1],[90,522,404,-18,1,1]
]
function pose(i){
 const j=grip.findIndex(p=>p[0]>=i)
 if(!j)return grip[0]
 const a=grip[j-1],b=grip[j]
 const width=b[0]-a[0],t=(i-a[0])/width
 // Monotone cubic segments keep angular velocity continuous through keys.
 function slope(j,k){
   const l=grip[j-1],p=grip[j],r=grip[j+1]
   if(!l)return r[k]-p[k]
   if(!r)return 0
   const s=(p[k]-l[k])/(p[0]-l[0]),e=(r[k]-p[k])/(r[0]-p[0])
   return s*e<=0?0:2*s*e/(s+e)
 }
 return a.map((x,k)=>x+(b[k]-x)*t*t*(3-2*t)+
   width*t*(1-t)*((1-t)*slope(j-1,k)-t*slope(j,k)))
}
const f=fs.openSync(dest,'w')
for(let i=0;i<240;i++){
 if(i<61||i>88){
   if(fs.readSync(file,input,0,n,i*n)!==n)throw Error('Missing frame '+i)
   // The boy jumps 19 pixels to the left on source exposure 189.
   // Register his side of the blank gap before estimating velocity.
   if(i>=189)for(let y=0;y<h;y++){
     const row=y*w*4
     input.copyWithin(row+19*4,row,row+606*4)
   }
   fs.writeSync(f,input);continue
 }
 const src=read(i),out=createCanvas(w,h),g=out.getContext('2d')
 g.imageSmoothingQuality='high'
 g.drawImage(src,0,0)
 const guard=i>=68&&i<=84
 const dx=-.28*(i-58)
 // The original paw reaches the fruit several exposures too early.
 // Follow the cheek, shorten the reach and keep the white toes visible.
 if(i>=61&&i<=84){
   const px=i===61?685:i===62?681:i===63?677:i===84?672:667
   const py=i===61?550:i===62?551:i===84?554:549
   const joint=i<63?718:i<68?707:703
   const shift=i<=62?0:i===84?-2:-3
   g.fillStyle='#fefefe'
   clip(g,'M622 546 L'+joint+' '+py+' L'+joint+' 611 L619 616Z',()=>g.fillRect(610,540,125,80))
   const path='M'+px+' '+(592+shift)+' Q'+(px-1)+' '+(565+shift)+' '+joint+' '+py+
     ' L'+(joint+6)+' '+(575+shift)+' L'+(joint+5)+' '+(600+shift)+' Q'+(px+28)+' '+(600+shift)+' '+(px+18)+' '+(605+shift)+' Q'+px+' '+(612+shift)+' '+px+' '+(592+shift)+'Z'
   const p=new Path2D(path)
   g.fillStyle='#efebea';g.fill(p)
   clip(g,path,()=>{
     g.drawImage(toes,658,566,51,39,px,567+shift,46,39)
     let grad=g.createLinearGradient(px+17,580,joint+4,580)
     grad.addColorStop(0,'#eee9e600');grad.addColorStop(1,'#e5e2e3')
     g.fillStyle=grad;g.fillRect(px,540,60,70)
   })
   const join=g.createLinearGradient(joint-10,0,joint+12,0)
   join.addColorStop(0,'#e4e1e200');join.addColorStop(.5,'#e4e1e2');join.addColorStop(1,'#e4e1e200')
   g.fillStyle=join
   g.fillRect(joint-10,py+4,22,589-py)
   g.strokeStyle='#423943';g.lineWidth=2.6;g.lineCap='round'
   g.stroke(new Path2D('M'+joint+' '+py+' Q'+(px-1)+' '+(565+shift)+' '+px+' '+(592+shift)+' Q'+px+' '+(612+shift)+' '+(px+18)+' '+(605+shift)+' Q'+(px+28)+' '+(600+shift)+' '+(joint+5)+' '+(i<63?601:i===84?602:599)))
 }
 // Preserve the triangular fruit in front of the floor, behind the fan.
 if(i>=61&&i<=84){
   clip(g,'M535 646 L605 541 L626 541 L684 644 L674 675 L541 675Z',()=>g.drawImage(clean,dx,0))
 }
 if(i===63){
   g.fillStyle='#fefefe';g.fill(new Path2D('M490 310 H647 V448 H562 L548 444 L532 446 H491Z'))
 }
 if(i>=64&&i<=67){
   const paths=[
     'M490 320 H670 V457 H572 L561 451 L552 452 L540 442 L500 427Z',
     'M497 351 H681 V501 H587 L579 483 L574 473 L552 463 L525 448Z',
     'M495 362 H682 V512 H587 L578 482 L553 466 L509 444Z',
     'M530 496 L550 495 L579 490 L679 492 L679 548 H579Z'
   ]
   g.fillStyle='#fefefe';g.fill(new Path2D(paths[i-64]))
 }
 if(guard){
   const [_,gx,gy,angle,depth,wide]=pose(i)
   // Restore the knee and paper behind the moving fan with a registered
   // clean exposure. Follow the fingertips along the top of the patch.
   const top=i===84?'M465 498 L489 495 L521 486 L529 490 L544 490 L556 494 L574 480 L622 484':
     'M465 495 L515 495 L528 495 L'+(gx-5)+' '+(gy+7)+' L'+(gx+7)+' '+(gy+7)+' L'+(gx+18)+' '+(gy+6)+' L'+(gx+26)+' 482 L652 482'
   clip(g,top+' L663 519 L657 600 L623 604 L569 619 Q534 631 489 605 L478 594Z',()=>g.drawImage(clean,dx,0))
 }
 if(i>=85&&i<=88){
   // Fill the sleeve behind the recovering fan with the preceding exposure.
   const plate=read(i===85?84:88)
   const cut=i===85?'M460 392 H665 V541 H533 Q530 496 481 499 L448 495Z':
     'M440 410 L449 383 L464 359 L477 310 L603 310 V490 H450Z'
   const patch=createCanvas(w,h),b=patch.getContext('2d')
   b.drawImage(plate,0,0)
   if(i===85){
     clip(b,'M450 499 L495 493 L529 487 L542 487 L558 493 L580 470 H690 V566 H450Z',()=>b.drawImage(clean,-7,0))
   }else{
     b.fillStyle='#fefefe'
     b.fill(new Path2D('M439 292 H620 V428 L534 426 L512 424 L482 412 L468 401 L452 389Z'))
   }
   clip(g,cut,()=>g.drawImage(patch,0,0))
 }
 fs.writeSync(f,out.data())
}
fs.closeSync(f)
// Keep the fast spinning fan on a separate plane through every output
// exposure. This prevents the optical flow from showing both sides at once.
const fileOut=fs.openSync(planes,'w')
for(let j=266;j<=385;j++){
 const t=Math.min(90,Math.max(62,j*239/1025)), [,gx,gy,angle,depth,wide]=pose(t)
 const c=createCanvas(360,400),g=c.getContext('2d')
 g.imageSmoothingQuality='high'
 g.translate(gx-380,gy-260);g.rotate((angle+4)*Math.PI/180)
 const extra=4+20*Math.min(1,(t-62)/6,(90-t)/5)
 g.drawImage(fan,536,467,13,18,-6,-extra-2,13,extra+3+Math.max(0,t-89)*8)
 g.translate(0,-extra);g.scale(wide,depth);g.translate(-541,-423)
 clip(g,rim,()=>g.drawImage(fan,0,0))
 fs.writeSync(fileOut,c.data())
}
fs.closeSync(fileOut)

