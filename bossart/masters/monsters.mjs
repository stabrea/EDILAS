// Feet at (0,0), screen left. Each pose rebuilt from articulated bones and surface plates.
import {emit,mix,rng,bitmap} from './raster.mjs'
const O='160f24',D='29182c',B='473048',W='fff9cd',G='ffcd6a',R='ff5040'
const gold=['50313e','a35f3a','e79a48','ffdb81','fff8d0']
const bone=['403040','83565a','c49275','ebc597','fff6cc']
const flesh=['441d3b','853748','c84850','f38260','ffca85']
const plume=['251631','492240','88304e','d2415c','ff9475']
const basalt=['242138','3e3241','62505a','8b7266','d0ab88']
const tide=['1b1941','263765','246586','42abb6','a7eee0']
const thorn=['21182f','453041','6f493f','b67847','f1bf67']
const dusk=['201537','382261','61369c','ad69dd','eab2ff']
const light=['433354','67719d','8fabc2','c8e8e0','fffbdb']
const leaf=['252032','33403b','47754a','8db547','e0f96b']
const virus=['240f2b','5c1947','a72362','fe4475','ffb7a1']
const {sin,cos,PI}=Math
const ids=['slime','harvest','blight','stone','kraken','wyrm','sovereign','herald','source']
const tw=192,th=168,px=96,py=163
const sequence=[['idle',6],['tell',5],['strike',5],['hurt',2],['shift',3],['death',3],['close',6]]
const pose=(id,state,f)=>{
 const m=bitmap(tw,th)
 const r=rng(686)
 const t=2*PI*f
 const moving=state==='close'
 const idle=moving?sin(t+.16):state==='idle'?sin(t):0
 // A 36 px stride has 4 ground contacts at 6 px offsets per planted foot.
 // Offsetting legs by half a cycle gives a brief shared weight transfer.
 function foot(sign) {
  const phase=(f+(sign>0?.5:0))%1
  const reach=phase<.5?phase*36-9:27-phase*36
  at(moving?reach:0,moving?-5*Math.max(0,-sin(phase*2*PI)):0,sign)
 }
 const step=moving?sin(t+.4):0
 const tell=state==='tell'?Math.sin(f*1.57):0
 const strike=state==='strike'?Math.max(0,1-f*f*.95):0
 const shift=state==='shift'?sin(f*2.2):0
 const dead=state==='death'?f:0
 const hurt=state==='hurt'?1-f:0
 const flex=state==='idle'||moving?cos(t):shift
 const lift=step*3+22*tell-24*strike+8*shift
 const lean=Math.round(-4*Math.abs(step)+8*tell-12*strike+hurt*7+dead*7)
 const bob=Math.round(2*idle+5*tell-7*shift+4*hurt)
 const hot=state==='tell'?f:state==='strike'?1:0
 const gem=hot>.45?W:G
 let x=0,y=0,flip=1
 const at=(a=0,b=0,sign=1)=>{x=px+Math.round(a);y=py+Math.round(b);flip=sign}
 const coords=p=>p.map((v,i)=>i%2?v+y:flip*v+x)
 const pt=(a,b,c)=>m.pt(x+flip*a,y+b,c)
 const rect=(a,b,w,h,c)=>m.rect(x+flip*a-(flip<0?w-1:0),y+b,w,h,c)
 const line=(a,b,u,v,c,w)=>m.line(...coords([a,b,u,v]),c,w)
 const oval=(a,b,u,v,c)=>m.oval(...coords([a,b]),u,v,c)
 const shape=(p,c,edge=O)=>m.poly(coords(p),c,edge)
 const fill=(p,c)=>m.poly(coords(p),c)
 const path=(p,c,w)=>m.path(coords(p),c,w)
 function star(a,b,h,c=W){
  line(a,b-h,a,b+h,c)
  line(a-h*.65,b,a+h*.65,b,c)
  if(h>4)oval(a,b,1.6,2.1,c)
 }
 function round(a,b,rx,ry,p) {
  oval(a,b,rx+1,ry+1,O)
  oval(a,b,rx,ry,p[0])
  oval(a-rx*.07,b-ry*.1,rx*.93,ry*.88,p[1])
  oval(a-rx*.22,b-ry*.32,rx*.68,ry*.58,p[2])
  oval(a-rx*.34,b-ry*.46,rx*.46,ry*.37,p[3])
  oval(a-rx*.45,b-ry*.61,rx*.19,ry*.11,p[4])
 }
 function jewel(a,b,w,h,p=gold){
  shape([a-w,b,a,b-h,a+w,b,a,b+h],p[1])
  fill([a-w+1,b,a,b-h+1,a+1,b],p[3])
  line(a,b-h+2,a,b+h-2,p[2])
  line(a,b-h+2,a-w+2,b,p[4])
 }
 function facet(p,pal,side=0){
  const u=p[0],v=p[1],a=p[2],b=p[3],k=p[4],l=p[5]
  shape(p,pal[1+side]); const center=[p.reduce((s,z,i)=>s+(1-i%2)*z,0)*2/p.length,p.reduce((s,z,i)=>s+i%2*z,0)*2/p.length]
  fill([u,v,a,b,...center],pal[3]); fill([a,b,k,l,...center],pal[2])
  path([...p.slice(-2),u,v,a,b],pal[0]);line(u+1,v+1,a-1,b+1,pal[4]);path(p.slice(4),O)
 }
 function tendril(p,w,pal,scales=false){
  const points=[]
  for(let i=0;i<=38;i++){
   const s=i/38,q=1-s,k=j=>q**3*p[j]+3*s*q**2*p[j+2]+3*s*s*q*p[j+4]+s**3*p[j+6]
   points.push([k(0),k(1),Math.max(.6,w*(1-s**1.5)+.1)])
  }
  for(let j=-1;j<=2;j++)for(const [a,b,rad] of points){
   const s=j===-1?rad+1:j===0?rad:j===1?rad*.82:rad*.45
   oval(a-rad*Math.max(0,j)*.16,b-rad*Math.max(0,j)*.19,s,s,j<0?O:pal[j])
  }
  for(let i=2;i<points.length-1;i+=4){
   const [a,b,h]=points[i]
   if(scales) {oval(a+h*.2,b+h*.2,h*.5,h*.3,pal[3]);oval(a+h*.22,b+h*.25,h*.27,h*.15,pal[0])}
   else line(a-h*.63,b-h*.43,a,b-h*.59,pal[3])
  }
 }
 function eye(a,b,w,h,c) {
  oval(a,b,w+2,h+2,O);oval(a,b,w,h,c);oval(a-1,b,w*.62,h*.85,W)
  line(a-1,b-h+1,a-2,b+h-1,O,2)
  pt(a-1,b-1,W)
 }
 function toe(a,b,w,pal){
  shape([a-w,b-2,a-w+4,b-7,a+2,b-10,a+w-1,b-6,a+w,b,a-w,b],pal[1])
  path([a-w+1,b-2,a-w+4,b-6,a+1,b-8],pal[3],2)
  line(a-w+3,b-4,a+2,b-5,pal[2]);line(a-w+5,b-6,a-2,b-8,pal[4])
  line(a-w+2,b-1,a+w-1,b-1,pal[0])
 }
 if(id==='slime'){
  // A flooded crown, amber inclusions, wet reflexes over a blue-green core.
  const b=Math.round(6*tell-3*strike+2*idle-4*shift), w=Math.round(28+b*.55)
  at(0,0)
  const green=['142939','19464b','227865','5fce80','c6fa7c']
  for(let i=0;i<5;i++)round((i-2)*13,-6,9,5,green)
  at(lean*.5,0)
  oval(0,-20+b/2,w,18-b/2,O)
  oval(0,-20+b/2,w-1,17-b/2,green[1])
  oval(-1,-21+b/2,w-3,15-b/2,green[2])
  oval(-3,-25+b/2,w-7,11-b/2,green[3])
  oval(0,-17+b/2,w-11,11-b/2,green[2])
  for(let i=0;i<24;i++){const a=r(-22,24),q=r(-27+b,-7);oval(a,q,r(.6,2),r(1,2),i%2?green[1]:green[3])}
  for(const a of [-14,3]){
   oval(a,-20+b,5,6-hot*3,O)
   rect(a-2,-23+b,2,3,gem)
   pt(a+1,-18+b,green[3])
  }
  line(-8,-14+b,-4,-14+b,O)
  oval(-19,-29+b,4,2.5,green[4]);oval(-20,-30+b,2,1,W)
  oval(-24,-25+b,1,1,W);oval(16,-27+b,3,1,green[4])
  at(3+lean*.7,-33+b)
  shape([-13,-14,-6,-9,-3,-19,2,-10,10,-17,10,-5,6,-1,-11,2],gold[2])
  fill([-10,-9,-5,-6,-2,-14,-1,-3,-10,-1],gold[3])
  path([-11,0,6,-3,10,-6],gold[0],2);line(-10,-1,6,-4,W);jewel(-2,-5,3,4,plume)
  for(const [a,v] of [[-13,-14],[-3,-19],[10,-17]])oval(a,v,1,1,W)
  for(let i=0;i<3;i++){at(0,0);round(26+i*6,-11-4*i-Math.round(2*sin(t+i))-tell*10,2,2,green)}
 }
 if(id==='harvest'){
  // A split sheaf in the shape of a bird, still lashed to its old crossbar.
  at(0,0)
  for(const sign of [-1,1]){
   foot(sign)
   tendril([7,-24,21,-21,9,-4,37,-3],5,thorn)
   path([3,-49,13,-23,10,-5],O,5);path([3,-49,13,-23,10,-5],thorn[2],4)
   path([5,-49,16,-23,12,-5],thorn[4])
   toe(10,-1,9,thorn)
   for(let i=0;i<4;i++)line(8,-18+i*2,16,-17+i*2,i%2?gold[0]:gold[2])
  }
  at(lean,-68+bob)
  path([-44,-6,43,4],O,4);line(-44,-6,43,4,thorn[2],3);line(-44,-8,43,2,thorn[4])
  for(let a=-29;a<=27;a+=8)for(let i=0;i<3;i++)line(a+i,.125*a-4,a+i-1,.125*a+4,i%2?thorn[1]:gold[3])
  for(let i=0;i<17;i++){
   let a=r(-15,15),v=r(34,57)
   shape([a,2,a+5,18,a*2.1+flex*4,v,a-3,31],r()>.5?gold[2]:thorn[2],thorn[0])
   line(a+1,16,a*2.1+flex*4,v-2,i%2?gold[3]:thorn[3])
  }
  shape([-18,-6,10,-9,23,0,11,22,29,48,7,36,2,49,-10,31,-24,42,-14,22,-22,8],plume[2])
  fill([5,-7,21,1,9,22,25,44,4,31,-3,16],plume[1])
  path([-21,1,-13,18,-25,40,-12,28,-8,32],plume[3],2)
  for(let j=0;j<4;j++)line(-13,18+j*2,11,21+j,j%2?thorn[3]:thorn[0])
  jewel(-4,20,4,6)
  for(const sign of [1,-1]){
   const k=sign<0?1:.5
   at(lean+sign*15,-67+bob,sign)
   const a=20+strike*24*k,v=17-lift*.28-(sign<0?strike*25:0)
   shape([-6,-6,8,-8,a+3,v-6,a+4,v+6,a-5,v+2,a-3,v+10,2,10,-5,13],plume[1])
   fill([-4,-5,7,-6,a,v-4,8,2,5,8],plume[3])
   for(let i=0;i<5;i++)line(a-6+i,v+2,a+r(0,11),v+r(5,15),i%2?gold[2]:gold[4])
   tendril([a-6,v,a+15,v+12-lift,a+20,v+30-lift*.5,47+6*idle,v+18-lift],4,leaf)
   tendril([a-2,v,a+12,v-1,a+9,v+18,20+18*strike,v+21],3,thorn)
  }
  at(lean-5,-82+bob)
  shape([-19,-8,2,-14,17,-8,13,9,3,15,-12,10,-17,4],thorn[3])
  fill([6,-7,15,-8,12,8,2,13,-4,8],thorn[1])
  path([-19,-5,-17,5,-12,10],gold[3],2)
  path([-15,-1,-9,2,-6,1,-3,2,6,-3],O,3)
  line(-16,-2,-10,1,gem,2);line(-3,1,5,-3,gem,2)
  path([-13,5,-9,8,7,5],O)
  for(let i=-10;i<=6;i+=4)line(i,6-i*.15,i+1,9-i*.15,O)
  shape([-35,-12,-19,-13,-12,-28,3,-39,16,-33,3,-31,16,-18,28,-21,18,-11,-5,-7],thorn[0])
  fill([-31,-12,-17,-13,-10,-25,2,-35,-1,-24,8,-15],thorn[2])
  path([-28,-12,-16,-14,-10,-26,2,-37],gold[2])
  path([-17,-17,-4,-16,15,-21],plume[3],2);line(-18,-15,1,-16,plume[1])
  for(let i=0;i<5;i++)line(8,-18,18+i*3,-29+r(-6,5)+flex*3, i%2?thorn[3]:gold[2])
 }
 if(id==='blight'){
  // A veiled dryad suspended from a luminous, gilled fruiting body.
  function mushroom(a,v,u) {
   const x=Math.round(u*.65)
   path([a,v+u*.9,a-3,v+u*.3,a,v],O,4);path([a,v+u*.9,a-3,v+u*.3,a,v],leaf[2],3)
   oval(a,v,u+1,u*.38+1,O);oval(a,v,u,u*.38,leaf[3]);oval(a,v+1,u*.62,u*.26,leaf[1])
   for(let i=-x;i<=x;i+=3)line(a+i*.7,v+1,a+i,v+u*.27,leaf[4])
   shape([a-u,v,a-u*.7,v-u*.48,a-u*.25,v-u*.7,a+u*.24,v-u*.62,a+u*.7,v-u*.3,a+u,v],dusk[2])
   line(a-u*.63,v-u*.39,a-u*.26,v-u*.59,dusk[4]);oval(a+u*.25,v-u*.27,u*.14,u*.08,leaf[4])
  }
  at(0,0)
  for(let i=0;i<12;i++){
   const a=(i-6)*6
   tendril([lean,-69+bob,a+25,-50,a-21,-11,a*1.5+step*6,-3-r(0,5)],7, i%2?dusk:leaf)
  }
  for(const sign of [1,-1]){
   at(lean,-59+bob,sign)
   for(let i=0;i<3;i++)tendril([10,2,30+i*5,-16+i,37,16-lift*.75,41+i*9+flex*3,-27+12*i-lift],5,leaf)
   for(let i=0;i<3;i++)mushroom(20+12*i,20+i*7,15-i*3)
   tendril([8,-6,39,-12,28,33,53+14*strike,10-lift],8,thorn)
   mushroom(53+14*strike,8-lift,10)
  }
  at(lean,-72+bob)
  shape([-25,2,-8,-9,12,-9,26,-2,9,19,14,34,26,58,5,46,-2,61,-10,36,-23,52,-10,17],leaf[1])
  for(let i=0;i<7;i++){
   const a=(i-3)*6
   path([a,0,a*.54,14,a*.48,27,a,41+r(-4,6)],i%2?leaf[2]:leaf[0],2)
  }
  shape([-16,-23,8,-20,13,-3,3,6,-10,1,-17,-7],bone[2])
  fill([-7,-19,8,-18,11,-3,3,5,-5,1],bone[0])
  for(let a of [-12,-3,5]){eye(a,-6,3,4,leaf[4]);line(a,-2,a-2,8+r(1,6),leaf[3])}
  jewel(-4,11,6,9,leaf);jewel(-4,11,3,6,gold)
  for(let i=-3;i<=3;i++){
   const a=i*11,b=Math.abs(i)*3-12
   path([a,b,a-4,b+13,a+idle*3,b+25],leaf[1])
   oval(a+idle*3,b+25,2,3,leaf[4])
  }
  oval(-1,-14,43,12,O);oval(-1,-15,42,10,leaf[2])
  for(let i=-35;i<36;i+=3)line(i,-16,i*.65,-6-i*i/150,leaf[4])
  shape([-47,-15,-36,-25,-24,-36,-7,-39,8,-34,24,-32,34,-20,42,-16,29,-13,11,-16,-9,-13,-18,-16,-40,-11],dusk[1])
  fill([-44,-15,-34,-24,-23,-35,-8,-37,5,-33,23,-31,31,-22,15,-24,3,-19,-19,-21],dusk[2])
  path([-41,-18,-31,-28,-23,-35,-11,-37],dusk[4],2)
  for(let i=0;i<18;i++){const a=r(-31,25),b=r(-31+Math.abs(a)*.26,-19);oval(a,b,r(1,4),r(1,2),i%3?dusk[3]:leaf[4])}
  for(let i=0;i<3;i++)mushroom(6+i*9,-39+r(-2,6),12-i*2)
 }
 if(id==='stone'){
  // Basalt lamellae over an unmistakably built, riveted furnace.
  for (const sign of [-1,1]){
   foot(sign)
   path([10,-41,21,-27,19,-12],O,12)
   path([10,-41,21,-27,19,-12],flesh[1],10)
   line(19,-26,17,-8,R,4)
   facet([10,-19,23,-25,31,-20,29,-7,14,-4,9,-10],basalt)
   toe(19,-1,15,basalt)
   for(let a=9;a<34;a+=7)line(a,-5,a-1,-2,O)
   facet([8,-41,21,-45,30,-33,23,-25,10,-27,4,-34],basalt)
  }
  at(lean,-65+bob)
  shape([-28,-12,26,-21,34,-4,19,17,16,30,-6,34,-25,16],basalt[0])
  for(let j=0;j<4;j++){
   const v=6+j*7
   path([-18,v-4,-4,v+2,19,v-2],O,4)
   path([-18,v-4,-4,v+2,19,v-2],flesh[1],3)
   path([-17,v-5,-4,v+1,18,v-3],R)
   facet([-22,v-5,-7,v,-4,v+6,-19,v+1],basalt)
  }
  for(const sign of [1,-1]){
   at(lean,-72+bob,sign)
   facet([8,-18,21,-31,25,-21,29,1,18,1],basalt)
   facet([14,-11,42,-13,39,3,16,19,6,7],basalt,1)
   path([17,5,38,-7],gold[1],2);path([17,4,38,-8],gold[3])
  }
  at(lean-3,-69+bob)
  for(let i=0;i<8;i++){const a=PI*i/4;line(13*cos(a),13*sin(a),16*cos(a),16*sin(a),gold[1],3)}
  for(const [rad,c] of [[14,O],[13,gold[2]],[11,basalt[0]],[9,flesh[1]],[7,R],[5,gold[3]],[3,W]])oval(0,0,rad,rad,c)
  for(let i=-7;i<8;i+=7)line(i,-8,i,7,basalt[0],2)
  star(3,-1,3+hot*5,gem)
  at(lean-4,-91+bob)
  facet([-17,-12,1,-18,16,-12,14,7,-8,10,-19,-2],basalt)
  path([-16,-3,-9,1,8,-5],O,4);path([-16,-3,-9,1,8,-5],R,2);line(-14,-3,-9,-1,gem)
  path([-3,-14,0,-10,-4,-6],gold[2])
  for(const sign of [1,-1]){
   const a=43+(sign<0?17*strike:0)+5*step*sign
   const v=-33-lift*1.45-45*strike+bob
   at(lean,0,sign)
   line(33,-63+bob,a,v,basalt[0],12)
   for(let j=0;j<4;j++){
    const u=34+(a-34)*j/4,b=-60+bob+(v+60-bob)*j/4
    line(u-7,b+2,u+9,b-3,j%2?gold[1]:basalt[2],2)
   }
   facet([23,-88+bob,40,-94+bob,52,-80+bob,45,-65+bob,29,-62+bob,18,-73+bob],basalt)
   path([25,-81+bob,36,-73+bob,49,-79+bob],O,2)
   path([25,-81+bob,36,-73+bob,49,-79+bob],R)
   round(38,-80+bob,3,3,gold)
   at(lean+sign*a,v,sign)
   facet([-16,-8,-8,-16,10,-18,16,4,8,13,-9,11,-14,5],basalt)
   for(let j=-9;j<15;j+=7)facet([j,-1,j+6,-4,j+7,9,j+2,12,j-1,8],basalt)
   path([-12,-7,7,-10,14,-5],gold[1],2);line(-10,-8,6,-11,gem)
  }
 }
 if(id==='kraken'){
  // Tentacles wrap in opposite directions. The pupil faces the pilgrim.
  at(0,0)
  for(const sign of [-1,1]){
   at(0,0,sign)
   tendril([17,-37,63,-25,41,-108,70+idle*4,-87-lift],10,tide,true)
   tendril([4,-22,59,-76,32,-9,74,-17],11,plume,true)
   tendril([1,-20,17,-14,58,8,62+6*step*sign,-22],11,tide,true)
  }
  at(lean,-55+bob)
  round(2,-2,32,38,tide)
  for(let i=0;i<6;i++){
   const a=10+i*3,v=-35+i*6
   shape([a-5,v,a+10,v-14+flex*4,a+11,v+1,a-3,v+10],tide[2])
   line(a+1,v-4,a+9,v-12+flex*4,tide[3])
  }
  for(let j=0;j<19;j++){
   const a=r(-17,17),b=r(-33,-19)
   oval(a,b,r(1,3),1.3,j%2?tide[3]:tide[1])
  }
  for(let i=0;i<12;i++){
   const a=PI*i/6
   let q=sin(a)*18,v=cos(a)*16
   line(q-5,v,q*1.3-5,v*1.2,plume[0],3)
   line(q-5,v,q*1.3-5,v*1.2,plume[3])
  }
  oval(-5,0,22,17,O);oval(-5,0,20,15,plume[2]);eye(-6,0,15,13,hot>.2?R:G)
  oval(-10,0,3,12,O);oval(-14,-6,3,2,W);pt(-13,-3,W)
  path([-30,-11,-16,-17,0,-18,23,-8],tide[1],3)
  path([-30,-11,-16,-17,0,-18,23,-8],tide[3])
  for(let i=-2;i<=2;i++){
   const a=i*9
   tendril([a,16,a-17,31,a+27,38,a+idle*9-5,43-bob],6,tide,true)
  }
  for(const sign of [-1,1]){
   at(0,0,sign)
   tendril([lean*sign+20,-31+bob,59,-53,66,-58-lift,42+35*strike,-77-lift],10,tide,true)
  }
 }
 if(id==='wyrm'){
  // Sandy plates nest like articulated ribs. A jaw of old ivory above a dark gullet.
  at(0,0)
  tendril([8,-24,55,-10,87,-24,62,-54+idle*6],17,thorn)
  for(let i=0;i<6;i++){
   const a=i*10+14,v=-14-(i-2)**2*1.6
   facet([a-5,v-7,a+6,v-21,a+7,v+3,a-7,v+4],bone)
  }
  for(let i=0;i<=6;i++){
   at(8+18*sin(PI*i/6)+lean*i/6+(moving?3*sin(t+i):0),-13-i*8+bob*i/6)
   const w=20+i
   shape([-w,-3,-4,-15,w,-8,w+6,4,4,10,-w,9],thorn[1])
   facet([-5,-7,w+8,-17,w+5,-1,w-2,6,0,3],bone)
   path([-w,-1,-18,3,-5,5],gold[2],2)
   line(-w,-2,-13,0,bone[3]);line(-6,-4,w-4,-9,bone[2])
  }
  at(-8+lean,-63+bob)
  const open=8+Math.round(14*tell+7*strike)
  shape([-33,-15,18,-12,13,12,-21,open+8,-43,open],flesh[0])
  for(let i=0;i<6;i++){
   const a=i*5-39,v=open*(1-i*.09)
   shape([a,v,a+1,v-7-i%2*4,a+4,v+2],bone[3])
   shape([a,-11,a+6,-12,a+3,-4+i%2*6],bone[4])
  }
  facet([-47,open-8,-32,open+2,-6,open-5,10,4,-10,open+7,-31,open+10,-43,open+4],bone)
  facet([-43,-16,-18,-36,10,-28,25,-16,4,-1,-18,-11,-41,-8],bone,1)
  for(let j=0;j<3;j++)facet([2+j*2,-25+10*j,36+3*j,-39+13*j,29,-14+9*j,9,2+j*5],bone)
  facet([-33,-23,-30,-47,-22,-28,-14,-26],bone)
  path([-27,-23,-13,-14,6,-19],O,5)
  line(-22,-20,-14,-15,R,2);line(-18,-18,-13,-16,gem,2)
  line(-29,-15,-36,-12,thorn[0])
  path([-16,-33,-7,-29,-10,-24,-3,-21],thorn[1])
  for(let j=0;j<16;j++){at(0,0);const a=r(-26,55);oval(a,r(-5,-2),r(2,8),2,j%2?bone[2]:gold[1])}
 }
 if(id==='sovereign'){
  // Ringed bobbins remember the hands. Indigo robe is void between unwinding threads.
  const up=Math.round(idle*2)-4
  at(lean,-73+up+bob)
  for(let i=0;i<3;i++){
   const u=29+5*i
   oval(1,-13,u,u, i%2?dusk[2]:gold[2]);oval(1,-13,u-1,u-1,0)
  }
  // Concentric ornament, drawn from outside inward to retain the interrupted arcs.
  for(let i=0;i<24;i++){
   const a=i*PI/12
   line(34*sin(a),34*cos(a)-13,40*sin(a),40*cos(a)-13,i%3?dusk[3]:gold[3])
   if(i%3===0)jewel(41*sin(a),41*cos(a)-13,3,5,dusk)
  }
  for(const sign of [-1,1]){
   at(lean,-66+bob+up,sign)
   for(let i=0;i<3;i++){
    const v=-32+31*i-lift,q=51+i*6+strike*7
    path([5,-4,q-25,1+i*7,q,v],dusk[0],4)
    path([6,-5,q-25,i*7,q,v],dusk[3])
    path([13,-18,q,v,q+8,18-lift],i%2?gold[3]:tide[4])
    jewel(q,v,5,10,dusk)
    jewel(q,v-2,2,5,gold)
    line(q,v-10,q-7,v-18,gold[2])
   }
   tendril([9,3,65,27,24,59,66,41+idle*6],6,dusk)
  }
  at(lean,-72+bob+up)
  for(let i=-4;i<=4;i++){
   const a=i*5
   shape([a*.25,7,a+6,20,a+flex*9,39,a*2+idle*5,67-bob-Math.abs(i)*5,a-5,40],i%2?dusk[0]:dusk[1])
   path([a,15,a+flex*9,39,a*2+idle*5,60-bob-Math.abs(i)*5],i%2?dusk[3]:dusk[2])
  }
  shape([-31,-15,0,-3,36,-20,13,10,7,25,0,42,-9,13],dusk[0])
  for(let i=0;i<3;i++)path([-27+i*6,-12+i*7,0,8+i*6,33-i*7,-16+i*7],i%2?gold[2]:dusk[3],2)
  shape([-17,-19,-10,-33,-8,-46,5,-39,18,-23,10,-3,-4,6],dusk[2])
  shape([-15,-16,-9,-30,-1,-28,7,-15,2,-4,-5,1],O)
  path([-16,-15,-9,-31,-1,-29,8,-14],gold[3]);path([-5,-42,8,-31,12,-24,15,-15],dusk[4])
  star(-6,-16,7+3*hot,tide[4]);star(-6,-16,3,W)
  for(let i=0;i<4;i++)jewel(1,10+9*i,3,5,i%2?dusk:gold)
 }
 if(id==='herald'){
  // The persuader wears a courtly procession mask. The hem reads as a wound.
  for(const sign of [-1,1]){
   foot(sign)
   path([0,-38,9,-19,12,-5],O,6)
   path([1,-37,9,-19,12,-5],plume[1],4)
   toe(11,-1,8,basalt)
   line(8,-14,15,-15,gold[2])
  }
  at(lean,-57+bob)
  for(let i=0;i<6;i++){
   const a=42+4*i,v=20+i*4+flex*4
   shape([1,-5,24,i,a,v-11,a+10,v-19,a-2,v,-4,19+i*4],i%2?plume[2]:plume[1])
   path([18,i,a,v-12,a+7,v-17],plume[3])
  }
  shape([-17,-5,11,-6,23,10,8,20,31,49,5,39,-4,48,-12,25,-23,37,-13,15],plume[0])
  fill([-15,-5,-4,2,-1,23,-5,39,-11,17],plume[2])
  for(let j=0;j<4;j++)path([-16,6+j*4,-1,11+j*4,12,7+j*4],j%2?gold[2]:plume[3])
  jewel(-2,17,4,6)
  const u=-35-22*strike,v=9-lift-26*strike
  path([-12,0,-22,17,u,v],O,7);path([-12,0,-22,17,u,v],plume[2],5)
  path([-17,1,-25,15,u,v-3],plume[3]);line(u+4,v-3,u+5,v+3,gold[2],2)
  line(u,v,u-7,v-5,bone[3],2);line(u-4,v-3,u-3,v-7,bone[4])
  facet([5,-4,19,-9,32,1,25,11,9,11],gold)
  path([17,7,24,18,9,24],O,6);path([17,7,24,18,9,24],plume[2],4)
  line(15,11,24,18,plume[3]);round(9,24,4,3,gold)
  const y1=-48-31*strike,v1=16-13*strike
  shape([11,21,20,29,-22,30,y1,v1,-22,20],light[2])
  path([13,26,-21,25,y1+3,v1+1],virus[2],2);line(3,18,3,32,gold[3],2)
  shape([-21,-9,-21,-16,5,-10,19,-23,16,-3,-3,7],plume[3])
  at(lean-5,-73+bob)
  shape([-12,-10,-5,-18,10,-13,17,-1,11,9,-1,14,-11,6],plume[1])
  facet([-15,-7,-6,-13,6,-6,3,1,-9,13,-15,2],bone,1)
  path([-15,-4,-10,0,1,-4],O,2);line(-9,0,-3,-2,gem)
  line(-9,4,-9,10,O)
  path([-12,-10,1,-14,10,-8,28,-24,17,-5,9,1],gold[2],2)
  line(-2,-12,2,-21,gold[3]);jewel(7,-6,4,5,plume)
 }
 if(id==='source'){
  // An eyeless fault line in crystal. An incomplete golden arch exposes the cage.
  at(lean,-83+bob)
  for(let i=0;i<18;i++){
   const a=PI*i/9
   if(i%4===0)continue
   line(50*sin(a-.13),50*cos(a-.13)-6,50*sin(a+.13),50*cos(a+.13)-6,gold[1],2)
   line(51*sin(a-.13),51*cos(a-.13)-6,51*sin(a+.13),51*cos(a+.13)-6,gold[3])
  }
  for(const sign of [-1,1]){
   at(lean,-80+bob,sign)
   for(let i=0;i<5;i++){
    const u=28+i*10,v=-62+i*13+idle*3-8*shift
    facet([10,1,u,v,u-3,v+15,24+i*3,8,12,17],i%2?virus:dusk)
    path([13,3,u,v,u-3,v+16],virus[3])
   }
   foot(sign)
   path([7,-43,19,-28,17,-10],O,9);path([7,-43,19,-28,17,-10],virus[1],6)
   facet([8,-31,27,-41,24,-22,16,-8,11,-24],virus)
   toe(19,-1,12,dusk);line(17,-26,15,-12,virus[3])
   at(lean,-77+bob,sign)
   const u=51+strike*13+6*step*sign,v=27-lift*1.15-strike*43
   path([18,-4,36,9,u,v],O,10);path([18,-4,36,9,u,v],virus[0],8)
   facet([11,-10,30,-22,39,-9,28,7,17,1],virus)
   facet([28,12,46,-5,u+6,v-4,u-6,v+4,36,22],dusk)
   for(let i=0;i<4;i++)tendril([u-3,v,u+10,v-6+i*5,u+18,v+4+i*5,u+9,v+14+i*4],3,virus)
   jewel(u,v,7,9,virus)
  }
  at(lean,-76+bob)
  shape([-25,-7,-5,-18,24,-11,29,6,15,19,17,40,-3,50,-18,32,-13,19,-30,4],virus[0])
  for(let i=0;i<4;i++){
   const v=i*8
   path([-25+i*3,v-6,-5,v+6,21-i*2,v-3],O,4)
   path([-25+i*3,v-7,-5,v+5,21-i*2,v-4],virus[2],3)
   path([-25+i*3,v-8,-5,v+4,21-i*2,v-5],virus[4])
  }
  jewel(-3,10,11,19,dusk);jewel(-3,10,7,14,virus);star(-3,10,6+hot*4,W)
  at(lean-5,-106+bob)
  shape([-17,-10,-10,-22,6,-20,18,-10,11,10,-2,22,-16,9],virus[0])
  fill([-16,-10,-9,-20,5,-18,14,-11,1,-7,-6,-3,-15,-5],dusk[1])
  path([-17,-10,-10,-22,5,-20,16,-10],virus[3],2)
  const v=6+hot*5
  oval(-5,5,12,v,virus[3]);oval(-5,6,11,v-1,O)
  for(let a=-13;a<5;a+=3){
   const d= Math.round(v*Math.sqrt(1-((a+5)/11)**2))
   line(a,6-d,a+1,8-d,W);line(a,5+d,a+1,3+d,W)
  }
  for(let i=0;i<3;i++)line(-6+i*5,v+4,-8+i*4,18+r(1,7),virus[3])
  for(const sign of [1,-1]){
   at(lean-5,-106+bob,sign)
   facet([10,-12,25,-36,20,-14,14,-4],gold)
  }
 }
 // A one-texel outer ink contour keeps the silhouettes clear over mist.
 const s=bitmap(tw,th)
 for(let j=1;j<th-1;j++)for(let i=1;i<tw-1;i++){
  const c=m.get(i,j)
  if(!c && !m.get(i-1,j)&&!m.get(i+1,j)&&!m.get(i,j-1)&&!m.get(i,j+1))continue
  const dy=dead?Math.round((j-py)*(1-dead*.65)):j-py
  const dx=dead?Math.round((i-px)*(1+dead*.08)):i-px
  s.pt(px+dx,py+dy,c||O)
 }
 return s
}
for(const id of ids){
 const sheet=bitmap(tw*6,th*5)
 let i=0
 for (const [state,count] of sequence){
  for(let j=0;j<count;j++){
   const frame=pose(id,state,j/((state==='idle'||state==='close')?count:count-1))
   for(let v=0;v<th;v++) for(let u=0;u<tw;u++){
    if(u>1 && u<tw-2 && v>1 && v<th-2) continue
    if(frame.get(u,v)) throw Error(id+' pose '+i+' touches neighboring frame')
   }
   sheet.copy(frame,i%6*tw,Math.floor(i/6)*th)
   i++
  }
 }
 emit(sheet,id)
}

