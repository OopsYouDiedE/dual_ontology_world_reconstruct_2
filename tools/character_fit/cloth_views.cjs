// Identical camera, triangle buffers and light across solvers. No other garments.
const {studio,model,png}=require('./proof.js')
const Ink=require(studio+'/ink.js'),Outfit=require(studio+'/outfit.js')
const fs=require('node:fs'),path=require('node:path')
const {model:m,options}=Outfit.outfit(model('detective'),['shirt','pants','belt','tie','shoes'])
const [base,...names]=process.argv.slice(2)
const W=576,H=600,views=[[0,1.425,.752,0],[-20,1.229,.60,.183],[155,1.372,.474,0]]
for(const name of names){
 const read=(ext,T)=>{
   const file=fs.readFileSync(path.join(base,name,'cloth.'+ext))
   return new T(file.buffer,file.byteOffset,file.length/T.BYTES_PER_ELEMENT)
 }
 const xyz=read('xyz',Float32Array),faces=read('tri',Uint32Array),p=options.posedBody
 const posedBody=Float32Array.from([...p,...xyz])
 const tri=Uint32Array.from([...m.tri,...faces.map(t=>t+p.length/3)])
 const edges=Uint8Array.from([...m.edges,...read('edges',Uint8Array)])
 const cloth={...m.batches.find(g=>g.piece==='shirt'),kind:'net',offset:m.tri.length,count:faces.length}
 const skin=m.batches.filter(g=>!['shirt','tie','belt','pants','shoes'].includes(g.piece))
 for(const [i,[yaw,center,span,shift]] of views.entries()){
   const batches=i?[cloth]:[...skin,cloth]
   const buf=Ink.print(Ink.render({...m,batches,tri,edges,xyz:posedBody},{...options,posedBody,
     width:W*2,height:H*2,yaw,center,span,shift,clay:i>0,wire:i===2,opacity:.45,shadow:i===0,texture:true}),2)
   png(path.join(base,name,'view'+i+'.png'),buf,W,H)
 }
}
