// Render the same model buffers and shader as the interactive turntable.
const {studio,heroes,model,png}=require('./proof.js')
const Ink=require(studio+'/ink.js')
const motion=require(studio+'/body_motion.js')
const cast=heroes.map(model)
function draw(path,rows,w,h,samples=2,amount=1) {
  const W=w*cast.length,H=h*rows.length
  const all=new Uint8ClampedArray(W*H*4)
  for(const [r,[action,yaw,tilt=0,bones=false]] of rows.entries())for(const [i,m] of cast.entries()){
    const view=Array.isArray(yaw)?yaw[i]:yaw
    const pose=Array.isArray(action)?action[i]:action==='portrait'?'wave':action
    const options={width:w*samples,height:h*samples,bodyOnly:true,bodyHair:true,bodyArt:true,
      layer:4,outline:.94,sun:35,light:Ink.studyLight(view),yaw:view,tilt,
      shift:pose==='brace'?-.23*amount*Math.sin(view*Math.PI/180):0,posedBody:motion.deform(m,pose,amount)}
    if(bones)options.rig=motion.skeleton(m,pose,amount)
    if(action==='portrait'){
      options.center=m.info.points.Crown[2]-.248
      options.span=.649
      options.outline=.57
      options.shift=.012
    }
    const scene=Ink.render(m,options)
    const data=Ink.print(scene,samples)
    for(let y=0;y<h;y++)all.set(data.subarray(y*w*4,(y+1)*w*4),4*((r*h+y)*W+i*w))
  }
  if(path)png(path+'.png',all,W,H)
  return all
}
if(process.argv[2]==='movie'){
  // Each segment starts at bind, eases to a pose and returns to bind.
  const {spawn}=require('node:child_process')
  const {once}=require('node:events')
  async function film(){
    const output=studio+'/evidence/body-motion.mp4'
    const ff=spawn(process.argv[3]||'ffmpeg',['-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgba',
      '-video_size','1600x720','-framerate','24','-i','pipe:0','-c:v','libx264','-threads','4','-preset','fast',
      '-pix_fmt','yuv420p','-crf','16','-movflags','+faststart',output],{windowsHide:true,stdio:['pipe','ignore','inherit']})
    const exit=once(ff,'close')
    for(const row of [['walk',-35],['brace',45],['wave',0]]){
      for(let f=0;f<64;f++){
        const t=Math.min(1,f/24,(63-f)/24)
        const pixels=draw(null,[row],400,720,2,t*t*(3-2*t))
        if(!ff.stdin.write(pixels))await once(ff.stdin,'drain')
      }
      console.log(row[0])
    }
    ff.stdin.end()
    if((await exit)[0])throw Error('ffmpeg returned an error')
  }
  film().catch(e=>{console.error(e);process.exitCode=1})
}else if(process.argv[2]==='draft'){
  draw('artifacts/figure_fit/body-actions',[['signature',[56,23,-39,-17]],['walk',-35],['brace',45],['wave',0]],275,464)
}else{
  draw(studio+'/evidence/body-rig',[[['signature','brace','wave','walk'],[56,45,0,-35],0,true]],452,806)
  draw(studio+'/evidence/body-portrait',[['portrait',20]],600,550)
  draw(studio+'/evidence/body-signature',[['signature',[56,23,-39,-17]]],463,820)
  draw(studio+'/evidence/body-actions',[['walk',-35],['brace',45],['wave',0]],412,720)
}
