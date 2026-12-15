const {studio,model,png}=require('./proof.js')
const fs=require('node:fs'),path=require('node:path')
const Ink=require(studio+'/ink.js'),Outfit=require(studio+'/outfit.js')
const {model:m,options}=Outfit.outfit(model('detective'),['shirt','pants','belt','tie','shoes','coat'])
const [tag,key,variant='']=process.argv.slice(2)
const base=path.join(__dirname,'../../artifacts/figure_fit/lab',tag)
const dir=variant?path.join(base,key,variant):base
const W=520,H=1040
function read(file,T){
 const b=fs.readFileSync(file)
 return new T(b.buffer,b.byteOffset,b.length/T.BYTES_PER_ELEMENT)
}
const batches=m.batches.filter(g=>!['coat','shirt','pants','belt','tie'].includes(g.piece))
let pos=Array.from(options.posedBody),tris=Array.from(m.tri),eg=Array.from(m.edges)
for(const [part,piece,color] of [['shirt','shirt',0xeee0c6],['trouser','pants',0x665e5b],['tailcoat','coat',0x394252]]){
 if(part==='tailcoat'&&key!=='tailcoat')continue
 const file=path.join(fs.existsSync(path.join(dir,part+'.xyz'))?dir:base,part+'.')
 const xyz=read(file+'xyz',Float32Array),tr=read(file+'tri',Uint32Array)
 const src=m.batches.find(g=>g.piece===piece)
 const groups=part==='tailcoat'?JSON.parse(fs.readFileSync(path.join(base,part+'.parts'))):null
 for(let first=0;first<tr.length/3;){
   let end=first+1
   if(groups) while(end<groups.length&&groups[end]===groups[first])end++
   else end=tr.length/3
   const tint=groups&&/collar|lapel/.test(groups[first])?0x52586a:color
   batches.push({...src,piece,kind:'net',offset:tris.length+first*3,count:(end-first)*3,hex:tint.toString(16),color:tint})
   first=end
 }
 const off=pos.length/3
 for(const i of tr)tris.push(i+off)
 for(const a of xyz)pos.push(a)
 for(const a of read(file+'edges',Uint8Array))eg.push(a)
}
const posedBody=Float32Array.from(pos),tri=Uint32Array.from(tris),edges=Uint8Array.from(eg)
const canvas=Buffer.alloc(4*W*H*4)
for(const [i,yaw] of [0,48,165,-30].entries()){
 const wire=i===3
 const show=wire?batches.filter(g=>g.piece===(key==='tailcoat'?'coat':'pants')):batches
 const img=Ink.print(Ink.render({...m,batches:show,tri,edges,xyz:posedBody},{...options,posedBody,width:2*W,height:2*H,
  center:wire?(key==='trouser'?.62:1.03):.88,span:wire?(key==='trouser'?1.17:1.49):1.87,yaw,
  wire,opacity:.62,clay:wire,shadow:!wire,texture:true}),2)
 for(let y=0;y<H;y++)canvas.set(img.subarray(y*W*4,(y+1)*W*4),(y*4*W+i*W)*4)
}
png(path.join(dir,key+'.png'),canvas,4*W,H)
