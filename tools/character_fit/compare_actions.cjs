const {studio,model,png}=require('./proof.js')
const ink=require(studio+'/ink.js'),rig=require(studio+'/body_motion.js')
const w=432,h=422,W=4*w, H=h*3
const data=new Uint8ClampedArray(W*H*4)
for(const [r,[name,yaw]] of [['wave',-10],['brace',-72],['brace',138]].entries())for(const [i,key] of ['hale','hale','quer','quer'].entries()){
 const m=model(key),p=m.info.points,v=rig.deform(m,name,1,i%2)
 const view=ink.render(m,{bodyOnly:true,bodyHair:true,bodyArt:true,layer:4,posedBody:v,light:yaw-38,yaw,sun:25,width:w*2,height:h*2,span:name==='wave'?.845:.99,center:name==='wave'?p.Sternum[2]-.02:p.Pelvis[2]-.25,shift:name==='wave'?.115:-.178*Math.sin(yaw*Math.PI/180),clay:true,outline:.27})
 const b=ink.print(view,2)
 for(let y=0;y<h;y++)data.set(b.subarray(y*w*4,(y+1)*w*4),4*((r*h+y)*W+i*w))
}
png(studio+'/evidence/body-corrections.png',data,W,H)
