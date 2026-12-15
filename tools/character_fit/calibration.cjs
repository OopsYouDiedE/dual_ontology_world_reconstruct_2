/* Render a reproducible equal-camera reference before the eye correction.
   Only pixels are published. The previous mesh is never installed. */
'use strict'
const {execFileSync}=require('node:child_process'),zlib=require('node:zlib')
const path=require('node:path')
const {studio,png}=require('./proof.js')
const Ink=require(path.join(studio,'ink.js'))
const {rgba}=require('./studio_art.js')
const baseline='911dbca446c3f9b68082db1804bd65d046b2f074'
const prior=name=>execFileSync('git',['show',baseline+':docs/design/character_fit/models/'+name],{maxBuffer:32<<20,windowsHide:true})
const old=Ink.unpack(zlib.gunzipSync(Buffer.from(prior('lucian.js').toString('ascii').split('"')[3],'base64')))
for(const name of ['lucian_skin','lucian_locks'])Ink.paintings[name]=rgba(name,prior(name+'.png'))
const w=640,output=Buffer.alloc(w*w*16)
for(const [j,opts] of require(path.join(studio,'portrait_checks.js'))(old).entries()){
  const data=Ink.print(Ink.render(old,{...opts,width:2*w,height:2*w}),2)
  for(let y=0;y<w;y++)output.set(data.subarray(y*w*4,(y+1)*w*4),(4*y+j)*w*4)
}
png(path.join(studio,'evidence/lucian-before.png'),output,4*w,w)
