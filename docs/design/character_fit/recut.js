/* Two new cuts for the calibrated wardrobe. Preserve the registered UVs,
   original panel edges and all body vertices. Z up, -Y forward, metres. */
'use strict'
const Recut=(()=>{
  const cap=t=>Math.min(1,Math.max(0,t))
  function make(m,v,garment){
    const skirt=garment==='skirt'
    const vertices=Array.from(v),uv=Array.from(m.uv),tri=[],edges=[],batches=[]
    while(uv.length<vertices.length/3*2)uv.push(0)
    function point(x,y,z,tile,u,w){
      const idx=vertices.length/3
      vertices.push(x,y,z)
      uv.push(Math.round((tile%8+.01+.98*u)*65535/8),Math.round((Math.floor(tile/8)+.008+.984*w)*65535/5))
      return idx
    }
    function quad(a,b,c,d,top=false,left=false,right=false){
      tri.push(a,b,c,a,c,d)
      edges.push(3+(top?8:0)+(right?16:0),6+(left?32:0))
    }
    function section(g,draw){
      const offset=tri.length
      draw()
      if(tri.length>offset)batches.push({...g,offset,count:tri.length-offset})
    }
    const cloth=m.batches.find(g=>g.piece===(skirt?'culottes':'coat')&&g.kind==='cloth')
    const waist=cloth.offset>=0?Math.min(...m.tri.subarray(cloth.offset,cloth.offset+cloth.count))+471:0
    const center=waist+33
    if(!skirt&&(Math.abs(v[3*center])>.002||Math.abs(v[3*center+2]-1.096)>.005))
      throw Error('燕尾服腰缝与新衣片不匹配')
    for(const g of m.batches){
      if(skirt&&g.piece==='culottes')continue
      section(g,()=>{
        for(let i=g.offset;i<g.offset+g.count;i+=3){
          const a=m.tri[i],b=m.tri[i+1],c=m.tri[i+2]
          let bits=m.edges[i/3]
          if(!skirt&&g.piece==='coat'){
            const ids=[a,b,c]
            if(g.kind==='cloth'){
              if(ids.some(j=>j>waist+66&&j<=waist+1011))continue
              for(let t=0;t<3;t++){
                const on=j=>j>=center-16&&j<=center+17
                if(on(ids[t])&&on(ids[(t+1)%3]))bits|=8<<t
              }
            }else{
              const z=(v[a*3+2]+v[b*3+2]+v[c*3+2])/3
              if(z<1.11&&Math.abs(v[a*3])<.23)continue
              if(['282934','2a2c38','20212a','20222b'].includes(g.hex))continue
            }
          }
          tri.push(a,b,c);edges.push(bits)
        }
      })
    }
    if(skirt){
      // Six gores. Centre front is in the middle of a panel, not a slit.
      // Adjacent panels share the actual stitch vertices, including the wrap.
      const profile=[[1083,101,105],[1060,113,115],[1020,138,133],[975,160,144],
        [930,179,151],[860,194,153],[760,212,158],[650,235,168],[520,263,182],[378,300,199]]
      const n=96
      section({...cloth,piece:'skirt'},()=>{
        let prev
        for(let r=0;r<=(profile.length-1)*4;r++){
          const k=Math.min(profile.length-2,Math.floor(r/4)),t=r/4-k
          const [z,x,y]=profile[k].map((a,j)=>(a+(profile[k+1][j]-a)*t)*.001)
          const h=(1.083-z)/.705,ring=[]
          for(let i=0;i<n;i++){
            const a=2*Math.PI*(i-8)/n
            const fold=h*(.012*Math.cos(12*a+.19*h)+.005*Math.cos(18*a-.22))
            ring.push(point((x+fold)*Math.sin(a),-(y+fold)*Math.cos(a),
              z+.004*h*Math.sin(6*a),17,i/n,h))
          }
          if(prev)for(let i=0;i<n;i++){
            const j=(i+1)%n
            quad(prev[j],prev[i],ring[i],ring[j],false,j%16===0,i%16===0)
          }
          prev=ring
        }
      })
    }else{
      // Walk the two measured waist arcs from CB to the side seams. There
      // are two UV copies at each side. Keep the two tails free below CB.
      for(const sign of [1,-1])section(cloth,()=>{
        let prev=Array.from({length:17},(_,i)=>center-sign*i)
        if(sign<0)prev[16]++
        const anchors=prev.slice()
        // Continue each forepart below the waistband. The curved cutaway
        // shares its side seam with the top ten rows of the corresponding tail.
        const side=[prev[16]]
        for(let r=1;r<=32;r++){
          const h=r/32,ring=[]
          for(let i=0;i<=16;i++){
            const f=i/16,j=anchors[i]*3,x=v[j],y=v[j+1],z=v[j+2]
            const spread=1+.35*(1-Math.exp(-6*h))
            ring.push(point(x*spread+sign*.016*h,
              y*(1+.17*(1-Math.exp(-10*h)))+h*(.035+.106*f*f+.008*Math.cos(11*f)),
              z-h*(.592-.092*f**3),1,.03+.94*f,.39+.61*h))
          }
          for(let i=0;i<16;i++){
            const j=i+1
            if(sign>0)quad(prev[i],prev[j],ring[j],ring[i],r===1)
            else quad(prev[j],prev[i],ring[i],ring[j],r===1)
          }
          side.push(ring[16])
          prev=ring
        }
        prev=Array.from({length:17},(_,i)=>waist+(sign>0?16-i:50+i))
        const front=prev.slice()
        for(let r=1;r<=10;r++){
          const h=r/10,ring=[side[r]]
          for(let i=1;i<=16;i++){
            const j=front[i]*3,f=i/16
            const depth=.15625-.101*Math.sin(f*1.95)+.019*f
            const cut=.015*(1-h)+h*(.018+.008*f)
            const x=Math.abs(v[j])*(1+.36*h-.054*h*h)+cut*f**3
            const y=v[j+1]*(1+.12*h)+.043*h*(1-f)**3
            ring.push(point(sign*x,y,v[j+2]-h*depth,1,.03+.94*f,.39+.61*h*depth/.592))
          }
          for(let i=0;i<16;i++){
            const j=i+1
            if(sign>0)quad(prev[i],prev[j],ring[j],ring[i],false,i===0)
            else quad(prev[j],prev[i],ring[i],ring[j],false,false,i===0)
          }
          prev=ring
        }
      })
    }
    return {model:{...m,batches,tri:new Uint32Array(tri),edges:new Uint8Array(edges),uv:new Uint16Array(uv)},
      posedBody:new Float32Array(vertices)}
  }
  return {make}
})()
if(typeof module!=='undefined')module.exports=Recut
