/* Companion plates to atlas.js. Only offset the drawing window. Never
   stretch individual views or assume that a cell is at life scale. */
const studies = {
  detective:{
    parts:['长呢衣 · 前','长呢衣 · 后','硬领衬衣','压褶西裤','棉衫','衬裤','领带','皮带','牛津鞋'],
    detail:'前襟扣到腰下，后中衩从大腿附近分开。领尖和胸口的黑绒分属两层。袖口要留出衬衣。',
    pose:'跨上一级台阶',
    test:'以正面为准，人物左腿抬起。侧面用来找膝盖前移量、落脚高度和大衣前摆的受力点。斜前稿的左右关系有偏差。'
  },
  hale:{
    parts:['工装夹克 · 前','工装夹克 · 后','背带裤 · 前','背带裤 · 后','背心','衬裤','腰带','腰巾','工装靴'],
    detail:'夹克敞开时，胸袋、背带和腰带都要能分辨。右肩磨损与右髋腰巾固定在人物自身的右侧。',
    pose:'双掌向上承托',
    test:'两肘靠近肋侧，小臂向前伸。对照卷袖下缘、腕点和掌心的高度。留空的双掌用来检查承托位置。'
  },
  quer:{
    parts:['短夹克 · 前','短夹克 · 后','立领衬衫','裙裤 · 前','裙裤 · 侧','双尾围巾','皮带','系带靴 · 前','系带靴 · 侧'],
    detail:'双排六扣的短夹克停在腰带上方。裙裤分左右两管，深褶随跨步打开。原稿褶口的亮面只用作明暗参考。',
    pose:'快步向前',
    test:'左脚跟落地，右脚跟抬起。侧后稿前摆手的左右关系与正面有冲突。保留统一步态，观察裙裤褶线和围巾。'
  },
  lucian:{
    parts:['长礼服 · 前','长礼服 · 后','短披肩','高领衬衫','马甲','西裤','丝绸领结','鞋罩 · 前','鞋罩 · 侧'],
    detail:'金边短披肩压在长礼服上。大衣前片向侧边让开，后片分衩，自然收成两角。表链固定在马甲上。',
    pose:'右手抚胸致意',
    test:'右肘折回，右手越过衣襟。对照袖肘的压褶、披肩掀起的一侧和领结下缘。保持两脚落地。'
  }
}
const studyModes=['front','layers','turn','wardrobe','pose']
const poseAngles=['正面','斜前','正侧','侧后']

const poseEdges={detective:[0,471,936,1377,1836],hale:[0,459,889,1307,1836],
                 quer:[0,443,867,1346,1836],lucian:[0,466,950,1339,1836]}

function setStudy(c){
  const extra=studies[c.key], active=mode>=3, pose=mode===4
  buttons('#modes').forEach((b,i)=>{b.hidden=i>2&&!extra})
  for(const id of ['studyNotes','studySrc','studyTabs']) $(id).hidden=!active
  $('restNotes').hidden=active
  document.querySelector('.strip').hidden=active
  if(!active) return
  const name=c.key+'_'+studyModes[mode], pic=photo(name,'studies')
  $('studySrc').href=pic.src
  $('studySrc').textContent='查看'+(pose?'动作四视图':'分件原画')+' ↗'
  $('studyType').textContent=pose?'POSE　 /　04　视角':'COSTUME　 /　09　分件图'
  $('studyName').textContent=pose?extra.pose:'衣物与配饰'
  $('studyText').textContent=pose?extra.test:extra.detail
  $('studyInfo').textContent=pose?'同一瞬间的四个观察角度。画稿间存在姿势漂移，拟合时要先核对关节和承重脚。':'各格为独立绘制，比例有变化。衣长和腰高按原来四层立绘与侧背稿定位。'
  $('studyTabs').replaceChildren()
  const labels=['整页',...(pose?poseAngles:extra.parts)]
  labels.forEach((label,i)=>{
    const b=document.createElement('button')
    b.textContent=label
    b.onclick=()=>{location.hash=c.key+'/'+studyModes[mode]+(i?'/'+i:'')}
    $('studyTabs').append(b)
  })
  selectGroup('#studyTabs',studyCell)
}
function drawStudy(c,w,h) {
  const pic=photo(c.key+'_'+studyModes[mode],'studies')
  $('hint').textContent=''
  if(!pic.naturalWidth)return
  let x=0,y=0,sx=pic.naturalWidth,sy=pic.naturalHeight
  if(studyCell){
    if(mode===3) {
      sx/=3;sy/=3;x=((studyCell-1)%3)*sx;y=Math.floor((studyCell-1)/3)*sy
    } else {
      // Unequal gutters on the action sheets. Clip at blank paper, not
      // at a quarter width through the scarf, leading shoe or a sleeve.
      const edges=poseEdges[c.key]
      x=edges[studyCell-1];sx=edges[studyCell]-x
    }
  }
  const f=Math.min((w-12)/sx,(h-12)/sy)
  ctx.drawImage(pic,x,y,sx,sy,(w-f*sx)/2,(h-f*sy)/2,f*sx,f*sy)
}
