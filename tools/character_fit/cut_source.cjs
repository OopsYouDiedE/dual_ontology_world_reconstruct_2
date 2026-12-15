// One registered mesh source for seam charts and controller skins.
const {studio,model,heroes}=require('./proof.js')
const fs=require('node:fs'),path=require('node:path')
const Outfit=require(studio+'/outfit.js')
const work=path.join(__dirname,'../../artifacts/figure_fit')
const neck={}
for(const key of heroes){
  const raw=model(key)
  const daily=Outfit.orders[key]
  const inner=daily.slice(0,daily.findIndex(p=>['jacket','coat'].includes(p)))
  for(const [layer,order] of [['Training',Outfit.training],['Shirt',inner],['Coat',daily]]){
    const {model:m,options}=Outfit.outfit(raw,order)
    if(layer==='Coat')neck[key]=m.necklines
    const file=path.join(work,'cut_'+key+'_'+layer)
    const {tri,edges,uv,batches}=m
    fs.writeFileSync(file+'.json',JSON.stringify({batches,neck:m.necklines,duplicates:m.info.uvCopies}))
    if(m.raised&&layer==='Shirt'){
      const open=require(studio+'/fastenings.js').unbutton(m,options.posedBody)
      fs.writeFileSync(file+'.open',Buffer.from(open.buffer))
    }
    if(m.raised)fs.writeFileSync(file+'.raised',Buffer.from(m.raised.buffer))
    for(const [ext,arr] of Object.entries({tri,edges,uv,xyz:options.posedBody}))
      fs.writeFileSync(file+'.'+ext,Buffer.from(arr.buffer,arr.byteOffset,arr.byteLength))
  }
}

fs.writeFileSync(path.join(studio,'models/necklines.js'),'const necklineData='+JSON.stringify(neck)+'\n')
