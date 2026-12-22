import {Canvas,p,ink,wardrobe,costumes} from './ink.mjs'
import {kite} from './people.mjs'
const {bronze:au,cream:iv,steel:fe,tea:le,lagoon:sea,moss:leaf,scarlet:fire,dusk:night}=p
const extras={
  spirit:[sea,iv,sea,sea,'spirit'],
  green:[leaf,au,leaf,p.skin3,'green'],
  harbor:[p.sky,sea,le,p.skin2,'mask'],
  seer:[iv,p.indigo,fe,p.skin3,'veil'],
  herald:[iv,au,au,fe,'crown'],
  grandmother:[p.sky,iv,iv,p.skin2,'grandmother']
}
function star(c,x,y){
  c.line(au[2],x,y-2,x,y+2);c.line(au[3],x-1,y,x+1,y);c.dot(iv[4],x,y)
}
function flower(c,x,y,h){
  for(const [dx,dy] of [[1,-3],[-3,-1],[-2,2],[2,2],[3,-1]]){
    c.oval(h[0],x+dx,y+dy,2,2);c.oval(h[2],x+dx,y+dy-1,2,1);c.dot(h[4],x+dx-1,y+dy-1)
  }
  c.oval(au[1],x,y,2,2);c.oval(au[4],x,y-1,1,1)
}
function portrait(id){
  const c=new Canvas(64,64),[a,b,h,s,t]=extras[id]||wardrobe(id)
  const grizzled=['hunter','forge','smith','inn','chain','wizard'].includes(t)
  const stern=['hunter','forge','guard','smith'].includes(t)
  const mature=['chain','hunter','grandmother','wizard'].includes(t)
  const gentle=['apron','flowers','glasses','green','doctor','grandmother','veil'].includes(t)
  const wide=['smith','inn','chain','guard','hunter','forge'].includes(t)
  const long=['green','flowers','glasses','grandmother','veil','wizard'].includes(t)
  const hairKnot=['apron','glasses','doctor','grandmother'].includes(t)
  // A soft halo and a recurring compass shape, seen through amber glass.
  c.rect('161529',0,0,64,64)
  for(let y=3;y<=60;y++)for(let x=3;x<=60;x++){
    const dist=Math.hypot(x-30,y-26)
    const col=['524054','47394c','3a3047','322943','2c243a','261e34','211b30']
    const i=Math.floor((dist+((x+y)%2))/6)
    c.dot(col[Math.min(i,6)],x,y)
  }
  c.line(au[1],3,32,32,3,60,32,32,60,3,32)
  c.line('795344',4,28,28,4,36,4,59,28,59,36,36,59,28,59,4,36,4,28)
  for(const [x,y] of [[11,18],[51,10],[55,38],[7,43]])star(c,x,y)
  c.origin(30,30)
  if(long||t==='hood'||t==='crown'||t==='spirit'){
    c.poly(ink,-17,-7,-12,-18,4,-19,16,-9,18,6,21,18,25,24,-25,24,-19,14)
    c.poly(h[0],-16,-8,-5,-15,13,-10,17,14,20,21,-21,21,-17,12)
    c.line(h[2],-16,-3,-17,9,-19,15,-18,19)
    c.line(h[1],12,-5,15,10,18,14,18,18)
  }
  // Shoulders, facing right. Raised collar and an offset brooch.
  const w=wide?26:22
  c.poly(ink,-w-5,34,-w-3,26,-w+1,20,-10,14,-8,8,8,8,12,15,w-2,19,w+4,26,w+6,34)
  c.poly(a[1],-w-4,34,-w-2,26,-w+2,20,-8,15,12,16,w-3,20,w+3,26,w+5,34)
  c.poly(a[2],-w-2,32,-w+1,23,-w+7,20,-11,18,3,29,12,32)
  c.poly(a[3],-w+1,28,-w+4,22,-14,19,-8,22,-16,23)
  c.line(a[4],-w,24,-w+4,21,-12,18)
  c.poly(s[0],-8,6,8,6,10,17,5,24,-6,17)
  c.poly(s[2],-6,7,-1,11,6,16,5,20,-6,15)
  if(stern){
    c.poly(ink,-29,33,-25,20,-17,16,-10,18,-5,26,-11,34)
    c.poly(fe[1],-27,33,-24,21,-16,17,-10,20,-6,26,-12,33)
    c.poly(fe[3],-25,27,-23,21,-16,18,-12,20,-18,21)
    c.line(fe[4],-24,23,-20,20,-16,19)
    c.line(au[3],-23,29,-11,25,-8,25)
    c.line(au[1],-23,30,-11,26,-8,26)
    for(const x of [-20,-16,-12])c.dot(au[4],x,26)
  }
  c.poly(ink,-13,10,-4,14,5,20,13,13,17,15,16,21,5,28,-11,20)
  c.poly(b[1],-12,12,-4,16,5,21,14,14,16,16,15,21,5,26,-10,20)
  c.line(b[3],-11,14,-5,16,5,23,14,16)
  c.line(b[2],-10,19,4,25,13,20)
  kite(c,4,26,3,au)
  if(t==='chain')for(const k of [-1,1])for(let i=0;i<6;i++)c.oval(au[i%2?4:2],4+k*(19-i*3),21+i*2,1,1)
  if(t==='hood'||t==='spirit'||t==='crown'){
    c.poly(ink,-20,9,-18,-10,-13,-17,0,-23,12,-20,20,-9,21,1,16,13,4,19,-12,15)
    c.poly(h[1],-19,8,-17,-9,-12,-16,0,-22,11,-19,19,-9,20,2,15,12,4,17,-11,14)
    c.poly(h[2],-19,5,-16,-10,-11,-16,0,-22,11,-19,16,-12,4,-12,-11,8)
    c.poly(h[3],-15,-9,-12,-15,0,-21,11,-18,13,-14,7,-15,-7,-11)
    c.line(h[4],-16,-10,-12,-16,0,-22,10,-19)
    c.poly(ink,-11,9,-10,1,-6,-6,7,-15,16,-8,19,1,15,11,6,17,-4,15)
    c.poly(night[1],-9,10,-4,2,5,-1,17,-3,16,8,10,13,2,15)
    c.line(h[4],-15,8,-12,-2,-6,-9,7,-17,16,-10)
    c.line(au[3],-12,10,-11,1,-6,-7,7,-16,17,-8,19,-2)
    c.line(h[0],-18,6,-17,-1,-12,-6)
    c.line(h[3],-18,10,-13,12,-10,9)
    for(const x of [0,12]){
      c.oval(au[1],x,2,3,2);c.oval(au[3],x,1,2,2);c.rect(iv[4],x-1,-1,2,4)
    }
    c.line(ink,-6,8,5,9,16,6);c.line(night[2],-3,10,7,10,13,8)
    if(t==='crown'){
      c.poly(au[2],-10,-11,-11,-23,-3,-17,4,-27,10,-18,19,-24,16,-11,5,-7)
      c.line(au[4],-10,-17,-11,-23,-3,-17,4,-27,10,-18,19,-24,16,-11)
      kite(c,4,-14,5,iv)
      c.poly(au[1],-7,4,5,8,17,4,11,14,6,17,-2,13)
      c.line(au[4],-7,4,5,8,17,4);kite(c,5,10,2,iv)
    }
    if(t==='spirit'){
      c.line(sea[4],-17,10,-22,3,-21,-11,-14,-14,-16,-23)
      c.line(sea[4],17,8,24,1,22,-14,19,-19,22,-25)
      star(c,-18,-19);star(c,17,-16)
    }
    c.poly(b[0],-17,8,0,13,9,14,18,10,16,17,7,22,-7,19,-15,17)
    c.line(b[3],-16,9,-4,13,7,15,16,12)
    c.line(b[2],-13,13,0,16,8,17,14,15)
    kite(c,-10,17,5,au)
  }else{
    if(hairKnot){
      c.oval(ink,-9,-15,10,9);c.oval(h[1],-9,-15,9,8);c.oval(h[2],-11,-18,6,4)
      c.line(h[3],-16,-18,-13,-21,-8,-22);c.line(h[4],-15,-20,-12,-21)
      c.line(h[0],-15,-15,-9,-17,-5,-20)
    }
    c.oval(ink,0,-3,17,17);c.oval(h[1],-1,-4,16,15)
    const jaw=wide?13:10
    c.poly(ink,-12,-10,14,-13,17,-3,15,8,jaw,14,6,17,-3,15,-11,8)
    c.poly(s[1],-11,-9,13,-12,16,-3,14,8,jaw-1,13,6,16,-3,14,-10,7)
    c.poly(s[2],-9,-8,11,-10,14,-4,12,7,jaw-2,12,6,15,-2,12,-8,7)
    c.poly(s[3],-8,-5,8,-9,11,-4,8,1,10,6,7,10,4,13,-3,10,-6,6)
    c.poly(s[4],-5,-4,-2,-9,4,-9,2,-6,-1,-4)
    c.oval(s[1],-11,3,3,4);c.line(s[3],-13,4,-13,1,-10,1,-9,4)
    c.line(s[0],-12,3,-11,3,-11,5)
    if(gentle)kite(c,-11,8,2,au)
    for(const [x,sign] of [[-2,-1],[11,1]]){
      const y=1
      const lid=stern?(sign===1?-1:1):0
      c.line(s[1],x-4,y-2,x-2,y-3,x+2,y-3,x+3,y-2)
      c.oval(iv[3],x,y,3,gentle?2:1)
      c.oval(ink,x+1,y,1,gentle?2:1);c.dot(a[3],x+1,y+1)
      c.line(ink,x-3,y-1-lid,x-1,y-2,x+2,y-2,x+3,y-1+lid)
      c.dot(iv[4],x,y-1)
      c.line(h[0],x-4,y-4-lid,x-1,y-5,x+3,y-4+lid)
      if(wide)c.line(h[1],x-3,y-5-lid,x+1,y-6,x+3,y-5+lid)
      if(mature)c.line(s[1],x-3,y+3,x,y+4,x+2,y+3)
      if(gentle){
        c.line(ink,x+sign*2,y-2,x+sign*4,y-2)
        c.line(s[2],x-2,y+4,x+1,y+4)
        c.dot(s[4],x-1,y+3)
      }
    }
    c.line(s[1],6,0,7,3,9,5,6,6);c.line(s[4],5,2,5,5,7,5)
    c.line(s[0],1,9,6,10,10,stern?10:9);c.line(s[4],4,11,7,11)
    if(!stern)c.dot(s[0],0,8)
    if(mature)c.line(s[1],-1,7,-3,9,-3,11)
    if(grizzled){
      const length=t==='wizard'?15:t==='chain'?7:t==='smith'||t==='inn'?2:5
      c.poly(h[0],-10,3,-6,6,-1,8,4,7,11,8,14,5,14,11,10,14+length,4,16+length,-4,12+length,-8,11)
      c.poly(h[1],-9,4,-4,8,3,10,11,9,13,7,11,12,6,14+length,-2,12+length,-6,10)
      c.line(h[3],-8,6,-6,10,-2,12+length,0,10+length)
      c.line(h[2],-3,10,2,13+length,7,11+length,9,9+length)
      c.line(h[3],2,13,4,13+length,6,15)
      c.poly(h[2],-4,10,2,7,7,7,13,9,11,11,6,9,1,11)
      c.line(h[4],-4,10,2,7,5,7);c.line(h[3],7,7,11,8,13,10)
      c.line(ink,1,10,6,10,10,stern?11:9)
    }
    // A sculpted sweep of hair cut around the eyes.
    c.poly(h[1],-15,0,-15,-11,-10,-17,-2,-19,9,-17,15,-11,17,-7,11,-9,7,-12,2,-7,-3,-6,-1,-8,-8,-5,-10,3)
    c.poly(h[2],-14,-6,-12,-13,-7,-17,3,-18,11,-15,6,-15,0,-12,-6,-9,-5,-12)
    c.line(h[3],-14,-9,-11,-14,-5,-17,2,-18,6,-17)
    c.line(h[4],-11,-15,-6,-17,-2,-17)
    c.line(h[3],-10,-8,-5,-12,2,-13,6,-16)
    c.line(h[0],-14,-3,-11,-6,-8,-6,-10,-1)
    if(long){
      c.poly(h[1],-10,-5,-7,-4,-8,3,-6,9,-8,14,-11,10)
      c.line(h[3],-10,-3,-9,4,-8,8,-10,11)
      c.line(h[3],13,-10,16,-6,16,1,18,7,17,11)
    }
    if(t==='hunter'||t==='forge'){
      c.line(s[0],-5,-6,-4,-2,-3,4,-1,6);c.dot(s[4],-2,6)
      c.line(h[3],-15,-11,-17,-18,-10,-16,-8,-20,-4,-18)
      c.line(h[0],-5,-3,-2,-4,1,-3)
      if(t==='forge')c.line(ink,-4,0,0,1,3,0)
    }
    if(t==='flowers'||t==='angler'){
      c.poly(au[1],-26,-6,-22,-11,-15,-14,-9,-23,6,-24,15,-15,24,-13,28,-9,23,-7,5,-6,-12,-5)
      c.poly(au[3],-24,-8,-18,-12,-15,-13,11,-14,22,-12,26,-10,17,-11,8,-10,-8,-7)
      c.poly(au[2],-16,-11,-10,-22,4,-23,11,-20,15,-13,6,-12)
      c.poly(au[4],-14,-14,-10,-21,4,-22,9,-20,0,-18,-3,-15)
      c.line(b[1],-15,-13,-6,-12,5,-13,14,-15)
      c.line(b[3],-15,-14,-7,-13,6,-14,14,-16)
      c.line(au[4],-20,-10,-12,-10,-3,-12)
      if(t==='flowers'){flower(c,-15,-11,b);flower(c,-21,-8,iv)}
    }
    if(hairKnot){
      c.line(b[1],-16,-4,-12,-12,-8,-15,1,-19,8,-18)
      c.line(b[3],-17,-5,-13,-12,-9,-15,0,-20,6,-19)
      kite(c,-14,-10,2,au)
    }
    if(t==='wizard'){
      c.poly(a[0],-26,-8,-16,-15,-9,-25,-5,-30,7,-25,14,-16,26,-12,14,-9,4,-9,-10,-5)
      c.poly(a[2],-23,-9,-13,-16,-5,-28,5,-24,-5,-21,-6,-17,-12,-12,4,-11,-11,-8)
      c.line(a[4],-17,-13,-11,-18,-6,-26)
      c.line(au[3],-15,-15,-6,-14,4,-15,13,-17)
      kite(c,5,-15,4,sea)
    }
    if(t==='doctor'||t==='glasses'||t==='chain'){
      for(const x of [-2,11]){
        c.line(au[1],x-5,-1,x-3,-4,x+3,-4,x+5,-1,x+5,3,x+2,5,x-3,5,x-5,2,x-5,-1)
        c.line(au[4],x-5,2,x-5,-1,x-3,-4,x+1,-4)
        c.line(iv[4],x-3,1,x-1,-2)
      }
      c.line(au[1],3,0,6,0)
    }
    if(t==='guard'||t==='smith'||t==='forge'){
      c.line(le[1],-16,-6,-6,-9,15,-10);c.line(au[2],-16,-7,-6,-10,16,-11)
      if(t==='guard'){
        c.poly(fe[1],-17,-3,-16,-13,-10,-21,5,-22,15,-17,18,-10,5,-10,-7,-8)
        c.poly(fe[3],-15,-8,-14,-14,-9,-20,4,-21,-4,-17,-8,-11)
        c.line(fe[4],-15,-13,-11,-19,-5,-21)
        c.line(au[4],-16,-5,-7,-9,14,-11)
        kite(c,4,-13,4,au)
      }else for(const x of [-5,8]){
        c.oval(le[0],x,-11,6,5);c.oval(au[3],x,-11,5,4);c.oval(fe[0],x,-11,4,3)
        c.line(sea[3],x-3,-11,x-2,-13,x+1,-13);c.dot(iv[4],x-2,-12)
      }
    }
    if(t==='mask'){
      c.poly(sea[0],-9,3,5,6,14,3,13,13,6,17,-6,12)
      c.line(sea[3],-8,4,5,7,14,4);c.line(sea[2],-4,8,5,10,12,8)
      kite(c,6,12,3,au)
    }
    if(t==='veil'){
      c.poly(b[1],-13,-1,2,-4,17,-4,16,2,0,6,-11,5)
      c.line(b[3],-12,-1,1,-3,17,-4);c.line(au[3],-10,4,3,5,16,1)
      kite(c,4,1,3,iv)
    }
    if(t==='green'){
      for(const sign of [-1,1]){
        c.line(au[2],sign*10,-11,sign*21,-16,sign*18,-24)
        c.line(au[3],sign*16,-14,sign*23,-20,sign*24,-23)
        c.oval(leaf[3],sign*19,-21,3,2)
        flower(c,sign*13,-12,iv)
      }
      kite(c,3,-7,3,au)
    }
  }
  c.origin(0,0)
  for(const [x,y,u,v] of [[0,0,1,1],[63,0,-1,1],[63,63,-1,-1],[0,63,1,-1]]){
    c.line(ink,x,y,x+u*63,y,x+u*63,y+v*63)
    c.line(au[1],x+u,y+v,x+u*62,y+v)
    c.line(au[1],x+u,y+v,x+u,y+v*62)
    c.line(au[3],x+u*2,y+v*8,x+u*2,y+v*2,x+u*8,y+v*2)
    c.line(au[2],x+u*2,y+v*6,x+u*6,y+v*2)
    c.dot(au[4],x+u*3,y+v*3)
  }
  return c
}
const portraits=[...Object.keys(costumes),...Object.keys(extras)]
const atlas=new Canvas(320,256),study=new Canvas(960,768)
for(const [i,id] of portraits.entries()){
  const pic=portrait(id)
  atlas.copy(pic,(i%5)*64,Math.floor(i/5)*64)
  study.copy(pic,(i%5)*192,Math.floor(i/5)*192,3)
}
atlas.save('actors/portraits.png');study.save('actors/source/faces.png')
console.log(portraits.join(', '))
