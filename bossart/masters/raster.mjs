// Original pixel tools for EDILAS. Coordinates resolve directly to texels.
// No font, external media or platform drawing dependency.
import {deflateSync, crc32} from 'node:zlib'
import {fileURLToPath} from 'node:url'
import {readFileSync, writeFileSync} from 'node:fs'
let colors = new Map()
export function color(c) {
 if (typeof c === 'number') return c >>> 0
 if (!colors.has(c)) {
  if(!/^[0-9a-f]{6}$/i.test(c)) throw Error('Invalid RGB '+c)
  colors.set(c, (0xff000000 | parseInt(c.slice(4),16)<<16 | parseInt(c.slice(2,4),16)<<8 | parseInt(c.slice(0,2),16))>>>0)
 }
 return colors.get(c)
}
export function mix(a,b,t) {
 a=color(a);b=color(b)
 t=Math.max(0,Math.min(1,t))
 const k=1-t, rgb=x=>Math.round(((a>>x)&255)*k+((b>>x)&255)*t)
 return (0xff000000 | rgb(0) | rgb(8)<<8 | rgb(16)<<16)>>>0
}
export function rng(seed=123){
 let state=seed
 return (lo=0,hi=1)=>{state=(Math.imul(1664525,state)+1013904223)>>>0;return lo+(hi-lo)*(state/4294967296)}
}
const u32=value=>{const b=Buffer.alloc(4);b.writeUInt32BE(value>>>0);return b}
function chunk(name,data){
 const content=Buffer.concat([Buffer.from(name),data])
 return Buffer.concat([u32(data.length),content,u32(crc32(content))])
}
export function bitmap(w,h) {
 const pixels=new Uint32Array(w*h)
 const pt=(x,y,c)=>{
  x=Math.round(x);y=Math.round(y)
  if(x>=0&&y>=0&&x<w&&y<h) pixels[y*w+x]=color(c)
 }
 const get=(x,y)=>x>=0&&y>=0&&x<w&&y<h?pixels[Math.round(y)*w+Math.round(x)]:0
 const rect=(x,y,dx,dy,c)=>{
  let x0=Math.max(0,Math.round(x)), x1=Math.min(w,Math.round(x+dx))
  if(x1<=x0)return
  c=color(c)
  for(let a=Math.max(0,Math.round(y));a<Math.min(h,Math.round(y+dy));a++)pixels.fill(c,a*w+x0,a*w+x1)
 }
 const oval=(x,y,r,s,c)=>{
  if(s<=0||r<=0) return
  for(let i=Math.ceil(y-s);i<=Math.floor(y+s);i++){
   const a=r*Math.sqrt(Math.max(0,1-((i-y)/s)**2))
   rect(Math.round(x-a),i,Math.round(x+a)-Math.round(x-a)+1,1,c)
  }
 }
 const line=(x,y,x1,y1,c,r=1)=>{
  const n=Math.max(1,Math.ceil(Math.max(Math.abs(x-x1),Math.abs(y-y1))))
  for(let i=0;i<=n;i++){
   const a=x+(x1-x)*i/n,b=y+(y1-y)*i/n
   if(r<=1)pt(a,b,c);else oval(Math.round(a),Math.round(b),r-1,r-1,c)
  }
 }
 const path=(p,c,r=1,close=false)=>{
  for(let i=2;i<p.length;i+=2)line(...p.slice(i-2,i+2),c,r)
  if(close)line(...p.slice(-2),...p.slice(0,2),c,r)
 }
 const poly=(p,c,outline)=>{
  const ys=p.filter((_,i)=>i%2)
  for(let y=Math.max(0,Math.ceil(Math.min(...ys)));y<=Math.min(h-1,Math.floor(Math.max(...ys)));y++){
   let cuts=[]
   for(let i=0;i<p.length;i+=2){
    const x1=p[i],y1=p[i+1],x2=p[(i+2)%p.length],y2=p[(i+3)%p.length]
    if((y1>y)!=(y2>y))cuts.push(x1+(y-y1)*(x2-x1)/(y2-y1))
   }
   cuts.sort((a,b)=>a-b)
   for(let i=1;i<cuts.length;i+=2)rect(Math.round(cuts[i-1]),y,Math.round(cuts[i])-Math.round(cuts[i-1])+1,1,c)
  }
  path(p,outline??c,1,true)
 }
 const copy=(src,x,y,overlay=false)=>{
  for(let i=0;i<src.h;i++)for(let j=0;j<src.w;j++){
   const c=src.pixels[i*src.w+j]
   if(!overlay||c)pt(j+x,i+y,c)
  }
 }
 const halo=(x,y,r,c,a=0.6)=>{
  for(let j=Math.max(0,Math.floor(y-r));j<=Math.min(h-1,y+r);j++)
   for(let i=Math.max(0,Math.floor(x-r));i<=Math.min(w-1,x+r);i++){
    const k=1-Math.hypot(i-x,j-y)/r
    if(k>0 && get(i,j))pt(i,j,mix(get(i,j),c,a*k*k))
   }
 }
 const encode=()=>{
  const bytes=Buffer.alloc(h*(w*4+1))
  for(let i=0;i<h;i++)Buffer.from(pixels.buffer,i*w*4,w*4).copy(bytes,i*(w*4+1)+1)
  const header=Buffer.concat([u32(w),u32(h),Buffer.from([8,6,0,0,0])])
  return Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',header),chunk('IDAT',deflateSync(bytes,{level:9})),chunk('IEND',Buffer.alloc(0))])
 }
 return {w,h,pixels,get,pt,rect,oval,line,poly,path,copy,halo,encode}
}

// By default compare each result to the project without replacing any file.
// --write is a deliberate opt-in for an artist regenerating these originals.
export function emit(bitmap, name) {
 const dest = fileURLToPath(new URL('../tiles/'+name+'.png',import.meta.url))
 const bytes = bitmap.encode()
 if(process.argv.includes('--write')) writeFileSync(dest,bytes)
 else if (!readFileSync(dest).equals(bytes)) throw Error('Out of date asset '+name)
 console.log(process.argv.includes('--write')?'wrote':'identical', name, bytes.length)
}
