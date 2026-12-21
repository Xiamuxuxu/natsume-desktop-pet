// The still camera and all joint coordinates use the registered 544 × 512 art.
// Draw occluded skin, the turning lids, the reaching paw and the curved tail
// on their own layers. The reference textures never cross-fade between poses.
const {createCanvas, loadImage, Path2D} = require('@napi-rs/canvas')
const sharp = require('sharp')
const {once} = require('node:events')
const path = require('node:path')
const fs = require('node:fs')
const root = path.resolve(__dirname, '../..')
const {sin,cos,PI} = Math, rad=PI/180
const length=9.6, fps=60, count=Math.round(length*fps)
const clamp = x => Math.max(0,Math.min(1,x))
function rise(t,a,b) { const u=clamp((t-a)/(b-a)); return u*u*u*(10+u*(6*u-15)) }
const hold=(t,a,b,c,d)=>rise(t,a,b)*(1-rise(t,c,d))
const wave=(t,a,b,c)=>hold(t,a,b,b,c)
const mix=(a,b,u)=>a+(b-a)*u
const ink='#4b3226', furInk='#49302a'
const asset = {}
const src=(g,img)=>g.drawImage(img,0,0,544,512)
function style(g) {
  g.lineJoin='round'
  g.lineCap='round'
  g.imageSmoothingEnabled=true
  g.imageSmoothingQuality='high'
}
function paint(g,p,fill,edge,weight=1.8) {
  const d=new Path2D(p)
  if (fill) {g.fillStyle=fill;g.fill(d)}
  if (edge) {g.strokeStyle=edge;g.lineWidth=weight;g.stroke(d)}
}
function clip(g,p,fn) {
  g.save();g.clip(new Path2D(p));fn();g.restore()
}
function oval(g,x,y,w,h,fill,a=0) {
  g.beginPath();g.ellipse(x,y,w,h,a,0,2*PI);g.fillStyle=fill;g.fill()
}
function shade(g,x,y,w,h,c) {
  g.save();g.translate(x,y);g.scale(w,h)
  const v=g.createRadialGradient(0,0,0,0,0,1)
  v.addColorStop(0,c);v.addColorStop(.57,c);v.addColorStop(1,c.slice(0,7)+'00')
  oval(g,0,0,1,1,v);g.restore()
}
function tint(g,x,y,u,v,...stops) {
  const paint=g.createLinearGradient(x,y,u,v)
  stops.forEach((c,i)=>paint.addColorStop(i/(stops.length-1),c))
  return paint
}
function about(g,x,y,angle,sx=1,sy=1) {
  g.translate(x,y);g.rotate(angle*rad);g.scale(sx,sy);g.translate(-x,-y)
}
function part(name,x,y,w,h,draw) {
  const k=3, canvas=createCanvas(w*k,h*k), g=canvas.getContext('2d')
  style(g);g.scale(k,k);g.translate(-x,-y);draw(g)
  asset[name] = c=>c.drawImage(canvas,x,y,w,h)
}
function slice(name,photo,rect,mask,adjust) {
  part(name,...rect,g=>{
    clip(g,mask,()=>{src(g,photo);if(adjust)adjust(g)})
  })
}
async function loadArt(n) {
  const file=path.join(root,'Assets/Motions/Summer/WatermelonGuard',n+'.png')
  const data=await sharp(file).raw().toBuffer()
  // Remove the faint ground wash from the transparent desktop art.
  for (let i=3;i<data.length;i+=4) if(data[i]<52)data[i]=0
  const buf=await sharp(data,{raw:{width:544,height:512,channels:4}})
    .resize(544*3,512*3,{kernel:'lanczos3'}).png().toBuffer()
  return loadImage(buf)
}
// The only softened edge is the traced joint mask. Interior colours and
// outlines of the source are sampled at 3x and kept premultiplied throughout.
async function feathered(photo, contour, dx=0, dy=0) {
  const k=3,w=544*k,h=512*k
  const mask=createCanvas(w,h),ctx=mask.getContext('2d')
  ctx.scale(k,k)
  paint(ctx,contour,'#fff')
  // A Gaussian with sigma .95 in artwork units has a 2.43 px 10–90% edge.
  const alpha=await sharp(mask.data(),{raw:{width:w,height:h,channels:4}})
    .extractChannel(3).blur(.95*k).raw().toBuffer()
  const c=createCanvas(w,h),g=c.getContext('2d')
  g.drawImage(photo,k*dx,k*dy)
  const layer=g.getImageData(0,0,w,h)
  for(let i=0;i<alpha.length;i++)layer.data[4*i+3]*=alpha[i]/255
  const result=createCanvas(w,h)
  result.getContext('2d').putImageData(layer,0,0)
  return result
}

