/* All lengths use the same head-height scale in both releases. */
function portraitChecks(m){
  const {Eye,Chin,Scalp}=m.info.points
  const h=Scalp[2]-Chin[2]
  const isolate=['head','lids','eyes','neck']
  return [0,0,36,61].map((yaw,i)=>{
    const face=i===0
    const a=yaw*Math.PI/180
    return {yaw,light:yaw-38,span:h*(face?1.42:i===1?.65:.56),
      center:Eye[2]+h*(face?-.008:.012),
      shift:Scalp[1]*Math.sin(a)-(i>1?h*.32*Math.sin(a):0),
      isolate:face?[...isolate,'hair']:isolate,outline:.58,clay:i===3}
  })
}
if(typeof module!=='undefined')module.exports=portraitChecks
