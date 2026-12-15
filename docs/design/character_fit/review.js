/* One source for the offline review, the print edition and the contact sheets.
   All comparisons pair a crop of a source drawing with an independent render. */
'use strict'
const book=[], pool={}, primary=CAST.slice(0,4), ev=EVIDENCE
const average=a=>a.reduce((s,v)=>s+v,0)/a.length
const percent=v=>(100*v).toFixed(1)+'%'
const pageNo=i=>String(i+1).padStart(2,'0')
const add=(id,group,title,lead,content,source)=>book.push({id,group,title,lead,content,source})
const elem=(tag,cls,txt='')=>{
  const x=document.createElement(tag);x.className=cls;x.innerHTML=txt;return x
}
function photo(file){
  if(!pool[file]){
    const im=new Image()
    im.src=file
    pool[file]=im.decode().then(()=>im)
  }
  return pool[file]
}
function crop(im,x,y,w,h,limits=[0,im.width],size=1){
  const q=canvas(Math.round(w*size),Math.round(h*size)),g=q.getContext('2d')
  g.fillStyle='#fae6c7';g.fillRect(0,0,q.width,q.height)
  g.scale(size,size);g.beginPath();g.rect(limits[0]-x,(limits[2]??0)-y,limits[1]-limits[0],(limits[3]??im.height)-(limits[2]??0));g.clip()
  g.drawImage(im,-x,-y)
  return q
}
const notes=[
  '眼镜、偏分和下颌线已恢复。大衣比原稿偏蓝，肩角也更柔和。',
  '胸袋、翻袖和腰巾的位置接近。腰巾垂坠和靴筒折角仍有差别。',
  '保留双尾围巾和独立裤管。裙裤的浅色三角按光影处理，卷发比画稿深。',
  '短披肩、领结和鞋罩已分开。衣尾弧度与发卷的轻薄感仍有差距。'
]
const poseNotes=[
  '以人物左腿跨阶为准。正面接近，斜前的抬腿位置和前襟偏差更明显。',
  '掌心朝上，双肘贴身。卷袖还略厚，纯侧的腕点偏差最大。',
  '保留正面步态。侧后原稿的摆臂左右有冲突，围巾和裙裤也有偏差。',
  '手掌压在胸前，短披肩随肩抬起。纯侧的手臂与衣襟重叠仍有差别。'
]
const dressing=['完整造型','内搭','训练服','肌群人台']
const titles=['侦探','Hale · 机械师','Quer · 盗贼','Lucian · 诗人']
const figures='正面取自四层原稿。每组按相同身高标尺放置，保留原图宽高比。交并比只衡量轮廓重叠。'
const getStudy=k=>FIT_MOTION[k]
async function still(c,layer=1,angle=0){
  await need([c.key],true)
  const side=angle!==0
  const src=await photo('plates/'+(side?'turn_'+c.pair:c.key)+'.png')
  const x=side?c.side[angle===90?0:1]:c.front[layer-1]
  const from=side?c.side[2]:0,to=side?c.side[3]:c.foot
  const f=side?(c.foot-(c.hat||c.top))/(to-from):1
  const w=side?512:426,h=887
  const a=canvas(w,h),g=a.getContext('2d')
  g.fillStyle='#fae6c7';g.fillRect(0,0,w,h)
  g.translate(w/2,c.foot);g.scale(f,f)
  const slice=side?201:Math.min(212,...c.front.slice(1).map((k,j)=>(k-c.front[j])/2))
  g.drawImage(src,x-slice,0,slice*2,src.height,-slice,-to,slice*2,src.height)
  const m=c.height/1000/(c.foot-c.top)
  const b=draw(models[c.key],w,h,2,{layer,yaw:angle,light:angle-38,span:h*m,center:(c.foot-h/2)*m})
  return [a,b]
}
async function action(c,i){
  await need([c.key],true)
  const im=await photo('studies/'+c.key+'_pose.png'),h=im.height
  const {cameras,scale,origin,foot}=models[c.key].info.gesture
  const [x,y,zoom,yaw,tilt]=cameras[i]
  const edge=poseEdges[c.key],left=edge[i],right=edge[i+1],w=right-left+40
  return [crop(im,left-20,0,w,h,[left,right]),
    draw(models[c.key],w,h,2,{gesture:1,yaw,tilt,light:yaw-38,span:scale*h/zoom,
      shift:(left-20+w/2-x)*scale/zoom,
      center:(foot-origin[1])*scale+(y-h/2)*scale/(zoom*Math.cos(tilt*Math.PI/180))})]
}
function board(type,count){
  const el=elem('div','board '+type)
  el.style.setProperty('--n',count)
  return el
}
function pair(target,heading,number,images,description,labels=['原画','三维模型']){
  const card=elem('div','card','<div class="cap">'+heading+'<b>'+number+'</b></div><div class="tag"><span>'+labels[0]+'</span><span class="model">'+labels[1]+'</span></div>')
  const area=elem('div','pair');area.append(...images);card.append(area)
  if(description)card.append(elem('div','info',description))
  target.append(card)
}
for(const moving of [false,true]){
  add(moving?'actions':'cast','人物总览',moving?'四个动作与原画正面对照':'四位主角与原画正面对照',
    moving?'四人各有一组独立动作。每组从四张原画估计同一姿势，右上数值为正面这一格的轮廓交并比。':
    '长衣版侦探已替换游戏中的旧外观。其余三位保留为独立的制作样本。每组左边是原画，右边是正交渲染。',
    async()=>{
      const grid=board('tall',4)
      for(const [i,c] of primary.entries()){
        pair(grid,titles[i],moving?percent(getStudy(c.key)[0]):MEASUREMENTS[c.key][1][0]+'%',
          moving?await action(c,0):await still(c),moving?poseNotes[i]:notes[i])
      }
      return grid
    },moving?'参照四人各自动作原画的第一格。后续逐人列出正面、斜前、纯侧和侧后。':figures)
}
for(const hair of [true,false]){
  add(hair?'faces':'bald','面部核对',hair?'发型、镜框和下颌':'移除头发后检查五官与颅形',
    hair?'上排是分件合装的正面设定，下排是同一人物的网格渲染。各栏以眼线和颏底等比对齐。':
    '上排取自无发头部设定，下排关闭头发与眼镜。眼睑和眼球独立建模，颈部沿用整身网格。',
    async()=>{
      const grid=board('face',4),im=await photo('studies/assembly.png')
      await need(heroes,true)
      for(const [i,c] of primary.entries()){
        const [x,y,bottom]=portraitMarks[c.key][hair?2:1],w=(bottom-y)/.285
        const boundaries=[0,450,880,1334,1774]
        const source=crop(im,x-w/2,y-w*.534,w,w,[boundaries[i],boundaries[i+1],hair?395:0,hair?im.height:395],2)
        const m=models[c.key],{Eye,Chin}=m.info.points,span=(Eye[2]-Chin[2])/.285
        const model=draw(m,640,640,2,{...headView(m,0,hair),center:Eye[2]+.034*span,span,outline:.68})
        const slot=elem('div','card','<div class="cap">'+titles[i]+'</div>')
        slot.append(source,elem('div','tag','<span class="model">三维模型</span>'),model);grid.append(slot)
      }
      return grid
    },'侦探采用长衣版设定。耳内细线、眉眼神态和侧面鼻唇仍有偏差。正面相似程度需要结合侧面判断。')
}
for(const [key,title,lead,names] of [
  ['layers','侦探在游戏里的三套衣服','同一具骨架和同一待机帧。默认穿长呢衣，按 O 依次切到训练服、衬衣，再回到长呢衣。',['长呢衣 · 默认','衬衣与西裤','训练服','长呢衣 · 背面']],
  ['heads','侦探在游戏里的脸','游戏待机姿势略低头。眉眼、细框眼镜、偏分与耳廓均来自最新模型，脸部没有叠加屏幕肖像。',['正面','斜前','纯侧','侧后']],
  ['actions','侦探在控制器动作中的表现','行走、奔跑时大衣按腿部权重打开。深蹲时衣料仍有堆积，手臂靠近身体时可能穿插。',['行走','奔跑','交互','蹲伏']]
]){
  add('game-'+key,'Godot 4.8 实机',title,lead,async()=>{
    const q=elem('div','gameNames',names.map(s=>'<span>'+s+'</span>').join(''))
    const out=(await photo('evidence/player-'+key+'.png')).cloneNode()
    out.className='game';await out.decode()
    return [q,out]
  },'Godot Forward+ 直接加载玩家皮肤和原有动画。正交镜头，取动作时长的 31% 处。游戏骨架与制作台 A 姿不同。')
}
for(const [i,c] of CAST.entries()){
  const k=c.key,name=titles[i]||c.name,hero=i<4
  const info=hero?'原画和模型沿用同一角色标尺。肌群人台用于核对结构，游戏中不提供这一层。':'本组为造型与服装样本。配角没有单独的头部六视图，面部细节和眼部尚未按主角标准制作。'
  add(k+'-layers','四层换装',name+'的服装层次',info,async()=>{
    const grid=board('tall',4)
    for(let l=1;l<=4;l++)
      pair(grid,dressing[l-1],MEASUREMENTS[k][l][0]+'%',await still(c,l),l===4?'同一 SOMA-X 素体，用于检查肩、腰、膝的连续性。模型没有复刻原画上的肌群线。':c.layers[l-1])
    return grid
  },figures)
  add(k+'-turn','装束与剪影',name+'的正面、侧面与背面','侧面原稿手臂自然下垂，模型保持低 A 姿。先比较头颈、衣长和脚踝，再看袖口与背部结构。',async()=>{
    const grid=board('detail',3)
    for(const [idx,angle] of [0,90,180].entries())
      pair(grid,['正面','纯侧','背面'][idx],angle+'°',await still(c,1,angle),[hero?notes[i]:c.layers[0],'侧向厚度来自正侧背设定，手臂和手掌不能与垂臂原稿逐点重合。',hero?studies[k].detail:'背面按成衣设定检查外套边缘、肩线、腰带和鞋跟的位置。'][idx])
    return grid
  },'正面取自本角色的成衣栏。侧面与背面使用配对侧背原画，按脚底和发顶或帽顶对齐。')
  if(hero)add(k+'-pose','四视动作',name+'　/　'+studies[k].pose,
    '四角平均交并比 '+percent(average(getStudy(k)))+'。'+studies[k].test,async()=>{
      const grid=board('tall',4)
      for(let j=0;j<4;j++){
        const images=await action(c,j),g=models[k].info.gesture
        pair(grid,poseAngles[j],percent(getStudy(k)[j]),images,
          '偏航 '+g.cameras[j][3].toFixed(1).replace(/^-0\.0$/,'0.0')+'°　俯仰 '+g.cameras[j][4].toFixed(1)+'°<br>'+g.count[j]+' 个标记点<br>平均偏差 '+g.perView[j].toFixed(1)+' 原图像素')
      }
      return grid
    },poseNotes[i]+'　轮廓交并比和关节偏差为不同指标。')
}
// Equal-camera comparisons. Keep the source-free clay view next to the
// painted mesh and give the high-angle illustration its own provenance.
add('eyes','局部校准','Lucian 的眼睑与视线','上排是调整前的模型，下排是本次调整。头高统一，保持眉弓和眼角位置，增加上下眼睑的间距，调整虹膜与上睑墨线。',async()=>{
  await need(['lucian'],true)
  const before=await photo('evidence/lucian-before.png')
  const m=models.lucian,grid=board('face',4)
  portraitChecks(m).forEach((opt,i)=>{
    const card=elem('div','card','<div class="cap">'+['正面合装','正面眼部','斜前 36°','灰模 61°'][i]+'</div>')
    card.append(crop(before,i*640,0,640,640),elem('div','tag','<span class="model">校准后</span>'),draw(m,640,640,2,opt))
    grid.append(card)
  })
  return grid
},'按同一对原生眼睑顶点的垂直距离测量，开合从 7.73 mm 增至 11.44 mm。数值只代表这一截面。')

