// "The Last Chimney", a 640 by 360 pixel painting with bleed for wider/taller screens.
// All coordinates use the inner canvas. Rebuild with Node 22+ from any directory.

const W=896, H=512, L=-128, R=W+L, T=-76, B=H+T;
const rgb = new Uint32Array(W*H);
let seed = 1672961;
const unit=()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/0x100000000);
const rand=(a,b)=>Math.floor(a+unit()*(b+1-a)), any=a=>a[rand(0,a.length-1)];
const {abs,sin,cos,PI,max,min,hypot,round,floor,pow,exp,atan2}=Math, TAU=PI*2;
const sat=n=>min(max(n,0),1), soft=n=>(n=sat(n),n*n*(3-2*n));
function mix(a,b,f){
  f=sat(f);
  return (round((a>>16)*(1-f)+(b>>16)*f)<<16) |
         (round(((a>>8)&255)*(1-f)+((b>>8)&255)*f)<<8) |
          round((a&255)*(1-f)+(b&255)*f);
}
function gradient(stops,t){
  for(let i=1;i<stops.length;i++) if(t<=stops[i][0])
    return mix(stops[i-1][1],stops[i][1],(t-stops[i-1][0])/(stops[i][0]-stops[i-1][0]));
  return stops.at(-1)[1];
}
const index=(x,y)=>(round(y)-T)*W+round(x)-L;
const get=(x,y)=>rgb[index(x,y)]||0;
function pt(x,y,c,f=1){
  x=round(x);y=round(y); if(x<L||x>=R||y<T||y>=B||f<=0)return;
  const i=index(x,y);rgb[i]=f>=1?c:mix(rgb[i],c,f);
}
function box(x,y,w,h,c,f=1){
  for(let dy=0;dy<h;dy++)for(let dx=0;dx<w;dx++)pt(x+dx,y+dy,c,f);
}
function line(x,y,u,v,c,f=1){
  const steps=max(1,round(max(abs(u-x),abs(v-y))));
  for(let n=0;n<=steps;n++)pt(x+(u-x)*n/steps,y+(v-y)*n/steps,c,f);
}
function stroke(c,p,f=1){
  for(let i=2;i<p.length;i+=2)line(p[i-2],p[i-1],p[i],p[i+1],c,f);
}
function poly(c,p,f=1){
  let a=[], b=[];for(let i=0;i<p.length;i+=2){a.push(p[i]);b.push(p[i+1]);}
  for(let y=max(T,round(min(...b)));y<min(B,max(...b));y++){
    const e=[];
    for(let i=0,j=a.length-1;i<a.length;j=i++)
      if((b[i]<=y&&b[j]>y)||(b[j]<=y&&b[i]>y))e.push(round(a[i]+(a[j]-a[i])*(y-b[i])/(b[j]-b[i])));
    e.sort((a,b)=>a-b);
    for(let k=0;k<e.length;k+=2)line(e[k],y,e[k+1],y,c,f);
  }
}
function oval(x,y,w,h,c,f=1){
  for(let j=-h;j<=h;j++){const d=w*Math.sqrt(max(0,1-j*j/(h*h)));line(x-d,y+j,x+d,y+j,c,f);}
}
function bloom(x,y,w,h,c,opacity){
  for(let j=max(T,floor(y-h));j<=min(B,y+h);j++)
    for(let i=max(L,floor(x-w));i<=min(R,x+w);i++){
      let q=((i-x)/w)**2+((j-y)/h)**2;
      if(q<1)pt(i,j,c,opacity*(1-q)**3);
    }
}
function sparkle(x,y,w,h,c,f=1){
  for(let i=-w;i<=w;i++)pt(x+i,y,c,(1-abs(i)/(w+1))*f);
  for(let i=-h;i<=h;i++)pt(x,y+i,c,(1-abs(i)/(h+1))*f);
}
const noiseTable=new Float32Array(65536).map(()=>unit());
function noise(x,y){
  const u=floor(x),v=floor(y),fx=soft(x-u),fy=soft(y-v);
  const at=(i,j)=>noiseTable[(i+j*317)&65535];
  return (at(u,v)*(1-fx)+at(u+1,v)*fx)*(1-fy)+(at(u,v+1)*(1-fx)+at(u+1,v+1)*fx)*fy;
}
const fbm=(x,y)=>noise(x,y)*.55+noise(x*2.4,y*2.4)*.25+noise(x*5,y*5)*.13+noise(x*10,y*10)*.07;
const cx=483,cy=84;
function atmosphere(){
  const sky=[[-76,0x091427],[0,0x162f4b],[60,0x365670],[113,0x928394],[155,0xe89673],[183,0x85b9b7],[224,0x5297ac]];
  for(let y=T;y<B;y++)for(let x=L;x<R;x++){
    let bg=gradient(sky,y+round(6*fbm(x/70,y/26)-3));
    const r=hypot((x-cx)*.81,y-cy);
    bg=mix(bg,0xff9961,.45*soft((167-r)/111));
    bg=mix(bg,0xffda91,.66*soft((103-r)/73));
    bg=mix(bg,0xfcc699,.31*soft((89-abs(y-144))/64));
    pt(x,y,bg);
  }
  for(let i=0;i<1200;i++){
    let x=rand(L,R),y=rand(T,122),f=soft((124-y)/113)*unit();
    let c=any([0x91d7e0,0xfeeebb,0xe6eefb]);
    if(f>.86){sparkle(x,y,1,rand(1,3),c);bloom(x,y,6,7,c,.17);}
    else pt(x,y,c,f*.86);
  }
  // Three hooked cloud banks, lit from within. Dither appears only at the edges.
  for(let layer=0;layer<3;layer++){
    for(let y=T;y<178;y++)for(let x=L;x<R;x++){
      let dx=x-cx,dy=y-cy;
      let q=fbm((x+layer*100)/91,(y+.00074*dx*dx+layer*190)/18);
      q+=fbm(x/31,y/3.1)*.12+.025*unit()-.26*soft((118-abs(dx))/92);
      const t=q-.596-layer*.017;
      if(t<=0)continue;
      let edge=soft((hypot(dx*.47,dy)-24)/147);
      let cloud=mix(0xe69570,0x172e4a,edge*.95);
      cloud=mix(cloud,0xffbe83,(t<.032?.73:t<.076?.32:0)*(1-edge));
      pt(x,y,cloud,[.44,.48,.72][layer]);
    }
  }
  for(let i=0;i<150;i++){
    let x=rand(258,730), y=rand(30,140);
    if(hypot(x-cx,y-cy)<78)continue;
    line(x,y,x+rand(2,26),y,0xffd799,sat(.4-abs(x-cx)/560)*unit());
  }
  // Veiled radial shafts behind the gate.
  for(let i=0;i<44;i++){
    let a=unit()*TAU,b=a+.005+unit()*.052;
    poly(0xffdc94,[cx,cy,cx+cos(a)*220,cy+sin(a)*220,cx+cos(b)*220,cy+sin(b)*220],.027+unit()*.041);
  }
}
function crown(){
  const polar=(a,r)=>[cx+cos(a)*r,cy+sin(a)*r];
  for(let x=cx-87;x<=cx+87;x++)for(let y=cy-87;y<=cy+87;y++){
    let r=hypot(x-cx,y-cy),a=atan2(y-cy,x-cx);
    let f=fbm(x/25,y/14);
    // An eclipsed heaven. Three rays, one star, and seven leaves for the seven gates.
    if(r<55){
      let stone=gradient([[0,0x343044],[25,0x574455],[42,0x986259],[51,0xd98952],[55,0xf8b555]],r+6*(f-.5));
      pt(x,y,stone,.98);
      if(unit()<.025)pt(x,y,0xffdd89,unit()*.75);
    }
    if(abs(r-55)<22)pt(x,y,0xffab39,.82*exp(-abs(r-55)*.20));
    if(abs(r-55)<1.18&&(abs(r-55)<.75||unit()<.55))pt(x,y,0xfff7bb);
    if(abs(r-59)<.55&&sin(7*a-.4)>.17)pt(x,y,0xffdf86);
    if(abs(r-49)<.52&&sin(14*a+1)>.3)pt(x,y,0xffd470,.75);
    if(abs(r-53)<6&&unit()<.079)pt(x,y,0xffe87b,.82);
  }
  for(let k=0;k<21;k++){
    let a=k*TAU/21-PI/2;
    const tip=k%3==0?75:rand(61,68);
    const root=polar(a-.106,55),head=polar(a+.029,tip);
    poly(0xffcc55,[...root,...polar(a,56),...head,...polar(a-.021,59)]);
    line(...polar(a,55),...head,0xfff8b3);
    if(k%3==0){
      line(...polar(a,51),...polar(a-.06,43),0xffdf76);
      sparkle(...head,2,3,0xffffd6,.8);
    }
  }
  for(let i=0;i<12;i++){
    const a=unit()*2*PI;
    sparkle(...polar(a,55),rand(2,5),rand(3,8),0xfff7b5);
  }
  // Needle of the Mark hangs in the eclipse, its tip touching the spire.
  let x=cx,y=cy-16;
  line(cx,cy-55,cx,cy+31,0xf7b853,.44);
  bloom(x,y,19,29,0xff9948,.52);
  for(let s of [-1,1]){
    stroke(0xffcd70,[x,y-18,x+7*s,y,x,y+17],.96);
    stroke(0xebad59,[x,y-9,x+12*s,y,x,y+8],.87);
  }
  poly(0xffef9c,[x,y-12,x+3,y,x,y+14,x-3,y]);
  sparkle(x,y,19,23,0xfff6c6);
  sparkle(x,y-32,3,7,0xffe893);
  for(let j=0;j<260;j++){
    let a=unit()*TAU;
    pt(...polar(a,rand(57,77)),0xffdf8e,unit()*.75);
  }
}

