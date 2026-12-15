const {studio,model,png}=require('./proof.js')
const fs=require('node:fs'),path=require('node:path')
const Ink=require(studio+'/ink.js'),Outfit=require(studio+'/outfit.js')
const {model:m,options}=Outfit.outfit(model('detective'),['shirt','pants','belt','tie','shoes'])
const raw=fs.readFileSync(path.join(studio,'../../../artifacts/figure_fit/shirt_drape.xyz'))
const after=new Float32Array(raw.buffer,raw.byteOffset,raw.length/4)
if(after.length!==options.posedBody.length)throw Error('stale vertices')
const W=820,H=626,canvas=Buffer.alloc(2*W*2*H*4)
for(const [i,posedBody] of [options.posedBody,after].entries()){
  for(const row of [0,1]){
    const batches=m.batches.filter(g=>row?g.piece==='shirt':!['tie','belt'].includes(g.piece))
    const img=Ink.print(Ink.render({...m,batches},{...options,posedBody,width:2*W,height:2*H,
      center:row?1.285:1.335,span:row?.55:.915,yaw:row?23:0,shift:row?.066:0,
      wire:!!row,clay:!!row,stitches:!!row,opacity:.58,shadow:!row}),2)
    for(let y=0;y<H;y++)canvas.set(img.subarray(y*W*4,(y+1)*W*4),((row*H+y)*2*W+i*W)*4)
  }
}
png(studio+'/evidence/shirt-drape.png',canvas,2*W,2*H)
