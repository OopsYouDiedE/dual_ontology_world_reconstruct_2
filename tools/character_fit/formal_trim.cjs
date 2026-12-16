// Render the same fitted meshes as the GLB, in the character studio's Z-up frame.
const {studio,model,png}=require('./proof.js')
const fs=require('node:fs'),path=require('node:path')
const Ink=require(studio+'/ink.js'),Outfit=require(studio+'/outfit.js')
const {model:m,options}=Outfit.outfit(model('detective'),['shirt','pants','belt','tie','shoes','coat'])
const work=path.join(__dirname,'../../artifacts/figure_fit/formal-trim')
const parts=JSON.parse(fs.readFileSync(path.join(work,'scene.json')))
const rest=m.batches.filter(g=>!['coat','shirt','pants','belt','tie'].includes(g.piece))
let pos=Array.from(options.posedBody),tris=Array.from(m.tri),eg=Array.from(m.edges)
const full=[],inside=[],before=[]
for(const {name,hex,faces,points} of parts){
 const original=/^(shirt_|trouser_|tailcoat_)/.test(name)
 const g={...m.batches.find(g=>g.piece==='coat'),kind:'net',offset:tris.length,count:faces.length,hex,color:parseInt(hex,16)}
 full.push(g)
 if(original)before.push(g)
 if(/^(shirt_|trouser_|tie_|collar_|belt|keeper|buckle)/.test(name))inside.push(g)
 const off=pos.length/3
 for(const i of faces)tris.push(i+off)
 for(const a of points)pos.push(a)
 for(let i=0;i<faces.length;i+=3)eg.push(0)
}
const posedBody=Float32Array.from(pos),tri=Uint32Array.from(tris),edges=Uint8Array.from(eg)
function plate(name,W,H,views){
 const canvas=Buffer.alloc(views.length*W*H*4)
 for(const [i,[list,yaw,center,span]] of views.entries()){
   const batches=rest.concat(list)
   const img=Ink.print(Ink.render({...m,batches,tri,edges,xyz:posedBody},{...options,posedBody,width:2*W,height:2*H,
     center,span,yaw,clay:false,shadow:true,texture:true,outline:span<1?.53:1}),2)
   for(let y=0;y<H;y++)canvas.set(img.subarray(y*W*4,(y+1)*W*4),(y*views.length*W+i*W)*4)
 }
 png(path.join(studio,'evidence','formal-'+name+'.png'),canvas,views.length*W,H)
}
plate('accessories',534,1060,[[inside,0],[full,0],[full,-38],[full,160]].map(([list,y])=>[list,y,.88,1.86]))
plate('details',690,855,[[before,0],[full,0],[full,30]].map(([list,y])=>[list,y,1.322,.618]))
