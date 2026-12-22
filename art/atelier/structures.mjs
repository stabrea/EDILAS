import {palette, int, pick, dark, light, mix, ink, bark, cedar, oak, birch, straw,
    slate, flint, steel, bone, brick, flame, gold, silk} from './brush.mjs';
import {jewels} from './flora.mjs';

const roofs = palette('47638c 77405f 67404d 338085 bb654a 593e80 39a282');
const render = palette('d49761 94685a 866576 85a19b dca270 847491 ffe2a3');

export function lightbox(p,x,y,c=gold) {
    p.glow(x,y,14,c,110);
    p.rect(x-4,y-5,9,11,ink);
    p.rect(x-3,y-4,7,9,dark(c,.33));
    p.rect(x-2,y-4,5,8,c);
    p.rect(x-2,y-3,3,6,light(c,.87));
    p.rect(x-5,y-5,11,2,bark);
    p.line(x-4,y-5,x+3,y-5,straw);
    p.rect(x-2,y-7,5,2,ink);
    p.rect(x-2,y+5,5,2,ink);p.dot(x,y+7,straw);
}
export function flamepan(p,x,y) {
    p.glow(x,y-3,23,flame,144);
    p.poly([x-6,y,x-6,y-7,x-3,y-5,x-5,y-11,x-1,y-9,x+1,y-17,
        x+4,y-8,x+7,y-11,x+5,y,x,y+3],0xe95231);
    p.poly([x-4,y,x-4,y-5,x-2,y-4,x+1,y-12,x+3,y-4,x+4,y,x,y+2],gold);
    p.poly([x-2,y,x,y-6,x+2,y,x,y+1],silk);
    p.dot(x-3,y-15,gold);p.dot(x+4,y-17,gold);p.dot(x+7,y-15,flame);
}
function pane(p,x,y,slope,c=gold) {
    for(let dx=-6;dx<=6;dx++) {
        const v=y+Math.floor(dx*slope),u=x+dx;
        const t=Math.max(0,Math.abs(dx)-3);
        p.rect(u,v-9+t,1,19-t,ink);
        if(Math.abs(dx)<5) {
            p.rect(u,v-7+t,1,15-t,dark(c,.45));
            p.rect(u,v-6+t,1,11-t,dx===0?cedar:c);
            if(dx!==0) p.rect(u,v-6+t,1,7,light(c,.75));
        }
        p.dot(u,v-8+t,birch);
        p.dot(u,v+6,oak);
        p.dot(u,v-1,bark);
    }
    p.line(x-7,y+8-7*slope,x+7,y+8+7*slope,oak,2);
    p.line(x-7,y+7-7*slope,x+7,y+7+7*slope,straw);
}
function doorway(p,x,y,c) {
    for(let dx=-12;dx<=12;dx++) {
        const u=x+dx,v=y+Math.floor(dx/2);
        const h=31-Math.max(0,Math.abs(dx)-4);
        p.rect(u,v-h,1,h+1,ink);
        if(Math.abs(dx)<=10) {
            p.rect(u,v-h+1,1,h-2,dx<-7?oak:cedar);
            p.rect(u,v-h+1,1,2,birch);
        }
        if(Math.abs(dx)<=8) {
            p.rect(u,v-h+3,1,h-3,ink);
            p.rect(u,v-h+6,1,h-7,dx%4===0?bark:dark(c,.32));
            p.rect(u,v-h+4,1,h-21,dx%4===0?bark:gold);
            p.dot(u,v-h+5,silk);
        }
    }
    p.line(x-7,y-18,x+7,y-11,ink,2);
    p.line(x-7,y-6,x+7,y+1,bark,2);
    p.rect(x+5,y-10,3,4,ink);p.rect(x+5,y-10,2,2,straw);
    p.poly([x-12,y-6,x+12,y+6,x+4,y+10,x-20,y-2],flint,ink);
    p.path([x-18,y-2,x+4,y+9,x+10,y+6],bone);
    p.path([x-15,y-4,x+7,y+7],steel);
    p.path([x-20,y-1,x+4,y+11,x+11,y+7],ink,2);
}
function chimney(p,x,y) {
    p.cube(x,y,10,31,flint);
    for(let i=0;i<5;i++) {
        const b=y-i*5-1;
        p.path([x-9,b-2,x,b+3,x+9,b-2],slate);
        p.line(x-9,b-3,x,b+2,steel);
        const u=x+(i%2?5:2);
        p.rect(u,b,1,4,slate);
    }
    p.cube(x,y-29,12,5,steel);
    p.diamond(x,y-34,8,ink);
    p.diamond(x,y-34,6,slate);
    p.line(x-6,y-36,x-1,y-38,bone);
}
function gable(p,h,top,c,cover,town) {
    p.poly([0,40-h,40,20-h-top,80,-h],dark(c,.26),ink);
    for(let dx=-27;dx<=27;dx+=9) {
        const b=20-h-dx/2;
        p.line(40+dx,b,40+dx,b-top*(40-Math.abs(dx))/40+3,bark,3);
        p.line(39+dx,b,39+dx,b-top*(40-Math.abs(dx))/40+3,cedar);
    }
    p.path([0,40-h,40,20-h-top,80,-h],ink,6);
    p.line(0,40-h,40,20-h-top,oak,4);
    p.line(40,20-h-top,80,-h,cedar,4);
    const y=20-h-top/2+4;
    if(town) {
        p.ellipse(40,y,11,12,ink);p.ellipse(40,y,9,10,birch);p.ellipse(40,y,8,9,silk);
        for(const [x,z] of [[0,7],[6,0],[0,-7],[-6,0]]) p.dot(40+x,y+z,bark);
        p.path([36,y-4,40,y,44,y-2],ink,2);
    } else pane(p,40,y,-.5);
    const y0=-22-h-top;
    // Each staggered shingle is painted in roof-plane coordinates (u runs along the ridge).
    for(let v=0;v<=44;v++) {
        const row=Math.floor(v/6),depth=v%6;
        for(let u=0;u<=88;u++) {
            const x=-44+u-v,y=y0+u*.5+v*(top+22)/44;
            const offset=u+row%2*5;
            const col=Math.floor(offset/10);
            const noise=(row*73+col*29+col*row*17)%17;
            const base=mix(cover,noise<9?light(cover,.45):dark(cover,.48),Math.abs(noise-9)*.039);
            let paint=base;
            if(depth===0) paint=dark(base,.53);
            if(depth===1) paint=light(base,.27);
            if(offset%10===0 || depth===5&&offset%10===1) paint=dark(base,.35);
            if(offset%10===1 && depth>1) paint=light(base,.17);
            p.rect(x,Math.floor(y),1,2,paint);
        }
    }
    p.path([-88,-h,-44,y0,44,y0+44,88,-h],ink,4);
    p.path([-88,-h,-44,y0,44,y0+44,88,-h],birch,2);
    p.line(-88,-h,0,44-h,ink,5);
    p.line(-88,-h,0,44-h,oak,3);
    p.line(-88,-h-1,0,43-h,straw);
    p.line(0,44-h,44,y0+44,ink,6);p.line(0,44-h,44,y0+44,bark,4);
    p.line(-2,43-h,42,y0+43,birch,2);
    p.line(44,y0+44,88,-h,ink,5);p.line(44,y0+44,88,-h,cedar,3);
    p.line(-44,y0,44,y0+44,ink,6);p.line(-44,y0,44,y0+44,dark(cover,.21),4);
    p.line(-44,y0-2,44,y0+42,light(cover,.59));
    for(let j=0;j<=88;j+=8) p.line(-44+j,y0+j/2+1,-44+j+2,y0+j/2-2,dark(cover,.56));
    for(const [x,y] of [[-44,y0],[44,y0+44],[0,44-h]]) {
        p.poly([x-4,y,x,y-7,x+4,y,x,y+5],gold,ink);
        p.line(x-2,y,x,y-4,silk);
    }
}
function wall(p,h,c,side) {
    const sign=side?1:-1;
    for(let i=0;i<=80;i++) {
        const x=i*sign,b=40-Math.floor(i/2);
        const color=side?dark(c,.42):c;
        p.rect(x,b-h,1,h+1,ink);
        p.rect(x,b-h+1,1,h-7,mix(color,ink,int(0,9)/100));
        p.rect(x,b-h+2,1,6,dark(color,.31));
        p.rect(x,b-6,1,5,side?slate:flint);
        p.dot(x,b-6,side?steel:bone);
        if(i%9===3) p.rect(x,b-5,1,4,ink);
        if(i%6===1) p.dot(x,b-int(10,25),light(color,.14));
    }
    for(let dy=8;dy<=h;dy+=h-9) {
        p.line(0,40-dy,80*sign,-dy,bark,4);
        p.line(0,39-dy,80*sign,-1-dy,side?cedar:oak);
    }
    for(const u of [0,26,54,79]) {
        const x=u*sign,b=40-u/2;
        p.rect(x-2,b-h,5,h,ink);
        p.rect(x-1,b-h,3,h-5,side?bark:cedar);
        p.rect(x-1,b-h,1,h-5,side?oak:birch);
        p.rect(x-2,b-6,5,2,slate);
        p.rect(x-2,b-6,5,1,steel);
        if(u<79) {
            p.line(x,b-h+15,x+sign*11,b-h-1,bark,3);
            p.line(x,b-h+14,x+sign*11,b-h-2,side?cedar:oak);
        }
    }
    for(const u of [13,67]) pane(p,u*sign,40-u/2-19,-sign*.5);
}
function countSign(p,id,x,y) {
    p.line(x+12,y-24,x-5,y-13,bark,3);
    p.line(x+11,y-25,x-5,y-14,birch);
    for(const u of [-4,4]) p.line(x+u,y-15,x+u,y-6,ink,2);
    p.rect(x-11,y-9,23,19,ink);p.rect(x-10,y-8,21,17,birch);
    p.rect(x-9,y-7,19,15,bark);
    if(id==='tavern') {
        p.rect(x+3,y-2,5,6,straw);p.rect(x+4,y,3,3,bark);
        p.rect(x-6,y-4,10,10,oak);p.rect(x-5,y-3,6,8,gold);
        p.rect(x-6,y-4,10,2,steel);p.rect(x-6,y+4,10,2,bone);
        p.rect(x-7,y-5,11,2,silk);p.rect(x-4,y-6,5,2,silk);
        p.rect(x-4,y-3,2,5,silk);
    } else {
        p.poly([x-6,y-3,x+5,y-3,x+3,y+5,x-4,y+5],gold,straw);
        p.path([x-4,y-3,x-3,y-6,x+2,y-6,x+3,y-3],silk);
        p.line(x-5,y+1,x+3,y+1,bark);
    }
}
function house(p,id,r) {
    const hall=id==='town', shop=id==='shop',inn=id==='tavern';
    const h=hall?48:inn?43:38, top=hall?42:shop?29:36;
    const cover=hall?roofs[r]:shop?0x398378:inn?0xaf4938:0xb55c39;
    const c=hall?render[r]:shop?0xf3bf77:inn?0xd89760:0xe5a858;
    p.poly([-82,2,0,-43,99,-5,104,13,22,52,-10,49],0x17152a,null,70);
    p.diamond(0,2,88,0x160b26,101);
    wall(p,h,c,true);wall(p,h,c,false);
    doorway(p,-43,19,cover);
    if(shop) {
        const cloth=0x267c6a;
        p.poly([5,-1,73,-35,90,-18,22,16],ink,ink);
        for(let i=0;i<10;i++) {
            const x=5+i*7,y=1-i*3.5;
            const col=i%2?silk:cloth;
            p.poly([x,y,x+7,y-3.5,x+24,y+13,x+17,y+17],col);
            p.line(x,y,x+16,y+16,light(col,.35));
            p.line(x+18,y+18,x+22,y+16,dark(col,.23),5);
        }
        p.line(23,17,23,37,bark,3);p.line(88,-16,88,4,bark,3);
        for(let i=0;i<11;i++) {
            const x=25+5*i,y=34-i*2.5;
            p.rect(x,y,5,8,oak);p.rect(x,y-1,5,2,birch);
            p.ellipse(x+2,y-3,3,3,pick([brick,flame,gold,0x749539]));p.dot(x+1,y-4,silk);
        }
    } else if(inn) {
        pane(p,40,-4,-.5,gold);
        for(const i of [27,57]) {
            p.poly([i-5,9-i*.5,i+5,4-i*.5,i+5,27-i*.5,i,33-i*.5,i-5,32-i*.5],brick,bark);
            p.path([i,12-i*.5,i+3,16-i*.5,i,23-i*.5,i-3,19-i*.5,i,12-i*.5],straw);
        }
    } else if(hall) {
        const tint=jewels[r];
        p.poly([28,-29,52,-41,52,-4,40,10,28,6],dark(cover,.32),ink);
        p.path([30,-27,30,4,40,7,50,-5,50,-38],tint);
        p.path([40,-28,46,-18,40,-7,34,-12,40,-28],tint,2);p.rect(39,-21,2,8,silk);
    } else {
        pane(p,40,0,-.5);
        for(let i=0;i<4;i++) {
            const x=15+i*16,y=39-Math.round(x/2);
            p.ellipse(x,y,7,4,0x253e3f);
            p.ellipse(x-1,y-2,6,4,0x538351);
            for(let j=0;j<4;j++) p.rect(x+int(-4,4),y+int(-5,0),2,2,pick([silk,flame,0xa2ba56]));
        }
    }
    lightbox(p,-59,-5);
    if(inn || shop) countSign(p,id,-81,-4);
    gable(p,h,top,c,cover,hall);
    chimney(p,inn?17:-31,inn?-47:-61);
    if(hall) {
        p.line(15,-65,15,-110,ink,3);p.line(14,-65,14,-110,birch);
        p.poly([16,-107,33,-109,43,-104,37,-99,41,-93,28,-96,16,-92],cover,ink);
        p.path([22,-100,26,-105,30,-101,26,-97,22,-100],silk);
        p.ellipse(15,-111,2,2,gold);
    }
    if(inn) lightbox(p,7,19);
    if(hall) regional(p,r);
}
function portal(p,r,isGate) {
    const hue=isGate?mix(jewels[r],0xff3d43,.56):jewels[r];
    const base=mix(slate,hue,.09);
    p.shadow(26,9);
    if(!isGate) {
        p.poly([-30,-3,-27,-15,-19,-18,-15,-31,-4,-37,4,-33,13,-34,18,-25,25,-20,30,-2,23,2,-25,2],base,ink);
        for(let i=0;i<21;i++) {
            const a=i/20*Math.PI,x=Math.round(Math.cos(a)*21),y=Math.round(-Math.sin(a)*27)-4;
            p.ellipse(x,y,int(4,8),int(3,7),ink);
            p.ellipse(x,y-1,5,4,light(base,int(4,26)/100));
            p.line(x-4,y-3,x,y-4,bone);
        }
        p.ellipse(0,-9,15,17,0x151325);p.rect(-15,-13,31,16,0x100f1b);
        for(const x of [-16,16]) {
            p.rect(x-3,-23,7,27,ink);p.rect(x-2,-23,4,26,cedar);p.rect(x-2,-19,1,21,birch);
            lightbox(p,x,-12,hue);
        }
        p.rect(-21,-27,43,7,ink);p.rect(-20,-26,41,4,cedar);p.rect(-19,-26,37,1,birch);
        p.path([-7,-24,0,-30,7,-24,0,-19,-7,-24],straw);
        p.dot(0,-24,silk);
        for(let j=0;j<4;j++) {
            const w=5+j*3;
            p.rect(-w,j*3-4,w*2,2,slate);p.rect(-w,j*3-4,w*2,1,steel);
        }
        if(r===0) for(const sign of [-1,1]) p.line(5*sign,-4,10*sign,8,birch,2);
    } else {
        p.cube(0,0,23,4,flint);
        p.ellipse(0,-26,19,24,ink);p.ellipse(0,-26,18,23,steel);
        p.ellipse(0,-26,16,21,slate);p.ellipse(0,-26,14,20,ink);
        for(const sign of [-1,1]) {
            const x=sign*19;
            p.cube(x,0,10,5,steel);p.cube(x,-5,6,31,flint);
            p.cube(x,-36,8,4,steel);
            p.poly([x-5,-42,x,-55,x+5,-42,x,-37],dark(hue,.4),ink);
            p.line(x-3,-42,x,-51,hue);
            p.rect(x-1,-33,2,23,hue);
        }
        p.glow(0,-28,34,hue,155);
        for(let i=0;i<4;i++) {
            const w=12-2*i,y=-25;
            p.path([0,y-w*1.5,w,y,0,y+w*1.5,-w,y,0,y-w*1.5],mix(hue,ink,i/5));
        }
        p.line(0,-37,0,-13,silk,2);
        p.poly([-9,-47,0,-61,9,-47,0,-39],dark(hue,.3),ink);
        p.path([-6,-47,0,-56,6,-47,0,-42,-6,-47],silk);
    }
}
function memorial(p,r) {
    p.shadow(18,6);
    p.cube(0,0,17,4,steel);
    p.cube(0,-4,14,3,flint);
    p.poly([-9,-7,-9,-28,-5,-34,0,-36,8,-31,10,-8,2,-5],flint,ink);
    p.poly([-8,-8,-8,-27,-4,-33,-1,-34,4,-31,4,-7],steel);
    p.path([-5,-27,-2,-31,2,-27,-2,-22,-5,-27],ink);
    p.dot(-2,-27,jewels[r]);p.rect(-6,-19,8,1,slate);p.rect(-5,-16,6,1,slate);
    for(const x of [-9,7,11]) {
        p.line(x,-4,x+2,-10,0x366247,2);
        p.ellipse(x+2,-10,2,2,jewels[r]);p.dot(x+1,-11,silk);
    }
}
export function structures(add) {
    for(let r=0;r<7;r++) {
        add('town:'+r,1,p=>house(p,'town',r));
        add('gate:'+r,1,p=>portal(p,r,true));
        add('dungeon:'+r,1,p=>portal(p,r,false));
        add('ruin:'+r,1,p=>memorial(p,r));
    }
    for(const id of ['home','tavern','shop']) add(id,1,p=>house(p,id,0));
}

