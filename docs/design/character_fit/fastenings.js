/* Tailoring on the free edges of the registered detective pattern.
   Distances in metres. A quad retains its four perimeter edges in the
   viewer; the two triangles are only its transport representation. */
'use strict'
const Fastenings=(()=>{
  const grid=typeof module!=='undefined'?require('./panel_grid.js'):PanelGrid
  const lerp=(a,b,t)=>a.map((v,i)=>v+(b[i]-v)*t)
  const add=(a,b,s=1)=>a.map((v,i)=>v+s*b[i])
  const diff=(a,b)=>add(a,b,-1)
  const unit=a=>a.map(x=>x/Math.hypot(...a))
  const cross=([x,y,z],[u,v,w])=>[y*w-z*v,z*u-x*w,x*v-y*u]
  function attach(m,source){
    if(m.info.key!=='detective'||!m.batches.some(g=>g.piece==='shirt'))
      return {model:m,posedBody:source}
    const v=Array.from(source),uv=Array.from(m.uv),tri=[],edges=[],batches=[]
    while(uv.length<v.length/3*2)uv.push(0)
    const point=i=>v.slice(3*i,3*i+3)
    function vertex(p,u=0,w=0){
      uv.push(Math.round(u*65535),Math.round(w*65535))
      v.push(...p)
      return v.length/3-1
    }
    function patch(g,part,hex,build){
      const offset=tri.length
      build()
      batches.push({...g,kind:'trim',part,hex,color:parseInt(hex,16),offset,count:tri.length-offset})
    }
    function quad(a,b,c,d,seam=false){
      tri.push(a,b,c,a,c,d)
      edges.push(seam?11:3,6)
    }
    const slots=[]
    function button(g,part,p,U,V,r){
      // Four quads sharing one high point, with eight points on the rim.
      const N=unit(cross(U,V))
      const center=add(p,N,r*.23)
      patch(g,part,'shirt'===g.piece?'b99763':'352821',()=>{
        const mid=vertex(center,.5,.5)
        const ring=Array.from({length:8},(_,j)=>{
          const u=Math.cos(j*Math.PI/4),w=Math.sin(j*Math.PI/4)
          return vertex(add(add(p,U,r*u),V,r*w),.5+.5*u,.5+.5*w)
        })
        for(let i=0;i<8;i+=2)quad(mid,ring[i],ring[i+1],ring[(i+2)%8])
      })
    }
    function finish(){
      const raised=v.slice()
      for(const g of batches.filter(g=>g.neckline)){
        // The first four courses are the stand. Rotate each meridian
        // around its own roll point, retaining the exact arc lengths.
        const n=m.necklines[g.piece].line.length-1
        for(let i=0;i<=n;i++){
          const id=r=>tri[g.offset+6*((r-1)*n+Math.min(i,n-1))+(i===n?2:5)]
          const origin=point(id(4)),d=diff(point(id(10)),origin)
          const radial=unit([d[0],d[1],0])
          const angle=Math.atan2(Math.hypot(d[0],d[1]),d[2])-.32
          for(let r=5;r<=10;r++){
            const j=id(r),q=diff(point(j),origin),h=dot(q,radial)
            const u=h*Math.cos(angle)-q[2]*Math.sin(angle)
            const z=q[2]*Math.cos(angle)+h*Math.sin(angle)
            const p=add(point(j),radial,u-h)
            raised[3*j]=p[0];raised[3*j+1]=p[1];raised[3*j+2]=origin[2]+z
          }
        }
      }
      const result=grid.refine({...m,batches,tri:new Uint32Array(tri),edges:new Uint8Array(edges),
                          uv:new Uint16Array(uv)},v,raised)
      // Cut only after the regular grid is final. Hardware cannot affect
      // the subdivision of any strip or move its edge or stitch points.
      const mesh=result.model
      const replace=(a,b)=>{a.length=0;for(const value of b)a.push(value)}
      replace(tri,mesh.tri);replace(v,result.posedBody);replace(uv,mesh.uv)
      replace(edges,mesh.edges);replace(batches,mesh.batches)
      for(const g of batches.filter(g=>g.part==='placket')){
        const shirt=g.piece==='shirt'
        const rows=new Map()
        for(let i=g.offset;i<g.offset+g.count;i++){
          const j=tri[i],z=v[j*3+2]
          if(!rows.has(z))rows.set(z,new Set())
          rows.get(z).add(j)
        }
        const heights=[...rows.keys()].sort((a,b)=>b-a)
        const targets=shirt?(heights.at(-1)<1?[1.44,1.373,1.306,1.239,1.172,1.105,1.038]:
          [1.45,1.39,1.33,1.27,1.21,1.15,1.105]):[1.233,1.151]
        const used=new Set()
        for(const z of targets){
          const h=heights.slice(1,-1).reduce((a,b)=>Math.abs(a-z)<Math.abs(b-z)?a:b)
          const row=[...rows.get(h)].sort((a,b)=>v[3*a]-v[3*b])
          if(used.has(h)||row.length!==(shirt?5:7))throw Error('门襟横列不匹配')
          used.add(h)
          const k=heights.indexOf(h)
          const center=j=>point([...rows.get(heights[j])].sort((a,b)=>v[3*a]-v[3*b])[shirt?2:3])
          slots.push({g,row:row.slice(1,-1),up:unit(diff(center(k-1),center(k+1))),radius:shirt?.0048:.009})
        }
      }
      for(const {g,row,up,radius} of slots)slit(g,row,up,radius)
      const pose=new Float32Array(v.length)
      pose.set(v)
      for(let i=0;i<mesh.raised.length;i++)if(result.posedBody[i]!==mesh.raised[i])pose[i]=mesh.raised[i]
      return {model:{...mesh,raised:pose,batches,tri:new Uint32Array(tri),edges:new Uint8Array(edges),
                     uv:new Uint16Array(uv)},posedBody:new Float32Array(v)}
    }
    // Two lips along an existing course. Only duplicate the interior
    // vertices of that short segment, keeping the tips and all faces.
    function slit(g,row,V,r){
      const center=point(row[(row.length-1)/2])
      let U=unit(diff(point(row.at(-1)),point(row[0])))
      if(cross(U,V)[1]*(g.part==='cuff'?-1:1)>0)U=U.map(x=>-x)
      const N=unit(cross(U,V))
      const split=new Map()
      for(let i=1;i<row.length-1;i++){
        const j=row[i],p=point(j),t=.00072*Math.sin(Math.PI*i/(row.length-1))
        split.set(j,vertex(add(p,V,-t),uv[2*j]/65535,uv[2*j+1]/65535))
        for(let a=0;a<3;a++)v[j*3+a]+=V[a]*t
      }
      const target=batches.find(q=>q.part===g.part&&q.piece===g.piece&&
        tri.slice(q.offset,q.offset+q.count).includes(row[1]))
      for(let i=target.offset;i<target.offset+target.count;i+=6){
        const face=tri.slice(i,i+6)
        if(!face.some(a=>split.has(a)))continue
        const mean=[0,1,2,5].reduce((p,k)=>add(p,point(face[k]),.25),[0,0,0])
        if(dot(diff(mean,center),V)<0)
          for(let j=i;j<i+6;j++)tri[j]=split.get(tri[j])??tri[j]
      }
      button(g,'button',add(center,N,.0018),U,V,r)
    }
    function lapel(g,border,side,to){
      // Trace the free front edge from the collar notch to the button
      // stand. The roll line is the join; the notched outer edge is free.
      const path=[m.necklines.coat.line.at(side?-1:0)],sign=side?-1:1
      const next=new Map([...border.values()].map(([a,b])=>side?[b,a]:[a,b]))
      while(path.at(-1)!==to&&path.length<24)path.push(next.get(path.at(-1)))
      const shape=[[49,52,1505],[50,57,1503],[54,70,1495],[58,84,1486],
        [62,94,1471],[70,104,1455],[80,113,1435],[91,119,1415],
        [83,129,1407],[116,112,1389],[92,128,1366],[73,145,1347],
        [57,155,1330],[44,160,1316],[32,161,1303],[17,157,1283]]
      if(path.length!==shape.length||path.at(-1)!==to)throw Error('驳头折线与衣身不匹配')
      patch(g,'facing','4b4e64',()=>{
        let prev
        for(const [i,id] of path.entries()){
          const [x,y,z]=shape[i],row=[id],a=point(id)
          for(let k=1;k<=7;k++){
            const f=k/7,p=lerp(a,[sign*x*.001,-y*.001,z*.001],f)
            p[1]-=Math.sin(f*Math.PI)*.016*Math.sin(i*Math.PI/15)
            row.push(vertex(p,f,i/15))
          }
          if(prev)for(let k=0;k<7;k++){
            // Reverse winding along the adjoining front panel.
            if(side)quad(prev[k],row[k],row[k+1],prev[k+1],k===0)
            else quad(row[k],prev[k],prev[k+1],row[k+1],k===0)
          }
          prev=row
        }
      })
    }
    const cuffs=[]
    const shirt=m.batches.find(g=>g.piece==='shirt'&&g.kind==='cloth')
    // Use the sleeve's last six rings, which already clear the wrist.
    // The old floating 32-column oversleeve did not match the 28-edge arm.
    const end=[0,0]
    for(let i=shirt.offset;i<shirt.offset+shirt.count;i++){
      const j=m.tri[i],x=v[3*j]
      if(Math.abs(x)>.24)end[+(x>0)]=Math.max(end[+(x>0)],j)
    }
    for(const last of end){
      if(!last||v[3*last+2]>.97)throw Error('衬衫袖口边界已变化')
    }
    // Fit the wrist plane to the forearm centreline of the registered
    // skin. Slide along it so the wrist clearance is preserved. Blend the
    // rotation out above the vent. Both layers use the same normal.
    const dot=(a,b)=>a.reduce((s,x,i)=>s+x*b[i],0)
    const wrist=sign=>unit([.32*sign,-.14,-1])
    const sleeves=[]
    const smooth=t=>{t=Math.max(0,Math.min(1,t));return t*t*(3-2*t)}
    // One continuous, gently sloping yoke across the deltoid. Preserve
    // the neck socket, carry ease across the armscye, fade before the pit.
    const layered=m.batches.some(g=>g.piece==='coat')
    const shirtIds=new Set(m.tri.subarray(shirt.offset,shirt.offset+shirt.count))
    for(const i of shirtIds){
      const [x,y,z]=point(i),a=Math.abs(x)
      const cap=smooth((a-.055)/.102)*smooth((.251-a)/.076)*smooth((z-1.333)/.112)
      if(!cap)continue
      const ease=layered?.002:.010
      v[3*i+2]+=ease*cap*(.6+.4*smooth((.085-Math.abs(y))/.065))
      v[3*i+1]+=cap*(layered?.001:.005)*Math.tanh(y/.048)
    }
    for(const piece of ['shirt','coat']){
      const cloth=m.batches.find(g=>g.piece===piece&&g.kind==='cloth')
      if(!cloth)continue
      const last=[0,0]
      for(const i of m.tri.subarray(cloth.offset,cloth.offset+cloth.count)){
        const x=v[3*i]
        if(Math.abs(x)>.245)last[+(x>0)]=Math.max(last[+(x>0)],i)
      }
      for(const [side,id] of last.entries()){
        const axis=wrist(side?1:-1)
        if(piece==='shirt'&&id!==end[side])throw Error('袖口定位失败')
        for(let j=0;j<=17;j++){
          const first=id-27-28*j
          const ring=Array.from({length:28},(_,k)=>point(first+k))
          const center=ring.reduce((p,q)=>add(p,q,1/28),[0,0,0])
          if(Math.abs(center[2]-(j===0?.93:1.04))>(j===0?.02:.13))throw Error('前臂环错位')
          const t=Math.max(0,(j-6)/12),weight=1-t*t*(3-2*t)
          const row=ring.map((p,k)=>{
            // Leave 10 mm of visible linen below the wool.
            const lift=piece==='coat'?.005:0
            const q=add(p,axis,-weight*(dot(diff(p,center),axis)+lift))
            for(let a=0;a<3;a++)v[3*(first+k)+a]=q[a]
            return q
          })
        }
        // Even arm courses by arc length along each generator. Anchor
        // wrist, cuff seam and elbow. No smoothing across the armhole.
        for(let k=0;k<28;k++)for(const [a,b] of [[0,6],[6,19]]){
          const ids=Array.from({length:b-a+1},(_,j)=>id-27+k-28*(a+j))
          const path=ids.map(point),distance=[0]
          for(let j=1;j<path.length;j++)distance.push(distance[j-1]+Math.hypot(...diff(path[j],path[j-1])))
          let hi=1
          for(let j=1;j<b-a;j++){
            const at=distance.at(-1)*j/(b-a)
            while(distance[hi]<at)hi++
            const t=(at-distance[hi-1])/(distance[hi]-distance[hi-1])
            const q=lerp(path[hi-1],path[hi],t)
            for(let c=0;c<3;c++)v[3*ids[j]+c]=q[c]
          }
        }
        if(piece==='shirt'){
          // Barrel cuff: taper towards the hand. Use two orthogonal axes
          // perpendicular to the forearm, not the projected sleeve folds.
          const sign=side?1:-1,U=unit([sign,0,.32]),V=cross(axis,U).map(q=>q*sign)
          const origin=[.321*sign,-.016,.965]
          for(let j=0;j<=10;j++){
            const t=(6-j)/6,weight=smooth((11-j)/5)
            const center=add(origin,axis,.037*t)
            for(let k=0;k<28;k++){
              const idx=id-27-28*j+k,theta=k*Math.PI/14
              const q=add(add(center,U,(.0315-.002*t)*Math.cos(theta)),V,(.0415-.003*t)*Math.sin(theta))
              const p=lerp(point(idx),q,weight)
              for(let a=0;a<3;a++)v[3*idx+a]=p[a]
            }
          }
        }
        if(piece==='coat')for(const j of [2,5,7]){
          const row=Array.from({length:28},(_,k)=>point(id-27-28*j+k))
          const center=row.reduce((p,q)=>add(p,q,1/28),[0,0,0])
          sleeves.push({axis,row,center,side})
        }
      }
    }
    for(const g of m.batches){
      // Retire both layers of the old solid studs, including the rear one.
      if(g.piece==='coat'&&['17171e','272834','1d1816','322a26'].includes(g.hex))continue
      if(g.piece==='coat'&&['4b4e64','26242c','252631'].includes(g.hex))continue
      if(g.piece==='shirt'&&g.hex==='dfc99f'){cuffs.push(g);continue}
      if(g===shirt){
        const offset=tri.length
        for(let i=g.offset;i<g.offset+g.count;i+=6){
          const cell=m.tri.subarray(i,i+6)
          if(end.some(last=>cell.some(j=>j>last-6*28&&j<=last)))continue
          tri.push(...cell);edges.push(m.edges[i/3],m.edges[i/3+1])
        }
        if(g.count-(tri.length-offset)!==2*28*6*6)throw Error('衬衫袖口列数不符')
        batches.push({...g,offset,count:tri.length-offset})
        continue
      }
      const offset=tri.length
      for(let i=g.offset;i<g.offset+g.count;i+=3){
        tri.push(m.tri[i],m.tri[i+1],m.tri[i+2]);edges.push(m.edges[i/3])
      }
      batches.push({...g,offset})
    }
    for(const piece of ['shirt','coat']){
      const g=m.batches.find(g=>g.piece===piece&&g.kind==='cloth')
      if(!g)continue
      const shirt=piece==='shirt'
      // Find the two unsewn front edges from their half-edge winding,
      // before the collar, lapel and tail trims are added.
      const border=new Map()
      for(let i=g.offset;i<g.offset+g.count;i+=3)for(let j=0;j<3;j++){
        const a=m.tri[i+j],b=m.tri[i+(j+1)%3],k=Math.min(a,b)*v.length+Math.max(a,b)
        if(!border.delete(k))border.set(k,[a,b])
      }
      const rows=[[],[]]
      for(const [i,j] of border.values()){
        const [x,y,z]=point(i),[u,w,h]=point(j)
        if(Math.max(Math.abs(x),Math.abs(u))>.014||Math.max(y,w)>-.048||
           Math.max(z,h)>(shirt?1.54:1.283)||Math.min(z,h)<(shirt?.85:1.095))continue
        if(Math.abs(z-h)<.00005)continue
        rows[z>h?0:1].push(z>h?[i,j]:[j,i])
      }
      const lines=rows.map(list=>{
        list.sort((a,b)=>v[b[0]*3+2]-v[a[0]*3+2])
        if(!list.length||list.some(([a],i)=>i&&list[i-1][1]!==a))
          throw Error('门襟边不连续 '+piece)
        return [list[0][0],...list.map(q=>q[1])].slice(shirt?-21:0)
      })
      if(lines[0].length!==lines[1].length)throw Error('门襟边段数量不匹配')
      const length=lines[0].length
      // Grow the button stand and the fly out of their respective foreparts.
      // The wearer's left front overlaps the right. Keep the strip straight.
      const target=shirt?.012:.015
      const depth=lines[0].map((id,k)=>Math.min(v[id*3+1],v[lines[1][k]*3+1])-.001)
      for(const [side,ids] of lines.entries()){
        const sign=side?-1:1
        patch(g,side?'underlap':'placket',shirt?(side?'d0b894':'e6ceaa'):(side?'303142':'3c3d51'),()=>{
          let previous
          for(const [k,id] of ids.entries()){
            const z=v[id*3+2],t=k/(length-1)
            const spread=shirt?Math.min(1,.43+.19*k):1
            const x=target*sign*spread, y=depth[k]+(side?.0026:0)
            v[id*3]=x
            v[id*3+1]=y
            const end=-x
            const n=shirt?4:6
            const row=Array.from({length:n+1},(_,j)=>j?vertex([x+(end-x)*j/n,y-.0006*j/n,z],j/n,t):id)
            if(previous)for(let j=0;j<n;j++){
              if(side)quad(previous[j],row[j],row[j+1],previous[j+1],j===0)
              else quad(row[j],previous[j],previous[j+1],row[j+1],j===0)
            }
            previous=row
          }
        })
        if(!shirt)lapel(g,border,side,ids[0])
      }
    }
    for(const [side,g] of cuffs.entries()){
      const base=end[side]-27-6*28,step=side?-1:1
      patch(g,'cuff',g.hex,()=>{
        let prev
        for(let j=0;j<=6;j++){
          const row=Array.from({length:28},(_,k)=>base+28*j+(52+step*(k-2))%28)
          // The vent starts exactly at the head seam. Its two sides
          // separate below that point and overlap without a welded edge.
          const rim=j?vertex(point(row[0]),.85,j/6):row[0]
          row.push(rim)
          const flap=[]
          for(let k=0;k<=4;k+=.5){
            const p=lerp(point(row[Math.floor(k)]),point(row[Math.ceil(k)]),k%1)
            const lift=.0022*Math.min(1,j/2)
            p[0]+=(side?1:-1)*lift*.60
            p[1]+=lift*.80
            p[2]+=lift*.08
            flap.push(k===0?row[28]:vertex(p,k/4,j/6))
            if(!k&&j)for(let a=0;a<3;a++)v[rim*3+a]=p[a]
          }
          if(prev){
            for(let i=0;i<28;i++)quad(prev.row[i+1],prev.row[i],row[i],row[i+1],j===1)
            for(let i=0;i<8;i++)quad(prev.flap[i],flap[i],flap[i+1],prev.flap[i+1])
            if(j===3)slots.push({g:{...g,part:'cuff'},row:flap.slice(1,4),up:wrist(side?1:-1).map(x=>-x),radius:.0036})
          }
          prev={row,flap}
        }
      })
    }
    if(m.batches.some(g=>g.piece==='coat')){
      const g=m.batches.find(g=>g.piece==='coat'&&g.hex==='17171e')
      if(g){
        if(sleeves.length!==6)throw Error('燕尾服袖扣定位不匹配')
        for(const {axis,row,center,side} of sleeves){
          const i=4
          const V=axis.map(x=>-x),U=unit(side?diff(row[i-1],row[i+1]):diff(row[i+1],row[i-1]))
          const N=unit(cross(U,V))
          if(dot(N,diff(row[i],center))<=0)throw Error('袖扣法线反向')
          button(g,'sleeveButton',add(row[i],N,.002),U,V,.006)
        }
      }
    }
    return finish()
  }
  // An inspection pose on the actual cut mesh. Propagate panel identity
  // across the centreline overlap. Both leaves cross X=0 when fastened.
  function unbutton(m,positions){
    const p=positions.slice(),side=new Map(),adj=new Map(),buttons=[]
    const clamp=t=>Math.max(0,Math.min(1,t))
    const smooth=t=>clamp(t)**2*(3-2*clamp(t))
    const twins=new Map()
    for(const i of m.info.uvCopies)twins.set(i,twins.get(i-1)??i-1)
    const original=i=>twins.get(i)??i
    for(const g of m.batches){
      if(g.piece!=='shirt')continue
      if(g.part==='button'){
        const ids=[...new Set(m.tri.subarray(g.offset,g.offset+g.count))]
        if(Math.abs(p[ids[0]*3])<.06)buttons.push(ids)
        continue
      }
      for(let i=g.offset;i<g.offset+g.count;i+=3)for(let j=0;j<3;j++){
        const a=original(m.tri[i+j]),b=original(m.tri[i+(j+1)%3])
        if(!adj.has(a))adj.set(a,new Set())
        adj.get(a).add(b)
        if(g.part==='placket'||g.part==='underlap')side.set(a,g.part==='placket'?1:-1)
      }
    }
    if(!adj.size)return p
    if(buttons.length!==7)throw Error('门襟扣数不对')
    for(const i of adj.keys())if(Math.abs(p[3*i])>.009&&!side.has(i))side.set(i,Math.sign(p[3*i]))
    const queue=[...side.keys()]
    for(let i=0;i<queue.length;i++)for(const j of adj.get(queue[i]))if(!side.has(j)){
      side.set(j,side.get(queue[i]));queue.push(j)
    }
    function swing(ids,s,hardware=false){
      const [x,y,z]=ids.reduce((q,i)=>add(q,positions.subarray(3*i,3*i+3),1/ids.length),[0,0,0])
      const neck=smooth((z-1.375)/.12),hem=smooth((1.27-z)/.30)
      const pivot=.139-.059*neck
      const t=smooth((pivot+.018-s*x)/(pivot-.008))*smooth((.012-y)/.064)
      const a=t*(.36+.12*hem-.06*neck)
      for(const i of ids){
        const dx=s*positions[i*3]-pivot,dy=positions[i*3+1]+.019+(hardware?.002:0)
        p[i*3]=s*(pivot+dx*Math.cos(a)-dy*Math.sin(a))
        p[i*3+1]=-.019+dx*Math.sin(a)+dy*Math.cos(a)
        p[i*3+2]-=t*hem*.006
      }
    }
    for(const [i,s] of side)swing([i],s)
    // Constrain warp, weft and shear relative to the closed garment,
    // keeping the sleeves and the back fixed. No edge crosses the fly.
    const goal=p.slice(),links=[],mobility=new Float64Array(p.length/3)
    for(const i of adj.keys()){
      const x=positions[3*i],y=positions[3*i+1]
      mobility[i]=smooth((.176-Math.abs(x))/.05)*smooth((.006-y)/.035)
    }
    for(const [i,list] of adj)for(const j of list){
      if(i>j&&adj.get(j).has(i))continue
      const sum=mobility[i]+mobility[j]
      if(!sum)continue
      const a=3*i,b=3*j
      const len=Math.hypot(positions[a]-positions[b],positions[a+1]-positions[b+1],positions[a+2]-positions[b+2])
      links.push([a,b,len,mobility[i]/sum,mobility[j]/sum])
    }
    links.sort((a,b)=>b[2]-a[2])
    for(let iter=0;iter<120;iter++){
      for(const [a,b,len,wa,wb] of links){
        const dx=p[b]-p[a],dy=p[b+1]-p[a+1],dz=p[b+2]-p[a+2]
        const f=.83*(1-len/Math.max(.000001,Math.sqrt(dx*dx+dy*dy+dz*dz)))
        for(let k=0;k<3;k++){
          const d=f*(p[b+k]-p[a+k])
          p[a+k]+=wa*d;p[b+k]-=wb*d
        }
      }
      for(const i of adj.keys())if(mobility[i]>0){
        const j=3*i+1
        p[j]=Math.min(p[j],positions[j]+.0025*mobility[i])
      }
    }
    for(const [i,j] of twins)if(side.has(j))p.set(p.subarray(3*j,3*j+3),3*i)
    for(const ids of buttons){
      swing(ids,-1,true)
      let best=Infinity,anchor
      for(const [i,s] of side)if(s<0){
        const dist=Math.hypot(...diff(positions.subarray(3*i,3*i+3),positions.subarray(3*ids[0],3*ids[0]+3)))
        if(dist<best){best=dist;anchor=i}
      }
      for(const id of ids)for(let k=0;k<3;k++)p[3*id+k]+=p[3*anchor+k]-goal[3*anchor+k]
    }
    return p
  }
  return {attach,unbutton}
})()
if(typeof module!=='undefined')module.exports=Fastenings
