// Distant, middle, and walkable layers. Each layer has its own scroll reserve.
// The thin lip at y=283 is the only floor. Set dressing stays behind the actors.
import {emit,mix,rng,bitmap} from './raster.mjs'
const {sin,cos,PI}=Math
// Zenith, skyline, haze, distant ridge, middle silhouette, dark ink, platform, key, sparks.
const themes={
 slime:'150f27 294661 5aa9ab 33415c 262338 120f22 403450 8ba6a4 c4feef',
 harvest:'2d1c40 a35263 ffd886 a95359 613848 1c1528 553442 ed9952 ffefab',
 blight:'1b102a 3f334e 82bb83 39545a 2b293f 180f23 3d2b48 8ca550 d8ed72',
 stone:'21132f 8f2b36 ffa652 9f343a 492237 170f26 432b3a e8552c ffc453',
 kraken:'171834 41527a 80aead 314764 23334c 0f1427 332b40 867266 aedce8',
 wyrm:'593451 c27964 f6da9e c88265 7f4d50 2f1d33 88524c e8985b ffda92',
 sovereign:'0c0b22 261946 5942a3 493370 251640 0d0a20 39305a 906ac7 edbdff',
 herald:'383154 8e829c f8d29f b58474 644965 251b35 624752 dfb673 fff9c3',
 source:'21142f 62264d e87773 733256 3e1d3a 160f25 481e39 ea4570 ffd797',
 yard:'243448 768976 ffc47c 83775e 484453 211c32 654044 db9c54 ffeba0'
}
function scene(id,n){
 const r=rng(771+n*33),ir=(a,b)=>Math.floor(r(a,b)),yes=(t=.5)=>r()<t
 const [zen,sky,haze,far,ridge,ink,rock,lit,flare]=themes[id].split(' ')
 const bg=bitmap(688,360),mid=bitmap(752,360),rim=bitmap(848,360)
 let w,rect,pt,get,line,oval,poly,path,halo
 function paint(layer){({w,rect,pt,get,line,oval,poly,path,halo}=layer)}
 function gradient(a,b,top,bottom){
  for(let y=top;y<bottom;y++){
   const q=(y-top)/(bottom-top),h=Math.floor(q*23)/23
   rect(0,y,w,1,mix(a,b,h))
   for(let x=(y%2)*2;x<w;x+=4)if(q-h>.024)rect(x,y,2,1,mix(a,b,h+1/23))
  }
 }
 function stars(num,cap){
  for(let i=0;i<num;i++){
   const a=ir(0,w),b=ir(0,cap)
   const c=mix(get(a,b),flare,r(.16,.86))
   if(yes(.08)){line(a-1,b,a+1,b,c);line(a,b-2,a,b+2,c);pt(a,b,flare)}
   else pt(a,b,c)
  }
 }
 function moon(x,y,u,c,eclipse=false){
  halo(x,y,u*3,c,.97)
  oval(x,y,u,u,c)
  if(eclipse)oval(x+1,y,u-3,u-3,zen)
  else {
   const k=mix(c,sky,.12)
   for(let i=0;i<35;i++){
    const a=r(0,PI*2),v=r(u*.45,u*.88),s=r(1,u*.09)
    oval(x+sin(a)*v,y+cos(a)*v,s,s*.75,k)
   }
  }
 }
 function clouds(num,lo,hi,base){
  for(let i=0;i<num;i++){
   const a=ir(-55,w+25),b=ir(lo,hi),u=r(17,76),v=r(2,15)
   const c=mix(base,haze,.59*b/hi)
   for(let j=0;j<8;j++){
    const q=(j-4)*u*.25,y=b-Math.max(1,v*(1-Math.abs(q/u)))*r(.4,1)
    const k=r(4,u*.36)
    oval(a+q,y,k,b-y,c)
    line(a+q-k*.6,b,a+q+k,b,mix(c,haze,.28))
   }
   line(a-u-13,b-1,a+u+16,b-1,c,2)
   line(a-3,b+3,a+u+24,b+3,mix(c,haze,.49))
  }
 }
 function mountain(y,scale,c,light){
  let last=-80,high=y
  for(let x=0;x<w+150;x+=ir(30,115)){
   const a=y-r(.3,1.1)*scale
   poly([last,high,x,a,x+98,y+20,last-15,y+20],c)
   if(light){
    const p=x+ir(12,46)
    poly([x,a,p,y-5,x+12,y-scale*.22,x+5,a+25,x-8,a+17],light)
   }
   last=x;high=a
  }
  rect(0,y,w,360-y,c)
 }
 function pine(x,y,h,c){
  line(x,y,x,y-h,c,Math.max(1,h/23))
  for(let i=0;i<8;i++){
   const a=h*i/10
   poly([x,y-h+a-h*.15,x-a*.34,y-h+a+3,x-1,y-h+a,x+a*.36,y-h+a+4],c)
  }
 }
 function tower(x,y,h,c,windows=false){
  const k=Math.round(5+h*.075),u=y-h
  rect(x-k,u,2*k,h,c)
  rect(x-k-2,u+2,2*k+5,3,c)
  poly([x-k-4,u,x,u-h*.42,x+k+3,u],c)
  line(x,u,x,u-h*.55,c)
  if(windows)for(let j=-1;j<=1;j+=2){
   for(let v=u+7;v<y-5;v+=9)if(yes(.65))rect(x-1+j*Math.floor(k/2),v,2,4,mix(haze,flare,.35))
  }
 }
 function fog(c,top,bottom,alpha=.4){
  for(let y=top;y<bottom;y++){
   const t=Math.round(16*Math.max(0,Math.min(1,(y-top)/(bottom-top))))/16
   for(let x=0;x<w;x++){
    const src=get(x,y)
    if(src)pt(x,y,mix(src,c,t*alpha))
   }
  }
 }
 function pillar(a,v,h,k,c,l){
  const top=v-h
  rect(a-k,top,k*2,h,c)
  rect(a-k+2,top,k*.38,h,l)
  for(let x=a-k+4;x<a+k-2;x+=4)rect(x,top+6,2,h-12,mix(c,ink,.34))
  for(const [delta,size] of [[0,5],[4,3],[9,1],[h-9,1],[h-4,5]]){
   rect(a-k-size,top+delta,k*2+2*size,4,c)
   rect(a-k-size,top+delta,k*2+2*size,1,l)
  }
 }
 function arch(a,v,k,h,c,l){
  oval(a,v-h,k,k,c);rect(a-k,v-h,2*k,h,c)
  oval(a,v-h,k-6,k-6,0);rect(a-k+6,v-h,2*k-11,h+1,0)
  for(let sign of [-1,1])pillar(a+sign*(k-3),v,h,6,c,l)
  poly([a-7,v-h-k-1,a+7,v-h-k-1,a,v-h-k+14],l,c)
 }
 function crystal(a,v,h,c,l,sign=1){
  const u=Math.max(3,h*.21),x=a+h*sign*.35
  poly([a-u,v,a-u,v-h*.35,x,v-h,a+u,v-h*.4,a+u,v],c)
  poly([a-u,v-h*.38,x,v-h,a+1,v-h*.42,a-1,v],l)
  line(a-u,v-h*.36,x,v-h,mix(l,flare,.37))
 }
 function lantern(x,y,s=1){
  const iron=mix(ink,ridge,.42)
  line(x,y-13*s,x,y,iron,s+1)
  rect(x-3*s,y,7*s,9*s,iron)
  rect(x-4*s,y,9*s,s,ink);rect(x-4*s,y+8*s,9*s,s,ink)
  rect(x-2*s,y+s,4*s,6*s,'ef9054')
  line(x,y+2*s,x,y+6*s,'fff9b9',s)
  halo(x,y+4*s,s*23,'ffb057',.44)
 }
 function vignette(){
  // Very mild edge shade. Keep the walkway uncluttered at every camera position.
  for(let y=0;y<285;y++)for(let x=0;x<w;x++){
   const a=Math.max(0,1-Math.min(x,w-x)/125)*.34+Math.max(0,1-y/94)*.53
   if(a>0&&get(x,y))pt(x,y,mix(get(x,y),ink,Math.floor(a*25)/25))
  }
 }
 function cavern(){
  paint(bg)
  for(let i=0;i<74;i++){
   const x=r(0,w),y=r(0,140),v=r(3,38)
   const c=mix(ridge,sky,y*.006)
   poly([x-v,0,x+v,0,x+r(-10,10),y],c)
  }
  for(let i=0;i<16;i++){
   const x=r(0,w),v=r(0,100)
   const c=mix(zen,far,.7)
   poly([x-v/4,0,x+v/4,0,x+v/6,100,x-2,190,x+v/4,270,x-v/4,270],c)
  }
  function shroom(a,v,h,c,l){
   const u=h*.52
   poly([a-h*.14,v,a+h*.15,v,a+h*.04,v-h*.4,a+h*.1,v-h*.78,a-h*.09,v-h*.8,a-h*.04,v-h*.45],c)
   oval(a,v-h*.73,u,u*.22,l)
   for(let i=-u*.9;i<u*.95;i+=4)line(a+i,v-h*.74,a+i*.44,v-h*.65,c)
   oval(a,v-h*.79,u*.95,u*.29,c);oval(a-u*.1,v-h*.89,u*.62,u*.23,c)
   for(let i=0;i<u*.38;i++)oval(a+r(-.6,.6)*u,v-h*.84+r(-1,1)*u*.14,r(.6,2.5),1,l)
  }
  const mushroom=id==='blight'
  for(let i=0;i<28;i++){
   const x=r(0,w),v=r(22,124)
   if(mushroom)shroom(x,265,v,far,mix(haze,flare,.3))
   else crystal(x,267,v,far,mix(sky,flare,.48),yes()?1:-1)
  }
  if(!mushroom){
   // A derelict mine trestle retreating into the open shaft.
   const c=mix(zen,far,.38)
   for(let i=0;i<14;i++){
    const a=i*54
    line(a,169,a,263,c,3)
    line(a,181,a+54,246,c,2);line(a+54,181,a,246,c,2)
    for(let j=0;j<4;j++)rect(a+j*13,157,2,14,c)
   }
   rect(0,167,w,6,c);rect(0,157,w,1,c)
   for(let i=0;i<7;i++)lantern(i*108,179)
  }
  fog(haze,115,272,.57)
  stars(130,261)
  paint(mid)
  for(let i=0;i<70;i++){
   const x=r(0,w),u=r(3,53)
   poly([x-u,0,x+u,0,x+r(-12,12),r(31,93)],ridge)
   if(mushroom){
    const v=r(40,155)
    path([x,34,x-7,79,x,v],ridge,2);oval(x,v,1,3,lit)
   }
  }
  for(let x of [2,52,678,733]){
   const u=ir(16,33)
   poly([x-u,0,x+u,0,x+u*.6,92,x-4,197,x+u+9,270,x-u-11,270,x-19,196,x-u,87],ridge)
   if(!mushroom){
    const dx=x>300?-60:60
    line(x+dx,0,x+dx,78,ridge,2)
    lantern(x+dx,79,2)
    line(x+dx,78,x+dx,79,ridge)
   }
  }
  for(let i=0;i<44;i++){
   const x=r(0,w),v=r(12,49)+Math.max(0,116-Math.min(x,w-x))*.78
   if(mushroom)shroom(x,288,v,mix(ridge,far,.15),mix(haze,lit,.8))
   else crystal(x,295,v,ridge,mix(far,haze,.32),yes()?1:-1)
  }
 }
 function haven(){
  paint(bg)
  const warm=id==='yard'
  moon(warm?462:216,104,warm?25:48,flare)
  clouds(27,28,161,mix(far,zen,.45))
  mountain(227,98,mix(haze,far,.66),mix(haze,far,.47))
  for(let j=0;j<55;j++)pine(r(0,w),228,r(18,56),far)
  const town=warm?160:483
  for(let i=0;i<20;i++){
   const x=town+r(-95,90),h=r(36,122)-Math.abs(x-town)*.34
   tower(x,236,h,far,true)
  }
  for(let i=0;i<22;i++){
   const x=town+r(-133,120)
   rect(x,202,36,37,far);poly([x-4,202,x+16,185,x+39,202],far)
   for(let j=0;j<4;j++)if(yes())rect(x+j*7,204,2,3,haze)
  }
  for(let i=0;i<14;i++){
   let x=ir(266,368),y=ir(75,134)
   path([x-3,y,x,y+2,x+3,y-2],ridge)
  }
  fog(haze,145,269,.68)
  paint(mid)
  const u=warm?578:167
  // Windmill, dovecote and its tired sails.
  poly([u-17,243,u-11,163,u+10,163,u+17,243],ridge)
  poly([u-15,166,u,149,u+15,166],ridge)
  // Four moving sails are keyed to this hub at runtime.
  for(let j=0;j<3;j++)rect(u-3,185+j*16,4,6,lit)
  for(let i=0;i<52;i++){
   const x=r(-22,w),v=r(12,60)
   oval(x,269,41,v,mix(far,ridge,.66))
   for(let j=0;j<11;j++)oval(x+r(-16,16),269-v+r(-2,6),r(2,11),r(4,10),mix(far,ridge,.66))
  }
  for(let i=0;i<760;i++){
   let x=r(0,w),v=r(6,44)
   line(x,287,x+r(-14,1),287-v,yes()?far:ridge)
   if(yes(.3))oval(x,287-v,1,3,mix(haze,lit,.35))
  }
  for(let x of [72,672]){
   path([x-21,280,x,153,x-17,102,x-53,82],ridge,5)
   path([x,191,x+17,139,x+54,120],ridge,4)
   for(let i=-2;i<=2;i++)path([x,157,x+i*15,114,x+i*14-7,83],ridge,2)
   for(let i=0;i<42;i++)oval(x+r(-73,65),r(59,105),r(8,26),r(6,19),ridge)
   for(let i=0;i<90;i++)oval(x+r(-83,76),r(75,125),r(1,5),r(1,3),mix(ridge,lit,.24))
  }
  fog(haze,140,283,.15)
  paint(rim)
  for(let x=-24;x<w;x+=54){
   rect(x,258,6,25,ink);rect(x,257,5,2,lit)
   line(x,265,x+55,268,rock,2);line(x,263,x+55,266,mix(rock,lit,.4))
   line(x,277,x+55,273,rock,2)
  }
  for(let x of [38,764]){
   for(let j=0;j<3;j++){
    let a=x+(j%2)*36,v=264-(j===2?18:0)
    rect(a,v,35,19,rock);rect(a+1,v,32,1,lit)
    for(let i=0;i<44;i++)rect(r(a+2,a+28),r(v+2,v+17),6,1,mix(rock,lit,r(.1,.61)))
    for(let i of [8,24])rect(a+i,v,2,19,ink)
   }
   path([x+22,276,x+24,208,x+45,212],ink,3);lantern(x+43,225)
  }
 }
 function forge(){
  paint(bg)
  clouds(32,13,142,mix(zen,sky,.44))
  mountain(245,136,mix(far,haze,.38),mix(far,haze,.51))
  poly([12,244,167,141,202,93,253,93,290,146,418,244],far)
  for(let k=0;k<18;k++){
   const a=r(186,267),u=r(0,56)
   oval(a,91-u,r(8,33),r(9,21),mix(far,zen,.7))
  }
  for(let i=0;i<8;i++){
   const a=ir(203,252),b=a+r(-29,26)
   path([a,94,a+r(-7,8),113,b,146,b+r(-35,40),186],lit,3)
   line(a,94,b,146,flare)
  }
  halo(226,94,87,flare)
  for(let x=0;x<w;x+=17)crystal(x,249,r(17,46),ridge,far)
  for(let i=0;i<5;i++)tower(450+i*22,222,r(53,120),ridge,true)
  for(let j=0;j<6;j++){
   const x=411+j*46
   rect(x,192,23,72,ridge);rect(x-4,190,32,6,ink)
   rect(x+5,197,2,64,lit);rect(x+8,200,1,64,flare)
  }
  fog(lit,129,272,.63)
  paint(mid)
  for(const x of [23,83,665,724]){
   pillar(x,280,r(113,213),r(10,24),ridge,mix(rock,lit,.32))
   for(let j=0;j<4;j++)crystal(x+r(-29,39),277,r(42,137),ridge,ink)
  }
  for(let i=0;i<21;i++){
   let x=i*38,y=89+59*sin(i*.15)
   line(x,y,x+38,89+59*sin((i+1)*.15),ridge,3)
   oval(x,y,5,5,ridge);oval(x,y,3,3,lit)
   if(i%3===1){line(x,y,x,y+28,ridge,2);lantern(x,y+32)}
  }
  for(let j=0;j<50;j++){
   const x=r(0,w),v=r(10,41)
   poly([x-44,283,x,283-v,x+37,283],mix(rock,ridge,r()))
  }
  paint(rim)
  for(let j=0;j<44;j++)crystal(r(0,w),289,r(4,22),ink,rock)
 }
 function squall(){
  paint(bg)
  moon(438,114,40,mix(flare,haze,.64))
  clouds(55,10,148,mix(zen,sky,.45))
  const shore=mix(far,haze,.32)
  for(let x of [12,170,549,625]){
   const u=r(65,112)
   poly([x-u,228,x-14,213,x,165,x+14,202,x+u,228],shore)
  }
  tower(151,218,90,far,true)
  halo(151,134,38,flare,.69)
  gradient(haze,far,222,283)
  for(let j=0;j<490;j++){
   const x=r(0,w),v=r(223,267)
   line(x,v,x+r(1,22),v,mix(far,haze,r(.03,.88)))
  }
  paint(mid)
  for(let i=0;i<25;i++){
   const a=i*31,v=r(240,261)
   poly([a-24,279,a-8,v,a+24,v-5,a+36,v-1,a+29,v+1,a+37,279],far)
   path([a-8,v,a+21,v-6,a+28,v-2],haze)
  }
  // Ship behind the deck. Tattered mainsail and lamp ropes bow in the wind.
  const ship=mix(far,ridge,.54)
  for(let [a,sign] of [[106,1],[649,-1]]){
   line(a,0,a+4,286,ship,7);line(a-2,0,a+2,275,mix(ship,haze,.23),2)
   line(a-109,61,a+84,52,ship,3)
   path([a-12,43,a+85*sign,207,a+127*sign,264],ship,2)
   path([a+22*sign,43,a+100*sign,207,a+155*sign,264],ship)
   for(let i=0;i<12;i++)line(a+(3+i*7)*sign,64+i*13,a+(26+i*6)*sign,64+i*13,ship)
   poly([a-3*sign,56,a-105*sign,59,a-148*sign,141,a-87*sign,132,a-93*sign,153,a-45*sign,138],ship)
   line(a-9*sign,62,a-47*sign,126,mix(ship,haze,.25))
   for(let i=0;i<4;i++)line(a-13,218+i*5,a+19,216+i*5,ridge,2)
  }
  paint(rim)
  rect(0,252,w,6,ink);rect(0,252,w,1,lit)
  for(let x=0;x<w;x+=44){
   rect(x,249,11,34,ink)
   rect(x+1,249,9,1,lit)
   rect(x+2,259,2,23,rock)
   if(x%176===0)lantern(x+5,239)
  }
 }
 function bones(){
  paint(bg)
  moon(393,127,44,flare)
  clouds(21,46,153,mix(far,zen,.39))
  for(let i=0;i<5;i++){
   let x=ir(66,647),h=r(55,142)
   poly([x-h*.72,222,x,222-h,x+h*.72,222],mix(far,haze,.28))
   poly([x,222-h,x+h*.09,222,x+h*.72,222],far)
  }
  for(let j=0;j<4;j++)for(let x=-4;x<w;x++){
   const v=193+j*20+17*sin(x*.012+j)
   rect(x,v,1,128,mix(haze,far,j*.19))
  }
  fog(haze,176,270,.29)
  for(let i=0;i<7;i++)tower(170+i*12,233,r(32,79),far)
  paint(mid)
  const pale=mix(far,haze,.6)
  for(let x of [68,173,562,688]){
   pillar(x,276,r(94,196),r(9,15),mix(ridge,far,.64),pale)
   for(let j=0;j<7;j++)line(x-8,144+j*12,x-1,153+j*12,far)
  }
  // Jaw and rib fragments of a forgotten leviathan.
  for(let i=0;i<10;i++){
   const a=59+67*i+sin(i)*13,h=117-Math.sin(i*.29)*74,v=273-h
   poly([a,277,a+2,v+27,a+16,v+6,a+45,v-3,a+23,v+10,a+15,v+29,a+22,276],mix(ridge,far,.32))
   path([a+1,269,a+3,v+28,a+16,v+6,a+43,v-3],pale,2)
  }
  for(let j=0;j<80;j++)oval(r(0,w),284,r(11,53),r(9,24),ridge)
  paint(rim)
  for(let x of [47,779]){
   oval(x,266,27,25,rock);oval(x-5,261,21,21,mix(lit,haze,.76))
   oval(x-17,264,6,9,ink);oval(x+1,263,8,8,ink)
   poly([x-11,277,x-8,267,x-5,277],ink)
   for(let i=-3;i<3;i++)line(x+i*4-2,278,x+i*5-2,284,ink)
  }
 }
 function heavens(){
  paint(bg)
  const source=id==='source',voided=id==='sovereign'
  const x=347,y=135
  if(voided){
   for(let j=0;j<300;j++){
    const a=r(0,w),u=r(3,28)
    oval(a,68+a*.21+r(-16,16),u,u*.6,mix(zen,haze,r(.18,.69)))
   }
   stars(670,265)
  } else clouds(23,29,154,mix(zen,sky,.51))
  const sun=source?'fb985e':voided?'c0a6ff':flare
  moon(x,y,voided?57:source?66:45,sun,source||voided)
  for(let j=0;j<108;j++){
   const a=j*PI/54,L=(j%6===0?108:j%3===0?89:76)
   const pt=(u,b=0)=>[x+u*sin(a+b),y+u*cos(a+b)]
   line(...pt(67),...pt(L),sun)
   line(...pt(92),...pt(92,PI/54),mix(sun,sky,.52))
   if(j%9===0)oval(...pt(92),2,2,sun)
  }
  if(voided)stars(318,273)
  else {
   for(let i=0;i<52;i++){
    const a=r(0,w)
    tower(a,271,r(70,171)*Math.min(1,Math.abs(a-x)/144),mix(far,haze,.24),yes())
   }
   fog(haze,111,270,.48)
  }
  paint(mid)
  const shade=mix(ridge,haze,.2)
  if (voided){
   for(let i=0;i<45;i++){
    const a=r(0,w),v=r(33,266),k=r(3,19)
    poly([a-k,v,a+k*.6,v-k*.55,a+k,v,a+k*.4,v+k,a,v+k*1.7],ridge)
    line(a-k,v,a+k*.6,v-k*.55,mix(lit,sky,.54));line(a+k*.6,v-k*.55,a,v+k,far)
   }
   for(let sign of [-1,1]){
    for(let j=0;j<5;j++){
     const u=sign*(j*13+22)
     path([0,145+u,183,91-u,287,147-u,390,138+u,562,198-u,752,82+u],mix(lit,sky,.36))
    }
   }
  } else {
   for(let i=0;i<5;i++)arch(76+150*i,283,75,i===2?176:143+sin(i*1.25)*18,shade,mix(lit,shade,.44))
   for(let a of [124,644])pillar(a,286,266,18,ridge,shade)
   if(source){
    for(let j=0;j<27;j++){
     const a=r(0,w)
     if(Math.abs(a-376)<72)continue;poly([a-9,0,a+18,0,a+10,40,a,ir(62,172)],ridge)
     path([a,0,a+1,38,a+6,66],mix(lit,ridge,.44))
    }
   }
   for(let j=0;j<58;j++)crystal(r(0,w),287,r(6,53),ridge,shade,yes()?1:-1)
  }
  paint(rim)
  for(let a of [57,784]){
   for(let j=0;j<8;j++)crystal(a+r(-30,40),283,r(26,91),rock,mix(lit,rock,.57),yes()?1:-1)
  }
 }
 function floor(){
  paint(rim)
  const ship=id==='kraken', dirt=['yard','harvest','blight','wyrm'].includes(id)
  const dark=mix(ink,rock,.28)
  rect(0,283,w,77,ink)
  for(let i=0;i<5;i++){
   const v=284+17*i
   for(let x=-ir(0,37);x<w;){
    const size=ir(23,68)*(ship?2:1)
    const c=mix(ink,rock,r(.41,1)*(1-.16*i))
    if(dirt){
     poly([x,v+4,x+7,v-1,x+size,v+2,x+size-8,v+17,x+2,v+15],c)
     poly([x,v+4,x+7,v-1,x+size,v+2,x+size*.6,v+5],mix(c,lit,.17/(1+i)))
     for(let j=0;j<11;j++)oval(r(x,x+size),r(v+3,v+14),r(1,4),r(1,2),mix(ink,c,r(.35,1)))
    }else{
     rect(x+1,v,size-2,16,c)
     rect(x+2,v,size-3,1,mix(c,lit,.24))
     for(let j=0;j<11;j++)rect(r(x+2,x+size*.6),r(v+2,v+14),r(1,size*.3),1,mix(ink,c,r(.42,1)))
     if(ship)for(let u of [x+4,x+size-6])oval(u,v+7,2,2,ink)
     else if(yes(.3))path([x+8,v,x+14,v+6,x+11,v+8,x+22,v+15],ink)
    }
    x+=size
   }
  }
  if(['slime','blight','stone'].includes(id))for(let i=0;i<24;i++){
   const x=r(0,w)
   path([x-9,360,x+3,339,x-3,334,x+6,318],mix(rock,lit,.7),2)
   path([x+3,339,x+18,333,x+19,327],lit)
   halo(x,333,19,lit,.64)
  }
  if(['sovereign','source','herald'].includes(id)){
   rect(0,309,w,1,mix(lit,ink,.77))
   for(let x=12;x<w;x+=64){
    const c=mix(rock,lit,.52)
    poly([x-9,308,x,297,x+9,308,x,324],ink,c);poly([x-3,308,x,302,x+3,309,x,316],lit)
    halo(x,308,15,lit,.26)
   }
  }
  rect(0,283,w,5,rock);rect(0,283,w,2,lit)
  for(let i=0;i<200;i++){
   const a=ir(0,w)
   rect(a,284,ir(2,12),1,mix(rock,lit,r(.45,.94)))
   if(dirt)line(a,286,a+ir(-3,5),ir(279,284),mix(rock,lit,r(.34,.87)))
   else if(yes(.45))rect(a,286,ir(2,12),1,mix(rock,lit,.58))
  }
  fog(ink,311,360,.75)
 }
 paint(bg)
 gradient(zen,sky,0,104)
 gradient(sky,haze,104,251)
 gradient(haze,ridge,251,360)
 switch(id){
  case 'slime':case 'blight':cavern();break
  case 'yard':case 'harvest':haven();break
  case 'stone':forge();break
  case 'kraken':squall();break
  case 'wyrm':bones();break
  default:heavens()
 }
 floor()
 for(let layer of [bg,mid,rim]){paint(layer);vignette()}
 const sheet=bitmap(2288,360)
 sheet.copy(bg,0,0)
 sheet.copy(mid,688,0)
 sheet.copy(rim,1440,0)
 emit(sheet,id+'_stage')
}
for (const [n,id] of Object.keys(themes).entries())scene(id,n)