function pine(x,y,h,c,lit=c,bent=0){
  const trunk=u=>x+bent*(1-u)**2;
  line(x,y,trunk(.02),y-h,c);
  if(h>44)line(x-1,y,trunk(.18)-1,y-h*.82,c);
  const n=max(4,round(h*.39));
  for(let i=1;i<n;i++){
    const f=i/n,yt=round(y-h+f*h*.94);
    let xt=trunk(f),side=i%2?-1:1;
    let w=max(1,(.052+.135*f)*(.5+unit()*.66)*h);
    let u=xt+side*w, v=yt+round(w*(.45+unit()*.39));
    poly(c,[xt,yt-2,u,v,u-side*w/3,v-1,xt,v+2]);
    line(xt,yt,u,v,c);
    for(let j=0;j<w*.56;j++){
      let t=unit(),a=xt+t*(u-xt), b=yt+t*(v-yt),s=(1-t)*w*unit()*.36;
      line(a,b,a+side*s,b+s+rand(-1,2),c);
      if(unit()<.6)pt(a,b-1,lit,unit());
    }
  }
}
function ridge(points,base,rim,mist,rough,seed,trees=0){
  let heights=[];
  for(let x=L;x<R;x++){
    let h=gradient(points,x)+(fbm(x/24,seed)-.48)*rough+(noise(x/4,seed)-.5)*rough*.21;
    heights[x-L]=round(h);
  }
  for(let x=L;x<R;x++){
    let h=heights[x-L], face=heights[max(0,x-L-5)]-h;
    const light=(x-cx)*face>0;
    if(trees&&rand(0,2)===0)pine(x,h+2,rand(2,trees+4),base,mix(base,rim,.39));
    for(let y=h;y<B;y++){
      let d=y-h;
      let q=fbm((x+(x>cx?.32:-.32)*y)/11,y/31), a=q+(light?.12:-.02);
      let fog=soft((d+20*(fbm(x/44,y/7)-.5))/(42+rough));
      let c=mix(base,rim,a<.32?0:a<.52?.16:a<.61?.32:a<.72?.53:.74);
      if(d<.5+max(0,face*(x>cx?1:-1))*.62&&unit()<.81)c=mix(rim,0xffcc87,.29);
      pt(x,y,mix(c,mist,fog*.93));
    }
  }
}
function vapor(y0,c,alpha,span=17){
  for(let y=y0-span*2;y<=y0+span*2;y++)
    for(let x=L;x<R;x++){
      let t=fbm(x/72,(y+.023*x)/8);
      let k=1-abs((y-y0)/span+(noise(x/95,y/58)-.5));
      pt(x,y,c,sat(soft(k)*(t*1.4-.17)*alpha));
    }
}
function citadel(){
  const shadow=0x36364c,light=0xb97655,gold=0xffbc63;
  // Fallen aqueduct on the west spur.
  for(let s of [-1,1]){
    for(let j=1;j<5;j++){
      let x=cx+s*(12+j*11), y=139+j*2+(s>0?1:-2);
      if(s>0&&j===2)continue;
      box(x-2,y,5,36,shadow);
      box(x-5,y,11,2,shadow);
      line(x-4,y+1,x,y+7,shadow);line(x+5,y+1,x,y+7,shadow);
      box(x-1,y-3,2,5,shadow);line(x-2*s,y,x-2*s,y+20,light);
    }
  }
  poly(shadow,[404,182,427,160,443,153,462,126,480,117,493,118,510,138,521,143,535,164,561,178]);
  for(let i=0;i<53;i++){
    let x=rand(444,526), y=122+abs(x-cx)*.67+rand(-7,11);
    box(x,y,rand(2,6),rand(21,43),mix(shadow,light,unit()*.5));
    line(x,y,x,y+rand(9,31),light,.43);
  }
  function belfry(x,y,w,spire,flag=false){
    const left=x-w, right=x+w, summit=y-spire;
    const face=x>=cx?left:right;
    const c=x===cx?0x2a3044:shadow;
    box(left,y,2*w+1,161-y,c);
    box(left-1,y,2*w+3,3,c);
    box(left-1,y+8,2*w+3,2,c);
    box(face,y+1,1,28,light);
    if(spire>0){
      poly(c,[left-2,y,x-1,summit+6,x,summit,x+1,summit+7,right+2,y]);
      line(x,summit,face,y,light,.7);
      line(x,summit,x,summit-5,c);
      if(flag){
        poly(0x843e40,[x,summit-4,x-7,summit-5,x-13,summit-2,x-7,summit-3,x,summit-1]);
        pt(x,summit-5,gold);
      }
    }else{
      for(let i=left-1;i<=right+1;i+=2)box(i,y-rand(1,4),1,4,c);
    }
    box(x,y+3,1,rand(2,4),gold);
    for(let v=y+11;v<157;v+=5)if(unit()<.65)box(x+rand(-w+1,w-1),v,1,rand(1,3),gold,.85);
    stroke(c,[left,y+6,left-3,y+13,left-3,154]);
  }
  for(let spire of [[434,137,2,9],[443,132,2,0],[453,129,3,12],[464,117,3,14,true],[473,113,2,9],[498,113,3,0],[504,119,3,16,true],[513,132,2,10],[532,137,2,11],[483,107,4,16],[491,123,3,11],[478,126,3,0],[460,138,2,0],[509,141,3,8]])belfry(...spire);
  // Trefoil doors and celestial fire.
  box(477,132,12,24,0x2c2b45);
  poly(0xf18a49,[480,152,480,137,483,132,486,137,486,154]);
  line(483,136,483,150,0xffdd86);
  bloom(483,143,17,17,0xff8347,.42);
  for(let i=0;i<32;i++){
    let x=rand(425,546),y=rand(111,165);
    box(x,y,rand(1,2),1,gold,.76);
  }
}
function peaks(){
  ridge([[L,89],[293,107],[341,87],[356,105],[375,96],[401,132],[431,110],[457,144],[514,131],[548,112],[564,121],[611,76],[646,104],[691,66],[R,99]],0x76576b,0xf4ab79,0xffbe83,29,2);
  vapor(134,0xf5b789,.75,23);
  citadel();
  vapor(155,0xf7af76,.86,16);
  ridge([[L,98],[269,104],[303,123],[334,136],[346,122],[390,155],[406,144],[448,174],[469,159],[484,169],[510,156],[533,149],[551,153],[575,122],[590,125],[626,82],[677,120],[711,105],[R,136]],0x39415f,0x936378,0xcd9285,28,19,3);
  vapor(167,0xf9bc8e,.44);
  ridge([[L,156],[267,156],[303,112],[329,139],[354,131],[396,164],[417,166],[448,188],[487,181],[545,166],[596,146],[648,111],[699,142],[R,115]],0x253959,0x506584,0x9fa8a8,19,38,7);
  vapor(183,0xb8cdbd,.79,18);
  ridge([[L,140],[281,132],[310,173],[332,171],[369,196],[413,204],[450,197],[504,204],[538,186],[570,179],[607,154],[654,148],[R,115]],0x193349,0x3c6477,0x859daa,16,14,10);
  vapor(201,0x90bcb8,.79,19);
  // Snowmelt meanders through the twilight.
  const river=[[0,444],[193,444],[202,488],[208,474],[216,423],[225,404],[235,461],[241,477],[248,465],[264,433],[282,449],[312,545],[346,517],[366,534],[B,544]];
  for(let y=193;y<B;y++){
    const c=gradient(river,y)+fbm(y*.17,0)*5;
    const w=1+.16*(y-193)+noise(y/9,0)*5;
    for(let x=277;x<R;x++){
      if(abs(x-c)<w){
        const t=fbm(x/13,y/1.2);
        pt(x,y,mix(0x2b5775,0xc8e0c4,t*.94));
        if(abs(cx-x)<(24+noise(y/12,1)*37)&&unit()<.53)pt(x,y,0xffbc75,t);
      }else if(abs(x-c)<w+13){
        pt(x,y,0x30596a,unit()*.23);
      }
    }
  }
  for(let i=0;i<360;i++){
    let y=rand(204,275);
    const x=gradient(river,y)+any([-1,1])*(14+(y-193)*.12+rand(0,73));
    pine(x,y,rand(3,8),0x315765,0x51817a);
  }
}
import {write} from "./write.mjs";

