// Use the project's offline portrait renderer. Feed it only solved cloth meshes.
'use strict'
const {studio,png} = require('../proof.js')
const {body} = require('./body.cjs')
const fs = require('node:fs'), path = require('node:path')
const Ink = require(studio+'/ink.js')
const file = process.argv[2], dir=path.dirname(file)
const {key,parts,views} = JSON.parse(fs.readFileSync(file,'utf8'))
const {m,options,batches:base} = body(key)
const pos=Array.from(options.posedBody), tris=Array.from(m.tri)
const eg=Array.from(m.edges), uv=Array.from(m.uv)
const maps = {}, clothes=[]
for(const {name,hex,faces,points,tex,atlas,bits,group,role} of parts) {
  const off=pos.length/3
  if (atlas && !maps[atlas]) maps[atlas]=fs.readFileSync(path.resolve(dir,atlas))
  clothes.push({kind:atlas?'cloth':'net',piece:name,offset:tris.length,count:faces.length,
                states:'1',hex,color:parseInt(hex,16),fabricMap:maps[atlas],group,role})
  for (const a of points) pos.push(a)
  for (const a of faces) tris.push(a+off)
  for (const a of bits) eg.push(a)
  if(tex)for(const a of tex)uv.push(a)
  else for(let i=0;i<points.length/3;i++)uv.push(0,0)
}
const posedBody=Float32Array.from(pos),tri=Uint32Array.from(tris),edges=Uint8Array.from(eg)
const mesh={...m,tri,edges,xyz:posedBody,uv:Uint16Array.from(uv)}
for(const view of views) {
  const {name,w,h,ss=2,hide=[],groups,trim=true,model=true,transparent=false,...opts}=view
  const keep = model?base.filter(b=>!hide.includes(b.piece)):[]
  const batches=keep.concat(clothes.filter(g=>(!groups||groups.includes(g.group))&&
                     (trim||g.role==='net')&&!hide.includes(g.piece)))
  const img=Ink.print(Ink.render({...mesh,batches},{...options,posedBody,outfit:true,
          width:w*ss,height:h*ss,shadow:!opts.clay,texture:!opts.clay,
          outline:opts.clay?0:.72,opacity:.53,...opts}),ss,transparent)
  png(path.resolve(dir,name+'.png'),img,w,h)
}
