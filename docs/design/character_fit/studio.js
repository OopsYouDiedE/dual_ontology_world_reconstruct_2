'use strict'
const angles=[0,45,90,135,180,-30],labels=['正面','正侧','纯侧','侧后','背面','斜前']
const articleNames={
 head:'无发头部',neck:'颈部',glasses:'眼镜',hair:'发型',limbs:'肢体',hands:'双手',anatomy:'素体',
 feet:'脚型',shoes:'鞋靴',pants:'长裤',tee:'训练上衣',shorts:'训练短裤',shirt:'衬衫',tie:'领带',
 coat:'外套',overalls:'背带裤',belt:'腰带',jacket:'夹克',vest:'背心',towel:'腰巾',culottes:'裙裤',
 scarf:'围巾',stockings:'长袜',cravat:'领结',cape:'短披肩',spats:'鞋罩',happi:'短褂',bag:'斜挎包',
 skirt:'裙子',cap:'制服帽',hat:'礼帽',kimono:'和服',shawl:'披肩',rope:'腰绳',tabi:'足袋',
 puttees:'绑腿',band:'头带',obi:'腰封',eyes:'眼球和虹膜',lids:'上下眼睑',muscles:'眼外肌与眼球'
}
let mode='six',key='detective',style='color',serial=0,lastStage,print=false
const make=(tag,cls,html)=>{
  const el=document.createElement(tag)
  if(cls)el.className=cls
  if(html!==undefined)el.innerHTML=html
  return el
}
const press=(group,value)=>{
  for(const el of $(group).querySelectorAll('button'))
    el.setAttribute('aria-pressed',String(el.value===String(value)))
}
function button(parent,value,text,listener){
  const el=make('button','',text)
  el.value=String(value)
  el.addEventListener('click',listener)
  parent.append(el)
  return el
}
// Registered view. No independent scaling of features, stretching or moving
// model vertices according to the current camera is performed here.
const tiles=[]
function overlay(){
  const amount=+$('alpha').value
  $('percent').textContent=amount+'%'
  tiles.forEach(({paper,gray,source,index,ref,outline})=>{
    const g=paper.getContext('2d'),size=paper.width
    const [axis,top,h]=ref.camera, scale=size/1.25
    const tx=size*.5-axis*scale/h,ty=size*.068-top*scale/h
    g.fillStyle='#fbefdc';g.fillRect(0,0,size,size)
    g.save()
    g.beginPath()
    const rowStart=index>=3?477:0,rowEnd=index>=3?1024:477
    g.rect(tx+(index%3)*512*scale/h,ty+rowStart*scale/h,512*scale/h,(rowEnd-rowStart)*scale/h)
    g.clip()
    g.drawImage(source,tx,ty,1536*scale/h,1024*scale/h)
    g.restore()
    if(amount){
      g.globalAlpha=amount*.01
      g.drawImage(gray,0,0)
      g.globalAlpha=1
    }
    if($('lines').checked){
      g.lineJoin='round';g.lineCap='round'
      for(let edge of [1,2]){
        g.beginPath()
        let open=false
        for(let row of outline){
          if(row[edge]==null){open=false;continue}
          const x=size*.5+row[edge]*scale,y=size*.068+row[0]*scale
          if(open)g.lineTo(x,y);else g.moveTo(x,y)
          open=true
        }
        g.lineWidth=size*.0105;g.strokeStyle='#fff6dfc9';g.stroke()
        g.lineWidth=size*.006;g.strokeStyle='#007875';g.stroke()
      }
    }
  })
}