add('ears','局部校准','耳轮、耳甲和耳垂','上排用灰模看耳轮的卷边和耳甲腔深浅，下排查看同视角的 UV。关闭头发和镜腿，避免遮挡。',async()=>{
  await need(heroes,true)
  const grid=board('face',4)
  for(const [i,k] of heroes.entries()){
    const m=models[k],{Eye,Chin,Scalp}=m.info.points,h=Scalp[2]-Chin[2]
    const card=elem('div','card','<div class="cap">'+titles[i]+'</div>')
    const opts={yaw:90,light:52,span:h*.46,center:Eye[2]-.09*h,shift:Scalp[1]+h*.079,
                isolate:['head','neck'],outline:.56}
    card.append(draw(m,640,640,2,{...opts,clay:true,outline:0}),elem('div','tag','<span class="model">耳部着色</span>'),draw(m,640,640,2,opts))
    grid.append(card)
  }
  return grid
},'耳朵与头部沿用 SOMA-X 原始拓扑。轮廓线落在耳轮与耳甲的局部坐标上，耳背不重复正面墨线。')

add('down45','双轴俯视','水平绕转 45°，从上方俯看 45°','左栏是四人俯视补图，右栏是正交相机输出。低 A 姿下检查头顶、肩线、衣片重叠和足尖。原有的水平正侧、斜前视图仍单独保留。',async()=>{
  await need(heroes,true)
  const grid=board('tall',4),im=await photo('studies/company_down45.png')
  const edges=[0,452,885,1309,im.width]
  const remarks=['看左肩袖山与翻领的转折。双手与衣摆在俯视时会相互遮挡。','背带和腰巾维持独立层次。卷袖在肘弯处仍较厚。','检查围巾在肩背的落点。裙裤内侧分开，外缘随视角自然重叠。','披肩与上衣分开，肩部保留余量。发卷和衣尾的重量感与补图有差别。']
  for(const [i,k] of heroes.entries()){
    const l=edges[i],r=edges[i+1]
    pair(grid,titles[i],'45° × 45°',[crop(im,l,0,r-l,im.height),draw(models[k],480,960,2,{layer:1,yaw:45,tilt:45,light:7,span:1.76})],
      remarks[i],['俯视补图','正交模型'])
  }
  return grid
},'补图由内置 imagegen 参考四人设定和模型构图草稿生成，存在手绘偏差，仅供造型核对。双轴角度以三维相机为准。')

