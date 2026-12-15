const {studio,model,png}=require('./proof.js')
const fs=require('node:fs'),path=require('node:path')
const Ink=require(studio+'/ink.js'),Outfit=require(studio+'/outfit.js')
const {model:m,options}=Outfit.outfit(model('detective'),['shirt','pants','belt','tie','shoes'])
const [base,...names]=process.argv.slice(2)
const W=700,H=740,canvas=Buffer.alloc(names.length*W*2*H*4),details=Buffer.alloc(canvas.length)
for (const [i,name] of names.entries()){
const file=path.join(base,name,'cloth.')
function read(ext,T){
  const buf=fs.readFileSync(file+ext)
  return new T(buf.buffer,buf.byteOffset,buf.length/T.BYTES_PER_ELEMENT)
}
const xyz=read('xyz',Float32Array),tr=read('tri',Uint32Array)
const orig=options.posedBody
const posedBody=Float32Array.from([...orig,...xyz])
const tri=Uint32Array.from([...m.tri,...tr.map(x=>x+orig.length/3)])
const edges=Uint8Array.from([...m.edges,...read('edges',Uint8Array)])
const cloth={...m.batches.find(g=>g.piece==='shirt'),kind:'net',offset:m.tri.length,count:tr.length}
const rest=m.batches.filter(g=>!['shirt','tie','belt'].includes(g.piece))
for(const row of [0,1,2,3]){
    const batches=row?[cloth]:[...rest,cloth]
    const img=Ink.print(Ink.render({...m,batches,tri,edges,xyz:posedBody},{...options,posedBody,width:2*W,height:2*H,
      center:[1.3,1.212,1.36,1.09][row],span:[1.01,.54,.55,.47][row],yaw:[0,-18,150,12][row],shift:[0,.18,0,-.19][row],
      wire:row>=2,opacity:.52,clay:!!row,shadow:!row,texture:true}),2)
    for(let y=0;y<H;y++)(row>=2?details:canvas).set(img.subarray(y*W*4,(y+1)*W*4),(((row%2)*H+y)*names.length*W+i*W)*4)
  }
}
png(path.join(base,'plate.png'),canvas,names.length*W,2*H)
png(path.join(base,'wire.png'),details,names.length*W,2*H)
