// Small unfiltered pixel rasterizer. Geometry is in logical pixels, no antialiasing.
import { deflateSync, crc32 } from 'node:zlib'
import { writeFileSync } from 'node:fs'
export const ink = '20192b'
const colors = new Map()
function rgba(color){
  if (typeof color==='number') return color
  if (!colors.has(color)) colors.set(color, parseInt(color+(color.length===6?'ff':''),16))
  return colors.get(color)
}
function u32(n){const b=Buffer.alloc(4);b.writeUInt32BE(n>>>0);return b}
function chunk(type,data){
  const d=Buffer.concat([Buffer.from(type),data])
  return Buffer.concat([u32(data.length),d,u32(crc32(d))])
}
export class Canvas {
  constructor(width,height,bg=0) {
    this.w=width;this.h=height;this.data=new Uint32Array(width*height).fill(rgba(bg))
    this.origin(0,0)
  }
  origin(x,y,flip=1){this.x=Math.round(x);this.y=Math.round(y);this.f=flip}
  plot(x,y,color){
    x=this.x+this.f*Math.round(x);y=this.y+Math.round(y)
    if(x>=0&&x<this.w&&y>=0&&y<this.h) this.data[x+this.w*y]=rgba(color)
  }
  copy(canvas,ox,oy,factor=1){
    for(let y=0;y<canvas.h;y++)for(let x=0;x<canvas.w;x++){
      const c=canvas.data[x+canvas.w*y];if(!c)continue
      for(let j=0;j<factor;j++)for(let i=0;i<factor;i++)this.plot(ox+x*factor+i,oy+y*factor+j,c)
    }
  }
  // Edge pass is constrained to cardinal neighbors to preserve pin-sharp corners.
  edge(color=ink) {
    const d=this.data;const w=this.w;const before=d.slice();const edge=rgba(color)
    for(let i=0;i<d.length;i++)if(!d[i]&&(before[i-1]||before[i+1]||before[i-w]||before[i+w]))d[i]=edge
  }
  rect(color,x,y,w,h){
    for(let j=0;j<h;j++)for(let i=0;i<w;i++) this.plot(x+i,y+j,color)
  }
  dot(color,x,y){this.plot(x,y,color)}
  oval(color,x,y,w,h){
    for(let j=-h;j<=h;j++){
      const r=Math.floor((w+.33)*Math.sqrt(1-j*j/((h+.33)*(h+.33))))
      this.rect(color,x-r,y+j,2*r+1,1)
    }
  }
  line(color,...coords){
    for(let i=0;i<coords.length-2;i+=2){
      const [x,y,X,Y]=coords.slice(i,i+4)
      const n=Math.ceil(Math.max(1,Math.abs(X-x),Math.abs(Y-y)))
      for(let k=0;k<=n;k++)this.plot(x+(X-x)*k/n,y+(Y-y)*k/n,color)
    }
  }
  poly(color,...coords){
    const pts=coords.map(Math.round);const ys=pts.filter((p,i)=>i%2===1)
    for(let y=Math.min(...ys);y<=Math.max(...ys);y++){
      const xs=[]
      for(let i=0;i<pts.length;i+=2){
        const x0=pts[i],y0=pts[i+1],x1=pts[(i+2)%pts.length],y1=pts[(i+3)%pts.length]
        if((y0>y)!=(y1>y))xs.push(x0+(y-y0)*(x1-x0)/(y1-y0))
      }
      xs.sort((a,b)=>a-b)
      for(let k=0;k<xs.length;k+=2)for(let x=Math.round(xs[k]);x<=Math.round(xs[k+1]);x++)this.plot(x,y,color)
    }
    this.line(color,...pts,pts[0],pts[1])
  }
  save(file){
    const raw=Buffer.alloc(this.h*(this.w*4+1))
    for(let y=0;y<this.h;y++)for(let x=0;x<this.w;x++) raw.writeUInt32BE(this.data[x+y*this.w],y*(this.w*4+1)+1+x*4)
    const header=Buffer.concat([u32(this.w),u32(this.h),Buffer.from([8,6,0,0,0])])
    writeFileSync(file,Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',header),chunk('IDAT',deflateSync(raw,{level:9})),chunk('IEND',Buffer.alloc(0))]))
  }
}

// Palettes from shadow to highlight. Light from upper left.
const ramps={
  cream:'655673 a59497 d6c6ac f6e6bc fff8dc',
  scarlet:'551e40 9e2842 d84137 fa7136 ffc85b',
  steel:'312d4e 505178 717f9f a8bac5 e0eddd',
  bronze:'4c2b40 855038 bd7737 edaf4a ffe493',
  dusk:'231b38 352746 4f3b66 73527b 9e7184',
  moss:'203640 32534c 528261 8fbb72 cadd85',
  ash:'443241 72515a 9e7a73 c3957a edbf92',
  tea:'3b2330 63323b 985040 c16c46 f1a95d',
  pitch:'201a31 32273c 42334d 5f4c5b 927367',
  peony:'532344 85395c c95d72 e88983 ffc38e',
  lagoon:'192c3f 214a55 327275 5da79a 9ce0c3',
  indigo:'30254e 4d3978 7451a0 a282c4 d6b6e2',
  sky:'233658 37547a 487da6 70aac8 c3edec',
  skin1:'763744 a85f54 da8c66 f4b680 ffdba2',
  skin2:'612f45 884345 b86344 d68654 fbb667',
  skin3:'45233c 6a3242 88443f b96047 de8a53',
  skin4:'9e5254 c36a5a ed9b77 f9c894 ffe6b9'
}
for(const k in ramps)ramps[k]=ramps[k].split(' ')
export const p=ramps
export const costumes={
  hero: ['dusk','scarlet','cream','skin3','hood'],
  marcus:['lagoon','bronze','steel','skin2','hunter'],
  martha:['tea','moss','tea','skin1','apron'],
  lily:['moss','peony','bronze','skin2','flowers'],
  thomas:['sky','bronze','cream','skin3','chain'],
  garrett:['tea','steel','pitch','skin3','smith'],
  eldric:['indigo','sky','cream','skin1','wizard'],
  elena:['cream','lagoon','pitch','skin3','doctor'],
  rosalind:['peony','bronze','tea','skin4','glasses'],
  silas:['sky','bronze','tea','skin2','angler'],
  harold:['tea','bronze','ash','skin1','inn'],
  grimm:['steel','scarlet','ash','skin2','forge'],
  steel:['steel','bronze','pitch','skin2','guard'],
  wanderer:['indigo','lagoon','pitch','skin2','hood'],
}
export const visitors={
  server:['moss','bronze','ash','skin2','apron'],
  cleaner:['sky','cream','pitch','skin3','inn'],
  patron0:['lagoon','sky','bronze','skin3','apron'],
  patron1:['tea','cream','dusk','skin1','hood'],
  patron2:['moss','bronze','cream','skin2','smith'],
  patron3:['bronze','scarlet','tea','skin4','chain'],
  patron4:['peony','moss','cream','skin3','glasses'],
  patron5:['sky','dusk','pitch','skin1','guard'],
  patron6:['indigo','steel','ash','skin2','angler'],
  patron7:['dusk','peony','tea','skin1','inn'],
  worker0:['moss','bronze','ash','skin3','hunter'],
  worker1:['tea','sky','bronze','skin2','smith'],
  worker2:['bronze','sky','pitch','skin3','flowers'],
  worker3:['steel','lagoon','cream','skin1','guard']
}
export function wardrobe(id){return (costumes[id]||visitors[id]).map(k=>ramps[k]||k)}
