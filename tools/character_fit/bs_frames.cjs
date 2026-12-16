const {studio,model,png}=require('./proof.js')
const fs=require('node:fs'),path=require('node:path')
const Ink=require(studio+'/ink.js'),Outfit=require(studio+'/outfit.js')
const {model:m,options}=Outfit.outfit(model('detective'),['shirt','pants','belt','tie','shoes'])
const base=path.resolve(__dirname,'../../artifacts/figure_fit/lab',process.argv[2])
const W=640,H=600
for(const [name,yaw,shift] of [['wave',-20,0],['brace',58,-.22],['signature',-62,.09]]){
 if(!fs.existsSync(path.join(base,name)))continue
 const n=fs.readdirSync(path.join(base,name,'models/poses')).length-1
 for(let j=0;j<=n;j+=Math.max(1,n/30)){
  const dir=path.join(base,name,'f'+j)
  if(!fs.existsSync(path.join(dir,'report.json'))||fs.existsSync(path.join(dir,'rear.png')))continue
  function read(file,T){
    const b=fs.readFileSync(path.join(dir,file))
    return new T(b.buffer,b.byteOffset,b.length/T.BYTES_PER_ELEMENT)
  }
  const xyz=read('cloth.xyz',Float32Array),tr=read('cloth.tri',Uint32Array)
  const orig=read('body.xyz',Float32Array)
  const posedBody=Float32Array.from([...orig,...xyz])
  const tri=Uint32Array.from([...m.tri,...tr.map(x=>x+orig.length/3)])
  const edges=Uint8Array.from([...m.edges,...read('cloth.edges',Uint8Array)])
  const cloth={...m.batches.find(g=>g.piece==='shirt'),kind:'net',offset:m.tri.length,count:tr.length}
  const rest=m.batches.filter(g=>['neck','head','anatomy','limbs','hands','eyes','lids','glasses','hair','pants'].includes(g.piece))
  for(const wire of [false,true]){
    const batches=wire?[cloth]:[...rest,cloth]
    const img=Ink.print(Ink.render({...m,batches,tri,edges,xyz:posedBody},{...options,posedBody,width:2*W,height:2*H,
      center:wire?1.24:1.27,span:wire?1.16:1.29,yaw:wire?yaw+155:yaw,shift:(wire?-1:1)*shift*j/n,
      wire,opacity:.56,clay:wire,shadow:!wire,texture:true}),2)
    png(path.join(dir,wire?'rear.png':'view.png'),img,W,H)
  }
 }
}
