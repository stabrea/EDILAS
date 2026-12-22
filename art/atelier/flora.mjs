import {palette, int, pick, dark, light, mix, ink, bark, cedar, oak, birch, straw,
    slate, flint, steel, bone, brick, flame, gold, silk} from './brush.mjs';

const crowns = [
    '1d3035 21463f 376446 608846 91ae4d d5ce64',
    '221b36 39233f 542d54 7a3f65 b86182 de9869',
    '2d172b 46202a 812938 b04133 ed6f36 fdbd48',
    '103045 0e4554 126363 349278 64c59c 8df1b6',
    '532e46 854a42 b67247 d09254 e5b658 f5d884',
    '180f30 2f1a44 52285c 714788 a477d8 b3ccfa',
    '193641 14544d 208156 55b95f 9fd259 efe980',
].map(palette);
export const jewels=palette('ec8f4b afe963 ff5942 56e2cf feda71 d386ff fff4cc');

function tuft(p,x,y,rx,ry,colors,shade) {
    const [a,b,c,d,e,f]=colors;
    p.ellipse(x,y,rx+1,ry+1,a);
    p.ellipse(x,y,rx,ry,b);
    p.ellipse(x-1,y-2,rx-1,ry-2,c);
    p.ellipse(x-2,y-4,rx-3,ry-4,shade?c:d);
    for(let i=0;i<rx*2;i++) {
        const u=int(-rx,rx),t=Math.round(Math.sqrt(1-(u/rx)**2)*ry);
        const v=int(-t,t);
        const lit=(v/ry+u/rx*.31)+int(-10,10)*.02;
        const k=Math.min(5,Math.max(0,(lit<-.7?5:lit<-.3?4:lit<.04?3:lit<.39?2:1)-(shade?1:0)));
        const col=colors[k], w=int(1,4);
        p.rect(x+u-w+1,y+v,w+1,2,colors[Math.max(0,k-1)]);
        p.rect(x+u-w+1,y+v-1,w,2,col);
        p.dot(x+u+1,y+v-2,col);
        if(k>=3) p.dot(x+u-1,y+v+1,colors[k-2]);
    }
}
function bole(p,r) {
    const c=r===1?0x674155:oak;
    p.shadow(21,7);
    p.poly([-13,3,-8,-4,-6,-21,-11,-28,-5,-42,0,-37,2,-22,7,-32,16,-35,19,-38,
        17,-29,8,-24,4,-17,5,-6,12,1,6,0,8,4,2,1,0,6,-3,5,-6,1],bark,ink);
    p.path([-10,1,-6,-5,-4,-18,-5,-31],c,3);
    p.path([-6,-2,-8,-3,-5,-8,-4,-15],light(c,.28));
    p.path([-3,4,-1,-5,-2,-13],c,2);
    p.path([6,1,2,-7,3,-17,9,-26,14,-29],dark(c,.35),2);
    p.dot(1,-20,light(c,.24));
    p.dot(-2,-8,ink);
    for(let i=0;i<8;i++) {
        const x=int(-15,15),y=int(2,5);
        p.rect(x,y,2,1,pick([crowns[r][2],crowns[r][4],crowns[r][1]]));
    }
}
function broad(p,r,k) {
    bole(p,r);
    const colors=crowns[r];
    if(r===6) {
        for(let i=0;i<3;i++) {
            const x=21-i*7, y=i*12+30;
            p.line(-x,-y,0,-y+8,0xe4b75d,2);p.line(x,-y,0,-y+8,0xe4b75d,2);
            tuft(p,-x,-y,10,9,colors,false);tuft(p,x,-y,10,9,colors,false);
        }
        tuft(p,0,-67,12,12,colors,false);
        p.path([0,-57,6,-48,0,-39,-6,-48,0,-57],silk,2);
        p.line(0,-52,0,-45,gold,2);return;
    }
    const tilt=int(-5,5),height=k===2?13:0;
    if(height) p.line(0,-28,tilt,-45,bark,6);
    const groups=[[14,-30,13,10],[-10,-31,15,9],[1,-29,11,11],[-22,-38,10,9],
        [21,-39,10,10],[11,-46,16,12],[-10,-46,18,12],[-4,-40,10,8],[-12,-55,12,9],[6,-57,12,11],[0,-63,10,8]];
    for(const [x,y,a,b] of groups) {
        const h=height+(r===1?3:0);
        tuft(p,x+int(-2,2)+tilt,y+int(-2,2)-h,a+int(-1,2),b+int(0,1),colors,y>=-32||x>=13);
    }
    if(r===1) {
        for(let i=0;i<12;i++) {
            const x=int(-25,23),y=int(-26,-11)-height;
            p.line(x,-37-height,x,y,colors[1]);
            p.line(x+1,-34-height,x+1,y-2,colors[3]);
            p.rect(x,y,2,2,jewels[r]);
        }
        for(const [x,y] of [[-7,-11],[6,-18],[7,-7]]) {
            p.ellipse(x,y,5,2,ink);p.ellipse(x,y-1,4,1,0xc69253);p.line(x-3,y-1,x+1,y-1,silk);
        }
    }
}
function pine(p,r,k) {
    bole(p,r);
    const colors=crowns[r];
    const base=-21;
    for(let j=0;j<4;j++) {
        const x=0,y=base-j*13,a=27-j*5,h=26-j;
        p.poly([0,y-h,-a,y+2,0,y+6,a,y],colors[1],colors[0]);
        p.poly([0,y-h,-a,y+1,-5,y-2,0,y+2,4,y-3],colors[3]);
        for(let i=0;i<2*a;i++) {
            const u=int(-a,a), v=Math.min(y+1,Math.floor(y-h+Math.abs(u)*h/a)+int(-2,13));
            const w=u>0?int(1,2):int(3,4);
            p.line(u,v,u+Math.sign(u)*2,v+int(1,3),colors[w],2);
            if(int(0,3)===1) p.dot(u,v-1,colors[w+1]);
        }
        p.line(-2,y-h+3,0,y-h-1,colors[4]);
    }
}
function antler(p,r,k) {
    p.shadow(16,5);
    const c=[bark,0x785468,0x663342,0xe57961,0xe5c297,0x9164c3,birch][r];
    const stems=[[0,2,-4,-24,2,-46,0,-65],[0,-34,-11,-40,-12,-55,-20,-60],
        [1,-43,11,-51,12,-66],[0,-13,15,-25,19,-42,27,-46],[16,-26,26,-31,28,-39],
        [-2,-20,-18,-30,-22,-47],[-16,-30,-27,-35,-28,-40],[-11,-39,-21,-44,-22,-49]];
    let weight=8;
    for(const path of stems) {
        const curve=path.map((n,i)=>i%2?n+int(-2,2):n*(k%2?-1:1));
        p.path(curve,ink,weight+2);p.path(curve,dark(c,.18),weight);
        p.path(curve.map((n,i)=>i%2?n:n-1),light(c,.23),Math.max(1,weight-3));
        p.ellipse(curve.at(-2),curve.at(-1),2,3,jewels[r]);
        weight=Math.max(2,weight-1);
    }
    if(r===3) {
        for(let i=0;i<8;i++) {
            const x=int(-13,13);
            p.line(x,0,x+int(-4,5),int(-14,-5),pick([0x3b9394,0x4bcea2,0x195767]),3);
        }
    }
}
function bush(p,r,k) {
    const colors=crowns[r];
    p.shadow(13,4);
    tuft(p,6,-8,9,7,colors,true);tuft(p,-1,-14,10,7,colors,false);tuft(p,-8,-7,8,6,colors,false);
    for(let i=0;i<9;i++) {
        const x=int(-13,11),y=int(-10,-4)-Math.floor((12-Math.abs(x))*.67);
        p.ellipse(x,y,2,2,colors[0]);
        p.ellipse(x,y,1,1,r===1?0xd565ee:0xef4756);p.dot(x-1,y-1,0xffb37f);
    }
}
function crystal(p,x,y,h,w,dx,c) {
    p.poly([x-w,y,x-w+dx,y-h+4,x+dx,y-h-1,x+w+dx,y-h+4,x+w,y,x,y+3],c,ink);
    p.poly([x,y+1,x+dx,y-h+5,x+w+dx-1,y-h+4,x+w-1,y],dark(c,.5));
    p.path([x-w+1,y-1,x-w+dx+1,y-h+4,x+dx,y-h],light(c,.67),1);
    p.path([x+dx-w+1,y-h+4,x+dx,y-h+6,x+dx+w-1,y-h+4],light(c,.33));
    p.dot(x+dx,y-h+2,0xfffccd);
}
function ore(p,r,k) {
    p.shadow(14,5);
    const c=jewels[r],s=mix(flint,c,.09);
    for(const [x,y,w,h] of [[-4,-4,10,11],[8,-2,7,8],[-12,0,5,5],[0,2,7,5]]) {
        p.poly([x-w,y,x-w,y-h+4,x-3,y-h,x+w-2,y-h+1,x+w,y-1,x+1,y+3],s,ink);
        p.poly([x-w+1,y-h+4,x-2,y-h+1,x+w-3,y-h+2,x+2,y-h+6],light(s,.38));
        p.path([x+w-1,y-2,x+3,y,x+1,y+1],slate,2);
    }
    crystal(p,3,-9,13+k*3,4,4,c);
    crystal(p,-6,-6,10,3,-3,c);
    crystal(p,9,-2,8,3,4,c);
    p.dot(-3,-1,light(c,.4));p.dot(-2,-1,c);
}
function herb(p,r,k) {
    const colors=r===0?[ink,0x13494c,0x176147,0x23965d,0x79d960,0xc0ee82]:crowns[r];
    p.shadow(8,3);
    for(let i=-3;i<=3;i++) {
        const x=i*4+int(-1,1),y=int(-18,-13)+Math.abs(i)*3;
        p.poly([0,2,x-3,y+4,x,y-2,x+3,y+4,2,1],colors[i>1?2:3],colors[0]);
        p.line(1,-2,x,y,colors[4]);p.dot(x,y,colors[5]);
    }
    for(let i=0;i<3;i++) {
        const x=i*6-6,y=-15-(i===1?5:0)+int(-1,1);
        p.line(0,0,x,y,colors[4]);
        p.ellipse(x,y,3,2,colors[0]);
        p.ellipse(x,y-1,2,1,r===0?0xffaf4b:jewels[r]);
        p.rect(x-1,y-3,2,2,silk);
    }
}
function mushroom(p,r,k) {
    p.shadow(10,4);
    for(const [x,y,w,h] of [[-3,-1,7,17],[5,1,5,10],[-9,2,4,8]]) {
        const c=r===0?0xe76446:jewels[r];
        p.rect(x-2,y-h+2,5,h-1,ink);p.rect(x-1,y-h+3,3,h-3,0xc3a485);
        p.line(x-1,y-2,x-1,y-h+5,silk);
        p.ellipse(x,y-h+4,w,Math.floor(w*.65),ink);
        p.ellipse(x,y-h+4,w-1,Math.floor(w*.65)-1,c);
        p.ellipse(x,y-h+6,w-1,1,dark(c,.52));
        p.rect(x-2,y-h+2,2,2,silk);
        p.dot(x+1,y-h+3,silk);
    }
}
function fish(p,k) {
    for(let i=0;i<3;i++) {
        const x=(i-1)*8, y=(i===1?-4:3)+k-1;
        const c=0x193b55;
        p.ellipse(x,y,5,2,c);p.poly([x+3,y,x+8,y-3,x+8,y+3],c);p.dot(x-3,y,0x83c7cf);
    }
    p.path([-16,2,-12,5,-6,6,3,6],0xabe1d8);
    p.path([-5,-7,5,-7,10,-6],0x78d5cd);
    p.path([10,7,16,5,18,3],0x5eb0bf);
    p.rect(-9,-2,4,1,silk);p.rect(4,5,3,1,0x74d1d4);
}
export function flora(add) {
    for(let r=0;r<7;r++) {
        add('tree:'+r,3,(p,k)=>{
            if([2,3,4,5].includes(r)) antler(p,r,k);
            else if(k===1 && r!==6) pine(p,r,k);
            else broad(p,r,k);
        });
        add('ore:'+r,2,(p,k)=>ore(p,r,k));
        add('bush:'+r,1,(p,k)=>bush(p,r,k));
        add('herb:'+r,1,(p,k)=>herb(p,r,k));
        add('mushroom:'+r,1,(p,k)=>mushroom(p,r,k));
    }
    add('fish',2,fish);
}
