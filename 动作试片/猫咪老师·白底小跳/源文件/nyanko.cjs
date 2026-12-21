'use strict';
// 猫咪老师 · 午后小跳
const {createCanvas, Path2D,ImageData}=require('@napi-rs/canvas');
const W=1920,H=1080,scale=2.365,OX=922,OY=844,duration=5,fps=60;
const {PI,sin,cos,exp,sqrt,abs,max,min,hypot,round}=Math,tau=2*PI;
const clamp=(v,a=0,b=1)=>max(a,min(b,v)),lerp=(a,b,t)=>a+(b-a)*t;
const smooth=(a,b,x)=>{let u=clamp((x-a)/(b-a));return u*u*(3-2*u)};
const ease=(a,b,x)=>{let u=clamp((x-a)/(b-a));return u*u*u*(10+u*(6*u-15))};
const path=p=>typeof p==='string'?new Path2D(p):p;
function paint(c,p,fill,stroke=null,w=2.25){
 p=path(p);if(fill){c.fillStyle=fill;c.fill(p)}
 if(stroke){c.strokeStyle=stroke;c.lineWidth=w;c.stroke(p)}
}
function line(c,p,col,w=1){paint(c,p,null,col,w)}
function grad(c,pos,stops){
 const g=pos.length===4?c.createLinearGradient(...pos):c.createRadialGradient(...pos);
 for(let [t,col]of stops)g.addColorStop(t,col);return g
}
function oval(c,x,y,w,h,col,angle=0,stroke=null,r=1.85){
 c.beginPath();c.ellipse(x,y,w,h,angle,0,tau);c.fillStyle=col;c.fill();
 if(stroke){c.strokeStyle=stroke;c.lineWidth=r;c.stroke()}
}
function spot(c,x,y,w,h,col,fade=.35,angle=0){
 c.save();c.translate(x,y);c.rotate(angle);c.scale(w,h);
 const g=grad(c,[0,0,0,0,0,1],[[0,col],[.48,col.slice(0,7)+Math.max(0,Math.min(255,Math.round(parseInt(col.slice(7),16)*fade))).toString(16).padStart(2,'0')],[1,col.slice(0,7)+'00']]);
 c.fillStyle=g;c.fillRect(-1,-1,2,2);c.restore()
}
function seedRandom(seed){return ()=>{seed=(Math.imul(1664525,seed)+1013904223)>>>0;return seed/4294967296}}
const paper='#fffaf1',ink='#593428',dark='#4a2a21';

// White paper, with no background artwork.
function background(c){c.fillStyle='#fff';c.fillRect(0,0,W,H)}

