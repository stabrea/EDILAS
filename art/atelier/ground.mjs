import {palette, ink, dark, light, mix, int, pick, cedar, oak, birch, straw, bark, gold, silk} from './brush.mjs';

// Three values for open ground, two for cut stone and a distinct regional vein.
const soil = [
    '365745 52774c 84994c 79654e ab885a eed18a',
    '2a3447 415446 738457 534252 816469 b3e972',
    '382c3a 52404a 79605c 674750 a0644e ff7841',
    '21405a 30645f 478776 416471 709388 83ffe0',
    '995f52 c18f69 e5be84 a96e56 d89460 ffe1ac',
    '211f39 373053 524576 46375e 735b8c c891ff',
    '2c6251 50935d 94bc5b ab935a e2c488 fff6bc'
].map(palette);
const liquid = [
    '19384d 225a67 358686 74c6ae aee2bb',
    '212035 2e3953 366362 6f9970 d2e27a',
    '2a2233 412e4b 5a455f 7d5970 c7806d',
    '132948 1c5068 177980 49a598 65e3c6',
    '4d3d52 6d5c69 998577 b9b487 f3dd9c',
    '130f23 1a172c 2b2249 47337f ac79ed',
    '24587c 2f8696 3babad 91e6ca ffe699'
].map(palette);
const stone = [
    '292636 3a3748 504957 645866 8a7676',
    '251f36 312e42 413f52 546455 86aa79',
    '231a2c 3d2838 593540 734748 c46746',
    '182036 273c50 325061 4c7273 88b69d',
    '4a3441 68464a 8b6050 bc835c d59f6c',
    '18132f 2b2245 393058 564382 ac75d3',
    '383244 62565c 8a7864 b8946b ffe9ae'
].map(palette);
function vein(p,x,y,color) {
    for(const side of [-1,1]) {
        let u=x,v=y;
        for(let j=0;j<4;j++) {
            const a=u+int(2,5)*side, b=v+int(-2,2);
            p.line(u,v,a,b,dark(color,.65),2);
            p.line(u,v,a,b,color);
            u=a;v=b;
        }
    }
}
function pebble(p,x,y,size,c) {
    p.rect(x-size,y-1,size*2+1,3,dark(c,.43));
    p.rect(x-size-1,y,size*2+3,1,dark(c,.34));
    p.rect(x-size,y-1,size*2+1,2,c);
    p.line(x-size,y-1,x-1,y-1,light(c,.3));
}
function blades(p,x,y,c,l,flower) {
    p.line(x-4,y,x+4,y,c);
    for(let i=0;i<4;i++) {
        const u=x+i*2-4,h=int(1,4);
        p.line(u,y,u+1,y-h,dark(c,.2));
        p.line(u+1,y-1,u+2,y-h,l);
    }
    if(flower) {
        p.rect(x-2,y-4,2,2,dark(flower,.32));
        p.rect(x-3,y-5,2,2,flower);
        p.dot(x-2,y-5,light(flower,.4));
        p.dot(x+2,y-3,flower);
    }
}
function field(p,g,r,k) {
    const [d,c,l,low,high,accent]=soil[r];
    if(g==='grass') {
        const base=mix(c,k%2?l:d,.06);
        p.diamond(0,0,32,base);
        for(let i=0;i<11;i++) {
            const y=int(-10,10), w=21-2*Math.abs(y), x=int(-w,w);
            const stain=mix(base,pick([l,d]),int(6,17)/100);
            p.ellipse(x,y,int(4,7),int(1,2),stain);
            p.rect(x-2,y-2,4,1,stain);
        }
        for(let i=0;i<11;i++) {
            const y=int(-13,13), w=27-2*Math.abs(y), x=int(-w,w);
            p.rect(x,y,int(1,3),1,mix(base,pick([l,d]),int(16,39)/100));
        }
        if([2,4,5].includes(r)) {
            if(k===1 || k===6) vein(p,int(-3,4),0,r===5?mix(c,accent,.36):d);
            if(k===4) {
                if(r===4) for(let j=0;j<4;j++) {
                    p.path([-3+j*4,4-j,-4+j*4,j-2,-1+j*4,j-4],light(l,.2));
                    p.dot(-4+j*4,j-1,d);
                }
                else for(let j=0;j<4;j++) p.dot(int(-12,12),int(-6,5),accent);
            }
            if(k%3===0) for(let i=0;i<3;i++) pebble(p,int(-12,12),int(-5,6),int(1,3),l);
        } else if(k<7) {
            const x0=int(-11,11),y0=int(-4,4);
            const flower=r===0?pick([0xfcc86b,0xf7e9bb,0xed9268]):accent;
            for(let i=0;i<1+(k===1||k===6?2:0);i++) {
                blades(p,x0+int(-5,6),y0+int(-2,2),mix(d,c,.36),mix(c,l,.68),k===1||k===5?flower:null);
            }
        }
        return;
    }
    if(g==='water') {
        const [a,b,f,h,z]=liquid[r];
        p.diamond(0,0,32,b);
        for(let i=0;i<12;i++) {
            const y=int(-11,11),w=23-2*Math.abs(y),x=int(-w,w);
            const len=int(2,6);
            p.rect(x-1,y,len,1,pick([a,f,b]));
            if(i<3) p.rect(x+1,y+1,3,1,i===0&&k%2?h:f);
        }
        if(k===1 || k===4) {
            p.path([-10,1,-7,1,-6,0,3,0,4,-1,10,-1],h);
            p.rect(-3,0,3,1,z);
            p.rect(9,1,3,1,h);
        }
        return;
    }
    const [a,b,f,h,z]=stone[r];
    const rough=g==='stone';
    const base=rough?h:high;
    p.diamond(0,0,32,rough?f:mix(low,high,.74));
    for(let i=-2;i<=2;i++) for(let j=-2;j<=2;j++) {
        const x=(i-j)*6, y=(i+j)*3;
        const tile=mix(base,int(0,1)?dark(base,.58):light(base,.52),int(2,36)/100);
        if(rough) {
            p.diamond(x,y,6,tile);
            p.rect(x-3,y-1,3,1,light(tile,.12));
        } else if(int(0,4)===0) {
            p.diamond(x,y,6,mix(tile,low,.34));
            p.rect(x-2,y-2,3,1,light(tile,.2));
        }
        if(int(1,4)===1) p.rect(x-2,y,2,1,mix(tile,rough?b:low,.5));
    }
    if(!rough && k<3) {
        pebble(p,7+k,3-k,1,light(high,.05));
        p.rect(4+k,4-k,2,1,low);
    }
}
function hazard(p,r,iso) {
    const [,mid,,, ,accent]=soil[r];
    const c=r===2?0xff7d32:r===1?0xb9dc54:r===3?0x38d7c7:r===5?0xc890ff:0xff7455;
    const gutter=dark(mid,.73);
    if(iso) p.diamond(0,0,32,gutter); else p.rect(-16,-16,32,32,gutter);
    const x0=iso?18:11;
    for(let i=0;i<10;i++) {
        const x=int(-x0,x0),y=int(-6,5);
        p.ellipse(x,y,int(2,4),int(1,2),mix(mid,c,.3));
        p.rect(x-1,y,int(1,4),1,c);
    }
    const outer=dark(c,.25);
    const m=iso?2:1;
    p.path([-10*m,0,0,-10,10*m,0,0,10,-10*m,0],outer,2);
    p.path([-10*m,0,0,-10,10*m,0,0,10,-10*m,0],light(c,.35));
    for(const i of [-1,1]) {
        p.path([i*3*m,-7,i*6*m,-4,i*8*m,-4],c);
        p.path([i*3*m,7,i*6*m,4,i*8*m,4],c);
    }
    if(r===2) {
        p.poly([-6,3,-4,-4,-2,0,2,-9,3,-3,5,-5,6,3,1,6],c,gutter);
        p.poly([-2,4,0,-2,3,4,1,5],0xffefa3);
    } else {
        for(let i=-1;i<=1;i++) {
            const x=i*5;
            p.poly([x-3,4,x, -7+Math.abs(i)*3,x+2,4],outer,gutter);
            p.line(x-2,3,x, -6+Math.abs(i)*3,light(c,.54));
        }
    }
}
function block(p,x,y,w,h,a,b,f,z) {
    p.rect(x,y,w,h,a);
    p.rect(x+1,y,w-2,h-1,b);
    p.rect(x,y+2,w-1,h-4,b);
    p.rect(x+1,y,w-2,1,f);
    p.rect(x+1,y+1,1,h-3,mix(b,f,.6));
    for(let i=0;i<4;i++) {
        const u=int(2,w-4),v=int(2,h-3);
        p.rect(x+u,y+v,int(1,2),1,mix(b,pick([z,a]),.21));
    }
}
function mine(p,g,r,k) {
    const [a,b,f,h,z]=stone[r];
    if(g==='wall') {
        p.rect(-16,-16,32,32,ink);
        block(p,-16,5,16,9,ink,a,b,f);block(p,0,5,16,9,ink,a,b,f);
        block(p,-16,-4,9,10,ink,b,f,h);
        block(p,-7,-4,23,10,ink,b,f,h);
        block(p,-16,-16,18,14,ink,dark(f),h,z);
        block(p,2,-16,14,14,ink,dark(f),h,z);
        p.rect(-16,-2,32,2,b);
        p.rect(-16,-3,32,1,h);
        if(k===0) p.path([3,-14,8,-12,6,-7,9,-5],a);
        if(k===3) for(let i=0;i<5;i++) {
            const x=int(-12,12);
            p.rect(x,-4,2,int(3,9),r===1?0x515c42:a);
        }
    } else if (g==='water') {
        const [q,m,y,v]=liquid[r];
        p.rect(-16,-16,32,32,m);
        for(let i=0;i<19;i++) p.rect(int(-16,10),int(-16,14),int(2,6),1,pick([q,y,y,v]));
    } else {
        const v=dark(f,.22);
        p.rect(-16,-16,32,32,b);
        for(let x=-16;x<=0;x+=16) for(let y=-16;y<=0;y+=16) {
            const tone=mix(v,k%2?b:h,int(0,16)/100);
            block(p,x,y,16,16,dark(b,.13),tone,mix(tone,h,.49),f);
        }
        if(k===1) p.path([-13,-16,-12,-11,-6,-7,-8,-3,-4,0,-1,0,4,5],dark(b,.14));
        if(k===2) for(let i=0;i<5;i++) pebble(p,int(-10,10),int(-10,10),int(1,2),f);
        if(r===1&&k===3) blades(p,3,9,b,0x768d59);
        if(r===5&&k===3) for(let i=0;i<7;i++) p.dot(int(-10,10),int(-10,10),z);
    }
}
function room(p,g,k) {
    if(g==='wall') {
        p.rect(-16,-16,32,32,ink);
        for(let i=-16;i<16;i+=8) {
            p.rect(i,-15,7,27,cedar);p.rect(i,-15,2,27,oak);
            p.rect(i+4,-15,1,27,bark);
        }
        p.rect(-16,-16,32,6,bark);p.rect(-16,-16,32,2,birch);
        p.rect(-16,8,32,3,bark);p.rect(-16,8,32,1,oak);
        if(k===1) {
            p.rect(-12,-14,24,28,ink);
            p.rect(-11,-13,22,25,oak);
            p.rect(-9,-11,18,21,ink);
            p.rect(-8,-10,16,19,gold);
            p.rect(-7,-9,13,15,silk);
            p.rect(-1,-10,2,19,bark);p.rect(-8,-3,17,2,bark);
            p.rect(-12,11,24,1,straw);
        } else {
            p.rect(10,-16,6,32,ink);p.rect(11,-16,4,31,oak);
            p.rect(11,-16,1,31,birch);
            p.rect(12,-12,2,2,ink);p.rect(12,9,2,2,ink);
        }
    } else {
        p.rect(-16,-16,32,32,bark);
        for(let y=-16;y<16;y+=8) {
            const c=mix(cedar,birch,int(12,38)/100);
            p.rect(-16,y,32,7,c);p.rect(-16,y,32,1,light(c,.12));
            if(int(0,2)===0) {
                const x=int(-12,11);
                p.rect(x,y,1,7,bark);p.dot(x+2,y+3,bark);p.dot(x-2,y+3,bark);
            }
            for(let i=0;i<3;i++) p.rect(int(-16,5),y+int(1,6),int(2,11),1,mix(c,bark,.22));
        }
    }
}
export function grounds(add) {
    add("r:road",3,rug);
    for(let r=0;r<7;r++) {
        for(const g of ['grass','road','stone','water','hazard']) {
            add('f:'+g+':'+r,g==='grass'?10:g==='hazard'?1:5,(p,k)=>g==='hazard'?hazard(p,r,true):field(p,g,r,k));
        }
        for(const g of ['stone','wall','water','hazard']) {
            add('d:'+g+':'+r,g==='hazard'?1:4,(p,k)=>g==='hazard'?hazard(p,r,false):mine(p,g,r,k));
        }
    }
    for(const g of ['stone','wall']) add('r:'+g,5,(p,k)=>room(p,g,k));
}

// Three adjoining panels on the central lane of each house.
export function rug(p,k) {
    const edge=k===0?-1:k===2?1:0;
    p.rect(-16,-16,32,32,0x813445);
    for(let y=-16;y<16;y+=4) p.rect(-16,y,32,1,0x873949);
    if(edge) {
        const x=-16*edge;
        for(const offset of [1,4,10]) p.line(x+offset*edge,-16,x+offset*edge,15,0xb96550);
        const tip=15*edge;
        p.rect(Math.min(tip,tip-2*edge),-16,3,32,bark);
        p.line(tip-3*edge,-16,tip-3*edge,15,birch);
        p.line(tip-8*edge,-16,tip-8*edge,15,birch);
        for(let y=-16;y<16;y+=4) p.line(tip-4*edge,y,tip-7*edge,y+3,straw);
        p.path([-4,-16,4,0,-4,15],0xbb5544);
        p.path([4,-16,-4,0,4,15],0xbb5544);
    } else {
        for(let n of [5,12,15]) {
            const c=n===12?0xc2674f:0xab4947;
            p.path([0,-n,n,0,0,n,-n,0,0,-n],c);
        }
        p.rect(-1,-1,3,3,birch);
    }
}
