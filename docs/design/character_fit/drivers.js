'use strict'
;(() => {
  const presets={
    brace:[-72,'看腰腹折叠、臀部轮廓和膝后。','屈膝由 78° 改为 61°，躯干前倾由 24° 改为 20°。'],
    wave:[-10,'看肩峰、腋窝的转折和肘窝。','抬手侧屈肘由 101° 改为 85°，上臂和双腿角度也有调整。'],
    walk:[-42,'看摆臂、髋部和后脚离地的变化。','后脚倾角由 26° 改为 29°。']
  }
  const cells=[...document.querySelectorAll('.paper')]
  const [person,action]=location.hash.slice(1).split('/')
  let key=heroes.includes(person)?person:'quer'
  let pose=Object.hasOwn(presets,action)?action:'brace'
  let playing=false,request=0,direction=-1,timer
  const frames=new Map()
  const press=(group,val)=>document.querySelectorAll('#'+group+' button').forEach(el=>
    el.setAttribute('aria-pressed',el.value===val))
  function render(m,t,yaw,detail,clay,previous,fast){
    const a=previous?DriverStudy.released.deform(m,pose,t,true):DriverStudy.simple.deform(m,pose,t,false)
    const b=BodyMotion.deform(m,pose,t,false),c=BodyMotion.deform(m,pose,t,true)
    const {map}=BodyMotion.bind(m)
    let max=0,sum=0,correction=0
    const left=a||m.xyz
    for(let i=0;i<map.length*3;i+=3){
      if(i&&map[i/3]===map[i/3-1])continue
      sum+=Math.hypot(left[i]-c[i],left[i+1]-c[i+1],left[i+2]-c[i+2])
      const x=b[i]-c[i],y=b[i+1]-c[i+1],z=b[i+2]-c[i+2]
      correction+=Math.hypot(x,y,z)
      max=Math.max(max,x*x+y*y+z*z)
    }
    const pts=m.info.points,r=yaw*Math.PI/180
    const opts={yaw,clay,bodyOnly:true,bodyHair:true,bodyArt:true,layer:4,
      light:yaw-38,sun:25,outline:clay ? .25 : .91,span:2.03,center:.94,
      shift:pose==='brace'?-.16*t*Math.sin(r):0}
    if(detail){
      const upper=pose==='wave'
      opts.span=upper?1.02:1.17
      opts.center=upper?pts.Sternum[2]-.045:pts.Pelvis[2]-.24
      opts.shift+=upper ? .115*Math.cos(r) : 0
    }
    const w=fast?260:500,h=w*1.1|0
    const scale=1000/(1+map[map.length-1])
    return {mean:scale*sum,correction:scale*correction,peak:Math.sqrt(max)*1000,images:[a||m.xyz,b,c].map(v=>
      draw(m,w,h,fast?1:2,{...opts,posedBody:v}))}
  }
  async function update(fast=false){
    const id=++request
    const t=+$('time').value/100,yaw=+$('angle').value
    const previous=$('mode').value==='release',detail=$('crop').value==='detail',clay=$('finish').value==='clay'
    press('people',key)
    press('actions',pose)
    $('leftTitle').textContent=previous?'上一版默认':'简化驱动'
    $('leftSub').textContent=previous?'原动作角度 · 旧版减幅修正':'合并权重 · 分段转动'
    $('note').textContent=previous?'A 使用此前发布的动作和减幅修正。'+presets[pose][2]+'此时 A 与 C 包含动作编排差异。':
      'A、B、C 输入相同角度。A 使用旧版的关节估算和双脚贴地，B、C 只整体调节高度。A 与 B 的差别包括关节位置和落地方式。'
    $('tip').textContent=presets[pose][1]
    $('degrees').textContent=yaw+'°'
    $('percent').textContent=$('time').value+'%'
    document.body.dataset.ready=''
    try{
      if(!models[key])$('status').hidden=false
      await need([key],true)
      if(request!==id)return
      const tag=[key,pose,t,yaw,detail,clay,previous].join('/')
      let frame=fast&&frames.get(tag)
      if(!frame){
        frame=render(models[key],t,yaw,detail,clay,previous,fast)
        if(fast){
          frames.set(tag,frame)
          if(frames.size>32)frames.delete(frames.keys().next().value)
        }
      }
      frame.images.forEach((img,i)=>cells[i].replaceChildren(img))
      $('peak').textContent='A → C　平均 '+frame.mean.toFixed(2)+' mm　 /　 B → C　平均 '+frame.correction.toFixed(2)+' mm，最大 '+frame.peak.toFixed(2)+' mm'
      $('status').hidden=true
      document.body.dataset.ready=key+'-'+pose
      if(playing)timer=setTimeout(tick,78)
    }catch(e){
      $('status').hidden=false
      $('status').textContent='无法读取对照数据。'+e.message
      stop()
      console.error(e)
    }
  }
  function tick(){
    if(!playing)return
    let value=+$('time').value
    if(value>=100)direction=-1
    if(value<=0)direction=1
    $('time').value=Math.round(value/5)*5+direction*5
    update(true)
  }
  function stop(){
    clearTimeout(timer)
    playing=false
    $('play').textContent='播放'
  }
  function choose(){
    stop()
    $('time').value=100
    $('angle').value=presets[pose][0]
    history.replaceState(null,'','#'+key+'/'+pose)
    update()
  }
  $('play').onclick=()=>{
    if(playing){stop();update();return}
    playing=true
    $('play').textContent='暂停'
    tick()
  }
  $('people').onclick=e=>{if(e.target.value){key=e.target.value;stop();history.replaceState(null,'','#'+key+'/'+pose);update()}}
  $('actions').onclick=e=>{if(e.target.value){pose=e.target.value;choose()}}
  for(const el of ['time','angle'])$(el).oninput=()=>{stop();update(true)}
  for(const el of ['mode','finish','crop','time','angle'])$(el).onchange=()=>{stop();update()}
  $('reset').onclick=()=>{
    for(const el of ['mode','finish','crop'])$(el).selectedIndex=0
    choose()
  }
  choose()
})()
