'use strict'
const {studio,model}=require('./proof.js')
const study=require(studio+'/detective_face.js')
const motion=require(studio+'/body_motion.js')
const assert=require('node:assert/strict')
const fs=require('node:fs')
const path=require('node:path')
const folder=path.resolve(__dirname,'../../artifacts/figure_fit')
fs.mkdirSync(folder,{recursive:true})
const m=model('detective'),{map}=motion.bind(m)
const neutral=motion.deform(m,'walk',0)
// Average each seven-sided wire section rather than measuring its outer
// surface. Both lens centres must share the same depth, in the upright rest pose.
const rim=m.batches.find(g=>g.piece==='glasses'&&g.hex==='563d30')
const ids=[...new Set(m.tri.slice(rim.offset,rim.offset+rim.count))].sort((a,b)=>a-b)
assert.equal(ids.length,2*49*7)
function wire(v){
  return Array.from({length:98},(_,j)=>[0,1,2].map(axis=>
    ids.slice(j*7,j*7+7).reduce((a,i)=>a+v[i*3+axis]*1000,0)/7))
}
const depth=v=>wire(v).map(p=>p[1])
for(const [label,v] of [['old',study(m,{frames:0},neutral)],['current',neutral]]){
  const y=depth(v),range=Math.max(...y)-Math.min(...y)
  console.log(label,'wire centre depth spread mm',range.toFixed(4))
  if(label==='current')assert.ok(range<.05)
}
const old=wire(study(m,{frames:0},neutral)),current=wire(neutral)
const profile=Math.max(...current.map(([x,y,z],i)=>Math.hypot(x-old[i][0],z-old[i][2])))
assert.ok(profile<.05,'front silhouette changed')
const dx=current[0].map((x,i)=>x-current[49][i])
const dz=current[12].map((x,i)=>x-current[36][i])
const normal=dx.map((_,i)=>dx[(i+1)%3]*dz[(i+2)%3]-dx[(i+2)%3]*dz[(i+1)%3])
const angle=Math.acos(Math.abs(normal[2])/Math.hypot(...normal))*180/Math.PI
console.log('Front centre-line delta mm',profile.toFixed(4),'angle to ground',angle.toFixed(4))
assert.ok(angle>89.99)
const file=fs.openSync(path.join(folder,'face_test.f32'),'w')
for(const form of [0,.5,1])for(const gaze of [0,.5,1])for(const frames of [0,.5,1]){
  const v=study(m,{form,gaze,frames},neutral)
  const body=new Float32Array(18056*3)
  assert.ok(v.every(Number.isFinite))
  for(let i=0;i<map.length;i++){
    for(let k=0;k<3;k++){
      const p=3*i+k
      if(map[i]===map[i-1])assert.equal(v[p],v[p-3])
      if(neutral[i*3+2]<1.49)assert.equal(v[p],neutral[p])
      body[map[i]*3+k]=v[p]
    }
  }
  fs.writeSync(file,body)
  fs.writeSync(file,v)
}
fs.closeSync(file)
const triangles=m.batches.filter(g=>g.piece==='glasses').flatMap(g=>Array.from(m.tri.slice(g.offset,g.offset+g.count)))
fs.writeFileSync(path.join(folder,'frame_test.json'),JSON.stringify({count:m.info.count,triangles}))
console.log('UV seam and body invariance passed')
