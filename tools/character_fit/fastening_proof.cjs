// Orthographic views from the same buffers as dressing.html. Hide hardware
// for the last view so the cut opening can be inspected directly.
const {studio,model,png}=require('./proof.js')
const Ink=require(studio+'/ink.js'),Outfit=require(studio+'/outfit.js')
const actor=model('detective')
for(const key of ['shirt','coat']){
  const shirt=key==='shirt'
  const {model:m,options}=Outfit.outfit(actor,shirt?['shirt']:Outfit.orders.detective)
  const view=(width,height,opts={},include=()=>true)=>{
    const mesh={...m,batches:m.batches.filter(g=>g.piece===key&&include(g))}
    return Ink.print(Ink.render(mesh,{...options,width:2*width,height:2*height,light:-33,sun:38,
      texture:false,shadow:true,...opts}),2)
  }
  // The same geometry with just the free collar leaf rolled up.
  const neck=Buffer.alloc(1500*480*4)
  for(const [i,yaw] of [28,28,150].entries()){
    const img=view(500,480,{span:.292,center:1.535,yaw,tilt:10,clay:true,
      wire:true,stitches:true,opacity:.53,shadow:false,posedBody:i?m.raised:options.posedBody})
    for(let j=0;j<480;j++)neck.set(img.subarray(j*2000,(j+1)*2000),(j*1500+i*500)*4)
  }
  png(studio+'/evidence/neck-'+key+'.png',neck,1500,480)
  if(shirt){
    const result=Buffer.alloc(1500*520*4)
    for(const [i,yaw] of [0,120,180].entries()){
      const a=yaw*Math.PI/180
      const img=view(500,520,{span:.199,center:.987,shift:.317*Math.cos(a)-.013*Math.sin(a),
        yaw,light:yaw-18,sun:23,clay:i!==0,wire:i!==0,stitches:true,opacity:.65,shadow:false})
      for(let j=0;j<520;j++)result.set(img.subarray(j*2000,(j+1)*2000),(j*1500+i*500)*4)
    }
    png(studio+'/evidence/cuff-shirt.png',result,1500,520)
  }
  if(shirt){
    const strip=Buffer.alloc(1500*500*4)
    for(const [i,yaw] of [0,32,145].entries()){
      const a=yaw*Math.PI/180
      const img=view(500,500,{center:1.411,span:.258,shift:.147*Math.cos(a),yaw,light:yaw-28,
        wire:true,clay:true,stitches:true,opacity:.67,shadow:false})
      for(let j=0;j<500;j++)strip.set(img.subarray(j*2000,(j+1)*2000),(j*1500+i*500)*4)
    }
    png(studio+'/evidence/shoulder-shirt.png',strip,1500,500)
  }
  const width=1560,height=800
  const result=Buffer.alloc(width*height*4)
  function draw(x,y,w,h,...args){
    const img=view(w,h,...args)
    for(let j=0;j<h;j++)result.set(img.subarray(j*w*4,(j+1)*w*4),((j+y)*width+x)*4)
  }
  draw(0,0,780,800,{autoFit:true,yaw:-12})
  draw(780,0,530,800,{span:shirt?.88:1.27,center:shirt?1.24:1.03,yaw:18,clay:true,wire:true,stitches:true,opacity:.67})
  const buttons=m.batches.filter(g=>g.piece===key&&g.part==='button')
  const center=options.posedBody[3*m.tri[buttons.at(shirt?-4:-1).offset]+2]
  const detail=Buffer.alloc(1440*500*4)
  for(const [i,include] of [()=>true,g=>!['button','sleeveButton'].includes(g.part),g=>g.part==='placket'].entries()){
    const img=view(480,500,{span:i===2?.069:.19,center,clay:true,wire:true,stitches:true,opacity:.8},include)
    for(let j=0;j<500;j++)detail.set(img.subarray(j*1920,(j+1)*1920),(j*1440+i*480)*4)
  }
  png(studio+'/evidence/edge-'+key+'.png',detail,1440,500)
  draw(1310,0,250,260,{span:.082,center,clay:true,wire:true,opacity:.8})
  draw(1310,260,250,260,{span:.082,center,clay:true,wire:true,opacity:.8},g=>g.part==='placket')
  draw(1310,520,250,280,{span:.14,center:shirt?.95:.98,shift:shirt?.321:.337,clay:true,wire:true,opacity:.61})
  png(studio+'/evidence/fastening-'+key+'.png',result,width,height)
}

const opened=Outfit.outfit(actor,['shirt','pants'])
const m=opened.model,opt=opened.options,fasteners=require(studio+'/fastenings.js')
const open=fasteners.unbutton(m,opt.posedBody)
const W=1680,H=800,pixels=Buffer.alloc(W*H*4)
for(const [i,yaw] of [0,0,32].entries()){
  const mesh=i===2?{...m,batches:m.batches.filter(g=>g.piece==='shirt')}:m
  const image=Ink.print(Ink.render(mesh,{...opt,posedBody:i?open:opt.posedBody,
    width:1120,height:1600,yaw,span:i===2?.695:.902,center:i===2?1.296:1.333,
    wire:i===2,clay:i===2,stitches:i===2,opacity:.55,shadow:i!==2}),2)
  for(let j=0;j<H;j++)pixels.set(image.subarray(j*2240,(j+1)*2240),(j*W+i*560)*4)
}
png(studio+'/evidence/shirt-open.png',pixels,W,H)
