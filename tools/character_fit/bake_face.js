/* Rasterise the unmodified SOMA head UV island. The hem of a projection
   cannot become a vertical streak on a cheek: blend rays per texel in 3D.
   Separate orbital geometry carries the sclera, iris and pupil. */
'use strict'
const {png,studio,heroes}=require('./proof.js')
const fs=require('node:fs'),path=require('node:path')
const {rgba}=require('./studio_art.js')
const work=path.resolve(studio,'../../../artifacts/figure_fit')
const smooth=t=>t<=0?0:t>=1?1:t*t*(3-2*t)
const lerp=(a,b,t)=>a+(b-a)*t
const clamp=(a,min,max)=>Math.max(min,Math.min(max,a))
// Ink on a folded ear needs fewer strokes than a frontal plane. Trace
// the rim and fork on the side view in units of the measured ear box.
const helixLine=[
  [.18,.39,.008],[.26,.23,.024],[.39,.13,.028],[.53,.075,.031],
  [.67,.079,.029],[.77,.139,.025],[.81,.25,.026],[.79,.382,.023],
  [.714,.56,.021],[.58,.725,.019],[.413,.833,.018],[.296,.875,.003]
]
const forkLine=[
  [.32,.339,.006],[.441,.243,.04],[.572,.201,.05],[.615,.267,.031],
  [.501,.346,.021],[.471,.417,.02],[.515,.51,.031],[.482,.597,.033],
  [.351,.681,.011],[.29,.69,.002]
]
function stroke(points,u,v){
  let coverage=0
  for(let j=1;j<points.length;j++){
    const [x,y,r]=points[j-1],[x1,y1,r1]=points[j],dx=x1-x,dy=y1-y
    const t=clamp(((u-x)*dx+(v-y)*dy)/(dx*dx+dy*dy),0,1)
    const d=Math.hypot(x+dx*t-u,y+dy*t-v)
    coverage=Math.max(coverage,smooth((lerp(r,r1,t)+.011-d)/.022))
  }
  return coverage
}
function project(key){
  const m=JSON.parse(fs.readFileSync(path.join(work,key+'.face.json'),'utf8'))
  const src=rgba(key+'_six'),assembly=rgba('assembly'),N=1152
  const [cx,cy,H]=m.camera
  const shift={detective:2,hale:.7,quer:3.2,lucian:.7}[key]
  const palette={detective:[239,187,139],hale:[235,172,117],quer:[246,191,148],lucian:[239,190,147]}
  const pinna={detective:[1283,1344,182,279,.576],hale:[1278,1347,169,278,.59],
    quer:[1306,1371,194,289,.602],lucian:[1265,1338,186,280,.586]}[key]
  // Intercept and depth slope of the mandibular plane. The wide chin
  // and more anterior jaw on Hale require a shallower diagonal.
  const [angle,gradient,width,edge,weight]={
    detective:[.811,.573,.28,.244,1],
    hale:[.819,.392,.372,.321,1.12],
    quer:[.796,.57,.313,.276,.84],
    lucian:[.812,.474,.318,.273,1]
  }[key]
  const [first,last,origin,tip,start,end,outer]={
    detective:[.455,.703,328,350,166,230,.358],
    hale:[.474,.728,763,784,170,239,.427],
    quer:[.47,.71,1193,1218,168,229,.396],
    lucian:[.443,.705,1627,1653,165,229,.4]
  }[key]
  const base=palette[key], data=new Uint8ClampedArray(N*N*4)
  const target=m.target,steps=[cy,...m.marks,cy+H]
  function lookup(x,y,c,image=src){
    const i=Math.floor(x),j=Math.floor(y)
    const u=x-i,v=y-j,k=4*(j*image.width+i)+c,h=image.width*4,a=image.data
    return lerp(lerp(a[k],a[k+4],u),lerp(a[k+h],a[k+h+4],u),v)
  }
  function paint(k,x,y,z,ear){
    let j=0
    while(j<3&&target[j+1]<y)j++
    const fy=lerp(steps[j],steps[j+1],(y-target[j])/(target[j+1]-target[j]))
    const fx=cx+shift*smooth((y-.27)/.11)+x*H
    const ax=Math.abs(x), e=m.eye
    const lid=Math.hypot((ax-e[0])/.099,(y-e[1]+.004)/(key==='quer'?.047:.040))
    // Keep the reference brow, bridge, mouth and near plane. Discard
    // reference outlines and the flat drawn eyes around the actual sockets.
    const range=(key==='hale'?.293:.263)-.147*smooth((y-.67)/.31)
    const front=smooth((range-ax)/.041)*smooth((z-.138)/.114)*smooth((.962-y)/.06)
                *smooth((y-.034)/.045)*(1-ear)*smooth((lid-.82)/.37)
    const side=smooth((ax-.207)/.056)*smooth((z-.042)/.04)*smooth((.242-z)/.062)
              *smooth((y-.536)/.05)*smooth((.71-y)/.047)*(1-ear)*.34
    const rear=smooth((-z-.19)/.12)*smooth((.64-y)/.1)*smooth((.23-ax)/.07)*smooth((y-.12)/.14)*.46
    const shadow=smooth((y-.858)/.045)*smooth((1.17-y)/.036)*smooth((z-.027)/.098)
                *smooth((.232-z)/.014)*smooth((.18-ax)/.08)
    // Pinna and neck ink follow local depth, independent of the neck slot.
    const [left,right,top,bottom,pivot]=pinna
    const u=clamp((.025-z)/.197,0,1),v=clamp(.5+(y-pivot)/.274,0,1)
    const eu=lerp(left,right,.045+.91*u)
    const ev=lerp(top,bottom,.05+.91*v)
    const arch=Math.hypot((u-.475)/.47,(v-.47)/.5)
    const helix=ear*.08*smooth((.37-Math.hypot(u-.39,v-.49))/.18)
    const earInk=ear>.04?Math.max(stroke(helixLine,u,v)*.78,stroke(forkLine,u,v)*.65)*ear:0
    const hollow=ear*.28*smooth((1-Math.hypot((u-.335)/.092,(v-.507)/.132))/.49)
    const tendon=smooth((.008-Math.abs(ax-.17+(y-1)*.45))/.005)*smooth((y-.968)/.06)
               *smooth((1.28-y)/.12)*smooth((z-.026)/.096)
    // The jaw is an internal silhouette against the neck.
    // Draw in the existing head island. A short plane below the chin joins
    // the two long mandibular diagonals from the hero drawing.
    let jaw=0,under=0,innerEar=0
    const detective=key==='detective'
    if(y>.554 && y<1.14) {
      // A common sagittal plane crosses the surface from the chin to
      // the gonion. Its projection is curved in front and straight in
      // profile, with no hook through the neck on the far side.
      const dist=y-Math.min(.995,angle+gradient*z)
      const facing=smooth((z+.115)/.089)*smooth((width-ax)/.046)*(1-ear)
      const w=(.0062+.006*smooth((z-.11)/.13))*weight
      jaw=smooth((w-Math.abs(dist))/.0036)*facing
      under=smooth((dist+.002)/.006)*smooth((.076-dist)/.058)*
            smooth((z+.04)/.18)*smooth((width-.06-ax)/.045)
    }
    if(ear) {
      const root=edge+(detective?.051:.023)*smooth((.722-y)/.226)
      innerEar=.51*ear*smooth((.010-Math.abs(ax-root))/.007)*
               smooth((z+.12)/.08)*smooth((.715-y)/.066)*smooth((y-.485)/.056)
    }
    for(let a=0;a<3;a++) {
      let color=base[a]
      if(front)color=lerp(color,lookup(fx,fy,a),front)
      if(side)color=lerp(color,lookup(m.side[0]-z*m.side[2],m.side[1]+y*m.side[2],a),side)
      if(rear)color=lerp(color,lookup(m.rear[0]-x*m.rear[2],m.rear[1]+y*m.rear[2],a),rear)
      if(ear>.05)color=lerp(color,Math.min(base[a],lookup(eu,ev,a)),ear*smooth((1.07-arch)/.23)*.27)
      if(ear>.08){
        // The profile alone gets stretched to horizontal bands when the
        // pinna is viewed from the front. Use the corresponding concha in
        // the head study and blend across the root of the helix.
        const yy=clamp((y-first)/(last-first),0,1)
        const xx=edge+(detective?.056:.026)*(1-yy)
        const frac=clamp((ax-xx)/(outer-xx+.006),0,1)
        const eu=lerp(origin,tip,frac)-yy*7
        const shade=lookup(eu,lerp(start,end,yy),a,assembly)
        const weight=ear*.12*smooth((z+.116)/.072)*smooth((y-first+.024)/.061)
        color=lerp(color,Math.min(base[a],shade),weight)
      }
      // Keep the low resolution line of the nose and mouth legible at
      // full-body scale. Preserve warm paper on the rest of the face.
      if(detective) {
        const feature=smooth((y-.53)/.06)*smooth((.896-y)/.039)*smooth((.131-ax)/.044)
        if(color<base[a])color-=.25*feature*(base[a]-color)
        if(ear && y<.49)color=lerp(color,base[a],ear*smooth((.49-y)/.029))
      }
      color=lerp(color,[80,39,29][a],helix+.17*shadow+.24*tendon+hollow)
      color=lerp(color,[86,48,33][a],.62*under)
      data[k+a]=lerp(color,[50,31,24][a],.97*Math.max(jaw,innerEar,earInk))
    }
    data[k+3]=255
  }
  for(let i=0;i<m.faces.length;i++){
    const f=m.faces[i],points=m.uv[i].map(([u,v])=>[u*N-.5,v*N-.5])
    for(const [l,h,t] of [[0,1,2],[0,2,3]]){
      const [x,y]=points[l],[bx,by]=points[h],[cx,cy]=points[t]
      const dx=bx-x,dy=by-y,ux=cx-x,uy=cy-y,area=dx*uy-dy*ux
      if(Math.abs(area)<1e-7)continue
      const a=m.vertices[f[l]],b=m.vertices[f[h]],c=m.vertices[f[t]]
      const x1=Math.min(N-1,Math.ceil(Math.max(x,bx,cx))),y1=Math.min(N-1,Math.ceil(Math.max(y,by,cy)))
      for(let j=Math.max(0,Math.floor(Math.min(y,by,cy)));j<=y1;j++)
        for(let i=Math.max(0,Math.floor(Math.min(x,bx,cx)));i<=x1;i++){
          const s=((i-x)*uy-(j-y)*ux)/area,q=((j-y)*dx-(i-x)*dy)/area,r=1-s-q
          if(Math.min(s,q,r)<-1e-6)continue
          const at=g=>r*a[g]+s*b[g]+q*c[g]
          paint((i+j*N)*4,at(0),at(1),at(2),m.ear[f[l]]*r+m.ear[f[h]]*s+m.ear[f[t]]*q)
        }
    }
  }
  for(let k=0;k<data.length;k+=4)if(!data[k+3]){data.set(base,k);data[k+3]=255}
  png(path.join(studio,'models',key+'_skin.png'),data,N,N)
}
const args=process.argv.slice(2)
for(const key of args.length?args:heroes)project(key)
