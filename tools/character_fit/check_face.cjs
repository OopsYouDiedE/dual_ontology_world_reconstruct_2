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
// surface. Undo the rigid pitch to compare the underlying rim shapes.
const rim=m.batches.find(g=>g.piece==='glasses'&&g.hex==='563d30')
const ids=[...new Set(m.tri.slice(rim.offset,rim.offset+rim.count))].sort((a,b)=>a-b)
assert.equal(ids.length,2*49*7)
function wire(v){
  return Array.from({length:98},(_,j)=>[0,1,2].map(axis=>
    ids.slice(j*7,j*7+7).reduce((a,i)=>a+v[i*3+axis]*1000,0)/7))
}
const previous=study(m,{frames:0},neutral)
const old=wire(previous),current=wire(neutral)
const top=current[36],bottom=current[12]
const tilt=Math.atan2(bottom[1]-top[1],top[2]-bottom[2])
const angle=tilt*180/Math.PI
assert.ok(Math.abs(angle-7)<.12,'rim pitch or direction changed')
const plane=current.map(([,y,z])=>y*Math.cos(tilt)+z*Math.sin(tilt))
const residual=Math.max(...plane)-Math.min(...plane)
assert.ok(residual<.08,'rims no longer coplanar')
const profile=Math.max(...current.map(([x,y,z],i)=>Math.hypot(x-old[i][0],
  (z-m.info.points.Eye[2]*1000)/Math.cos(tilt)+m.info.points.Eye[2]*1000-old[i][2])))
assert.ok(profile<.06,'rim profile changed')
function diameter(v){
  const centres=wire(v)
  return 2*ids.reduce((sum,id,i)=>sum+Math.hypot(...centres[Math.floor(i/7)]
    .map((coord,k)=>coord-v[id*3+k]*1000)),0)/ids.length
}
console.log('Wire diameter mm',diameter(previous),diameter(neutral),'pitch degrees',angle,
  'plane spread mm',residual,'unpitched centre line delta mm',profile)
assert.ok(Math.abs(diameter(neutral)-1.30)<.02)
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
fs.writeFileSync(path.join(folder,'frame_test.json'),JSON.stringify({count:m.info.count,triangles,
  bridge:m.batches.find(g=>g.piece==='glasses'&&g.hex==='412a20').count/3}))
console.log('UV seam and body invariance passed')
