const {studio,model}=require('./proof.js')
const fs=require('node:fs'),path=require('node:path')
const motion=require(studio+'/body_motion.js')
const raw=model('detective'),rig=motion.calibrated(raw,require(studio+'/models/anatomy_rig.js'))
const [dir,name,n]=process.argv.slice(2)
const ref=motion.deform(rig,name,0)
for(let i=0;i<=+n;i++){
  const t=i/n,p=motion.deform(rig,name,t*t*(3-2*t))
  for(let j=0;j<p.length;j++)p[j]-=ref[j]
  fs.writeFileSync(path.join(dir,i+'.bin'),Buffer.from(p.buffer,p.byteOffset,p.byteLength))
}
