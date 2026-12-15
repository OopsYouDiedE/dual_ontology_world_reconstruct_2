/* Draft the net stitch lines, not cutting allowances. The lower curve
   matches the game neckline by arc length, including the shoulder marks. */
'use strict'
function collars(key){
  const rows=Object.entries(necklineData[key]).reverse()
  $('collars').replaceChildren()
  for(const [piece,r] of rows){
    const tailored=r.type==='lapel',band=r.type==='band'
    const fabric=piece==='shirt'?'#f4e6cb':({detective:'#adb8cd',hale:'#b7cedb',quer:'#e0b978',lucian:'#d4a4af'})[key]
    const l=r.lengths.reduce((a,b)=>a+b,0)
    const n=r.lengths.length/2,cb=r.lengths.slice(0,n).reduce((a,b)=>a+b,0)
    const shoulder={detective:{shirt:5,coat:8},hale:{jacket:5},quer:{jacket:3,shirt:5},lucian:{coat:6,shirt:5}}[key][piece]
    const left=r.lengths.slice(0,shoulder).reduce((a,b)=>a+b,0),right=l-r.lengths.slice(-shoulder).reduce((a,b)=>a+b,0)
    const kind=tailored?'翻驳领':band?'立领':r.type==='work'?'工装翻领':'尖领'
    const name=({shirt:'衬衫',coat:key==='detective'?'燕尾服':'礼服外套',jacket:key==='hale'?'工装夹克':'短夹克'})[piece]
    const pieces=[]
    const angle=.54
    // Reserve the rounded button ends inside the measured front opening.
    const tab=r.type==='work'?7:12
    const leaf=l-angle*r.rise-2*tab
    const arc=(len,bend,d)=>[len-d*bend,len/(len-d*bend)]
    const label=(x,y,s)=>'<text x="'+x+'" y="'+y+'" text-anchor="middle" font-size="13" fill="#443c38">'+s+'</text>'
    const line=(a,b,color='#585449',dash='')=>'<path d="M'+a+'L'+b+'" fill="none" stroke="'+color+'" stroke-width="1.4" stroke-dasharray="'+dash+'"/>'
    function strip(title,len,depth,angle,opt={}){
      const radius=len/angle
      const xy=(s,d)=>[(radius-d)*Math.sin((s-len/2)/radius),(radius-d)*Math.cos((s-len/2)/radius)-radius]
      const lo=opt.lo??0,hi=opt.hi??len
      const p=(t,h)=>xy(lo+t*(hi-lo),h)
      let lower=[],upper=[]
      for(let i=0;i<=96;i++){
        const t=i/96,s=lo+(hi-lo)*t,ratio=Math.abs(2*s/len-1)
        lower.push(p(t,0))
        const offset=opt.tip?opt.tip*ratio**6*Math.sign(s-len/2):0
        const rise=depth-(opt.reduce||0)*(1-ratio**2)
        upper.unshift(xy(s+offset,rise))
      }
      const x0=(p(0,0)[0]+p(1,0)[0])/2
      const base='M'+lower.join('L')
      let join=''
      let path=base+'L'+upper.join('L')+'Z'
      if(opt.stand){
        const [top,scale]=arc(len,angle,depth)
        const edge=Array.from({length:97},(_,i)=>xy((top-tab-leaf*i/96)*scale,depth))
        join='M'+edge.join('L')
        path=base+'Q'+xy(len,depth)+' '+edge.join('L')+'Q'+xy(0,depth)+' '+lower[0]+'Z'
        if(!band)for(const x of [tab,top-tab])join+='M'+xy(x*scale,depth-4)+'L'+xy(x*scale,depth+4)
      }
      let content='<path fill="'+(opt.lining?'#e5dece':fabric)+'" stroke="#594d44" d="'+path+'"/>'
      content+='<path fill="none" stroke="'+(opt.leaf?'#405aa5':'#0e746e')+'" stroke-width="2.6" d="'+base+'"/>'
      if(opt.stand&&!band)content+='<path fill="none" stroke="#405aa5" stroke-width="2.6" d="'+join+'"/>'
      if(opt.roll)content+='<path fill="none" stroke="#804f41" stroke-dasharray="5 3" d="M'+lower.map((_,i)=>p(i/96,r.rise)).join('L')+'"/>'
      if(opt.bias){
        content+=line(p(.5,depth/2).map(v=>v-17),p(.5,depth/2).map(v=>v+17))
        content+=label(x0+30,p(.5,depth/2)[1]+6,'45°')
        content+=line(p(opt.lo?0:1,0),p(opt.lo?0:1,depth-(opt.reduce||0)),'#c44226')
      }else content+=line(p(.5,2),p(.5,depth-2),'#665f59','3 3')
      for(const s of [left,cb,right].map(x=>opt.leaf?x*(leaf+2*tab)/l-tab:x)){
        if(s>lo&&s<hi)content+=line(xy(s,-3),xy(s,5),'#c44226')
      }
      pieces.push('<svg viewBox="'+[x0-269,-148,538,198].join(' ')+'">'+content+label(x0,36,title)+'</svg>')
    }
    if(tailored){
      const d=r.rise+r.fall
      strip('面领 · 后中对折展开一片',l,d,.36,{roll:true,tip:22})
      strip('左底领 · 后中拼缝',l,d,.36,{hi:cb,roll:true,bias:true,reduce:3,tip:22})
      strip('右底领 · 后中拼缝',l,d,.36,{lo:cb,roll:true,bias:true,reduce:3,tip:22})
      for(const s of [1,-1]){
        const d='M-194 37L-167 -29L-118 -61L-125 -118L-43 -88L32 -49Q74 -23 190 -19L190 33Q-80 27 -194 37Z'
        pieces.push('<svg viewBox="-269 -150 538 198"><g transform="translate(0,-18) scale('+s+' 1)"><path d="'+d+'" fill="'+fabric+'" stroke="#594d44"/>'+line([-167,-29],[-118,-61],'#c44226')+line([-169,-20],[58,-18],'#75422b','5 3')+'</g>'+label(0,36,(s===1?'左':'右')+'前挂面 · 示意，随前身描取')+'</svg>')
      }
      pieces.push('<svg viewBox="-269 -148 538 198"><path d="M-164 -89 Q0 62 164 -89 L117 -135 Q0 -22 -117 -135Z" fill="'+fabric+'" stroke="#594d44"/><path d="M117 -135 Q0 -22 -117 -135" fill="none" stroke="#0e746e" stroke-width="2.6"/>'+label(0,36,'后领贴边 · 示意，随后身描取')+'</svg>')
    }else{
      strip(band?'外立领':'外领座',l,r.rise,angle,{stand:true})
      strip(band?'内立领':'内领座',l,r.rise,angle,{stand:true,lining:true})
      if(!band){
        strip('面领 · 领尖与翻折余量',leaf,r.fall,.32,{leaf:true,tip:32})
        strip('底领 · 外缘略收',leaf,r.fall,.32,{leaf:true,tip:32,reduce:2,lining:true})
      }
    }
    const text=tailored?'驳头连在前片上。底领两片斜裁，在后中合缝，沿领窝接衣身。面领接挂面和后领贴边，在串口止点转折。棕虚线为翻折线，底领后中外缘收 3 mm，向领尖减至零。':
      band?'内外立领先合上缘和两端，留底口。外立领接领窝，再由内立领包住缝份。没有独立的翻领。':
      '领座前端各留 '+tab+' mm，蓝线为领座与翻领的接合段，净长 '+leaf.toFixed(1)+' mm。先缝面领与底领的外缘和两端，再把底口夹入两层领座之间。领座底边接领窝。底领后中外缘收 2 mm，向领尖减至零。'
    const article=document.createElement('article')
    article.innerHTML='<h2>'+name+'　/　'+kind+'</h2><strong>领窝净长 '+l.toFixed(1)+' mm</strong>　左肩点 '+left.toFixed(1)+'　后中 '+cb.toFixed(1)+'　右肩点 '+right.toFixed(1)+' mm<div class="strips">'+pieces.join('')+'</div><p>'+text+'</p>'
    $('collars').append(article)
  }
}
