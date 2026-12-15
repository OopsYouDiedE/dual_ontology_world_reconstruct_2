/* Full SOMA-X Mid linear blend skinning in the viewer. Bone transforms
   and bind-space correctives are sampled offline. Skinning uses every
   original influence, before UV splits, at the requested slider time. */
'use strict'
const BodyMotion=(()=>{
  const weights=typeof module==='undefined'?skinWeights:require('./models/limb_weights.js')
  const rigs=typeof module==='undefined'?poseOffsets:require('./models/pose_offsets.js')
  const poses=Object.fromEntries(Object.keys(rigs.quer.clips).map(name=>[name,true]))
  const cache=new WeakMap()
  function unpack(Type,encoded){
    const bytes=Uint8Array.fromBase64?Uint8Array.fromBase64(encoded):
      Uint8Array.from(atob(encoded),c=>c.charCodeAt(0))
    return new Type(bytes.buffer,bytes.byteOffset,bytes.byteLength/Type.BYTES_PER_ELEMENT)
  }
  const starts=unpack(Uint32Array,weights.start)
  const joints=unpack(Uint8Array,weights.indices)
  const influence=unpack(Float32Array,weights.weights)
  const count=weights.count,bones=weights.names.length
  const stride=7*(bones+1) // The last transform is a separate head attachment.
  const fitted=new WeakMap()
  function calibrated(m,table){
    if(!fitted.has(m)){
      const rig=table[m.info.key]
      if(!rig)throw Error('Missing calibrated binding for '+m.info.key)
      fitted.set(m,{...m,anatomyRig:rig})
    }
    return fitted.get(m)
  }
  function bind(m){
    if(cache.has(m))return cache.get(m)
    const rig=m.anatomyRig||rigs[m.info.key],copies=new Set(m.info.uvCopies)
    const map=[],extra=new Set()
    for(let i=0,j=-1;j<count-1;i++){
      if(!copies.has(i))j++
      map.push(j)
    }
    while(copies.has(map.length))map.push(count-1)
    for(const g of m.batches)if(['hair','eyes','lids','muscles','glasses'].includes(g.piece))
      for(let i=g.offset;i<g.offset+g.count;i++)extra.add(m.tri[i])
    const state={map,extra,rig,source:rigs[m.info.key],pivots:unpack(Float32Array,rig.pivots),clips:{},rest:unpack(Float32Array,rig.bind),
      ids:unpack(Uint16Array,rig.active),initial:unpack(Float32Array,rig.neutral)}
    cache.set(m,state)
    return state
  }
  function sample(state,name,t,correct){
    const {rig,ids,initial,rest}=state
    if(!state.clips[name]){
      const src=rig.clips[name]
      state.clips[name]={motion:unpack(Float32Array,src.motion),offset:unpack(Int16Array,state.source.clips[name].offset)}
    }
    const {motion,offset}=state.clips[name]
    const frame=Math.min(1,Math.max(0,t))*rig.steps
    const n=Math.min(rig.steps-1,Math.floor(frame)),u=frame-n
    const a=n?motion.subarray((n-1)*stride,n*stride):initial
    const b=motion.subarray(n*stride,(n+1)*stride)
    const matrices=new Float64Array(12*(bones+1))
    for(let j=0;j<=bones;j++){
      const i=7*j,k=12*j
      // Interpolate rotations along the shortest arc, never blend the
      // columns of two matrices (which would scale the underlying bones).
      const sign=a[i]*b[i]+a[i+1]*b[i+1]+a[i+2]*b[i+2]+a[i+3]*b[i+3]<0?-1:1
      let x=a[i]*(1-u)+sign*u*b[i],y=a[i+1]*(1-u)+sign*u*b[i+1]
      let z=a[i+2]*(1-u)+sign*u*b[i+2],w=a[i+3]*(1-u)+sign*u*b[i+3]
      const f=2/(x*x+y*y+z*z+w*w)
      matrices.set([
        1-f*(y*y+z*z),f*(x*y-z*w),f*(x*z+y*w),a[i+4]*(1-u)+b[i+4]*u,
        f*(x*y+z*w),1-f*(x*x+z*z),f*(y*z-x*w),a[i+5]*(1-u)+b[i+5]*u,
        f*(x*z-y*w),f*(y*z+x*w),1-f*(x*x+y*y),a[i+6]*(1-u)+b[i+6]*u
      ],k)
    }
    if(!correct||!t)return [matrices,rest]
    const positions=rest.slice(),length=ids.length*3
    for(let i=0;i<ids.length;i++)for(let k=0;k<3;k++){
      const index=n*length+3*i+k
      positions[ids[i]*3+k]+=((n?offset[index-length]*(1-u):0)+offset[index]*u)/200000
    }
    return [matrices,positions]
  }
  function deform(m,name,t,correct=true){
    const state=bind(m),{map,extra}=state
    const [M,rest]=sample(state,name,t,correct)
    const posed=new Float32Array(count*3)
    const result=m.xyz.slice(0,m.info.count*3)
    for(let i=0;i<count;i++){
      const p=i*3,x=rest[p],y=rest[p+1],z=rest[p+2]
      let X=0,Y=0,Z=0
      for(let j=starts[i];j<starts[i+1];j++){
        const k=joints[j]*12,w=influence[j]
        X+=w*(M[k]*x+M[k+1]*y+M[k+2]*z+M[k+3])
        Y+=w*(M[k+4]*x+M[k+5]*y+M[k+6]*z+M[k+7])
        Z+=w*(M[k+8]*x+M[k+9]*y+M[k+10]*z+M[k+11])
      }
      // Native Y up and Z forward to workshop Z up and -Y forward.
      posed[p]=X;posed[p+1]=-Z;posed[p+2]=Y
    }
    for(let i=0;i<map.length;i++){
      const j=map[i]*3
      result[3*i]=posed[j];result[3*i+1]=posed[j+1];result[3*i+2]=posed[j+2]
    }
    const k=12*bones
    for(const i of extra){
      const p=3*i,x=m.xyz[p],y=m.xyz[p+2],z=-m.xyz[p+1]
      result[p]=M[k]*x+M[k+1]*y+M[k+2]*z+M[k+3]
      result[p+2]=M[k+4]*x+M[k+5]*y+M[k+6]*z+M[k+7]
      result[p+1]=-(M[k+8]*x+M[k+9]*y+M[k+10]*z+M[k+11])
    }
    return result
  }
  function skeleton(m,name,t){
    const state=bind(m),[M]=sample(state,name,t,false)
    const a=state.pivots,points=new Float32Array(a.length)
    for(let j=0;j<bones;j++){
      const i=j*3,k=j*12,x=a[i],y=a[i+1],z=a[i+2]
      points[i]=M[k]*x+M[k+1]*y+M[k+2]*z+M[k+3]
      points[i+1]=-(M[k+8]*x+M[k+9]*y+M[k+10]*z+M[k+11])
      points[i+2]=M[k+4]*x+M[k+5]*y+M[k+6]*z+M[k+7]
    }
    return {points,parents:weights.parents,names:weights.names}
  }
  return {poses,deform,bind,skeleton,calibrated}
})()
if(typeof module!=='undefined')module.exports=BodyMotion
