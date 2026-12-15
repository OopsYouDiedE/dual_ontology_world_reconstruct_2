"""Controlled motion / texture experiment for the four original figures.

No reference-video pixels or downloaded performances. Geometry, intrinsics
and the one-dimensional motion family are known. Frame values are hidden
from the silhouette tracker. The separate colour test measures texture
transfer at a fixed geometry, so pose errors do not count as UV errors.
"""
from pathlib import Path
import argparse
import json
import math
import time

import numpy as np
import torch
import torch.nn.functional as F
import nvdiffrast
import nvdiffrast.torch as dr
from PIL import Image

from measure import OUT,read_buffer

WORK=OUT.parents[2]/'artifacts/figure_fit'
MODELS=OUT/'models'
CAST=['detective','hale','quer','lucian']
CAMERAS=[15,60,105,150,195]
H,W=512,320
DEV='cuda'
SPAN=2.07


def tensor(a):
    return torch.as_tensor(a,device=DEV,dtype=torch.float32)


def sample(tex,coords,mode='linear'):
    # Row 0 in an image is its top. Interpolation always receives UVs
    # in that same row order. Raster projections use OpenGL bottom-up.
    return dr.texture(tex,coords.contiguous(),filter_mode=mode,boundary_mode='clamp')


def photo(path):
    with Image.open(path) as im:
        return tensor(np.asarray(im.convert('RGB'),dtype=np.float32))[None]


