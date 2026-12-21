// The source sheet is the only painted input for this scene.
const {main,asset,part,rise,wave,hold,mix,paint,clip,tint,shade,oval,about,ink,furInk}=require('./Gentle.cjs')
const {panels}=require('./KeyArt.cjs')
const {PI,sin,cos}=Math,rad=PI/180
const pushStart=5.96, landed=434/60, slide=t=>rise(t,pushStart,landed)
const fruit=t=>308+76*slide(t)
const fanRim=[]
const keys=[0,1.3,2.27,3.21,4.06,5.62,landed+1/60,8.11]
const panelAt=t=>keys.reduce((k,start,i)=>t>=start?i+1:k,1)
let art
const draw=(g,i)=>g.drawImage(art[i],0,0,560,512)
function layer(key,i,rect,path,dx=0,dy=0) {
  part(key,...rect,g=>{g.translate(dx,dy);clip(g,path,()=>draw(g,i))})
}
async function prepare(){
  art=[null,...await panels()]
  // Isolate the original hat and face, down to the chin. Use the unobstructed
  // third pose as the backing behind all eight pairs of eyes.
  part('portrait',0,0,352,255,g=>{
    clip(g,'M1 5 H350 V199 L252 211 Q251 238 196 251 Q157 246 128 226 L126 239 L115 222 L108 229 L98 213 L54 203 L3 199Z',()=>draw(g,3))
    for(const [x,y,r] of [[163,186,29],[234,188,23]]){
      for(let n=0;n<3;n++)shade(g,x,y,r,26,'#ffeacb')
    }
    shade(g,194,225,26,10,'#ffe9cb')
    shade(g,194,225,26,10,'#ffe9cb')
  })
  // Use individual painted lids and smiles at their original size. Only
  // the exposed height changes in the short blink between expressions.
  const offsets=[[0,0],[1,2],[0,0],[-2,0],[-1,0],[2,-4],[1,0],[2,0]]
  offsets.forEach(([dx,dy],n)=>{
    part('eyes'+(n+1),126,159,135,53,g=>{
      clip(g,'M135 178 Q147 159 180 166 Q191 178 180 205 L147 205 Q136 198 135 178 M213 168 Q239 158 254 174 L250 199 Q234 209 217 202Z',()=>{
        g.translate(dx,dy);draw(g,n+1)
      })
      const c=require('@napi-rs/canvas').createCanvas(405,159),ctx=c.getContext('2d')
      ctx.scale(3,3);ctx.translate(-126,-159)
      shade(ctx,163,184,30,21,'#ffffff')
      shade(ctx,234,186,22,21,'#ffffff')
      g.globalCompositeOperation='destination-in';g.drawImage(c,126,159,135,53)
    })
    part('smile'+(n+1),169,213,50,29,g=>clip(g,'M173 217 Q193 215 216 219 L212 236 Q188 239 172 228Z',()=>{
      g.translate(dx,dy);draw(g,n+1)
    }))
  })
  part('sitting',12,217,294,281,g=>{
    // Underpaint the small area revealed when the chin tilts. The visible
    // collar, shirt, seated legs and planted hand remain the pixels of KF1.
    paint(g,'M135 224 L184 228 L195 269 L151 259Z',
      tint(g,166,234,165,257,'#a15d46','#e2a183'))
    paint(g,'M124 248 Q130 239 140 235 L160 257 L135 272Z','#d2daeb')
    clip(g,'M12 307 L89 251 Q128 245 140 234 Q162 246 199 248 L211 257 L215 308 L216 348 L225 365 L239 372 L288 371 L300 414 L255 494 L19 494Z',()=>{
      g.translate(0,-1);draw(g,1)
    })
    paint(g,'M211 260 Q223 276 221 294 L215 349 L215 355 L211 332 L212 299Z',
      tint(g,210,277,223,288,'#fefaf3','#b4b9cc'))
    paint(g,'M207 257 Q223 267 221 294 L215 349',null,'#48404a',1.45)
  })
  // KF3 has a completely unobstructed fan. Register its bamboo grip
  // and retain the printed disc, fingers and handle as a single cutout.
  part('grip',183,183,145,184,g=>{
    g.translate(282,328);g.rotate(-31*rad);g.translate(-289,-333)
    clip(g,'M251 252 C254 180 375 192 362 272 L346 299 L310 314 L311 336 L296 355 L290 356 L284 367 L274 367 L272 349 L269 334 L269 328 Q272 317 284 311 Q248 300 251 252Z',()=>draw(g,3))
  })
  const temp=require('@napi-rs/canvas').createCanvas(250,234),ct=temp.getContext('2d')
  ct.scale(2,2);ct.translate(-195,-193);asset.grip(ct)
  const pixels=temp.data()
  for(let x=0;x<250;x++)for(let y=0;y<234;y++){
    if(pixels[(x+y*250)*4+3]>=128){fanRim.push([195+x/2-282,193+y/2-328]);break}
  }
  layer('melon',1,[262,411,98,97],'M264 486 L300 416 L315 416 L356 484 L349 506 L264 506Z')
  assembleArm()
  prepareCat()
}
function drawPortrait(g,t){
  const look=hold(t,1.8,2.84,3.6,4.52),tilt=hold(t,3.89,4.9,5.28,6.13)
  const nod=hold(t,5.39,6.31,7.09,7.8),warm=rise(t,7.94,8.97)
  g.save()
  g.translate(.8*look-1.4*nod,-2+1.2*look+3.3*nod+.62*sin(t*2.6))
  about(g,174,244,.9*look-3.7*tilt+2.8*nod+.8*warm+.16*sin(2.7*t))
  asset.portrait(g)
  const k=panelAt(t)
  const blink=[1.3,2.27,5.62,8.11].reduce((s,v)=>s+wave(t,v-.18,v,v+.21),0)
  g.save()
  if([2,3,4,5,8].includes(k)&&blink>0){
    const edge=162+39*blink
    clip(g,'M125 '+edge+' H260 V209 H125Z',()=>asset['eyes'+k](g))
    g.globalAlpha=rise(blink,.19,.62)
    g.translate(0,edge-186-10*rise(blink,.72,1))
    asset.eyes1(g)
  }else asset['eyes'+k](g)
  g.restore()
  asset['smile'+k](g)
  g.restore()
}
function actor(g,t){
  asset.sitting(g)
  drawPortrait(g,t)
  fanArm(g,t)
  if(t<pushStart)watermelon(g,t)
}
function watermelon(g,t){
  g.save();g.translate(fruit(t)-308,0);asset.melon(g);g.restore()
}

