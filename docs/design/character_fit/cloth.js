/* Local pigment atlas shared by the Blender build, browser and print proofs.
   The paths below are drawn by hand in each pattern piece's 0–100 coordinate
   space. Positive values expose warm paper, negative values lay down ink.
   Randomness only breaks the tips of dry brushes and adds tooth to fabric. */
'use strict'
const Pigment=(() => {
  let cached
  function atlas() {
    if(cached) return cached
    const W=2048,H=2560
    const paper=new Uint8ClampedArray(W*H).fill(128)
    let seed=135711,ox=0,oy=0,flip=false
    const rand=()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296}
    const X=x=>ox+2.56+2.5088*(flip?100-x:x)
    const Y=y=>oy+3.072+5.05856*y
    function tile(index,grain=0,reverse=false) {
      ox=index%8*256;oy=Math.floor(index/8)*512
      flip=reverse
      if(!grain)return
      for(let j=0;j<512;j++) {
        for(let i=0;i<256;i++) {
          const tooth=rand()+rand()+rand()-1.5
          const twill=Math.cos((3*i+j)*.92)*1.4
          paper[(oy+j)*W+ox+i]+=grain*(tooth+twill*.15)
        }
      }
    }
    function dab(x,y,r,value) {
      const x0=Math.max(ox,Math.floor(x-r-1)),x1=Math.min(ox+255,Math.ceil(x+r+1))
      const y0=Math.max(oy,Math.floor(y-r-1)),y1=Math.min(oy+511,Math.ceil(y+r+1))
      for(let j=y0;j<=y1;j++) for(let i=x0;i<=x1;i++) {
        const f=Math.min(1,.5+r-Math.sqrt((i-x)**2+(j-y)**2))
        if(f<=0) continue
        const k=j*W+i,to=128+f*value
        paper[k]=value>0?Math.max(paper[k],to):Math.min(paper[k],to)
      }
    }
    // A pressure stroke is a sequence of (x, y, nib radius) triples.
    function stroke(value,p) {
      for(let j=3;j<p.length;j+=3) {
        const x=X(p[j-3]),y=Y(p[j-2]),r=p[j-1]
        const dx=X(p[j])-x,dy=Y(p[j+1])-y,dr=p[j+2]-r
        const n=Math.ceil(Math.sqrt(dx*dx+dy*dy)*1.2)
        for(let a=0;a<=n;a++) {
          const f=a/(n||1)
          dab(x+dx*f,y+dy*f,r+dr*f,value)
        }
      }
    }
    function line(...p){stroke(-94,p)}
    function fold(...p){stroke(-60,p)}
    function gold(...p){stroke(53,p)}
    function polygon(value,...xy) {
      const xx=[],yy=[]
      for(let i=0;i<xy.length;i+=2){xx.push(X(xy[i]));yy.push(Y(xy[i+1]))}
      for(let y=Math.max(oy,Math.ceil(Math.min(...yy)));y<=Math.min(oy+511,Math.max(...yy));y++) {
        const hit=[]
        for(let i=0,j=xx.length-1;i<xx.length;j=i++) {
          if((yy[i]>y)!==(yy[j]>y)) hit.push(xx[i]+(xx[j]-xx[i])*(y-yy[i])/(yy[j]-yy[i]))
        }
        hit.sort((a,b)=>a-b)
        for(let j=0;j<hit.length;j+=2)
          paper.fill(128+value,y*W+Math.max(ox,Math.ceil(hit[j])),y*W+Math.min(ox+256,Math.ceil(hit[j+1])))
      }
    }
    function dry(x,y,width,length,tilt,density=75,strength=1) {
      // Sparse torn fibres in a tilted plume with a denser leading edge.
      for(let i=0;i<density;i++) {
        const u=rand()*2-1, v=(rand()+rand()+rand()-1.5)*.60
        const rx=x+u*width*(1-Math.abs(v))*.72+v*tilt,ry=y+v*length
        const r=(.32+1.48*rand()**3)*(1-.5*Math.abs(u))
        const reach=(.10+2.8*rand()**5)*Math.min(1,length*.12)
        const pen=(rand()<.12?-46:(.26+rand()*.74)*106)*strength
        stroke(pen,[rx,ry,r*.12,rx+tilt*reach/length,ry+reach,r,
          rx+tilt*reach*1.5/length+.42*rand(),ry+reach*1.5,r*.09])
      }
    }
    function hatch(x,y,dx,dy,gap,number,pressure=-61) {
      for(let i=0;i<number;i++) {
        const f=.52+.48*rand()
        stroke(pressure,[x+i*gap,y,.1,x+dx*.34+i*gap,y+dy*.34,1.4,
                          x+dx*f+i*gap,y+dy*f,.07])
      }
    }
    function seam(x,y,a,b,n=24) {
      for(let i=0;i<n;i++) {
        const t=i/n
        stroke(48,[x+(a-x)*t,y+(b-y)*t,1.4,x+(a-x)*(t+.61/n),y+(b-y)*(t+.61/n),1])
      }
    }
    // Three-quarter wool. Single breasted front, welt pockets and worn split hem.
    // Separate bias tape, used only for neck and sleeve returns. Keep
    // the middle of the otherwise empty first tile neutral for skin.
    tile(0)
    fold(32,2.6,.47,45,2.6,.88,60,2.6,.57)
    gold(32,5.8,.33,47,5.8,.75,60,5.8,.24)
    line(32,8.6,.83,46,8.6,1.1,60,8.6,.79)
    tile(1,9)
    fold(45,19,.2,45.6,45,1.5,46,79,.82,46,99,.85)
    line(9,12,.14,12,24,1.1,10,37,.18)
    line(91,12,.07,88,23,1.58,90,36,.05)
    fold(86,26,.22,88,31,1.85,86,34,.04)
    fold(8,42,.22,16,39,.97,23,39,.06)
    line(3,57,.07,6,68,.74,8,96,.4)
    fold(96,50,.13,89,72,.77,86,96,.22)
    line(2,98.6,.3,40,98.7,.77,98,98.8,.42)
    dry(8,92,9,22,-6,230);dry(89,95,7,14,4,123)
    dry(92,72,5,16,2,62,.56);dry(68,98,18,3,0,81,.70)
    dry(22,10,14,5,-8,48,.56)
    tile(2,8)
    line(50,1,.22,50,49,.97,50,99,.44)
    fold(9,14,.18,28,32,1.05,31,37,.07)
    fold(79,33,.14,91,21,1.1,94,16,.1)
    line(19,99,.11,24,64,.94,29,46,.14)
    line(82,99,.14,79,72,.94,74,47,.08)
    dry(92,95,7,15,3,118);dry(12,97,11,8,-3,94)
    // Elbows: compression wedges vary across the two sides.
    for(const side of [0,1]) {
      tile(3+side,10,side===1)
      fold(5,2,.1,13,14,2,24,24,.1)
      line(91,8,.18,84,23,1.58,85,32,.14)
      const y=side?49:53
      polygon(-54,6,y-19,35,y-6,78,y,49,y-1,27,y-4)
      line(7,y-19,.1,35,y-6,2.1,78,y,.22)
      polygon(-66,90,y-6,67,y+2,28,y+7,62,y+6,86,y+2)
      line(92,y-6,.1,69,y+2,2.24,30,y+7,.23)
      fold(94,y+2,.1,63,y+8,2.2,23,y+10,.08)
      polygon(-67,14,y+10,41,y+12,64,y+21,37,y+15)
      line(14,y+10,.14,40,y+13,2.15,50,y+17,.08)
      fold(66,y+17,.25,47,y+12,1.15,30,y+12,.2)
      line(14,y+18,.04,12,83,1.84,11,100,1.14)
      fold(73,y+20,.1,79,84,1.94,80,97,.14)
      line(1,96,.3,39,97,1.17,88,95,1.4)
      hatch(70,y+3,-13,2.1,3.4,5)
      dry(5,88,10,13,-4,66,.54)
      dry(16,y+5,6,9,1,42,.47)
    }
    // Pressed trousers, one crease leading down each leg.
    for(const side of [0,1]) {
      tile(5+side,8,side===1)
      line(46,1,.37,37,17,1.22,42,43,.22)
      line(66,1,.14,65,12,1.81,78,17,.15)
      fold(14,4,.14,9,13,1.71,15,21,.27)
      fold(79,20,.1,58,26,2.37,43,42,.1)
      const y=side?50:55
      polygon(-66,12,y-5,41,y,68,y+6,37,y+2)
      line(6,y-5,.09,40,y,1.69,66,y+6,.24)
      line(93,y-1,.09,63,y+5,1.9,53,y+12,.1)
      line(50,y+11,.11,44,76,1.15,44,92,.23)
      polygon(-58,8,85,33,88,64,93,31,90)
      fold(6,85,.08,31,88,1.9,65,93,.11)
      line(92,86,.1,75,92,2.2,24,96,.08)
      fold(9,94,.22,46,97,1.6,85,98,.36)
      hatch(9,90,14,3.5,3.6,4)
      dry(13,96,8,6,-4,54,.61)
    }
    tile(7,5)
    fold(9,7,.1,21,26,1.9,26,37,.22)
    line(1,23,.26,18,40,1.02,25,57,.09)
    fold(89,24,.2,77,37,1.1,73,54,.2)
    line(87,56,.14,77,65,1.29,45,71,.14)
    polygon(-43,11,63,36,71,17,68)
    fold(15,78,.07,32,73,1.34,63,74,.08)
    fold(27,87,.16,69,81,1.6,85,76,.14)
    line(5,93,.1,42,97,.88,94,94,.17)
    tile(8,12)
    for(let side of [0,1]) {
      flip=!!side
      line(12,4,1,18,32,1.72,16,70,.4,14,91,1.1)
      seam(15,6,19,68)
      line(23,32,.71,35,33,1,36,43,.78,28,46,1,21,44,.74,23,32,.75)
      fold(8,44,.12,23,57,2.1,34,60,.12)
      polygon(-63,9,71,27,67,34,58,29,69)
      fold(6,75,.13,29,73,2.2,37,69,.14)
      line(7,81,.1,20,78,1.38,34,83,.07)
      dry(8,88,9,18,-2,93)
    }
    flip=false
    line(0,93,.84,30,94,1.18,72,94,1.36,99,93,.92)
    polygon(101,4,10,15,7,25,5,26,11,21,15,24,22,15,18,13,23,10,17)
    dry(17,16,18,16,-12,237);dry(33,71,4,40,-2,152);dry(77,36,13,16,6,139,.7)
    for(const side of [0,1]) {
      tile(9+side,10,side===1)
      polygon(-48,0,10,21,22,80,27,42,34,23,28)
      polygon(-75,100,29,73,50,38,65,66,61,93,48)
      line(0,20,.24,14,37,2.9,50,39,.35)
      line(97,33,.4,68,53,2.88,37,65,.23)
      fold(23,52,.23,46,57,2.6,64,53,.4)
      line(6,68,.8,19,79,2.1,69,88,2.16,92,77,.3)
      hatch(64,65,-10,19,3,6)
      dry(19,64,9,18,7,86,.83)
    }
    tile(11,13)
    for(const x of [7,9,49,91,93]) {
      stroke(-107,[x,1,.8,x,91,1.42])
      seam(x+1,0,x+1,87,22)
    }
    seam(5,6,93,6,16);seam(11,93,88,93,17)
    dry(87,89,12,5,2,62,.79)
    for(const side of [0,1]) {
      tile(12+side,15,side===1)
      seam(9,4,12,96,48)
      line(12,4,.64,19,13,1.73,38,18,.33)
      polygon(-84,66,1,62,21,44,38,57,16)
      line(70,3,.19,65,21,1.68,45,38,.22)
      polygon(-54,92,22,53,46,81,33)
      fold(4,28,.42,21,36,1.86,27,46,.13)
      const knee=side?56:61
      polygon(-58,6,knee-11,30,knee-5,79,knee,42,knee-5,36,knee-10)
      line(6,knee-11,.14,35,knee-4,2.2,76,knee,.23)
      polygon(-76,97,knee-10,68,knee+2,18,knee+6,64,knee+6,81,knee+2)
      line(95,knee-9,.22,68,knee+2,2.2,18,knee+6,.13)
      line(11,knee+12,.13,39,knee+11,2.2,60,knee+8,.14)
      hatch(74,knee+3,-12,2.8,3.4,5)
      fold(84,74,.12,69,82,1.94,26,88,.31)
      polygon(-71,7,78,37,91,68,96,42,90)
      line(87,83,.18,59,89,2.44,43,98,.17)
      dry(side?20:74,knee+2,19,27,-11,340)
      dry(25,87,12,24,-14,251)
      dry(8,40,5,31,3,118,.79)
    }
    tile(14,7)
    fold(53,0,.3,39,33,2.03,22,85,.3)
    polygon(-59,42,0,47,32,47,86,54,29)
    line(68,0,.18,69,35,2.08,75,98,.24)
    polygon(-78,13,90,32,54,19,93)
    line(0,97,.5,48,97,1.06,100,97,1)
    dry(40,78,34,18,-17,112,-.89)
    dry(72,55,22,5,-1,122,-.74)
    tile(15,10)
    polygon(-53,7,13,38,50,82,67,35,34)
    fold(93,3,.4,67,24,2.68,49,74,.3)
    line(1,77,.15,32,88,2,65,91,1.28,98,84,.2)
    hatch(4,12,14,37,4,5)
    dry(15,60,19,34,18,216)
    // Short coat and two untrimmed culotte legs.
    tile(16,9)
    fold(10,0,.16,14,25,1.62,27,55,.08)
    fold(87,7,.12,82,35,1.02,77,42,.08)
    line(17,52,.16,22,61,1.2,24,93,.2)
    line(93,62,.17,79,74,1.51,69,81,.15)
    fold(7,78,.17,20,83,1.57,37,86,.23)
    line(1,93,1.24,42,95,1.22,81,94,.86,99,92,1.05)
    dry(82,78,8,19,1,88,.62)
    for(const side of [0,1]) {
      tile(17+side,10,side===1)
      const x=side?2:-1
      line(4,2,.37,9,9,1.16,11,22,.35)
      line(21,0,.46,24,8,1.57,19,29,.26)
      polygon(-55,32+x,0,29+x,17,24+x,78,34+x,19)
      line(32+x,1,.38,29+x,17,1.36,24+x,78,.22)
      fold(40,1,.14,41,7,1.56,36,21,.06)
      line(61,1,.72,58,10,1.89,55,33,.1)
      polygon(-77,69,3,66,26,60,98,69,43,67,17)
      line(70,4,.1,67,28,1.6,60,98,.21)
      line(90,4,.1,92,20,1.53,82,76,.21)
      fold(39,99,.12,45,73,1.1,47,52,.11)
      fold(1,97,.68,49,98,1.23,99,97,.68)
      dry(6,95,7,15,3,71,.52)
    }
    tile(19,8)
    polygon(-41,1,0,39,32,49,76,56,98,49,31)
    fold(20,3,.14,44,33,2.78,57,95,.14)
    line(80,0,.32,77,22,1.76,87,90,.14)
    dry(84,91,13,13,7,86,.49)
    for(const side of [0,1]) {
      tile(20+side,11,!!side)
      line(0,8,.12,3,22,1.18,2,51,1.2,2,98,.39)
      line(47,14,.12,43,31,1.16,53,72,.18)
      polygon(-62,12,39,18,58,22,91,23,73)
      fold(27,43,.11,24,69,.99,24,95,.39)
      polygon(-46,42,56,37,99,41,90)
      line(92,39,.1,94,63,1.3,91,98,.09)
      line(3,97,.5,49,98,.84,97,98,1.05)
      dry(6,86,8,29,2,480,1.09);dry(92,90,9,26,-3,289,1.04)
      dry(14,96,12,9,5,226);dry(33,98,33,3,-4,125,.84)
      dry(17,47,5,16,-4,96,.66)
    }
    tile(22,11)
    line(23,3,.28,17,21,1.15,12,77,.26)
    line(83,5,.26,86,26,1.05,94,83,.28)
    fold(64,4,.25,67,28,.94,77,78,.17)
    polygon(-39,29,27,20,93,24,78)
    fold(19,22,.17,14,57,.91,11,90,.36)
    dry(13,74,9,34,-10,181,.81)
    dry(87,62,14,28,8,105,.59)
    tile(23,9)
    line(43,32,.44,46,77,1.2,45,96,.54)
    fold(5,40,.17,16,54,1.2,27,74,.17)
    fold(91,37,.11,78,59,1.35,78,75,.12)
    line(13,73,1.1,29,75,1.8,35,75,1.3)
    line(66,75,1.2,85,73,1.62)
    seam(16,74,34,76,9)
    tile(24,4)
    polygon(-56,2,2,45,51,58,92,52,43)
    line(20,2,.24,40,23,2.16,54,69,.29)
    fold(1,24,.14,27,41,2.2,43,67,.18)
    polygon(54,57,12,76,44,81,93,68,49)
    fold(92,4,.12,71,24,1.54,64,69,.11)
    fold(13,90,.15,41,81,1.92,99,87,.22)
    tile(25,4)
    // Lacquer reflections have deliberately sharp ends and a thin dark welt.
    line(0,68,.49,27,72,2.78,57,73,2.97,93,69,1.82,99,65,.53)
    polygon(117,12,89,19,79,28,77,56,78,40,81,29,83,22,89)
    polygon(94,9,82,11,78,17,75,35,75,15,78)
    polygon(125,58,89,65,86,83,84,80,88,65,88)
    stroke(116,[6,79,.13,11,88,3.8,28,96,2.53,82,96,.11])
    gold(26,62,.22,38,65,3.4,77,63,.14)
    seam(9,70,93,72,21)
    tile(26,11)
    line(1,66,1.8,35,73,3.5,73,72,3.1,99,68,.93)
    line(1,68,1.8,35,75,2.1,73,74,2,99,70,1.42)
    seam(9,69,91,73,18)
    dry(28,86,27,12,13,451,1.06);dry(72,93,25,9,-12,184,.8)
    stroke(83,[12,72,.1,18,76,3.1,45,81,3.4,67,79,.32])
    stroke(-88,[12,87,1.1,17,91,2.6,53,97,2.7,97,94,.13])
    tile(27,9)
    line(27,1,1.8,29,55,2.7,22,87,.22)
    line(70,1,1.81,71,57,2.61,69,88,.14)
    seam(23,0,26,73,21);seam(78,0,75,73,21)
    polygon(-61,3,64,49,82,37,75)
    fold(98,68,.15,55,77,2.9,16,90,.22)
    dry(21,86,11,11,10,71,.87)
    tile(28,3)
    line(7,0,.71,13,33,1.68,6,80,.33)
    line(71,1,.77,74,54,2.2,69,82,1.31,38,97,1.15)
    hatch(81,65,-10,18,3.07,5,-37)
    fold(3,72,.25,27,79,1.33,44,84,.07)
    tile(29,0)
    stroke(-53,[23,3,.17,28,21,1.32,52,39,.15])
    stroke(-54,[78,22,.06,69,31,1.47,62,64,.13])
    stroke(-57,[17,59,.22,24,74,1.74,43,91,.11])
    hatch(24,43,4,5,3.2,4,-42)
    tile(30)
    stroke(-69,[11,2,.17,24,17,1.88,39,39,.22])
    stroke(-61,[46,29,.1,54,63,1.29,54,90,.1])
    stroke(-66,[64,40,.17,74,67,1.55,75,91,.13])
    stroke(-59,[0,56,1.05,19,63,1.83,29,78,.29])
    tile(31)
    for(let i=0;i<27;i++) {
      const x=rand()*99,y=24+11*rand()+6*Math.cos(x*.29)
      const f=rand()*28+16
      stroke(i%3?36:-62,[x,y-14,.15,x+1,y,1.27+rand()*2.4,x+2,y+f,.1])
    }
    // Each mouth is anchored to the eye–chin interval on a separate UV island.
    for(let i=0;i<4;i++) {
      tile(32+i)
      const corner=i===1?27:i===2?35:36, smile=[-1,5,1,-2][i]
      if(i===2) polygon(-65,35,63,45,59,50,60,55,59,66,63,55,68,45,68)
      stroke(-112,[corner,63-smile,.48,44,62,3.5,50,63,3.7,57,62,3.38,100-corner,63-.5*smile,.62])
      if(i===1) stroke(-92,[29,56,.45,27,60,2.1,29,62,.52])
      stroke(i===2?-68:-44,[42,68,.1,50,69,2.67,59,68,.06])
      stroke(-42,[44,46,.15,48,48,1.47,54,47,.1])
      if(i===0) stroke(-45,[77,16,.12,78,25,1.39,75,36,.15])
    }
    // Each chin touches the neck at its own height and width.
    for(let i=0;i<4;i++){
      tile(36+i)
      const w=[16,26,9,18][i], depth=[62,56,58,59][i]
      polygon(-71,0,23,50-w,46,50+w,46,100,25,50+w,depth-5,52,depth,43,depth-1)
      stroke(-81,[4,29,.2,50-w,depth-6,1.72,51,depth,1.47,50+w,depth-5,.7,95,30,.13])
      hatch(43,49,12,depth-46,2.04,9,-93)
      stroke(-49,[4,26,.14,12,51,1.64,31,77,.07])
      stroke(-59,[94,30,.18,85,52,1.26,58,82,.13])
      hatch(13,46,9,15,2.1,5,-33)
    }
    cached=paper
    return paper
  }
  return {atlas}
})()
if(typeof module!=='undefined') module.exports=Pigment
