// [label, front, profile, rear]. Each view uses [row, ...columns] in native pixels.
// Empty columns mean a height guide, never a made-up anatomical coordinate.
// Negative columns represent estimates; positive ones are drawn or measured.
const trunkRefs = [
 [
  ['锁骨窝',[199,341],[199,-736],[199]],
  ['上胸',[222,-298,-384],[222,722],[222]],
  ['腋前褶',[248,260,423],[248,-751],[248]],
  ['胸部标志',[263,289,394],[263,705],[263]],
  ['胸肌下缘',[277,-302,-379],[277,705],[277]],
  ['肋弓高度',[300,269,412],[300,707,810],[300,1108,1252]],
  ['腰侧',[356,282,399],[356,710],[356,1121,1239]],
  ['脐点',[373,342],[373],[373]],
  ['骨盆上缘估计',[396,-286,-396],[396],[396,-1128,-1233]],
  ['裤腰中点',[428,341],[428],[413,1181]],
  ['髋部外缘',[470,259,422],[470,702,818],[470,1098,1262]],
  ['裆底高度',[514,341],[514],[510,1181]],
  ['大腿内缘',[530,336,346],[530],[530,1176,1185]]
 ],
 [
  ['锁骨窝',[290,218],[290,-519],[290]],
  ['上胸',[319,-168,-268],[319,497],[319]],
  ['腋前褶',[359,135,301],[359,-532],[359]],
  ['胸部标志',[390,-172,-264],[390,449],[390]],
  ['胸下带下缘',[426,218],[426,461],[436,914]],
  ['肋弓高度',[454,150,285],[454,461],[454,844,982]],
  ['腰侧',[483,155,280],[483,465],[483,849,977]],
  ['脐点',[517,218],[517],[517]],
  ['骨盆上缘估计',[555,-147,-289],[555],[555,-841,-987]],
  ['裤腰中点',[586,218],[586],[560,914]],
  ['髋部外缘',[616,110,325],[616,476,626],[616,803,1021]],
  ['裆底高度',[673,218],[673],[673,911]],
  ['大腿内缘',[695,213,222],[695],[695,906,916]]
 ]
]
// Model projection in the 900 px orthographic views. Side x is relative to
// the actor axis. The crotch is the lowest sagittal vertex of the body mesh.
const trunkModels = [
 [[191,-247,-21],[226,-209,-35],[245,-171,-44],[264,217,-51.7],[283,-212,-48.2],
  [300,-188,-48,38.5],[334,-196,-48.6,32.9],[363,-247,-48.2],[394,-199,-48.9,47.2],
  [410,247,null],[425,-179,-49.4,54.1],[463.18,247,-9.33],[470,-242,null]],
 [[222,-653,-15.7],[252,-625,-28.1],[275,-590,-46.1],[299,629,-61.4],[330,653,-41.6],
  [335,-610,-41,30],[352,-612,-41.3,29.3],[378,-653,-42.7],[405,-601,-50.4,46.9],
  [425,653,null],[435,-583,-42.2,54.3],[474.07,653,11.48],[480,-646,null]]
]
function trunkData(actor,ref,axis){
 return trunkRefs[actor].map(([label,...views],i)=>{
  if(ref)return views
  const [y,x,s,b]=trunkModels[actor][i]
  const pair=Math.abs(x)===Math.round(axis)?[y,x]:[y,x,Math.sign(x)*(2*axis-Math.abs(x))]
  const side=s===null||[7,8].includes(i)?[y]:[y,axis+s]
  if(i===2)side[1]=-(axis+(actor?-17:-21))
  if(b!==undefined&&i!==8)side.push(axis+b)
  const rear=[5,6,10,11,12].includes(i)?pair:[y]
  return [pair,side,rear]
 })
}
function drawTrunk(actor,ref,axis){
 const data=trunkData(actor,ref,axis)
 labels=trunkRefs[actor].map(r=>r[0])
 const reg=registration(actor)
 const scale=(actor?2.02:2.10)*(ref?reg.ratio:1)
 const top=((actor?132:103)-(ref?reg.offset:0))/(ref?reg.ratio:1)
 const centers=ref?reg.axes:[axis,axis,axis]
 const cols=[[12,430],[451,300],[760,430]]
 const explain=[
  '锁骨内端之间的凹陷。背面不取同名点。','上胸的投影高度，用于核对胸廓坡度。',
  '腋前褶与肩关节中心分开观察。',actor?'泳装遮挡胸部，正面为估计，侧面取泳装前缘。':'原画正面取胸部可见标志，侧面取同高度前缘。模型取胸部截面最前点。',
  actor?'泳装下缘属于服装线，不能据此定位胸部组织。':'正面按明暗转折估计，侧面只量该高度外轮廓。',
  '截面外缘用于参考肋区宽度，不能当成肋骨坐标。','腰部轮廓与手臂重叠时省略后缘。',
  '脐点以正面为准，背面只传递高度。','骨盆上缘位置为估计，不参与硬约束。',
  '裤腰是服装线，前后高度可以不同。','外缘包含软组织，与髋关节中心分开记录。',
  ref?'按腿间背景空隙出现前的最后一行取点。侧面仅示正面高度，不推测深度。':'取人体网格中轴面最低点，侧面由三维坐标投影。',
  '分别标出左右腿的内缘。侧面双腿重合，不取点。'
 ]
 const info=$('readout')
 info.textContent=selected<0?'点击编号查看取点依据。空白高度线只传递高度，不作为测量点。':labels[selected]+'　'+explain[selected]+'　'+data[selected].map(([y,...xs],v)=>['正','侧','背'][v]+(xs.length?' Y '+y:' 仅高度')).join('　')
 for(let v=0;v<3;v++){
  const [left,w]=cols[v],cx=left+w/2+(v===1?(actor?28:18):0),im=imgs[ref?3+actor:v]
  text(['01    正面','02    侧面','03    背面'][v],cx,88,17,'#bfd1d7','center')
  const project=(x,y)=>[cx+(Math.abs(x)-centers[v])*scale,112+(y-top)*scale]
  g.save();g.beginPath();g.rect(left,112,w,900);g.clip()
  g.drawImage(im,cx-centers[v]*scale,112-top*scale,im.width*scale,im.height*scale)
  let last=108
  data.forEach((d,i)=>{
   const [y,...xs]=d[v],active=i===selected,py=project(0,y)[1]
   g.globalAlpha=selected<0||active?1:.28
   if(lines||active){
    g.strokeStyle=active?'#da7925':ref?'#33495888':'#dff6fe88'
    g.setLineDash(xs.length?[6,4]:[2,6]);g.lineWidth=active?2:1
    g.beginPath();g.moveTo(left,py);g.lineTo(left+w,py);g.stroke();g.setLineDash([])
   }
   const lx=left+15,ly=Math.max(py,last+23)
   last=ly
   if(ly!==py){
    g.beginPath();g.moveTo(lx,ly);g.lineTo(lx+16,py);g.strokeStyle="#637f84";g.lineWidth=1;g.stroke()
   }
   g.fillStyle=active?gold:'#192c34';g.beginPath();g.arc(lx,ly,10,0,2*Math.PI);g.fill()
   text(String(i+1).padStart(2,'0'),lx,ly,12,active?'#192c34':xs.length?cyan:'#b6babe','center')
   hits.push([lx,ly,i])
   xs.forEach((x,j)=>{
    const [px]=project(x,y)
    const kind=x<0?'估计':ref?'图面标记':i===11?'网格中线最低点':v===1?'截面投影':'模型图面'
    const side=xs.length===1?'单点':v===1?['前缘','后缘'][j]:['右','左'][v===2?1-j:j]
    rows.push([labels[i],kind,['正面','侧面','背面'][v],side,im.src.split('/').pop(),Math.abs(x).toFixed(2),y.toFixed(2)])
    g.beginPath()
    if(x<0){g.moveTo(px,py-6);g.lineTo(px+6,py);g.lineTo(px,py+6);g.lineTo(px-6,py);g.closePath()}
    else g.arc(px,py,active?6:4.5,0,Math.PI*2)
    g.fillStyle=x<0?gold:cyan;g.fill();g.lineWidth=1.6;g.strokeStyle='#172933';g.stroke()
    hits.push([px,py,i])
   })
  })
  g.restore();g.globalAlpha=1
 }
 text('躯干点位',1210,88,17,'#bfd1d7')
 labels.forEach((name,i)=>{
  const y=150+67*i
  if(i===selected){g.fillStyle='#394749';g.fillRect(1200,y-24,174,48)}
  text(String(i+1).padStart(2,'0'),1210,y,16,cyan)
  text(name,1247,y,16,'#e6eced')
 })
 text('●  图面或网格取点',20,1035,15,cyan)
 text('◆  估计位置',218,1035,15,gold)
 text('无点虚线只传递高度  ·  衣物边缘不能代替骨点  ·  裆底与大腿内缘分别标记',425,1035,15,'#aec2ca')
}
