/* A reversible rest-pose study, in millimetres. Keep the original vertex
   order and UVs, including UV copies and the internal mouth and eye loops. */
'use strict'
function detectiveFace(model,{form=1,gaze=1,frames=1}={},base=model.xyz){
  if(model.info.key!=='detective')throw Error('Detective only')
  const out=base.slice(0,model.info.count*3)
  const smooth=t=>t<=0?0:t>=1?1:t*t*(3-2*t)
  const gauss=t=>Math.exp(-t*t)
  const each=(g,fn)=>{
    const ids=new Set(model.tri.subarray(g.offset,g.offset+g.count))
    for(const j of ids){
      const i=3*j
      const x=base[i]*1000,d=-base[i+1]*1000,h=base[i+2]*1000
      const [u,v,w]=fn(x,d,h,Math.abs(x),Math.sign(x))
      out[i]=u/1000;out[i+1]=-v/1000;out[i+2]=w/1000
    }
  }
  function face(x,d,h,a,s){
    const front=smooth((d-4)/46)
    const chin=gauss((h-1546)/14)*smooth((d-23)/40)
    const jaw=gauss((h-1564)/19)*smooth((d+4)/35)
    const nose=gauss(a/16)*smooth((d-64)/23)*gauss((h-1599)/17)
    const mouth=gauss((h-1578)/9)*smooth((d-46)/22)
    // Narrow the jaw corner and soften the flat chin. Keep the lips closed.
    const u=x*(1-form*(.068*jaw+.085*chin-.035*mouth))
    const v=d+form*(1.4*chin+1.1*mouth-2.3*nose)
    const w=h+form*(1.9*nose+.9*mouth*smooth(a/15)-1.4*chin*gauss(a/14))
    const field=gaze*front*gauss((a-25)/22)*gauss((h-1638)/15)
    const brow=gaze*front*gauss((a-9)/17)*gauss((h-1649)/8)
    return [u+s*field*(.8+.048*(a-25)),v,
            w+field*(.17*(h-1638)+.019*(a-25))+3.1*brow]
  }
  for(const g of model.batches){
    if(['head','neck','lids'].includes(g.piece))each(g,face)
    if(g.piece==='eyes'||g.piece==='muscles')each(g,(x,d,h,a,s)=>{
      const cap=g.piece==='eyes'&&g.hex!=='f7e6cb'
      const expand=cap ? .078*gaze : 0
      return [x+s*(.8*gaze+(a-24.8)*expand),d,h+(h-1638.3)*expand]
    })
  }
  if(frames<1){
    const old=typeof module==='undefined'?earlierFrames:require('./models/earlier_frames.js')
    const xyz=new Int16Array(Uint8Array.from(atob(old.data),v=>v.charCodeAt(0)).buffer)
    for(let i=0;i<xyz.length;i++){
      const j=3*old.start+i
      out[j]=out[j]*frames+xyz[i]*(1-frames)/10000
    }
  }
  return out
}
if(typeof module!=='undefined')module.exports=detectiveFace