// Head lines traced in the coordinate system of the supplied third panel.
// The eyelids meet over fixed round irises; only the eyelids change shape.
function eye(c,s,x,y,angle,w,h,mirror){
 c.save(); c.translate(x,y);c.rotate(angle);c.scale(w/20,h/12);
 const k=s.shut,upper=-10.2+12.5*k,lower=7.6-5.3*k,edge=6.45-1.31*k;
 const a=new Path2D();
 a.moveTo(-20,edge);a.bezierCurveTo(-13,upper*1.48-3,12,upper*1.46-3,20,edge+.31);
 const cut=new Path2D(a);
 cut.bezierCurveTo(12.8,lower-1.26,-11,lower-1.76,-20,edge);
 cut.closePath();
 if(k<.94){
   c.save();c.clip(cut);c.globalAlpha=1-smooth(.79,.94,k);
   c.fillStyle=grad(c,[0,upper,0,8],[[0,'#ece1d9'],[.53,'#fffdf9'],[1,'#fffcf3']]);c.fillRect(-25,-17,50,30);
   const px=-2.4+mirror*.9+s.pupil,py=-3.27+s.sight;
   oval(c,px,py,8.35,12.4,grad(c,[px,py-9,px,py+11],[[0,'#321f1c'],[.52,'#442922'],[1,'#986040']]),.1,'#3f231b',1.52);
   oval(c,px+.14,py-1.36,4.86,8.23,'#33201d',.16);
   oval(c,px+1.85,py+6.45,4.36,2.11,'#f6bb6d4b',.074);
   oval(c,px-2.86,py-2.74,2.18,2.38,'#fffefa');
   oval(c,px+3.02,py+3.18,1,1.12,'#fff0ce');
   c.restore()
 }
 if(k<.92){
   c.save();c.globalAlpha=1-smooth(.72,.92,k);
   const base=new Path2D();base.moveTo(-18.82,edge+.5);base.bezierCurveTo(-11.26,lower-1.77,11.61,lower-1.37,18.07,edge+.8);
   base.bezierCurveTo(8.79,lower-3.65,-11.23,lower-3.8,-18.82,edge+.5);
   paint(c,base,'#57352b');c.restore()
 }
 a.bezierCurveTo(15.5,upper*1.46+.35,-13.17,upper*1.48+1.64,-20,edge);
 paint(c,a,'#462822','#41251d',.85);
 c.restore();
}
function head(c,s){
 c.save();c.translate(s.headX,s.headY);c.rotate(s.nod);c.translate(-429,-697);
 const f=s.ears,a=3.6*f,b=4.15*f;
 // Fold and release the ear tips without moving the eyes or patches.
 const h=new Path2D();
 h.moveTo(374.1,642.74);
 h.bezierCurveTo(379,623-a,394-a,602+2*f,400.36-a,599.07+b);
 h.bezierCurveTo(405.1-a,595.47+b,420.4,612.6,428.45,625.3);
 h.bezierCurveTo(445.9,625.3,468.2,629.55,486.5,643.3);
 h.bezierCurveTo(497.24,640.38,520+a,637+b,531.65+a,640.26+b);
 h.bezierCurveTo(539+a,643.6+b,529.7,676.4,517.19,695.78);
 h.bezierCurveTo(521.87,742.33,497.68,772.85,454.27,774);
 h.bezierCurveTo(417.4,776.6,376,768.33,354.17,741.43);
 h.bezierCurveTo(327,707.3,345.74,663.14,374.1,642.74);
 h.closePath();
 const cream=grad(c,[381,632,488,766],[[0,'#fffef6'],[.46,'#fffcf5'],[.78,'#fff9ef'],[1,'#f5e8dc']]);
 paint(c,h,cream);
 c.save();c.clip(h);
 const lowerShade=grad(c,[356,729,508,753],[[0,'#f4e6dc'],[.65,'#e2d5d8'],[1,'#cbbac4']]);
 paint(c,'M329 686 C348 740 389 758 438 761 Q514 765 509 687 C522 678 530 649 535 643 L550 758 L428 812 L317 764Z',lowerShade);
 paint(c,'M511 688 Q513 738 487 755 Q513 739 519 701Z','#baabba6c');
 // Soft edge shadows within the white ears.
 let ear=new Path2D();ear.moveTo(378,640);ear.quadraticCurveTo(383,622,397-a,605+b);ear.lineTo(392.2-a*.34,631.75);
 ear.quadraticCurveTo(384.6,635,378,640);paint(c,ear,grad(c,[378,637,395,607],[[0,'#efae99'],[1,'#f9d7c2']]));
 ear=new Path2D();ear.moveTo(497.4,665.7);ear.bezierCurveTo(501.4,659.83,514.2+a,648.1+b,528.95+a,645.82+b);
 ear.quadraticCurveTo(527.84+a,662.81+b,511.12,683.18);ear.lineTo(505.28,672.55);
 ear.lineTo(500.95,670.77);ear.lineTo(505.8,669.98);ear.lineTo(497.4,665.7);
 paint(c,ear,grad(c,[501,659,523,675],[[0,'#da927a'],[.51,'#f5c5b5'],[1,'#ffe5d9']]));
 line(c,ear,'#ca907843',.82);
 line(c,'M497.75 666 Q506 657 517 651.84 M499.2 668.2 L506.14 669.73 M502.28 672.8 L505.03 673.53','#8b5444b0',.96);
 const blaze=new Path2D('M429.7 616 C405.4 623.2 394.05 657.53 418.2 669.27 C448.5 681.93 468.93 670.8 486.78 641.23 L453 608Z');
 paint(c,blaze,grad(c,[416,630,430,672],[[0,'#f8bd72'],[.64,'#efa05b'],[1,'#e49552']]));
 c.save();c.clip(blaze);
 paint(c,'M456 616 C445.4 625.77 432.38 650.04 424.5 671.62 L438 700 L495 669 L496 614Z',grad(c,[432,631,460,675],[[0,'#ada097'],[.54,'#97908e'],[1,'#827f82']]));
 paint(c,'M398 648 Q431 615 485 651 L500 608 L398 606Z','#fff1c125');c.restore();
 spot(c,458,667,37,16,'#e7c3ab52',.52,.34);
 spot(c,408,651,33,24,'#ffdf9583',.53,-.18);
 line(c,'M416 637 Q424 630 435 629.6 M439 629.7 L442 629.9','#fff6c580',1.45);
 spot(c,389,711,23,12,'#f6a78c69',.44,.17);spot(c,474,727,21,13,'#ee94866b',.48,.19);
 spot(c,365,651,71,85,'#fff5b965');spot(c,434,730,49,30,'#fffef080');
 c.restore();
 paint(c,h,null,ink,2.64);
 paint(c,'M370.3 645 Q378 638 387 636 Q377 641 372 645.15M415 627 Q425 623.3 441 626.78 Q430 625.7 415 627 M478 637.98 Q484.3 640 488.9 645.8Z','#694132');
 const marks=grad(c,[361,682,476,736],[[0,'#bd5747'],[.48,'#d15c48'],[1,'#c24b40']]);
 for(let [x,y,w,h,r] of [[367.6,666.65,1.54,4.7,-.24],[360.7,673.5,1.76,3.91,-.59],[356.32,679.23,1.62,3.03,-.86],[360.61,697.71,2.22,8.42,-1.12],[359.26,708.14,1.95,6.4,-1.55],[486.8,702.21,2.24,6,.93],[487.69,709.8,1.88,5.06,1.29],[485.62,717.21,1.83,4.12,1.69],[473.48,725.39,2.36,9.81,-1.24],[468.71,735,1.93,7.39,-.89]]){
   c.save();c.translate(x,y);c.rotate(r);
   const q=new Path2D();q.moveTo(-.28*w,-h);q.bezierCurveTo(-1.27*w,-.54*h,-1.53*w,h,0,h);
   q.bezierCurveTo(1.48*w,h,w,-.22*h,-.28*w,-h);paint(c,q,marks);c.restore()
 }
 eye(c,s,380.91,685,.32,16.53,12,-1);eye(c,s,453.7,706.55,.292,21.59,12.51,1);
 // Small upturned muzzle and a pink triangular nose.
 c.save();c.translate(404.3,712.56);c.rotate(.307);
 paint(c,'M-4.97 -2.88 Q.19 -5 4.93 -2.85 L.3 1.9Z','#e7a595');
 line(c,'M-4.84 -2.44 Q-.35 4.33 4.89 -2.34','#693b30',1.49);
 line(c,'M.17 1.07 L-.02 3.56','#684038',1.21);
 const grin=s.grin;
 if(grin>.014){c.save();c.globalAlpha=smooth(.014,.37,grin);
   const p=new Path2D();p.moveTo(-7.7,6.78);p.bezierCurveTo(-5.58,7.34+12*grin,5.63,7.58+12*grin,8.2,6.48);
   p.quadraticCurveTo(4.6,7,0,3.52);p.quadraticCurveTo(-2.76,7.62,-7.7,6.78);
   paint(c,p,'#b65b4d',dark,1.4);c.save();c.clip(p);oval(c,.78,7+9.85*grin,6,5.22,'#f49487');c.restore();c.restore()
 }
 line(c,'M-15 .86 C-14.51 9.78 -5.02 8.52 0 3.45 C4.77 9.2 14.48 9.3 15.04 .68','#4d2c24',2.31);
 c.restore();c.restore();
}

