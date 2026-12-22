import {Canvas,p,ink} from './ink.mjs'
import {kite} from './people.mjs'
const {bronze:au,cream:iv,steel:fe,dusk:d,scarlet:r,peony:v,indigo:m,lagoon:w,moss:g,tea:b}=p
const {round:R,sin,cos,PI}=Math
export const kinds=['slime','wolf','crawler','sprite','golem','wraith','knight','guardian']
export function beast(kind,dir,state,i,n){
  const c=new Canvas(52,56),flip=dir>4?-1:1,q=dir>4?8-dir:dir,back=q>2
  const look=R(3*sin(q*PI/4)),bob=R(sin(i/n*2*PI)*2),flick=R(cos(i/n*2*PI)*2)
  const tell=state==='attack',move=state==='walk',hit=state==='hurt',threat=tell?i:0
  const step=move?bob:0,stagger=hit?-2:0
  const pos=(x,y)=>c.origin(26+flip*(x+stagger),46+y,flip)
  const eye=(x,y,k=1)=>{
    c.line(r[1],x-2*k,y-2,x+2*k,y+1)
    c.line(r[3],x-k,y-1,x+k,y);c.dot('ffffbc',x,y)
  }
  const fang=(x,y)=>c.poly(iv[3],x-1,y,x+1,y,x,y+3)
  const horn=(x,y,k=1)=>{
    c.poly(iv[1],x-k*2,y,x+k,y-6,x+k,y-10,x+k*3,y-5,x+k*2,y)
    c.line(iv[3],x-k,y,x+k*2,y-6,x+k,y-9)
    c.line(iv[4],x-k,y-2,x+k,y-5)
  }
  const shell=(x,y,r,h,a)=>{
    c.oval(a[0],x,y,r,h);c.oval(a[1],x,y-1,r-1,h-1)
    c.oval(a[2],x-1,y-1,r-2,h-2);c.oval(a[3],x-2,y-2,r-4,h-3)
    c.line(a[4],x-r+2,y-2,x-r+4,y-h+2,x-r+6,y-h+2)
  }
  pos(0,0)
  if(kind==='slime'){
    const h=10+R(bob*.5)+threat+(move?1:0),j=move?-Math.abs(bob)*2:0
    pos(0,j)
    c.oval(m[0],0,-3,14,4);c.oval(m[2],-2,-4,11,3)
    shell(0,-h+1,13-R(bob/2),h,m)
    c.poly(m[2],-8,-h-2,-4,-h+2,-1,-h-2,2,-h,6,-h-4,10,-h+3,6,-4,-7,-4)
    c.oval(m[4],-4,-h-5,2,1);c.dot(iv[4],-5,-h-6)
    c.oval(m[3],11,-3,3,2);c.oval(m[2],-9,-2,2,1)
    if(!back){
      c.poly(m[0],look-6,-h-1,look,-h+1,look+6,-h-1,look+3,-h+4,look,-h+6,look-3,-h+4)
      eye(look-3,-h+1);eye(look+3,-h+1,-1)
    }
    c.oval(m[3],-9,-2*h+1,1,1);c.dot(iv[4],-9,-2*h)
  }
  if(kind==='wolf'){
    const stretch=threat-2
    c.poly(d[0],-9,-9,-15,-7,-20,-11,-21,-17+bob,-18,-14+bob,-18,-17+bob,-14,-12,-10,-13)
    c.line(d[2],-19,-14+bob,-16,-10,-12,-11)
    c.line(fe[3],-19,-15+bob,-16,-11)
    for(const k of [-1,1])for(const j of [-1,1]){
      const x=k*8+j*2+k*j*step,y=-Math.max(0,j*k*step)
      c.poly(d[0],k*7-3,-12,k*7+2,-12,x,-5,x+2,y,x-2,y,x-3,-6)
      c.line(d[2],x-2,-6,x-1,y-2,x+2,y-1);c.line(iv[2],x+1,y-1,x+3,y-1)
    }
    pos(0,-12-R(step*.5))
    c.oval(d[1],0,0,13,6);c.oval(d[2],-3,-2,9,4)
    c.poly(d[0],5,-10,-2,-10,1,-8,-6,-7,-1,-6,-7,-2,1,-3,-2,2,4,0,4,6,11,1)
    c.line(d[3],-8,-6,1,-8,-2,-10,4,-9)
    c.line(v[2],-8,-3,-2,-4,1,-3,5,-7)
    pos(6+look*2+R(stretch/2),-18+R(step*.5)-threat)
    for(const k of [-1,1]){
      c.poly(d[0],5*k,-1,9*k,-11,3*k,-8,1*k,-3)
      c.line(v[2],6*k,-5,8*k,-9,4*k,-6)
    }
    c.poly(d[1],-8,-5,4,-7,8,-2,6,3,3,6,-4,5,-8,1)
    c.poly(fe[2],-7,-5,-3,-7,4,-6,1,-3,-3,-3,-6,1)
    c.line(fe[4],-5,-6,-2,-7,2,-7)
    if(!back){
      c.poly(ink,-6,-2,look,0,7,-3,5,2,0,3,-4,1)
      eye(look-3,0);eye(look+3,-1,-1)
      c.oval(ink,look+1,5,4,2+threat)
      c.oval(fe[2],look,3,4,1);c.oval(ink,look+2,3,1,1)
      if(tell)c.line(r[2],look-1,6,look+2,6)
      fang(look-2,4);fang(look+3,4)
    }
  }
  if(kind==='crawler'){
    for(const k of [-1,1])for(let j=0;j<4;j++){
      const t=(j%2?step:-step)*k,down=j*3+t
      const x=(10+j*2)*k,foot=R((17+j+step*0.5)*k)
      c.line(ink,k*3,-10,x,-22+down,foot,-9+j*3-t)
      c.line(d[2],k*3,-9,x-k,-22+down,foot-k,-10+j*3-t)
      c.line(v[2],x-k,-21+down,x,-22+down,foot-k,-13+j*3-t)
      c.line(iv[2],x-k,-21+down,x,-22+down,x+k,-20+down)
    }
    pos(0,-13-R(step/2)-threat)
    shell(-look,0,9,9,d);c.line(v[2],-6,-3,-3,-6,0,-4,2,-6,5,-2)
    kite(c,-look,-4,2,v)
    shell(look,5,7,5,d)
    fang(look-3,8);fang(look+3,8)
    if(!back)for(const x of [-4,-1,2,5])c.oval(x%2?r[3]:au[4],look+x-1,5+Math.abs(x)%2,1,1)
  }
  if(kind==='sprite'||kind==='wraith'){
    pos(0,-19+bob-threat)
    const fae=kind==='sprite',a=fae?m:w
    if(fae)for(const k of [-1,1]){
      const open=15+flick
      c.poly(a[1],k*3,0,k*open,-12,k*(open+3),-12,k*open,-4,k*6,2,k*open,3,k*(open-1),7,k*9,7)
      c.line(a[4],k*5,-1,k*open,-11,k*(open+2),-12)
      c.line(v[3],k*6,1,k*(open-1),-4,k*open,-9)
      c.line(a[3],k*6,2,k*open,4,k*14,6)
    }else{
      for(const k of [-1,1]){
        const y=5-threat*3+k*flick
        c.line(a[2],k*3,0,k*9,3,k*12,y);c.oval(a[2],k*13,y,2,3)
        for(let j=-1;j<=1;j++) c.line(a[4],k*13+j,y,k*(13+j*2),y-3-Math.abs(j))
      }
    }
    c.poly(a[1],-7,-2,6,-2,6,6,11+flick,12,4,10,4+flick,15,0,12,-6+flick,16,-5,10,-11,12,-7,6)
    c.line(a[3],-5,3,-7,7,-9,10,-4,8,-5,13)
    c.poly(a[2],-3,1,2,2,3,9,0,12,-2,7)
    c.oval(a[0],0,-3,8,7);c.oval(a[2],0,-4,7,6)
    c.line(a[4],-6,-6,-4,-9,2,-10)
    if(!back){
      c.oval(ink,look,-3,5,4);c.line(a[3],look-4,-6,look,-8,look+4,-6)
      eye(look-2,-3);eye(look+2,-3,-1)
    }
    if(fae)kite(c,0,-12,2,au)
    else {horn(c,4,-7);horn(c,-4,-7,-1)}
    kite(c,0,3,2,v)
    c.dot(a[4],-9,15);c.dot(a[3],8,11+flick)
  }
  if(['golem','guardian','knight'].includes(kind)){
    const tree=kind==='guardian',knight=kind==='knight',a=tree?b:knight?fe:d
    const trim=tree?g:knight?au:m
    for(const k of [-1,1]){
      const x=5*k+step*k,y=-Math.max(0,-step*k)
      c.rect(a[0],x-3,y-12,7,13);c.rect(a[2],x-3,y-7,5,6)
      c.line(a[4],x-3,y-5,x-3,y-1,x,y-1);c.line(trim[2],x-3,y-6,x+2,y-6)
      if(tree)c.line(a[2],x,y-3,x+4*k,y-2,x+6*k,y)
    }
    pos(0,-19+R(step*.5)-threat)
    c.poly(a[0],-11,-5,10,-6,8,8,5,10,-6,10,-9,6)
    c.poly(a[2],-9,-4,6,-5,4,8,-5,8,-8,6)
    for(const k of [-1,1]){
      const x=k*12+R(look/2),y=k*step+6-3*threat
      c.oval(a[0],x,y,5,6);c.oval(a[2],x-1,y,4,4)
      c.line(trim[3],x-4,y-1,x+3,y+1);c.line(a[4],x-4,y-2,x-4,y+2)
      shell(k*10,-3,6,6,tree?g:a)
      if(!tree)c.line(trim[3],k*6,-6,k*12,-8,k*15,-6)
      if(tree){
        c.line(b[2],k*9,-4,k*13,-12,k*12,-18);c.line(g[3],k*13,-14,k*16,-16,k*15,-18)
        c.oval(g[2],k*14,-17,3,2);c.line(g[4],k*12,-18,k*15,-19)
      }
    }
    c.line(trim[2],-8,-1,0,4,7,-1);kite(c,0,4,3,knight?au:v)
    shell(look,-8,8,7,a)
    if(knight){c.line(au[3],look-8,-9,look+7,-9);c.poly(r[2],look,-14,look-2,-19,look-5,-20,look-8,-17,look-3,-18)}
    else {horn(c,look+4,-11);horn(c,look-4,-11,-1)}
    if(!back){
      c.rect(ink,look-6,-8,13,4)
      eye(look-3,-6);eye(look+3,-6,-1)
      c.line(a[4],look,-9,look,-4)
    }
    if(knight){
      c.line(b[3],12,13,14,-13);c.poly(fe[2],11,-12,14,-20,16,-13,14,-10)
      c.line(iv[4],11,-12,14,-20)
    }
  }
  if(hit&&i===0)for(let j=0;j<c.data.length;j++)if(c.data[j])c.data[j]=0xffc798ff
  c.edge()
  return c
}
