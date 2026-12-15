/* Bake the three registered orthographic views into one stationary UV island.
   Input = actual 3D rest positions, in head lengths. Output is a material for
   the editable mesh, not a composited portrait. The viewer only samples UV. */
'use strict'
const {png,heroes,studio}=require('./proof.js')
const fs=require('node:fs'), path=require('node:path')
const {rgba}=require('./studio_art.js')
const work=path.resolve(studio,'../../../artifacts/figure_fit')
const interp=(a,b,t)=>a+(b-a)*t
const smooth=t=>t<=0?0:t>=1?1:t*t*(3-2*t)
function project(key,fringe) {
  const map=rgba(key+'_head')
  const {points,front,side,back,base}=JSON.parse(fs.readFileSync(path.join(work,key+'.locks.json'),'utf8'))
  const W=1280,H=512
  const bytes=new Uint8ClampedArray(W*H*4)
  const N=points[0].length,M=points.length-1
  const shade=parseInt(base,16)
  const fallback=[shade>>16,shade>>8&255,shade&255]
  // A single opaque ray is sufficient for the mass. Downweight paper,
  // semi-transparent edges of wisps, and very oblique surface normals.
  let total=0,red=0,green=0,blue=0
  function ray(image,x,y,weight) {
    if(weight<.0001)return
    const ix=Math.floor(x),iy=Math.floor(y),s=image.width*4
    const i=iy*s+4*ix
    const u=x-ix,v=y-iy, data=image.data
    const sample=j=>interp(interp(data[j],data[j+4],u),interp(data[j+s],data[j+s+4],u),v)
    const r=sample(i),g=sample(i+1),b=sample(i+2)
    if(image===fringe)weight*=smooth((sample(i+3)-128)/96)
    else {
      weight*=smooth((204-g)/54)*smooth((235-r)/24)
      if(key==='detective'&&y>478)weight*=smooth((121-g)/53)
    }
    if(!weight)return
    red+=r*weight;green+=g*weight;blue+=b*weight;total+=weight
  }
  for(let j=0;j<H;j++){
    const v=M*j/(H-1),l=Math.min(M-1,Math.floor(v)),q=v-l
    for(let i=0;i<W;i++){
      const u=N*i/(W-1),k=Math.min(N-1,Math.floor(u)),a=u-k
      const p00=points[l][k],p10=points[l][(k+1)%N],p01=points[l+1][k],p11=points[l+1][(k+1)%N]
      const position=m=>interp(interp(p00[m],p10[m],a),interp(p01[m],p11[m],a),q)
      const x=position(0),y=position(1),d=position(2)
      const c=Math.cos((u/N-.5)*2*Math.PI)
      const f=smooth((c-.40)/.37),b=smooth((-c-.43)/.4)
      // Whorl uses the sagittal top of the comb, anchored behind the part.
      const crown=smooth((.085-y)/.064)
      const A=f*(1-crown), B=b*(1-crown), S=1-A-B
      total=red=green=blue=0
      const fx=front[2]+x*front[4]
      if(fx>front[0]&&fx<front[1])ray(fringe,fx,front[3]+y*front[5],A)
      ray(map,side[0]-d*side[2],side[1]+y*side[2],S)
      ray(map,back[0]-x*back[2],back[1]+y*back[2],B)
      const amount=smooth(total/.54)*(1-.39*smooth((v-M+3)/3))
      const index=(j*W+i)*4
      bytes[index]=interp(fallback[0],red/(total||1),amount)
      bytes[index+1]=interp(fallback[1],green/(total||1),amount)
      bytes[index+2]=interp(fallback[2],blue/(total||1),amount)
      bytes[index+3]=255
    }
  }
  png(path.join(studio,'models',key+'_locks.png'),bytes,W,H)
}
const keys=process.argv.slice(2)
const fringe=rgba('fringe')
for(const key of keys.length?keys:heroes)project(key,fringe)
