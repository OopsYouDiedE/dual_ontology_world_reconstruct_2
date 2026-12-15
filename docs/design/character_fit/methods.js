'use strict'
const $=id=>document.getElementById(id)
const ev=EVIDENCE,video=ev.video,keys=Object.keys(ev.lines)
const people={detective:'侦探',hale:'Hale',quer:'Quer',lucian:'Lucian'}
const actions=['跨阶','双掌承托','快步','抚胸']
const names={
  weak:['SOMA-X · 轻约束','采用此配置。以四角轮廓约束对称位移，正则系数 0.028。'],
  stable:['SOMA-X · 中约束','正则系数 0.56。形状更保守，与轻约束的均值差很小。'],
  firm:['SOMA-X · 强约束','正则系数 2.8，轮廓向模板收回。'],
  pair:['模板 · 正面和纯侧','两个角度已经能约束宽度和前后深度。留出视图的 P90 较低。'],
  front:['模板 · 正面','只加入正面轮廓，纵深主要取决于模板。'],
  prior:['模板 · 仅标定','按角色标定比例和五官，关闭轮廓变形。'],
  hull:['剪影雕刻','在基准角上轮廓贴得很近，但换到斜面，额头和下颌的棱角被放大。'],
  relative:['单图相对深度','由一张正面图推断相对深度，背面由几何先验补齐。'],
  fusion:['多图深度融合','标定四张相对深度图，融合截断有向距离场再提面。'],
  implicit:['神经占据场','用剪影射线训练连续占据函数，提取等值面。'],
  gaussians:['高斯密度提面','轮廓均值有竞争力。结果没有可直接承接原骨架的固定顶点编号。']
}
const avg=a=>a.reduce((s,v)=>s+v,0)/a.length
const means=rows=>rows[0].map((_,i)=>avg(rows.map(r=>r[i])))
const num=v=>v.toFixed(2),pct=v=>(v*100).toFixed(1)+'%'
const mark=(id,value)=>{for(const el of $(id).children)el.setAttribute('aria-pressed',String(el.value===String(value)))}
const label=(id,text)=>$(id).textContent=text
function button(id,value,name,fn){
  const b=document.createElement('button');b.value=value;b.textContent=name
  b.onclick=fn;$(id).append(b)
}
function row(id,values){
  const tr=$(id).tBodies[0].insertRow()
  for(const v of values)tr.insertCell().textContent=v
  return tr
}
const photos={}
function load(file){
  if(!photos[file]){
    const image=new Image();image.src=file
    photos[file]=image.decode().then(()=>image)
  }
  return photos[file]
}
function box(area,name,description){
  const div=document.createElement('div')
  div.className='cell'
  div.innerHTML='<span>'+name+'</span><small>'+description+'</small>'
  $(area).append(div)
  return (w,h)=>{
    const paper=document.createElement('canvas')
    paper.width=w;paper.height=h;div.lastChild.before(paper)
    return paper.getContext('2d')
  }
}
let face='detective',method='weak',actor='detective',angle=2,rev=0,take=0
function failure(e){
  $('problem').hidden=false
  label('problem','无法载入对照图。'+e.message)
  console.error(e)
}
async function compare(){
  const serial=++rev
  const [source,atlas]=await Promise.all([load('studies/'+face+'_six.png'),load('evidence/'+face+'-shapes.webp')])
  if(serial!==rev)return
  mark('faces',face)
  label('focusName',people[face])
  const scores=ev.geometry[method].values[face]
  label('methodName',names[method][0]+'　/　'+people[face])
  label('shapeReadout',names[method][1]+' '+people[face]+' 的留出轮廓偏差为 '+num(scores.held)+'%。')
  $('portrait').href='studio.html#turn/'+face+'/0/0/match'
  $('inspect').href='studio.html#six/'+face
  for(const [i,tr] of Array.from($('ranking').tBodies[0].rows).entries()){
    const m=ev.rows[i]
    tr.classList.toggle('active',m===method)
    tr.cells[0].firstChild.setAttribute('aria-pressed',String(m===method))
    tr.cells[4].textContent=num(ev.geometry[m].values[face].held)
  }
  $('tiles').replaceChildren()
  const s=540,scale=s/1.25,w=atlas.width/ev.columns.length
  ev.columns.forEach((i,col)=>{
    const ref=REGISTRATION[face].views[i]
    const tile=box('tiles',['正面 · 基准','侧后 · 留出','斜前 · 留出'][col],num(scores.views[i])+'%　/　'+ref.angle+'°')
    const g=tile(s,s),[axis,top,h]=ref.camera,ratio=scale/h
    const x=s*.5-axis*ratio,y=s*.068-top*ratio
    g.save();g.beginPath()
    g.rect(x+i%3*512*ratio,y+(i>=3?477:0)*ratio,512*ratio,(i>=3?547:477)*ratio)
    g.clip();g.drawImage(source,x,y,1536*ratio,1024*ratio);g.restore()
    if($('trace').checked)for(const path of ev.lines[face][method][col]){
      let active=false
      g.beginPath()
      path.forEach((u,n)=>{
        if(u===null){active=false;return}
        const xx=s*.5+u*scale/ev.scale, yy=s*.068+ev.y[n]*scale/ev.scale
        if(active)g.lineTo(xx,yy);else g.moveTo(xx,yy)
        active=true
      })
      g.lineWidth=8;g.strokeStyle='#fff9e2c4';g.stroke()
      g.lineWidth=4;g.strokeStyle='#007b77';g.stroke()
    }
    tile(w,w).drawImage(atlas,w*col,w*ev.rows.indexOf(method),w,w,0,0,w,w)
  })
  $('tiles').dataset.ready=face+'-'+method
}
function shape(){compare().catch(failure)}
for(const m of ev.rows){
  const a=ev.geometry[m].mean
  const tr=row('ranking',['',num(a.input),num(a.held),num(a.p90),''])
  const b=document.createElement('button')
  b.textContent=names[m][0];tr.cells[0].append(b)
  tr.style.setProperty('--score',Math.round(a.held*26)+'%')
  tr.onclick=()=>{method=m;shape()}
}
$('trace').onchange=shape
const angles=video.angles
const totals=angles.map(a=>means(keys.map(k=>video.values[k].views[a])))
const total=means(totals)
label('why','四人留出视角的平均轮廓偏差为头高的 '+num(ev.geometry.weak.mean.held)+'%。受控转身实验中，衣物每通道颜色偏差从固定贴图的 '+num(total[2])+' 降到 '+num(total[5])+'。')
label('protocol',video.gpu+'　/　nvdiffrast '+video.nvdiffrast+'　/　每人 '+video.frames+' 帧。源相机固定在 '+video.source+'°。这里是本项目人物的受控渲染，显示最后一帧，数字为整段平均。')
for(const [name,p] of Object.entries(ev.priors))row('priors',[name,p.pairs.Rest,p.pairs.Elbow135,p.pairs.Sit,p.pairs.Squat])
label('native','本次成品的 '+ev.body.characters+' 人共检查 '+ev.body.count+' 个姿态样本。每具素体 '+ev.body.vertices+' 个顶点、'+ev.body.faces+' 个四边面。未发现自相交、非流形边或退化面。检查范围限于素体。')
const fitted=means(keys.flatMap(k=>ev.refinement[k]))
const check=keys.map(k=>ev.poses[k])
label('bundle','只从正面和纯侧拟合，另两角按初始相机测关节偏差。固定相机均值 '+num(avg(check.map(s=>s.orthogonal)))+' px，自由相机 '+num(avg(check.map(s=>s.bundle)))+' px。这个样本不支持自由相机一定改善新视角。')
label('tradeoff','四角合用，微调相机让平均交并比从 '+pct(fitted[0])+' 升至 '+pct(fitted[1])+'，但关节偏差也从 '+num(fitted[2])+' 升至 '+num(fitted[3])+' px。')
const sfm=Object.values(ev.sfm).filter(x=>x.standard)
const counts=sfm.map(x=>x.relaxed.tracks)
label('sfm','pycolmap '+ev.sfm.version+' 的默认配置在 8 组图里成功注册 '+sfm.filter(x=>x.standard.registered).length+' 组。放宽阈值后每组只有 '+Math.min(...counts)+'–'+Math.max(...counts)+' 个稀疏点，未继续稠密重建。')
for(const [i,k] of keys.entries()){
  button('faces',k,people[k],()=>{face=k;shape()})
  button('actors',k,people[k],()=>{actor=k;showUV()})
  const s=video.values[k].study
  const tr=row('motions',['',pct(means(s)[0]),pct(means(ev.refinement[k])[0]),pct(means(s)[1]),pct(Math.min(...s.map(v=>v[1])))])
  const a=document.createElement('a')
  a.href='studio.html#pose/'+k;a.textContent=people[k]+' · '+actions[i];tr.cells[0].append(a)
}
function track(){
  const data=video.values[actor].motion,g=$('timeline').getContext('2d')
  g.clearRect(0,0,920,290);g.font='20px Consolas'
  for(const v of [0,.5,1]){
    const y=242-212*v
    g.fillStyle='#68594b';g.fillText(pct(v),5,y+6)
    g.fillStyle='#dbd0bb';g.fillRect(88,y,810,1)
  }
  for(let j=0;j<2;j++){
    g.beginPath()
    data.forEach((r,i)=>{
      const x=88+810*i/(data.length-1),y=242-212*r[j]
      if(!j&&(i%6===0||i===data.length-1)){g.fillStyle='#68594b';g.fillText(i+1,x-7,275)}
      if(i)g.lineTo(x,y);else g.moveTo(x,y)
    })
    g.strokeStyle=j?'#974224':'#007875';g.lineWidth=j?3:6;g.stroke()
  }
  label('trackTitle',people[actor]+'　/　逐帧估计动作进度')
  label('trackInfo','平均进度绝对误差 '+num(100*avg(data.map(r=>Math.abs(r[1]-r[0]))))+' 个百分点。轮廓交并比由 '+pct(means(data)[2])+' 提高到 '+pct(means(data)[3])+'。')
  label('actualBake',people[actor]+' 的成品从四张动作原画写入 '+ev.folds[actor].changed.toLocaleString()+' 个衣褶纹素，可在试衣台开关“动作褶线”比较。游戏版本使用固定笔触。')
}
async function uv(){
  const serial=++take,file='evidence/'+actor+'-video.png',image=await load(file)
  if(serial!==take)return
  mark('angles',angle);mark('actors',actor);track()
  $('frames').replaceChildren();$('allUV').href=file
  const [w,h]=video.resolution,close=$('closeup').checked,scale=close?.53:1
  const stats=video.values[actor].views[angles[angle]]
  const captions=['源相机','目标真值','固定 UV','直接回投','遮挡检查','局部褶线']
  captions.forEach((name,j)=>{
    const panel=box('frames',name,j===0?video.source+'°':j===1?angles[angle]+'°':num(stats[j]))
    panel(w,h).drawImage(image,w*j+(1-scale)*w*.5,h*angle+(1-scale)*h*.39,w*scale,h*scale,0,0,w,h)
  })
  for(const [j,tr] of Array.from($('transfers').tBodies[0].rows).entries())tr.classList.toggle('active',angle===j)
  label('uvReadout',people[actor]+' 转过 '+(angles[angle]-video.source)+'°，源图仍能覆盖 '+pct(stats[0])+' 的人物。可更新的衣物占 '+pct(stats[1])+'，其余部位保留固定底色。')
  $('frames').dataset.ready=actor+'-'+angle
}
function showUV(){uv().catch(failure)}
for(const [i,v] of [...totals,total].entries()){
  const t=(angles[i]-video.source)+'°'
  const tr=row('transfers',[i<angles.length?t:'平均',pct(v[0]),...v.slice(2,6).map(num)])
  if(i===angles.length)tr.className='total'
  else button('angles',i,t,()=>{angle=i;showUV()})
}
$('closeup').onchange=showUV
shape();showUV()
