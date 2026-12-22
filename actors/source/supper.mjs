import {Canvas} from './ink.mjs'
import {person} from './people.mjs'
const sheet=new Canvas(8*48,16*52)
for(let guest=0;guest<8;guest++)for(let kind=0;kind<2;kind++)for(let frame=0;frame<8;frame++){
 const pose=person('patron'+guest,0,'idle',frame,8,'',kind?'sip':'eat')
 sheet.copy(pose,frame*48,(guest*2+kind)*52)
}
sheet.save('actors/supper.png')