for(const [id,title,lead,layer,tilt,yaw,gesture,foot] of [
 ['seams','内搭的肩线和袖窿','水平 45°、俯看 45°。上排看衣片交界，下排用同一镜头检查灰模中的袖山、肩缝和背带。',2,45,45,0,'衬衣与同件袖子共享袖窿边。Hale 的背带单独跨过背心，Lucian 的马甲保留自由袖窿，二者均未焊到内层。'],
 ['training','训练服的领口和袖边','正面低 A 姿。检查圆领、短袖折边、Hale 的无袖背心和侧缝。衣物下保留原始身体，并按衣层控制可见面。',3,0,0,0,'上排着色，下排灰模。短袖与衣身使用同一圈缝边，袖口和领口有折返，开口保持贯通。'],
 ['hip','抬腿时的腰头与裤裆','四人的动作均在 100% 处。上排是内搭，下排是训练服灰模。检查跨阶和快步时中心缝的连续性，以及两条裤管的分离。',2,10,30,1,'裤腰连成一圈，分裆后各自收内缝。动作由形态键插值，腰带、小配件和布料与肢体间仍可能发生局部接触。']
]){
  add(id,'衣片接口',title,lead,async()=>{
    await need(heroes,true)
    const grid=board('face',4)
    for(const [i,k] of heroes.entries()){
      const m=models[k],{Sternum,Pelvis}=m.info.points,low=id==='hip'
      const opts={yaw,tilt,light:yaw-38,layer,gesture,span:low?.72:.77,center:low?Pelvis[2]+.04:Sternum[2]-.102}
      const card=elem('div','card','<div class="cap">'+titles[i]+'</div>')
      card.append(draw(m,640,640,2,opts),elem('div','tag','<span class="model">'+(low?'训练服 · ':'')+'灰模</span>'),
        draw(m,640,640,2,{...opts,layer:low?3:layer,clay:true}))
      grid.append(card)
    }
    return grid
  },foot)
}

