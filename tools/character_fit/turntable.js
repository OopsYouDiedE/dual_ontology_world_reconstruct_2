/* Render the published meshes into a short turntable. No image warping.
   node tools/character_fit/turntable.js path/to/ffmpeg */
'use strict'
const {spawn}=require('node:child_process')
const {once}=require('node:events')
const path=require('node:path')
const {model,png,studio,heroes}=require('./proof.js')
const Ink=require(path.join(studio,'ink.js'))
const w=438,h=796,width=w*4,N=192
const output=path.join(studio,'models')
const cast=heroes.map(model)

function frame(gesture,yaw) {
  const rgba=Buffer.alloc(width*h*4)
  for(const [i,body] of cast.entries()){
    const scene=Ink.render(body,{width:w*2,height:h*2,span:2.04,gesture,yaw,light:yaw-38})
    const bytes=Ink.print(scene,2)
    for(let y=0;y<h;y++)rgba.set(bytes.subarray(y*w*4,(y+1)*w*4),4*(width*y+i*w))
  }
  return rgba
}

async function main(){
  const ff=spawn(process.argv[2]||'ffmpeg',['-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgba',
    '-s',width+'x'+h,'-framerate','24','-i','pipe:0','-an','-c:v','libx264','-threads','4',
    '-crf','16','-preset','medium','-pix_fmt','yuv420p','-movflags','+faststart',
    path.join(output,'ensemble.mp4')],{windowsHide:true,stdio:['pipe','ignore','inherit']})
  const exit=once(ff,'exit')
  const ease=t=>.5-.5*Math.cos(Math.PI*Math.min(1,Math.max(0,t)))
  for(let i=0;i<N;i++){
    const pose=ease((Math.min(N-i,i)-3)/27)
    const yaw=360*ease((i-22)/(N-44))
    const picture=frame(pose,yaw)
    if(i===36)png(path.join(output,'company.png'),picture,width,h)
    if(i%24===0)console.log('Frame',i,'/',N)
    if(!ff.stdin.write(picture))await once(ff.stdin,'drain')
  }
  ff.stdin.end()
  const [code]=await exit
  if(code!==0)throw Error('ffmpeg returned '+code)
  console.log('Turntable complete')
}
main().catch(e=>{console.error(e);process.exitCode=1})
