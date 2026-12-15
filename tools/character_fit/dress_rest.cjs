// Export the exact browser bind frame for the offline clearance pass.
const {model,heroes,studio}=require('./proof.js')
const outfit=require(studio+'/outfit.js')
const fs=require('node:fs'),path=require('node:path')
for(const key of heroes){
  const m=model(key),{shod}=outfit.fit(m)
  const pieces={body:[]}
  const triangles={}
  for(const g of m.batches){
    const piece=['head','neck','limbs','anatomy','hands','feet'].includes(g.piece)?'body':g.piece
    if(piece==='body'||[...outfit.orders[key],...outfit.training,'culottes'].includes(piece)){
      (pieces[piece]??=[]).push(...m.tri.subarray(g.offset,g.offset+g.count))
      const list=triangles[piece]??=[]
      for(let i=g.offset/3;i<(g.offset+g.count)/3;i++)list.push([i,m.edges[i]])
    }
  }
  const dest=path.join(__dirname,'../../artifacts/figure_fit/dress_'+key)
  fs.writeFileSync(dest+'.json',JSON.stringify({pieces,triangles}))
  fs.writeFileSync(dest+'.bin',Buffer.from(shod.buffer,shod.byteOffset,shod.byteLength))
}
