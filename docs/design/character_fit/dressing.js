'use strict'
const actors=['侦探','Hale','雀儿','诗人 Lucian']
const [look,steps,angle,actor]=location.hash.slice(1).split('/')
const clamp=(v,n)=>Math.min(n,Math.max(0,Math.round(+v)||0))
let training=look==='training',active=heroes.indexOf(actor),ready=false,timer,frame
const order=i=>training?Outfit.training:Outfit.orders[heroes[i]]
const limit=i=>i<0?Math.max(...heroes.map((_,j)=>order(j).length)):order(i).length
const values=(steps||'1').split(',')
let counts=heroes.map((_,i)=>clamp(values[i]??values[0],limit(i)))
const step=()=>active<0?Math.max(...counts):counts[active]
$('yaw').value=Number(angle)||0
const cache=[]
const pressed=(button,on)=>button.setAttribute('aria-pressed',String(on))
function button(el,text,fn){
  const b=document.createElement('button')
  b.textContent=text
  b.onclick=fn
  el.append(b)
  return b
}
function stop(){
  clearTimeout(timer);timer=null
  $('play').textContent='依次播放'
}
function setStep(n,who=active,play=false){
  if(!play)stop()
  active=who
  counts=counts.map((v,i)=>active===-1||i===active?clamp(n,limit(i)):v)
  display()
}
function routes(){
  $('routes').replaceChildren()
  $('legends').replaceChildren()
  heroes.forEach((key,i)=>{
    const select=()=>setStep(counts[i],i)
    button($('legends'),actors[i],select)
    const row=document.createElement('div')
    row.className='line'
    button(row,actors[i],select).className='actor'
    for(const [j,item] of [null,...order(i)].entries()){
      const b=button(row,Outfit.title(key,item),()=>setStep(j,i))
      b.setAttribute('aria-label',actors[i]+' · '+b.textContent)
    }
    $('routes').append(row)
  })
}
function display(quick=false){
  if(!ready)return
  const yaw=+$('yaw').value,idx=step(),end=limit(active)
  const hash=[training?'training':'daily',counts.join(','),yaw,heroes[active]||'all'].join('/')
  history.replaceState(null,'','#'+hash)
  $('angle').textContent=yaw+'°'
  $('status').textContent=active<0?'':'单独调整 · '+actors[active]
  $('progress').textContent=idx+' / '+end
  $('prev').disabled=idx===0
  $('next').disabled=idx===end
  pressed($('group'),active<0)
  for(const b of $('looks').children)pressed(b,(b.value==='training')===training)
  for(const b of $('directions').querySelectorAll('button'))pressed(b,+b.value===yaw)
  const clay=$('clay').checked,wire=$('wire').checked,stitches=$('seams').checked,solo=$('solo').checked
  const canvas=$('view'),ctx=canvas.getContext('2d'),w=canvas.width/4,h=canvas.height
  for(const [i,key] of heroes.entries()){
    const pieces=order(i).slice(0,counts[i]),latest=pieces.at(-1)
    const row=$('routes').children[i],label=$('legends').children[i]
    label.innerHTML=actors[i]+'<b>'+Outfit.title(key,latest)+'</b>'
    pressed(label,active===i)
    for(const [j,b] of Array.from(row.children).entries()){
      pressed(b,j?j===counts[i]+1:active===i)
      if(j)b.className=j<=counts[i]?'done':''
    }
    const token=[key,pieces,yaw,clay,wire,stitches,solo,$('unbutton').checked,$('raise').checked,$('noButtons').checked,quick].join('|')
    if(cache[i]===token)continue
    const {model,options}=Outfit.outfit(models[key],pieces)
    if($('raise').checked&&model.raised)options.posedBody=model.raised
    if(key==='detective'){
      $('unbutton').disabled=!pieces.includes('shirt')||pieces.includes('tie')
      if(!$('unbutton').disabled&&$('unbutton').checked)
        options.posedBody=Fastenings.unbutton(model,options.posedBody)
    }
    if(key==='detective'&&$('noButtons').checked)
      model.batches=model.batches.filter(g=>!['button','sleeveButton'].includes(g.part))
    if(solo&&latest){
      model.batches=model.batches.filter(g=>g.piece===latest)
      options.autoFit=true
    }
    const scale=quick?.5:1
    const cell=draw(model,w*scale,h*scale,quick?1:2,{...options,yaw,light:Ink.studyLight(yaw),sun:35,
      wire,clay,stitches,opacity:.54,span:2.04,center:.945,shadow:!quick&&!clay})
    ctx.drawImage(cell,w*i,0,w,h)
    cache[i]=token
  }
  document.body.dataset.ready=quick?'':hash
}
function preview(quick){
  cancelAnimationFrame(frame)
  frame=requestAnimationFrame(()=>display(quick))
}
async function start(){
  for(const b of document.querySelectorAll('button,input'))b.disabled=true
  try{
    await need(heroes,true)
    await Promise.all(heroes.map(async key=>{
      const data=dressClearance[key]
      Outfit.adjust(models[key],{base:await inflate(data.base),pressed:await inflate(data.pressed),
        loose:await inflate(data.loose),omit:data.omit,feet:data.feet})
    }))
    for(const b of document.querySelectorAll('button,input'))b.disabled=false
    routes()
    ready=true
    display()
  }catch(e){$('status').textContent=e.message;throw e}
}
for(const b of $('looks').children)b.onclick=()=>{
  if(training===(b.value==='training'))return
  training=!training
  routes()
  setStep(1,-1)
}
for(const b of $('directions').querySelectorAll('button'))b.onclick=()=>{
  $('yaw').value=b.value;display()
}
$('group').onclick=()=>setStep(step(),-1)
$('start').onclick=()=>setStep(0)
$('end').onclick=()=>setStep(limit(active))
$('prev').onclick=()=>setStep(step()-1)
$('next').onclick=()=>setStep(step()+1)
$('play').onclick=()=>{
  if(timer){stop();return}
  $('play').textContent='暂停'
  const tick=()=>{
    if(step()===limit(active)){stop();return}
    setStep(step()+1,active,true)
    if(step()===limit(active))stop()
    else timer=setTimeout(tick,1250)
  }
  setStep(0,active,true)
  timer=setTimeout(tick,1100)
}
$('yaw').oninput=()=>preview(true)
$('yaw').onchange=()=>preview(false)
for(const id of ['wire','clay','seams','solo','noButtons','raise','unbutton'])$(id).onchange=()=>display()
$('save').onclick=()=>{
  display()
  const a=document.createElement('a')
  a.href=$('view').toDataURL()
  a.download='四人试衣-'+(training?'训练服':'出场服')+'-'+counts.join('')+'-'+$('yaw').value+'.png'
  a.click()
}
let drag
$('view').onpointerdown=e=>{
  if(!ready)return
  stop()
  drag=[e.clientX,+$('yaw').value]
  $('view').setPointerCapture(e.pointerId)
}
$('view').onpointermove=e=>{
  if(!drag)return
  const a=drag[1]+(e.clientX-drag[0])*.5
  $('yaw').value=((a+180)%360+360)%360-180
  preview(true)
}
$('view').onlostpointercapture=()=>{drag=null;preview(false)}
document.addEventListener('keydown',e=>{
  if(!ready||e.target.type==='range'||e.altKey||e.ctrlKey||e.metaKey)return
  if(e.key==='ArrowRight'||e.key==='ArrowLeft'){
    e.preventDefault();setStep(step()+(e.key==='ArrowRight'?1:-1))
  }
})
start()
