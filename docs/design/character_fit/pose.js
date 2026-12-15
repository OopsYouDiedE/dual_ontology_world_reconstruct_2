/* Each registered camera is evaluated once. The original study lives
   in its own canvas and never contributes to the colour of a mesh. */
'use strict'
const actionCards=[]
function doubleExposure(){
  const a=+$('onion').value/100
  $('mixPct').textContent=$('onion').value+'%'
  for(const card of actionCards) {
    const {paper,surface,mix,origin,observations,joints,cam,i,x0}=card
    const g=mix.getContext('2d')
    g.drawImage(surface,0,0)
    g.globalAlpha=a;g.drawImage(paper,0,0);g.globalAlpha=1
    if(!$('poseLines').checked)continue
    const [tx,ty,scale,az,bend]=cam
    const yaw=az*Math.PI/180,tilt=bend*Math.PI/180
    for(const [name,p] of Object.entries(joints)){
      const obs=observations[name]?.[i]
      if(!obs||name==='hip')continue
      const [x,y,d]=p.map((v,k)=>v-origin[k])
      const u=tx-x0+scale*(x*Math.cos(yaw)-d*Math.sin(yaw))
      const v=ty+scale*(y*Math.cos(tilt)+(x*Math.sin(yaw)+d*Math.cos(yaw))*Math.sin(tilt))
      const ox=obs[0]-x0,oy=obs[1]
      g.beginPath();g.moveTo(ox,oy);g.lineTo(u,v)
      g.lineWidth=4;g.strokeStyle='#fff9e4';g.stroke()
      g.lineWidth=2;g.strokeStyle='#9a3225';g.stroke()
      g.beginPath();g.arc(ox,oy,6,0,2*Math.PI);g.stroke()
      g.beginPath();g.arc(u,v,5,0,2*Math.PI);g.fillStyle='#007b73';g.fill()
      g.strokeStyle='#fcf4da';g.stroke()
    }
  }
}
async function showPose(rev) {
  const ref=new Image()
  ref.src='studies/'+key+'_pose.png'
  await ref.decode()
  if(rev!==serial)return
  const model=models[key]
  const {cameras,origin,observations,joints,scale,foot,perView,count,name}=model.info.gesture
  $('poseTip').textContent=name+'　·　'+studies[key].test
  $('reference').href='index.html#'+key+'/pose'
  const views=$('views')
  views.replaceChildren()
  actionCards.length=0
  for(const [i,cam] of cameras.entries()){
    const [x,y,zoom,yaw,tilt]=cam
    const edge=poseEdges[key]
    // Retain the whole reprojected model, including fabric beyond a gutter.
    const pad=82,x0=edge[i]-pad,w=edge[i+1]-edge[i]+2*pad,h=ref.naturalHeight
    const paper=canvas(w,h),mix=canvas(w,h)
    const ctx=paper.getContext('2d')
    ctx.drawImage(ref,edge[i],0,w-2*pad,h,pad,0,w-2*pad,h)
    const opts={gesture:1,wire:$('poseWire').checked,yaw,tilt,light:yaw-38,
      span:scale*h/zoom,shift:(x0+w/2-x)*scale/zoom,
      center:(foot-origin[1])*scale+(y-h/2)*scale/(zoom*Math.cos(tilt*Math.PI/180))}
    const surface=draw(model,w,h,2,opts)
    const item=make('article','view')
    const control=button(item,i,poseAngles[i]+'　'+(Math.abs(yaw)<.05?0:yaw).toFixed(1)+'°　↗',()=>route('dress',key,yaw,100))
    control.title='在转台上查看动作'
    item.append(paper,mix)
    item.append(make('div','residual',count[i]+' 个点　·　偏差 '+perView[i].toFixed(1)+' px'))
    views.append(item)
    actionCards.push({paper,surface,mix,origin,observations,joints,cam,i,x0})
  }
  doubleExposure()
}
