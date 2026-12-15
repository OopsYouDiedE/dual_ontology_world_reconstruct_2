// Check every published stage, export its exact buffers for the BVH audit.
const {studio,heroes,model,png}=require('./proof.js')
const fs=require('node:fs'),assert=require('node:assert/strict'),path=require('node:path')
const Ink=require(studio+'/ink.js'),Outfit=require(studio+'/outfit.js')
const work=path.join(__dirname,'../../artifacts/figure_fit')
const out=path.join(studio,'evidence')
const skin=['limbs','anatomy','neck','feet','hands','head']
const entries=[]
function sheet(name,rows,w,h){
  const width=rows[0].length*w,height=h*rows.length
  const pixels=Buffer.alloc(width*height*4)
  for(const [j,row] of rows.entries())for(const [i,{model,options}] of row.entries()){
    const img=Ink.print(Ink.render(model,{...options,width:w*2,height:h*2,span:2.04,center:.945,sun:35}),2)
    for(let y=0;y<h;y++)pixels.set(img.subarray(y*w*4,(y+1)*w*4),((j*h+y)*width+i*w)*4)
  }
  png(path.join(out,'dressing-'+name+'.png'),pixels,width,height)
}
const all=[]
for(const key of heroes){
  const raw=model(key)
  const steps=[]
  for(const [group,order] of [['daily',Outfit.orders[key]],['training',Outfit.training]]){
    for(let i=group==='daily'?0:1;i<=order.length;i++){
      const items=order.slice(0,i)
      const look=Outfit.outfit(raw,items),m=look.model,v=look.options.posedBody
      if(group==='daily')steps.push(look)
      assert.ok(v.every(Number.isFinite))
      const pieces={}
      for(const g of m.batches){
        const part=skin.includes(g.piece)?'body':g.piece
        if(['hair','eyes','lids','glasses'].includes(part))continue
        assert.ok(part==='body'||items.includes(part))
        const list=pieces[part]??=[]
        for(let j=g.offset;j<g.offset+g.count;j++)list.push(m.tri[j])
      }
      assert.equal(pieces.body.length,18054*6)
      for(const item of items)assert.ok(pieces[item]?.length>0)
      const frame=key+'_'+group+i
      const dest=path.join(work,'look_'+frame)
      fs.writeFileSync(dest+'.bin',Buffer.from(v.buffer,v.byteOffset,v.byteLength))
      fs.writeFileSync(dest+'.json',JSON.stringify(pieces))
      entries.push(frame)
    }
  }
  all.push(steps)
}
fs.writeFileSync(path.join(work,'look_index.json'),JSON.stringify(entries))
console.log(entries.length,'looks with complete skin and cumulative garments')
if(process.argv.includes('--proof')){
  for(const [i,steps] of all.entries())sheet(heroes[i],[steps],290,550)
  sheet('cast',[all.map(a=>a.at(-1))],482,920)
}