async function plate(rev) {
  const original=new Image()
  original.src='studies/'+key+'_six.png'
  $('original').href=original.src
  await original.decode()
  if(rev!==serial)return
  const model=models[key],reg=REGISTRATION[key],audit=REPROJECTION[key]
  const grid=$('grid'),w=428
  grid.replaceChildren(make('b','','YAW'))
  tiles.length=0
  const yawList=reg.views.map(v=>v.angle)
  const focus=i=>route('turn',key,yawList[i])
  labels.forEach((label,i)=>button(grid,i,label+'　'+yawList[i]+'°',()=>focus(i)))
  for(const [label,en] of [['六视原画','DRAWING'],['无贴图','SURFACE'],['着色模型','PIGMENT']]){
    grid.append(make('span','',label+'<small>'+en+'</small>'))
    for(const [i,yaw] of yawList.entries()){
      const card=button(grid,i,'',()=>focus(i))
      card.className='card';card.setAttribute('aria-label',label+' · '+labels[i]+'，打开转台')
      const options=headView(model,yaw,false)
      if(en==='DRAWING') {
        const paper=canvas(w,w), gray=draw(model,w,w,2,{...options,clay:true},true)
        tiles.push({paper,gray,source:original,index:i,ref:reg.views[i],outline:audit[i].outline})
        card.append(paper)
      } else if(en==='SURFACE') {
        const cell=canvas(w,w),g=cell.getContext('2d')
        g.fillStyle='#ece8df';g.fillRect(0,0,w,w)
        const form=$('mesh').checked?draw(model,w,w,2,{...options,clay:true,wire:true,opacity:.59},true):tiles[i].gray
        g.drawImage(form,0,0);card.append(cell)
      } else card.append(draw(model,w,w,2,{...options,outline:.6}))
    }
  }
  grid.append(make('span','','轮廓偏差'))
  audit.forEach(v=>{
    const n=make('span','error',v.mae.toFixed(2)+'%')
    n.title='90 分位数 '+v.p90.toFixed(2)+'%　·　有效轮廓样本 '+v.count
    grid.append(n)
  })
  overlay()
}

function references(){
  const on=mode==='turn'&&$('compare').checked
  $('decks').classList.toggle('compare',on)
  for(const id of ['modelFace','wardrobeFace','faceTitle','registrationNote'])$(id).hidden=!on
  if(!on)return
  const hair=$('hair').checked
  function frame(name,url,[x,eye,chin]){
    const img=$(name).querySelector('img'),zoom=31.8/(chin-eye)
    img.onload=()=>img.style.width=(img.naturalWidth*zoom)+'%'
    // The assembly has very little gutter between two adjacent hair
    // silhouettes. Clip the neighbour at the gap on the drawing itself.
    if(name==='modelFace'){
      const [left,right]=({detective:[0,450],hale:[450,880],quer:[880,1334],lucian:[1334,1774]})[key]
      img.style.clipPath='inset(0 '+((1774-right)*100/1774)+'% 0 '+(left*100/1774)+'%)'
    }
    img.style.left=(50-x*zoom)+'%'
    img.style.top=(53.9-eye*zoom)+'%'
    if(img.getAttribute('src')!==url)img.src=url
    if(img.complete&&img.naturalWidth)img.onload()
  }
  frame('wardrobeFace','plates/'+key+'.png',portraitMarks[key][0])
  frame('modelFace','studies/assembly.png',portraitMarks[key][hair?2:1])
  $('modelFace').querySelector('figcaption').textContent=hair?'头部设定　·　合装':'头部设定　·　无发'
}

