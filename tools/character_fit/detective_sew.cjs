const {studio,model,png}=require('./proof.js')
const fs=require('node:fs'),path=require('node:path')
const Ink=require(studio+'/ink.js'),Outfit=require(studio+'/outfit.js')
const {model:m,options}=Outfit.outfit(model('detective'),['shirt','pants','belt','tie','shoes'])
const file=path.join(studio,'../../../artifacts/figure_fit/net.')
function read(ext,T){
  const buf=fs.readFileSync(file+ext)
  return new T(buf.buffer,buf.byteOffset,buf.length/T.BYTES_PER_ELEMENT)
}
const xyz=read('xyz',Float32Array),tr=read('tri',Uint32Array)
const orig=options.posedBody
const posedBody=Float32Array.from([...orig,...xyz.map(x=>x/1000)])
const tri=Uint32Array.from([...m.tri,...tr.map(x=>x+orig.length/3)])
const edges=Uint8Array.from([...m.edges,...read('edges',Uint8Array)])
const cloth={...m.batches.find(g=>g.piece==='shirt'),kind:'net',offset:m.tri.length,count:tr.length-84}
const buttons={...cloth,offset:cloth.offset+cloth.count,count:84,color:0x885533,hex:'885533'}
const rest=m.batches.filter(g=>!['shirt','tie','belt'].includes(g.piece))
const W=760,H=790,canvas=Buffer.alloc(3*W*2*H*4)
for(const row of [0,1]){
  for(const [i,yaw] of (row?[24,145,-17]:[0,50,180]).entries()){
    const batches=row?[cloth,buttons]:[...rest,cloth,buttons]
    const img=Ink.print(Ink.render({...m,batches,tri,edges,xyz:posedBody},{...options,posedBody,width:2*W,height:2*H,
      center:row?(i===2?1.055:1.35):1.285,span:row?(i===2?.52:.57):1.01,yaw,shift:row&&i===2?.19:0,
      wire:!!row,clay:!!row,stitches:!!row,opacity:.57,shadow:!row,texture:true}),2)
    for(let y=0;y<H;y++)canvas.set(img.subarray(y*W*4,(y+1)*W*4),((row*H+y)*3*W+i*W)*4)
  }
}
png(studio+'/evidence/detective-sewn.png',canvas,3*W,2*H)
