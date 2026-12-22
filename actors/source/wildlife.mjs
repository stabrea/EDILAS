import {Canvas,p,ink} from './ink.mjs'
import {beast} from './beasts.mjs'
import {kite} from './people.mjs'
const {bronze:au,cream:iv,steel:fe,tea:le,lagoon:sea,moss:leaf,scarlet:fire,dusk:night,indigo:mist,peony:rose,sky:ice,pitch:ash}=p
const {round:R,sin,cos,PI}=Math
// Species, choreography family, material, trim, ornament. The combat catalog
// selects behaviors separately. Names are matched only in the presentation.
export const encounters=[
  [
    ['Green Slime','slime',leaf,sea,'buds'],
    ['Corrupted Rabbit','rabbit',fe,rose],
    ['Wild Wolf','wolf',fe,night],
    ['Corrupted Deer','deer',le,rose],
    ['Night Crawler','crawler',night,rose]
  ],[
    ['Fungal Crawler','crawler',leaf,mist,'fungus'],
    ['Spore Sprite','sprite',leaf,rose,'fungus'],
    ['Rot Wolf','wolf',night,leaf,'fungus'],
    ['Corrupted Ent','guardian',le,leaf,'thorn'],
    ['Poison Toad','toad',leaf,mist],
    ['Blighted Bear','bear',night,leaf],
    ['Mycelium Network','guardian',mist,rose,'fungus'],
    ['The Hollow','guardian',night,leaf,'hollow']
  ],[
    ['Fire Imp','sprite',fire,au,'flame'],
    ['Magma Slime','slime',fire,le,'flame'],
    ['Ash Wraith','wraith',ash,fire,'flame'],
    ['Lava Crawler','crawler',ash,fire,'flame'],
    ['Ember Wolf','wolf',le,fire,'flame'],
    ['Corrupted Phoenix','phoenix',fire,au],
    ['Molten Behemoth','golem',ash,fire,'volcano']
  ],[
    ['Drowned One','knight',sea,leaf,'kelp'],
    ['Coral Golem','golem',sea,rose,'coral'],
    ['Siren Singer','siren',sea,mist],
    ['Depth Lurker','crawler',sea,ice,'kelp'],
    ['Abyssal Jellyfish','jelly',ice,mist],
    ['Leviathan Spawn','wyrmling',ice,sea],
    ['Deep Mother','jelly',mist,sea,'hollow']
  ],[
    ['Skeleton Warrior','knight',iv,le,'skull'],
    ['Sand Wraith','wraith',au,iv,'sand'],
    ['Bone Construct','golem',iv,le,'skull'],
    ['Temporal Anomaly','sprite',iv,ice,'dial'],
    ['Mummy Lord','wraith',iv,au,'wrap'],
    ['Death Knight','knight',ash,rose,'skull'],
    ['Time Devourer','wraith',night,au,'dial']
  ],[
    ['Phase Stalker','wolf',mist,sea,'shard'],
    ['Void Wraith','wraith',mist,night,'shard'],
    ['Dimension Crawler','crawler',night,mist,'shard'],
    ['Reality Eater','guardian',night,rose,'hollow'],
    ['Echo Copy','knight',mist,sea,'mirror'],
    ['Null Being','golem',ash,ice,'hollow'],
    ['Reality Breaker','guardian',mist,ice,'mirror']
  ],[
    ['Garden Guardian','guardian',iv,leaf,'bloom'],
    ['Shepherd Sentinel','knight',iv,au,'halo'],
    ['Architect Construct','golem',iv,au,'mirror']
  ]
]
function recolor(c,kind,a,b){
  const base={
    wolf:[night,rose],knight:[fe,au],guardian:[le,leaf],golem:[night,mist],
    crawler:[night,rose],sprite:[mist,rose],wraith:[sea,rose],slime:[mist,rose]
  }[kind]
  const lookup=new Map()
  for(let i=0;i<5;i++)for(const j of [0,1]){
    lookup.set(parseInt(base[j][i]+'ff',16),parseInt((j===0?a:b)[i]+'ff',16))
  }
  for(let i=0;i<c.data.length;i++){
    const pixel=c.data[i]
    if(lookup.has(pixel)) c.data[i]=lookup.get(pixel)
  }
}
export function wildlife(row,dir,state,i,n){
  const [name,kind,a,b,trim='']=row
  const bespoke=['deer','rabbit','bear','toad','phoenix','jelly','siren','wyrmling'].includes(kind)
  const c=bespoke?new Canvas(52,56):beast(kind,dir,state,i,n)
  if(!bespoke)recolor(c,kind,a,b)
  const flip=dir>4?-1:1,back=dir===4,look=dir%4===0?0:2
  const bob=R(sin(i/n*2*PI)*2),flick=R(cos(i/n*2*PI)*2),motion=state==='walk'?bob:0
  const tell=state==='attack'?i:0,step=R(motion*.5)
  const pos=(x,y)=>c.origin(26+flip*x,46+y,flip)
  function shell(x,y,rx,ry,pal){
    c.oval(pal[0],x,y,rx,ry)
    c.oval(pal[1],x,y-1,rx-1,ry-1)
    c.oval(pal[2],x-1,y-1,rx-2,ry-2)
    c.line(pal[3],x-rx+2,y-2,x-rx+3,y-ry+3,x-2,y-ry+1,x+1,y-ry+1)
    c.line(pal[4],x-rx+4,y-ry+2,x-rx+6,y-ry+1)
  }
  function eye(x,y,k){
    c.line(ink,x-2*k,y-1,x+2*k,y+1)
    c.line(fire[3],x-k,y-1,x+k,y)
    c.dot(iv[4],x,y)
  }
  pos(0,0)
  if(kind==='rabbit'){
    const hop=motion?Math.abs(motion)*2:0
    pos(-1,-7-hop)
    c.oval(iv[2],-9,2,3,3)
    shell(-1,0,8,7,a)
    c.oval(a[1],-4,6,5,1);c.oval(a[3],5,6,3,1)
    pos(2+look,-13-hop-tell)
    for(const k of [-1,1]){
      const x=k*(7+flick),y=-16+2*k
      c.poly(a[1],k*1,-3,x-3,y+3,x,y,x+2,y+3,k*6,-3)
      c.line(a[3],k*2,-5,x-2,y+3,x,y)
      c.line(b[3],k*4,-6,x,y+3,x,y+6)
    }
    shell(0,0,7,6,a)
    if(!back){
      c.oval(iv[2],look,3,3,2)
      c.dot(ink,look,2)
      for(const k of [-1,1])eye(look+3*k,0,-k)
    }
    kite(c,-5,5,1,b)
  }
  if(kind==='deer'||kind==='bear'){
    const large=kind==='bear'
    for(const k of [-1,1])for(const z of [-1,1]){
      const x=8*k+z*2+k*z*motion,dy=Math.min(0,k*z*motion),w=large?3:1
      c.poly(a[0],8*k-w-1,-13,8*k+w+1,-13,x+w,dy,x-w,dy)
      c.line(a[2],8*k-w,-11,x-w,dy-3)
      c.line(b[3],x-w,dy-3,x+w,dy-3)
      if(large)c.line(iv[3],x-w,dy,x-w+3,dy)
    }
    pos(0,-15-step)
    shell(-2,0,large?16:12,large?10:6,a)
    for(let j=0;j<5;j++)c.dot(b[3],-11+j*3,-1-(j%2)*2)
    if(!large){
      c.poly(a[1],-11,-2,-18,-7,-15,-1,-11,1)
      c.poly(a[2],1,0,4,-9,10,-9,8,1)
      c.line(a[4],3,-5,4,-9,7,-11)
    }else{
      c.line(b[3],-10,-3,-13,-8,-9,-7,-8,-15,-5,-13)
      c.oval(b[2],-9,-13,4,2);c.line(b[4],-12,-14,-8,-15,-6,-14)
    }
    pos(6+look,-22+step+tell)
    for(const k of [-1,1]){
      if(large){
        c.oval(a[0],k*7,-7,4,4);c.oval(b[2],k*7,-7,2,2)
      }else{
        c.poly(a[0],k*2,-4,k*10,-8,k*9,-4,k*3,-1)
        c.line(b[3],k*5,-5,k*8,-6)
        c.line(iv[1],k*3,-5,k*5,-10,k*9,-11,k*12,-17)
        c.line(iv[3],k*2,-5,k*4,-10,k*8,-12,k*11,-17)
        c.line(iv[4],k*5,-11,k*4,-16,k*2,-18)
        c.line(iv[2],k*9,-12,k*9,-16,k*8,-18)
        c.dot(b[4],k*12,-18)
      }
    }
    shell(0,0,large?10:7,large?8:6,a)
    if(!back){
      c.oval(b[1],look,4,large?6:4,4)
      c.oval(ink,look+1,3,2,1);c.line(ink,look,4,look,6)
      for(const k of [-1,1])eye(look+4*k,0,-k)
      if(large){c.rect(ink,-3,5,8,2+tell);c.rect(iv[3],-2,5,1,3);c.rect(iv[3],3,5,1,3)}
      else kite(c,0,-4,2,b)
    }
  }
  if(kind==='toad'){
    pos(0,-8-Math.abs(motion)*2)
    for(const k of [-1,1]){
      shell(k*10,2,6,5,a);c.line(a[3],k*8,4,k*14,7,k*17,6)
    }
    shell(0,-1,13,9,a)
    c.oval(b[2],0,3,9,4+tell);c.line(b[3],-6,5,1,6,6,5)
    for(const k of [-1,1]){
      c.oval(a[1],k*7,-8,5,5);c.oval(b[3],k*7,-9,3,3)
      if(!back){c.oval(ink,k*7+look,-9,2,2);eye(k*7+look,-8,-k)}
    }
    c.line(ink,-9,0,1,1,9,0)
    if(tell&&!back)c.line(rose[3],0,1,tell*3,5,tell*5,3)
  }
  if(kind==='phoenix'){
    pos(0,-19+bob)
    for(let j=-2;j<=2;j++){
      c.poly(a[1],j*2,0,j*4+flick,4,j*4+flick,16-Math.abs(j)*3,j*3,11)
      c.line(a[3],j*3,3,j*4+flick,13-Math.abs(j)*3)
    }
    for(const k of [-1,1])for(let j=0;j<5;j++){
      const peak=-14+flick*3+j*3,edge=21-j*2
      c.poly(a[1],k*2,-2,k*edge,peak,k*(edge-2),peak+6,k*3,6)
      c.line(a[3],k*2,-2,k*edge,peak,k*(edge-1),peak+3)
      c.line(b[3],k*5,0,k*(edge-4),peak+3)
    }
    shell(0,1,6,7,a);kite(c,0,3,2,b)
    c.poly(a[2],look-5,-5,-8,-14,0,-12,2,-17-tell,5,-9,9,-7,5,0)
    c.line(b[4],-5,-11,0,-9,2,-14)
    if(!back){
      c.poly(b[3],look-1,-6,look+6,-5,look+2,-1)
      eye(look-2,-6,1)
    }
  }
  if(kind==='jelly'){
    pos(0,-20+bob)
    for(let j=-2;j<=2;j++){
      const x=j*4,dy=14-Math.abs(j)*2
      c.line(b[1],x,0,x+flick,6,x-flick,dy,x+1,dy+3)
      c.line(b[3],x+1,0,x+1+flick,6,x+1-flick,dy)
      c.dot(b[4],x+1,dy+3)
    }
    shell(0,0,13+tell,10,a)
    c.line(b[3],-12,3,-6,6,-2,4,3,6,7,4,11,6)
    for(const k of [-1,1]){c.oval(b[3],k*6,-2,2,2);c.dot(iv[4],k*6,-3)}
    kite(c,look,0,3,b)
  }
  if(kind==='siren'){
    pos(0,-18+bob)
    c.poly(a[1],-5,3,5,3,8,11,13+flick,5,16+flick,8,13+flick,14,6,16,0,13,-5,9)
    c.line(a[3],-5,5,-2,11,5,14,10,12)
    for(const k of [-1,1]){
      c.poly(b[1],k*4,0,k*12,-11,k*9,-2,k*16,1,k*10,5,k*12,9,k*2,6)
      c.line(b[3],k*7,0,k*12,-8,k*11,-4)
      c.line(a[3],k*2,1,k*9,4,k*13,-tell)
    }
    shell(0,-6,8,8,b);c.oval(a[3],look,-4,6,5)
    if(!back){
      for(const k of [-1,1])eye(look+k*3,-5,-k)
      c.oval(ink,look,-2,1,1+tell)
    }
    kite(c,0,-10,2,au);kite(c,0,3,3,sea)
  }
  if(kind==='wyrmling'){
    pos(0,-13+step)
    c.poly(a[1],2,-11,-10,-8,-16,-3,-20,-13,-21,-4,-18,4,-9,9,5,11,13,5)
    c.line(a[3],0,6,-13,2,-18,-3,-20,-10)
    for(let j=0;j<5;j++){
      const x=-12+j*4,y=-6-j
      c.poly(b[2],x,y,x-3,y-8+flick,x+5,y)
      c.line(b[4],x-3,y-7+flick,x+3,y)
    }
    shell(7+look,-5,10,8,a)
    c.oval(ink,10+look,-2,7,2+tell)
    for(const x of [5,10,14])c.poly(iv[3],x,-4,x+2,-4,x+1,-1)
    if(!back)eye(8+look,-8,1)
  }
  pos(0,0)
  ornament(c,kind,trim,b,bob,look,tell)
  if(state==='hurt'&&i===0)for(let j=0;j<c.data.length;j++)if(c.data[j])c.data[j]=0xffc798ff
  if(bespoke)c.edge()
  return c
}

