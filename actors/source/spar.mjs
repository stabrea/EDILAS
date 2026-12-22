// Side-view sparring plates, drawn facing right. Joint coordinates are relative to the ground.
import {Canvas, wardrobe, ink, p} from './ink.mjs'
import {head, blade, kite} from './people.mjs'
import {auxiliary, newArms} from './arms.mjs'
import {writeFileSync} from 'node:fs'

// hip x/y, shoulder x/y, lead and trailing boot x, grip x/y, weapon angle (degrees).
const ready = [-3,-17,-5,-31,10,-13,10,-27,-52]
const coil = [-8,-14,-12,-29,8,-17,-13,-45,-138]
const cut = [3,-16,8,-32,15,-15,24,-29,8]
const finish = [5,-13,9,-27,17,-14,23,-15,40]
const point = [-7,-17,-10,-32,7,-15,0,-28,-4]
const thrust = [5,-14,11,-30,20,-16,28,-27,0]
const high = [-5,-14,-9,-30,8,-14,1,-51,-131]
const lower = [5,-15,7,-30,16,-15,22,-31,-12]
const brace = [-6,-14,-8,-29,12,-16,8,-29,-83]
const recoil = [-9,-16,-15,-28,8,-17,0,-18,-21]
const crouch = [-5,-9,-3,-17,10,-14,11,-15,-32]
const poses = {
 idle:[ready,[-3,-18,-4,-32,10,-13,11,-28,-55],ready],
 walk:[ready,ready],
 cut:[ready,coil,coil,cut,finish,finish,ready],
 thrust:[ready,point,point,thrust,thrust,lower,ready],
 high:[ready,high,high,lower,finish,finish,ready],
 heavy:[ready,[-10,-12,-14,-27,10,-18,-16,-43,-155],coil,cut,[7,-10,12,-22,18,-17,23,-8,52],finish,ready],
 guard:[brace,[-8,-13,-10,-27,12,-16,5,-27,-88],brace],
 hurt:[recoil,[-11,-11,-15,-22,6,-19,-2,-12,15],brace,ready],
 duck:[crouch,crouch],
 jump:[crouch,[0,-18,2,-33,11,-11,13,-33,-66],ready],
 dodge:[ready,crouch,[4,-8,13,-13,14,-17,23,-10,-8],crouch,ready],
 down:[recoil,crouch,[-9,-4,-16,-9,9,-17,-2,-4,5]],
}
const frames = 13, cell = 80, pivot = [38,62]
const round = Math.round
function poseAt(name, t) {
 const keys = poses[name], time = t*(keys.length-1), start = Math.floor(time)
 const end = Math.min(start+1,keys.length-1), u = time-start
 const q = keys[start].map((v,j)=>round(v+(keys[end][j]-v)*u))
 if(name==='walk'){
  const phase=t*2*Math.PI
  const travel=12-48*Math.min(t,1-t)
  q[4]=round(2+travel); q[5]=round(-4-travel)
  q[1]+=round(Math.abs(Math.sin(phase))*2); q[3]+=q[1]-ready[1]
  q[6]+=round(2*Math.cos(phase)); q[7]+=round(2*Math.sin(phase))
 }
 return q
}