function table(titles,rows){
  const line=(r,t)=>'<tr>'+r.map(v=>'<'+t+'>'+v+'</'+t+'>').join('')+'</tr>'
  return '<table>'+line(titles,'th')+rows.map(row=>line(row,'td')).join('')+'</table>'
}
add('summary','结果与限制','哪些地方仍需校正','数值是模型投影与二维参考的轮廓交并比。越高表示重叠越多，不能直接换算为人物相似度或三维准确率。',async()=>{
  const rest=CAST.map((c,i)=>[titles[i]||c.name,...Object.values(MEASUREMENTS[c.key]).map(a=>a[0]+'%')])
  const action=primary.map((c,i)=>[titles[i],...getStudy(c.key).map(percent)])
  const mean=average(heroes.flatMap(getStudy))
  return elem('div','details','<div><h2>九人静态对照　/　36 组</h2>'+table(['角色',...dressing],rest)+
    '<p>成衣与训练层按可见区域取样，浅色衣料、鞋底投影和轮廓线会影响分割。配角用于核对比例和衣层，缺少主角级眼部与表情细节。</p></div>'+
    '<div><h2>四人动作对照　/　16 组</h2>'+table(['角色',...poseAngles],action)+
    '<p>平均交并比 <b>'+percent(mean)+'</b>。Hale 的双掌承托最稳定。Quer 的侧后稿有摆臂左右冲突，当前保持统一步态，侧后仅 '+percent(getStudy('quer')[3])+'。</p>'+
    '<h2>游戏验证范围</h2><p>侦探换用新外观，保留 52 根控制骨和 31 段动画。3 套衣服共采样 465 次，检查骨骼变换和换装连续性。游戏长衣按骨骼蒙皮，深蹲、翻滚和高抬腿仍须关注衣摆。</p>'+
    '<p>四人各自只有一个多视角动作。制作台褶线可随动作混合，游戏当前使用固定笔触。动态 UV 试验使用受控渲染序列。</p></div>')
},'数据来自制作台网格、四层立绘与四视动作稿。动作稿参与了拟合，表内数值并非盲测结果。')

