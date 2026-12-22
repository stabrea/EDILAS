import {int, pick, dark, light, mix, ink, bark, cedar, oak, birch, straw,
    slate, flint, steel, bone, brick, flame, gold, silk} from './brush.mjs';
import {lightbox, flamepan} from './structures.mjs';
import {jewels} from './flora.mjs';

function planks(p,y,tint) {
    // Lay long boards along world +X, perpendicular seams stagger across the +Y courses.
    for(let v=-16;v<16;v++) {
        const span=32-Math.abs(2*v+1);
        for(let u=-span;u<span;u++) {
            const course=2*v-u+32, length=2*v+u+32;
            const index=Math.floor(course/8);
            const color=mix(tint,index%2?birch:cedar,.15);
            let fill=color;
            if(course%8===0) fill=dark(color,.48);
            if(course%8===1) fill=light(color,.18);
            if((length+11*index)%47===1) fill=dark(color,.27);
            if(length<=1 || length>=61) fill=dark(color,.36);
            if((length===6||length===56) && course%8===4) fill=bark;
            p.dot(u,v+y,fill);
        }
    }
}
function structure(p,id,k) {
    if(id==='floor' || id==='bridge') {
        p.cube(0,0,32,3,cedar);
        planks(p,-3,oak);
        if(id==='bridge') for(let i=-1;i<=1;i+=2) {
            const a=i*14,b=a-14;
            p.line(a-14,a/2-10,a+14,a/2+4,bark,3);
            p.line(a-14,a/2-11,a+14,a/2+3,birch);
            p.dot(a-2,a/2-5,ink);
        }
    }
    if(id==='wall') {
        p.cube(0,0,32,20,oak);
        for(let j=1;j<=3;j++) for(let side of [-1,1]) {
            const y=16-5*j;
            p.line(0,y,31*side,y-16,bark);
            p.line(0,y-1,30*side,y-16,side<0?birch:oak);
            for(let i=0;i<3;i++) {
                const x=int(4,25);
                p.line(x*side,y-3-x/2,(x+4)*side,y-5-x/2,dark(side<0?oak:cedar,.18));
            }
        }
        for(const x of [-29,0,29]) {
            const y=16-Math.abs(x)/2;
            p.rect(x-2,y-20,4,20,bark);
            p.line(x-1,y-19,x-1,y-3,oak);
            p.dot(x,y-18,straw);
        }
        planks(p,-20,birch);
    }
    if(id==='roof') {
        p.cube(0,0,32,3,cedar);
        for(let side of [-1,1]) {
            const c=side<0?0xbc5d3c:0x883938;
            p.poly([0,-32,side*32,-3,0,13],c,ink);
            for(let j=1;j<=5;j++) {
                const x=side*j*5;
                const y0=-32+j*7;
                p.line(0,y0,x,y0-j*2.5,dark(c,.48));
                p.line(0,y0+1,x,y0-j*2.5+1,light(c,.29));
                for(let i=0;i<j-1;i++) {
                    const u=side*(i*5+(j%2?3:5));
                    p.line(u,y0+2-Math.abs(u)/2,u,y0+6-Math.abs(u)/2,dark(c,.25));
                }
            }
        }
        p.line(0,-32,0,11,birch,2);
        p.ellipse(0,-32,2,2,straw);
    }
    if(id==='iron_beam') {
        p.cube(0,0,10,3,steel);
        p.cube(0,-3,6,14,flint);
        p.rect(-3,-15,2,13,steel);p.rect(1,-15,2,12,slate);
        p.cube(0,-17,10,3,steel);
        p.diamond(0,-20,6,flint);
    }
    if(id==='door') {
        const direction=k%2===0?-1:1;
        for(let x=-15;x<=15;x++) {
            const y=x/2*direction;
            p.rect(x,y-28,1,29,ink);
            if(Math.abs(x)<15) p.rect(x,y-27,1,26,bark);
            if(Math.abs(x)<11) {
                p.rect(x,y-24,1,24,x%4?oak:cedar);
                if(Math.abs(x)<7) p.rect(x,y-22,1,7,x%4?gold:bark);
                p.dot(x,y-13,bark);
                p.dot(x,y-3,bark);
            }
            if(Math.abs(x)===14) p.rect(x,y-26,1,25,birch);
            p.dot(x,y-27,straw);
        }
        const x=k>=2?-7:7;
        p.rect(x,x/2*direction-12,3,4,ink);p.rect(x,x/2*direction-12,2,2,straw);
    }
    if(id==='hopper') {
        p.cube(0,0,9,10,flint);p.cube(0,-9,17,5,steel);
        p.diamond(0,-14,14,ink);p.diamond(0,-14,11,slate);
        const a=[1,-1,-1,1][k],b=[1,1,-1,-1][k];
        p.line(-a*6,-14-b*3,6*a,-14+3*b,gold,2);
        p.path([0,-14+4*b,7*a,-14+4*b,7*a,-14],silk,2);
    }
}
function garden(p,k) {
    const c=k<3?0x884338:0x503443;
    p.cube(0,0,32,2,oak);
    p.diamond(0,-2,29,cedar);p.diamond(0,-2,28,c);
    for(let i=-20;i<=20;i+=8) {
        const a=Math.min(0,i),b=Math.max(0,i);
        p.line(a,-15-a/2,b,11-b/2,dark(c,.46),3);
        p.line(a,-16-a/2,b,10-b/2,light(c,.16));
    }
    if(k%3===0) return;
    for(const [x,y] of [[0,-8],[-12,-2],[12,-2],[0,4]]) {
        p.ellipse(x,y,4,2,bark);
        if(k%3===2) {
            p.ellipse(x,y-2,4,3,bark);
            p.ellipse(x,y-2,3,2,flame);
            p.line(x-1,y-3,x+1,y-3,gold);
        }
        for(let a=-1;a<=1;a++) {
            const dx=4*a,dy=k%3===1?-3:-8;
            p.line(x,y+dy/2,x+dx,y+dy-1,0x224437,3);
            p.line(x,y+dy/2,x+dx,y+dy-2,0x6bb74b,2);
            p.dot(x+dx,y+dy-3,0xb9e14f);
        }
    }
}
function lantern(p,high) {
    p.shadow(7,3,0,1);
    p.cube(0,0,7,4,flint);
    const y=high?-35:-20;
    p.rect(-2,y-7,5,7-y,ink);p.rect(-1,y-7,2,4-y,oak);
    p.rect(-2,y-7,1,2-y,birch);
    p.rect(-3,-10,7,3,bark);p.rect(-3,-10,7,1,steel);
    p.line(0,y,9,y-9,ink,2);
    p.rect(-5,y-9,19,4,ink);p.rect(-5,y-9,18,2,birch);
    lightbox(p,10,y+1);
    p.poly([-3,y-9,0,y-15,3,y-9],birch,bark);
}
function well(p) {
    p.shadow(19,7);
    p.ellipse(0,-2,18,9,ink);
    p.rect(-18,-11,37,10,ink);
    for(let x=-16;x<=16;x++) {
        const bottom=Math.floor(Math.sqrt(289-x*x)*.44)-1;
        p.rect(x,bottom-11,1,11,x>0?flint:steel);
        p.dot(x,bottom-4,slate);
        if(x%6===0) p.rect(x,bottom-4,1,5,slate);
        if(x%6===3) p.rect(x,bottom-10,1,6,slate);
    }
    p.ellipse(0,-12,19,8,ink);p.ellipse(0,-12,18,7,bone);
    p.ellipse(0,-12,14,5,ink);p.ellipse(0,-11,12,4,0x155676);
    p.rect(-6,-11,9,1,0x76eacf);p.rect(-5,-10,4,1,0x98eab4);
    for(let x of [-14,14]) {
        p.rect(x-2,-38,5,29,ink);p.rect(x-1,-37,3,27,cedar);
        p.rect(x-1,-37,1,27,birch);
    }
    p.rect(-17,-27,38,4,ink);p.rect(-17,-26,37,2,oak);
    p.rect(-4,-29,9,7,cedar);p.line(0,-25,0,-11,straw);
    for(let x=-3;x<4;x+=2) p.line(x,-29,x+1,-23,birch);
    p.rect(18,-25,3,8,bark);p.rect(18,-20,6,3,oak);
    p.poly([-24,-32,0,-48,24,-32,0,-26],cedar,ink);
    p.poly([-24,-32,-8,-46,8,-49,24,-34,-1,-29],brick,ink);
    p.path([-23,-32,-1,-28,23,-33],straw,2);
    p.path([-20,-36,1,-32,20,-37],flame);
    p.path([-16,-39,0,-36,17,-40],flame);
    p.path([-12,-43,0,-40,13,-44],flame);
    p.line(-8,-46,8,-49,birch,2);
}
function campfire(p) {
    p.shadow(13,6);
    for(let i=0;i<12;i++) {
        const x=Math.round(12*Math.cos(i*Math.PI/6)),y=Math.round(5*Math.sin(i*Math.PI/6));
        p.ellipse(x,y,4,3,ink);p.ellipse(x,y-1,3,2,flint);
        p.rect(x-2,y-3,3,1,steel);
    }
    p.line(-10,-1,8,-9,cedar,4);p.line(-8,-9,10,-1,oak,4);
    flamepan(p,0,-6);
}
function oven(p,id,inside) {
    const h=id==='stove'?16:27;
    p.shadow(13,5);
    p.rect(-14,-h,29,h+6,ink);
    for(let y=-h;y<5;y+=6) for(let x=-13;x<13;x+=9) {
        p.rect(x,y,8,5,pick([slate,flint,flint]));
        p.rect(x,y,7,1,steel);
    }
    if(id==='furnace') {
        p.rect(-6,-40,13,16,ink);p.rect(-5,-39,11,14,flint);
        p.rect(-7,-40,15,4,ink);p.rect(-6,-40,13,2,steel);
    }
    p.rect(-15,-h-4,31,6,ink);p.rect(-14,-h-3,29,4,flint);
    p.rect(-13,-h-3,26,2,bone);
    p.rect(-9,-12,19,16,ink);
    p.rect(-7,-12,15,14,brick);
    p.ellipse(0,-8,7,5,0x402232);
    flamepan(p,0,0);
    p.rect(-10,1,21,3,ink);p.rect(-9,1,19,1,oak);
    if(id==='stove') {
        p.ellipse(0,-23,9,6,ink);p.ellipse(0,-24,8,4,steel);
        p.ellipse(0,-23,5,3,slate);p.rect(-11,-27,23,3,ink);
        p.ellipse(0,-28,9,3,bone);p.ellipse(0,-28,7,2,brick);
        p.line(3,-28,8,-36,birch,2);
        p.dot(-3,-29,gold);
    }
    if(id==='hearth') {
        p.rect(-17,-30,35,5,bark);p.rect(-17,-30,35,2,birch);
        p.rect(8,-38,5,8,silk);p.ellipse(10,-40,1,2,gold);
        p.rect(-11,-38,10,7,bark);p.rect(-10,-37,8,5,straw);
        p.rect(-7,-36,2,4,cedar);
    }
}
function chest(p,rare) {
    p.shadow(12,5);
    const edge=rare?gold:steel;
    p.rect(-13,-11,27,17,ink);p.rect(-11,-14,23,5,ink);
    p.rect(-12,-11,25,15,cedar);p.rect(-10,-13,21,6,oak);
    p.rect(-11,-11,22,2,birch);p.rect(-11,-2,22,2,oak);
    p.rect(-12,-6,25,2,ink);
    for(let x of [-10,7]) {
        p.rect(x,-13,4,17,dark(edge,.33));
        p.rect(x+1,-13,2,16,edge);
        p.rect(x+1,-12,2,2,silk);p.dot(x+1,-2,ink);
    }
    p.rect(-4,-7,9,7,ink);p.rect(-3,-7,7,6,edge);
    p.rect(-2,-6,4,1,silk);p.rect(0,-4,1,2,bark);
    if(rare) p.glow(0,-7,22,gold,61);
}
function bed(p) {
    p.shadow(12,7);
    p.rect(-12,-22,25,33,ink);p.rect(-10,-22,21,30,cedar);
    for(const x of [-12,9]) {
        p.rect(x,-25,4,37,bark);p.rect(x,-25,3,34,oak);p.rect(x,-25,3,2,straw);
    }
    p.rect(-10,-19,21,25,bone);
    p.rect(-9,-18,19,6,silk);p.rect(-8,-17,15,2,0xffffeb);
    p.rect(-10,-10,21,16,brick);p.rect(-10,-11,21,3,straw);
    for(let y=-7;y<=1;y+=7) for(let x=-8;x<=7;x+=7) {
        p.path([x,y,x+3,y+3,x,y+5,x-2,y+3,x,y],0xe67c54);
        p.dot(x,y+3,straw);
    }
    p.rect(-11,5,23,3,bark);p.rect(-10,5,21,1,birch);
}
function bottle(p,x,y,c) {
    p.rect(x-2,y-7,5,8,ink);p.rect(x-1,y-10,3,5,ink);
    p.rect(x-1,y-6,3,6,c);p.line(x-1,y-6,x-1,y-4,silk);p.rect(x-1,y-10,3,1,birch);
}
function table(p,id,k) {
    p.shadow(13,4);
    for(const x of [-14,10]) {
        p.rect(x,-9,5,15,ink);p.rect(x+1,-8,3,13,cedar);p.rect(x+1,-8,1,13,birch);
    }
    p.rect(-16,-16,32,14,ink);p.rect(-15,-15,30,12,cedar);
    for(let y=-15;y<-4;y+=4) {
        p.rect(-15,y,30,3,oak);p.rect(-14,y,28,1,birch);
    }
    if(id==='workbench') {
        p.rect(-12,-19,11,9,ink);p.rect(-11,-18,9,7,silk);p.rect(-10,-16,6,1,birch);
        p.line(1,-7,9,-18,bark,4);p.line(0,-8,8,-19,birch,2);
        p.line(4,-21,12,-15,ink,6);p.line(4,-21,12,-15,steel,4);
        p.line(3,-22,9,-18,bone);
        p.rect(-13,-6,6,9,slate);p.rect(-12,-6,3,6,steel);p.dot(-11,-4,ink);
    } else if(id==='market') {
        for(let i=0;i<5;i++) {
            p.rect(-14+i*6,-16,5,8,ink);p.rect(-14+i*6,-16,4,7,pick([silk,straw,bone]));
            const x=-12+i*6;
            p.ellipse(x,-17,3,3,pick([flame,0x68bc54,brick,gold]));p.dot(x-1,-18,silk);
        }
        p.rect(-16,-29,32,5,ink);
        for(let x=-16;x<16;x+=4) p.rect(x,-28,4,5,x%8===0?silk:0x429272);
        p.rect(-16,-26,2,12,bark);p.rect(14,-26,2,12,bark);
    } else if(id==='bar') {
        p.rect(-15,-5,30,10,cedar);
        p.rect(-15,-5,30,2,birch);p.rect(-15,3,30,2,bark);
        for(let x of [-10,-4,10]) bottle(p,x,-12,pick([0xce453a,0x659e68,0x4bacc2]));
        p.rect(1,-17,5,8,bark);p.rect(1,-17,5,2,silk);
    } else {
        p.ellipse(-4,-11,7,4,bark);p.ellipse(-4,-12,6,3,bone);
        p.ellipse(-4,-12,5,2,silk);
        p.ellipse(-3,-13,3,2,k===1?0x799d46:flame);
        p.rect(7,-16,5,6,bark);p.rect(7,-16,4,5,oak);p.rect(7,-17,5,2,silk);
        if(k===1) bottle(p,-11,-13,0x4a9664);
        if(k===2) p.rect(1,-18,2,9,steel);
    }
}
function brew(p) {
    p.shadow(12,5);
    p.rect(-10,-20,21,24,ink);
    p.rect(-12,-17,25,18,bark);
    for(let x=-10;x<=10;x+=4) p.rect(x,-17,3,19,oak);
    for(let y of [-14,-2]) {
        p.rect(-12,y,25,4,ink);p.rect(-11,y+1,23,2,steel);p.dot(-9,y+1,silk);
    }
    p.ellipse(0,-19,11,4,ink);p.ellipse(0,-19,10,3,birch);p.ellipse(0,-19,8,2,cedar);
    p.rect(-3,-10,7,5,bark);p.rect(-2,-9,5,4,straw);p.rect(0,-6,2,3,ink);
    bottle(p,-5,-18,0x70a351);bottle(p,3,-19,0x699fa9);
}
function crate(p) {
    p.shadow(12,5);
    p.rect(-12,-17,25,24,ink);p.rect(-11,-16,23,22,bark);
    for(let x=-10;x<11;x+=5) p.rect(x,-11,4,16,oak);
    for(let y of [-16,-13,-10,3]) p.rect(-11,y,23,2,birch);
    p.line(-10,3,8,-10,bark,4);p.line(-10,3,8,-10,birch,2);
    for(let x of [-10,10]) for(let y of [-9,3]) p.dot(x,y,bark);
}
function coop(p) {
    p.shadow(15,7);
    p.cube(0,0,18,14,oak);
    p.rect(-10,-9,9,11,ink);
    p.poly([-18,-14,0,-31,18,-14,0,-5],brick,ink);
    p.path([-18,-14,0,-5,18,-14],straw,2);
    p.poly([-9,1,-1,4,-10,10,-18,6],birch,bark);
    p.ellipse(6,3,6,4,ink);p.ellipse(6,2,5,4,silk);
    p.ellipse(2,-2,3,4,silk);p.rect(1,-7,4,2,brick);
    p.dot(1,-3,ink);p.rect(-3,-2,3,2,flame);
}
function flag(p) {
    p.shadow(8,3);
    p.cube(0,0,9,5,flint);
    p.rect(-3,-48,5,46,ink);p.rect(-2,-46,2,43,birch);
    p.poly([0,-45,13,-48,27,-42,22,-37,25,-28,12,-32,0,-27],brick,ink);
    p.path([6,-37,12,-44,18,-38,12,-32,6,-37],straw,2);
    p.rect(11,-41,2,7,silk);p.ellipse(-1,-48,2,2,gold);
}
function stairs(p,leaving) {
    const c=leaving?0x70f1dc:gold;
    p.rect(-15,-15,30,30,ink);
    for(let i=0;i<5;i++) {
        const y=(leaving?1:-1)*(i*5-10),w=14-i;
        p.rect(-w,y-2,w*2,4,mix(steel,ink,i/5));
        p.rect(-w,y-2,w*2,1,mix(bone,ink,i/5));
    }
    const v=leaving?-1:1;
    p.path([-7,-v*4,0,3*v,7,-v*4],ink,6);
    p.path([-7,-v*4,0,3*v,7,-v*4],c,3);
    p.line(0,6*v,0,9*v,c,2);
    p.rect(-15,-15,1,30,c);p.rect(14,-15,1,30,c);
}
function shrine(p,r,id) {
    const c=id==='altar'?0x71dbf4:jewels[r];
    p.shadow(13,5);
    p.cube(0,0,14,4,flint);p.cube(0,-4,8,10,slate);p.cube(0,-14,14,4,steel);
    p.diamond(0,-18,10,slate);p.diamond(0,-18,6,c);
    p.glow(0,-27,26,c,144);
    p.poly([0,-43,-10,-30,0,-20,10,-30],dark(c,.41),ink);
    p.path([0,-42,-9,-30,0,-21,9,-30,0,-42],c);
    p.path([-5,-30,0,-37,5,-30,0,-25,-5,-30],silk);
    p.line(0,-34,0,-28,c,2);
    if(id==='altar') for(const x of [-15,15]) {
        p.rect(x-2,-22,5,25,ink);p.rect(x-1,-21,3,23,steel);
        p.rect(x-3,-21,7,2,bone);p.ellipse(x,-24,2,4,c);p.dot(x,-26,silk);
    }
}
function spirit(p) {
    p.shadow(9,4);
    p.glow(0,-22,32,0x80eed4,156);
    p.poly([-2,-4,-10,-1,-7,-11,-14,-9,-8,-22,-6,-30,0,-35,7,-30,8,-22,14,-9,7,-12,8,-1,3,-6,0,1],0x458694,0x9bfced);
    p.ellipse(0,-23,7,8,0x96f0d1);p.ellipse(0,-23,5,7,0x244261);
    p.rect(-3,-24,2,3,silk);p.rect(2,-24,2,3,silk);
    p.path([-9,-16,0,-9,9,-16],silk);p.dot(0,-7,silk);
    p.ellipse(0,-38,8,2,0x84f3d7);p.ellipse(0,-38,6,1,0x295864);
}
function breach(p,id) {
    const c=id==='rift'?0x55ffe0:0xcb83ff;
    p.shadow(18,6);p.glow(0,-22,39,c,105);
    p.ellipse(0,-23,15,24,ink);
    for(let a=0;a<400;a+=12) {
        const u=a*Math.PI/180,r=int(14,21);
        p.rect(Math.round(Math.sin(u)*r),Math.round(Math.cos(u)*r*1.35)-23,2,3,pick([c,dark(c,.4),silk]));
    }
    p.path([0,-49,5,-42,1,-31,6,-23,-3,-18,2,-10,-2,-1],c,3);
    p.path([1,-47,4,-42,0,-31,5,-23,-4,-18,1,-10,-2,-2],silk);
}
export function furniture(add) {
    add("anvil",1,anvil);add("loom",1,loom);add("arcane",1,arcane);add("table",1,p=>table(p,"table",1));
    for(const id of ['floor','bridge','wall','door','iron_beam','roof','hopper'])
        add(id,id==='door'||id==='hopper'?4:1,(p,k)=>structure(p,id,k));
    add('garden',6,garden);
    add('well',1,well);
    add('coop',1,coop);add('flag',1,flag);
    add('campfire',1,campfire);add('furnace',1,p=>oven(p,'furnace'));
    add('lantern',1,p=>lantern(p,true));
    add('altar',1,p=>shrine(p,0,'altar'));
    add('in:hearth',1,p=>oven(p,'hearth'));
    add('in:crate',1,crate);
    for(const prefix of ['','in:']) {
        add(prefix+'chest',1,p=>chest(p,false));
        add(prefix+'lamp',1,p=>lantern(p,prefix===''));
        add(prefix+'brew',1,brew);
        add(prefix+'bed',1,bed);
        add(prefix+'stove',1,p=>oven(p,'stove'));
        add(prefix+'workbench',1,p=>table(p,'workbench'));
    }
    for(const id of ['table','bar','market']) add('in:'+id,id==='table'?3:1,(p,k)=>table(p,id,k));
    add('exit',1,p=>stairs(p,true));add('stairs',1,p=>stairs(p,false));
    add('treasure',1,p=>chest(p,true));
    for(let i=0;i<7;i++) add('shrine:'+i,1,p=>shrine(p,i,'shrine'));
    add('spirit',1,spirit);add('rift',1,p=>breach(p,'rift'));add('shadow',1,p=>breach(p,'shadow'));
}

