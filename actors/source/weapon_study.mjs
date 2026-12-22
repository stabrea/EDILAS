import {Canvas} from './ink.mjs'
import {person,harness} from './people.mjs'
import {newArms} from './arms.mjs'
const ids=['sword','spear','dagger','hammer','bow','staff',...newArms]
const sheet=new Canvas(1440,1242,'524956')
for(const [index,id] of ids.entries())for(let j=0;j<3;j++){
  const x=(index%6)*240,y=Math.floor(index/6)*414+j*138-24
  if(!j)sheet.copy(harness(id,2),x,y,3)
  sheet.copy(person('hero',2,['idle','guard','attack'][j],j===2?4:0,[4,2,8][j],id),x,y,3)
}
sheet.save('actors/source/weapons.png')
