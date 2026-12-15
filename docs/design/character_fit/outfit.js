/* Dress the calibrated neutral rig. Distances in the fit record are in mm. */
'use strict'
const Outfit=(()=>{
  const node=typeof module!=='undefined'
  const neck=node?require('./neckline.js'):Neckline
  const fasteners=node?require('./fastenings.js'):Fastenings
  const recut=node?require('./recut.js'):Recut
  const skin=node?require('./body_motion.js'):BodyMotion
  const table=node?require('./models/anatomy_rig.js'):anatomyRig
  const orders={
    detective:['shirt','pants','belt','tie','shoes','coat'],
    hale:['vest','overalls','belt','towel','shoes','jacket'],
    quer:['shirt','stockings','skirt','belt','shoes','jacket','scarf'],
    lucian:['shirt','pants','vest','cravat','shoes','spats','coat','cape']
  }
  const training=['shorts','tee']
  const titles={shirt:'衬衫',pants:'长裤',belt:'腰带',tie:'领带',shoes:'鞋靴',coat:'大衣',vest:'背心',
    overalls:'背带裤',towel:'腰巾',jacket:'夹克',stockings:'长袜',skirt:'六片裙',scarf:'围巾',
    cravat:'领结',spats:'鞋罩',cape:'披肩',tee:'训练上衣',shorts:'训练短裤'}
  function title(key,item){
    if(!item)return '素体'
    const variants={detective:{shoes:'皮鞋',coat:'燕尾服'},hale:{vest:'针织背心',shoes:'工装靴',jacket:'工装夹克'},
      quer:{shirt:'立领衬衫',jacket:'短夹克',shoes:'系带靴'},lucian:{vest:'马甲',coat:'礼服外套',shoes:'皮鞋'}}
    return variants[key][item]||titles[item]
  }
  const smooth=x=>{x=Math.max(0,Math.min(1,x));return x*x*(3-2*x)}
  function curve(z,band,values){
    let i=1
    while(i<band.length-1&&z>band[i])i++
    const t=smooth((z-band[i-1])/(band[i]-band[i-1]))
    return values[i-1]*(1-t)+values[i]*t
  }
  const cache=new WeakMap()
  function fit(m){
    if(cache.has(m))return cache.get(m)
    const key=m.info.key,c=table[key].fit
    const rig=skin.calibrated(m,table)
    const bare=skin.deform(rig,'walk',0)
    const band=[135,...c.levels.slice().reverse(),c.neck]
    const pivot=[135,c.knee-76,c.knee+76,c.hip-65]
    const width=[0,...c.width.slice().reverse(),0],depth=[0,...c.depth.slice().reverse(),0]
    const shod=bare.slice()
    // Work in the original shoe frame, then lower the whole outfit for bare feet.
    for(let i=2;i<shod.length;i+=3)shod[i]+=c.floor*.001
    const pieces=new Set([...orders[key],...training,'culottes'])
    for(const g of m.batches)if(pieces.has(g.piece)){
      for(let j=g.offset;j<g.offset+g.count;j++){
        const i=m.tri[j]*3,x=m.xyz[i]*1000,y=m.xyz[i+1]*1000
        let z=m.xyz[i+2]*1000-c.floor
        const arm=smooth((Math.abs(x)-160)/64)*smooth((z-c.hip+185)/125)
        z+=(1-arm)*curve(z,pivot,[0,c.lower,c.lower,0])
        const factor=(1-arm*(1-smooth((z-c.elbow-78)/130)))*smooth((Math.abs(z-c.knee-c.lower)-70)/102)
        shod[i]=x*(1+factor*curve(z,band,width))*.001
        shod[i+1]=y*(1+factor*curve(z,band,depth))*.001
        shod[i+2]=(z+c.floor)*.001
        bare[i]=shod[i];bare[i+1]=shod[i+1];bare[i+2]=z*.001
      }
    }
    const state={bare,shod}
    cache.set(m,state)
    return state
  }
  function adjust(m,data){
    const state=fit(m)
    if(state.adjusted)return
    for(const key of ['base','loose','pressed']){
      const bytes=data[key]
      const delta=new Int16Array(bytes.buffer,bytes.byteOffset,bytes.byteLength/2)
      if(delta.length!==state.bare.length)throw Error('衣片与人物版本不一致')
      if(key==='base')for(let i=0;i<delta.length;i++){
        state.shod[i]+=delta[i]*.0001
        state.bare[i]+=delta[i]*.0001
      }
      else state[key]=delta
    }
    const omit=new Set(data.omit)
    state.batches=[]
    for(const g of m.batches){
      const end=g.offset+g.count
      let start=g.offset
      for(let j=start;j<end;j+=3)if(omit.has(j/3)){
        if(j>start)state.batches.push({...g,offset:start,count:j-start})
        start=j+3
      }
      if(start<end)state.batches.push({...g,offset:start,count:end-start})
    }
    state.feet=data.feet
    state.adjusted=true
  }
  function outfit(m,items){
    const state=fit(m)
    if(node&&!state.adjusted){
      const data=require('./models/dress_clearance.js')[m.info.key]
      const load=k=>require('node:zlib').gunzipSync(Buffer.from(data[k],'base64'))
      adjust(m,{base:load('base'),pressed:load('pressed'),loose:load('loose'),omit:data.omit,feet:data.feet})
    }
    if(!state.adjusted)throw Error('请先加载试衣数据')
    const on=new Set(items),boots=on.has('shoes')
    if(on.has('skirt'))on.add('culottes')
    let posedBody=state[boots?'shod':'bare'].slice()
    const extra=on.has('coat')||on.has('jacket')?state.pressed:
      items.some(k=>['pants','overalls','culottes'].includes(k))?null:state.loose
    if(extra)for(let i=0;i<extra.length;i++)posedBody[i]+=extra[i]*.0001
    const batches=state.batches.filter(g=>g.states.includes('4')||on.has(g.piece))
    let tri=m.tri,edges=m.edges
    if(on.has('stockings')&&!boots&&state.feet){
      const start=posedBody.length,part=state.feet
      const vertices=new Float32Array(start+part.v.length)
      vertices.set(posedBody)
      const floor=table[m.info.key].fit.floor
      for(let j=0;j<part.v.length;j++)vertices[start+j]=part.v[j]*.0001-(j%3===2?floor*.001:0)
      posedBody=vertices
      tri=new Uint32Array(m.tri.length+part.tri.length)
      tri.set(m.tri);tri.set(part.tri.map(i=>i+start/3),m.tri.length)
      edges=new Uint8Array(tri.length/3)
      edges.set(m.edges);edges.fill(7,m.edges.length)
      const fabric=batches.find(g=>g.piece==='stockings')
      batches.push({...fabric,offset:m.tri.length,count:part.tri.length})
    }
    let model={...m,tri,edges,batches}
    if(on.has('skirt')||m.info.key==='detective'&&on.has('coat')){
      const made=recut.make(model,posedBody,on.has('skirt')?'skirt':'coat')
      model=made.model;posedBody=made.posedBody
    }
    const sewn=neck.attach(model,posedBody)
    ;({model,posedBody}=fasteners.attach(sewn.model,sewn.posedBody))
    return {model,options:{bodyOnly:true,bodyArt:true,posedBody,layer:4,outfit:true}}
  }
  return {orders,training,title,fit,adjust,outfit}
})()
if(typeof module!=='undefined')module.exports=Outfit
