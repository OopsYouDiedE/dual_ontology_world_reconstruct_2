// Export only the calibrated body and footwear. No existing garment is a pattern input.
'use strict'
const {model, studio, heroes} = require('../proof.js')
const path = require('node:path'), fs = require('node:fs')
const Outfit = require(studio + '/outfit.js')
const dir = path.resolve(__dirname, '../../../artifacts/figure_fit/lab/atelier')
const parts = ['head','eyes','hair','lids','glasses','neck','anatomy','limbs','hands','feet','shoes']
function body(key) {
  const {model:m,options} = Outfit.outfit(model(key),Outfit.orders[key])
  const batches = m.batches.filter(b=>parts.includes(b.piece))
  return {m,options,batches}
}
if (require.main===module) {
  fs.mkdirSync(dir,{recursive:true})
  for (const key of heroes) {
    const {m,options,batches} = body(key)
    const tri = [], xyz = [], groups = [], ids = new Map()
    for (const b of batches) {
      const start = tri.length
      for (const i of m.tri.subarray(b.offset,b.offset+b.count)) {
        if (!ids.has(i)) {
          ids.set(i,xyz.length/3)
          xyz.push(...options.posedBody.subarray(i*3,i*3+3))
        }
        tri.push(ids.get(i))
      }
      groups.push([b.piece,start/3,tri.length/3])
    }
    const p = path.join(dir,key)
    fs.writeFileSync(p+'.json',JSON.stringify(groups))
    fs.writeFileSync(p+'.xyz',Buffer.from(Float32Array.from(xyz).buffer))
    fs.writeFileSync(p+'.tri',Buffer.from(Int32Array.from(tri).buffer))
  }
}
module.exports={body,dir}
