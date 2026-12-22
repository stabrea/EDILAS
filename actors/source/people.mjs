import {newArms,auxiliary,angleFor} from './arms.mjs'
import {Canvas, p, ink, wardrobe} from './ink.mjs'
const {cream:iv,bronze:au,steel:fe,tea:le,pitch:f,scarlet:red}=p
const {sin,cos,PI,round:R}=Math
const tau=2*PI

function hood(g,h,dc,turn,back,blink) {
  // Broken halo, heavy linen folds. Back panels meet in a gilt kite.
  g.poly(h[1], -9,-4, -8,-11, -5,-15,1,-17, 6,-15,9,-10,9,-3,6,0,-7,0)
  g.poly(h[2], -9,-6,-8,-11,-5,-15,1,-17,6,-15,8,-11,2,-9,-3,-6,-7,-1)
  g.poly(h[3], -8,-9,-5,-15,1,-17,6,-15,2,-14,-2,-11,-6,-8)
  g.line(h[4],-7,-12,-5,-15,1,-17,3,-16)
  g.line(h[0],-9,-2,-7,-1,0,0,7,0)
  g.line(h[3],-7,-7,-5,-8,-2,-9)
  if(back){
    g.poly(h[3], -5,-11,0,-13,6,-12,2,-8,-2,-7)
    g.poly(h[1], -7,-6,-2,-7,1,-5,6,-8,8,-9,5,-5,0,-3,-3,-4)
    g.line(h[3],-3,-4,1,-3,5,-5)
    g.line(h[0],2,-14,2,-12,4,-11)
    if(turn>0){
      g.poly(ink, 8,-10,10,-7,9,-3,7,-2)
      g.line(h[4], 6,-14,9,-10,9,-8)
    }
    kite(g,-turn,-9,2,au)
    return
  }
  const w=turn===2?4:6, x=turn===2?6:turn*3
  g.poly(ink, x-w-1,-4,x-w,-8,x-3,-11,x+1,-13,x+w,-9,x+w,-3,x+3,-1,x-2,-1)
  g.poly('332239',x-w,-4,x-2,-7,x+w,-8,x+w-1,-3,x+2,-2,x,-2)
  g.line(h[4],x-w-2,-5,x-w-1,-9,x-2,-13,x+1,-14,x+w,-10)
  g.line(h[2],x-w-1,-1,x-w-2,-5,x-w+1,-10)
  g.line(au[2],x-w,-2,x-w-1,-5,x-w,-8,x-2,-12,x+1,-13)
  if(turn<2)g.line(h[2],x+w,-9,x+w+1,-6,x+w,-2)
  g.line(ink,x-w+1,-7,x-1,-6,x+w-1,-7)
  if(!blink){
    for(const k of (turn===2?[1]:[-1,1])){
      const ex=x+k*(turn===0?3:2)
      g.rect(dc[3],ex-1,-7,2,2);g.dot('fff7bc',ex,-7)
    }
  }
  g.line(h[0],-8,-4,-6,-6,-5,-9)
  g.line(h[4],-8,-6,-7,-9)
  g.line(ink, -8,-1,-3,0,5,0,9,-2)
}
export function kite(g,x,y,r,c){
  g.poly(c[1],x-r,y,x,y-r-1,x+r,y,x,y+r+1)
  g.line(c[4],x-r,y,x,y-r-1,x+r,y)
  g.line(c[2],x-r,y,x,y+r+1,x+r,y)
  g.rect(c[3],x,y-r+1,1,r*2-1)
  g.dot('fff8cd',x,y)
}
export function head(g,pal,turn,back,blink){
  const [a,b,h,s,t]=pal
  if(t==='hood')return hood(g,h,au,turn,back,blink)
  const x=turn===2?4:turn*2, w=turn===2?4:6
  if(t==='doctor'||t==='apron'||t==='glasses') {
    g.oval(h[0],-4,-13,4,4);g.oval(h[2],-5,-14,3,2);g.line(h[3],-7,-14,-6,-16,-4,-16)
    g.line(b[3],-8,-12,-5,-13,-2,-12)
  }
  g.oval(h[0],0,-8,8,7)
  g.poly(h[2], -8,-9,-6,-14,-2,-15,4,-14,7,-11,4,-9,-3,-7,-7,-5)
  g.line(h[3],-7,-11,-5,-13,-3,-13,-1,-14,3,-14)
  g.line(h[1],-7,-8,-4,-11,1,-12)
  g.line(h[3],-8,-8,-6,-10,-4,-10)
  if(!back){
    g.poly(s[1],x-w,-9,x+w,-10,x+w,-3,x+2,0,x-2,0,x-w,-3)
    g.poly(s[3],x-w+1,-8,x+2,-9,x+w-1,-7,x+w-1,-4,x+1,-1,x-3,-2,x-w+1,-4)
    g.line(s[4],x-w+1,-6,x-w+1,-5,x-w+2,-4)
    g.line(s[2],x-w+1,-8,x-2,-8,x+1,-10,x+w-1,-9)
    g.oval(s[2],x-w-1,-5,1,1)
    if(turn)g.line(s[4],x+turn,-5,x+turn+1,-4)
    if(t==='angler'||t==='hunter'||t==='wizard'||t==='forge'||t==='smith'||t==='inn'||t==='chain'){
      const d=t==='wizard'?6:(t==='inn'||t==='smith'?1:3)
      g.poly(h[1],x-w,-5,x-w+2,-3,x,-4,x+w-1,-3,x+w,-5,x+w,-1,x+1,d,x-2,d-1,x-w,-1)
      g.line(h[3],x-w,-4,x-w+1,0,x-1,d-1)
      g.line(h[2],x-1,-1,x,d,x+2,d-2)
      g.line(h[4],x-3,-3,x,-4,x+2,-3)
      g.line(ink,x-1,-2,x+1,-2)
    }else {
      g.line(s[0],x-1,-2,x+1,-2)
      g.line(s[2],x-4,-4,x-3,-4)
      g.dot(s[4],x,-4)
    }
    for(const side of (turn===2?[0]:[-1,1])){
      const ex=x+side*3
      if(['glasses','chain','doctor'].includes(t)){
        g.oval(au[1],ex,-6,2,2);g.oval(iv[3],ex,-6,1,1)
        g.line(au[1],x-1,-6,x+1,-6)
      }
      g.rect(ink,ex,-6,blink?2:1,blink?1:2)
      g.line(h[0],ex-1,-8,ex+1,-8)
    }
    g.poly(h[1],x-w-1,-5,x-w-1,-12,x+4,-12,x,-9,x-3,-8,x-2,-10,x-w+2,-9)
    g.line(h[3],x-w,-10,x-2,-12,x+1,-12)
    if(t==='hunter')g.line(s[0],x-3,-9,x-4,-4)
  }else{
    g.line(h[1],-6,-5,-5,-2,-2,-3,3,-1,6,-4)
    g.line(h[3],-6,-7,-5,-5,-3,-4)
    if(turn)g.oval(s[2],6,-5,1,1)
  }
  switch(t){
    case 'flowers':
    case 'angler':
      g.oval(au[1],0,-11,12,3);g.oval(au[3],-1,-12,11,2)
      g.oval(au[2],0,-14,7,4);g.oval(au[4],-1,-15,6,3)
      g.line(au[1],-8,-12,-5,-10,4,-10,7,-12)
      g.line(b[2],-7,-13,-4,-12,3,-12,7,-13)
      if(t==='flowers'){
        g.line(p.moss[3],-8,-12,-9,-15,-7,-13)
        g.oval(b[2],-6,-12,2,2);g.line(b[4],-8,-12,-6,-14,-5,-14);g.dot(au[4],-6,-12)
      }
      break
    case 'wizard':
      g.poly(a[1],-13,-10,-8,-13,-3,-22,4,-20,8,-12,12,-10,6,-9,-4,-9)
      g.poly(a[2],-10,-11,-6,-14,-3,-22,1,-20,-2,-14,3,-12)
      g.line(a[3],-9,-12,-5,-16,-3,-21)
      g.line(au[2],-7,-14,-2,-13,7,-14)
      kite(g,2,-13,1,au);break
    case 'guard':
      g.poly(fe[1],-8,-5,-8,-12,-4,-17,4,-17,8,-13,8,-9,0,-10,-5,-8)
      g.poly(fe[3],-8,-11,-4,-16,0,-16,-2,-12)
      g.line(au[3],-7,-9,-4,-10,8,-10);kite(g,x,-12,2,au);break
    case 'hunter':
      g.line(h[1],-6,-12,-8,-15,-3,-14);g.line(h[3],-6,-13,-2,-15,4,-15)
      g.line(h[3],-7,-7,-7,-4,-6,-3)
      break
    case 'apron':case 'glasses':case 'doctor':
      g.line(b[3],-7,-10,-6,-13,-3,-14,3,-14,6,-12)
      g.dot(au[4],-6,-4);break
    case 'forge':case 'smith':
      g.line(le[3],-7,-10,6,-11)
      for(const k of [-3,3]){
        g.oval(fe[0],k,-11,2,2);g.oval(au[2],k,-11,1,1);g.dot(au[4],k-1,-12)
      }
      break
  }
}

