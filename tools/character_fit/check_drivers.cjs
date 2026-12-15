// Compare native vertices, counting each UV seam only once.
'use strict'
const {model,studio,heroes}=require('./proof.js')
const {simple,released}=require(studio+'/models/driver_study.js')
const full=require(studio+'/body_motion.js')
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict')
const folder=path.resolve(__dirname,'../../artifacts/figure_fit')
fs.mkdirSync(folder,{recursive:true})
const out=fs.openSync(path.join(folder,'drivers.f32'),'w')
for(const key of heroes){
  const m=model(key),{map}=full.bind(m),native=new Float32Array(18056*3)
  assert.deepEqual(map,simple.bind(m).map)
  for(const pose of ['wave','brace','walk'])for(let j=0;j<=16;j++){
    const t=j/16
    const values=[simple.deform(m,pose,t,false),full.deform(m,pose,t,false),
      full.deform(m,pose,t,true),released.deform(m,pose,t,true)]
    for(const data of values){
      const v=data||m.xyz
      for(let i=0;i<map.length;i++)native.set(v.subarray(3*i,3*i+3),map[i]*3)
      assert.ok(native.every(Number.isFinite))
      fs.writeSync(out,native)
    }
  }
}
fs.closeSync(out)