// Every city keeps the pilgrims' clock and bell banner. Distinct additions
// communicate how each refuge survives in its part of the world.
function regional(p,r) {
    if(r===1) {
        // Verdant Rest. Shingles disappear under climbing leaves and willow ropes.
        for(const [x,y] of [[-84,-50],[-76,-46],[-63,-43],[-18,-19],[-12,-17],[1,-9],[48,-65],[82,-49]]) {
            for(let j=0;j<8;j++) {
                const u=x+int(-5,5),v=y+int(-8,3);
                p.ellipse(u,v,4,3,0x203438);p.ellipse(u,v-1,3,2,pick([0x487148,0x396142,0x748d4b]));
                if(j%3===0) {
                    const h=int(8,22);
                    p.line(u,v,u-1,v+h,0x243e42);
                    for(let h1=3;h1<h;h1+=4) p.rect(u-1,v+h1,3,2,pick([0x759a53,0x5d8644]));
                    p.rect(u-1,v+h,2,2,0xd4f4a1);
                }
            }
        }
    } else if(r===2) {
        // Ironhold. A bank of three furnace flues and riveted iron buttresses.
        chimney(p,-5,-53);chimney(p,20,-39);
        for(const x of [4,79]) {
            const y=39-Math.floor(x/2);
            p.cube(x,y,9,7,slate);p.cube(x,y-7,6,32,steel);
            p.cube(x,y-39,8,4,flint);
            p.rect(x-1,y-32,2,20,ink);p.rect(x-1,y-31,1,16,flame);
            for(let dy=9;dy<38;dy+=8) p.dot(x+2,y-dy,bone);
        }
    } else if(r===3) {
        // Port Duskfall. Mooring posts, net floats and a striped storm sail.
        p.poly([16,-105,61,-82,29,-76],0xd88154,bark);
        p.poly([21,-95,49,-84,30,-79],silk);
        p.line(16,-105,32,-66,bark,2);p.line(16,-105,32,-66,birch);
        for(let x of [5,40,77]) {
            const y=47-Math.floor(x/2);
            p.rect(x-3,y-20,7,22,bark);
            p.rect(x-2,y-19,4,20,cedar);p.rect(x-2,y-19,1,20,birch);
            p.ellipse(x,y-20,3,2,straw);p.ellipse(x,y-20,2,1,oak);
            p.rect(x-3,y-14,7,3,straw);
            if(x>5) {
                p.path([x-35,y+5,x-17,y+4,x,y-13],bark,3);
                p.path([x-35,y+4,x-17,y+3,x,y-14],birch);
                p.ellipse(x-14,y+2,3,3,flame);p.rect(x-16,y+1,5,2,silk);
            }
        }
    } else if(r===4) {
        // Grimwatch. Horned guard totems and a sun-bleached skull.
        for(const [x,y] of [[-84,-42],[5,4],[80,-34]]) {
            p.rect(x-2,y-28,5,49,ink);p.rect(x-1,y-28,2,48,bone);
            p.poly([x-6,y-22,x,y-39,x+6,y-22,x,y-16],steel,ink);
            p.line(x-4,y-22,x,y-35,silk);
            p.rect(x-3,y-15,7,4,brick);
        }
        p.path([30,-13,22,-21,20,-31,23,-37],0xe7c79b,4);
        p.path([50,-22,59,-31,60,-41,57,-45],0xe7c79b,4);
        p.poly([28,-18,33,-25,46,-31,52,-22,46,-12,42,-4,37,-3,34,-9],0xeacc99,ink);
        p.ellipse(34,-16,3,4,bark);p.ellipse(45,-21,3,4,bark);p.rect(39,-10,2,5,cedar);
    } else if(r===5) {
        // Sanctuary. Hanging prisms orbit a fractured, cold-blue halo.
        for(const x of [-78,-58,-9,9,43,71]) {
            const y=int(-88,-69);
            p.glow(x,y,21,0x9f70ff,135);
            p.poly([x,y-12,x-6,y,x,y+9,x+6,y],0x534185,ink);
            p.path([x,y-10,x-5,y,x,y+7,x+5,y],0xb887ff);
            p.line(x,y-8,x,y+5,0xdef1ff);
        }
        for(let i=0;i<26;i++) {
            const a=i*.24,x=Math.round(40+14*Math.cos(a)),y=Math.round(-75+18*Math.sin(a));
            if(i%6!==0) p.rect(x,y,2,3,0xbd95ff);
        }
    } else if(r===6) {
        // The Golden Terrace. Precisely paired white finials and sun rays.
        for(let [x,y] of [[-85,-45],[-1,-5],[81,-44]]) {
            p.cube(x,y+2,8,6,bone);p.cube(x,y-4,6,18,0xf9dfa1);
            p.cube(x,y-22,8,3,gold);
            p.poly([x-5,y-25,x,y-47,x+5,y-25],gold,bark);
            p.line(x-3,y-26,x,y-44,silk,2);
        }
        for(let i=0;i<16;i++) {
            const a=i*Math.PI/8,b=15+(i%2)*6;
            p.line(40+11*Math.cos(a),-45+13*Math.sin(a),40+b*Math.cos(a),-45+b*Math.sin(a),gold,2);
        }
    }
}
