// Original EDILAS pixel brush. Integer cell centers, hard edges, no canvas or library dependencies.
import {deflateSync, crc32} from 'node:zlib';

let state = 1;
export function reseed(tag) {
    state = 0x811c9dc5;
    for (const c of tag) state = Math.imul(state ^ c.charCodeAt(0), 16777619);
}
export function int(a, b) {
    state ^= state << 13;
    state ^= state >>> 17;
    state ^= state << 5;
    return a + Math.floor((state >>> 0) / 4294967296 * (b + 1 - a));
}
export const pick = arr => arr[int(0, arr.length - 1)];
export const palette = str => str.split(' ').map(s => parseInt(s, 16));
export function mix(a,b,t) {
    const lerp = s => Math.round(((a >>> s) & 255) * (1 - t) + ((b >>> s) & 255) * t) << s;
    return lerp(16) | lerp(8) | lerp(0);
}
export const dark = (a,t=.22) => mix(a, 0x160f2b, t);
export const light = (a,t=.22) => mix(a, 0xffefae, t);
export const ink = 0x211b30;
export const [bark, cedar, oak, birch, straw] = palette('412536 733c34 a8613d d89351 f4c572');
export const [slate, flint, steel, bone] = palette('3b374b 565265 858093 b8b2b3');
export const [brick, flame, gold, silk] = palette('943648 e66638 ffa837 fff0ae');

const word = n => { const b = Buffer.alloc(4); b.writeUInt32BE(n); return b; };
function chunk(name, data) {
    const d = Buffer.concat([Buffer.from(name),data]);
    return Buffer.concat([word(data.length), d, word(crc32(d))]);
}
export class Brush {
    constructor(w=256, h=256, x=w/2, y=h*3/4) {
        this.w=w; this.h=h;
        this.x=x; this.y=y;
        this.data=Buffer.alloc(w*h*4);
    }
    dot(x,y,c,alpha=255) {
        if(this.maskDiamond && Math.abs(Math.round(x)*2+1)+Math.abs(Math.round(y)*4+2)>=64) return;
        const u=Math.round(x+this.x), v=Math.round(y+this.y);
        if (u < 0 || v < 0 || u>=this.w || v>=this.h) throw new Error('out of bounds '+u+','+v);
        const i=(v*this.w+u)*4;
        if (alpha<255 && this.data[i+3]) {
            const oa=this.data[i+3]*(1-alpha/255);
            c=mix(this.data.readUInt32BE(i)>>>8,c,alpha/(alpha+oa));
            alpha=Math.round(oa+alpha);
        }
        this.data.writeUInt32BE((c*256+alpha)>>>0, i);
    }
    line(x,y,a,b,c,w=1,alpha=255) {
        const length=Math.max(Math.abs(x-a),Math.abs(y-b),1);
        for(let i=0;i<=length;i++) {
            const u=x+(a-x)*i/length, v=y+(b-y)*i/length;
            if(w===1) this.dot(u,v,c,alpha);
            else this.rect(u-(w>>1),v-(w>>1),w,w,c,alpha);
        }
    }
    rect(x,y,w,h,c,alpha=255) {
        for(let v=0;v<h;v++) for(let u=0;u<w;u++) this.dot(x+u,y+v,c,alpha);
    }
    ellipse(x,y,rx,ry,c,alpha=255) {
        for(let dy=-ry; dy<=ry; dy++) {
            const dx=Math.floor(rx*Math.sqrt(1-(dy/(ry+.35))**2)+.15);
            this.rect(x-dx,y+dy,2*dx+1,1,c,alpha);
        }
    }
    path(points,c,width=1) {
        for(let i=2;i<points.length;i+=2) this.line(...points.slice(i-2,i+2),c,width);
    }
    poly(points,c,border=null,alpha=255) {
        const ys=points.filter((v,i)=>i%2);
        const ring=points.concat(points.slice(0,2));
        for(let y=Math.min(...ys); y<=Math.max(...ys); y++) {
            const cuts=[];
            for(let i=0;i<points.length;i+=2) {
                const [a,b,u,v]=ring.slice(i,i+4);
                if((b<=y&&v>y)||(v<=y&&b>y)) cuts.push(a+(u-a)*(y-b)/(v-b));
            }
            cuts.sort((a,b)=>a-b);
            for(let i=0; i<cuts.length; i+=2) {
                const x0=Math.ceil(cuts[i]), x1=Math.floor(cuts[i+1]);
                this.rect(x0,y,x1-x0+1,1,c,alpha);
            }
        }
        if(border!==null) this.path(ring,border);
    }
    // Pixel-accurate rhombus. Opposing scanlines tile at every odd and even row.
    diamond(x,y,r,c,alpha=255) {
        for(let v=-r/2;v<r/2;v++) {
            const dx=r-Math.abs(2*v+1);
            this.rect(x-dx,y+v,dx*2,1,c,alpha);
        }
    }
    cube(x,y,r,h,c,edge=ink) {
        this.poly([x-r,y,x,y+r/2,x,y+r/2-h,x-r,y-h],c,edge);
        this.poly([x+r-1,y,x,y+r/2,x,y+r/2-h,x+r-1,y-h],dark(c,.4),edge);
        this.diamond(x,y-h,r,edge);
        if (r>=4) this.diamond(x,y-h,r-2,light(c,.36));
    }
    shadow(rx=15,ry=6,x=2,y=1) {
        this.ellipse(x+3,y+1,rx+3,ry+1,0x1d132d,49);
        this.ellipse(x,y,rx,ry,0x170f29,82);
    }
    glow(x,y,r,c=gold,alpha=75) {
        for(let dy=-r;dy<=r;dy++) for(let dx=-r;dx<=r;dx++) {
            const t=1-Math.sqrt(dx*dx+dy*dy)/r;
            if(t>0) this.dot(x+dx,y+dy,c,Math.round(alpha*t*t));
        }
    }
    trim() {
        let l=this.w,r=0,t=this.h,b=0;
        for(let y=0;y<this.h;y++) for(let x=0;x<this.w;x++) if(this.data[(y*this.w+x)*4+3]) {
            l=Math.min(l,x);r=Math.max(r,x);t=Math.min(t,y);b=Math.max(b,y);
        }
        if (l>r) throw new Error('empty picture');
        const pic=new Brush(r-l+1,b-t+1,this.x-l,this.y-t);
        for(let y=t;y<=b;y++) this.data.copy(pic.data,(y-t)*pic.w*4,(y*this.w+l)*4,(y*this.w+r+1)*4);
        return pic;
    }
    place(p,x,y,blend=false) {
        for(let v=0;v<p.h;v++) {
            if(!blend) p.data.copy(this.data,((y+v)*this.w+x)*4,v*p.w*4,(v+1)*p.w*4);
            else for(let u=0;u<p.w;u++) {
                const i=(v*p.w+u)*4;
                if(p.data[i+3]) this.dot(u+x-p.x,v+y-p.y,p.data.readUInt32BE(i)>>>8,p.data[i+3]);
            }
        }
    }
    png() {
        const ihdr=Buffer.concat([word(this.w),word(this.h),Buffer.from([8,6,0,0,0])]);
        const raw=Buffer.alloc(this.h*(this.w*4+1));
        for(let y=0;y<this.h;y++) this.data.copy(raw,y*(this.w*4+1)+1,y*this.w*4,(y+1)*this.w*4);
        return Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',ihdr),
            chunk('IDAT',deflateSync(raw,{level:9})),chunk('IEND',Buffer.alloc(0))]);
    }
}
