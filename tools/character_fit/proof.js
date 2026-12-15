/* Headless proofs from the model buffers. No screen capture or reference images. */
'use strict'
const fs=require('node:fs'), path=require('node:path'), zlib=require('node:zlib')
const studio=path.resolve(__dirname,'../../docs/design/character_fit')
const Ink=require(path.join(studio,'ink.js'))
const heroes=['detective','hale','quer','lucian']
const citizens=['porter','student','conductor','elder','official']
function model(key) {
  const file=fs.readFileSync(path.join(studio,'models',key+'.js'),'ascii')
  const stream=Buffer.from(file.split('"')[3],'base64')
  const item=Ink.unpack(zlib.gunzipSync(stream))
  if(item.info.key!==key) throw Error('Model mismatch: '+key)
  return item
}

function png(file,data,w,h,channels=4) {
  const number=n=>{const b=Buffer.alloc(4);b.writeUInt32BE(n);return b}
  function chunk(type,...values) {
    const block=Buffer.concat([Buffer.from(type),...values])
    return Buffer.concat([number(block.length-4),block,number(zlib.crc32(block))])
  }
  const src=Buffer.from(data.buffer,data.byteOffset,data.byteLength)
  const rowBytes=w*channels, rows=Buffer.alloc((rowBytes+1)*h)
  if(src.length!==w*h*channels) throw Error('Wrong pixel count')
  for(let y=0;y<h;y++) src.copy(rows,1+y*(rowBytes+1),y*rowBytes,(y+1)*rowBytes)
  fs.writeFileSync(file,Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),
    chunk('IHDR',number(w),number(h),Buffer.from([8,channels===4?6:0,0,0,0])),
    chunk('IDAT',zlib.deflateSync(rows)),chunk('IEND')]))
}

function sheet(file,rows,w,h,samples=2) {
  const width=rows[0].length*w,height=rows.length*h
  const result=new Uint8ClampedArray(width*height*4),store=new Map()
  for(const [row,items] of rows.entries()) for(const [column,opt] of items.entries()) {
    if(!store.has(opt.key)) store.set(opt.key,model(opt.key))
    const scene=Ink.render(store.get(opt.key),{width:w*samples,height:h*samples,...opt})
    const image=Ink.print(scene,samples)
    for(let j=0;j<h;j++) result.set(image.subarray(j*w*4,(j+1)*w*4),((row*h+j)*width+column*w)*4)
  }
  png(file,result,width,height)
  console.log(file,width+' × '+height)
}
if(require.main===module) {
  const [name='proof',cast='heroes',angle='0',height='840',frame='full',layer='1',samples='2']=process.argv.slice(2)
  const keys=cast==='heroes'?heroes:cast==='citizens'?citizens:cast.split(',')
  const close=frame==='head'
  const rows=angle.split(',').map(a=>keys.map(key=>{
    const options={key,yaw:+a,layer:+layer}
    if(close) Object.assign(options,{center:model(key).info.points.Crown[2]-.123,span:.345})
    else if(frame!=='full') Object.assign(options,{isolate:frame.split('+'),autoFit:true})
    return options
  }))
  sheet(path.resolve(__dirname,'../../artifacts/figure_fit',name+'.png'),rows,Math.round(+height*(close?.9:.54)),+height,+samples)
}
module.exports={sheet,png,model,studio,heroes,citizens}