async function seatedArt(A,H) {
  // Recover the fabric hidden under the raised fan from panel ten. Follow
  // the lapel and the sleeve seam, keeping the pocket on the torso layer.
  const S=await loadArt('10')
  const jaw='M99 208 Q112 222 125 221 C142 240 166 249 188 254 Q198 257 210 253 Q239 244 254 231'
  const headContour=jaw+' L295 209 L345 131 Q356 12 229 4 L142 4 Q72 5 55 90 L2 142 L1 206 L74 215Z'
  const chest='M127 256 Q143 247 150 251 C166 259 185 258 195 258 Q204 260 211 271 L212 295 Q217 307 211.3 338 L210 359 L214 368 L218 375 Q266 374 285 383 L293 413 L265 444 L246 494 L22 496 L14 398 L58 300 L92 262 Q113 251 127 256Z'
  const sleeve='M192 256 C213 259 222 270 228 288 C234 299 246 312 252 321 Q251 332 237 340 L211 351 L207.5 336 Q211 311 213 296 Q214 281 207 275Z'
  const [head,shirt,shoulder]=await Promise.all([
    feathered(H,headContour),feathered(A,chest),feathered(S,sleeve,-6.7,2.8)
  ])
  part('seated',8,208,296,292,g=>{
    src(g,shirt)
    // Continuous neck from the nape into the V. The collar points overlap
    // the skin, leaving no bit of the other pose's chin above the opening.
    const neck='M143 228 C148 242 144 249 146 253 L179.4 296 Q186 278 186.4 268 Q180 253 184 240Z'
    paint(g,neck,tint(g,163,239,161,283,'#af694f','#d98e70','#f2b999','#ffe8c9'))
    clip(g,neck,()=>{
      shade(g,168,261,19,12,'#ffcfb753')
      shade(g,159,248,27,11,'#86432540')
      paint(g,'M164 272 Q167 274 171 274',null,'#b77f61',.86)
    })
    // Hair behind the collar, with the little opening at the nape enclosed.
    paint(g,'M132 228 Q138 237 138 249 L148 253 L149 231Z',
      tint(g,134,233,145,248,'#725140','#a47353','#66402f'))
    paint(g,'M147 241 Q149 246 148 254',null,'#4b3024',1.46)
    const left='M119 261 Q131 255 135 249 Q142 239 147 246 L148 253 L158 268 Q151 264 136 265 L130 265Z'
    paint(g,left,tint(g,137,244,138,266,'#e3e6ed','#d7ddec','#ccd1df','#fffdf000'))
    paint(g,'M118.5 261.7 Q130 256 135 247 Q142 238 147 244 M133.5 250 Q134 255 135 265',null,'#473e40',1.65)
    paint(g,'M144 248 Q148 256 158 268 L179.4 296 Q190 268 182 258 M182 250 Q181 255 182 262',null,'#553631',1.68)
    const right='M181.5 246 Q191 249 206 261 Q214 265 214 283 L207 285 L194 278 Q191 274 187 276 Q187 266 182 257Z'
    paint(g,right,tint(g,186,250,197,284,'#959eba','#c5cce0','#ebeef5','#fffef500'))
    paint(g,'M190 254 Q206 260 214.8 266.9 M190 254 Q198 262 206 279 Q200 276 191 276 L197 284',null,'#494352',1.56)
    // Complete the folded shirt first, then lay the immobile short sleeve over it.
    paint(g,'M208 272 Q214 282 224 297 L220 337 Q214 342 211 346 L211 320Z',
      tint(g,209,300,222,303,'#ccd1de','#abb2c8','#dfe1e6'))
    src(g,shoulder)
  })
  return head
}

