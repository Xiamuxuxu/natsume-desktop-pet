// Motion drawing for the second panel of the project's summer sheet.
// All positions are in the coordinate system of #pose-2. t is measured in seconds.
const fs = require('node:fs'), path = require('node:path'), xml = require('xml-js')
const source = fs.readFileSync(path.join(__dirname,'../../index.html'),'utf8')
const art = xml.xml2js(source.match(/<svg [^>]*id="summer-sheet"[\s\S]*?<\/svg>/)[0],{ignoreComment:true}).elements[0]
const ids = {}
function register(e) {
  if(e.attributes?.id) ids[e.attributes.id]=e
  e.elements?.forEach(register)
}
register(art)
const serial = e => xml.js2xml({elements:[e]}).replaceAll(' href=', ' xlink:href=')
const pieces = name => ids[name].elements.map(serial)
const [standing,forearm,elbowShade,sleeve,shade,seam,,restArm,armShade,restSleeve] = pieces('candy-watch')
const [back,face,fringeShadow,ear,earLine,blush,hair,locks,brows] = pieces('head')
const [stick,fruit,dimple,glaze,rim,glints,hand] = pieces('apple')
const [collar,bell,catFace] = pieces('cat-head')
const fur=ids['cat-head'].elements[3].elements.map(serial)
const markings='<g stroke="none">'+fur.slice(0,4).join('')+'</g>'
const muzzle='<g stroke="none">'+fur.slice(4).join('')+'</g>'
const [_,belly,bodyPaint] = pieces('cat-seat')
const [,feet1,feet2,pad1,pad2,,pawL,pawR,printL,printR] = pieces('excited')
const shirt=pieces('shirt')
const [,iris] = pieces('eye')
const detail=ids.eye.elements[2].elements.map(serial)
const [mouth,tongue]=pieces('laugh')
const numbers= n => Math.round(n*10000)/10000
const {sin,cos,PI,atan2}=Math, tau=2*PI, rad=PI/180
const lim = x=>Math.max(0,Math.min(1,x))
function ease(a,b,t){
  let s=lim((t-a)/(b-a))
  return s*s*s*(s*(s*6-15)+10)
}
const pulse=(t,a,b,c,d)=>ease(a,b,t)*(1-ease(c,d,t))
const beat=(t,a,b,c) => pulse(t,a,b,b,c)
const arc=(x,y,degrees)=>[cos(degrees*rad)*x-sin(degrees*rad)*y,sin(degrees*rad)*x+cos(degrees*rad)*y]
const translate=(x,y)=>`translate(${numbers(x)} ${numbers(y)})`
const rotate=(a,x=0,y=0)=>`rotate(${numbers(a)} ${numbers(x)} ${numbers(y)})`
const scale=(x,y=x)=>`scale(${numbers(x)} ${numbers(y)})`
const group=(tr,body,attrs='')=>`<g transform="${tr}" ${attrs}>${body}</g>`
const fade=(a,s)=>a<.0001?'':`<g opacity="${numbers(lim(a))}">${s}</g>`
const ink=(fill,d,stroke='none',size=1.9)=>`<path d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${size}"/>`
const ellipse=(x,y,rx,ry,fill)=>`<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" fill="${fill}" stroke="none"/>`
const glint=(x,y,size,color,alpha=1,r=0)=>fade(alpha,group(translate(x,y)+rotate(r)+scale(size),ink(color,ids.spark.attributes.d)))
// Move only the specified Bezier control points. Closed shapes keep their original topology.
function redraw(markup,change){
  return markup.replace(/ d="([^"]+)"/g,(_,d)=>' d="'+d.replace(/(-?\d*\.?\d+)[ ,]*(?=-?\d)(-?\d*\.?\d+)/g,(_,x,y)=>' '+change(+x,+y).map(numbers).join(' ')+' ')+'"')
}
const defs = ['hair','silk','locks','skin','flush','amber','cloth','khaki','leather','milk','plain','gold','syrup','neck','button','sleeve','sandals','standing','grip','bell','pads','cat-grin'].map(k=>serial(ids[k])).join('')+
`<radialGradient id="sun"><stop stop-color="#ffd779" stop-opacity=".54"/><stop offset=".55" stop-color="#ffdf87" stop-opacity=".18"/><stop offset="1" stop-color="#ffe5ad" stop-opacity="0"/></radialGradient>
<radialGradient id="ring"><stop offset=".70" stop-color="#ffd783" stop-opacity="0"/><stop offset=".90" stop-color="#ffbe4c" stop-opacity=".36"/><stop offset="1" stop-color="#ffde8e" stop-opacity="0"/></radialGradient>
<radialGradient id="floor"><stop stop-color="#947c65" stop-opacity=".23"/><stop offset=".65" stop-color="#af9c8c" stop-opacity=".135"/><stop offset="1" stop-color="#b49c87" stop-opacity="0"/></radialGradient>
<radialGradient id="candyLight"><stop stop-color="#ffedae" stop-opacity=".94"/><stop offset="1" stop-color="#ffe9a5" stop-opacity="0"/></radialGradient>
<radialGradient id="blond"><stop stop-color="#fff0c6"/><stop offset="1" stop-color="#ffe9ab" stop-opacity="0"/></radialGradient>
<linearGradient id="lash" x2="0" y2="1"><stop stop-color="#482b21"/><stop offset="1" stop-color="#794233"/></linearGradient>
<linearGradient id="lip" x2=".1" y2="1"><stop stop-color="#da6c67"/><stop offset="1" stop-color="#ffab9e"/></linearGradient>`
function fireworks(t,lift) {
  const phase=t*tau/6
  let draw=''
  const sparks=[[261,212,1.15,1.38],[223,177,.77,2.48],[300,187,.54,.54],[244,243,.39,3.52]]
  sparks.forEach(([x,y,s,h],i)=>{
    const rising=beat(t,h-.52,h,h+.87), follow=beat(t,3.53+i*.4,3.93+i*.4,4.78+i*.33)
    const flash=rising+.72*follow
    const twinkle=sin(phase*2+i*2.1)
    const size=s*(.86+.14*twinkle+.32*flash)
    y-=lift*[20,3,10,11][i] + 1.6*sin(phase+i)
    x+=1.5*sin(phase*2+i)-lift*[5,0,0,15][i]
    const radius=21*size+16*flash
    draw+=fade(.32+.53*flash,ellipse(x,y,radius,radius,'url(#sun)'))
    draw+=glint(x,y,size,'#f6bf3c',.76+.16*twinkle+.29*flash,twinkle*5)
    draw+=glint(x,y,size*(.52+.12*flash),'#fff4af',.81)
    if(i<2) {
      const u=lim((t-h+.26)/1.62), r=(12+39*(1-(1-u)**2))*(i?.7:1)
      const alpha= Math.pow(Math.max(0,sin(PI*u)),1.5)
      draw+=fade(.41*alpha,ellipse(x,y,r,r,'url(#ring)'))
      for(let k=0;k<10;k++){
        let a=k*tau/10+.31, d=r*(.9+.105*sin(k*6.8))
        draw+=fade(.57*alpha,group(translate(x+cos(a)*d,y+sin(a)*d)+rotate(a/rad),ellipse(0,0,1.3+u,1,'#f4bb51')))
      }
    }
  })
  ;[[200,182,2.6],[236,199,1.9],[288,226,2.5],[269,176,1.8]].forEach(([x,y,r],i)=>{
    const p=phase*2+2.3*i, q=.71+.29*sin(p)
    x+=sin(p)*1.6-(i==2?7:0)*lift
    y-=2*cos(p)+[4,7,19,5][i]*lift
    draw+=fade(q,ellipse(x,y,5*r,5*r,'url(#sun)')+ellipse(x,y,r*q,r*q,'#ffc549'))
  })
  return draw
}
function eye(id,close,focus,shine) {
  const open=1-close, dx=1.6+focus*1.7, dy=-1.6-focus*1.15
  const top= -21+close*29, lid=1+close*5
  const outline=`M-21 ${lid} C-16 ${top} 12 ${top-1} 20 ${lid-3} C17 ${19-10*close} -15 ${25-13*close} -21 ${lid} Z`
  const mask=`<clipPath id="${id}"><path d="${outline}"/></clipPath>`
  const shineLayer = group(translate(dx,dy),iris+'<g stroke="none">'+detail[0]+detail[1]+detail.slice(3).join('')+'</g>'+
    fade(.44,ink('#ffd583','M-9 3Q-6 8 -3 8L-7 5 M10 3Q8 8 4 10L9 8'))+
    glint(7,7,.21,'#ffefa9',shine*.97))
  const lash=`M-24 ${lid} C-19 ${top-5+close*3} 15 ${top-6+close*2} 21 ${lid-2}
    C14 ${top+3} -13 ${top+4} -21 ${lid+1} Q-23 ${lid+3} -24 ${lid}Z`
  const line=ink('url(#lash)',lash)+fade(open,ink('#6b4730',`M-22 ${lid-2} q-1 -1 -3 -3 q1 4 4 5`))
  return mask+fade(lim(open*3),`<g clip-path="url(#${id})">${ink('#fffdfb',outline)}${shineLayer}</g>`)+line
}