async function sheet(index){
  const item=book[index],page=elem('article','page')
  page.id='sheet-'+item.id
  page.append(elem('div','top','<span>换乘层　 /　 人物造型对照报告</span><span>'+item.group+'</span>'),
    elem('h1','',item.title),elem('p','lead',item.lead))
  const result=await item.content()
  page.append(...(Array.isArray(result)?result:[result]))
  page.append(elem('footer','', '<span>'+item.source+'</span><strong>'+pageNo(index)+' / '+book.length+'</strong>'))
  return page
}
const all=new URLSearchParams(location.search).has('book')
function fit(){
  if(!all)for(const q of $('pages').children)q.style.zoom=Math.min(1,Math.max(.56,(innerWidth-22)/1600))
}
let pass=0
async function show(){
  const rev=++pass
  const index=Math.max(0,book.findIndex(p=>p.id===location.hash.slice(1)))
  $('jump').value=book[index].id
  $('load').hidden=false
  $('pages').replaceChildren()
  delete document.documentElement.dataset.ready
  for(const j of all?book.keys():[index]){
    const page=await sheet(j)
    if(rev!==pass)return
    $('pages').append(page)
    if(all)console.log('Page',j+1,book[j].id)
  }
  fit()
  $('load').hidden=true
  document.documentElement.dataset.ready=all?'book':book[index].id
}
function run(){show().catch(e=>{$('load').textContent='未能读取对照页。'+e.message;console.error(e)})}
function jump(step){location.hash=book[($('jump').selectedIndex+step+book.length)%book.length].id}
book.forEach((p,i)=>$('jump').add(new Option(pageNo(i)+'　'+p.title,p.id)))
$('jump').onchange=()=>jump(0)
$('prev').onclick=()=>jump(-1)
$('next').onclick=()=>jump(1)
window.onkeydown=e=>{
  if(e.target.tagName!=='SELECT'&&['ArrowRight','ArrowLeft'].includes(e.key))jump(e.key==='ArrowLeft'?-1:1)
}
window.onresize=fit
window.onhashchange=run
run()
