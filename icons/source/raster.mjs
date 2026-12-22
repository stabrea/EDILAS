// Tiny pixel brush for authored integer coordinates. No fonts or external images.
import {deflateSync} from 'node:zlib'
import {writeFileSync} from 'node:fs'
import {dirname,join} from 'node:path'
import {fileURLToPath} from 'node:url'
export const dir=dirname(fileURLToPath(import.meta.url))
export const pixels=(w,h)=>Array.from({length:h},()=>Array(w).fill(null))
let out, ox=0, oy=0
export function use(canvas){out=canvas; offset()}
export function offset(x=0,y=0){ox=x;oy=y}
export function dot(c,x,y){
  const i=Math.round(x)+ox,j=Math.round(y)+oy
  if(i<0||i>=out[0].length||j<0||j>=out.length) throw Error('pixel outside canvas '+[i,j])
  out[j][i]=c
}
export function pts(c,...pairs){ for(let i=0;i<pairs.length;i+=2)dot(c,pairs[i],pairs[i+1]) }
export function box(c,x,y,w,h){
  if(w<1||h<1) throw Error('negative size')
  for(let i=0;i<h;i++)for(let j=0;j<w;j++)dot(c,x+j,y+i)
}
export function line(c,...coords){
  for(let i=2;i<coords.length;i+=2){
    const [x,y,X,Y]=coords.slice(i-2,i+2)
    const n=Math.max(1,Math.abs(X-x),Math.abs(Y-y))
    for(let k=0;k<=n;k++) dot(c,x+(X-x)*k/n,y+(Y-y)*k/n)
  }
}
export function poly(c,...coords){
  const yy=coords.filter((_,i)=>i%2)
  const loop=coords.concat(coords.slice(0,2))
  for(let y=Math.min(...yy);y<=Math.max(...yy);y++){
    const edges=[]
    for(let i=2;i<loop.length;i+=2){
      const [x0,y0,x1,y1]=loop.slice(i-2,i+2)
      if((y0>y)!=(y1>y)) edges.push(x0+(y-y0)*(x1-x0)/(y1-y0))
    }
    edges.sort((a,b)=>a-b)
    for(let i=1;i<edges.length;i+=2)
      for(let x=Math.ceil(edges[i-1]);x<=edges[i];x++) dot(c,x,y)
  }
  line(c,...loop)
}
export function disc(c,x,y,rx,ry=rx){
  for(let i=-rx;i<=rx;i++)for(let j=-ry;j<=ry;j++)
    if(i*i/(rx+.15)**2+j*j/(ry+.15)**2<=1)dot(c,x+i,y+j)
}
export function rim(c){
  const prev=out.map(row=>row.slice())
  for(let y=0;y<prev.length;y++)for(let x=0;x<prev[0].length;x++){
    if(!prev[y][x]) continue
    for(const [dx,dy] of [[-1,0],[1,0],[0,1],[0,-1]])
      if(!prev[y+dy]?.[x+dx])dot(c,x+dx,y+dy)
  }
}
export function stamp(img,x,y,z=1){
  for(let j=0;j<img.length;j++)for(let i=0;i<img[0].length;i++)if(img[j][i])box(img[j][i],x+i*z,y+j*z,z,z)
}
export function blend(a,b,f){
  f=Math.min(1,Math.max(0,f))
  let px=0
  for(const s of [16,8,0])px|=Math.round(((a>>s)&255)*(1-f)+((b>>s)&255)*f)<<s
  return px
}
const uint=n=>{const buf=Buffer.alloc(4);buf.writeUInt32BE(n>>>0);return buf}
function chunk(label,data){
  const all=Buffer.concat([Buffer.from(label),data])
  let crc=0xffffffff
  for(const b of all){
    crc^=b
    for(let k=0;k<8;k++)crc=(crc>>>1)^((crc&1)?0xedb88320:0)
  }
  return Buffer.concat([uint(data.length),all,uint(~crc)])
}
export function png(file,canvas=out){
  const w=canvas[0].length,h=canvas.length
  const bytes=Buffer.alloc(h*(1+4*w))
  let i=0
  for(const row of canvas){
    i++
    for(const px of row){
      if(px!=null&&!Number.isInteger(px)) throw Error('invalid pixel')
      bytes[i++]=px>>16;bytes[i++]=px>>8;bytes[i++]=px;bytes[i++]=px==null?0:255
    }
  }
  writeFileSync(join(dir,file),Buffer.concat([
    Buffer.from([137,80,78,71,13,10,26,10]),
    chunk('IHDR',Buffer.concat([uint(w),uint(h),Buffer.from([8,6,0,0,0])])),
    chunk('IDAT',deflateSync(bytes,{level:9})),chunk('IEND',Buffer.alloc(0))
  ]))
}
