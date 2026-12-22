// EDILAS. The broken halo, with the Seed of the World suspended in the breach.
import {pixels,use,dot,box,line,poly,pts,stamp,png,blend} from './raster.mjs'
const e=pixels(64,64)
use(e)
const iron=0x1f5254, low=0x16383e, night=0x0a1b28, depth=0x06111f,
  jasper=0x56c7ae, mint=0xb1f7d5, amber=0xce7e3c, corn=0xf6bd59, ivory=0xffed9e, pearl=0xffffe3
for(let y=0;y<64;y++)for(let x=0;x<64;x++){
  const r=Math.hypot(x-31.5,y-29)
  const d=Math.hypot(Math.max(0,Math.abs(x-31.5)-18),Math.max(0,Math.abs(y-31.5)-18))
  if(d>13.7)continue
  const a=blend(0x2e7167,depth,r/37)
  dot(d>12.6?0x28706a:blend(a,iron,0.08*((x+y)%2)),x,y)
}
function half(color,...p){
  line(color,...p)
  line(color,...p.map((v,i)=>i%2===0?63-v:v))
}
function blades(color,...p){
  poly(color,...p)
  poly(color,...p.map((v,i)=>i%2===0?63-v:v))
}
function sparks(color,...p){pts(color,...p);pts(color,...p.map((v,i)=>i%2===0?63-v:v))}
half(iron,5,24,9,20,9,16,17,8,23,8)
half(low,5,40,9,44,9,48,16,55,23,55)
half(iron,13,41,9,37,9,27,17,19)
half(jasper,18,44,14,40,14,39)
half(jasper,17,29,17,24,24,17,27,17)
sparks(corn,12,12,4,31,16,50,24,54,22,45,9,39)
sparks(jasper,6,28,14,53,27,5,20,11,23,48)
sparks(ivory,20,28,19,40)
blades(amber,28,10,16,13,8,24,8,35,14,42,25,47,14,36,13,26,20,17,28,14)
blades(corn,28,10,16,13,8,24,8,33,14,40,20,43,11,34,11,25,19,16,28,12)
half(ivory,28,10,16,13,8,24,8,32)
half(pearl,24,12,18,14,14,18)
blades(corn,4,30,12,28,19,31,12,33)
half(ivory,6,30,12,28,18,31)
blades(ivory,14,12,21,13,21,19)
blades(amber,14,12,21,15,21,19)
half(corn,25,25,23,19,29,22)
blades(amber,31,4,34,12,31,23,29,14,22,11,29,10)
blades(corn,31,4,31,19,29,12,22,11,29,10)
half(pearl,31,4,30,10,24,11)
blades(night,31,17,43,32,31,51,19,32)
blades(corn,31,17,43,32,31,49,20,32)
blades(depth,31,23,39,32,31,44,24,32)
half(pearl,31,17,20,32,31,48)
half(ivory,29,22,21,32)
half(amber,23,33,31,45)
blades(jasper,31,26,36,32,31,40,27,32)
poly(mint,31,26,31,38,27,32)
line(pearl,31,26,28,32,30,35)
box(pearl,30,31,3,2)
blades(corn,28,42,31,47,31,57,29,50)
half(ivory,28,44,31,51,31,57)
blades(corn,29,53,31,57,31,60)
half(amber,25,51,31,57)
sparks(pearl,31,60,13,29,16,17,27,13)
const dest=pixels(256,256)
use(dest); stamp(e,0,0,4)
png('../emblem.png')
