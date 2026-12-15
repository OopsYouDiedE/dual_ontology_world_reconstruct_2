/* Neckline extraction uses the open edge of the fitted body panels.
   The inner and outer plies share one mid-surface in the real-time skin. */
'use strict'
const Neckline=(()=>{
  const cuts={
    detective:{shirt:[10,'point',29,57,'eeddb9'],coat:[16,'lapel',23,61,'252329']},
    hale:{jacket:[13,'work',15,73,'40506a']},
    quer:{shirt:[10,'band',26,0,'eeddb9'],jacket:[8,'lapel',16,44,'63552f']},
    lucian:{shirt:[10,'band',39,0,'eeddb9'],coat:[16,'lapel',19,60,'33222b']}
  }
  const old={detective:['201d21','24222b'],hale:['3d4b63','4e6080'],quer:[],lucian:['2e2028']}
  function path(m,v,g,count){
    const source=new Map(),sides=new Map()
    for(const i of m.info.uvCopies)source.set(i,source.get(i-1)??i-1)
    for(let i=g.offset;i<g.offset+g.count;i+=3)for(let j=0;j<3;j++){
      const a=m.tri[i+j],b=m.tri[i+(j+1)%3]
      const u=source.get(a)??a,w=source.get(b)??b,id=Math.min(u,w)*100000+Math.max(u,w)
      if(!sides.delete(id))sides.set(id,[u,w])
    }
    const links=new Map()
    for(const [a,b] of sides.values()){
      if(!links.has(a))links.set(a,[])
      if(!links.has(b))links.set(b,[])
      links.get(a).push(b);links.get(b).push(a)
    }
    const middle=[...links.keys()].filter(i=>Math.abs(v[3*i])<.005&&v[3*i+1]>0)
      .sort((a,b)=>v[b*3+2]-v[a*3+2])[0]
    if(!middle)throw Error('未找到后领中点')
    const [left,right]=links.get(middle).map(next=>{
      const row=[middle,next]
      while(row.length<=count)row.push(links.get(row.at(-1)).find(j=>j!==row.at(-2)))
      return row
    }).sort((a,b)=>v[b[1]*3]-v[a[1]*3])
    const row=left.reverse().concat(right.slice(1))
    if(new Set(row).size!==row.length||row.some(i=>!Number.isInteger(i)||v[3*i+2]<v[3*middle+2]-.09))
      throw Error('领口缝线不连续')
    return row
  }
  function attach(m,v){
    const key=m.info.key,records={}
    let batches=m.batches.filter(g=>!(g.kind==='trim'&&(
      (g.piece==='shirt'&&['a79b82','eeddb9'].includes(g.hex))||
      (['jacket','coat'].includes(g.piece)&&old[key].includes(g.hex)))))
    const extra=[],indices=[],marks=[]
    for(const [piece,[n,type,rise,fall,hex]] of Object.entries(cuts[key])){
      const g=batches.find(b=>b.piece===piece&&b.kind==='cloth')
      if(!g)continue
      const line=path(m,v,g,n)
      const a=line.map(i=>[v[3*i],v[3*i+1],v[3*i+2]])
      const lengths=a.slice(1).map(([x,y,z],i)=>1000*Math.hypot(x-a[i][0],y-a[i][1],z-a[i][2]))
      records[piece]={type,rise,fall,line,lengths}
      const start=indices.length
      let prev=line
      const front=type==='point'||type==='band'
      for(let r=1;r<=(fall?10:4);r++){
        const next=a.map(([x,y,z],j)=>{
          const side=1-j/n,end=Math.abs(side)**5
          const u=Math.min(1,r/4),w=Math.max(0,(r-4)/6)
          const d=Math.hypot(x,y)
          const reach=(front?4:3)*u+w*(fall*(front?.36:.48)+end*(front?10:19))+2*Math.sin(Math.PI*w)
          const push=end*w*(type==='point'?21:16)
          const X=x*(1+reach/(1000*d))+side*push*.001
          const Y=y*(1+reach/(1000*d))-end*(front?13:28)*w*.001
          const Z=z+(rise*u-(fall*(.61+.47*end)+end*(type==='point'?24:11))*w**1.3)*.001
          const idx=(v.length+extra.length)/3
          extra.push(X,Y,Z)
          return idx
        })
        for(let j=0;j<line.length-1;j++){
          indices.push(prev[j],prev[j+1],next[j+1],prev[j],next[j+1],next[j])
          const seam=r===1||r===5&&(type==='point'||type==='work')
          marks.push(3+(seam?8:0),6)
        }
        prev=next
      }
      batches.push({...g,kind:'trim',hex,color:parseInt(hex,16),offset:m.tri.length+start,
        count:indices.length-start,neckline:type})
    }
    if(!extra.length)return {model:m,posedBody:v}
    const append=(a,b)=>{const out=new (a.BYTES_PER_ELEMENT===1?Uint8Array:a.constructor)(a.length+b.length);out.set(a);out.set(b,a.length);return out}
    return {model:{...m,batches,tri:append(m.tri,indices),edges:append(m.edges,marks),necklines:records,
      uv:append(m.uv,new Uint16Array(2*extra.length/3))},posedBody:append(v,extra)}
  }
  return {attach}
})()
if(typeof module!=='undefined')module.exports=Neckline