function ornament(c,kind,key,b,bob,look,tell){
  const anchor={wolf:[-5,-17],slime:[-3,-18],sprite:[0,-28+bob],crawler:[-3,-21],wraith:[0,-24+bob],golem:[0,-29],guardian:[0,-28],knight:[0,-29],jelly:[0,-20+bob]}
  const [x,y]=anchor[kind]||[0,0]
  switch(key){
    case 'buds':
      c.line(leaf[2],x,y,x+2,y-6,x+6,y-8)
      c.oval(leaf[3],x+5,y-7,3,1);c.oval(leaf[4],x-1,y-5,2,1)
      break
    case 'fungus':
      for(const k of [-1,1]){
        c.line(iv[2],x+k*3,y+1,x+k*4,y-4)
        c.oval(b[1],x+k*4,y-4,4,2);c.oval(b[3],x+k*4,y-5,3,1)
        c.dot(iv[4],x+k*4-1,y-5)
      }
      break
    case 'thorn':
    case 'kelp':
      for(const k of [-1,1]){
        c.line(b[2],k*10,y+10,k*15,y+1,k*12,y-3,k*19,y-6)
        c.line(b[4],k*14,y+3,k*20,y-2)
        c.line(b[3],k*14,y+4,k*17,y+4,k*19,y+1)
      }
      break
    case 'coral':
    case 'volcano':
      for(const k of [-1,1]){
        c.poly(b[2],k*6,y+6,k*13,y-7,k*14,y,k*20,y-3,k*17,y+3,k*21,y+8,k*12,y+4)
        c.line(b[4],k*9,y+3,k*13,y-6,k*14,y+2,k*19,y-2)
        c.dot(b[4],k*13,y-8)
      }
      break
    case 'flame':
      for(const k of [-1,0,1]){
        const dx=x+k*5,dy=y+Math.abs(k)*3
        c.poly(fire[2],dx-4,dy+2,dx-3,dy-4,dx-1,dy-2,dx+1,dy-9+bob,dx+3,dy+2)
        c.line(au[4],dx-1,dy-3,dx,dy,dx+1,dy-4)
        c.dot(au[3],dx+3,dy-10+bob)
      }
      break
    case 'hollow':
      c.oval(ink,x,y+2,7,6)
      c.oval(b[2],x,y+2,6,5);c.oval(ink,x,y+2,5,4)
      c.line(b[4],x-4,y+2,x-2,y,x,y+1,x+3,y-1)
      c.oval(b[3],x+look,y+2,1,2)
      for(const k of [-1,1])c.line(b[3],k*9,y+5,k*13,y-3,k*20,y-9,k*18,y+2)
      break
    case 'skull':
      c.oval(iv[2],look,y+1,6,5);c.oval(iv[3],look-1,y,5,4)
      c.rect(iv[2],look-3,y+5,7,2);c.dot(ink,look,y+3)
      for(const k of [-1,1]){
        c.oval(ink,look+k*3,y+1,2,1);c.dot(fire[3],look+k*3,y+1)
        c.line(iv[0],look+k,y+6,look+k,y+7)
      }
      break
    case 'sand':
    case 'wrap':
      for(const k of [-1,1]){
        c.line(iv[2],x+k*4,y+8,x+k*13,y+14,x+k*18,y+11+bob)
        c.line(iv[4],x+k*4,y+7,x+k*13,y+13,x+k*16,y+11+bob)
      }
      if(key==='wrap')for(let j=0;j<3;j++){
        c.line(iv[1],x-6,y-4+j*3,x+6,y-6+j*2);c.line(iv[3],x-6,y-3+j*3,x+6,y-5+j*2)
      }
      break
    case 'dial':
      c.oval(au[2],0,y+1,9,9);c.oval(ink,0,y+1,8,8)
      for(let i=0;i<12;i++)c.dot(au[4],7*sin(i*PI/6),y+1+7*cos(i*PI/6))
      c.line(iv[3],-3,y-3,0,y+1,5*cos(bob),y+1+5*sin(bob))
      kite(c,0,y+1,1,b)
      break
    case 'shard':
      for(const k of [-1,1]){
        kite(c,k*15,y+2+bob,3,b);kite(c,k*19,y+9-bob,1,mist)
        c.line(b[2],k*13,y+2+bob,k*7,y+5)
      }
      break
    case 'mirror':
    case 'halo':
    case 'bloom':
      for(const k of [-1,1]){
        c.poly(b[1],k*7,y+5,k*19,y-8,k*19,y-2,k*12,y+7)
        c.line(b[4],k*8,y+4,k*19,y-8,k*16,y)
        if(key==='bloom')for(let j=0;j<3;j++)c.oval(rose[3],k*(12+j*3),y-j*3,2,2)
      }
      if(key==='halo'){c.oval(au[4],0,y-8,10,2);c.oval(au[1],0,y-8,8,1)}
      if(key==='mirror')kite(c,look,y+2,5,b)
      break
  }
}