function shingle(x,y,w,h,c){
  poly(c,[x-w,y,x,y-h,x+w,y]);
  poly(mix(c,0x151b2a,.66),[x+1,y-h,x+w,y,x+4,y]);
  for(let j=0;j<h;j++){
    const k=round(w*(1-j/h)), left=x-k;
    if(!(j%3))line(left,y-j,x+1,y-j,0x4f2636,.35);
    if(j%3===1)for(let i=left;i<x+1;i+=rand(2,4))line(i,y-j,i+1,y-j,0xe79057,.46);
  }
  line(x-w,y,x,y-h,0xf99853);
  box(x-w-1,y,2*w+3,2,0x211e30);
}
function light(x,y,w=1,h=1){
  bloom(x,y,w*5+4,h*4+5,0xff681c,.35);
  box(x,y,w,h,0xffbb45);
  box(x,y,w,max(1,h-1),0xffec8f);
}
function house(x,y,w,h,roof,lit=true){
  const plaster=any([0xa66c56,0x755353,0x945344,0xb68163]);
  const timbers=0x342736;
  box(x-w-1,y-h,2*w+3,h+1,0x1a2531);
  box(x-w,y-h+1,w+3,h-1,plaster);
  box(x+3,y-h+1,w-3,h-1,mix(plaster,timbers,.6));
  for(let i=x-w;i<x+w;i+=max(4,floor(w*.6)))line(i,y-h,i,y,timbers);
  if(h>=9)box(x-w,y-5,2*w,1,timbers);
  if(lit)for(let i=x-w+2;i<x+w-1;i+=5){
    if(unit()<.2)continue;
    light(i,y-h+3,w<7?1:2,h>9?3:2);
  }
  box(x-1,y-4,3,5,timbers);
  if(lit&&w>=9)light(x,y-4,1,3);
  if(w>5){
    const u=x+floor(.62*w),v=y-h-roof;
    box(u,v,2,roof,0x292839);
    line(u,v,u,v+roof*.7,0xb06b4c);
    box(u-1,v-1,4,1,timbers);
    if(lit&&unit()<.52)for(let i=1;i<18;i++)oval(u-i*.55,v-i,1+i*.12,1+i*.08,0xc09e93,.13-.006*i);
  }
  shingle(x,y-h,w+2,roof,any([0x843939,0xa34031,0xc04d33,0x953a2e]));
}
let windAngle=0, weave=0;
function mill(x,y){
  const stone=0x916251;
  poly(0x211e31,[x-14,y,x-9,y-37,x+8,y-37,x+13,y]);
  poly(stone,[x-13,y-1,x-8,y-36,x+1,y-36,x+2,y-1]);
  for(let j=1;j<35;j+=3)box(x-12+j*.136,y-j,rand(2,8),1,0xf3a56b,.4);
  line(x-13,y,x-8,y-36,0xefab6e);
  shingle(x,y-36,12,15,0x984833);
  for(let k of [-1,1])for(let j of [-10,-22]){
    const a=x+k*5,b=y+j;
    box(a-1,b-2,4,6,0x382331);
    light(a,b-1,2,4);
  }
  box(x-13,y-15,28,2,0x251e2d);line(x-13,y-16,x+13,y-16,0x9c5c42);
  box(x-5,y-5,7,6,0x251827);light(x-3,y-5,3,5);
  const v=y-34;
  for(let i=0;i<4;i++){
    const a=i*PI/2+.57+windAngle;
    const polar=(u,t)=>[x+cos(a)*u-sin(a)*t,v+sin(a)*u+cos(a)*t];
    poly(0x442c35,[...polar(6,0),...polar(28,0),...polar(28,6),...polar(9,5)]);
    poly(0xeab066,[...polar(7,1),...polar(27,1),...polar(27,5),...polar(9,4)]);
    for(let j=9;j<=27;j+=3)line(...polar(j,1),...polar(j,5),0x613f34,.87);
    line(x,v,...polar(29,0),0x251f2e);
    line(...polar(9,1),...polar(28,1),0x946d49,.54);
  }
  oval(x,v,3,3,0x372438);oval(x,v,1,1,0xfaba62);
}
function branch(x,y,len,c,side,depth){
  if(len<1)return;
  const u=x+len*side, v=y-len*(.45+unit()*.64);
  const a=(x+u)/2,b=(y+v)/2+rand(-2,3);
  stroke(c,[x,y,a,b,u,v]);
  if(depth>0){
    branch(a,b,len*.42,c,-side,depth-1);
    branch(u,v,len*.71,c,side,depth-1);
    branch(u,v,len*.52,c,-side,depth-1);
  }
}
function village(){
  // Shaded pasture on both banks, terraced pines and moss.
  const land=[[L,187],[318,157],[360,204],[390,224],[407,236],[423,232],[437,236],[449,242],[463,239],[483,237],[508,214],[562,197],[615,149],[682,124],[R,114]];
  for(let x=L;x<R;x++){
    const h=gradient(land,x)+round(12*(fbm(x/12,2)-.5));
    for(let y=h;y<B;y++){
      let t=fbm(x/26,y/13);
      let f=(t<.34?.12:t<.49?.26:t<.62?.48:.67);
      let shade=mix(0x152333,0x418280,f);
      if(y>h+21&&noise(x/11,y/1.4)>.76)shade=mix(shade,0xb6a476,.26);
      pt(x,y,shade,.95);
    }
    if(unit()<.75&&x>485){
      let z=max(3,(x-485)*.32+7);
      pine(x,h+rand(3,12),rand(4,z),0x203e4c,0x48716f);
    }
  }
  vapor(217,0x83acac,.23,13);
  for(let i=0;i<83;i++){
    const x=rand(482,660),y=round(gradient(land,x))+rand(4,48);
    pine(x,y,rand(9,29),any([0x163042,0x183949,0x254952]),0x486e6c);
  }
  for(let j=0;j<3;j++){
    for(let i=0;i<11;i++){
      const x=490+i*13-j*15+rand(-2,3),y=226+j*14-abs(x-491)*.18+rand(-4,4);
      house(x,y,rand(4,7),rand(5,9),rand(5,10),unit()<.75);
    }
    for(let i=0;i<14;i++)pine(rand(532,638),228+j*11,rand(6,19),0x1a3440,0x335364);
  }
  // A causeway with alternating pool-dark arches.
  const path=t=>252+floor(.0036*(t-445)**2);
  for(let x=397;x<=506;x++){
    const y=path(x);
    const k=abs((x-397)%15-7);
    box(x,y,1,4+round(.155*k*k),0x241f37);
    box(x,y-1,1,2,any([0x99684f,0x885941,0xbc825d]));
    if(k>5)box(x,y-4,1,4,0x352434);
    if(k>6){box(x,y-6,1,3,0x863f2d);light(x,y-6,1,2);}
    if(unit()<.25)pt(x,y+3,0x936647);
  }
  for(let k=0;k<220;k++){
    let x=rand(438,490), y=rand(257,284);
    line(x,y,x+rand(1,4),y,0xe5924b,.16+unit()*.19);
  }
  mill(543,246);
  house(508,254,11,14,12);
  house(584,241,13,19,17);
  house(565,253,8,16,11);
  house(601,248,8,13,10);
  for(let i=0;i<52;i++)pine(rand(485,635),rand(260,287),rand(7,29),0x152c37,0x38564f);
  // Longhouse at the switchback, amber trail of night lamps.
  house(522,274,16,21,15);
  house(543,276,10,13,10);
  house(588,272,14,22,16);
  const road=[[448,286],[475,286],[492,278],[516,275],[538,282],[559,285],[586,275],[616,287],[603,295],[550,297],[521,310],[516,322],[585,311],[630,324],[674,320]];
  for(let i=1;i<road.length;i++){
    let [x,y]=road[i-1], [u,v]=road[i];
    for(let j=0;j<3;j++)line(x,y+j,u,v+j,j===0?0xc28751:0x814534,.65);
    box(x,y-5,1,6,0x201823);light(x,y-6,2,2);
  }
  for(let i=0;i<80;i++){
    let x=rand(507,672);if(x<600&&unit()<.66)continue;
    pine(x,rand(282,311),rand(14,55),0x102532,0x214b4d);
  }
  house(555,302,12,17,13);house(587,303,16,20,17);
  bloom(542,256,99,78,0xe76d35,.12);
  bloom(521,266,25,25,0xff6e23,.18);
  bloom(586,294,24,16,0xf96c24,.21);
}
function fringe(){
  for(let i=0;i<162;i++){
    let x=rand(299,690), y=332+.0003*(x-440)**2+rand(0,41);
    if(abs(x-481)<32)continue;
    pine(x,y,rand(15,49),0x0c2231,0x264448);
  }
  vapor(342,0x427177,.46,19);
  for(let i=0;i<80;i++){
    let x=rand(541,745);
    pine(x,rand(351,407),rand(38,128),0x081928,0x1d343c);
  }
  for(let x=L;x<325;x+=rand(3,12)){
    let t=soft((350-x)/152);
    let y=261+rand(0,38);
    pine(x,y,rand(66,139)+85*t,0x0f2431,0x234651);
  }
  for(const [x,y,h] of [[284,242,188],[308,248,164],[240,135,199],[123,171,248],[22,182,312],[691,231,265],[664,264,242],[640,263,139],[646,336,239],[601,345,62],[644,373,162]]){
    pine(x,y,h,0x0a1a29,0x24414a,x>470?-6:7);
  }
  for(let i=0;i<120;i++)pine(rand(241,699),rand(392,465),rand(35,96),0x091321,0x122334);
  for(let i=0;i<9;i++)branch(rand(643,685),rand(314,380),rand(11,31),0x0a1520,-1,4);
}