function anvil(p) {
    p.shadow(14,6);
    p.cube(0,-1,14,7,cedar);
    p.cube(0,-8,10,3,flint);
    p.poly([-7,-9,-4,-16,-13,-16,-19,-22,-7,-22,-7,-25,13,-25,13,-17,6,-16,9,-9],slate,ink);
    p.path([-18,-21,-7,-21,-7,-24,12,-24],bone,2);
    p.path([-13,-19,9,-19,9,-24],steel);
    p.rect(-3,-14,2,5,steel);
    p.line(-6,-2,9,-13,bark,4);
    p.line(-6,-3,8,-14,birch,2);
    p.line(4,-16,12,-10,ink,6);
    p.line(4,-16,12,-10,steel,4);
    p.line(3,-17,11,-11,bone);
}
function loom(p) {
    p.shadow(14,5);
    for(const x of [-13,10]) {
        p.rect(x,-30,5,35,ink);p.rect(x+1,-29,3,32,oak);
        p.rect(x+1,-29,1,32,birch);
    }
    p.rect(-14,-29,29,5,bark);p.rect(-14,-28,29,3,birch);
    p.rect(-14,-6,29,5,bark);p.rect(-14,-5,29,3,birch);
    for(let x=-8;x<=8;x+=2) p.line(x,-26,x,-8,x%4?bone:silk);
    p.rect(-8,-15,17,19,brick);
    p.path([-8,-7,-4,-12,0,-7,4,-12,8,-7],straw);
    p.path([-8,-9,-4,-3,0,-9,4,-3,8,-9],straw);
    p.rect(-8,1,17,1,birch);
    for(let x=-8;x<9;x+=2) p.rect(x,4,1,2,silk);
}
function arcane(p) {
    p.shadow(15,6);
    p.cube(0,0,16,4,slate);p.cube(0,-4,10,12,0x744e85);
    p.cube(0,-16,18,3,slate);
    p.diamond(0,-19,15,0x4e2d6f);p.diamond(0,-19,11,0x995dc7);
    p.diamond(0,-19,9,0x4e2d6f);
    p.glow(0,-23,24,0xb590ff,144);
    p.poly([-12,-28,-7,-29,0,-25,6,-29,13,-28,11,-20,0,-17,-11,-20],straw,ink);
    p.path([-10,-27,-4,-26,0,-23,5,-27,11,-28],silk,2);
    p.rect(0,-23,1,6,oak);
    p.path([-3,-36,0,-42,3,-36,0,-32,-3,-36],0xdaa9ff,2);
    p.dot(0,-36,silk);
}