function shadows(c,s,feet){
  const a=clamp((s.rise+3)/67);
  c.save();c.globalAlpha=1-.545*a;
  spot(c,16,-4,173-15*a,31-6*a,'#876f6b44',.56,-.028);
  spot(c,21,0,121-13*a,14,'#8b777928',.58,-.026);
  c.restore();
  for(const p of feet){
    c.save();c.globalAlpha=(1-smooth(0,26,p.lift))*.79;
    spot(c,p.x-4,p.ground,28,6,'#67504d6a',.56);
    c.restore()
  }
}
function drawTail(c,s){
  c.save(); c.translate(s.x+115*s.sx,s.y+17+98*s.tilt); c.rotate(s.tailWave);
  const flick=3*sin(s.phase*3)-3*s.push+2*s.rebound;
  const q=new Path2D();
  q.moveTo(-9,12);q.bezierCurveTo(24,19,54,-4,53+flick,-28);
  q.bezierCurveTo(54+flick,-45,38+flick,-51,30+flick,-39);
  q.bezierCurveTo(23+flick,-31,33,-17,12,-16);q.lineTo(-12,-18);q.closePath();
  paint(c,q,grad(c,[24,-44,40,8],[[0,'#fffef8'],[.44,'#fffaf2'],[.8,'#f3e8de'],[1,'#d5c6ca']]));
  c.save();c.clip(q);
  paint(c,'M17 -22 Q32 -10 28 8 L9 12 L2 -8Z','#eb9e51');
  paint(c,'M-10 8 Q34 10 54 -27 L63 16 L-12 27Z','#b9a7b655');
  c.restore();paint(c,q,null,ink,2.59);c.restore()
}
// The silhouette is a continuous bean-shaped spine with a yielding abdomen.
function body(c,s){
  c.save();c.translate(s.x,s.y);c.rotate(s.tilt);c.scale(s.sx,s.sy);
  const low=85+s.belly, sway=-3.2*s.bellyEcho;
  const p=new Path2D();
  p.moveTo(-118,-6);
  p.bezierCurveTo(-120,-57,-77,-81,-18,-87);
  p.bezierCurveTo(56,-99,119,-79,134,-25);
  p.bezierCurveTo(153,31,113,low-3,63,low-1.1);
  p.bezierCurveTo(29+sway,low+2.2,-54+sway*.5,low+5.31,-89,low-12);
  p.bezierCurveTo(-111,low-24,-123,35,-118,-6);p.closePath();
  paint(c,p,grad(c,[0,-86,44,94],[[0,'#fffef6'],[.4,'#fffdf4'],[.71,'#faf5e9'],[.88,'#f6ece2'],[1,'#e0cfd2']]));
  c.save();c.clip(p);
  // Calico saddle follows the ribcage; the two shapes share the same edge.
  const saddle='M-6 -91 C14 -84 10 -53 42 -39 Q55 -32 71 -35 C83 4 120 1 151 -22 L140 -101Z';
  paint(c,saddle,grad(c,[11,-84,97,-29],[[0,'#f7b469'],[.6,'#ed9b4e'],[1,'#df8745']]));
  c.save();c.clip(path(saddle));
  paint(c,'M93 -101 Q67 -80 71 -35 C75 7 126 15 152 -14 L151 -84Z',grad(c,[78,-78,120,-19],[[0,'#b3a297'],[.5,'#998e8d'],[1,'#8d8082']]));
  paint(c,'M13 -62 Q76 -97 135 -35 L121 -110 L9 -109Z','#ffe5af40');c.restore();
  spot(c,35,-66,30,13,'#ffdb977d',.33,-.2);
  spot(c,114,0,39,50,'#917b803f',.49);
  spot(c,-19,11,45,54,'#f3c89023',.59);
  const z=new Path2D();z.moveTo(-114,17);z.bezierCurveTo(-81,72,33+sway,low-9,77,low-29);
  z.quadraticCurveTo(118,39,131,-35);z.lineTo(171,97);z.lineTo(-118,124);z.closePath();
  paint(c,z,grad(c,[53,34,62,93],[[0,'#b39dad28'],[.67,'#ab95af6d'],[1,'#8570806e']]));
  spot(c,56,-46,79,48,'#fff2bc49');spot(c,-46,-2,92,87,'#ab857834',.64);
  paint(c,'M-95 21 C-58 52 -25 47 4 13 Q-19 45 -35 48 L-32 45 Q-60 60 -97 41Z','#b08d7950');
  paint(c,'M9 -74 Q27 -85 47 -81 L42 -79 Q20 -79 9 -74 M52 -80 Q65 -80 71 -76 Q57 -78 50 -77Z','#fff1c881');
  paint(c,'M58 -76 Q93 -75 109 -59 Q76 -72 66 -70 Q68 -73 58 -76Z','#fff0c555');
  c.restore();
  paint(c,p,null,ink,2.73);
  line(c,'M-11 -85 Q37 -93 62 -85','#795337',1.12);
  c.restore()
}
// Short legs with bent elbows, rounded toes and an occluded upper root.
function limb(c,s,F){
 const {near,isFore,x,y,rot}=F,sign=isFore?-1:1,A=isFore?(near?-38:-96):(near?98:52);
 const bend=9*s.prep+7.86*s.compress-2.2*s.rebound;
 const ax=A+s.drift+(isFore?-4:1.4)*s.push,ay=s.y+(isFore?26:23)+s.tilt*(A-18);
 const kx=(ax+x)*.5+(isFore?6:12)+bend*(isFore?.51:1.14);
 const ky=lerp(ay,y,.43)-3*s.tuck;
 const rad=near?17.8:16.17;
 const toe=(u,v)=>[x+cos(rot)*u-sin(rot)*v,y+sin(rot)*u+cos(rot)*v];
 const L=toe(-rad-4,-12),R=toe(rad-1,-12);
 const topL=ax-(isFore?21:26),topR=ax+(isFore?22:29);
 const left=p=>{
   p.moveTo(topL,ay);
   const span=y-ay;
   const fold=clamp(bend/9);
   const midY=ay+span*(isFore?.494:.467);
   const midX=isFore?lerp(topL,L[0],.49)+fold*4.1:lerp(topL,L[0],.53)+7.27+fold*4.19;
   const dx=isFore?1.15:1.82,dy=span*.156;
   p.bezierCurveTo(topL-2,ay+span*.19,midX+dx,midY-dy,midX,midY);
   p.bezierCurveTo(midX-dx,midY+dy,...toe(-rad-2.95,-19),...L);
 };
 const edge=p=>{
   left(p);
   p.bezierCurveTo(...toe(-rad-5,-4.3),...toe(-rad+1,-.05),...toe(-4,-.05));
   p.bezierCurveTo(...toe(rad-6,-.05),...toe(rad-.9,-3.07),...R);
   const span=y-ay,fold=clamp(bend/9);
   const midY=ay+span*(isFore?.434:.425);
   const midX=isFore?lerp(topR,R[0],.5)+4+fold*6:lerp(topR,R[0],.5)+10.9+fold*5.1;
   const dx=isFore?2.71:3.53,dy=span*.21;
   p.bezierCurveTo(...toe(rad-.76,-21),midX-dx,midY+dy,midX,midY);
   p.bezierCurveTo(midX+dx,midY-dy,topR+1.4,ay+span*.138,topR,ay);
 };
 const p=new Path2D();edge(p);p.quadraticCurveTo(ax,ay-23,topL,ay);p.closePath();
 paint(c,p,grad(c,[ax,ay,x,y],near?[[0,'#fdf9ee'],[.38,'#fefaf0'],[.84,'#fffaf3'],[1,'#f1e4dd']]:[[0,'#c2acb0'],[.54,'#d9c8c7'],[1,'#fff4e4']]));
 c.save();c.clip(p);
 const shade=new Path2D();shade.moveTo(topR+8,ay-19);shade.lineTo(topR+27,y+12);shade.lineTo(x-27,y+6);
 shade.quadraticCurveTo(x+10,y-5,x+9,ky+7);shade.quadraticCurveTo(kx+19,ky-12,topR,ay-3);
 paint(c,shade,'#ab91a435');
 spot(c,kx+13,ky+10,17,24,'#a686821c');
 const sideLight=grad(c,[x-16,ky,x+10,ky],[[0,'#fff8e881'],[1,'#fffdf400']]);
 c.fillStyle=sideLight;c.fillRect(ax-45,ay-13,90,130);
 c.restore();
 const outline=new Path2D();edge(outline);
 paint(c,outline,null,grad(c,[ax,ay,x,y],near?[[0,'#69443000'],[.16,'#714a367b'],[.36,'#603b2c'],[1,'#593326']]:[[0,'#684538'],[1,'#523025']]),2.41);
 c.save();c.translate(x,y);c.rotate(rot);
 line(c,'M-12.6 -1.32 Q-14.2 -6.83 -11.4 -9.05 M-5.07 -.47 Q-6.2 -5.03 -3.55 -7.08','#795043',1.52);
 paint(c,'M-19 -12 Q-12 -18 -5 -15 Q-13 -16 -19 -12','#b48a7245');c.restore();
}
function collar(c,s){
 c.save();c.translate(s.headX-2,s.headY+53);c.rotate(.041+s.nod*.151);
 const belt='M-69 -11 C-74 39 27 53 72 3 L68 -15 Q-4 16 -67 -22Z';
 paint(c,belt,grad(c,[-42,-22,-25,37],[[0,'#a63525'],[.68,'#d64e3b'],[1,'#aa322c']]),'#5f3025',2.66);
 line(c,'M-43 22 Q-17 35 12 29','#f59669a6',1.6);
 c.translate(-17,29);c.rotate(.094+s.swing);
 oval(c,2.33,12,15.4,13.54,'#8e66753d');
 oval(c,0,9,14.38,13.86,grad(c,[-4,1,0,1,6,22],[[0,'#fff7bd'],[.44,'#f6d26e'],[.76,'#e6a533'],[1,'#ac5b20']]),0,'#643613',2.25);
 line(c,'M-13.66 9.7 Q-1 3.6 13.7 10.85','#996027',1.62);
 line(c,'M-12.53 10.56 Q-1 5.27 12.76 11.37','#fff2b3',.84);
 oval(c,-.7,15.46,2.98,2.89,'#563019');line(c,'M-.7 16 Q-1.66 20 -.2 22.38','#603414',2.14);
 oval(c,-4.01,1.67,4.24,2.6,'#fffce5',-.27);c.restore()
}