async function prepare() {
  // The unobstructed face on panel six supplies the cheek hidden by the fan on panel one.
  const [A,H]=await Promise.all(['01','06'].map(loadArt))
  slice('melon',A,[249,410,98,100],
    'M 250 494 L 277 447 L 294 414 L 302 414 L 343 484 L 344 506 L 249 506 Z')
  const jawArt=await seatedArt(A,H)
  // Keep the fan's ink, bamboo ribs and cat-paw print together on a rigid plane.
  slice('fan',A,[207,207,111,111],
    'M215 259 C216 234 244 217 267 216 C294 215 311 234 311 258 Q310 293 283 305 L284 312 L275 316 L274 307 Q254 312 232 296 Q213 281 215 259Z')
  slice('fingers',A,[259,299,48,56],
    'M266.6 331 Q267 317 276 310 L278 311 C283 307 292 305 294.5 315 Q299 320 298 324 Q301 328 299 331 Q300 338 293 343 L289 340 L286 340 L286 345 C281 347 277 345 273 344 L266 341Z')
  part('head',0,0,355,263,g=>{
      src(g,jawArt)
      // Reconnect the original two tufts behind the ear, stopping just
      // above the collar. The nape moves with the head.
      clip(g,'M89 190 L141 222 L148 236 L140 236 L136 244 L128 236 L123 238 L119 231 L99 222Z',()=>src(g,H))
      // Skin and hair behind the three loose locks.
      paint(g,'M121 196 Q124 204 135 212 L130 198Z','#ffdbb8')

      g.save();g.globalCompositeOperation='destination-out'
      paint(g,'M260 203 Q268 194 271 164 L290 154 L302 157 L305 222 L260 222Z','#000000')
      g.restore()
      // Glaze only the eye sockets and smile. Paint the moving lids over these patches.
      for(const [x,y,w] of [[164,187,20.4],[242.1,190,16.5]]) {
        const wash=tint(g,x,y-22,x,y+24,'#ffe7c6','#ffebcc','#ffe6ca')
        const side=x-w-1.6
        const shape='M'+side+' '+(y+4)+' Q'+(side-2)+' '+(y-14)+' '+(x-7)+' '+(y-19)+
          ' Q'+(x+14)+' '+(y-22)+' '+(x+w+2)+' '+(y-9)+' L'+(x+w+2)+' '+(y+11)+
          ' Q'+(x+w-3)+' '+(y+24)+' '+(x-6)+' '+(y+20)+' Q'+side+' '+(y+16)+' '+side+' '+(y+4)+'Z'
        paint(g,shape,wash)
        shade(g,x,y+16,w+6,8,'#ffe6c9da')
      }
      shade(g,199,232,25,8,'#ffe9cc')
      shade(g,199,232,25,8,'#ffe9cc')
    })
  // The irises carry their original gold washes, pupils and highlights.
  slice('irisL',H,[149,168,33,42],
    'M154.1 190 C154 179 160 172 168 172 C179 172 179 184 177 193 Q174 205 169 205 L163 205 Q154 205 154.1 190Z')
  slice('irisR',H,[224,171,29,40],
    'M228.6 195 Q229 178 239 176 Q247 174 248 184 Q249 195 242 204 Q238 209 231 206 Q227 205 228.6 195Z')
  // Separate tips. Their roots stay under the brim while a stroke lifts the ends.
  slice('temple',H,[102,146,39,72],
    'M107 151 Q110 189 115 203 L138 217 Q129 188 132 153Z')
  slice('fringe',H,[160,101,53,63],
    'M197 106 Q185 128 166 161 Q192 139 209 105Z')
  slice('lock',H,[249,135,56,85],
    'M266 136 Q263 187 257.6 211 L280 219 L301 185 L301 152 L284 142Z')
  catParts(A)
}

