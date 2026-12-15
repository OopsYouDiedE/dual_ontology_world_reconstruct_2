/* Read the published drawings losslessly, including PNG sub and Paeth filters.
   Local file: pages cannot read back sibling pixels, so the viewer carries a
   data-URL copy. Node proofs use the original RGB(A) scanlines directly. */
'use strict'
const fs=require('node:fs'), path=require('node:path'), zlib=require('node:zlib')
const base=path.resolve(__dirname,'../../docs/design/character_fit')
const read=name=>fs.readFileSync(path.join(base,/_(locks|skin|folds)$/.test(name)?'models':'studies',name+'.png'))

function rgba(name) {
  const b=read(name), width=b.readUInt32BE(16), height=b.readUInt32BE(20)
  const channels=b[25]===6?4:3, stride=width*channels,blocks=[]
  if(b[24]!==8||![2,6].includes(b[25])||b[28]) throw Error('Unsupported ink source')
  for(let i=8;i<b.length;) {
    const n=b.readUInt32BE(i)
    if(b.toString('ascii',i+4,i+8)==='IDAT') blocks.push(b.subarray(i+8,i+8+n))
    i+=n+12
  }
  const packed=zlib.inflateSync(Buffer.concat(blocks))
  const bytes=Buffer.alloc((height+1)*stride)
  const data=new Uint8ClampedArray(width*height*4)
  let dest=0
  for(let y=0,offset=0;y<height;y++) {
    const filter=packed[offset++]
    if(filter>4) throw Error('Unsupported row')
    for(let i=0;i<stride;i++) {
      const index=(y+1)*stride+i
      const a=i>=channels?bytes[index-channels]:0
      const p=bytes[index-stride], c=i>=channels?bytes[index-stride-channels]:0
      const estimate=a+p-c, da=Math.abs(estimate-a),dp=Math.abs(estimate-p),dc=Math.abs(estimate-c)
      const paeth=da<=dp&&da<=dc?a:dp<=dc?p:c
      const add=filter===4?paeth:filter===3?(a+p)>>1:filter===2?p:filter===1?a:0
      data[dest++]=bytes[index]=(packed[offset++]+add)&255
      if(channels===3 && i%3===2) data[dest++]=255
    }
  }
  return {width,height,data}
}
// The offline viewer uses the same UVs as Blender. Keep just the rectangles
// used by a material in a lossless bundle, in the original coordinate space.
function write() {
  const {png}=require('./proof.js')
  const cloth=require(path.join(base,'cloth.js'))
  png(path.join(base,'models/pigment.png'),cloth.atlas(),2048,2560,1)
  const sources={}
  function store(name,boxes) {
    const {width,height,data}=rgba(name)
    if(!boxes)boxes=[[0,0,width,height]]
    const rgbaBytes=name==='fringe'?4:3
    const records=[]
    for(const [x,y,w,h] of boxes) {
      const packed=Buffer.alloc(w*h*rgbaBytes)
      let k=0
      for(let row=y;row<y+h;row++) {
        let i=(row*width+x)*4
        for(let col=0;col<w;col++,i+=4) for(let c=0;c<rgbaBytes;c++)
          packed[k++]=data[i+c]-(col?data[i+c-4]:0)
      }
      records.push([x,y,w,h,zlib.gzipSync(packed,{level:9}).toString('base64')])
    }
    sources[name]=[width,height,rgbaBytes,records]
  }
  for(const name of ['detective','hale','quer','lucian']) {
    store(name+'_skin')
    store(name+'_locks',[[0,0,1280,512]])
    if(fs.existsSync(path.join(base,'models',name+'_folds.png')))
      store(name+'_folds',[[0,0,1024,1280]])
  }

  fs.writeFileSync(path.join(base,'models','paint.js'),'loadInks('+JSON.stringify(sources)+')\n')
}
if(require.main===module) write()
module.exports={rgba,write}
