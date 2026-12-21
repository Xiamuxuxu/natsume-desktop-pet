// Offline cel animation of the fan in the supplied watermelon clip.
const fs=require('fs')
const {createCanvas,ImageData,Path2D}=require('@napi-rs/canvas')
const [source,out]=process.argv.slice(2)
const fd=fs.openSync(source,'r'), dst=fs.openSync(out,'w')
const W=1280,H=720,X=400,Y=255,w=360,h=425
function frame(i){
  const b=Buffer.alloc(W*H*4)
  if(fs.readSync(fd,b,0,b.length,i*b.length)!==b.length)throw Error('Missing frame '+i)
  const c=createCanvas(W,H)
  for(let k=0;k<b.length;k+=4){const r=b[k];b[k]=b[k+2];b[k+2]=r}
  c.getContext('2d').putImageData(new ImageData(new Uint8ClampedArray(b),W,H),0,0)
  return c
}
const path=s=>new Path2D(s)
const clamp=x=>Math.max(0,Math.min(1,x))
const ease=x=>clamp(x)**2*(3-2*clamp(x))
const radians=d=>d*Math.PI/180
const mix=(a,b,t)=>a+(b-a)*t
async function main(){
  // One exposure of the original film supplies the entire grip. Trace
  // the cheek-facing rim and leave the palm open at the wrist.
  const hold=frame(325)
  const grip=path(`M516 430 C516 418 520 407 527 402 L526 401
    C483 407 446 377 446 339 C446 304 476 280 518 279
    C552 278 574 302 574 335 Q574 378 540 398 L541 400
    Q552 397 555 407 L561 418 Q561 423 562 426 Q564 439 556 448
    L560 462 Q560 468 547 468 L542 453 L532 453 Z`)
  // Keep one unscaled exposure from the collar to the sleeve hem. The
  // moving hand is outside this contour. Only the forearm below it bends.
  const shirt=frame(170),fruit=frame(160),paw=frame(170)
  // Follow the filmed hem below the rim, including the small shaded
  // triangle between the inner elbow and the open sleeve.
  const cloth=shirt.getContext('2d')
  const sourceSleeve=cloth.getImageData(420,367,105,64)
  const hem=hold.getContext('2d').getImageData(420,367,105,64)
  const aligned=cloth.createImageData(105,64)
  for(let y=0;y<64;y++)for(let x=0;x<105;x++){
    const u=x+5*ease(y/45)*ease((x-10)/18)
    const a=4*(y*105+x), b=4*(y*105+Math.floor(u))
    for(let ch=0;ch<4;ch++){
      const base=mix(sourceSleeve.data[b+ch],sourceSleeve.data[b+ch+4],u%1)
      aligned.data[a+ch]=x>=88?255:mix(base,hem.data[a+ch],ease((y-36)/12)*ease((x-6)/12))
    }
  }
  cloth.putImageData(aligned,420,367)
  cloth.save()
  cloth.clip(path('M435 430 L502 430 L471 470 L432 468 Z'))
  cloth.drawImage(hold,0,0)
  cloth.restore()
  const top=path('M402 347 Q409 339 421 336 L451 335 L498 355 L513 393 L504 430 L493 430 L486 425 Q471 434 454 449 L462 456 L453 468 L440 476 L409 462 Z')
  const shade=createCanvas(W,H),sg=shade.getContext('2d')
  sg.drawImage(shirt,0,0)
  sg.globalCompositeOperation='destination-in'
  const edge=sg.createLinearGradient(465,440,477,455)
  edge.addColorStop(0,'#fff');edge.addColorStop(1,'rgba(255,255,255,0)')
  sg.fillStyle=edge;sg.fillRect(0,0,W,H)
  function paintArm(g,tip,heel,k,hx,hy){
    // Fixed shoulder, cuff and inner elbow from the same source pose.
    const [u,v]=tip,[x,y]=heel
    const bend=ease((k-.28)/.72)
    const innerX=499-8*bend,innerY=436+3*bend
    const ex=485-5*bend,ey=475+4*bend
    // Share both contours between the fill and the outline. End the
    // wrist in the palm on a tangent rather than at a pointed corner.
    function contour(){
      g.moveTo(u,v)
      g.bezierCurveTo(u-12,v+4*bend-8*(1-bend),innerX+9,innerY+4-5*bend,innerX,innerY)
      g.lineTo(486,425)
      g.quadraticCurveTo(470,435,454,449)
      g.quadraticCurveTo(472-4*bend,ey-1,ex,ey)
      g.bezierCurveTo(ex+15,ey+2-bend*3,x-10,y+1+4*bend,x,y)
    }
    g.save()
    g.lineJoin='round';g.lineCap='round'
    g.beginPath()
    contour()
    g.lineTo(hx,hy)
    g.closePath()
    const wash=g.createLinearGradient(475,435,498,462)
    wash.addColorStop(0,'#d9977e');wash.addColorStop(.3,'#ffe1bc')
    wash.addColorStop(.66,'#ffeac6');wash.addColorStop(1,'#ffebcf')
    g.filter='blur(0.8px)';g.fillStyle=wash;g.fill()
    g.save()
    g.clip()
    // Keep the shadow perpendicular to the moving forearm.
    const dx=x-ex,dy=y-ey,n=Math.max(1,Math.hypot(dx,dy))
    const underside=g.createLinearGradient(ex+dy*26/n,ey-dx*26/n,ex,ey)
    underside.addColorStop(0,'rgba(255,250,220,0.18)')
    underside.addColorStop(.65,'rgba(255,234,202,0)')
    underside.addColorStop(1,'rgba(204,105,74,0.28)')
    g.fillStyle=underside;g.fillRect(450,400,150,102);g.restore()
    g.beginPath();contour()
    g.lineWidth=2.9;g.strokeStyle='#634432';g.stroke()
    g.restore()
    if(bend>0){
      g.save();g.globalAlpha=.77*bend;g.lineWidth=1.65;g.lineCap='round'
      g.strokeStyle='#845343';g.filter='blur(.65px)'
      g.beginPath();g.moveTo(innerX,innerY);g.quadraticCurveTo(485,439,480,446);g.stroke()
      g.restore()
    }
    g.save()
    g.clip(path('M413 349 L454 342 L481 370 L490 425 L497 434 L480 457 L471 462 L435 466 Z'))
    g.drawImage(shade,0,0);g.restore()
  }
  // At contact the original fan hides a strip of cheek. Register the
  // clean exposure against visible landmarks along the ear, eye and chin.
  const side=paw.getContext('2d').getImageData(640,350,228,277).data
  function recover(g,j){
    const r=g.getImageData(640,350,228,277),d=r.data
    function offset(x0,x1,y0,y1){
      let best=Infinity,shift=[0,0]
      for(let dy=-5;dy<=7;dy++)for(let dx=-15;dx<=18;dx++){
        let sum=0
        for(let y=y0;y<y1;y+=2)for(let x=x0;x<x1;x+=2){
          const i=4*((y-350)*228+x-640)+1
          sum+=Math.abs(side[i]-d[i+4*(dx+dy*228)])
        }
        if(sum<best){best=sum;shift=[dx,dy]}
      }
      return shift
    }
    const ear=offset(718,824,373,444),eye=offset(727,828,463,517)
    const chin=offset(725,801,518,575)
    for(let y=389;y<613;y++){
      let p=ease((y-419)/63),q=ease((y-506)/43)
      const dx=mix(mix(ear[0],eye[0],p),chin[0],q),dy=mix(mix(ear[1],eye[1],p),chin[1],q)
      const fade=ease((y-389)/32)*(1-ease((y-602)/10))*(1-ease((j-236)/3)*ease((y-522)/19))
      for(let x=652;x<759;x++){
        const a=fade*ease((759-x)/29)*ease((x-652)/7)
        const u=x-640-dx,v=y-350-dy,b=Math.floor(u),h=Math.floor(v)
        if(b<0||h<0)continue
        const k=(h*228+b)*4,m=((y-350)*228+x-640)*4
        for(let l=0;l<3;l++){
          const f=k+l
          const col=mix(mix(side[f],side[f+4],u-b),mix(side[f+912],side[f+916],u-b),v-h)
          d[m+l]=Math.round(mix(d[m+l],col,a))
        }
      }
    }
    g.putImageData(r,640,350)
  }
  const clear=frame(252), fringe=frame(253)
  for(let j=154;j<=278;j++){
    const original=frame(j),c=createCanvas(W,H),g=c.getContext('2d')
    g.drawImage(original,0,0)
    function layer(mask,img){
      g.save();g.clip(mask)
      if(img)g.drawImage(img,0,0)
      else {g.fillStyle='#fff';g.fillRect(0,0,W,H)}
      g.restore()
    }
    // Clear the filmed fan only where it obscures the shoulder and melon.
    if(j<174||j>=246){
      layer(path('M444 348 L477 301 L516 283 L678 283 L686 414 L681 519 L661 566 L548 509 L539 499 L466 494 L449 454 Z'))
      layer(path('M431 338 L469 273 L526 273 L522 403 L463 419 L444 395 Z'),shirt)
      // Preserve the hair tips above the raised rim. The filmed head
      // turns slightly between the two sides of the gesture.
      if(j>=246){
        layer(path('M453 301 L477 265 L539 261 L615 263 L614 310 L504 318 L465 334 L430 330 Z'),fringe)
      }else{
        g.save()
        g.translate(2*(1-ease((j-159)/11)),1-ease((j-163)/6))
        layer(path('M457 299 L483 263 L541 263 L540 305 L511 317 L466 331 L433 329 Z'),shirt)
        g.restore()
        layer(path('M535 278 L589 276 L594 309 L535 302 Z'))
      }
      if(j>=246&&j<=247)layer(path('M681 363 L699 362 L700 460 L705 549 L677 552 L674 523 Z'),clear)
      if(j>=170&&j<174)layer(path('M677 331 L698 330 L700 413 L690 457 L673 464 Z'),paw)
    }else{
      layer(path('M450 353 L482 310 L690 310 L700 415 L697 456 L681 502 L693 535 L690 543 L682 558 L676 590 L658 598 L557 649 L544 501 L473 493 L451 452 Z'))
      recover(g,j)
    }
    layer(top,shirt)
    layer(path('M550 510 L658 510 L665 574 L699 642 L679 671 L551 671 Z'),fruit)
    // One angular trajectory through the block and release. The grip
    // never swaps sides. Let the final pose settle before fanning resumes.
    const t=ease((j-157)/37)*(1-ease((j-222)/41))
    const arc=Math.sin(Math.PI*t)
    const hx=539+15*t+7*arc,hy=425+79*t-4*arc
    const angle=radians(142*t+1.4*Math.sin((j-200)*.155)*t)
    const at=(x,y)=>[hx+x*Math.cos(angle)-y*Math.sin(angle),hy+x*Math.sin(angle)+y*Math.cos(angle)]
    const turn=ease(t/.67)
    paintArm(g,at(-21,5),[hx-7+4*turn,hy+26-turn*24],1-t,hx,hy)
    g.save()
    g.translate(hx,hy);g.rotate(angle);g.translate(-539,-425)
    layer(grip,hold)
    g.restore()
    if(t<.05){
      g.save()
      g.globalAlpha=1-ease(t/.05)
      layer(path('M450 449 L480 416 L498 416 L513 413 L518 429 L532 454 L519 480 L476 485 Z'),hold)
      g.restore()
    }
    fs.writeSync(dst,g.getImageData(X,Y,w,h).data)
  }
  fs.closeSync(dst);fs.closeSync(fd)
}
main().catch(e=>{console.error(e);process.exitCode=1})
