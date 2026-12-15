'use strict'
const $ = id => document.getElementById(id)
const buttons = id => [...document.querySelectorAll(id+' button')]
const canvas = $('sheet'), ctx = canvas.getContext('2d')
const photos = new Map()
let current = 0, mode = 0, layer = 0

let studyCell=0
function photo(name,folder="plates") {
  const key=folder+"/"+name
  if (!photos.has(key)) {
    const pic = new Image()
    pic.onload = render
    pic.src = key + '.png'
    photos.set(key,pic)
  }
  return photos.get(key)
}

function marks(c) {
  return [['视线',c.eye],['肩',c.shoulder[1]],['肘',c.elbow[1]],['腰线',c.waist],
    ['髋',c.hip[1]],['腕',c.wrist[1]],['膝',c.knee[1]],[c.garment,c.hem],['踝',c.ankle[1]]]
}
function mm(c,y) {
  return Math.round((c.foot-y)*c.height/(c.foot-c.top)/5)*5
}
function selectGroup(id,index) {
  buttons(id).forEach((b,i)=>b.setAttribute('aria-pressed',String(index===i)))
}
function boneGuide(c) {
  ctx.save()
  ctx.strokeStyle = '#035c61'
  ctx.lineWidth = 2
  ctx.lineJoin = 'round'
  const spine = [[0,c.chin],[0,c.shoulder[1]],[0,c.waist],[0,c.hip[1]]]
  const chains = [spine]
  for(const s of [-1,1]) {
    const p = key => [s*c[key][0],c[key][1]]
    chains.push([spine[1],p('shoulder'),p('elbow'),p('wrist')])
    chains.push([spine[3],p('hip'),p('knee'),p('ankle')])
  }
  for(const chain of chains) {
    ctx.beginPath()
    for(const [x,y] of chain) ctx.lineTo(x,y)
    ctx.stroke()
    for(const [x,y] of chain) {
      ctx.beginPath()
      ctx.fillStyle = '#fff4d9'
      ctx.arc(x,y,4.5,0,Math.PI*2)
      ctx.fill()
      ctx.stroke()
    }
  }
  ctx.restore()
}
function render() {
  const c = CAST[current]
  const front = photo(c.key), turn = photo('turn_'+c.pair)
  if(!front.naturalWidth || (mode===2 && !turn.naturalWidth)) return
  const dpr = Math.max(1,Math.min(window.devicePixelRatio||1,2))
  const w = canvas.clientWidth, h = canvas.clientHeight
  if(!w || !h) return
  canvas.width = Math.round(w*dpr)
  canvas.height = Math.round(h*dpr)
  ctx.setTransform(dpr,0,0,dpr,0,0)
  ctx.fillStyle = '#fce6ca'
  ctx.fillRect(0,0,w,h)
  if (mode>=3) return drawStudy(c,w,h)
  const cols = [1,4,3][mode]
  const side = Math.min(100,w*.145)
  const showText = mode===0 && w>345
  const box = (w-(showText?2*side:8))/cols
  const scale = Math.min((h-62)/(c.foot-(c.hat||c.top)+18),box/403)
  const y0 = (h+12 - (c.foot+(c.hat||c.top))*scale)/2
  const baseline = y0+c.foot*scale
  const names = ['成衣','中层','贴身','肌群']
  function put(pic,x,top,bottom,opacity) {
    // Align sole and crown, preserving the aspect ratio of each illustration.
    const k = (c.foot-(c.hat||c.top))/(bottom-top)
    const half = Math.min(203,x,pic.naturalWidth-x)
    ctx.save()
    ctx.translate(0,c.foot)
    ctx.scale(k,k)
    ctx.translate(0,-bottom)
    ctx.globalAlpha = opacity
    ctx.drawImage(pic,x-half,0,2*half,pic.naturalHeight,-half,0,2*half,pic.naturalHeight)
    ctx.restore()
  }
  for(let i=0;i<cols;i++) {
    const cx = w/2+(i-(cols-1)/2)*box
    const ix = mode===0?layer:mode===1?i:0
    ctx.save()
    ctx.beginPath()
    ctx.rect(cx-box/2,0,box,h)
    ctx.clip()
    ctx.translate(cx,y0)
    ctx.scale(scale,scale)
    if(mode===2 && i>0) put(turn,c.side[i-1],c.side[2],c.side[3],1)
    else {
      // The four front views share a floor. Hair, unlike the hat, does not move.
      put(front,c.front[ix],c.hat||c.top,c.foot,1)
      if(!mode && ix!==3 && +$('mix').value>0)
        put(front,c.front[3],c.hat||c.top,c.foot,+$('mix').value/100)
    }
    ctx.restore()
    if($('bones').checked && (!mode || mode===1 || i===0)) {
      ctx.save()
      ctx.translate(cx,y0)
      ctx.scale(scale,scale)
      boneGuide(c)
      ctx.restore()
    }
    ctx.textAlign = 'center'
    ctx.fillStyle = '#544636'
    ctx.font = '13px "Microsoft YaHei", sans-serif'
    ctx.fillText(mode===2?['正面','侧面','背面'][i]:names[ix],cx,Math.max(19,y0+(c.hat||c.top)*scale-12))
  }
  if($('lines').checked) {
    const tags = [['发顶',c.top],...marks(c),['地面',c.foot]].sort((a,b)=>a[1]-b[1])
    let last=-40
    for (const [title,y] of tags) {
      const py = y0+y*scale
      ctx.setLineDash([5,5])
      ctx.strokeStyle = 'rgba(86,52,40,.34)'
      ctx.beginPath()
      ctx.moveTo(showText?side-3:0,py)
      ctx.lineTo(showText?w-side+3:w,py)
      ctx.stroke()
      ctx.setLineDash([])
      if(showText) {
        const textY = Math.max(last+16,py+4)
        last = textY
        ctx.font = '12px "Microsoft YaHei", sans-serif'
        ctx.textAlign='right'
        ctx.fillStyle = '#63392d'
        ctx.fillText(title,side-7,textY,side-9)
        ctx.textAlign='left'
        ctx.font = '13px Consolas, monospace'
        ctx.fillText(mm(c,y)+'',w-side+8,textY)
      }
    }
  }
  $('hint').textContent = showText?'mm  /  正视投影':(baseline<h-42?'A  /  '+c.role.toUpperCase():'')
}