function bodyOnly(){
  return mode!=='turn'&&!(mode==='group'&&$('head').checked)&&
    (mode==='dress'&&$('part').value?$('part').value==='anatomy':$('layer').value==='4')
}
function stage(quick=false){
  if(mode==='six'||mode==='pose')return
  const panel=$('stage'),yaw=+$('yaw').value,tilt=+$('tilt').value
  const names=mode==='group'?heroes:[key]
  const head=mode==='turn'||(mode==='group'&&$('head').checked)
  const hair=$('hair').checked
  const cols=names.length
  const space=panel.getBoundingClientRect()
  const detail=!head&&!(mode==='dress'&&$('part').value)&&$('detail').value
  const ratio=mode==='group'?(head||detail?1:.546):1
  const dress=$('optDress').hidden?0:+$('dress').value/100
  const gesture=head||dress?0:+$('gesture').value/100
  $('amount').textContent=(dress?0:$('gesture').value)+'%'
  $('wearPct').textContent=Math.round(dress*100)+'%'
  $('gesture').disabled=!!dress
  $('ease').disabled=$('press').disabled=!!dress
  const h=Math.max(50,Math.min(space.height-2,(space.width-2)/(cols*ratio)))
  const scale=quick?.68:Math.min(1.8,Math.max(1.25,devicePixelRatio))
  const sh=Math.round(h*scale),sw=Math.round(sh*ratio)
  const sheet=canvas(sw*cols,sh)
  const ctx=sheet.getContext('2d')
  const readings=[]
  for(const [i,k] of names.entries()){
    const model=models[k]
    if(!model)return
    const opts={yaw,tilt,texture:style==='color',clay:style==='clay',shadow:!quick&&style!=='clay',
                layer:+$('layer').value,press:+$('press').value/100,ease:+$('ease').value/100,
                light:yaw-38,proof:style==='plain',gesture,folds:$('folds').checked,wire:$('wire').checked,opacity:.63}
    if(style==='strain')Object.assign(opts,{strain:true,shadow:false,outline:0,
      onStrain:ratio=>readings.push(CAST.find(p=>p.key===k).name+' '+(ratio===null?'无布面':(100*ratio).toFixed(1)+'%'))})
    if(bodyOnly()){
      opts.bodyOnly=true
      opts.bodyHair=$('bodyHair').checked
      opts.bodyArt=true
      opts.press=opts.ease=0
      const body=heroes.includes(k)&&$('anatomy').checked?BodyMotion.calibrated(model,anatomyRig):model
      if(heroes.includes(k))opts.posedBody=BodyMotion.deform(body,$('motion').value,gesture,$('correct').checked)
      if(heroes.includes(k)&&$('rig').checked)opts.rig=BodyMotion.skeleton(body,$('motion').value,gesture)
      if(opts.bodyArt)Object.assign(opts,{sun:35,light:Ink.studyLight(yaw)})
    }
    if(!$('optStitches').hidden)opts.stitches=$('stitches').checked
    if(dress)Object.assign(opts,{dress,press:0,ease:0})
    if(head) {
      Object.assign(opts,headView(model,yaw,hair,$('neck').checked))
      if(mode==='turn'&&$('compare').checked){
        const {Eye,Chin}=model.info.points
        opts.span=(Eye[2]-Chin[2])/.318
        opts.center=Eye[2]+opts.span*.039
      }
      if(!opts.clay)opts.outline=.6
      const axis=(model.info.points.Scalp||model.info.points.Crown)[1]
      opts.center+=axis*Math.cos(yaw*Math.PI/180)*Math.tan(tilt*Math.PI/180)
    } else if(mode==='dress'&&$('part').value) {
      const id=$('part').value
      opts.isolate=({muscles:['muscles','eyes'],head:['head','eyes','lids'],
        anatomy:['head','neck','limbs','feet','hands','eyes','lids','anatomy']})[id]||[id]
      opts.autoFit=true
    } else if(detail){
      const {Sternum,Pelvis}=model.info.points
      opts.span=detail==='yoke'?.79:.72
      opts.center=detail==='yoke'?Sternum[2]-.102:Pelvis[2]+.04
    } else if(mode==='dress' && tilt!==0) opts.autoFit=true
    else if(mode==='group'&&tilt!==0) opts.span=tilt===45&&yaw===45&&!gesture?1.76:2.07
    if(opts.posedBody&&!detail&&!opts.autoFit){
      // Recenter the forward reach so both hands remain visible in profile.
      if($('motion').value==='brace')opts.shift=-.23*gesture*Math.sin(yaw*Math.PI/180)
      opts.span=Math.max(2.04,opts.span||0)
    }
    ctx.drawImage(draw(model,sw,sh,quick||sh>1500?1:2,opts),i*sw,0)
  }
  $('strainReadout').textContent=readings.join('　·　')
  sheet.style.width=(h*ratio*cols)+'px'
  sheet.style.height=h+'px'
  panel.replaceChildren(sheet)
  lastStage=sheet
  $('degree').textContent=yaw+'°'
  $('pitch').textContent=tilt+'°'
  const down=yaw===45&&tilt===45
  $('highNote').hidden=!down
  press('angles',down?'down':tilt===0?yaw:null)
  if(!quick&&mode!=='turn'){
    const suffix=down?'down':tilt||''
    const view=[mode,key,yaw,+$('gesture').value,suffix,$('layer').value,$('detail').value,style]
    const seams=!$('optStitches').hidden&&$('stitches').checked
    if((mode==='dress'&&$('part').value)||seams)view.push(mode==='dress'?$('part').value:'')
    if(seams||dress)view.push(seams?'seams':'',Math.round(100*dress))
    if(bodyOnly()){
      view[9]=$('bodyHair').checked?'hair':'bare'
      view[10]=$('motion').value
      if(!$('optCorrect').hidden&&!$('correct').checked)view[11]='off'
      if(!$('optRig').hidden&&$('rig').checked)view[12]='rig'
      if(!$('optAnatomy').hidden&&!$('anatomy').checked)view[13]='original'
    }
    const link='#'+view.join('/')
    if(location.hash!==link)history.replaceState(null,'',link)
  }
}