function grass(x,y,h,lit=true){
  const c=lit?any([0x61674b,0x847845,0x4b5942,0x3b5250]):any([0x121c27,0x1d3333,0x1b252a]);
  const a=x+rand(-4,1),b=y-h;
  stroke(c,[x,y,a+2,y-h*.66,a,b]);
  if(lit){
    if(unit()<.36)line(a,b,a+1,b+2,0xe9a551);
    if(unit()<.052)light(a,b,1,1);
  }
}
function ledge(){
  poly(0x0a1320,[L,232,141,235,238,270,332,291,393,288,414,304,401,324,430,356,455,389,488,B,L,B]);
  let edge=[[L,214],[211,250],[265,271],[288,270],[323,283],[346,284],[354,281],[391,283],[409,291]];
  for(let x=L;x<409;x++){
    let h=round(gradient(edge,x)+fbm(x*.15,3)*5);
    for(let y=h;y<B;y++){
      if(y>301&&x>395+(y-320)*.55)continue;
      let d=y-h,q=fbm(x/16+y/61,y/9),r=noise(x/8,y/46);
      let f=q+.33*r;
      let c=gradient([[0,0x081422],[.37,0x0b1725],[.61,0x15212e],[.67,0x233032],[.74,0x30383d],[1,0x57454a]],floor(f*12)/12);
      pt(x,y,mix(c,0x060e1c,.91*soft(d/67)));
      if(d<4+round(5*noise(x*.22,2)))pt(x,y,any([0x303c37,0x465340,0x474c3d,0x182c2e]));
    }
    if(x>240&&unit()<.93)grass(x,h+2,rand(2,8),true);
  }
  // Blocky facets, crumbling lip and creeping lichen.
  const chunks=[[244,274,31,14],[276,281,21,19],[305,286,26,27],[337,290,28,16],[383,288,30,26],[358,288,22,24],[404,294,14,11],[393,306,14,32],[362,312,19,28],[330,320,17,21],[391,338,24,35],[420,364,19,28]];
  for(let [x,y,w,h] of chunks){
    poly(0x111924,[x-w,y+6,x,y-1,x+w,y+1,x+w-2,y+h,x-w*.7,y+h+4]);
    poly(0x263539,[x-w,y+4,x-1,y-3,x+w,y,x+w*.83,y+5,x+1,y+7,x-w,y+6]);
    poly(0x182533,[x+w*.8,y+4,x+w,y,x+w-3,y+h,x+w*.45,y+h+2]);
    line(x,y-3,x+w,y,0xb38049);
    line(x+w,y,x+w-1,y+4,0x996746);
    for(let i=0;i<w*1.4;i++){
      let k=rand(-w,w),v=y+abs(k)*.16+rand(-3,3);
      box(x+k,v,rand(1,4),1,any([0x665038,0x995e33,0xd59342,0x445443,0x27443b]),unit()*.8);
    }
    if(unit()<.7){
      let a=x+w-4;
      for(let j=0;j<h*1.12;j++){
        a+=rand(-1,1);pt(a,y+j,0x425339);
        if(unit()<.6)box(a+any([-1,1]),y+j,2,rand(1,3),any([0x263a37,0x383a28,0x785238]));
      }
    }
  }
  for(let i=0;i<370;i++){
    let x=rand(251,409); if(abs(x-359)<15)continue;
    let h=round(gradient(edge,x));
    grass(x,h+rand(0,6),rand(2,x>395?9:13),true);
  }
  for(let i=0;i<164;i++){
    let x=rand(210,338),y=301+rand(-8,21);
    grass(x,y,rand(3,31),false);
  }
  for(let i=0;i<242;i++){
    let x=rand(260,622),y=rand(355,410);
    grass(x,y,rand(5,35),unit()<.10);
  }
  for(let i=0;i<235;i++){
    let x=rand(266,427), y=rand(319,346);
    if(x>357&&x<406)continue;
    box(x,y,rand(1,4),1,0x28332c,.64*unit());
  }
  // Hooping shadows from dock ferns.
  for(let [x,y,l,s] of [[309,329,38,-1],[295,335,28,-1],[306,313,31,1],[289,330,35,1],[398,363,28,1],[429,369,20,-1],[361,376,42,-1]]){
    for(let i=0;i<l;i++){
      let a=x+s*i,b=y-sin(i/l*2.5)*l*.61-i*.4;
      pt(a,b,0x182126);
      const w=(1-i/l)*12;
      if(i%4===0)for(let k of [1,-1])poly(0x111e25,[a,b,a+s*w,b+k*w*.7,a+s*w*.6,b+k*w*.6,a,b]);
    }
  }
}