const off=1.7166666666666666, landing=2.6166666666666667;
const flightDuration=landing-off;
const height=48,launchH=13.1,contactH=14.4; // COM apex is ~62 pixels in drawing space
function herm(t,a,b,y0,y1,v0=0,v1=0){
 let u=clamp((t-a)/(b-a));return y0+(y1-y0)*u*u*(3-2*u)+(b-a)*u*(1-u)*((1-u)*v0-u*v1)
}
function bodyHeight(t){
 const v0=(4*height+contactH-launchH)/flightDuration,v1=v0-8*height/flightDuration;
 if(t<=1.385)return -20.55*ease(.224,1.385,t);
 if(t<off)return herm(t,1.385,off,-20.55,launchH,0,v0);
 if(t<landing){const u=(t-off)/flightDuration;return launchH+(contactH-launchH)*u+4*height*u*(1-u)}
 if(t<2.893)return herm(t,landing,2.893,contactH,-18.64,v1,0);
 if(t<3.245)return herm(t,2.893,3.245,-18.64,3.14);
 if(t<3.545)return herm(t,3.245,3.545,3.14,-1.21);
 return herm(t,3.545,3.94,-1.21,0)
}
function pose(t){
 const phase=t*tau/duration;
 const frac=(a,b)=>ease(a,b,t);
 const w=(a,b,c,d)=>frac(a,b)-frac(c,d);
 const b=(a,b,c)=>smooth(a,b,t)-smooth(b,c,t);
 const breath=sin(phase*2),prep=w(.2,1.382,1.386,1.794),push=b(1.383,1.702,2.19);
 const tuck=w(1.567,2.064,2.167,2.581),fly=w(1.457,1.939,2.403,2.835);
 const compress=b(2.63,2.903,3.239),rebound=b(2.929,3.258,3.58),hit=b(2.427,2.645,2.863);
 const drift=3.15*prep-3.93*push-1.93*fly-3.26*hit+1.7*compress-.7*rebound;
 const rise=bodyHeight(t),headLag=(bodyHeight(t+.063)-rise)*.55;
 const bellyEcho=t>2.69?6.2*exp(-3.65*(t-2.69))*sin(15.61*(t-2.69))*smooth(3.992,3.5,t):0;
 const y=-114-rise-1.62*breath;
 const x=18+drift;
 const sy=1-.112*prep+.022*push-.037*tuck+.037*hit-.113*compress+.019*rebound;
 const sx=1+.046*prep-.016*push+.015*tuck-.031*hit+.052*compress-.012*rebound;
 const belly=lerp(0,1,fly)*2+bellyEcho-.63*breath+2.3*push-2.04*compress;
 const tilt=.013*breath+.018*prep+.092*push+.009*fly-.095*hit-.015*compress;
 const nod=-.228-.036*sin(phase)-.058*prep+.117*push+.012*tuck-.041*hit-.066*compress+.027*rebound-.053*b(3.44,4.19,4.98);
 const headX=-72+drift-3.18*prep-1.43*tuck-3.11*hit-.48*bellyEcho;
 const headY=-161-rise-headLag+13.97*prep-2.86*push+1.4*tuck+6.51*hit+9.34*compress-.86*rebound-1.23*breath+.22*bellyEcho;
 const shut=max(w(.402,.495,.54,.682),w(2.618,2.743,2.865,3.043));
 const ears=b(1.24,1.531,1.8)-.61*b(1.68,1.98,2.25)+1.07*b(2.56,2.787,3.131)-.36*b(3.084,3.203,3.424)+.525*b(3.555,3.698,3.891);
 const grin=w(3.227,3.782,4.008,4.586)*.73;
 const pupil=-.84*prep+.29*fly+.52*sin(phase);
 const sight=1.26*prep-1.02*push+.72*hit+.31*breath;
 const tailWave=.118*sin(phase*2)-.16*prep+.22*push-.127*tuck-.16*hit+.287*compress-.113*rebound+.154*b(3.52,3.943,4.38);
 const swing=.045*sin(phase*2)-.078*prep+.24*push-.14*tuck-.198*hit+.235*compress-.151*rebound+.08*b(3.253,3.572,3.954);
 return {t,phase,prep,push,tuck,fly,compress,hit,rebound,drift,rise,bellyEcho,y,x,sx,sy,belly,tilt,headX,headY,nod,ears,shut,grin,pupil,sight,tailWave,swing}
}
// The four feet have independent contact times. Follow a flexed path
// during the flight, and pin each pad in both axes during stance.
function foot(s,isFore,near){
 const t=s.t,del=near?0:.027;
 const begin=(isFore?1.48333333333:off)+del;
 const touch=(isFore?landing:2.73666666667)+del;
 const u=clamp((t-begin)/(touch-begin));
 const x0=isFore?(near?-39:-112):(near?97:33);
 const y0=isFore?(near?0:-12):(near?-8:-15);
 const elapsed=t-begin,remain=touch-t;
 let lift=0,dx=0,rot=0;
 if(t>begin&&t<touch){
    const peak=isFore?2.075:2.193;
    const peakH=isFore?(near?80:76):(near?62:56);
    const down=touch-(isFore?.124:.134),height=isFore?19:17;
    const speed=isFore?-223:-189;
    if(t<peak)lift=herm(t,begin,peak,0,peakH,0,0);
    else if(t<down)lift=herm(t,peak,down,peakH,height,0,speed);
    else lift=herm(t,down,touch,height,0,speed,0);
    dx=isFore?(-11.3*smooth(0,.256,u)+4.96*smooth(.249,.528,u)-2.05*smooth(.53,.722,u)+8.39*smooth(.711,1,u)):
       (9.15*smooth(0,.294,u)-13.01*smooth(.301,.711,u)+3.86*smooth(.713,1,u));
    dx*=near?1:.69;
    rot=isFore?.51*sin(PI*u)**2:-.369*sin(PI*u)**2;
 }
 return {x:x0+dx,y:y0-lift,ground:y0,x0,lift,rot,isFore,near,begin,touch}
}


