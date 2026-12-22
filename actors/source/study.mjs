// Editor-only contact sheets. All source materials are generated anew.
import {Canvas,costumes,visitors} from './ink.mjs'
import {person,harness} from './people.mjs'
import {beast,kinds} from './beasts.mjs'
const sheet=new Canvas(1200,850,'57735e')
for(let i=0;i<8;i++)for(let j=0;j<2;j++){
  sheet.copy(harness('sword',i),i*150-45,j*145,3)
  sheet.copy(person('hero',i,j?'walk':'idle',j?3:0,j?8:4),i*150-45,j*145,3)
}
for(const [i,id] of Object.keys(costumes).slice(1).entries())sheet.copy(person(id,1,'idle',1,4),i%7*170,290+Math.floor(i/7)*156,3)
for(let i=0;i<8;i++)sheet.copy(person('hero',2,'attack',i,8),i*150-45,600,3)
sheet.save('actors/source/study.png')
const tavern=new Canvas(1008,312,'526466')
for(const [i,id] of Object.keys(visitors).entries())tavern.copy(person(id,0,'idle',1,4),i%7*144,Math.floor(i/7)*156,3)
tavern.save('actors/source/tavern.png')
const wildlife=new Canvas(1248,540,'56705d')
for(const [i,id] of kinds.entries())for(const [j,state] of ['idle','walk','attack'].entries())wildlife.copy(beast(id,1,state,j,4),i*156,j*180,3)
wildlife.save('actors/source/beasts.png')
const movement=new Canvas(1320,1080,'566257')
for(const [j,st] of ['walk','dodge','death','attack','attack','attack'].entries())for(let i=0;i<8;i++)movement.copy(person('hero',[2,2,2,4,1,0][j],st,Math.min(i,st==='death'?5:7),st==='death'?6:8,['sword','sword','sword','sword','spear','staff'][j]),i*165-38,j*180,3)
movement.save('actors/source/movement.png')
const gear=new Canvas(1152,672,'56705d')
for(const [i,id] of ['sword','dagger','hammer','staff','spear','bow'].entries())for(let j=0;j<3;j++){
  const x=i*192-24,y=j*224
  if(!j)gear.copy(harness(id,2),x,y,3)
  gear.copy(person('hero',2,['idle','guard','attack'][j],j===2?3:0,[4,2,8][j],id),x,y,3)
}
gear.save('actors/source/gear.png')
