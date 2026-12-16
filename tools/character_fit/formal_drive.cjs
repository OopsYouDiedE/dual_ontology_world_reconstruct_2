const {studio,model,png}=require('./proof.js')
const fs=require('node:fs'),path=require('node:path')
const Ink=require(studio+'/ink.js'),Outfit=require(studio+'/outfit.js')
const M=require(studio+'/body_motion.js'),raw=model('detective')
const rig=M.calibrated(raw,require(studio+'/models/anatomy_rig.js'))
const {model:m,options}=Outfit.outfit(raw,Outfit.orders.detective)
const dir=path.resolve(__dirname,'../../artifacts/figure_fit/formal-trim')
const file=x=>path.join(dir,x)
const parts=JSON.parse(fs.readFileSync(file('scene.json')))
const rest=m.batches.filter(g=>!['coat','shirt','pants','belt','tie'].includes(g.piece))
const clips=['walk','wave','brace','signature']
const n=12
function save(name,a){fs.writeFileSync(file(name),Buffer.from(a.buffer,a.byteOffset,a.byteLength))}
if(process.argv[2]==='sample'){
 const ref=M.deform(rig,'walk',0)
 save('base.xyz',options.posedBody)
 for(const group of ['skin','shoes','feet']){
  const list=group==='skin'?['head','neck','hands','limbs','anatomy']:[group]
  save(group+'.tri',Uint32Array.from(rest.filter(g=>list.includes(g.piece)).flatMap(g=>Array.from(m.tri.slice(g.offset,g.offset+g.count)))))
 }
 for(const clip of clips)for(let j=0;j<=n;j++){
  const p=M.deform(rig,clip,j/n)
  for(let k=0;k<p.length;k++)p[k]-=ref[k]
  save(clip+j+'.delta',p)
 }
 process.exit()
}
const tris=Array.from(m.tri),eg=Array.from(m.edges),full=[],inside=[]
let off=options.posedBody.length/3
for(const {name,hex,faces,points} of parts){
 const g={...m.batches.find(g=>g.piece==='coat'),kind:'net',offset:tris.length,count:faces.length,hex,color:parseInt(hex,16)}
 full.push(g)
 if(/^(shirt_|trouser_|tie_|collar_|belt|keeper|buckle)/.test(name))inside.push(g)
 for(const i of faces)tris.push(i+off)
 off+=points.length/3
 for(let i=0;i<faces.length;i+=3)eg.push(0)
}
const tri=Uint32Array.from(tris),edges=Uint8Array.from(eg)
function render(stem,yaw,W,H,span=1.9,list=full){
 const posedBody=new Float32Array(fs.readFileSync(file(stem+'.xyz')).buffer)
 if(posedBody.length!==3*off)throw Error(stem)
 return Ink.print(Ink.render({...m,batches:rest.concat(list),tri,edges,xyz:posedBody},{...options,posedBody,
   width:2*W,height:2*H,center:.88,span,yaw,shadow:true,texture:true,outline:1}),2)
}
function plate(name,views,W=460,H=840){
 const canvas=Buffer.alloc(views.length*W*H*4)
 for(const [i,[stem,yaw,list]] of views.entries()){
   const img=render(stem,yaw,W,H,1.9,list)
   for(let y=0;y<H;y++)canvas.set(img.subarray(y*W*4,(y+1)*W*4),(y*views.length*W+i*W)*4)
 }
 png(file(name+'.png'),canvas,views.length*W,H)
}
const method=process.argv[2]||'correct'
plate('poses',clips.map((k,i)=>[method+k+12,[60,0,55,65][i]]),610,900)
plate('angles',[[method+'walk0',0,inside],[method+'walk0',0],[method+'walk0',90],[method+'walk0',180]])

plate('knee', [0,42,90,145].map(y=>[method+'signature12',y]),540,900)
plate('test', ['nearest','local','correct'].map(k=>[k+'signature12',70]),560,900)
if(process.argv.includes('movie')){
 const w=540,h=756
 for(let j=0;j<=n;j++){
  const buf=Buffer.alloc(w*h*4*4)
  for(const [i,k] of clips.entries()){
   const img=render(method+k+j,[60,0,55,65][i],w,h,2.04)
   for(let y=0;y<h;y++)buf.set(img.subarray(y*w*4,(y+1)*w*4),(y*4+i)*w*4)
  }
  png(file('take'+j+'.png'),buf,w*4,h)
 }
}