// Two constant-length segments. The round fan, handle, grip and forearm
// share one local coordinate system. Positive screen y points to the floor.
const S={x:211,y:282},upperLength=85,foreLength=64
const gripAngle=26*rad,bevel=.545
const cx=foreLength-20*cos(gripAngle)+66*sin(gripAngle)
const cy=-20*sin(gripAngle)-66*cos(gripAngle)
const lever=Math.hypot(cx,cy),offset=Math.atan2(cy,cx)
function assembleArm(){
  part('forearm',-18,-125,153,156,g=>{
    const under='M0 -12 C18 -12 37 -10 56 -9 L57 9 Q29 13 0 12 A12 12 0 0 1 0 -12Z'
    paint(g,under,tint(g,20,-12,22,12,'#ffdbb4','#ffe8cd','#ffe4c4','#edae92'),ink,1.85)
    clip(g,under,()=>shade(g,14,1,18,10,'#ffe6c7c0'))
    g.translate(foreLength,0);g.rotate(gripAngle);g.translate(-282,-328)
    paint(g,'M267 326 Q264 336 277 344 Q286 344 293 333 L285 315 Q275 312 267 326Z','#ffdfbf')
    asset.grip(g)
  })
  const skin='M-13 46 Q-12 60 -12 85 A12 12 0 0 0 12 85 Q12 64 13 46Z'
  part('upper',-19,39,38,63,g=>paint(g,skin,'#ffe3c4',ink,2.65))
  part('elbowWash',-19,39,38,63,g=>{
    paint(g,skin,tint(g,1,54,0,84,'#d68d70','#ffdeb8','#ffe6c7','#ffe3c4'))
    clip(g,skin,()=>paint(g,'M-14 69 Q0 60 14 58 L14 42 L-14 42Z','#b9635039'))
  })
}
// Solve for the elbow behind the grip. Stay on the same branch while the
// hand crosses the lap, so the segments never swap sides or stretch.
function solveArm(x,y) {
  const dx=x-S.x,dy=y-S.y,d=Math.hypot(dx,dy)
  const c=(d*d+lever*lever-upperLength*upperLength)/(2*d*lever)
  if(Math.abs(c)>1)throw Error('Fan out of reach')
  const a=Math.atan2(dy,dx)-Math.acos(c), fore=a-offset
  const ex=x-lever*cos(a),ey=y-lever*sin(a)
  const upper=Math.atan2(ey-S.y,ex-S.x)
  return {ex,ey,upper,fore,angle:fore+gripAngle,x,y,
    hx:ex+foreLength*cos(fore),hy:ey+foreLength*sin(fore)}
}
function contactX(q) {
  const c=cos(q.angle),s=sin(q.angle)
  let far=-Infinity
  for(const [x,y] of fanRim)far=Math.max(far,(c+bevel*s)*x+(bevel*c-s)*y)
  return q.hx+bevel*(q.hy-421)+far+6.4
}
function pushPose(u){
  const y=402+1.8*u
  let lo=231+76*u,hi=275+76*u
  for(let i=0;i<18;i++){
    const x=(lo+hi)/2
    if(contactX(solveArm(x,y))>308+76*u)hi=x
    else lo=x
  }
  return solveArm((lo+hi)/2,y)
}
function fanPose(t) {
  const swing=sin(2*PI*(t-.17)/1.84)
  const pivot=solveArm(268,263),a=pivot.fore+offset+6.5*rad*swing
  const rx=pivot.ex+lever*cos(a),ry=pivot.ey+lever*sin(a)
  if(t<=3.92){
    const u=rise(t,2.07,3.40),arc=4*u*(1-u)
    return solveArm(mix(rx,334,u)+15*arc,mix(ry,394,u)-5*arc)
  }
  if(t<pushStart){
    const q=pushPose(0),u=rise(t,3.92,pushStart)
    return solveArm(mix(334,q.x,u),mix(394,q.y,u)-41*4*u*(1-u))
  }
  if(t<landed)return pushPose(slide(t))
  const q=pushPose(1),u=rise(t,landed,8.53)
  return solveArm(mix(q.x,rx,u)-16*4*u*(1-u),mix(q.y,ry,u))
}
function sleeve(g,q) {
  // The cap stays attached to the shoulder. Only the hem follows the upper arm.
  const d=q.upper-PI/2
  const edge=(x,y)=>(S.x+x*cos(d)-y*sin(d))+' '+(S.y+x*sin(d)+y*cos(d))
  const hemL=edge(-19,60), hemR=edge(20,53)
  const under='M'+hemL+' Q'+edge(2,66)+' '+hemR+' L'+edge(3,39)+'Z'
  paint(g,under,'#bfc2d2','#504554',1.6)
  const cloth='M202 257 Q220 263 '+edge(16,3)+' Q'+edge(17,27)+' '+hemR+
    ' Q'+edge(2,49)+' '+hemL+' Q'+edge(-14,31)+' '+edge(-13,18)+' Q195 274 202 257Z'
  paint(g,cloth,tint(g,S.x-19*cos(d)-33*sin(d),S.y-19*sin(d)+33*cos(d),
    S.x+16*cos(d)-33*sin(d),S.y+16*sin(d)+33*cos(d),'#a5acc4','#e7e8ed','#fffdf5','#f8f8ef'))
  clip(g,cloth,()=>{
    paint(g,'M'+edge(-17,54)+' Q'+edge(0,42)+' '+edge(22,47),null,'#9ca4b8',1)
    paint(g,'M'+edge(-17,38)+' Q'+edge(-7,32)+' '+edge(-3,9)+' Q'+edge(-4,30)+' '+edge(-17,48),'#b6bace7d')
  })
  paint(g,'M203 257 Q220 263 '+edge(16,3)+' Q'+edge(17,27)+' '+hemR+' Q'+edge(2,49)+' '+hemL+
    ' Q'+edge(-14,31)+' '+edge(-13,18),null,'#494352',1.85)
}
function fanArm(g,t){
  const q=fanPose(t)
  const upper=part=>{g.save();g.translate(S.x,S.y);g.rotate(q.upper-PI/2);part(g);g.restore()}
  upper(asset.upper)
  g.save();g.translate(q.ex,q.ey);g.rotate(q.fore);asset.forearm(g);g.restore()
  upper(asset.elbowWash)
  sleeve(g,q)
}

