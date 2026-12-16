/* Shared offline 3-D print renderer. Coordinates are Blender metres, Z up.
   The browser and the headless contact sheets use the same triangles and inks. */
'use strict'
const Ink = (() => {
  const Cloth=typeof module!=='undefined' ? require('./cloth.js') : Pigment
  const paintings={}
  function pigments(name) {
    if(!paintings[name] && typeof module!=='undefined')
      paintings[name]=require('../../../tools/character_fit/studio_art.js').rgba(name)
    return paintings[name]
  }
  function sample(map,U,V) {
    const x=U*(map.width/65535)-.5,y=V*(map.height/65535)-.5
    const ix=x|0,iy=y|0,k=(ix+iy*map.width)*4,l=k+4*map.width
    const a=x-ix,b=y-iy,p=map.data
    const channel=i=>(p[k+i]*(1-a)+p[k+i+4]*a)*(1-b)+(p[l+i]*(1-a)+p[l+i+4]*a)*b
    return [channel(0),channel(1),channel(2),channel(3)]
  }
  function unpack(bytes) {
    const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.length)
    const p = view.getUint32(0,true) + 4
    const info = JSON.parse(new TextDecoder().decode(bytes.subarray(4,p)))
    const n = info.count, xyz = new Float32Array(9*n)
    for (let i=0;i<xyz.length;i++) xyz[i] = view.getInt16(p+2*i,true)*.0001
    const normal = new Int8Array(bytes.buffer,bytes.byteOffset+p+18*n,3*n)
    const uv = new Uint16Array(n*2)
    if (info.uv) for(let i=0;i<uv.length;i++) uv[i] = view.getUint16(p+21*n+i*2,true)
    const start=p+n*(info.uv?25:21)
    const end=info.edgeCount?start+info.edgeCount*12:bytes.length
    const tri = new Uint32Array(Uint8Array.from(bytes.subarray(start,end)).buffer)
    const edges = info.edgeCount ? bytes.subarray(end,end+info.edgeCount) : null
    const pose = info.gesture ? new Float32Array(n*3) : null
    if(pose) for(let i=0;i<n*3;i++)pose[i]=view.getInt16(end+info.edgeCount+i*2,true)*.0001
    const batches = Object.entries(info.batches).map(([offset,[states,hex,count,piece,kind]]) => ({
      offset:+offset, count, states, piece, kind, hex, color:parseInt(hex,16)
    }))
    const wear=info.dress?new Float32Array(n*3):null
    const afterPose=end+info.edgeCount+(pose?6*n:0)
    if(wear)for(let i=0;i<n*3;i++)wear[i]=view.getInt16(afterPose+i*2,true)*.0001
    return {info, xyz, normal, uv, tri, batches, edges, pose, wear}
  }

  function camera(yaw,tilt) {
    const horizontal = yaw*Math.PI/180, elevation = tilt*Math.PI/180
    const x=Math.cos(horizontal), y=Math.sin(horizontal), h=Math.sin(elevation), k=Math.cos(elevation)
    return [x,y,0, -y*h,x*h,k, y*k,-x*k,h]
  }

  function project(vertices,m,ppm,cx,cy) {
    const result = new Float32Array(vertices.length)
    for (let i=0;i<vertices.length;i+=3) {
      const x=vertices[i], y=vertices[i+1], z=vertices[i+2]
      result[i]=cx+ppm*(x*m[0]+y*m[1])
      result[i+1]=cy-ppm*(x*m[3]+y*m[4]+z*m[5])
      result[i+2]=x*m[6]+y*m[7]+z*m[8]
    }
    return result
  }

  function raster(xyz,tri,groups,w,h,depth,shade) {
    // Top-left pixel centres. Both sides of cloth count, including open linings.
    for(const group of groups) {
      const end=group.offset+group.count
      for(let t=group.offset;t<end;t+=3) {
        const a=tri[t]*3,b=tri[t+1]*3,c=tri[t+2]*3
        const ax=xyz[a],ay=xyz[a+1],az=xyz[a+2]
        const bx=xyz[b],by=xyz[b+1],bz=xyz[b+2]
        const cx=xyz[c],cy=xyz[c+1],cz=xyz[c+2]
        const x0=Math.max(0,Math.ceil(Math.min(ax,bx,cx)-.5)),y0=Math.max(0,Math.ceil(Math.min(ay,by,cy)-.5))
        const x1=Math.min(w-1,Math.floor(Math.max(ax,bx,cx)-.5)),y1=Math.min(h-1,Math.floor(Math.max(ay,by,cy)-.5))
        if(x1<x0||y1<y0) continue
        const dx=bx-ax,dy=by-ay,ex=cx-ax,ey=cy-ay,area=dx*ey-ex*dy
        if(Math.abs(area)<1e-7) continue
        const du=ey/area,dv=-dy/area
        for(let y=y0;y<=y1;y++) {
          let u=(x0+.5-ax)*du-(y+.5-ay)*ex/area
          let v=(x0+.5-ax)*dv+(y+.5-ay)*dx/area
          for(let x=x0,index=y*w+x;x<=x1;x++,index++,u+=du,v+=dv) {
            const r=1-u-v
            if(r<-.00001||u<-.00001||v<-.00001) continue
            const z=az*r+bz*u+cz*v
            if(z<=depth[index]) continue
            if(shade && shade(index,group,a,b,c,r,u,v,t)===false) continue
            depth[index]=z
          }
        }
      }
    }
  }

  function points(model,options) {
    const {ease=0,press=0,gesture=0,dress=0}=options
    const xyz=model.xyz,n=model.info.count*3
    if(!ease&&!press&&!dress&&(!gesture||!model.pose)) return xyz.subarray(0,n)
    const v=new Float32Array(n)
    for(let i=0;i<n;i++) v[i]=xyz[i]+ease*xyz[n+i]+press*xyz[2*n+i]+(model.pose?gesture*model.pose[i]:0)+(model.wear?dress*model.wear[i]:0)
    return v
  }

  function selected(model,options) {
    const {layer=1,isolate,hide=[]}=options
    if(options.outfit)return model.batches
    if(options.bodyOnly)return model.batches.filter(g=>
      ['anatomy','head','neck','limbs','feet','hands','eyes','lids'].includes(g.piece)||
      (options.bodyHair&&g.piece==='hair')||(options.bodyGlasses&&g.piece==='glasses'))
    return model.batches.filter(g=>!hide.includes(g.piece) && (isolate ?
        isolate.includes(g.piece) && !g.piece?.startsWith('_') :
        g.states.includes(String(layer))))
  }

  // Eigenvalues of the current triangle metric relative to the A-pose
  // metric are squared principal stretches. Pigment UVs are unrelated.
  function deformation(model,v,groups) {
    const colors=new Uint32Array(model.tri.length/3)
    let total=0,flagged=0
    function metric(p,a,b,c) {
      const x=p[b]-p[a],y=p[b+1]-p[a+1],z=p[b+2]-p[a+2]
      const i=p[c]-p[a],j=p[c+1]-p[a+1],k=p[c+2]-p[a+2]
      return [x*x+y*y+z*z,x*i+y*j+z*k,i*i+j*j+k*k]
    }
    for(const g of groups) if(g.kind==='cloth'){
      for(let t=g.offset;t<g.offset+g.count;t+=3){
        const a=model.tri[t]*3,b=model.tri[t+1]*3,c=model.tri[t+2]*3
        const [x,y,z]=metric(model.xyz,a,b,c),det=x*z-y*y
        if(det<=4e-24)continue
        const [u,w,q]=metric(v,a,b,c)
        const half=(x*q+z*u-2*y*w)/(2*det)
        const d=Math.sqrt(Math.max(0,half*half-(u*q-w*w)/det))
        const stretch=half+d>1.44,compress=half-d<.64
        total+=Math.sqrt(det)
        if(stretch||compress){
          flagged+=Math.sqrt(det)
          colors[t/3]=stretch?(compress?0x9844ae:0xe15b2e):0x197cb4
        }
      }
    }
    return {colors,ratio:total?flagged/total:null}
  }

  function normals(v,model) {
    const n=new Float32Array(v.length),tri=model.tri
    for(let i=0;i<tri.length;i+=3) {
      const a=tri[i]*3,b=tri[i+1]*3,c=tri[i+2]*3
      const x=v[b]-v[a],y=v[b+1]-v[a+1],z=v[b+2]-v[a+2]
      const u=v[c]-v[a],w=v[c+1]-v[a+1],t=v[c+2]-v[a+2]
      const nx=y*t-z*w,ny=z*u-x*t,nz=x*w-y*u
      for(const j of [a,b,c]){n[j]+=nx;n[j+1]+=ny;n[j+2]+=nz}
    }
    // UV islands can split one physical vertex into several consecutive
    // entries. Accumulate their normals without smoothing across garments.
    const copies=model.info.uvCopies||[]
    for(let i=copies.length-1;i>=0;i--){
      const k=copies[i]*3
      n[k-3]+=n[k];n[k-2]+=n[k+1];n[k-1]+=n[k+2]
    }
    for(const i of copies){
      const k=i*3
      n[k]=n[k-3];n[k+1]=n[k-2];n[k+2]=n[k-1]
    }
    for(let k=0;k<n.length;k+=3){
      const f=127/(Math.hypot(n[k],n[k+1],n[k+2])||1)
      n[k]*=f;n[k+1]*=f;n[k+2]*=f
    }
    return n
  }

  function topology(model,p,groups,depth,scale,pixels,w,h,width,opacity,stitches=false) {
    // The edge mask is taken from original polygon loops before UV splits.
    const {tri,edges}=model
    const touched=new Uint8Array(w*h)
    const palette=[[19,52,61],[112,53,36],[126,58,32],[53,63,65]]
    const rr=Math.max(1,width)
    for(const g of groups){
      const slot=g.piece==='head'?0:g.piece==='hair'?1:g.piece==='neck'?2:3
      for(let t=g.offset;t<g.offset+g.count;t+=3)for(let j=0;j<3;j++) {
      if(!(edges[t/3]&((stitches?8:1)<<j)))continue
      const a=tri[t+j]*3,b=tri[t+(j+1)%3]*3
      const dx=p[b]-p[a],dy=p[b+1]-p[a+1],dz=p[b+2]-p[a+2],len=dx*dx+dy*dy
      if(len<.04)continue
      const x0=Math.max(0,Math.floor(Math.min(p[a],p[b])-rr)),x1=Math.min(w-1,Math.ceil(Math.max(p[a],p[b])+rr))
      const y0=Math.max(0,Math.floor(Math.min(p[a+1],p[b+1])-rr)),y1=Math.min(h-1,Math.ceil(Math.max(p[a+1],p[b+1])+rr))
      const [r,g,bl]=stitches?[167,48,22]:palette[slot]
      for(let y=y0;y<=y1;y++)for(let x=x0;x<=x1;x++){
        const k=y*w+x
        if(touched[k])continue
        const ax=x+.5-p[a],ay=y+.5-p[a+1]
        const f=Math.max(0,Math.min(1,(ax*dx+ay*dy)/len))
        const dist=Math.sqrt((ax-dx*f)**2+(ay-dy*f)**2)
        if(dist>width+.5||depth[k]>p[a+2]+dz*f+.00032+1.65/scale)continue
        const alpha=opacity*Math.min(1,width+.5-dist)
        if(!pixels[4*k+3])continue
        pixels[k*4]+=(r-pixels[4*k])*alpha
        pixels[k*4+1]+=(g-pixels[4*k+1])*alpha
        pixels[k*4+2]+=(bl-pixels[4*k+2])*alpha
        touched[k]=1
      }
      }
    }
  }

  // Tapered strokes in the neutral surface frame. The ink follows
  // the skin during flexion and is never baked into its UVs.
  function studyLines(P,x,y,z,key) {
    const shoulder=P['Shoulder.L'],knee=P['Knee.L']
    const h=shoulder[2]-P.Pelvis[2],t=(shoulder[2]-z)/h
    const lateral=Math.abs(x),u=lateral/shoulder[0]
    if(y>-.023)return 0
    function stroke(a,b,halfWidth) {
      if(a<0||a>1)return 0
      return Math.max(0,Math.min(1,.55+4*a*(1-a)-Math.abs(b)/halfWidth))
    }
    let ink=0
    if(t<.84 && u<.96){
      const edge=(u-.08)/.64
      ink+=.42*stroke(edge,t-.032+.077*edge-.035*edge*edge,.0048)
      if(key!=='quer'){
        const p=(u-.095)/.64
        ink+=.32*stroke(p,t-.336+.044*p+.09*Math.max(0,p-.72),.0046)
        ink+=.19*stroke((t-.105)/.17,u-.009,.009)
      }
      ink+=.34*stroke((x+.010)/.019,t-.757-2.2*x*x,.0048)
      ink+=.20*stroke((t-.35)/.24,u-.748+.765*(t-.35),.009)
    }
    const k=(lateral-knee[0])/h,d=(z-knee[2])/h
    if(Math.abs(k)<.12 && Math.abs(d)<.21 && y<knee[1]-.024){
      ink+=.39*stroke((k+.06)/.113,d+.074-4*k*k,.0054)
      ink+=.24*stroke((d-.003)/.16,k-.081+.18*d,.004)
    }
    return Math.min(1,ink)
  }

  function drawBones(pixels,w,h,rig,points,scale){
    const size=Math.max(1.15,scale*.0036)
    // X-ray inspection, including hidden bones. Twist pivots are indicated
    // separately because they are siblings in the expanded skeleton.
    function segment(i,j,r,color){
      const x=points[i*3],y=points[i*3+1],X=points[j*3],Y=points[j*3+1]
      const dx=X-x,dy=Y-y,len=dx*dx+dy*dy||1
      const lastX=Math.min(w-1,Math.ceil(Math.max(x,X)+r))
      const lastY=Math.min(h-1,Math.ceil(Math.max(y,Y)+r))
      for(let v=Math.max(0,Math.floor(Math.min(y,Y)-r));v<=lastY;v++){
        for(let u=Math.max(0,Math.floor(Math.min(x,X)-r));u<=lastX;u++){
          const f=Math.min(1,Math.max(0,((u-x)*dx+(v-y)*dy)/len))
          if((u-x-f*dx)**2+(v-y-f*dy)**2<r*r)pixels.set(color,(v*w+u)*4)
        }
      }
    }
    const dark=[12,54,60,255],mint=[91,234,205,255],orange=[247,146,46,255]
    for(const [i,n] of rig.names.entries()){
      if(i<2||n.includes('Twist'))continue
      const width=/Hand\w|Toe|Eye|Jaw/.test(n)?.51:1
      segment(i,rig.parents[i],size*1.36*width,dark)
      segment(i,rig.parents[i],size*.74*width,mint)
    }
    for(const [i,n] of rig.names.entries()){
      const twist=n.includes('Twist'),width=twist?1.5:/Hand\w|Toe|Eye|Jaw/.test(n)?.93:2.2
      segment(i,i,size*width,dark)
      segment(i,i,size*width*.64,twist?orange:mint)
    }
  }

  function render(model,options={}) {
    const {width:w,height:h,yaw=0,tilt=0,light=-38,sun=42,span=1.98,center=.93,
      shift=0,clay=false,outline=clay?0:1,texture=!clay,proof=false,shadow=!clay,autoFit=false}=options
    const {tri,uv}=model
    const groups=selected(model,options)
    const v=options.posedBody||points(model,options)
    const field=options.strain?deformation(model,v,groups):null
    if(field&&options.onStrain)options.onStrain(field.ratio)
    const normal=(options.posedBody||options.gesture||options.press||options.ease||options.dress)?normals(v,model):model.normal
    const view=camera(yaw,tilt), source=camera(light,sun)
    let scale=h/span, ox=w*.5-shift*scale, oy=h*.5+center*scale*view[5]
    if(autoFit) {
      const q=project(v,view,1,0,0)
      let x0=Infinity,x1=-Infinity,y0=Infinity,y1=-Infinity
      for(const g of groups) for(let i=g.offset;i<g.offset+g.count;i++) {
        const j=tri[i]*3,x=q[j],y=q[j+1]
        x0=Math.min(x0,x);x1=Math.max(x1,x);y0=Math.min(y0,y);y1=Math.max(y1,y)
      }
      if(Number.isFinite(x0)){
        scale=.865*Math.min(w/(x1-x0),h/(y1-y0))
        ox=w*.5-scale*(x1+x0)*.5;oy=h*.5-scale*(y0+y1)*.5
      }
    }
    const p=project(v,view,scale,ox,oy)
    const S=h>1000?1536:768
    const L=project(v,source,S/2.1,S*.5,S*.5+.95*source[5]*S/2.1)
    const shadowZ=new Float32Array(S*S).fill(-10)
    if(shadow) raster(L,tri,groups.filter(g=>g.kind!=='fringe'),S,S,shadowZ)
    const depth=new Float32Array(w*h).fill(-10)
    const pixels=new Uint8ClampedArray(w*h*4)
    const material=new Uint32Array(w*h)
    const portrait=new Uint8Array(w*h)
    const nl=new Float32Array(v.length/3)
    for(let i=0;i<v.length;i+=3)
      nl[i/3]=(normal[i]*source[6]+normal[i+1]*source[7]+normal[i+2]*source[8])/127
    const egg=model.info.egg,faceDir=new Float32Array(nl.length)
    if(!clay&&egg) for(const g of groups) if(g.kind==='portrait') {
      for(let k=g.offset;k<g.offset+g.count;k++){
        const j=tri[k],i=3*j
        const a=(v[i]-egg[0])/egg[3],b=(v[i+1]-egg[1])/egg[4],c=(v[i+2]-egg[2])/egg[5]
        const length=Math.sqrt(a*a+b*b+c*c)||1
        nl[j]=(a*source[6]+b*source[7]+c*source[8])/length
        faceDir[j]=-b/length
      }
    }
    const defaultAtlas=texture && model.info.uv ? Cloth.atlas() : null
    const strength=options.gesture||0
    const folds=defaultAtlas&&strength&&options.folds!==false&&model.info.gesture&&
        (options.isolate||!options.layer||options.layer===1) ? pigments(model.info.key+'_folds') : null
    function shade(idx,g,a,b,c,r,u,t,offset) {
      // Offline fitting proofs may supply a millimetre-based map per cut.
      const atlas=texture && g.fabricMap || defaultAtlas
      const xx=Math.floor(L[a]*r+L[b]*u+L[c]*t)
      const yy=Math.floor(L[a+1]*r+L[b+1]*u+L[c+1]*t)
      const cast=shadow && shadowZ[xx+yy*S] > L[a+2]*r+L[b+2]*u+L[c+2]*t+(options.bodyArt?.014:.005)
      const d=nl[a/3]*r+nl[b/3]*u+nl[c/3]*t
      const fringe=g.kind==='fringe',crown=g.kind==='crown'
      let rgba
      if(fringe||(crown&&texture)) {
        const ma=a/3*2,mb=b/3*2,mc=c/3*2
        const map=pigments(fringe?'fringe':model.info.key+'_locks')
        if(map) rgba=sample(map,uv[ma]*r+uv[mb]*u+uv[mc]*t,uv[ma+1]*r+uv[mb+1]*u+uv[mc+1]*t)
        if(fringe&&(!rgba||rgba[3]<101)) return false
      }
      let stroke=0
      if(options.bodyOnly && (g.kind==='skin'||(options.bodyArt&&g.kind==='throat'))){
        // A display mask in rest coordinates. No change to skin materials,
        // geometry, UV, weights, export, or collision input.
        const {Pelvis,Sternum}=model.info.points
        const h=Sternum[2]-Pelvis[2]
        const height=(model.xyz[a+2]*r+model.xyz[b+2]*u+model.xyz[c+2]*t-Pelvis[2])/h
        const band=['quer','conductor','elder'].includes(model.info.key)
        const width=Math.abs(model.xyz[a]*r+model.xyz[b]*u+model.xyz[c]*t)/h
        if((height>-.375+.16*width&&height<.12&&g.piece!=='hands'&&width<.49)||
            (band&&height>.565&&height<.805&&g.piece==='anatomy')){
          const k=idx*4,f=options.bodyArt&&!clay?(proof?1:cast||d<.14?.64:d<.60?.78:.92):.88+.28*d
          if(options.bodyArt&&!clay)material[idx]=0x4e5560
          pixels[k]=96*f;pixels[k+1]=106*f;pixels[k+2]=112*f;pixels[k+3]=255
          portrait[idx]=1
          return
        }
        if(options.bodyArt&&texture&&!clay&&!proof){
          const coord=j=>model.xyz[a+j]*r+model.xyz[b+j]*u+model.xyz[c+j]*t
          stroke=studyLines(model.info.points,coord(0),coord(1),coord(2),model.info.key)
        }
      }
      if(field){
        const k=idx*4,f=.82+.17*d
        const rgb=field.colors[offset/3]||(g.kind==='cloth'?0xebe3d2:0x978d82)
        pixels[k]=(rgb>>16)*f;pixels[k+1]=(rgb>>8&255)*f;pixels[k+2]=(rgb&255)*f;pixels[k+3]=255
        portrait[idx]=1
        return
      }
      if(clay) {
        const k=4*idx
        const value=118+85*d+23*Math.max(0,d)**16+(g.kind==='ocular'?26:0)
        pixels[k]=value+6;pixels[k+1]=value+5;pixels[k+2]=value+3;pixels[k+3]=255
        portrait[idx]=1
        return
      }
      const color=g.color, skin=g.kind==='skin', hair=g.kind==='hair'||crown
      const face=g.kind==='face', nose=g.kind==='nose', ear=g.kind==='ear', mark=g.kind==='line'||fringe
      const painted=g.kind==='portrait'||g.kind==='helix'||g.kind==='throat'
      const clean=face||nose||ear||mark||painted||g.kind==='ocular'
      const leather=g.kind==='leather'
      let red=color>>16,green=color>>8&255,blue=color&255
      let paint=0
      const sourceMap=model.info.key+'_skin'
      if(rgba && texture && (fringe||crown)) {
        red=rgba[0];green=rgba[1];blue=rgba[2]
      } else if(painted && !(options.bodyArt&&g.kind==='throat') && texture && pigments(sourceMap)) {
        const f=1
        a=a/3*2;b=b/3*2;c=c/3*2
        const X=uv[a]*r+uv[b]*u+uv[c]*t,Y=uv[a+1]*r+uv[b+1]*u+uv[c+1]*t
        const rgb=sample(pigments(sourceMap),X,Y)
        red=rgb[0]*f+(1-f)*245
        green=rgb[1]*f+(1-f)*(model.info.key==='hale'?187:194)
        blue=rgb[2]*f+(1-f)*(model.info.key==='hale'?132:144)
      } else if(atlas&&!crown&&(g.kind==='cloth'||face||leather||skin||hair||(!options.bodyArt&&g.kind==='throat'))) {
        a=a/3*2;b=b/3*2;c=c/3*2
        const X=uv[a]*r+uv[b]*u+uv[c]*t,Y=uv[a+1]*r+uv[b+1]*u+uv[c+1]*t
        const x=X*2047/65535, y=Y*2559/65535
        const ix=x|0,iy=y|0,k=ix+iy*2048,tx=x-ix,ty=y-iy
        paint=(atlas[k]*(1-tx)+atlas[k+1]*tx)*(1-ty)+(atlas[k+2048]*(1-tx)+atlas[k+2049]*tx)*ty-128
        if(folds && g.kind==='cloth' && g.states.includes('1')) {
          const ink=sample(folds,X,Y)[0]-128
          paint=Math.min(127,Math.max(-128,paint+strength*ink))
        }
        const amount=Math.min(1,Math.abs(paint)/127)
        const gold=hair||leather||face
        red+=((paint>0?(gold?255:249):face?87:27)-red)*amount
        green+=((paint>0?(gold?224:203):face?35:20)-green)*amount
        blue+=((paint>0?(gold?187:150):face?33:24)-blue)*amount
      }
      // Portrait shadows use only ellipsoid normals. No self-shadowing, grit
      // or screen-space edges between the lips, nose and face.
      if(!proof && clean && !mark && !painted && g.kind!=='ocular') {
        if (g.kind==='throat' && d<.12) {
          red*=.88;green*=.80;blue*=.77
        } else if (d<(painted?-.30:face?-.19:nose?.12:0)) {
          red*=painted?.95:.9; green*=painted?.88:.79; blue*=painted?.85:.74
        }
      } else if(options.bodyOnly&&(skin||options.bodyArt&&g.kind==='throat')&&!proof){
        // Restrained planes for examining the shape without clothing ink.
        if(options.bodyArt){
          // Cel shadow and the warmer halftone are tied to actual posed normals.
          const shade=cast||d<.19
          red*=shade?.77:d<.44?.96:1.02
          green*=shade?.64:d<.44?.90:1
          blue*=shade?.64:d<.44?.86:.98
        }
        const f=options.bodyArt?1:d<-.18?.69:d<.13?.81:d<.49?.93:1
        red=red*f+3;green=green*f+2;blue=blue*f+1
      } else if(!proof && !clean && (cast||d<(skin?.09:.22))) {
        const f=skin?.79:crown?.92:hair?.75:.56
        red=red*f+6;green=green*(f-.028)+3;blue=blue*f+5
      }
      if(stroke){red+=(83-red)*stroke;green+=(40-green)*stroke;blue+=(29-blue)*stroke}
      if(leather && !proof && !cast && d>.964 && paint>-25) {
        red=.54*red+110;green=.54*green+96;blue=.54*blue+80
      }
      portrait[idx]=g.kind==='throat'?2:g.kind==='helix'?3:clean?1:0
      material[idx]=color
      const k=4*idx
      pixels[k]=red;pixels[k+1]=green;pixels[k+2]=blue;pixels[k+3]=255
    }
    raster(p,tri,groups,w,h,depth,shade)
    if(outline>0) {
      const pen=Math.min(6,Math.max(1,Math.round(outline*scale*.0027)))
      const line=Math.max(1,Math.round(pen*.58))
      const threshold=.013+line/scale*1.55
      const ext=[-pen,pen,pen*w,-pen*w],near=[-line,line,-w*line,w*line]
      for(let y=0;y<h;y++) for(let i=y*w;i<(y+1)*w;i++) {
        if(!material[i]) continue
        let alpha=0
        for(let j=0;j<4;j++) {
          const k=i+near[j]
          if(depth[i+ext[j]]===-10) {alpha=1;break}
          if(portrait[i] && portrait[k]) {
            // A jaw can occlude the throat even when both have skin paint.
            const pinna=portrait[k]===3&&portrait[i]===1
            if(portrait[i]!==portrait[k] && depth[i]-depth[k]>(pinna?.0035:.015))
              alpha=Math.max(alpha,pinna?.93:.70)
            continue
          }
          if(depth[i]-depth[k]>threshold) alpha=Math.max(alpha,.88)
          else if(material[k]!==material[i] && depth[i]>depth[k]) alpha=Math.max(alpha,.58)
        }
        if(alpha) {
          const k=i*4
          pixels[k]+=(37-pixels[k])*alpha
          pixels[k+1]+=(27-pixels[k+1])*alpha
          pixels[k+2]+=(30-pixels[k+2])*alpha
        }
      }
    }
    // Place contact ink only under low portions of each sole.
    if(options.bodyArt&&shadow&&!proof&&Math.abs(tilt)<12&&!autoFit){
      for(const side of [-1,1]){
        let min=Infinity,max=-Infinity,bottom=0
        for(const g of groups)if(g.piece==='feet'){
          for(let i=g.offset;i<g.offset+g.count;i++){
            const j=tri[i]*3
            if(v[j+2]>.045||side*model.xyz[j]<0)continue
            min=Math.min(min,p[j]);max=Math.max(max,p[j]);bottom=Math.max(bottom,p[j+1])
          }
        }
        if(!Number.isFinite(min))continue
        const mid=(min+max)*.5,rad=(max-min)*.5+.042*scale,ry=.009*scale
        for(let y=Math.max(0,Math.floor(bottom-ry));y<=Math.min(h-1,bottom+ry);y++){
          for(let x=Math.max(0,Math.floor(mid-rad));x<=Math.min(w-1,mid+rad);x++){
            if(depth[y*w+x]!==-10)continue
            const d=((x-mid)/rad)**2+((y-bottom)/ry)**2
            if(d>1)continue
            const a=d<.35?.46:.18
            pixels.set([250-185*a,230-177*a,199-152*a,255],(y*w+x)*4)
          }
        }
      }
    }
    if(options.wire&&model.edges)
      topology(model,p,groups,depth,scale,pixels,w,h,
               options.pen||Math.max(.48,h*.00078),options.opacity||.73)
    if(options.stitches&&model.edges)
      topology(model,p,groups,depth,scale,pixels,w,h,Math.max(1,h*.00165),.96,true)
    if(options.rig)drawBones(pixels,w,h,options.rig,project(options.rig.points,view,scale,ox,oy),scale)
    return {pixels,w,h,depth,scale,ox,oy,portrait}
  }

  // Downsample the print in sRGB for crisp narrow nibs. Paper is outside the mesh.
  function print(scene,sample=1,transparent=false) {
    const {pixels,w,h}=scene
    const W=Math.floor(w/sample),H=Math.floor(h/sample)
    const data=new Uint8ClampedArray(W*H*4)
    const count=sample*sample
    let seed=52959
    function random() {seed=Math.imul(1664525,seed)+1013904223|0;return (seed>>>0)/4294967296}
    for(let y=0,k=0;y<H;y++) for(let x=0;x<W;x++,k+=4) {
      let r=0,g=0,b=0,n=0,clean=false
      for(let j=0;j<sample;j++) {
        let i=4*((y*sample+j)*w+x*sample)
        for(let m=0;m<sample;m++,i+=4) {
          if(pixels[i+3]) {
            r+=pixels[i];g+=pixels[i+1];b+=pixels[i+2];n++
            clean=clean||scene.portrait[i/4]
          }
        }
      }
      const grain=(random()+random()+random()-1.5)*(clean?0:n?3:3.2)
      const paper=transparent?0:count-n, total=n+paper||1
      data[k]=(r+paper*250)/total+grain
      data[k+1]=(g+paper*230)/total+grain
      data[k+2]=(b+paper*199)/total+grain
      data[k+3]=transparent?255*n/count:255
    }
    return data
  }
  // Keep the key on the face during a negative three-quarter turn.
  function studyLight(yaw){
    return yaw-Math.max(-39,Math.min(39,39+2.3*yaw))
  }
  return {studyLight,unpack,points,selected,deformation,render,print,paintings}
})()
if(typeof module!=='undefined') module.exports=Ink