function plate(id,name,t,q){
 const g=new Canvas(cell,cell), pal=wardrobe(id), [coat,scarf,,skin]=pal
 const [hx,hy,sx,sy,front,back,gx,gy]=q, hero=id==='hero'
 g.origin(...pivot)
 function link(x,y,ex,ey,width,shade,light){
  const length=Math.hypot(ex-x,ey-y)||1,nx=-(ey-y)*width/length,ny=(ex-x)*width/length
  g.poly(shade,x+nx,y+ny,ex+nx*.72,ey+ny*.72,ex-nx*.72,ey-ny*.72,x-nx,y-ny)
  g.line(light,x+nx*.6,y+ny*.6,ex+nx*.4,ey+ny*.4)
 }
 function leg(foot,near){
  const lift=name==='walk'?Math.max(0,Math.sin(t*2*Math.PI)*(near?-1:1))*6:name==='jump'?(near?7:4)*Math.sin(t*Math.PI):0
  const y=round(-lift), knee=round((hx+foot)*.5+5+lift*.5), ky=round((hy+y)*.5)
  link(hx,hy,knee,ky,4,p.pitch[near?2:1],p.pitch[near?3:2])
  link(knee,ky,foot,y-3,3,p.tea[near?2:1],p.tea[near?3:2])
  g.line(p.bronze[2],knee-2,ky,knee+2,ky+1)
  g.poly(p.tea[1],foot-3,y-4,foot+2,y-4,foot+5,y-2,foot+6,y,foot-3,y)
  g.line(p.tea[3],foot+1,y-3,foot+4,y-2)
 }
 leg(back,false);leg(front,true)
 const hem=hx-10+(name==='walk'?round(3*Math.sin(2*Math.PI*t)):0)-(gx>18?4:0)
 g.poly(coat[0],sx-4,sy,sx+4,sy+1,hx+5,hy+5,hx,hy+4,hem+3,hy+8,hem-4,hy+6)
 g.poly(coat[1],sx-3,sy+1,hx-4,hy+3,hem-3,hy+6,hem,hy)
 g.line(coat[3],sx-4,sy+4,hem-1,hy+4)
 g.line(p.bronze[2],hem-3,hy+6,hem+3,hy+7,hx+1,hy+3)
 const rearX=sx-6-(gx-sx)*.2,rearY=sy+8
 link(sx-2,sy+1,rearX,rearY,3,coat[1],coat[3])
 link(rearX,rearY,sx-3,sy+5,2.5,p.tea[2],p.tea[3])
 g.oval(skin[2],sx-3,sy+5,2,2)
 g.poly(coat[1],sx-5,sy-2,sx+5,sy-2,sx+7,sy+4,hx+4,hy,hx+6,hy+5,hx-6,hy+4,hx-4,hy-2)
 g.poly(coat[2],sx-3,sy,sx+4,sy,hx+2,hy,hx-3,hy)
 g.line(coat[3],sx+3,sy+2,hx+1,hy-2)
 g.line(p.tea[0],hx-5,hy-1,hx+5,hy);g.rect(p.bronze[3],hx+2,hy-1,3,2)
 g.line(scarf[1],sx-5,sy-3,sx-13,sy-1,sx-17,sy+4)
 g.line(scarf[3],sx-5,sy-3,sx-13,sy-2,sx-17,sy+2)
 g.origin(pivot[0]+sx,pivot[1]+sy-2)
 head(g,pal,2,false,name==='hurt'&&t<.3)
 g.origin(...pivot)
 g.poly(scarf[1],sx-6,sy-3,sx,sy-1,sx+6,sy-3,sx+5,sy+1,sx-1,sy+3,sx-6,sy)
 g.line(scarf[3],sx-5,sy-2,sx,sy,sx+5,sy-2)
 if(hero)kite(g,sx-1,sy+2,2,p.bronze)
 const elbowX=round((sx+gx)*.5-3),elbowY=round((sy+gy)*.5+6)
 link(sx+2,sy+1,elbowX,elbowY,3.5,coat[1],coat[3])
 g.oval(p.steel[1],sx+2,sy+1,4,3);g.line(p.steel[3],sx-1,sy,sx+2,sy-2,sx+5,sy)
 link(elbowX,elbowY,gx,gy,2.8,p.tea[2],p.bronze[3])
 g.oval(p.tea[1],gx,gy,2,2);g.dot(skin[3],gx+1,gy-1)
 g.edge()
 return g
}
const entries=Object.keys(poses), hands=[]
for(const id of ['hero','marcus']){
 const sheet=new Canvas(cell*frames,cell*entries.length)
 entries.forEach((name,row)=>{
  const grips=[]
  for(let f=0;f<frames;f++){
   const t=f/(frames-1), q=poseAt(name,t)
   sheet.copy(plate(id,name,t,q),cell*f,cell*row)
   grips.push([q[6],q[7],q[8],q[2]-2,q[3]+2])
  }
  if(id==='hero')hands.push(grips)
 })
 sheet.save('arena/spar_'+id+'.png')
}
const weapons=['sword','spear','dagger','hammer','bow','staff',...newArms]
const gear=new Canvas(48*6,48*3)
weapons.forEach((w,i)=>{
 const g=new Canvas(48,48);g.origin(22,24)
 if(newArms.includes(w))auxiliary(g,0,0,0,w,3,false,false)
 else blade(g,0,0,0,w)
 g.edge();gear.copy(g,i%6*48,Math.floor(i/6)*48)
})
gear.save('arena/spar_gear.png')
writeFileSync('arena/spar_frames.gd','extends RefCounted\n# Generated by actors/source/spar.mjs.\nconst ROWS = '+JSON.stringify(Object.fromEntries(entries.map((k,i)=>[k,i])))+'\nconst HANDS = '+JSON.stringify(hands)+'\n')