// Register each expression at the bridge of the nose. The original
// linework, pink ears, forehead spots, cheek marks and bell are preserved.
function prepareCat(){
  // Continue a narrow strip of the coat where the leaning head reveals it.
  part('back',348,326,188,155,g=>{
    const back='M358 425 C370 377 401 343 447 342 C490 342 528 376 524 416 Q518 448 478 453 L456 458 Q435 472 406 470 Q348 469 358 425Z'
    paint(g,back,tint(g,437,344,439,470,'#fff4e4','#fdfbf7','#fffdfa','#e0d5d8'),furInk,1.8)
    clip(g,back,()=>{
      paint(g,'M395 362 Q431 329 472 338 L505 366 Q452 354 414 382Z',tint(g,429,339,430,369,'#f6c487','#eba964'))
      paint(g,'M422 365 C460 339 507 358 507 375 Q497 405 422 365Z',tint(g,466,356,468,391,'#b1a69b','#9f9189'))
      paint(g,'M386 413 Q446 437 452 390 Q449 445 408 452 L370 445Z','#b3989020')
      paint(g,'M472 445 Q463 422 481 403',null,'#52403b',1.6)
    })
  })
  layer('tailTip',1,[449,396,98,84],
    'M524 408 Q547 429 536 457 L508 478 H463 Q443 460 466 444 Q511 444 524 420Z')
  layer('bell',1,[372,445,29,29],'M376 460 Q377 449 386 450 Q397 450 394 462 Q392 470 382 469 Q376 467 376 460Z')
  const face1='M321 394 L334 343 L363 349 L393 354 Q407 354 417 358 Q436 348 447 350 Q452 355 447 384 C467 426 440 445 404 449 Q368 456 345 440 Q329 430 326 423Z'
  const face5='M328 398 L337 342 L379 352 Q397 351 420 357 Q447 350 455 353 Q458 359 446 380 C469 425 440 447 399 452 Q360 455 344 440 Q326 422 330 402Z'
  const face6='M348 394 L361 316 L407 326 Q438 318 476 320 Q479 340 470 364 C490 403 458 433 415 433 Q371 432 355 405 L348 394Z'
  const face3='M333 353 L351 313 L355 281 L438 282 L467 285 L460 332 Q477 367 451 385 Q412 410 369 395 L332 379Z'
  const face4='M339 366 L341 332 L350 280 L469 280 L458 330 Q482 387 420 399 L383 396 L380 382 L366 378 L351 374 L343 369Z'
  const heads=[
    [1,0,0,face1],[2,2,0,face1],[3,-13,52,face3],[4,-8,54,face4],
    [5,-2,1,face5],[6,-23,20,face6],[1,0,0,face1],[1,0,0,face1]
  ]
  for(let n=0;n<8;n++){
    const [i,x,y,mask]=heads[n]
    part('mood'+(n+1),310,326,162,144,g=>{
      // The paw near the fan obscures the bottom of KF4. The hidden
      // contour comes from the resting drawing underneath.
      if(i===4){
        paint(g,'M337 416 Q343 443 380 450 L392 414Z','#fefcf8')
        paint(g,'M337 416 Q343 443 380 450',null,furInk,1.7)
      }
      g.save();g.translate(x,y);clip(g,mask,()=>draw(g,i));g.restore()
      if(n===6){
        for(const x of [357,405])shade(g,x,414,17,10,'#fffdfa')
        clip(g,'M341 400 H373 L373 420 H341Z M388 400 H421 V420 H388Z',()=>{g.translate(-3,53);draw(g,7)})
      }
    })
  }
}
function pet(g,t){
  const k=panelAt(t),pulse=sin(2*PI*t/3.45)
  const lean=hold(t,1.68,2.96,3.44,4.12),reach=hold(t,2.07,3.24,3.48,3.98)
  const angry=hold(t,3.56,4.14,landed,landed+.21),joy=rise(t,landed,landed+.26)
  const bite=rise(t,7.55,8.16)
  const chew=wave(t,7.80,8.15,8.46)+wave(t,8.46,8.75,9.01)+wave(t,9.01,9.27,9.57)
  const alert=wave(t,3,3.38,3.75)
  const tap=wave(t,3.8,4.12,4.4)+wave(t,4.53,4.87,5.18)
  const wag=joy*(.5-.5*cos((t-landed)*2*PI/1.16))
  g.save()
  g.translate(28,0)
  g.save()
  about(g,466,466,0,1,1+.012*pulse)
  asset.back(g)
  about(g,518,413,11*tap+12*wag)
  asset.tailTip(g)
  g.restore()
  g.save()
  const pawX=-30*reach+3*angry-45*bite, pawY=-4*reach+3*bite
  // The toes lead the reach. Keep the hidden end attached under the chin.
  paint(g,'M'+(350+pawX)+' '+(428+pawY)+' Q367 396 398 423 L391 458 Q365 466 '+(366+pawX)+' '+(464+pawY)+'Z',
    tint(g,362,426,362,464,'#ded2d0','#fffdfa','#eee5e5'),furInk,1.65)
  g.translate(pawX,pawY)
  paint(g,'M350 428 Q334 441 341 454 Q346 467 368 465 C381 464 390 450 392 430Z',
    tint(g,354,434,354,466,'#e2d9d6','#fffdf9','#fffcfa','#e0d6d7'))
  paint(g,'M350 428 Q334 441 341 454 Q346 467 368 465',null,furInk,1.72)
  paint(g,'M363 464 Q363 461 361 459 M368 464 Q369 461 366 458',null,'#80625a',1.23)
  g.restore()
  const near='M434 445 Q400 450 395 461 Q393 473 422 469 Q443 467 456 458'
  paint(g,near+' Q459 449 451 437Z',tint(g,423,451,457,451,'#fcfbf7','#fcfbf79d','#fcfbf700'))
  paint(g,near,null,furInk,1.65)
  paint(g,'M455 458 Q458 456 461 456',null,furInk,1.52)
  paint(g,'M401 468 Q400 464 403 461 M407 469 Q406 466 408 463',null,'#80625a',1.22)
  g.save()
  g.translate(-6*lean+10*hold(t,2.95,3.27,3.94,4.45)+4*angry-17*bite,-1.2*pulse-6*lean-6*alert-12*bite-9*wave(t,landed,7.52,7.96)+3*chew)
  about(g,385,441,-2*lean+4.8*angry-4*bite)
  paint(g,'M344 426 C374 443 436 423 445 383 C474 445 394 484 344 438Z',
    tint(g,400,419,400,458,'#873733','#bf5044','#963834'),furInk,1.5)
  const twitch=wave(t,.73,1.01,1.31)
  g.save()
  about(g,387,410,-1.1*twitch,1+.015*angry+.028*chew,1+.012*angry)
  asset['mood'+k](g)
  g.restore()
  g.save();g.translate(19*bite,1);asset.bell(g);g.restore()
  g.globalAlpha=joy*.39
  for(const x of [353,409])shade(g,x,427,14,7,'#fa897eba')
  g.restore()
  g.restore()
  if(t>=pushStart)watermelon(g,t)
}
function drawSheet(g,t) {
  const i=panelAt(t)
  g.save()
  g.translate([-3,-1,0,2,-2,8,0,0][i-1],i===1?-1:0)
  draw(g,i)
  g.restore()
}
async function loadSheet(){art=[null,...await panels()]}
async function transparentSheet(file) {
  const sharp=require('sharp'), {createCanvas}=require('@napi-rs/canvas')
  await loadSheet()
  const width=560,height=512,frames=[]
  const times=[...keys,9.6].map(t=>Math.round(Math.ceil(t*60)/60*1000))
  for(const t of keys){
    const canvas=createCanvas(width,height),ctx=canvas.getContext('2d')
    ctx.imageSmoothingQuality='high'
    drawSheet(ctx,t)
    frames.push(Buffer.from(ctx.getImageData(0,0,width,height).data))
  }
  const delay=keys.map((_,i)=>times[i+1]-times[i])
  await sharp(Buffer.concat(frames),{raw:{width,height:height*keys.length,channels:4,pageHeight:height}})
    .webp({lossless:true,loop:0,delay}).toFile(file)
  const check=await sharp(file,{animated:true}).metadata()
  if(!check.hasAlpha||check.pages!==8||String(check.delay)!==String(delay))throw Error('Invalid animation')
  console.log(check.width,check.pageHeight,check.pages,check.hasAlpha,check.delay)
}
const original=process.argv[2]==='--sheet'
if(original)process.argv.splice(2,1)
const rendering=process.argv[2]==='--sheet-webp'?transparentSheet(process.argv[3]):
  main(original?{prepare:loadSheet,actor:drawSheet,pet:()=>{}}:{prepare,actor,pet})
rendering.catch(e=>{console.error(e);process.exitCode=1})