export function blade(g,x,y,angle,weapon){
  const u=cos(angle),v=sin(angle)
  function xy(...pairs){const out=[];for(let i=0;i<pairs.length;i+=2){
    const a=pairs[i],b=pairs[i+1];out.push(x+a*u-b*v,y+a*v+b*u)
  }return out}
  function l(c,...q){g.line(c,...xy(...q))}
  function m(c,...q){g.poly(c,...xy(...q))}
  const melee=['sword','dagger','spear'].includes(weapon)
  m(ink,-4,-1,5,-1,5,1,-4,1);l(le[3],-4,0,5,0)
  if(melee){
    const len=weapon==='dagger'?10:weapon==='spear'?20:17
    const h=weapon==='spear'?14:4
    if(weapon==='spear'){
      m(ink,-11,-1,h,-1,h,1,-11,1);l(le[3],-11,0,h,0);l(red[3],12,1,7,4,4,3)
    }else{
      l(ink,4,-4,3,0,4,4);l(au[3],3,-4,2,0,3,4);l(au[4],3,-4,3,-2)
    }
    m(ink,h,-2,len-4,-2,len+1,0,len-4,2,h,2)
    m(fe[2],h,-1,len-4,-1,len,0,len-4,1,h,1)
    l('fff9dd',h,-1,len-4,-1,len,0);l(fe[3],h,0,len-3,0)
    l(au[3],h,0,h+2,0)
  }else if(weapon==='bow'){
    l(iv[1],1,-11,-5,0,1,11);l(le[1],1,-11,5,-7,6,0,5,7,1,11)
    l(au[3],1,-10,4,-7,5,0,4,7,1,10);l(iv[4],-6,0,17,0);l(fe[4],15,-1,18,0,15,1)
  }else if(weapon==='staff'){
    m(ink,-10,-1,13,-1,13,1,-10,1);l(au[2],-10,0,14,0)
    l(au[4],14,-4,10,0,14,4);kite(g,...xy(15,0),3,p.sky)
  }else{
    m(ink,-5,-1,12,-1,12,1,-5,1);l(le[3],-5,0,12,0)
    if(weapon==='pick'){
      l(ink,9,-7,12,-4,12,4,9,7);l(fe[3],9,-6,11,-4,11,4,9,6)
    }else{
      m(ink,8,-5,13,-5,14,-3,14,5,8,5)
      m(fe[2],9,-4,12,-4,13,-2,13,4,9,4);l(fe[4],9,-4,12,-4,13,-3);l(au[2],9,1,13,1)
    }
  }
}
export function person(id,dir,state,i,n,weapon='sword',dining=''){
  const narrow=id!=='hero'&&['idle','walk'].includes(state)
  const w=narrow?48:80,H=narrow?52:72,ox=w/2,oy=narrow?44:50
  const g=new Canvas(w,H),pal=wardrobe(id),[a,b,h,s,t]=pal
  const side=dir>4?-1:1,q=dir>4?8-dir:dir,turn=q>2?4-q:q,back=q>2
  const vx=sin(q*PI/4),vy=cos(q*PI/4),u=i/n,pace=cos(tau*u),stride=1-4*Math.min(u,1-u)
  const isMove=['walk','run'].includes(state),dash=state==='dodge',hit=state==='hurt',attack=['attack','gather'].includes(state),jump=state==='jump',dead=state==='death',guard=state==='guard'
  const k=attack?[0,0,.15,.69,1,.96,.77,.36][i]:0
  const death=dead?i/(n-1):0,duck=dash?sin(u*PI):0,ride=jump?sin(u*PI):0
  const lean=R(vx*(k*4+duck*5+Number(isMove)*1.5-Number(hit)*2-death*4))
  const bob=(isMove&&i%4===2?-1:0)+R(duck*9+death*16+k*2+Number(hit)*i)
  const hooded=t==='hood',big=['hunter','guard','smith','forge','inn'].includes(t)
  const alt=t==='wizard'?2:big?-1:hooded?0:1
  const patron=id.startsWith('patron')
  const x=lean,y=bob-19+alt+(patron?5:0)
  const at=(dx,dy)=>g.origin(ox+dx*side,oy+dy,side)
  at(0,0)
  if(patron) {
    g.rect(le[1],-9,-18,19,12);g.line(le[3],-9,-18,9,-18)
    for(const k of [-1,1]){g.rect(le[1],k*9-1,-18,3,19);g.line(le[3],k*9-1,-18,k*9-1,0)}
  }
  const foot=(sign)=>{
    const advance=isMove?sign*stride*(state==='run'?8:6):0
    const lift=R(Math.max(0,-sign*sin(u*tau))*(state==='run'?5:3))*Number(isMove)
    const dx=R(sign*(4-turn*.86)+vx*advance+k*sign*2-duck*sign*3+sign*death*4)
    const dy=R(vy*advance*.5+vx*sign*.8-lift-ride*(sign<0?6:3)-death*2)
    const knee=dx+R(vx*(lift+ride*3+duck*3))
    g.poly(ink,x-3,y+5,x+2,y+5,knee+2,dy-5,dx+2,dy-1,dx-2,dy-1,knee-2,dy-5)
    g.poly(f[2],x-1,y+6,x+1,y+6,knee+1,dy-5,knee-1,dy-5)
    g.rect(le[0],dx-2,dy-6,5,6);g.rect(le[2],dx-1,dy-5,2,4)
    g.line(au[2],dx-2,dy-6,dx+2,dy-6)
    g.rect(ink,dx-2,dy-2,6,3)
    g.line(le[3],dx-1,dy-2,dx+1,dy-2,dx+2,dy-1)
  }
  foot(-1);foot(1);at(x,y)
  const cape=R((isMove?sin(u*tau)*2:0)-vx*(isMove?5:2)-duck*7)
  const hem=patron?7:R(12-death*10-duck*6-ride*3)
  function cloak(){
    g.poly(a[0],-6,1,5,1,9+cape,hem-1,6+cape,hem-2,1+cape,hem,-4+cape,hem-1,-8+cape,hem,-11+cape,hem-2)
    g.poly(a[1],-5,2,4,2,8+cape,hem-2,2+cape,hem-1,-4+cape,hem-3,-9+cape,hem-2)
    g.poly(a[2],-5,2,-2,3,-7+cape,hem-3,-9+cape,hem-3)
    g.line(a[3],-5,2,-7+cape,hem-4)
    g.line(au[2],-10+cape,hem-3,-8+cape,hem-1,-4+cape,hem-2,1+cape,hem-1,6+cape,hem-3,8+cape,hem-2)
    if(back){g.line(a[3],4,2,3+cape,hem-3);kite(g,0,6,2,au)}
  }
  if(!back)cloak()
  const arm=(d)=>{
    const paired=['dual','claws','fists'].includes(weapon)
    const active=(paired||d===1)&&(attack||guard)
    const sx=d*(big?8:6)
    const ex=sx+R(isMove?-stride*d*vx*4:0)
    let hx=ex,hy=7+R(isMove?d*stride*vy*2:0)
    if(dining && d===1){
      const bite=Math.max(0,Math.min(1,(1-Math.cos(u*tau))*.65))
      hx=R(9-5*bite);hy=R(7-13*bite)
      linkUtensil(g,hx,hy,dining)
    }
    if(active){hx=R(guard?9:(back&&turn===0?11:6)+k*vx*6);hy=guard?3-i:R(-2+vy*k*6+k*3)}
    if(active&&d===-1){
      const extend=guard?0:[0,.25,.62,.35,0,.45,1,.35][i]
      hx=R(-6+extend*vx*9);hy=R(4+extend*vy*5)
      if(!guard&&i===4&&weapon==='dual'){hx=-7;hy=3}
    }
    if(active&&d===1&&weapon==='shield')hx+=1
    if(active&&d===1&&weapon==='fists'&&i===4)hx+=2
    if(dead)hy=3
    g.poly(ink,sx-2,0,sx+2,0,hx+2,hy,hx-2,hy)
    g.poly(a[2],sx-2,1,sx+1,1,hx+1,hy-1,hx-2,hy-1)
    g.line(a[3],sx-2,1,hx-2,hy-1)
    if(big||hooded){
      g.oval(fe[0],sx,1,3,2);g.line(fe[3],sx-3,1,sx-2,0,sx+1,0,sx+2,1);g.line(au[3],sx-2,2,sx+2,2)
    }
    if(active){
      const angle=weapon==='dual'&&d===-1&&i===4&&!guard?2.65:angleFor(weapon,i,guard,k,Math.atan2(vy,vx),d===-1)
      if(newArms.includes(weapon))auxiliary(g,hx,hy,angle,weapon,i,guard,d===-1)
      else blade(g,hx,hy,angle,weapon)
    }
    g.oval(ink,hx,hy,2,2);g.oval(big||hooded?le[2]:s[3],hx,hy,1,1);g.line(au[3],hx-1,hy-2,hx+1,hy-2)
  }
  arm(-1)
  const dress=['apron','flowers','doctor','glasses','wizard','chain','inn'].includes(t)
  const cut=patron?7:R((dress?13:9)-death*10-duck*5)
  const breadth=big?6:5
  g.poly(a[0],-breadth,0,breadth,0,breadth-1,5,breadth+2,cut,-breadth-2,cut,-breadth+1,5)
  g.poly(a[2],-breadth,1,3,0,2,5,4,cut-1,-breadth,cut-1,-breadth+1,4)
  g.line(a[3],-4,0,-3,5,-4,cut-2)
  if(['smith','forge','apron','inn','doctor','flowers'].includes(t)){
    const apron=['smith','forge'].includes(t)?le:iv
    g.poly(apron[2],-3,0,2,0,3,cut-2,-4,cut-2)
    g.line(apron[3],-2,1,-3,cut-3);g.line(apron[1],0,4,1,cut-3)
  }
  g.line(ink,-5,5,4,5);g.line(le[2],-5,4,5,4);g.rect(au[3],0,4,2,2)
  if(!back&&t==='chain'){g.line(au[3],-6,-1,0,4,6,-1);kite(g,0,3,2,au)}
  if(back){arm(1);cloak()}
  if(hooded){
    const fray=-12-R(duck*2+Number(isMove)*2),flutter=R(sin(u*tau)*1.5)
    g.poly(b[0],-3,-2,-8,-3,fray,-4+flutter,fray-4,flutter,fray,flutter,fray,flutter+2,-8,-1,-4,0)
    g.line(b[3],-6,-3,-9,-4,fray,-4+flutter,fray-3,-1+flutter)
    g.line(b[2],-5,-2,-10,-2,fray-2,flutter)
  }
  g.oval(b[0],0,-1,7,2);g.line(b[2],-7,-2,-3,0,2,0,6,-2);g.line(b[3],-5,-2,-1,-1,4,-2)
  at(x+R((duck+death)*2),y-2)
  head(g,pal,turn,back,state==='idle'&&i===3||hit||dead)
  at(x,y)
  if(hooded){
    g.poly(b[1],-7,-3,-1,-1,6,-3,6,-1,0,2,-7,0)
    g.line(b[3],-7,-3,-2,-1,2,-1,6,-3);g.line(b[2],-5,-1,2,1,6,-2)
    kite(g,back?0:-3,1,2,au)
  }
  if(!back&&attack&&['dual','claws','fists'].includes(weapon)&&i>=5)arm(-1)
  if(!back)arm(1)
  if(!back&&t==='wizard'){g.line(le[1],9,14,9,-11);g.line(au[3],10,14,10,-11);kite(g,9,-11,2,p.sky)}
  if((patron&&!dining)||id==='server'){
    const dx=patron?6:10,dy=patron?3-(i===1?3:0):4
    g.rect(fe[0],dx-2,dy-3,5,6)
    g.rect(au[2],dx-1,dy-2,3,4)
    g.line(au[3],dx+2,dy-1,dx+4,dy-1,dx+4,dy+1,dx+2,dy+1)
    g.line(iv[4],dx-2,dy-3,dx+2,dy-3)
    g.dot(iv[3],dx-1,dy-4)
  }
  if(id==='cleaner'){
    g.line(le[1],6,-7,11,13);g.line(le[3],5,-7,10,13)
    g.poly(au[2],9,10,12,10,16,16,7,16)
    g.line(au[4],9,11,8,15);g.line(le[1],8,12,13,12)
  }
  if(id==='worker0'||id==='worker1'){
    if(id==='worker0'){
      g.line(le[1],9,-8,9,14);g.line(le[3],10,-8,10,14)
      g.poly(fe[2],9,-8,15,-10,16,-4,11,-5);g.line(fe[4],15,-10,16,-4)
    }else blade(g,8,6,-1.52,'pick')
  }
  if(id==='worker2'){
    g.line(le[3],10,-11,10,15)
    for(let dx=8;dx<=12;dx+=2)g.line(fe[3],dx,-10,dx,-6,10,-5)
  }
  if(id==='worker3'){
    g.poly(fe[0],2,1,12,1,13,7,7,12,1,7)
    g.poly(fe[2],3,2,11,2,12,6,7,10,2,6)
    kite(g,7,5,3,au)
  }
  if(hit&&i===0)for(let j=0;j<g.data.length;j++)if(g.data[j])g.data[j]=0xffc798ff
  if(dead&&i>=4){
    at(0,0)
    g.poly(a[1],-18,-2,-11,-6,-2,-7,4,-5,14,-2,9,0,-13,0)
    g.line(a[3],-17,-2,-12,-5,-8,-6,-6,-4)
    g.line(au[2],-16,-1,-9,-2,-5,-1,5,-2,10,-1)
    if(hooded){
      g.line(b[2],-10,-3,-5,-2,1,-4,6,-3)
      kite(g,-4,-3,2,au)
    }
  }
  g.edge()
  return g
}