function catParts(A) {
  part('coat',347,327,162,150,g=>{
    // Continue the coat under the chin and tail. The far forepaw stays grounded.
    const back='M351 420 Q362 376 389 357 C402 347 421 344 436 346 C473 348 501 381 498 418 Q496 449 463 455 L433 458 Q414 470 386 468 Q376 467 378 458 L351 449 Z'
    paint(g,back,tint(g,429,348,451,469,'#fbf7ec','#fbfaf6','#fffdf9','#dcd6da'),furInk,2.0)
    clip(g,back,()=>{
      paint(g,'M378 366 Q413 335 459 349 L490 375 Q437 358 409 385Z',
        tint(g,420,345,421,377,'#f4c18a','#ecb16d','#e2a95e'))
      paint(g,'M408 372 Q423 358 443 359 Q472 355 483 373 C481 404 445 399 408 372Z',
        tint(g,443,356,447,397,'#b0a297','#aea197','#998d83'))
      shade(g,448,379,31,14,'#66575419')
      paint(g,'M492 393 Q496 451 451 444 Q439 449 427 469 L503 464 L504 398Z','#92768b24')
      paint(g,'M379 429 Q420 436 437 389 Q442 439 398 450 L371 456Z','#9f817221')
      paint(g,'M378 463 Q407 470 442 447 L435 464 L393 472 L378 468Z','#955e5c1f')
      paint(g,'M448 446 Q438 420 459 405',null,'#52403b',1.5)
    })
  })
  part('body',347,327,162,150,g=>{
    asset.coat(g)
    paint(g,'M391 467 Q390 464 392 462 M385 465 Q384 462 387 460',null,'#7f6b60',1.1)
  })
  part('collar',341,379,105,95,g=>{
    paint(g,'M343 441 Q410 445 425 385 C443 414 427 440 398 447 Q378 453 373 463 L361 460 Q360 454 343 441Z',
      tint(g,378,456,418,420,'#6a3632','#b04a3c','#743534'), '#482b25',1.9)
  })
  slice('bell',A,[356,447,28,25],'M360 459 Q360 451 369 451 Q379 451 379 460 Q378 469 369 469 Q360 469 360 459Z')
  slice('catHead',A,[310,341,130,117],
    'M315 396 Q321 386 330 378 L334 370 L344 362 L358 358 Q377 356 397 363 L421 371 Q423 385 428 396 C438 433 406 453 370 452 Q337 451 321 431 L314 414Z',g=>{
      const blank=tint(g,361,406,361,425,'#fdfbf7','#fdfbf7','#fdfbf8')
      oval(g,341.3,417.3,12.2,5.8,blank,.33)
      oval(g,390,418.7,15.8,5.6,blank,-.23)
    })
  slice('earL',A,[320,342,44,50],'M326 386 L325 349 L337 348 L357 361 Q340 364 332 382Z')
  slice('earR',A,[391,346,45,49],'M396 363 Q410 357 423 354 Q434 354 425 389 L414 381 L406 374Z')
}
function quietTail(g,t) {
  // A flexion at the base propagates to the tip. Two soft swishes then rest.
  const swing=u=>wave(u,5.78,6.52,7.31)+.73*wave(u,7.30,8.00,8.99)
  const root=swing(t+.19), mid=swing(t+.04), tip=swing(t-.12)
  const dx=13*tip-4*mid, dy=-15*tip+2*mid
  const x=455+dx, y=456+dy
  const tail='M496 412 C'+(518+7*root)+' '+(429-5*root)+' '+(510+17*mid)+' '+(463-14*mid)+' '+(x+12)+' '+(y+12)+
    ' C'+(x-24)+' '+(y+17)+' '+(x-25)+' '+(y-13)+' '+(x-3)+' '+(y-12)+
    ' C'+(x+14)+' '+(y-10)+' '+(492+6*mid)+' '+(445-8*mid)+' '+(494+2*root)+' '+(423-4*root)
  paint(g,tail,tint(g,x,y-16,x,y+17,'#fbfaf7','#fefdf9','#e2dade'))
  clip(g,tail,()=>{
    paint(g,'M'+(x+5)+' '+(y-13)+' Q'+(x+20)+' '+(y-7)+' '+(x+12)+' '+(y+14)+
      ' L'+(x+36)+' '+(y+12)+' Q'+(x+41)+' '+(y-4)+' '+(x+28)+' '+(y-23)+' Z',
      tint(g,x+22,y-14,x+27,y+14,'#efb673','#f0b874','#b5896c'))
    paint(g,'M'+(x-20)+' '+(y-6)+' Q'+(x-13)+' '+(y+9)+' '+(x+9)+' '+(y+4)+' Q'+(511+4*mid)+' 446 503 421 L540 478 L444 480Z','#76576120')
  })
  paint(g,tail,null,furInk,2.2)
  paint(g,'M494 424 Q498 418 496 411',null,furInk,1.9)
}
function reachPaw(g,t,lean) {
  // One connected outline from the shoulder to the rounded toes.
  const extend=hold(t,2.48,4.27,5.58,7.07)
  const lift=hold(t,2.28,3.35,5.78,7.18)
  const x=338-31*extend-2.8*lean, y=451-10*lift-5*wave(t,3.12,4.03,4.87)
                          -3*wave(t,5.41,5.97,6.63)
  const topX=350-8*lean,topY=427-2*lean
  const contour='M'+topX+' '+topY+' C'+(topX-22)+' '+(topY+8)+' '+(x-10)+' '+(y-15)+' '+(x-10)+' '+y+
    ' C'+(x-11)+' '+(y+12)+' '+(x+9)+' '+(y+15)+' '+(x+17)+' '+(y+11)+
    ' Q'+(x+24+12*extend)+' '+(y+9)+' '+(365-6*lean)+' 442 Z'
  paint(g,contour,tint(g,x,y-9,x,y+13,'#ede9e6','#fffef9','#fffdfa','#dfd7d8'),furInk,2)
  clip(g,contour,()=>{
    paint(g,'M'+(x-12)+' '+(y+2)+' Q'+(x-2)+' '+(y+12)+' '+(x+25)+' '+(y+3)+
      ' L363 438 L370 470 H'+(x-16)+'Z','#886b691c')
    for (const off of [3,10]) {
      paint(g,'M'+(x+off)+' '+(y+13)+' q1 -4 -2 -7',null,'#736057',1.25)
    }
  })
}
function catEye(g,x,y,sign,open,look) {
  g.save();g.translate(x,y);g.rotate(sign<0?.32:-.20)
  if(sign>0)g.scale(1.16,1)
  const peak=-2.45-1.05*open,base=-2.45+7.5*open
  const curve='M-10 0 Q-1 '+(2*peak)+' 10 0'
  const aperture=curve+' Q1 '+(base*1.95)+' -10 0Z'
  if(open>.002) {
    clip(g,aperture,()=>{
      g.fillStyle='#fffefa';g.fillRect(-11,-8,22,18)
      const cx=-.3-2.25*look
      oval(g,cx,.5,4.5,6,tint(g,cx,-4,cx,5,'#30201e','#604136'),-.08)
      oval(g,cx-1,0,1.5,4,'#352321')
      oval(g,cx+1.6,-1.4,.85,.83,'#f3ded0')
    })
    g.globalAlpha=open
    paint(g,'M-10 0 Q1 '+(base*1.95)+' 10 0',null,'#4a332b',1.04)
    g.globalAlpha=1
  }
  paint(g,curve+' Q0 '+(peak*2-4.7)+' -10 0Z', '#371f1c','#422924',.62)
  g.restore()
}
function cat(g,t) {
  const phase=2*PI*t/length
  const breath=sin(phase*3-.88)+.18*sin(phase*6-.75)
  const lean=hold(t,1.95,4.44,5.44,7.63)
  const alert=hold(t,1.75,3.29,5.88,7.46)
  const startled=wave(t,4.78,5.31,6.18)
  const dx=-8.5*lean+2.2*startled, dy=-8*alert+1.8*lean-2.5*startled-1.1*breath
  const tilt=-3.5*lean+2.4*startled+.32*breath
  g.save()
  g.translate(57,0)
  g.save()
  about(g,454,464,0,1+.0018*breath,1+.012*breath+.016*lean)
  asset.body(g)
  g.restore()
  quietTail(g,t)
  reachPaw(g,t,lean)
  g.save()
  g.translate(dx,dy);about(g,374,440,tilt)
  asset.collar(g)
  about(g,369,452,-3*lean+9*wave(t,4.86,5.4,5.96)-4*wave(t,5.76,6.32,6.96))
  asset.bell(g)
  g.restore()
  g.translate(dx,dy);about(g,374,440,tilt)
  const flick=wave(t,1.10,1.48,1.83)-.3*wave(t,1.72,1.96,2.31)+.32*startled
  for(const left of [true,false]) {
    g.save()
    if(left) about(g,340,372,-13*flick-4*alert)
    else about(g,413,376,6*wave(t,1.35,1.68,2.05)+3*alert)
    ;(left?asset.earL:asset.earR)(g)
    g.restore()
  }
  asset.catHead(g)
  const look=hold(t,2.11,2.95,5.02,5.75)
  catEye(g,341,419.8,-1,hold(t,2.20,2.90,6.20,7.04),look)
  catEye(g,389.5,420.4,1,hold(t,1.62,2.34,6.29,7.27),look)
  g.restore()
}