function summerHead(t,air,focus,breath,tilt) {
  const blink=pulse(t,3.79,3.915,3.955,4.14)
  const rise=beat(t,.19,1.5,4.88), surprise=beat(t,.45,1.33,2.95)
  const twist=(x,y)=>{
    let w=0,k=0
    // Delayed response of the cowlick, bangs, side locks, and nape.
    if(x>65 && y<-170){w=lim((x-68)/30); k=-1.46}
    else if(x<-85){w=lim((-x-84)/36)*ease(-155,-87,y); k=.8}
    else if(x>63){w=lim((x-65)/48)*ease(-157,-102,y); k=-.68}
    else if(x<-28 && y>-90){w=ease(-90,-48,y);k=.46}
    else if(x>=-12&&x<22&&y>-142){w=ease(-142,-103,y)*.78;k=.7}
    return [x+w*air*3.9,y+w*k*air*3.2]
  }
  const loose=ink('#a67a52','M-83 -171 Q-111 -153 -115 -117 Q-108 -152 -83 -171 M71 -180 Q86 -174 93 -161 Q83 -175 71 -180 M59 -169Q79 -153 86 -130Q82 -150 59 -169 M-69 -153Q-79 -131 -79 -100Q-82 -127 -69 -153 M-56 -53 Q-61 -65 -61 -80Q-63 -65 -56 -53 M17 -169 Q9 -134 -23 -111Q4 -135 17 -169')
  const sun=fade(.42,ellipse(-38,-162,47,23,'url(#blond)'))+fade(.48,ellipse(52,-152,33,22,'url(#blond)'))
  const fine=fade(.75,ink('#fff2cb','M-83 -148 Q-75 -164 -61 -171 Q-77 -160 -83 -148 M-51 -154 Q-39 -171 -24 -174 Q-38 -169 -51 -154 M-89 -116 Q-93 -99 -79 -83 Q-91 -102 -89 -116 M31 -189 Q54 -186 69 -170 Q57 -184 31 -189 M52 -161 Q63 -153 70 -141 Q59 -151 52 -161 M-19 -137 Q-15 -145 -10 -146 Q-14 -139 -19 -137 M-37 -126 Q-35 -132 -29 -134 Q-32 -129 -37 -126 M85 -152 Q95 -139 96 -123 Q97 -140 85 -152'))+
    fade(.68,ink('#996c47','M-17 -189 Q-38 -189 -57 -168 Q-35 -188 -17 -189 M-96 -140 Q-110 -116 -100 -87 Q-108 -115 -96 -140 M-27 -108 Q-10 -121 1 -141 Q-9 -118 -27 -108 M77 -120 Q85 -101 83 -86 Q88 -107 77 -120 M29 -173 Q48 -166 62 -149 Q47 -169 29 -173'))
  const smile=(x,y)=>[x+(x-26)*(.06*rise-.02*blink),y-Math.abs(x-26)*.105*rise+ease(-27,-17,y)*1.5*surprise]
  const expr=group(translate(0,-1.65*tilt),redraw(brows,(x,y)=>[x,y-2*surprise+.65*blink])+
    group(translate(-10,-68),eye('nearEye',blink,focus,rise))+
    group(translate(61,-69)+scale(.87,.96),eye('farEye',blink,focus,rise))+
    redraw(mouth+tongue,smile)+fade(.39*rise,ellipse(-23,-43,28,17,'url(#flush)')+ellipse(71,-44,17,14,'url(#flush)')))
  return redraw(back,(x,y)=>[x+air*ease(-45,-11,y)*2.1,y-air*ease(-45,-7,y)])+
    face+redraw(fringeShadow,twist)+ear+earLine+group(translate(0,-1.65*tilt),blush)+
    redraw(hair+locks,twist)+sun+redraw(loose+fine,twist)+expr
}
function candyArm(t,lift,dx,dy,breath) {
  // A rotating shoulder brings the elbow with it. The wrist is evaluated in
  // forearm space, and the fingers are part of the same rigid object as the stick.
  const sway=-beat(t,1.26,1.78,2.19)+beat(t,1.78,2.21,2.76)*.92-.22*beat(t,2.24,2.82,3.39)
  const delay=-beat(t,1.41,1.91,2.35)+.87*beat(t,1.91,2.37,2.93)-.18*beat(t,2.42,3,3.59)
  const upper=-8.6*lift+.73*breath+1.25*sway
  const elbow=-4.7*lift+2.05*sway-.7*breath
  const turn=5-2.5*lift+7.35*delay+.36*breath
  const [cx,cy]=arc(60,-7,upper)
  const ex=172+dx+cx, ey=431+dy+cy
  const [hx,hy]=arc(304-78*sin(5*rad)-232,277+78*cos(5*rad)-424,upper+elbow)
  const wx=ex+hx,wy=ey+hy, ax=wx+78*sin(turn*rad),ay=wy-78*cos(turn*rad)
  const upperTr=translate(dx,dy)+rotate(upper,172,431)
  const lowerTr=translate(ex,ey)+rotate(upper+elbow)+translate(-232,-424)
  const arm=group(lowerTr,forearm+elbowShade)+
    group(upperTr,sleeve+shade+seam)
  const gloss=beat(t,.71,1.49,2.08)+beat(t,2.07,2.42,3.05)+.56*beat(t,4.15,4.78,5.43)
  const lx=(turn-5)*-.35,ly=-lift*1.1
  const reflections=group(translate(lx,ly)+rotate(-turn*.44),fade(.48+.45*gloss,ellipse(-14,-9,14,16,'url(#candyLight)'))+
    glints+glint(-18,-12,.44*gloss,'white',gloss,19))+
    fade(.34+.38*gloss,ink('#ffbb82','M-23 9Q-19 22 2 25Q-17 26 -23 9 M24 -16 Q30 -7 26 3 Q27 -6 24 -16'))+
    fade(.35,ellipse(-8,17,1,1,'#fff7d4')+ellipse(16,10,1.1,1.1,'#ffd6a3')+ellipse(18,7,.62,.62,'#ffe7bc'))
  const apple=group(translate(wx,wy)+rotate(turn)+translate(0,-78),stick+fruit+dimple+glaze+rim+reflections+hand)
  return {arm,apple,ax,ay}
}
function actor(t) {
  const p=tau*t/6
  const breath=.5-.5*cos(2*p), tilt=pulse(t,.08,1.82,3.32,5.92)
  const lift=pulse(t,.46,1.91,3.36,5.66)-.055*beat(t,.04,.43,.84)
  const air=.59*sin(2*p)+.22*sin(5*p)+.72*beat(t,1.83,2.93,4.18)
  const hem=.58*sin(2*p-.46)+.18*sin(5*p-.7)+.8*beat(t,2.08,3.13,4.66)
  const dx=1.52*tilt+.76*sin(2*p),dy=-2.78*breath-1.1*lift
  const {arm,apple,ax,ay}=candyArm(t,lift,dx,dy,breath)
  const fabric=(x,y)=>{
    const h=ease(63,166,y)
    const side=ease(4,55,Math.abs(x))
    return [x+h*((3.65+side*1.65)*hem-.47*dx), y-h*(.62+side)*hem*(x<0?1.32:-1.02)-dy*h*.81]
  }
  const folds=fade(.68,ink('#fffefa','M-57 117 Q-58 132 -63 142 Q-56 134 -57 117 M-26 97 Q-20 86 -20 78 Q-18 87 -26 97 M38 46 C42 52 43 55 43 60 C42 55 39 54 38 46 M57 122 Q61 136 61 143 Q58 135 57 122 M-13 63 Q-12 85 -17 107 Q-12 93 -13 63'))+
    fade(.54,ink('#9ab9cf','M-29 126 Q-24 113 -23 97 Q-21 112 -29 126 M-36 149 Q-43 139 -46 129 Q-44 143 -36 149 M44 108 Q49 126 57 129 Q48 122 44 108'))
  const clothes=shirt.map((v,i)=>{
    if(i<4)return v
    if(i>=11){
      const {x,y}=ids.shirt.elements[i].attributes
      const [nx,ny]=fabric(+x,+y)
      return group(translate(nx-x,ny-y),v)
    }
    return redraw(v,fabric)
  }).join('')+redraw(folds,fabric)
  const shirtTr=translate(130+dx,399+dy)+rotate(3+.31*breath)
  const swing=sin(2*p-.64)*2.26+1.42*lift+.51*sin(p*3)
  const free=group(translate(dx,dy)+rotate(swing,81,435),group(rotate(1.4*sin(2*p-1.1),65,483),restArm+armShade)+restSleeve)
  const headTr=translate(135+dx+.6*tilt,400+dy-1.23*tilt)+rotate(-10-3.88*tilt-.25*sin(2*p))
  const focus=pulse(t,.07,.84,3.95,5.89)
  return {ax,ay,lift,body:standing+arm+group(shirtTr,clothes)+free+
    group(headTr,summerHead(t,air,focus,breath,tilt))+apple}
}