// Seeded wash inside the cel only. Its coordinates follow the cat rather
// than changing from frame to frame. Blank paper remains exactly white.
function wash(){
 const tw=1160,th=1040,random=seedRandom(14527);
 const surf=new Float32Array(tw*th);
 for(const [span,depth] of [[83,7.3],[38,5.9],[14,4.4],[5,3.55],[2,3.8],[1,3.3]]){
   let stride=Math.ceil(tw/span)+2;
   let src=Float32Array.from({length:stride*(Math.ceil(th/span)+2)},()=>depth*(random()-.5));
   for(let y=0,p=0;y<th;y++)for(let x=0;x<tw;x++,p++){
     const v=x/span,u=y/span,i=(u|0)*stride+(v|0),fx=v%1,fy=u%1;
     surf[p]+=lerp(lerp(src[i],src[i+1],fx),lerp(src[i+stride],src[i+stride+1],fx),fy);
   }
 }
 return (c,s)=>{
   const block=c.getImageData(454,48,940,838),a=block.data;
   const rx=71-s.drift*scale,ry=24+s.rise*scale;
   const dx=rx-Math.floor(rx),dy=ry-Math.floor(ry);
   for(let y=0,n=0;y<838;y++){
    let j=(Math.floor(ry)+y)*tw+(rx|0);
    for(let x=0;x<940;x++,j++,n+=4){
      if(a[n]===255&&a[n+1]===255&&a[n+2]===255)continue;
      const alpha=clamp((a[n]-a[n+2]-3)/10);
      if(!alpha)continue;
      const q=lerp(lerp(surf[j],surf[j+1],dx),lerp(surf[j+tw],surf[j+tw+1],dx),dy)*alpha;
      a[n]+=q*.61;a[n+1]+=q*.95;a[n+2]+=q*1.2
    }
   }
   c.putImageData(block,454,48)
 }
}

function create(){
 const scene=createCanvas(W,H),c=scene.getContext('2d'),grain=wash();
 c.lineCap=c.lineJoin='round';
 function render(t){
    t=(t+duration)%duration;
    const s=pose(t);
    const feet=[foot(s,false,false),foot(s,true,false),foot(s,false,true),foot(s,true,true)];
    background(c);c.save();c.translate(OX,OY);c.scale(scale,scale);
    shadows(c,s,feet);drawTail(c,s);
    limb(c,s,feet[0]);limb(c,s,feet[1]);body(c,s);
    limb(c,s,feet[2]);limb(c,s,feet[3]);
    collar(c,s);head(c,s);c.restore();grain(c,s);
    return scene;
 }
 return render
}
module.exports={create,pose,foot,W,H,scale,OX,OY,fps,duration};

