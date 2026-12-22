import { writeFileSync } from "node:fs";
import { crc32, deflateSync } from "node:zlib";
function u32(n){const b=Buffer.alloc(4);b.writeUInt32BE(n);return b;}
function chunk(type,data){
  let p=Buffer.concat([Buffer.from(type),data]);
  return Buffer.concat([u32(data.length),p,u32(crc32(p))]);
}
export function write(rgb,w,h,name){
  let raw=Buffer.alloc((w*3+1)*h);
  for(let i=0,j=0;i<rgb.length;i++){
    if(i%w===0)raw[j++]=0;
    raw[j++]=rgb[i]>>16; raw[j++]=(rgb[i]>>8)&255; raw[j++]=rgb[i]&255;
  }
  writeFileSync(new URL(name,import.meta.url),Buffer.concat([
    Buffer.from("89504e470d0a1a0a","hex"),
    chunk("IHDR",Buffer.concat([u32(w),u32(h),Buffer.from([8,2,0,0,0])])),
    chunk("IDAT",deflateSync(raw,{level:9})),chunk("IEND",Buffer.alloc(0))
  ]));
}