function linkUtensil(g,x,y,dining){
  if(dining==='sip'){
    g.rect(le[0],x-2,y-4,6,7);g.rect(au[2],x-1,y-3,4,5)
    g.line(iv[4],x-2,y-4,x+3,y-4);g.line(au[3],x+3,y-2,x+5,y-2,x+5,y,x+3,y)
  }else{
    g.line(fe[0],x,y,x-3,y-5);g.line(fe[4],x+1,y,x-2,y-5)
    g.oval(fe[3],x-3,y-6,2,1)
  }
}

// Equipment travels on the far shoulder. The exposed pommel or tip gives a
// weapon read before an attack even when most of the scabbard is occluded.
export function harness(id,dir){
  const g=new Canvas(80,72)
  const f=dir>4?-1:1,q=dir>4?8-dir:dir
  const profile=q===2
  const x=profile?-9:q%2?-8:-7
  g.origin(40,50,f)
  if(id==='sword'||id==='dagger'){
    const short=id==='dagger',y=short?-21:-25
    const dx=short?-3:-5
    g.line(le[1],x+dx,y-3,x+1,y+3)
    g.line(au[3],x+dx-1,y-4,x+dx+1,y-4)
    g.line(au[1],x-5,y+3,x+1,y-3)
    g.line(au[3],x-5,y+2,x+1,y-4)
    g.poly(le[0],x-1,y+1,x+1,y-1,x+10,y+9,x+8,y+10)
    g.line(le[2],x,y+2,x+8,y+10)
    g.line(au[3],x+3,y+2,x+2,y+3)
    g.dot(iv[4],x+dx-1,y-4)
  }else if(id==='bow'){
    g.line(au[1],x+2,-31,x-3,-24,x-4,-17,x-1,-9,x+4,-5)
    g.line(au[3],x+2,-31,x-4,-24,x-5,-17,x-2,-9,x+4,-5)
    g.line(iv[1],x+2,-30,x+4,-6)
    g.line(le[2],x+4,-7,x-4,-28);g.line(fe[4],x-4,-28,x-4,-31)
  }else if(id==='hammer'){
    blade(g,x+3,-17,-1.98,id)
  }else if(id==='staff'){
    blade(g,x+3,-19,-2.04,id)
  }else if(id==='spear'){
    blade(g,x+4,-17,-2.06,id)
  }else if(id==='dual'){
    auxiliary(g,x,-18,-2.16,id,0,false,false,true)
    auxiliary(g,-x,-18,-1.02,id,0,false,true,true)
  }else if(id==='shield'){
    auxiliary(g,x+3,-19,-3.07,id,0,false,false,true)
  }else if(id==='fists'||id==='claws'){
    auxiliary(g,x-1,-14,1.26,id,0,false,false,true)
  }else{
    auxiliary(g,x,-19,-2.02,id,0,false,false,true)
  }
  g.edge()
  return g
}
