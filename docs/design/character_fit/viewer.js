/* File-local workbench. The reference is never drawn into a model canvas. */
'use strict'
const $=id=>document.getElementById(id)
const models={},loading={},inks={},heroes=CAST.slice(0,4).map(p=>p.key)
const inject=filename=>new Promise((resolve,reject)=>{
  const script=document.createElement('script')
  script.onload=resolve
  script.onerror=()=>reject(Error('缺少 '+filename))
  script.src=filename;document.body.append(script)
})
async function inflate(text) {
  const compressed=Uint8Array.fromBase64?Uint8Array.fromBase64(text):Uint8Array.from(atob(text),v=>v.charCodeAt(0))
  const stream=new Blob([compressed]).stream().pipeThrough(new DecompressionStream('gzip'))
  return new Uint8Array(await new Response(stream).arrayBuffer())
}
function readFit(key,text) {
  loading[key]=inflate(text).then(raw=>models[key]=Ink.unpack(raw))
}
function loadInks(sources){Object.assign(inks,sources)}
async function paint(name) {
  if(Ink.paintings[name])return
  const [width,height,channels,boxes]=inks[name]
  const data=new Uint8ClampedArray(width*height*4)
  for(const [x,y,w,h,block] of boxes){
    const raw=await inflate(block)
    let k=0
    for(let j=y;j<y+h;j++){
      let i=(j*width+x)*4
      for(let col=0;col<w;col++,i+=4){
        for(let ch=0;ch<channels;ch++)data[i+ch]=(raw[k++]+(col?data[i+ch-4]:0))&255
        if(channels===3)data[i+3]=255
      }
    }
  }
  Ink.paintings[name]={width,height,data}
}
const palette=inject('models/paint.js')
async function need(keys,hair) {
  await Promise.all(keys.map(async k=>{
    if(!loading[k]) await inject('models/'+k+'.js')
    await loading[k]
  }))
  await palette
  const names=keys.filter(k=>heroes.includes(k)).map(k=>k+'_skin')
  if(hair)names.push(...keys.filter(k=>heroes.includes(k)).map(k=>k+'_locks'))
  for(const k of keys)if(inks[k+'_folds'])names.push(k+'_folds')
  await Promise.all(names.map(paint))
}

function canvas(w,h) {
  const el=document.createElement('canvas')
  el.width=w;el.height=h
  return el
}
function draw(model,w,h,aa,options,transparent=false){
  const scene=Ink.render(model,{...options,width:w*aa,height:h*aa})
  const output=canvas(w,h)
  output.getContext('2d').putImageData(new ImageData(Ink.print(scene,aa,transparent),w,h),0,0)
  return output
}
function headView(model,yaw,hair,neck=true) {
  const pts=model.info.points
  const top=pts.Scalp||pts.Crown
  const height=top[2]-pts.Chin[2]
  const isolate=['head','lids','eyes']
  if(neck)isolate.push('neck')
  if(hair)isolate.push('hair','glasses','band','cap','hat')
  return {yaw,isolate,light:yaw-38,span:height*(hair?1.77:1.25),
          center:top[2]-height*(hair?.455:.54),shift:top[1]*Math.sin(yaw*Math.PI/180)}
}

// Image-space anchors on the first A-pose column and the two rows of
// assembly.png. Never draw a reference into the rotatable model canvas.
const portraitMarks={
  detective:[[255,83,130],[241.5,173,321],[247,630,785]],
  hale:[[238,75,124],[664,165,310],[668,624,776]],
  quer:[[232,81,124],[1109,175,311],[1112,636,774]],
  lucian:[[250,62,108],[1541,158,307],[1549,613,766]]
}