let raf=0,timer=0
function schedule(quick){
  clearTimeout(timer)
  cancelAnimationFrame(raf)
  raf=requestAnimationFrame(()=>stage(quick))
  if(quick)timer=setTimeout(()=>stage(false),165)
}
function options(){
  const dress=mode==='dress',group=mode==='group',head=mode==='turn'||(group&&$('head').checked)
  const base=bodyOnly()
  const wear=dress&&models[key].info.dress?.[$('part').value]
  $('optDress').hidden=!wear
  $('optStitches').hidden=base||head
  $('dressLabel').textContent=wear==='stretch'?'拉伸领口':'解开门襟'
  $('bodyNote').hidden=!base
  const articulated=base&&(group||heroes.includes(key))
  $('anatomyLink').hidden=$('optAnatomy').hidden=$('optRig').hidden=$('optCorrect').hidden=!articulated
  $('correctNote').textContent=articulated?
    ($('correct').checked?'完整蒙皮 · 110 个骨骼通道 · 姿势修正开启':'完整蒙皮 · 110 个骨骼通道 · 固定 A 姿修正量'):''
  if(articulated&&$('rig').checked)$('correctNote').textContent+='　青色为关节，橙色为扭转骨骼。'
  $('strain').hidden=head||base||(dress&&!!$('part').value&&
    !models[key].batches.some(g=>g.piece===$('part').value&&g.kind==='cloth'))
  if($('strain').hidden&&style==='strain')style='clay'
  $('strainNote').hidden=style!=='strain'
  for(const [id,show] of Object.entries({BodyHair:base,Motion:base&&(group||heroes.includes(key)),Compare:mode==='turn',Hair:head,Head:group,Neck:head,Layer:!head,Part:dress,Detail:!head&&!(dress&&$('part').value),
                                        Gesture:!head&&(group||heroes.includes(key)),
                                        Folds:!head&&!base&&style==='color'&&(group||heroes.includes(key)),Ease:!head&&!base,Press:!head&&!base})) $('opt'+id).hidden=!show
  $('layer').disabled=dress&&!!$('part').value
  press('portrayal',style)
  references()
}
function choosePart(){
  const choices=[...new Set(models[key].batches.map(g=>g.piece).filter(k=>k&&!k.startsWith('_')))]
  $('part').replaceChildren(new Option('整身合装',''))
  for(const k of choices)$('part').append(new Option(articleNames[k]||k,k))
}

