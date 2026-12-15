/* FK studies for the unclothed SOMA-X mesh only. Blender coordinates,
   metres, Z up. Bend about anatomical joints, before camera projection. */
'use strict'
const BodyMotion=(()=>{
  const {limbWeights:encoded,facePrecision:detail}=typeof module==='undefined'?{limbWeights,facePrecision}:require('./models/limb_weights.js')
  const mask=Int8Array.from(atob(encoded),s=>s.charCodeAt(0))
  const offsets=typeof module==='undefined'?poseOffsets:require('./models/pose_offsets.js')
  const binds=new WeakMap()
  const radians=Math.PI/180
  const ramp=x=>x<=0?0:x>=1?1:x*x*(3-2*x)
  const mix=(a,b,t)=>[a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t]
  function rotate(p,o,axis,deg){
    if(!deg)return p
    const a=(axis+1)%3,b=(axis+2)%3
    const c=Math.cos(deg*radians),s=Math.sin(deg*radians)
    const x=p[a]-o[a],y=p[b]-o[b],q=p.slice()
    q[a]=o[a]+x*c-y*s
    q[b]=o[b]+x*s+y*c
    return q
  }
  function bind(m){
    if(binds.has(m))return binds.get(m)
    // Blender's Pigment UV islands repeat consecutive native vertices.
    const duplicates=new Set(m.info.uvCopies),map=[]
    for(let i=0,j=-1;j<mask.length-1;i++){
      if(!duplicates.has(i))j++
      map.push(j)
    }
    while(duplicates.has(map.length))map.push(mask.length-1)
    const extra=new Set()
    for(const g of m.batches)if(['hair','eyes','lids','glasses'].includes(g.piece))
      for(let i=g.offset;i<g.offset+g.count;i++)extra.add(m.tri[i])
    const offset=new Float32Array(mask.length*3)
    const raw=Uint8Array.from(atob(detail[m.info.key]),s=>s.charCodeAt(0))
    const data=new DataView(raw.buffer)
    for(let i=0;i<raw.length;i+=5){
      const idx=data.getUint16(i,true)
      for(let k=0;k<3;k++)offset[3*idx+k]=data.getInt8(i+2+k)*1e-6
    }
    const result={map,extra,offset}
    binds.set(m,result)
    return result
  }
  // Each side has upper arm swing, elbow flexion, arm spread, forearm
  // spread, thigh swing, knee flexion, thigh spread and foot inclination.
  const poses={
    walk:{girdle:[1,-4,2,6],lean:5,turn:-10,look:14,
      L:[19,17,2,-10,-25,17,-2,-5], R:[-14,29,0,-15,19,15,-2,26]},
    brace:{girdle:[4,9,4,9],lean:24,turn:0,look:-8,
      L:[-31,52,-3,-25,-51,78,9,0], R:[-31,52,-3,-25,-51,78,9,0]},
    wave:{girdle:[9,7,0,-1],lean:2,turn:8,look:-18,
      L:[-37,101,13,-10,-10,16,5,0], R:[9,21,-2,-7,2,3,0,0]}
  }
  function correction(m,name){
    const state=bind(m)
    if(!state[name]){
      const raw=Uint8Array.from(atob(offsets[m.info.key][name]),s=>s.charCodeAt(0))
      const data=new DataView(raw.buffer)
      const clips=Array.from({length:5},()=>new Float32Array(mask.length*3))
      for(let i=0;i<raw.length;i+=14){
        const j=data.getUint16(i,true)*3
        for(let f=0;f<4;f++)for(let c=0;c<3;c++)
          clips[f+1][j+c]=data.getInt8(i+2+3*f+c)*.00025
      }
      state[name]=clips
    }
    return state[name]
  }
  function deform(m,name,t,correct=true){
    const cfg=poses[name]
    if(!cfg||!t)return null
    const {xyz,info}=m,{map,extra,offset}=bind(m),P=info.points
    const v=xyz.slice(0,info.count*3)
    const pelvis=P.Pelvis,neck=P.Sternum
    // Distribute the lean down the spine. Compose rotations about
    // successive vertebral levels instead of bending around a lone hip.
    const trunk=[.53,.27,.025].map((u,i)=>({
      joint:mix(pelvis,neck,u),amount:[.32,.36,.32][i]
    }))
    function torso(p,w){
      let q=p
      for(const {joint,amount} of trunk){
        const f=w*t*amount*ramp(.5+(p[2]-joint[2])/.18)
        q=rotate(rotate(q,joint,0,f*cfg.lean),joint,2,f*cfg.turn)
      }
      return q
    }
    const head=p=>torso(rotate(rotate(p,neck,0,-.86*t*cfg.lean),neck,2,cfg.look*t),1)
    const bones=[-1,1].map(s=>{
      const side=s>0?'L':'R',point=k=>P[k+'.'+side]
      const [arm,bend,out,fore,thigh,knee,lateral,foot]=cfg[side].map(a=>a*t)
      const hip=point('Hip'),kneecap=point('Knee'),ankle=point('Ankle').slice()
      ankle[2]*=.65
      const shoulder=point('Shoulder'),elbow=point('Elbow')
      const [lift,reach]=cfg.girdle.slice(s>0?0:2)
      const collar=mix(neck,shoulder,.25)
      const distal=rotate(rotate(shoulder,collar,1,-s*lift*t),collar,2,-s*reach*t)
      const offset=distal.map((x,j)=>x-shoulder[j])
      function clavicle(p,w){
        return [p[0]+w*offset[0],p[1]+w*offset[1],p[2]+w*offset[2]]
      }
      const upper=(p,a)=>rotate(rotate(p,shoulder,0,arm*a),shoulder,1,-s*out*a)
      const leg=(p,a)=>rotate(rotate(p,hip,0,thigh*a),hip,1,-s*lateral*a)
      function lower(p){
        const k=ramp(.5+(kneecap[2]-p[2])/.215)
        return leg(rotate(p,kneecap,0,k*knee),1)
      }
      const pivot=lower(ankle)
      return {
        clavicle,
        reach(p,w,follow){
          const e=ramp(.5+(elbow[2]-p[2])/.165)
          let q=rotate(p,elbow,1,-s*fore*e)
          q=rotate(q,elbow,0,-bend*e)
          return torso(clavicle(upper(q,w),follow),1)
        },
        step(p,w){
          const k=ramp(.5+(kneecap[2]-p[2])/.215)
          const q=leg(rotate(p,kneecap,0,k*knee),w)
          const f=ramp((ankle[2]+.097-p[2])/.099)
          return rotate(rotate(q,pivot,1,s*lateral*f),pivot,0,(foot-thigh-knee)*f)
        }
      }
    })
    function move(i,q){v.set(q,i*3)}
    function at(i){return [xyz[i*3],xyz[i*3+1],xyz[i*3+2]]}
    const soles=[Infinity,Infinity]
    let datum=Infinity
    for(let i=0;i<map.length;i++){
      const p=at(i)
      for(let k=0;k<3;k++)p[k]+=offset[3*map[i]+k]
      const z=p[2],bone=bones[+(p[0]>0)]
      const w=mask[map[i]]/127
      const torsoWeight=ramp((z-pelvis[2]+.056)/.29)
      const shoulderSpan=P['Shoulder.L'][0]
      const follow=Math.max(w,ramp((Math.abs(p[0])/shoulderSpan-.17)/.87)*
        ramp((z-neck[2]+.235)/.216)*ramp((P.Chin[2]-z)/.082))
      let q=torso(bone.clavicle(p,follow),torsoWeight)
      if(w>0){
        const f=Math.min(1,w*1.04)
        q=mix(q,bone.reach(p,f,follow),ramp(f*3))
      }else if(w<0||z<pelvis[2]-.055){
        const f=Math.max(-w,ramp((pelvis[2]+.02-z)/.133))*ramp(Math.abs(p[0])/.05)
        q=mix(q,bone.step(p,f),ramp(f*3))
      }
      if(z>neck[2]){
        const neckBlend=ramp((z-neck[2])/(P.Chin[2]-neck[2]))
        q=mix(q,head(p),neckBlend*ramp((.179-Math.abs(p[0]))/.107))
      }
      move(i,q)
      if(z<.18){
        const side=+(p[0]>0)
        datum=Math.min(datum,z)
        soles[side]=Math.min(soles[side],q[2])
      }
    }
    for(const i of extra)move(i,head(at(i)))
    // Distribute the small difference in sole heights over the two legs.
    const floor=(soles[0]+soles[1])*.5
    for(let i=0;i<v.length;i+=3){
      const weight=ramp((pelvis[2]-xyz[i+2])/.67)
      v[i+2]-=floor-datum+weight*(soles[+(xyz[i]>0)]-floor)
    }
    if(correct){
      const clips=correction(m,name),a=Math.min(3,Math.floor(4*t)),u=4*t-a
      for(let i=0;i<map.length;i++)for(let k=0;k<3;k++){
        const j=3*map[i]+k
        v[3*i+k]+=clips[a][j]*(1-u)+clips[a+1][j]*u
      }
    }
    return v
  }
  return {poses,deform,bind}
})()
if(typeof module!=='undefined')module.exports=BodyMotion
