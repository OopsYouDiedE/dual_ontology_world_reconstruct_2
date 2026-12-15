"""Optional silhouette refinement for the 16 illustrated action cameras.

Always solve geometry from joint observations first. Freeze geometry here.
Use native-sized masks and a robust penalized search within each plate's
own angular envelope. The final numbers describe registration, not a
held-out score. Neither side labels nor camera parity are swapped.
"""
from pathlib import Path
import argparse
import json
import math
import re

import numpy as np
import torch
from PIL import Image
from scipy import ndimage as ndi
import nvdiffrast.torch as dr

from measure import OUT
from action_views import score
from video_probe import tensor,Figure,CAST,WORK

PAD=96


def masks(key):
    text=(OUT/'studies.js').read_text('utf8')
    edges=json.loads(re.search(key+r':(\[[0-9,]+\])',text).group(1))
    with Image.open(OUT/'studies'/(key+'_pose.png')) as im:
        image=np.asarray(im.convert('RGB'),float)
    for i in range(4):
        view=image[:,edges[i]:edges[i+1]]
        bg=np.median(view[:12],axis=(0,1))
        ink=np.linalg.norm(view-bg,axis=-1)>42
        ink=ndi.binary_closing(ink,iterations=1)
        blob,count=ndi.label(ink)
        ink=(np.bincount(blob.ravel())[blob]>110)&(blob>0)
        # Only restore small islands of light fabric. A drawn floor contact
        # can close a loop between two boots, enclosing a large patch of
        # paper. Including that negative space rewards a collapsed stride.
        holes,_=ndi.label(ndi.binary_fill_holes(ink)&~ink)
        area=np.bincount(holes.ravel())
        ink|=(holes>0)&(area[holes]<.006*ink.size)
        yield edges[i]-PAD,tensor(np.pad(ink,((0,0),(PAD,PAD))))>.5


def projection(b,g,lens,left,size,t=1.):
    h,w=size
    tx,ty,zoom,yaw,tilt=lens
    a,d=map(math.radians,[yaw,tilt])
    ca,sa,cb,sb=math.cos(a),math.sin(a),math.cos(d),math.sin(d)
    x,y,z=(b.pos+t*b.delta).unbind(-1)
    k=zoom/g['scale']
    u=tx-left+k*(x*ca+y*sa)
    v=ty+zoom*(g['foot']-g['origin'][1])*cb+k*(-z*cb+(x*sa-y*ca)*sb)
    p=torch.stack((2*u/w-1,1-2*v/h,(y*ca-x*sa)*.8,torch.ones_like(z)),1)[None]
    return b.raster(p,(h,w))


def silhouette(b,g,lens,left,size,t=1.):
    return projection(b,g,lens,left,size,t)[0,:,:,3].flip(0)>0


def compare(a,b):
    return float((a&b).sum()/(a|b).sum().clamp(min=1))


def register(b,g,i,first,left,mask):
    box=np.array([18,18,.041,11,8],float)
    lower,upper=first-box,first+box
    center=(0,44,90,137)[i]
    lower[3],upper[3]=max(lower[3],center-15),min(upper[3],center+15)
    base_error=score(g,g['joints'],b.key)['perView'][i]
    def cost(cam):
        delta=((cam-first)/box)
        if np.any(cam<lower) or np.any(cam>upper):
            return -1.,0.,0.
        # Dampen the temptation to change an otherwise correct limb
        # orientation merely to fill a missing coat tail or scarf.
        p=dict(g)
        p['cameras']=list(g['cameras'])
        p['cameras'][i]=cam.tolist()
        err=score(p,g['joints'],b.key)['perView'][i]
        if err>base_error+1.25:
            return -1.,0.,err
        match=compare(silhouette(b,g,cam,left,mask.shape),mask)
        return match-.0018*err-.0075*(delta@delta),match,err
    best=first.copy()
    initial=state=cost(first)
    for size in [.72,.42,.25,.13,.066,.032]:
        for _ in range(2):
            old=best.copy()
            for j in (3,2,0,1,4):
                step=np.eye(5)[j]*box*size
                for q in [best+step,best-step]:
                    f=cost(q)
                    if f[0]>state[0]:
                        state,best=f,q
            if np.array_equal(old,best):break
    return best.round(5).tolist(),[round(float(x),5) for x in (initial[1],state[1],initial[2],state[2])]


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--write',action='store_true')
    args=parser.parse_args()
    ctx=dr.RasterizeCudaContext()
    output={}
    for key in CAST:
        b=Figure(key,ctx)
        g=b.info['gesture']
        first=g.get('jointCameras',g['cameras'])
        g=dict(g,cameras=first)
        lenses,report=[],[]
        for i,(left,mask) in enumerate(masks(key)):
            lens,pair=register(b,g,i,np.array(first[i]),left,mask)
            print(key,i,*pair,lens,flush=True)
            lenses.append(lens)
            report.append(pair)
        output[key]=dict(anchor=first,cameras=lenses,comparison=report)
    path=Path(__file__).with_name('motion_cameras.json') if args.write else WORK/'motion-cameras.json'
    path.write_text(json.dumps(output,indent=1)+'\n','utf8')


if __name__=='__main__':
    main()
