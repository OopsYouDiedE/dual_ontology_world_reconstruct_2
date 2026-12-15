// Orthographic, equal-scale renders. The higher trial is only in memory.
const {model,studio,heroes,png}=require('./proof.js')
const Ink=require(studio+'/ink.js')
const assert=require('node:assert/strict')
const cast=heroes.map(model)
const styles={bodyOnly:true,layer:4,outline:.71,shadow:false}
function page(name,rows,w,h) {
  const W=rows[0].length*w,H=rows.length*h
  const pixels=new Uint8ClampedArray(W*H*4)
  for(const [j,row] of rows.entries())for(const [i,[mesh,yaw,opt]] of row.entries()){
    const opts={...styles,yaw,light:yaw-38,sun:34,width:2*w,height:2*h,...opt}
    const view=Ink.render(mesh,opts)
    if(opt?.guides){
      // Horizontal guides share the same world-space heights in both rows.
      for(const [level,color] of opt.guides){
        const y=Math.round(view.oy-level*view.scale)
        const r=yaw*Math.PI/180
        const x=Math.round(view.ox+view.scale*(-Math.abs(z[3*peak])*Math.cos(r)+z[3*peak+1]*Math.sin(r)))
        const active=level===opt.current
        for(let row=-7;row<=7;row++)for(let k=48;k<=x+7;k++){
          const d=(k-x)**2+row**2
          if((active&&d<=45)||(k<x-12&&Math.abs(row)<2&&(active||k%16<9)))
            view.pixels.set([...color,255],4*((y+row)*view.w+k))
        }
      }
    }
    const data=Ink.print(view,2)
    for(let y=0;y<h;y++)pixels.set(data.subarray(y*w*4,(y+1)*w*4),4*((j*h+y)*W+i*w))
  }
  png(studio+'/evidence/'+name+'.png',pixels,W,H)
}
function lineup(angles) {
  return angles.map(yaw=>cast.map(mesh=>[mesh,yaw,{}]))
}
page('base-front',lineup([0]),403,765)
page('base-views',lineup([0,45,90,135,180]),340,655)
const body=cast[2]
assert.equal(body.info.key,'quer')
const torso=new Set()
for(const g of body.batches)if(g.piece==='anatomy'){
  for(let i=g.offset;i<g.offset+g.count;i++)torso.add(body.tri[i])
}
const {Sternum,Pelvis}=body.info.points
const z=body.xyz
const peak=[...torso].filter(i=>Math.abs(z[i*3])<.10&&z[i*3+2]<Sternum[2]&&z[i*3+2]>Sternum[2]-.20)
  .sort((a,b)=>z[a*3+1]-z[b*3+1])[0]
const from=z[3*peak+2]
const to=Sternum[2]-.23*(Sternum[2]-Pelvis[2])
const lift=to-from
assert.ok(lift>.03&&lift<.04)
const smoother=t=>t<=0?0:t>=1?1:t*t*(3-2*t)
const trial={...body,pose:new Float32Array(body.pose.length)}
// Move only the anterior thorax. Fall off towards the shoulder, flank,
// lower ribs and back. Preserve all horizontal and sagittal coordinates.
for(let i=0;i<trial.pose.length;i+=3){
  const x=Math.abs(z[i]),front=-z[i+1],dz=Math.abs(z[i+2]-from)
  trial.pose[i+2]=lift*smoother((.138-x)/.063)*smoother((front+.006)/.096)*smoother((.149-dz)/.113)
}
assert.ok(Math.abs(from+trial.pose[peak*3+2]-to)<.0001)
console.log('Quer anterior landmark, metres',from,to,'lift',lift)
page('base-height',[body,trial].map(m=>[0,45,90].map(yaw=>[m,yaw,{
  span:.79,center:1.28,gesture:m===body?0:1,outline:.55,
  guides:[[from,[180,65,28]],[to,[9,109,114]]],current:m===body?from:to
}])),434,466)