def load(key):
    info,data,start=read_buffer(key)
    n,t=info['count'],info['edgeCount']
    def array(tag,offset,shape):
        return np.frombuffer(data,tag,int(np.prod(shape)),start+offset).reshape(shape).copy()
    pos=tensor(array('<i2',0,(n,3)))/10000.
    end=tensor(array('<i2',25*n+13*t,(n,3)))/10000.
    uv=tensor(array('<u2',21*n,(n,2)))/65535.
    idx=array('<i4',25*n,(t,3))
    used=[]
    labels=[]
    for offset,(show,hexcode,size,panel,brush) in info['batches'].items():
        if '1' not in show:
            continue
        first=int(offset)//3
        used.append(idx[first:first+size//3])
        value=[*bytes.fromhex(hexcode),int(brush in ['portrait','helix','throat']),
               int(brush=='crown'),int(brush in ('cloth','leather')),int(brush=='cloth')]
        labels.extend([value]*(size//3))
    return (info,pos,end,uv,torch.from_numpy(np.concatenate(used)).to(DEV),tensor(labels))


class Figure:
    def __init__(self,key,ctx):
        self.key,self.ctx=key,ctx
        self.info,self.pos,self.delta,self.uv,self.tri,self.labels=load(key)
        self.face=photo(MODELS/(key+'_skin.png'))
        self.hair=photo(MODELS/(key+'_locks.png'))
        self.ink=photo(MODELS/'pigment.png')
        self.hash=dr.antialias_construct_topology_hash(self.tri)

    def clip(self,t,yaw):
        p=self.pos+t*self.delta
        x,y,z=p.unbind(-1)
        a=math.radians(yaw)
        c,s=math.cos(a),math.sin(a)
        return torch.stack(((c*x+s*y)*2*H/(SPAN*W),(z-.93)*2/SPAN,
                            (c*y-s*x)*.8,torch.ones_like(z)),1)[None]

    def raster(self,clip,res=(H,W)):
        return dr.rasterize(self.ctx,clip.contiguous(),self.tri,res,grad_db=False)[0]

    def mask(self,t,angle):
        clip=self.clip(t,angle)
        rast=self.raster(clip,(H//2,W//2))
        binary=(rast[...,3:]>0).float()
        return dr.antialias(binary,rast,clip,self.tri,topology_hash=self.hash)

    def track(self,frames):
        """Coarse silhouette registration then continuous edge derivatives.

        Perturb the source masks by one pixel on alternating frames to
        avoid benchmarking the tracker only against its own rasterizer.
        """
        grid=torch.linspace(0,1,17,device=DEV)
        table=torch.cat([self.mask(t,CAMERAS[0]) for t in grid])
        def iou(batch,mask):
            a,b=batch>.5,mask>.5
            return (a&b).sum((1,2,3))/(a|b).sum((1,2,3)).clamp(min=1)
        def coarse(x):
            return F.avg_pool2d(x.permute(0,3,1,2),4,4)
        result=[]
        for j,truth in enumerate(frames):
            seg=self.mask(float(truth),CAMERAS[0])
            source=torch.roll(seg,shifts=((j*5)%3-1,(j//2)%3-1),dims=(1,2))
            g=coarse(source)
            loss=((coarse(table)-g)**2).mean((1,2,3))
            initial=int(torch.argmin(loss))
            t=grid[initial].detach().clone().requires_grad_(True)
            best=t.detach().clone()
            value=loss[initial]
            # Projected scalar descent using the CUDA coverage gradient.
            for step in [.032,.019,.012,.008,.005,.003,.002,.001]:
                error=((coarse(self.mask(t,CAMERAS[0]))-g)**2).mean()
                if error.detach()<value:
                    best=t.detach().clone()
                    value=error.detach()
                grad=torch.autograd.grad(error,t)[0]
                assert torch.isfinite(grad)
                t=(t.detach()-step*grad.sign()).clamp(0,1).requires_grad_(True)
            base=float(iou(table[0:1],source)[0])
            score=float(iou(self.mask(best,CAMERAS[0]),source)[0])
            result.append([round(float(truth),5),round(float(best),5),round(base,5),round(score,5)])
        return result

    def surface(self,t,angle):
        clip=self.clip(t,angle)
        rast=self.raster(clip)
        mask=rast[...,3:4]>0
        ids=(rast[...,3].long()-1).clamp(min=0)
        attr=self.labels[ids]
        uv=dr.interpolate(self.uv[None],rast,self.tri)[0]
        color=attr[...,:3]
        paint=sample(self.ink,uv)[...,:1]-128
        ink=torch.where(paint>0,tensor([249,203,150]),tensor([27,20,24]))
        color=torch.lerp(color,ink,(paint.abs()/127).clamp(max=1)*attr[...,5:6])
        color=torch.where(attr[...,3:4]>0,sample(self.face,uv),color)
        color=torch.where(attr[...,4:5]>0,sample(self.hair,uv),color)
        cloth=(attr[...,6:7]>.5)&mask
        # Controlled moving fold on the SAME material over time. The
        # position follows tile UV, not a screen-space patch. Only moving
        # garments have a residual. Its location is unknown to transfer().
        u,v=(uv[...,0:1]*8)%1,(uv[...,1:2]*5)%1
        phase=2*math.pi*(.38*t+.6*u+.18*torch.sin(7*v))
        fold=(v-.53-.125*torch.sin(phase))/.061
        mark=42*torch.exp(-fold**2)-31*torch.exp(-((fold-1.26)*1.23)**2)
        tint=mark*t*tensor([1.,.81,.64])*cloth
        true=(color+tint).clamp(0,255)
        return dict(color=color,true=true,body=mask,cloth=cloth,rast=rast,
                    id=ids,depth=rast[...,2:3],clip=clip)

    def transfer(self,src,dst):
        # Visible surface points are mapped into the source camera separately
        # for EACH frame. Different faces sharing an ink tile remain distinct.
        projection=dr.interpolate(src['clip'][...,:3].contiguous(),dst['rast'],self.tri)[0]
        uv=projection[...,:2]*.5+.5
        inside=((uv>=0)&(uv<=1)).all(-1,keepdim=True)
        raw=sample(src['rgb'],uv)
        # Compare single-camera texture against its depth-aware variant.
        # No ground-truth target colours enter the visibility calculation.
        matter=sample(src['body'].float(),uv)
        depth=sample(src['depth'].contiguous(),uv,'nearest')
        err=(projection[...,2:3]-depth).abs()
        visible=inside&(matter>.999)&(err<.007)
        fallback=dst['color']
        covered=torch.where(visible,raw,fallback)
        # Only write back changes on an observed patch of the same garment.
        # Cancel the old projected linework before transporting the residual.
        confidence=sample(src['cloth'].float(),uv)
        update=visible&dst['cloth']&(confidence>.999)
        diff=sample(src['residue'],uv)
        delta=torch.where(update,diff,0.)
        hybrid=(fallback+delta).clamp(0,255)
        return dict(fixed=fallback,direct=raw,visible=covered,hybrid=hybrid),visible,update

    def plates(self):
        """Independent check on the drawn action studies at full resolution."""
        from register_motion import masks,silhouette,compare
        g=self.info['gesture']
        rows=[]
        for i,(left,mask) in enumerate(masks(self.key)):
            rows.append([round(compare(silhouette(self,g,g['cameras'][i],left,mask.shape,t),mask),5)
                         for t in (0.,1.)])
        return rows


def frame_to_array(x,mask):
    img=torch.where(mask,x,tensor([248,232,207])).clamp(0,255)
    return img[0].flip(0).round().byte().cpu().numpy()


def evaluate(key,ctx,frames,dump):
    b=Figure(key,ctx)
    tracks=b.track(frames)
    print(key,'track',tracks[0],tracks[-1],flush=True)
    refs=b.plates()
    print(key,'study mask IoU',refs,flush=True)
    sums={str(a):[] for a in CAMERAS}
    rows=[]
    with torch.no_grad():
        for j,t in enumerate(frames):
            src=b.surface(float(t),CAMERAS[0])
            src['rgb']=torch.where(src['body'],src['true'].round(),tensor([248.,232.,207.]))
            src['residue']=torch.where(src['cloth'],src['rgb']-src['color'],0.)
            if dump:
                Image.fromarray(frame_to_array(src['rgb'],src['body'])).save(WORK/f'{key}_{j:03}.png')
            for angle in CAMERAS:
                dst=src if angle==CAMERAS[0] else b.surface(float(t),angle)
                outputs,seen,update=b.transfer(src,dst)
                people,cloth=dst['body'],dst['cloth']
                values=[(seen&people).sum()/people.sum(),update.sum()/cloth.sum()]
                for active in [cloth,people]:
                    for output in outputs.values():
                        values.append(((output-dst['true']).abs()*active).sum()/(3*active.sum()))
                sums[str(angle)].append(torch.stack(values).cpu().numpy())
                if j==len(frames)-1:
                    # One row per angle. Include the input, target and every
                    # tested output, all rendered from the same native faces.
                    montage=[frame_to_array(src['rgb'],src['body']),frame_to_array(dst['true'],people)]
                    montage.extend(frame_to_array(img,people) for img in outputs.values())
                    rows.append(np.concatenate(montage,axis=1))
    out=WORK/(key+'-video.png')
    Image.fromarray(np.concatenate(rows,axis=0)).save(out)
    table={a:np.mean(rows,axis=0).astype(float).round(5).tolist() for a,rows in sums.items()}
    return dict(motion=tracks,study=refs,views=table)


def main():
    p=argparse.ArgumentParser()
    p.add_argument('--cast',nargs='+',default=CAST,choices=CAST)
    p.add_argument('--frames',type=int,default=17)
    p.add_argument('--dump',action='store_true')
    p.add_argument('--tag',default='video')
    args=p.parse_args()
    assert args.frames>=3
    WORK.mkdir(parents=True,exist_ok=True)
    ctx=dr.RasterizeCudaContext()
    started=time.monotonic()
    frames=(1-np.cos(np.linspace(0,math.pi,args.frames)))/2
    result={}
    for key in args.cast:
        result[key]=evaluate(key,ctx,frames,args.dump)
    stats=dict(gpu=torch.cuda.get_device_name(),torch=torch.__version__,nvdiffrast=nvdiffrast.__version__,
               source=CAMERAS[0],resolution=[W,H],frames=args.frames,angles=CAMERAS,
               fields=['coverage','update','fixed','direct','visible','hybrid',
                       'allFixed','allDirect','allVisible','allHybrid'],values=result)
    (WORK/(args.tag+'.json')).write_text(json.dumps(stats,indent=2),'utf8')
    print('Mean by angle',*stats['fields'])
    for a in CAMERAS:
        mean=np.mean([r['views'][str(a)] for r in result.values()],axis=0)
        print(a,np.round(mean,4))
    print('Time',round(time.monotonic()-started,2),'s')


if __name__=='__main__':
    main()
