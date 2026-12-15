"""Bake only cloth micro-contrast from the four registered action paintings.

Each shot contributes through the actual garment triangles and their UVs.
Masks are eroded in image space before forward splatting. Nothing unseen
is filled, and intensity zero always means 'keep the base illustration'.
"""
from pathlib import Path
import json
import numpy as np
import torch
import nvdiffrast.torch as dr
from scipy import ndimage as ndi
from PIL import Image

from register_motion import masks,projection,PAD
from video_probe import Figure,OUT,MODELS,CAST,WORK

WIDTH,HEIGHT=1024,1280


def contact(tile,t):
    # Normalised arc along the pattern. Leave collar, cuffs, shoes,
    # belt, metal hardware and the top of each shoulder untouched.
    def band(mid,r):
        return np.clip((r-np.abs(t-mid))*10,0.,1.)
    a=np.zeros_like(t)
    for ids,y,r in [([1,2],.76,.23),([3,4],.58,.33),([5,6,12,13],.59,.29),
                      ([8,16],.65,.29),([9,10,15,19],.50,.43),
                      ([17,18],.61,.36),([20,21],.76,.22),([22,24],.55,.29)]:
        a+=np.isin(tile,ids)*band(y,r)
    # The pale towel has its own crease drawing. Projecting the dark
    # trouser edge onto it makes a false stain.
    return a


def splat(uv,delta,w):
    # Bilinear contributions, then renormalise per texel, not per view.
    x=WIDTH*uv[:,0]-.5
    y=HEIGHT*uv[:,1]-.5
    j,i=np.floor(x).astype(int),np.floor(y).astype(int)
    acc=np.zeros((2,HEIGHT*WIDTH))
    for u in [0,1]:
        for v in [0,1]:
            a=w*(1-np.abs(x-j-u))*(1-np.abs(y-i-v))
            k=(i+v)*WIDTH+j+u
            np.add.at(acc[0],k,a*delta)
            np.add.at(acc[1],k,a)
    return acc.reshape(2,HEIGHT,WIDTH)


def bake(key,ctx):
    figure=Figure(key,ctx)
    action=figure.info['gesture']
    assert 'jointCameras' in action, 'Run camera registration and repack before baking folds.'
    report=[]
    with Image.open(OUT/'studies'/(key+'_pose.png')) as im:
        source=np.asarray(im.convert('RGB'),np.float32)
    plots=[]
    for i,(x0,body) in enumerate(masks(key)):
        h,w=body.shape
        rgb=np.pad(source[:,x0+PAD:x0+w-PAD],((0,0),(PAD,PAD),(0,0)),mode='edge')
        # Pull colour samples from the object's own visible surface.
        r=projection(figure,action,action['cameras'][i],x0,body.shape)
        live=(r[0,:,:,3]>0).flip(0)
        ids=r[0,:,:,3].long().flip(0)-1
        cloth=live & (figure.labels[ids,6]>.5) & body
        uv=dr.interpolate(figure.uv[None],r,figure.tri)[0][0].flip(0).cpu().numpy()
        tile=((uv[:,:,0]*8).astype(int)+8*(uv[:,:,1]*5).astype(int))
        island=np.where(cloth.cpu().numpy(),tile,0)
        interior=(ndi.minimum_filter(island,size=7)==ndi.maximum_filter(island,size=7))&(island>0)
        # Suppress depth discontinuities, cast shadows, bright skin and
        # inter-island bleed. No eye or hand triangle is ever considered.
        z=r[0,:,:,2].flip(0).cpu().numpy()
        span=ndi.maximum_filter(z,5)-ndi.minimum_filter(z,5)
        trusted=interior&(span<.039)
        luma=rgb@np.array([.25,.58,.17],np.float32)
        pigment=ndi.gaussian_filter(luma,3.7)
        red,green,blue=np.moveaxis(rgb,-1,0)
        trusted&=(pigment<180)&(luma<205)&(red-green<58)
        weight=contact(tile,(uv[:,:,1]*5)%1)*trusted
        weight*=np.clip(1.12-span*18,.1,1.)
        weight*=([1,.81,1,.25] if key=='quer' else [1,.83,.88,.8])[i]
        # Preserve narrow tapered pen lines and broken edges. Do not copy
        # the original light direction or a large patch of a different dye.
        delta=ndi.gaussian_filter(luma,.47)-pigment
        delta=np.where(delta<0,delta*2.34,delta*.84)
        delta=np.clip(delta,-76,29)
        ok=weight>0
        report.append(int(ok.sum()))
        plots.append(splat(uv[ok],delta[ok],weight[ok]))
    points=np.stack(plots)
    colour=ndi.gaussian_filter(points[:,0],(0,.57,.57))
    strength=ndi.gaussian_filter(points[:,1],(0,.57,.57))
    # Select the best supported view. Blend at the transition. Unsupported
    # silhouettes and UV holes have no value and keep the painted material.
    alpha=np.minimum(1,strength/.49)**2
    projected=(colour*alpha).sum(0)/np.maximum(.08,(strength*alpha).sum(0))
    high=np.clip(np.abs(projected)-1.35,0,74)*np.sign(projected)
    result=np.rint(128+high).clip(0,255).astype('u1')
    changed=int((np.abs(high)>2).sum())
    assert 2300<changed<WIDTH*HEIGHT*.3 and min(report)>250,(key,report,changed)
    print(key,'pixels per plate',report,'active texels',changed)
    Image.fromarray(np.repeat(result[:,:,None],3,axis=2)).save(MODELS/(key+'_folds.png'))
    return dict(pixels=report,changed=changed)


if __name__=='__main__':
    context=dr.RasterizeCudaContext()
    data={key:bake(key,context) for key in CAST}
    (WORK/'folds.json').write_text(json.dumps(data,indent=2),'utf8')
