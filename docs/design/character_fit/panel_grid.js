/* Insert complete quad loops across corresponding stitch edges. UV seams
   share the same geometry samples, but keep independent texture corners. */
'use strict'
const PanelGrid=(()=>{
  function refine(m,points,raised){
    const xyz=Array.from(points),up=Array.from(raised),uv=Array.from(m.uv)
    const copies=[...m.info.uvCopies],base=new Map()
    for(const i of copies)base.set(i,base.get(i-1)??i-1)
    const source=i=>base.get(i)??i
    const pool=new Map(),blocks=new Map()
    function edge(a,b){
      const reverse=source(a)>source(b)
      if(reverse)[a,b]=[b,a]
      const id=source(a)*points.length+source(b)
      if(!pool.has(id)){
        const len=Math.hypot(...[0,1,2].map(k=>points[3*a+k]-points[3*b+k]))
        pool.set(id,{len,versions:new Map()})
      }
      const e=pool.get(id),key=a*points.length+b
      if(!e.versions.has(key))e.versions.set(key,[a,b])
      return {e,row:e.versions.get(key),reverse}
    }
    function root(e){
      if(!e.parent)return e
      return e.parent=root(e.parent)
    }
    function link(a,b){
      a=root(a.e);b=root(b.e)
      if(a!==b)b.parent=a
    }
    for(const g of m.batches){
      if(!['shirt','coat'].includes(g.piece)||g.kind==='line'||['button','sleeveButton'].includes(g.part))continue
      const faces=[]
      for(let i=g.offset;i<g.offset+g.count;i+=6){
        const [a,b,c,d,h,f]=m.tri.subarray(i,i+6)
        const s=m.edges[i/3],t=m.edges[i/3+1]
        if(a!==d||c!==h||(s&7)!==3||(t&7)!==6)throw Error('缺失四边面边界')
        const q=[edge(a,b),edge(b,c),edge(f,c),edge(a,f)]
        link(q[0],q[2]);link(q[1],q[3])
        faces.push({q,seam:[s&8,s&16,t&16,t&32]})
      }
      blocks.set(g,faces)
    }
    for(const e of pool.values())(root(e).lengths??=[]).push(e.len)
    for(const e of pool.values())if(e.lengths){
      const l=e.lengths.sort((a,b)=>a-b)
      // The long side of the strip drives refinement. Ignore isolated
      // outliers at notches instead of multiplying a whole rim by them.
      e.n=Math.max(1,Math.min(6,Math.round(l[Math.floor(.80*l.length)]/.0135)))
    }
    function insert(a,b,t){
      const id=xyz.length/3
      for(const v of [xyz,up])for(let k=0;k<3;k++)v.push(v[3*a+k]*(1-t)+v[3*b+k]*t)
      for(let k=0;k<2;k++)uv.push(Math.round(uv[2*a+k]*(1-t)+uv[2*b+k]*t))
      return id
    }
    for(const e of pool.values()){
      const n=root(e).n
      for(let i=1;i<n;i++){
        let duplicate=false
        for(const row of e.versions.values()){
          const id=insert(row[0],row.at(-1),i/n)
          if(duplicate)copies.push(id)
          duplicate=true
          row.splice(-1,0,id)
        }
      }
    }
    const tri=[],edges=[],batches=[]
    for(const g of m.batches){
      const offset=tri.length
      if(!blocks.has(g)){
        for(let i=g.offset;i<g.offset+g.count;i+=3){
          tri.push(m.tri[i],m.tri[i+1],m.tri[i+2]);edges.push(m.edges[i/3])
        }
      }else for(const {q,seam} of blocks.get(g)){
        const [top,right,bottom,left]=q.map(({row,reverse})=>reverse?row.slice().reverse():row)
        const w=top.length-1,h=left.length-1
        let prev=top
        for(let j=1;j<=h;j++){
          const row=j===h?bottom:top.map((a,i)=>i===0?left[j]:i===w?right[j]:insert(a,bottom[i],j/h))
          for(let i=0;i<w;i++){
            tri.push(prev[i],prev[i+1],row[i+1],prev[i],row[i+1],row[i])
            edges.push(3|(j===1?seam[0]:0)|(i===w-1?seam[1]:0),
                       6|(j===h?seam[2]:0)|(i===0?seam[3]:0))
          }
          prev=row
        }
      }
      batches.push({...g,offset,count:tri.length-offset})
    }
    // Tangential relaxation redistributes existing short edges as well.
    // Freeze openings and interfaces with separately modelled trim.
    const neighbors=new Map(),pinned=new Set(),quads=[],shirt=new Set()
    for(const i of copies)base.set(i,base.get(i-1)??i-1)
    for(const g of batches){
      if(!['shirt','coat'].includes(g.piece))continue
      if(g.kind!=='cloth'){
        for(let i=g.offset;i<g.offset+g.count;i++)pinned.add(source(tri[i]))
        continue
      }
      for(let i=g.offset;i<g.offset+g.count;i+=6){
        const q=[tri[i],tri[i+1],tri[i+2],tri[i+5]].map(source)
        quads.push(q)
        for(let k=0;k<4;k++){
          const a=q[k],b=q[(k+1)%4]
          if(g.piece==='shirt')shirt.add(a)
          if(!neighbors.has(a))neighbors.set(a,new Map())
          const adj=neighbors.get(a)
          for(const other of [b,q[(k+3)%4]])adj.set(other,(adj.get(other)||0)+1)
        }
      }
    }
    const live=[...neighbors].filter(([i,links])=>!pinned.has(i)&&[...links.values()].every(n=>n===2))
    const normal=new Float64Array(xyz.length),delta=normal.slice()
    // Let the yoke and upper sleeve bridge local peaks from the body fit.
    // Keep the free wrist, neck, placket and the underarm unchanged.
    const bridge=new Float64Array(xyz.length/3)
    const smooth=t=>{t=Math.max(0,Math.min(1,t));return t*t*(3-2*t)}
    // The compressed shirt under wool already runs at minimum clearance.
    if(!batches.some(g=>g.piece==='coat'))for(const i of shirt){
      const a=Math.abs(xyz[i*3]),z=xyz[i*3+2]
      const shoulder=smooth((a-.055)/.045)*smooth((z-1.325)/.075)
      const elbow=smooth((a-.176)/.06)*smooth((z-1.02)/.1)*smooth((1.285-z)/.07)
      bridge[i]=.55*shoulder+.32*elbow
    }
    for(let pass=0;pass<12;pass++){
      normal.fill(0)
      for(const q of quads){
        const [a,b,c,d]=q.map(i=>3*i)
        for(let k=0;k<3;k++){
          const u=(k+1)%3,w=(k+2)%3
          const cross=(xyz[c+u]-xyz[a+u])*(xyz[d+w]-xyz[b+w])-(xyz[c+w]-xyz[a+w])*(xyz[d+u]-xyz[b+u])
          for(const i of q)normal[3*i+k]+=cross
        }
      }
      for(const [i,adj] of live){
        let dot=0,n2=1e-18
        for(let k=0;k<3;k++){
          const u=i*3+k
          let sum=0
          for(const j of adj.keys())sum+=xyz[3*j+k]
          delta[u]=sum/adj.size-xyz[u]
          dot+=delta[u]*normal[u];n2+=normal[u]**2
        }
        for(let k=0;k<3;k++){
          const u=i*3+k
          delta[u]=.55*(delta[u]-(1-bridge[i])*dot*normal[u]/n2)
        }
      }
      for(const [i] of live)for(let k=0;k<3;k++){
        const u=i*3+k
        xyz[u]+=delta[u];up[u]+=delta[u]
      }
    }
    for(const id of copies)if(neighbors.has(source(id)))for(let k=0;k<3;k++){
      xyz[3*id+k]=xyz[3*source(id)+k];up[3*id+k]=up[3*source(id)+k]
    }
    return {model:{...m,info:{...m.info,uvCopies:copies},batches,tri:new Uint32Array(tri),
      uv:new Uint16Array(uv),edges:new Uint8Array(edges),raised:new Float32Array(up)},posedBody:new Float32Array(xyz)}
  }
  return {refine}
})()
if(typeof module!=='undefined')module.exports=PanelGrid