function pilgrim(){
  const ink=0x0a1020, shadow=0x101d2f, plum=0x242339, blue=0x2b3e50, cloud=0x587078;
  const sun=0xffdd8d, gold=0xd49343, pale=0xfff1be, leather=0x633b34, burgundy=0x6f1a30;
  // Worn boots, spread for balance at the edge of the cliff.
  oval(353,288,26,2,0x090f18,.85);
  poly(ink,[345,254,358,255,354,269,351,283,356,286,355,289,341,289,341,283,344,275]);
  poly(ink,[358,252,371,253,371,269,373,281,381,284,381,287,364,287,361,271]);
  poly(0x543436,[362,264,369,258,371,277,368,281,365,279]);
  stroke(0x8c4933,[352,267,348,278,350,282,354,284]);
  stroke(gold,[370,262,374,281,378,282,380,284]);
  for(let y of [269,274]){
    line(363,y,371,y-2,0x9e6436);line(344,y,351,y+1,leather);
  }
  line(364,286,379,286,0x473136);line(341,288,354,288,0x402c2d);

  // Edge-lit blade carried low in the right hand and a filigree crossguard.
  poly(ink,[368,232,374,230,384,243,391,238,392,241,386,246,409,276,402,272,381,250,375,255,373,252,378,246]);
  poly(0x647280,[382,248,385,245,408,275,401,271]);
  line(384,246,407,274,0xffd68b);
  line(383,248,400,269,0x35445c);
  stroke(gold,[375,253,379,248,381,244,385,244,391,239]);
  stroke(pale,[377,251,382,245,384,244,390,240]);
  box(381,245,3,3,0xac4326);pt(382,245,sun);

  // Back of the doublet, mail sleeve, right gauntlet and straps.
  poly(ink,[342,214,367,211,376,216,377,228,382,238,380,244,374,246,370,238,371,255,345,261]);
  poly(0x3c333c,[364,215,373,215,376,229,381,238,377,240,371,233,367,228]);
  poly(0x83523d,[369,216,374,216,379,225,372,225,368,230]);
  stroke(sun,[370,213,375,217,378,226,374,227]);
  stroke(gold,[378,230,381,238,379,240]);
  for(let i=0;i<3;i++)line(373+i,234+i*2,377+i,231+i*2,0x8b644a);

  // Long windswept cloak. Selvedge follows the full hem and breaks at tears.
  poly(ink,[350,207,365,208,371,216,371,237,375,257,367,252,370,265,360,261,355,270,352,265,347,274,335,271,326,278,329,269,316,276,307,274,295,278,304,268,312,256,325,247,331,226,337,215]);
  poly(shadow,[352,213,365,211,369,220,370,237,373,254,365,250,367,262,361,258,355,268,351,263,345,272,334,269,325,274,332,266,317,273,307,272,298,276,314,256,326,247,333,224,339,216]);
  poly(blue,[347,214,342,218,337,236,322,258,310,267,327,261,335,246,345,230,352,223]);
  poly(plum,[347,216,352,218,337,245,320,265,310,269,323,254,336,234]);
  poly(blue,[357,219,364,215,361,229,355,239,347,264,338,267,345,250]);
  poly(0x243547,[352,234,345,251,336,258,334,266,341,262,347,247]);
  poly(0x304456,[365,216,369,221,368,234,371,247,364,239,362,249,359,250]);
  stroke(0xb79765,[366,214,369,220,370,237,373,253,367,250]);
  stroke(0x3e4e5d,[337,219,331,239,322,251,316,255,308,266]);
  stroke(0x95673d,[306,270,320,269,332,264,339,267,345,267,350,259,355,263,360,255,366,259]);
  stroke(0x644537,[314,266,320,266,331,261,343,264,350,255,356,260,359,253]);
  for(let x=320;x<348;x+=6)pt(x,264+rand(0,3),0xcf8f56,.64);
  // Satchel and stitched diagonal harness.
  stroke(0x704331,[365,217,348,233,331,241,324,251]);
  stroke(0xc58949,[365,216,350,230,343,233,341,236,330,241]);
  stroke(0x211825,[365,219,349,235,331,243]);
  box(325,239,14,14,ink);
  box(326,240,12,12,0x48292a);
  poly(0x774234,[326,240,338,239,337,245,331,247,326,245]);
  line(327,240,337,239,0xc28449);
  box(331,244,2,4,gold);pt(332,244,sun);
  // Rune brooch.
  stroke(0xf3b760,[359,222,362,227,359,232,356,227,359,222]);
  line(359,219,359,235,0xffce6a,.85);
  sparkle(359,227,3,4,0xffef9a);
  bloom(359,227,9,12,0xff9b31,.17);

  // Hood resting in three folds, wind tugging at a frayed ivory tip.
  poly(ink,[337,199,341,194,344,186,352,179,361,177,369,182,373,189,373,198,369,201,369,208,363,213,346,210,341,204]);
  poly(0xa99986,[339,198,344,193,346,186,353,180,361,178,369,183,372,190,372,196,367,199,367,205,361,211,347,208,342,203]);
  poly(0x726879,[339,198,346,192,351,188,348,196,358,193,352,198,362,205,363,209,354,210,346,206]);
  poly(0x4a485c,[340,198,344,198,347,195,351,199,360,204,362,209,349,208,345,204]);
  poly(0xd3bc91,[346,191,349,184,356,180,362,179,368,183,371,190,363,190,366,193,356,191,351,196,354,188]);
  poly(pale,[353,181,361,178,368,182,373,190,370,195,367,186,365,184,360,182,356,184]);
  poly(0x302836,[366,190,371,192,371,198,368,200,368,206,365,204]);
  line(371,190,372,197,sun);
  stroke(0xefe4ad,[345,190,349,184,356,181]);
  stroke(0x7c5e52,[341,201,349,201,354,204,364,205]);
  stroke(0xe9aa5f,[367,201,366,206,363,208]);
  pt(370,196,0xffdb75);

  // Vermilion scarf with two wind-pulled tails.
  function fold(v){
    const r=[];
    for(let i=0;i<v.length;i+=2){
      let x=v[i],y=v[i+1],t=sat((343-x)/75);
      r.push(x+round(t*cos(weave+x*.066)),y+round(t*(4.1*sin(weave+x*.076)+1.9*cos(weave*2+x*.12))));
    }
    return r;
  }
  const cloth=(c,p)=>poly(c,fold(p)), thread=(c,p)=>stroke(c,fold(p));
  cloth(0x3e1228,[368,204,367,213,355,221,340,216,331,220,317,220,299,209,283,209,264,218,270,208,262,206,284,198,306,200,323,207,341,204,345,202,355,207]);
  cloth(burgundy,[342,204,346,203,356,207,367,205,368,211,356,219,340,215,329,218,317,215,300,207,281,207,265,216,271,209,265,206,285,200,307,202,321,208]);
  cloth(0xaf2830,[339,206,344,204,353,209,367,206,366,211,354,218,342,214,333,211,323,213,308,208,297,203,281,205,269,211,274,206,288,200,303,201,319,208]);
  cloth(0xed4830,[344,205,354,208,365,206,362,211,351,213,338,208,319,210,303,204,288,202,281,205,289,200,305,200,320,207]);
  thread(0xff9753,[341,205,346,203,354,207,361,207,368,204,367,208]);
  thread(0xff5632,[274,207,285,201,299,200,310,203,321,208,330,208]);
  thread(0x60172a,[364,213,355,217,348,214,342,214]);
  cloth(0x902337,[341,211,334,221,324,225,301,224,285,230,294,225,289,223,299,220,322,222,334,215]);
  thread(0xe7352c,[306,220,322,222]);thread(0xf96743,[322,222,332,217]);
  line(373,218,375,221,pale);line(376,224,377,225,pale);
}
function frame(){
  // Fir on the darker side of the pass and a lantern-lit canopy.
  // Keep this detail just outside the typographic safe area.
  pine(230,282,185,0x0b1927,0x334759,10);
  pine(254,287,119,0x0c1b29,0x2a3e4f,-6);
  for(let i=0;i<18;i++){
    const x=rand(-148,15), y=rand(-33,13), len=rand(29,112);
    branch(x,y+len*.74,len,0x081625,1,3);
  }
  // The forest carries the type without artificial hard edges or a baked-in panel.
  for(let y=T;y<B;y++)for(let x=L;x<R;x++){
    const f=soft((352-x)/150)*.77+.19*soft((266-x)/143);
    const vignette=soft((hypot((x-420)/356,(y-162)/256)-.62)/.56);
    const fade=soft((y-309)/115);
    pt(x,y,0x081623,f);
    if(x<275){
      let g=fbm(x/85,y/46);
      pt(x,y,0x345169,.43*soft((275-x)/200)*soft((258-y)/356)*(.25+g));
    }
    pt(x,y,0x050c1c,.54*vignette+.26*fade);
  }
  for(let k=0;k<148;k++){
    const x=rand(-60,298), y=rand(-55,98);
    let f=soft((98-y)/74)*unit();
    pt(x,y,0xf1d694,f*.68);
    if(f>.8)sparkle(x,y,1,2,0xb0c6ca,.67);
  }
  // A few seeds of reflected fire between the branches.
  for(let i=0;i<185;i++){
    const x=rand(274,678),y=rand(112,385);
    if(abs(x-359)<33&&y>166&&y<286)continue;
    pt(x,y,any([0xffad5f,0xfada83,0x76ded9]),.19+unit()*.66);
  }
}
// Paint the sky and range once, then animate just two tiny cut-ins. Reusing the exact
// brush sequence keeps every tree, roof tile and grain of grass fixed between frames.
atmosphere();crown();peaks();
const middle=rgb.slice(), before=seed;
const cellW=160,cellH=64;
const sheet=new Uint32Array(4*cellW*6*cellH);
for(let n=0;n<24;n++){
  rgb.set(middle);seed=before;
  // 24 cel quarter revolution, the 4 sails are painted in an identical fabric.
  windAngle=n*PI/48;
  weave=TAU*n/24;
  village();fringe();ledge();pilgrim();frame();
  if(n===0)write(rgb,W,H,'../haven.png');
  function paintCel(x,y,w,h,ox,oy){
    let u=n%4*cellW+ox,v=floor(n/4)*cellH+oy;
    for(let j=0;j<h;j++)for(let i=0;i<w;i++)sheet[(j+v)*4*cellW+i+u]=get(x+i,y+j);
  }
  paintCel(511,180,64,64,0,0);
  paintCel(254,184,96,54,64,0);
}
write(sheet,4*cellW,6*cellH,'../wind.png');
