// Compare studio metric to the independent Blender/NumPy SVD audit.
const fs=require('node:fs'),path=require('node:path'),zlib=require('node:zlib')
const assert=require('node:assert/strict')
const dir=path.resolve(__dirname,'../../docs/design/character_fit')
const ink=require(path.join(dir,'ink.js'))
const audit=JSON.parse(fs.readFileSync(path.resolve(__dirname,'../../artifacts/figure_fit/cloth_audit.json')))
let samples=0,worst=0
for(const [key,rows] of Object.entries(audit)){
  const packed=fs.readFileSync(path.join(dir,'models',key+'.js'),'ascii').split('"')[3]
  const model=ink.unpack(zlib.gunzipSync(Buffer.from(packed,'base64')))
  const base=ink.selected(model,{bodyOnly:true})
  assert.ok(base.every(g=>g.states.includes('4')&&!['cloth','hair','crown','leather'].includes(g.kind)))
  assert.equal(base.filter(g=>!['eyes','lids'].includes(g.piece)).reduce((a,g)=>a+g.count,0),18054*6)
  for(const [step,row] of rows.entries()){
    const v=ink.points(model,{gesture:step/Math.max(1,rows.length-1)})
    for(const [label,ref] of Object.entries(row.pieces)){
      const [name,state]=label.split('@')
      const groups=model.batches.filter(g=>g.piece===name&&g.kind==='cloth'&&(!state||g.states===state))
      const {ratio}=ink.deformation(model,v,groups)
      assert.notEqual(ratio,null)
      const delta=Math.abs(ratio*100-ref.area20)
      assert.ok(delta<.05,[key,label,step,ratio*100,ref.area20].join(' '))
      worst=Math.max(worst,delta)
      samples++
    }
  }
}
console.log('Studio vs SVD:',samples,'samples. Maximum difference in percentage points:',worst)