function update() {
  const c=CAST[current]
  document.documentElement.style.setProperty('--accent',c.ink)
  setStudy(c)
  const action=mode===4&&studies[c.key]
  $('modelLink').href='studio.html#'+(action?'pose':'dress')+'/'+c.key
  $('modelLink').textContent=action?'对照动作网格 ↗':'查看三维分件 ↗'
  selectGroup('nav',current)
  selectGroup('#modes',mode)
  selectGroup('#layers',layer)
  $('title').textContent=c.name
  $('alias').textContent=c.role
  $('height').textContent=c.height
  $('ratio').textContent=((c.foot-c.top)/(c.chin-c.top)).toFixed(1)
  $('fit').textContent=c.fit
  $('test').textContent=c.test
  $('src').href='plates/'+c.key+'.png'
  $('turn').href='plates/turn_'+c.pair+'.png'
  $('layerName').textContent=buttons('#layers')[layer].textContent
  $('layerTxt').textContent=c.layers[layer]
  $('mixValue').textContent=$('mix').value+'%'
  $('mixLabel').hidden=mode!==0 || layer===3
  document.querySelector('tbody').innerHTML=marks(c).sort((a,b)=>a[1]-b[1]).map(([title,y])=>
    '<tr><td>'+title+'</td><td>'+mm(c,y)+'</td></tr>').join('')
  render()
}
CAST.forEach((c,i)=>{
  const b=document.createElement('button')
  const scale=44/((c.chin-c.top)*.96)
  const style='background-image:url(plates/'+c.key+'.png);background-size:'+1774*scale+'px auto;background-position:'+(21-c.front[0]*scale)+'px '+(4-c.top*scale)+'px'
  b.innerHTML='<span class="face" style="'+style+'"></span><span>'+c.name+'<small>'+c.role+'</small></span>'
  b.onclick=()=>{location.hash=c.key+(mode&& (mode<3||studies[c.key])?'/'+studyModes[mode]:'')}
  document.querySelector('nav').append(b)
})
buttons('#modes').forEach((b,i)=>b.onclick=()=>{location.hash=CAST[current].key+'/'+studyModes[i]})
buttons('#layers').forEach((b,i)=>b.onclick=()=>{layer=i;if(!mode)update();else location.hash=CAST[current].key})
for(const el of ['mix','bones','lines']) $(el).oninput=update
function fromHash() {
  const [id,section,cell]=location.hash.slice(1).split('/')
  current=Math.max(0,CAST.findIndex(c=>c.key===id))
  mode=Math.max(0,studyModes.indexOf(section))
  if(mode>=3&&!studies[CAST[current].key])mode=0
  studyCell=Number.isInteger(+cell)&&+cell>=1&&+cell<=(mode===3?9:4)?+cell:0
  update()
}
window.addEventListener('hashchange',fromHash)
new ResizeObserver(render).observe(canvas)
fromHash()
