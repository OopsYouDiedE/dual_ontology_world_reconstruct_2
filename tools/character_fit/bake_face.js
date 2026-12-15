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
// Curves in the rest-pose cartilage chart, in mm. Each is tapered at
// both ends. A fold changes width on turning because its UVs do too.
const rim=[[1,16,.1],[4.6,9.8,.58],[8,6.7,.65],[13,5.2,.66],[18,5.2,.76],
   [22,6.2,.78],[26.1,9.2,.72],[29,14.3,.70],[30,20,.71],[29.8,25,.67],
   [28.5,30,.65],[26.1,37,.61],[22.5,42.8,.53],[17.5,47.6,.42],[10,51,.04]]
const inner=[[4.3,19,.11],[5,14.5,.58],[7.4,10.9,.81],[12,8.4,.79],[17.5,8,.73],
   [22,9.7,.65],[24.8,13,.63],[26.1,17,.52],[26.5,22,.43],[25.8,25,.05]]
const fork=[[12.4,11,.04],[15.8,13.6,.50],[18.5,17.4,.52],[19.6,22.2,.71],
    [18.2,27,.78],[17.8,31.6,.91],[17.1,34.5,.72],[14.3,37,.74],[10.6,38.6,.57],[9,41.6,.12]]
const root=[[1,17,.06],[4.4,16.4,.53],[8,18,.74],[11,21.5,.89],[15.8,22.2,.12]]
const lobe=[[1,48,.05],[3,52,.40],[6.1,54.8,.56],[9.2,55.3,.57],[13,53.4,.47],[17,49.9,.07]]
const cup=[[7.8,21.3,.07],[11.6,24,.7],[13,27,1.2],[12,30,.72],[10,32,.16]]
const tragus=[[.4,25,.07],[4.7,27.4,.59],[6.5,30,.57],[4.2,33.5,.74],[4.4,36,.08]]
function stroke(points,u,v) {
  let ink=0
  for(let j=1;j<points.length;j++){
    const [x,y,r]=points[j-1],[x1,y1,r1]=points[j],dx=x1-x,dy=y1-y
    const t=clamp(((u-x)*dx+(v-y)*dy)/(dx*dx+dy*dy),0,1)
    const d=Math.hypot(x+dx*t-u,y+dy*t-v)
    ink=Math.max(ink,smooth((lerp(r,r1,t)+.23-d)/.46))
  }
  return ink
}
function project(key){
  const m=JSON.parse(fs.readFileSync(path.join(work,key+'.face.json'),'utf8'))
  const src=rgba(key+'_six'),N=1536
  const [cx,cy,H]=m.camera
  const shift={detective:2,hale:.7,quer:3.2,lucian:.7}[key]
  const palette={detective:[239,187,139],hale:[235,172,117],quer:[246,191,148],lucian:[239,190,147]}
  // Intercept and depth slope of the mandibular plane. The wide chin
  // and more anterior jaw on Hale require a shallower diagonal.
  const [angle,gradient,width,weight]={
    detective:[.811,.573,.28,1],
    hale:[.819,.392,.372,1.12],
    quer:[.796,.57,.313,.84],
    lucian:[.812,.474,.318,1]
  }[key]
  const base=palette[key], data=new Uint8ClampedArray(N*N*4)
  const target=m.target,steps=[cy,...m.marks,cy+H]
  function lookup(x,y,c,image=src){
    const i=Math.floor(x),j=Math.floor(y)
    const u=x-i,v=y-j,k=4*(j*image.width+i)+c,h=image.width*4,a=image.data
    return lerp(lerp(a[k],a[k+4],u),lerp(a[k+h],a[k+h+4],u),v)
  }
  function paint(k,x,y,z,ear,u,v,facing){
    let j=0
    while(j<3&&target[j+1]<y)j++
    const fy=lerp(steps[j],steps[j+1],(y-target[j])/(target[j+1]-target[j]))
    const fx=cx+shift*smooth((y-.27)/.11)+x*H
    const ax=Math.abs(x), e=m.eye
    const lid=Math.hypot((ax-e[0])/.099,(y-e[1]+.004)/(key==='quer'?.047:key==='lucian'?.046:.040))
    // Keep the reference brow, bridge, mouth and near plane. Discard
    // reference outlines and the flat drawn eyes around the actual sockets.
    const range=(key==='hale'?.293:.263)-.147*smooth((y-.67)/.31)
    const front=smooth((range-ax)/.041)*smooth((z-.138)/.114)*smooth((.962-y)/.06)
                *smooth((y-.034)/.045)*(1-ear)*smooth((lid-.82)/.37)
    const side=smooth((ax-.231)/.055)*smooth((z-.042)/.04)*smooth((.242-z)/.062)
              *smooth((y-.536)/.05)*smooth((.717-y)/.061)*(1-ear)*.21
    const rear=smooth((-z-.19)/.12)*smooth((.64-y)/.1)*smooth((.23-ax)/.07)*smooth((y-.12)/.14)*.46
    const shadow=smooth((y-.858)/.045)*smooth((1.17-y)/.036)*smooth((z-.027)/.098)
                *smooth((.232-z)/.014)*smooth((.18-ax)/.08)
    // Pinna and neck ink follow local depth, independent of the neck slot.
    let earInk=0,hollow=0,ridge=0
    if(facing>0){
      const spot=(a,b,w,h)=>Math.exp(-(((u-a)/w)**2+((v-b)/h)**2))
      const bowl=spot(10,31,7,9),channel=spot(11,13,6.6,5.4)
      // The inside of the helix is in shadow. Leave the back unpainted.
      earInk=facing*Math.max(stroke(rim,u,v)*.97,stroke(inner,u,v)*.87,
             stroke(fork,u,v)*.83,stroke(root,u,v)*.90,stroke(tragus,u,v)*.73,stroke(lobe,u,v)*.96,stroke(cup,u,v)*.71)
      hollow=facing*(.27*bowl+.15*channel+.18*spot(24,23,2.7,13)+
                     .25*smooth((bowl-.44)/.10)+.09*spot(11,35,10,13))
      ridge=facing*(.25*spot(20.6,25,2.7,12)+.25*spot(14.7,42,5.1,2.6)+
                    .24*spot(17,6.5,8,1.8)+.26*spot(9.6,48,6.2,3.6))
    }
    const tendon=smooth((.008-Math.abs(ax-.17+(y-1)*.45))/.005)*smooth((y-.968)/.06)
               *smooth((1.28-y)/.12)*smooth((z-.026)/.096)
    // The jaw is an internal silhouette against the neck.
    // Draw in the existing head island. A short plane below the chin joins
    // the two long mandibular diagonals from the hero drawing.
    let jaw=0,under=0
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
    for(let a=0;a<3;a++) {
      let color=base[a]
      if(front)color=lerp(color,lookup(fx,fy,a),front)
      if(side)color=lerp(color,lookup(m.side[0]-z*m.side[2],m.side[1]+y*m.side[2],a),side)
      if(rear)color=lerp(color,lookup(m.rear[0]-x*m.rear[2],m.rear[1]+y*m.rear[2],a),rear)
      if(ridge)color=lerp(color,[255,226,182][a],ridge)
      // Keep the low resolution line of the nose and mouth legible at
      // full-body scale. Preserve warm paper on the rest of the face.
      if(detective) {
        const feature=smooth((y-.53)/.06)*smooth((.896-y)/.039)*smooth((.131-ax)/.044)
        if(color<base[a])color-=.25*feature*(base[a]-color)
      }
      color=lerp(color,[80,39,29][a],.17*shadow+.24*tendon+hollow)
      color=lerp(color,[86,48,33][a],.62*under)
      data[k+a]=lerp(color,[50,31,24][a],.97*Math.max(jaw,earInk))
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
          const ear=m.ear[f[l]]*r+m.ear[f[h]]*s+m.ear[f[t]]*q
          const sample=g=>ear?(r*m.auricle[f[l]][g]+s*m.auricle[f[h]][g]+q*m.auricle[f[t]][g]):0
          paint((i+j*N)*4,at(0),at(1),at(2),ear,sample(0),sample(1),sample(2))
        }
    }
  }
  for(let k=0;k<data.length;k+=4)if(!data[k+3]){data.set(base,k);data[k+3]=255}
  png(path.join(studio,'models',key+'_skin.png'),data,N,N)
}
const args=process.argv.slice(2)
for(const key of args.length?args:heroes)project(key)