function eye(g,right,lids,gaze,joy) {
  const x=right?242.4:164.3, y=right?189.1:185.8
  g.save();g.translate(x,y)
  g.scale(right?.835:1,1)
  const close=clamp(lids)
  const base=mix(-4,3,close), top=mix(-18.1,10.2-19*rise(joy,.02,.59),close)
  const bottom=top+45.1*Math.pow(1-close,1.32)
  const edge0=base+1.2,edge1=base-1.1
  const upper='M-21 '+edge0+' C-17 '+top+' 8 '+(top-5*(1-close))+' 20 '+edge1
  const area=upper+' C19 '+bottom+' -16 '+bottom+' -21 '+edge0+'Z'
  if(close<.998)clip(g,area,()=>{
    g.fillStyle=tint(g,0,-14,0,20,'#d5c8be','#fffefa','#fffdf6','#ffe9cc')
    g.fillRect(-23,-21,46,46)
    g.save()
    g.translate(-x/(right?.835:1)+2.5*gaze,-y+1.6*gaze)
    g.translate(0,y-3);g.scale(1/(right?.835:1),.964);g.translate(0,3-y)
    ;(right?asset.irisR:asset.irisL)(g)
    g.restore()
  })
  const thick=4.3-2.4*close+2.5*joy
  paint(g,upper+' C11 '+(top+thick-3*(1-close))+' -13 '+(top+thick)+' -20 '+(edge0+2*(1-close))+'Z',
    tint(g,-10,-15,3,10,'#402314','#694331'),'#522f1e',.82)
  paint(g,'M-20 '+(base+.5)+' q-1 1 -1 3',null,'#4b291d',1.05)
  g.restore()
}
function face(g,t,angle,breeze,cue) {
  const phase=2*PI*t/length
  const breathe=sin(2*phase-.48)+.14*sin(phase*4+.5)
  const watch=cue?.watch ?? hold(t,3.06,4.42,5.98,7.91)
  const gaze=cue?.watch ?? hold(t,2.80,3.48,6.37,7.52)
  const smile=cue?.smile ?? hold(t,3.47,4.65,6.01,7.35)
  const nod=cue?.nod ?? wave(t,4.21,5.05,5.90)
  g.save()
  g.translate(1.7*watch,4.15*watch+1.65*nod-1.25*breathe)
  about(g,179,251,angle+.40*breathe+.42*nod)
  // Loosen the outer tips and the longer bang with a delayed breeze.
  asset.head(g)
  g.save()
  about(g,117,157,2.65*breeze);asset.temple(g)
  g.restore()
  g.save()
  about(g,195,111,2.65*breeze);asset.fringe(g)
  g.restore()
  g.save()
  about(g,276,146,2.05*breeze);asset.lock(g)
  g.restore()
  const blink=cue?.blink ?? wave(t,.84,1.016,1.26)+wave(t,3.09,3.24,3.44)+wave(t,6.36,6.60,6.98)+wave(t,8.56,8.70,8.89)
  const relaxed=.045*watch+.035*smile
  const joy=cue?.joy ?? 0
  const lids=mix(relaxed+(1-relaxed)*blink,1,rise(joy,.12,.62))
  eye(g,false,lids,gaze,joy);eye(g,true,lids,gaze,joy)
  shade(g,157,213,24,10,'#ff9578'+Math.round(9+24*smile).toString(16).padStart(2,'0'))
  shade(g,242,214,16,9,'#ff9378'+Math.round(9+23*smile).toString(16).padStart(2,'0'))
  // A single continuous smile opens as his lids curl up. No crossing
  // strokes or second mouth during the transition.
  const open=rise(joy,.27,1)
  const lx=186.5-1.85*smile, ly=229.4-2.5*smile, rx=212.3+1.8*smile,ry=231.8-2.7*smile
  const upper='M'+lx+' '+ly+' Q199 '+(239+smile-4*open)+' '+rx+' '+ry
  if(open>.001){
    const lip=upper+' Q199 '+(239+smile+22*open)+' '+lx+' '+ly+'Z'
    paint(g,lip,tint(g,199,229,199,245,'#b9574c','#f69586','#ffb8a0'),'#763e2b',1.1)
  } else {
    paint(g,upper,null,'#674022',1.25)
  }
  g.restore()
}
function arm(g,t,guard,swish,pose) {
  // The short upper arm stays at the sleeve. Elbow, wrist, palm and bamboo
  // share the same forearm rotation. The fingers keep their grip throughout.
  const bend=50*guard+swish*2.3
  const a=bend*rad, ex=237-10*guard, ey=351+3*guard
  const park=pose?.park ?? 0, reach=pose?.reach ?? 0, open=pose?.open ?? 0
  const hx=mix(ex+47*cos(a)+22*sin(a),246,park)
  const hy=mix(ey+47*sin(a)-22*cos(a),373,park)
  const wx=mix(hx,250.5+(pose?.slide ?? 0),reach)
  const wy=mix(hy,426,reach)-6*sin(PI*reach)
  const angle=pose?.angle ?? 140*guard+swish*11.7
  const r=12.4
  const extension=(pose?.slide ?? 0)/70
  const axis=mix(mix(a-.44,1.06,park),1.05-.38*extension,reach)
  const nx=r*sin(axis),ny=-r*cos(axis)
  const x1=wx+nx,y1=wy+ny,x2=wx-nx,y2=wy-ny
  function drawFan() {
    g.save()
    g.translate(hx,hy)
    g.rotate(angle*rad)
    g.translate(-284,-329)
    // A slight turn of the fan plane shows the changing angle to the air.
    g.save()
    const roll=1-.07*swish*swish-.12*guard-.23*park
    about(g,284,329,-18.4)
    g.translate(284,329);g.scale(roll,1-.085*guard);g.translate(-284,-329)
    about(g,284,329,18.4)
    asset.fan(g)
    g.restore()
    const tip=352-15.5*rise(guard,.1,.78), end=292-(352-tip)*.34
    const handle='M275.4 305 L'+(end-3)+' '+tip+' Q'+end+' '+(tip+2)+' '+(end+3)+' '+(tip-1)+' L281.5 301'
    paint(g,handle,tint(g,280,318,287,316,'#b67e4e','#efc589','#c69160'),ink,1.5)
    g.restore()
  }
  const resting=pose && t>=5.35 && t<7.83
  if(resting)drawFan()
  const contour='M218.5 343 Q228 331 240 326 Q'+(243+13*extension*reach)+' '+(332+16*reach)+' '+
    mix(244+guard*3,247+26*extension,reach)+' '+mix(335+guard*6,371,reach)+
    ' Q'+mix(252+guard*3-park*10,248+47*extension,reach)+' '+mix(333+guard*11,395,reach)+' '+x1+' '+y1+
    ' L'+x2+' '+y2+' C'+mix(259-guard*4-park*16,223+48*extension,reach)+' '+mix(359+guard*14,406,reach)+
    ' '+mix(242-guard*3-park*13,219+35*extension,reach)+' '+mix(370+guard*4,391,reach)+' '+mix(230-5*park,221+25*extension,reach)+
    ' '+(365+10*reach)+' Q'+(222+12*extension*reach)+' 355 218.5 343Z'
  paint(g,contour,tint(g,ex+15*reach,ey-15,ex-2-10*reach,ey+17+reach*100,'#f4cfb3','#ffe6ca','#ffe4c4','rgb('+[238+17*reach,180+46*reach,147+46*reach].map(Math.round).join(',')+')'),ink,2.02)
  clip(g,contour,()=>{
    paint(g,'M216 345 Q225 335 244 326 L244 333 Q233 338 223 351Z','#ba725e4d')
    paint(g,'M244 '+(335+guard*6)+' q-6 2 -10 8',null,'#ad6d56',.9)
  })
  if(open>0) {
    // The wrist is continuous skin. Hide the construction edge under the palm.
    paint(g,'M'+(wx-.936*nx)+' '+(wy-.936*ny)+' L'+(wx+.936*nx)+' '+(wy+.936*ny),
      null,'#ffe3c3',2.87)
  }
  if(!resting)drawFan()
  // Round the wrist into the base of the palm without lengthening any fingers.
  g.save()
  g.translate(wx,wy)
  if(pose){pose.hand(g,open,reach,(bend+guard*31+swish*6)*rad,nx,ny);g.restore();return}
  g.rotate((bend+guard*31+swish*6)*rad);g.translate(-284,-329)
  oval(g,281,329,14.3,16.4,'#ffe0c0')
  asset.fingers(g)
  paint(g,'M267 332 Q266 321 276 311 M293 342 Q289 347 279 345',null,'#55352a',1.4)
  if(guard>0) {
    g.globalAlpha=rise(guard,.08,.6)
    paint(g,'M283 340 Q288 337 293 341 Q289 347 282 345Z','#f9d8b8')
    paint(g,'M286 338 Q290 338 293 341 Q289 346 281 345',null,'#59382a',1.35)
  }
  g.restore()
}
function render(g,t,side,desktop=false,story) {
  const phase=2*PI*t/length
  const guard=hold(t,3.58,5.37,6.00,7.95)
  const idle=u=>(.92*sin(10*PI*u/length-.7)+.08*sin(20*PI*u/length+1.05))*(1-hold(u,3.04,3.84,7.61,8.46))
  const swish=idle(t)
  const breeze=.73*idle(t-.165)+.24*sin(phase*3+.12)+.29*wave(t,4.27,4.91,5.80)
  g.save()
  if(desktop) {
    g.clearRect(0,0,g.canvas.width,g.canvas.height)
    g.scale(2,2)
  } else {
    g.fillStyle='#ffffff';g.fillRect(0,0,side,side)
    g.translate(side*.5,side*.5);g.scale(side/620,side/620);g.translate(-290,-258)
  }
  if(story) {
    if(!desktop)story.pet(g,t)
    story.actor(g,t)
    g.restore()
    return
  }
  asset.seated(g)
  face(g,t,5.5*hold(t,3.07,4.50,5.97,7.87),breeze)
  if(!desktop)cat(g,t)
  arm(g,t,guard,swish)
  asset.melon(g)
  g.restore()
}