function catEye(side,t,look,tilt) {
  const sparkle=.5+.5*sin(tau*t/6*3+side*.43)
  const blinkLight=beat(t,1.23,1.85,2.65)+.8*beat(t,2.47,3.02,3.69)
  const dx=look-.7,dy=-tilt*1.55
  const size=.39+sparkle*.07+.1*blinkLight
  const outline='M-12 4 C-12 -14 8 -17 12 3 Q1 -.8 -12 4 Z'
  const clip=side<0?'catL':'catR'
  const irises=group(translate(dx,dy),ellipse(0,-4,8.75,9.42,'url(#lash)')+
    glint(-1,-5,size,'#fffdf3',1,side*4+sparkle*6)+ellipse(4.9,-2,1.82,1.82,'white')+
    fade(.72,ellipse(-5.1,.25,1.1,1.1,'#ffe9b1')))
  return group(translate(side<0?-22:21,-4)+scale(1,1.21),ink('#fffefb',outline,'#654332',1.95)+
    `<clipPath id="${clip}"><path d="${outline}"/></clipPath><g clip-path="url(#${clip})">${irises}</g>`)
}
function lick(t){
  const fold=pulse(t,2.95,3.28,3.76,4.08)
  const stretch=beat(t,3.18,3.51,3.9)
  const slide=beat(t,3.28,3.62,4)
  const x=7.7*stretch+3.4*slide, y=25-4.2*fold-5.6*stretch-1.4*slide
  const open=ink('#823f37','M-7 13Q-3 17 0 12Q3 17 7 13C7 30-6 30-7 13Z','#57352a',1.64)
  const wet=ink('url(#lip)',`M-4 15 C-3 21 ${x-1} ${y+3.8*stretch} ${x+3} ${y}
    C${x+7} ${y-4} ${x+1} ${y-9.3} ${x-2} ${y-5.2}
    Q${x*.47} ${15.4-stretch} -4 15Z`,'#834537',1.24)
  return open+fade(1-fold,ink('#f59a91','M-5.9 15C-5.4 28 5.3 28 5.8 15Z'))+
    '<use xlink:href="#cat-grin"/>'+fade(fold,wet+ellipse(x+1.8,y-4.25,1.55,.98,'#ffc2b5'))
}
function beggingPaw(t,side,attention) {
  // Two alternating strokes. The pads move rigidly with the tips, with a
  // short rotation at the shoulder and a small reach through the elbow.
  const left=side<0, dt=left?0:.315, phase=t-dt
  const up=beat(phase,1.02,1.43,1.81)+.96*beat(phase,1.79,2.16,2.61)
  const low=beat(phase,.68,1.05,1.39)+beat(phase,1.38,1.805,2.155)+.69*beat(phase,2.13,2.62,3.06)
  const rest=pulse(t,.05,.79,2.65,3.78)
  const h=4*attention+11.2*up-5.35*low-2*rest
  const theta=side*(-13*up+12*low+5*rest+3.12*sin(t*tau/3))
  const ax=left?-30:29,ay=-27
  const tip=left ? pawL+printL+fade(.42,ink('#ded3ca','M-36 -21 C-43 -24 -49 -31 -52 -36 Q-42 -24 -31 -27Z'))
    : pawR+printR+fade(.52,ink('#ded3ca','M36 -20 Q45 -24 51 -38 Q41 -25 30 -27Z'))
  return group(translate(side*(rest*2-1.4*up),-h)+rotate(theta,ax,ay),tip)
}
function cat(t,ax,ay,lift) {
  const p=tau*t/6, breath=.5-.5*cos(3*p)
  const alert=pulse(t,.52,1.64,3.31,5.68), lean=pulse(t,.65,1.9,3.05,5.32)
  const wiggle=beat(t,1.16,1.64,2.06)+.81*beat(t,1.98,2.35,2.76)
  const hx=-4-2.38*lean+(ax-304)*.086,hy=-87-5.88*alert-1.25*breath-1.79*wiggle
  const angle=atan2(ax-300-hx,649+hy-ay)/rad
  const roll=5+angle*.48+2.68*lean+.65*sin(p*2)
  const look=angle*.26-.52*lean
  const catTr=translate(hx,hy)+rotate(roll)
  const headTurn=translate((ax-304)*.078,-4.25*alert-.72*wiggle)
  const steady=group(headTurn,muzzle+catEye(-1,t,look,alert)+catEye(1,t,look,alert)+lick(t))
  const liftEar=beat(t,.41,.71,1.02)+.6*beat(t,3.24,3.46,3.76)
  const moveEar=(x,y)=>[x+ease(30,46,x)*ease(-30,-50,y)*liftEar*2.8,y+ease(30,46,x)*ease(-30,-50,y)*liftEar*2.3]
  const headArt=redraw(catFace,moveEar)+redraw(markings,(x,y)=>{
    const [u,v]=moveEar(x,y)
    const f=ease(-38,-17,y)*ease(-5,-13,y)*ease(30,21,Math.abs(x))
    return [u+(ax-304)*.038*f,v-f*(2.4+alert*4.4)]
  })
  const movingHead=group(catTr,headArt+steady)
  const neck=group(catTr,collar+group(rotate(-roll*.86+4.7*sin(p*3-.4)+5*wiggle,-5,37),bell))
  const top=redraw(belly+bodyPaint.replace('M29-40C26-24 33-13 44-6','M32-37C32-23 38-16 44-6'),(x,y)=>{
    const f=ease(4,-40,y)
    return [x+f*(hx+4),y+f*(hy+87-15)]
  })
  const wag=sin(4*p-.4)+.27*sin(p*8-.7)+.48*alert*sin(6*p)
  const tail=group(translate(43,26)+rotate(-18-19*wag)+translate(-43,-26),
    ink('url(#milk)','M36 16 C49 18 56 14 61 9 C66 3 74 5 76 11 C81 26 59 38 39 37Z','#674738',2.16)+
    ink('#eee5d8','M48 34Q70 30 75 14 Q74 31 48 34')+
    ink('#eeb171','M59 13Q65 5 70 7 Q75 8 75 14 Q69 11 65 18Z'))
  return group(translate(300,649),tail+top+feet1+feet2+pad1+pad2+neck+movingHead+
    beggingPaw(t,-1,alert)+beggingPaw(t,1,alert))
}
function scene(t,width=1440) {
  const {body,ax,ay,lift}=actor(t)
  const floor=ellipse(120,702,103,12,'url(#floor)')+ellipse(301,699,81,11,'url(#floor)')+
    ellipse(82,706,33,4.2,'url(#floor)')+ellipse(161,700,35,4.4,'url(#floor)')+ellipse(301,702,51,4.2,'url(#floor)')
  return `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="${width}" height="${width*1.25}" viewBox="-59 132 488 610" fill="none" stroke="#60412f" stroke-width="2.1" stroke-linejoin="round" stroke-linecap="round">
    <defs>${defs}</defs><rect x="-59" y="132" width="488" height="610" fill="#fff" stroke="none"/>
    ${floor}${fireworks(t,lift)}${body}${cat(t,ax,ay,lift)}</svg>`
}
module.exports={scene,actor}