function route(view,person,angle=0,amount) {
  const match=view==='turn'&&mode==='turn'&&$('compare').checked
  const path='#'+[view,person,angle].join('/')+(match?'/0/'+($('hair').checked?'match':'bald'):amount===undefined?'':'/'+amount)
  if(location.hash!==path)location.hash=path
  else navigate()
}
async function navigate(){
  const rev=++serial
  const [view,person,angle,amount,match,layer,detail,paint,piece,seams,wear,correction,rig,anatomy]=location.hash.slice(1).split('/')
  $('stitches').checked=seams==='seams'
  $('dress').value=+wear||0
  delete document.documentElement.dataset.ready
  print=view==='print'
  document.body.classList.toggle('print',print)
  mode=['turn','dress','group','pose'].includes(view)?view:'six'
  key=CAST.some(p=>p.key===person)&&(mode==='dress'||heroes.includes(person))?person:heroes[0]
  const p=CAST.find(p=>p.key===key)
  $('yaw').value=Number.isFinite(+angle)?+angle:0
  $('tilt').value=match==='down'?45:Number.isFinite(+match)?+match:0
  $('alpha').value=$('onion').value=0
  $('gesture').value=amount??(mode==='group'?100:0)
  $('back').href='index.html#'+key+(mode==='pose'?'/pose':mode==='dress'&&heroes.includes(key)?'/wardrobe':'')
  $('poseLines').checked=$('poseWire').checked=$('wire').checked=false
  $('part').value=''
  $('layer').value=['1','2','3','4'].includes(layer)?layer:'1'
  $('detail').value=['yoke','hip'].includes(detail)?detail:''
  $('ease').value=$('press').value=0
  $('neck').checked=true
  $('compare').checked=mode==='turn'&&['match','bald'].includes(match)
  $('rig').checked=rig==='rig'
  $('anatomy').checked=anatomy!=='original'
  $('correct').checked=correction!=='off'
  $('bodyHair').checked=seams!=='bare'
  $('motion').value=Object.hasOwn(BodyMotion.poses,wear)?wear:'signature'
  $('hair').checked=mode==='turn'&&match==='match'
  $('head').checked=false
  $('folds').checked=true
  style=['clay','plain','strain'].includes(paint)?paint:'color'
  $('code').textContent=mode==='group'?'COMPANY　/　04':'PLATE　0'+(CAST.indexOf(p)+1)+'　 /　0'+(mode==='dress'?9:4)
  $('name').innerHTML=mode==='group'?'四人同框 <small>Company</small>':p.name+'　·　'+({six:'无发头部',turn:'头部转台',dress:'衣层与分件',pose:'动作对照'})[mode]+'<small>'+p.role+'</small>'
  $('cast').replaceChildren()
  $('cast').hidden=mode==='group'
  for(const who of CAST.slice(0,mode==='dress'?9:4))
    button($('cast'),who.key,who.name,()=>{
      if(mode==='dress')location.hash=location.hash.replace('#dress/'+key+'/','#dress/'+who.key+'/')
      else route(mode,who.key,+$('yaw').value)
    })
  press('cast',key);press('modes',mode)
  $('status').hidden=false
  $('audit').hidden=$('studio').hidden=$('actions').hidden=true
  tiles.length=actionCards.length=0
  $('status').textContent='正在加载本地模型…'
  try{
    await need(mode==='group'?heroes:[key],mode!=='six')
    if(rev!==serial)return
    if(mode==='six'){
      await plate(rev)
      if(rev!==serial)return
      $('audit').hidden=false
    }else if(mode==='pose'){
      await showPose(rev)
      if(rev!==serial)return
      $('actions').hidden=false
    }else{
      $('studio').hidden=false
      if(mode==='dress'){
        choosePart()
        if(piece&&Array.from($('part').options).some(o=>o.value===piece))$('part').value=piece
      }
      options();stage()
    }
    $('status').hidden=true
    document.documentElement.dataset.ready=mode+'-'+key
  }catch(e){
    $('status').textContent='无法载入。请用近期版本的桌面浏览器打开完整目录。 '+e.message
    console.error(e)
  }
}
for(const el of $('modes').children)el.onclick=()=>route(el.value,key)
for(const el of $('portrayal').children)el.onclick=()=>{style=el.value;options();schedule(false)}
for(const [i,name] of labels.entries())button($('angles'),angles[i],name,()=>{
  $('yaw').value=angles[i];$('tilt').value=0;schedule(false)
})
button($('angles'),'down','斜俯 45° × 45°',()=>{
  $('yaw').value=45;$('tilt').value=45;schedule(false)
}).title='水平旋转 45°，从上方俯看 45°'
for(const id of ['alpha','lines'])$(id).oninput=overlay
$('mesh').onchange=()=>plate(++serial)
$('onion').oninput=$('poseLines').onchange=doubleExposure
$('poseWire').onchange=()=>showPose(++serial)
for(const id of ['ease','press','yaw','tilt','gesture','dress'])$(id).oninput=()=>schedule(true)
for(const id of ['layer','detail','part','head','hair','motion','bodyHair','correct','rig','anatomy','neck','wire','folds','compare','stitches'])$(id).onchange=()=>{
  if(id==='part')$('dress').value=0
  if(id==='motion')$('gesture').value=100
  if(mode==='turn'&&(id==='compare'||id==='hair')){
    const extra=$('compare').checked?'/0/'+($('hair').checked?'match':'bald'):''
    history.replaceState(null,'','#turn/'+key+'/'+$('yaw').value+extra)
  }
  options();schedule(false)
}
$('reset').onclick=()=>route(mode,key)
$('download').onclick=()=>{
  if(!lastStage)return
  const a=make('a')
  a.download=(mode==='group'?'company':key)+'-yaw'+$('yaw').value+'-down'+$('tilt').value+'.png'
  a.href=lastStage.toDataURL()
  a.click()
}
let drag
$('stage').onpointerdown=e=>{
  $('stage').setPointerCapture(e.pointerId)
  drag=[e.clientX,e.clientY,+$('yaw').value,+$('tilt').value]
}
$('stage').onpointermove=e=>{
  if(!drag)return
  $('yaw').value=Math.round((drag[2]+(e.clientX-drag[0])*.48+540)%360-180)
  $('tilt').value=Math.round(drag[3]+(e.clientY-drag[1])*.34)
  schedule(true)
}
$('stage').onlostpointercapture=()=>{drag=null;schedule(false)}
$('stage').onkeydown=e=>{
  const arrows={ArrowLeft:['yaw',-5],ArrowRight:['yaw',5],ArrowUp:['tilt',5],ArrowDown:['tilt',-5]}
  if(arrows[e.key]){
    const [id,amount]=arrows[e.key]
    $(id).value=+$(id).value+amount
    schedule(true);e.preventDefault()
  }
}
window.addEventListener('hashchange',navigate)
window.addEventListener('resize',()=>{if(!$('studio').hidden)schedule(false)})
navigate()
