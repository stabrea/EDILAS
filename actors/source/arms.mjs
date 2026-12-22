// Local coordinates follow the grip toward the target. The side variable is the
// off-hand sign. Positive y runs clockwise from the weapon's own center line.
import {ink,p} from './ink.mjs'
const {bronze:gold,cream:iv,steel:fe,tea:wood,scarlet:ember,sky:ice,lagoon:sea,indigo:arc}=p
export const newArms=['axe','crossbow','wand','shield','throwing','whip','claws','scythe','gun','fists','totem','dual']
const pose={
  axe:      [-1.84,-1.98,-1.82,-.93,.04,.94,1.14,.42],
  crossbow: [ .55, .22, .10, .03,  0,-.14,.03,.30],
  wand:     [ .24,-.35,-.94,-.53,  0, .17,.28,.39],
  shield:   [ .15, .12, .05, .05,  0, .03,.08,.12],
  throwing: [-.59,-.71,-1.1,-.45,  0, .30,.56,.16],
  whip:     [-.21,-.72,-1.2,-.62,  0, .42,.51,.19],
  claws:    [-.12,-.36,-.85,-.53,  0, .35,.71,.56],
  scythe:   [-.69,-1.1,-1.8,-1.1,-.31,.69,1.11,.65],
  gun:      [-.81,-.46,-.19,-.07,  0,-.27,-.04,.35],
  fists:    [ .14,-.14,-.37,-.13,  0, .07,.28,.4],
  totem:    [-.42,-.84,-1.3,-.91,-.45,-.71,-.94,-.60],
  dual:     [ .34,-.13,-.78,-.46,.03, .36,.70,.49]
}
export function angleFor(id,i,guard,k,axis,off){
  if(guard){
    if(id==='shield')return axis*.48
    if(['claws','fists','dual'].includes(id))return off?-2.35:-.82
    return -1.54
  }
  if(off)return axis+[-.6,-.28,.06,.38,.72,.22,-.23,-.67][i]+.35
  if(pose[id])return axis+pose[id][i]
  if(['bow','spear'].includes(id))return axis
  return axis+[-1.5,-1.44,-1.13,-.51,0,.61,.8,.33][i]
}
export function auxiliary(g,x,y,angle,id,i,guard=false,off=false,carry=false){
  const u=Math.cos(angle),v=Math.sin(angle)
  function xy(...q){
    const arr=[]
    for(let j=0;j<q.length;j+=2)arr.push(x+u*q[j]-v*q[j+1],y+v*q[j]+u*q[j+1])
    return arr
  }
  const line=(c,...q)=>g.line(c,...xy(...q))
  const poly=(c,...q)=>g.poly(c,...xy(...q))
  const gem=(a,b,r,pal)=>{
    poly(pal[1],a-r,b,a,b-r,a+r,b,a,b+r)
    line(pal[4],a-r,b,a,b-r,a+r,b)
    line(pal[3],a,b-r+1,a,b+r-1)
    g.dot(iv[4],...xy(a,b))
  }
  const staff=(l,r)=>{
    poly(ink,l,-1,r,-1,r,1,l,1);line(wood[3],l,0,r,0)
    line(gold[3],l,-1,l,1);line(gold[3],r,-1,r,1)
  }
  const armed=carry||guard||i<4
  switch(id){
    case 'axe':
      staff(-6,15)
      poly(ink,9,-1,13,-1,19,2,17,7,12,10,7,10,9,6)
      poly(fe[2],10,0,13,0,18,2,16,6,12,9,9,9,11,5)
      line(iv[4],17,2,15,6,12,8,9,9)
      poly(fe[1],9,0,10,-3,14,-5,14,0)
      line(fe[3],10,-2,14,-5,13,-2)
      gem(12,0,2,gold)
      break
    case 'crossbow':
      poly(ink,-7,0,-3,-2,10,-2,13,-1,13,1,1,2,-6,4)
      poly(wood[2],-6,1,-3,-1,12,-1,12,1,0,1,-5,3)
      line(fe[1],5,-10,10,-5,11,0,10,5,5,10)
      line(fe[4],5,-9,9,-5,10,0,9,5,5,9)
      line(gold[2],5,-9,armed?0:8,0,5,9)
      if(armed){
        line(iv[4],-2,0,16,0)
        poly(fe[3],13,-2,17,0,13,2,14,0)
      }
      gem(9,0,2,gold)
      break
    case 'wand':
      staff(-3,8);line(arc[3],4,-1,7,-1)
      poly(arc[1],8,-2,10,-4,11,-2,16,0,11,2,10,4,8,2)
      line(ice[3],7,0,11,-4,11,-2,15,0,11,2,10,4,8,0)
      gem(11,0,2,arc)
      if(!guard&&!carry&&i>=2&&i<=5){
        line(ice[4],12,-3,15,-6);line(arc[3],15,3,17,4);gem(18,0,2,ice)
      }
      break
    case 'shield':
      poly(ink,0,-9,6,-11,12,-8,12,3,8,8,3,11,-1,6,-3,1)
      poly(gold[2],1,-8,6,-10,11,-7,11,3,7,8,3,10,0,6,-2,1)
      poly(fe[1],2,-7,6,-8,10,-6,10,2,7,6,3,8,1,4,0,0)
      poly(fe[2],2,-7,6,-8,5,4,3,7,1,3,0,0)
      line(iv[4],0,-7,6,-10,10,-8);line(gold[4],10,-6,10,2,8,5)
      gem(6,-1,4,gold);gem(6,-1,2,sea)
      break
    case 'throwing':
      for(const j of [-1,0,1]){
        const dx=i===4&&!guard&&!carry?8:0
        if(!armed&&!dx)break
        line(wood[1],dx-1,0,dx+4,2*j)
        poly(ink,dx+2,2*j-1,dx+6,4*j-2,dx+11,6*j,dx+6,4*j+1)
        line(fe[4],dx+4,2*j,dx+7,4*j-1,dx+10,6*j)
        line(gold[2],dx+3,2*j-1,dx+3,2*j+1)
      }
      if(!armed&&!carry)line(iv[3],1,-2,3,-1,4,1)
      break
    case 'whip': {
      staff(-3,5)
      const end=guard||carry?0:i
      const cord=[
        [5,0,10,-3,14,0,14,5,9,7,6,3,10,0,15,2],
        [5,0,11,-2,18,2,13,8,7,8,6,4,10,2],
        [5,0,9,-5,16,-7,18,-1,12,4,4,5,-3,9],
        [5,0,9,-3,13,-3,17,2,20,3,21,-1],
        [5,0,10,1,15,-1,17,0,19,0],
        [5,0,9,-2,14,-3,17,-6,18,-8],
        [5,0,12,4,18,3,15,-5,8,-8],
        [5,0,12,4,14,0,13,-3,9,-4,6,-2,7,3]
      ][end]
      line(ink,...cord.map((v,j)=>j%2?v+1:v))
      line(wood[3],...cord);gem(cord.at(-2),cord.at(-1),1,gold)
      break
    }
    case 'claws':
      poly(fe[0],-2,-3,3,-4,5,0,3,4,-2,3)
      line(ember[3],1,-3,1,3)
      for(const j of [-1,0,1]){
        const l=(off?8:11)-Math.abs(j)
        line(fe[1],3,3*j,l-3,3*j-2,l+1,3*j)
        line(iv[4],3,3*j-1,l-3,3*j-3,l,3*j-1)
      }
      break
    case 'scythe':
      staff(-11,15)
      poly(ink,10,-3,16,-5,18,0,16,6,12,11,6,15,-3,16,5,12,9,7,12,0)
      poly(fe[2],11,-2,15,-4,17,0,15,6,12,10,6,14,0,15,6,11,10,7,13,0)
      line(sea[4],11,-2,14,0,11,7,6,12,0,15)
      line(fe[1],15,-3,16,1,14,5);gem(14,0,2,sea)
      break
    case 'gun':
      poly(ink,-7,0,-3,-3,14,-3,14,1,5,1,3,4,-2,2,-6,4)
      poly(wood[2],-6,1,-3,-2,7,-2,7,0,0,1,-5,3)
      line(fe[2],3,-1,13,-1);line(fe[4],4,-2,13,-2)
      line(gold[3],13,-3,13,1);line(gold[2],2,-2,0,-5,-1,-5);gem(3,0,2,gold)
      if(!guard&&!carry&&i===4){
        poly(ember[3],14,-1,19,-4,18,-2,20,-1,18,0,19,2)
        line(iv[4],14,-1,18,-1)
      }
      break
    case 'fists':
      poly(ink,-4,-3,1,-4,5,-3,6,1,4,4,-1,4,-4,2)
      poly(wood[1],-3,-2,1,-3,4,-2,5,1,3,3,-2,2)
      line(iv[2],-3,-2,0,3);line(iv[4],-2,-2,1,2)
      line(ember[3],1,-2,4,-2,4,1);line(gold[3],2,-1,2,2)
      break
    case 'totem':
      staff(-8,10)
      poly(ink,8,-5,16,-6,14,-2,16,0,14,2,16,6,8,5)
      poly(wood[2],9,-4,15,-5,13,-2,15,0,13,2,15,5,9,4)
      line(sea[3],9,-4,12,-2,10,0,12,2,9,4)
      gem(13,0,2,sea)
      if(!guard&&!carry&&i>=2&&i<=5){
        line(sea[3],9,-4,11,-7,16,-6,19,-8);gem(18,-3,2,sea)
      }
      break
    case 'dual': {
      const l=off?10:13
      staff(-3,3)
      poly(ink,2,-2,l-5,-2,l,-4,l-2,0,l-5,2,2,2)
      poly(fe[2],3,-1,l-5,-1,l-1,-3,l-3,0,l-5,1,3,1)
      line(iv[4],3,0,l-5,0,l-1,-3)
      line(off?sea[3]:gold[3],3,-4,2,0,4,3)
      break
    }
  }
}
