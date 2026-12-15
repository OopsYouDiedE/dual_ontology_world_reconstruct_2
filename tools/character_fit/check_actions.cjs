// Reassemble the native vertex order, checking all split UV vertices.
const {model,heroes,studio}=require('./proof.js')
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict')
const motion=require(studio+'/body_motion.js')
const dir=path.join(studio,'../../../artifacts/figure_fit')
fs.mkdirSync(dir,{recursive:true})
const frames=[],pivots=[]
const steps=16
for(const key of heroes){
  const m=model(key),{map}=motion.bind(m)
  const d=new Float32Array(18056*3)
  assert.deepEqual(Object.keys(motion.poses),['walk','brace','wave','signature'])
  assert.equal(map.length,m.tri.subarray(0,108324).reduce((a,b)=>Math.max(a,b),0)+1)
  for(const pose of Object.keys(motion.poses))for(let step=0;step<=steps*2;step++){
    const t=step/(steps*2)
    const v=motion.deform(m,pose,t)
    assert.ok(v.every(Number.isFinite))
    if(t===1){
      const base=motion.deform(m,pose,t,false)
      const distance=map.map((_,i)=>Math.hypot(...[0,1,2].map(k=>v[i*3+k]-base[i*3+k]))*1000)
      const peak=Math.max(...distance)
      console.log(key,pose,'peak transferred mm',peak.toFixed(2))
      assert.ok(peak>1&&peak<140)
    }
    for(let i=0;i<map.length;i++){
      if(i&&map[i]===map[i-1])for(let j=0;j<3;j++)assert.equal(v[3*i+j],v[3*i+j-3])
      d.set(v.subarray(3*i,3*i+3),map[i]*3)
    }
    if(t===0){
      for(let i=0;i<map.length;i++)for(let k=0;k<3;k++)
        assert.ok(Math.abs(v[i*3+k]-m.xyz[i*3+k])<.000052)
    }
    pivots.push(Buffer.from(motion.skeleton(m,pose,t).points.buffer))
    frames.push(Buffer.from(d.buffer.slice(0)))
  }
}
fs.writeFileSync(path.join(dir,'pivots.f32'),Buffer.concat(pivots))
fs.writeFileSync(path.join(dir,'actions.f32'),Buffer.concat(frames))
console.log(frames.length,'body samples. UV copies coincide.')