// Render the same scene without paper. Send the two premultiplied layers to
// the packer separately so it can record the visible cat under the moving fan.
async function desktopFrames(story) {
  const layers=[0,1].map(()=>{
    const canvas=createCanvas(592*2,512*2)
    const g=canvas.getContext('2d')
    style(g)
    return {canvas,g}
  })
  const [actor,pet]=layers
  pet.g.scale(2,2)
  for(let i=0;i<count;i++) {
    render(actor.g,i/fps,0,true,story)
    pet.g.clearRect(0,0,592,512)
    ;(story?.pet ?? cat)(pet.g,i/fps)
    for(const {canvas} of layers) {
      if(!process.stdout.write(canvas.data()))await once(process.stdout,'drain')
    }
  }
}
async function main(story) {
  if(story?.prepare)await story.prepare()
  else await prepare()
  const [n='1440', ...times]=process.argv.slice(2)
  if(n==='--desktop')return desktopFrames(story)
  sharp.cache(false)
  sharp.concurrency(2)
  const size=Number(n)
  const canvas=createCanvas(size,size),g=canvas.getContext('2d')
  style(g)
  if(times.length) {
    for(const time of times) {
      render(g,+time,size,false,story)
      fs.writeFileSync(path.join(process.env.JOB || '.',time+'.png'),canvas.toBuffer('image/png'))
    }
  } else {
    for(let i=0;i<count;i++) {
      render(g,i/fps,size,false,story)
      // Ease the difference between painted linework and the freshly drawn joints.
      const data=await sharp(canvas.data(),{raw:{width:size,height:size,channels:4}})
        .blur(.67).raw().toBuffer()
      if(!process.stdout.write(data))await once(process.stdout,'drain')
      if(i%60===0)console.error('render '+i+'/'+count)
    }
  }
}
module.exports={main,asset,loadArt,part,slice,src,rise,wave,hold,mix,paint,clip,tint,shade,oval,about,ink,furInk,face,arm,catEye,quietTail}
if(require.main===module)main().catch(e=>{console.error(e);process.exitCode=1})



