"""Calibrate relative Depth Anything V2 Small maps; fuse in head units.

Use only the four input panels. Scale and offset are unobservable in relative
depth. The calibration envelope is an ellipsoid at each observed section, not
a scan or a SOMA prediction. Keep the single-view back prior explicit.
"""
import argparse
import numpy as np
from PIL import Image
from scipy import ndimage as nd

from compare_geometry import (INPUT,REG,WORK,OUT,support,cameras,grid,hull,
                              surface,run)


def predict(key,proc,model):
    import torch
    with Image.open(OUT/'studies'/f'{key}_six.png') as im:
        imgs=[]
        for i in INPUT:
            x,y=i%3*512,i//3*512
            imgs.append(im.crop((x,y,x+512,y+512)).convert('RGB'))
    result=[]
    for image in imgs:
        values=proc(images=image,return_tensors='pt')['pixel_values']
        with torch.inference_mode():
            pred=model(pixel_values=values.to(model.device)).predicted_depth
            depth=torch.nn.functional.interpolate(pred[:,None],size=(512,512),
                               mode='bicubic',align_corners=False)[0,0]
        result.append(depth.cpu().numpy())
    return np.array(result)


def calibration(key,idx,depth,t,solo):
    # Section centre, front and back. Relative depth has no absolute origin.
    xx,yy=np.meshgrid(np.linspace(-.64,.64,161),t,indexing='ij')
    i=INPUT[idx]
    theta=np.radians(cameras(key,[i])[0])
    co,si=np.cos(theta),np.sin(theta)
    cx,cy,h=REG[key]['views'][i]['camera']
    px=np.array([(yy*h+cy-i//3*512),(xx*h+cx-i%3*512)])
    raw=nd.map_coordinates(depth,px,order=1,mode='nearest')
    front=support(key,t,[0])[0]
    w=(front[1]-front[0])*.5
    if solo:
        center=-.045+.23*np.clip((t-.61)/.38,0,1)**2
        z=w*1.24
    else:
        side=support(key,t,[2])[0]
        center=-np.mean(side,0)
        z=(side[1]-side[0])*.5
    r=np.sqrt((w*co)**2+(z*si)**2)
    u=xx+center*si
    nx=u/np.maximum(r,.04)
    target=center*co+co*si*(w*w-z*z)/np.maximum(r*r,.002)*u
    target+=np.sqrt(np.clip(1-nx*nx,0,1))*z*w/np.maximum(r,.04)
    keep=(abs(nx)<.90)&(yy>.08)&(yy<.84)
    # Robust affine alignment rejects background and nostril outliers.
    v,b=raw[keep],target[keep]
    a=np.column_stack((v,np.ones_like(v)))
    zeta=np.linalg.lstsq(a,b,rcond=None)[0]
    for _ in range(5):
        weights=1/np.hypot(a@zeta-b,.045)
        zeta=np.linalg.solve((a.T*weights)@a,(a.T*weights)@b)
    pred=nd.gaussian_filter(np.clip(raw*zeta[0]+zeta[1],-.55,.75),.68)
    return pred,center,z


def volume(key,maps,solo=False):
    xs,ys,zs=axes=grid()
    x,y,z=np.ix_(xs,ys,zs)
    if solo:
        a,b=support(key,ys,[0])[0]
        depth,center,r=calibration(key,0,maps[0],ys,True)
        nearest=nd.map_coordinates(depth,[(xs[:,None]+.64)*(160/1.28)+ys[None,:]*0,
                                    np.broadcast_to(np.arange(len(ys)),(len(xs),len(ys)))],order=1)
        # Without a profile view the rear must be invented. Close it using
        # the measured head half-width rather than counting it as recovered.
        inner=np.minimum(x-a[:,None],b[:,None]-x)
        back=center[:,None]-r[:,None]*np.sqrt(np.maximum(0,1-(x/b[:,None])**2))
        v=np.minimum(np.minimum(inner,np.minimum(y,1-y)),np.minimum(z-back,nearest[:,:,None]-z))
    else:
        mask=hull(key,axes)
        # Truncated projective signed distance fusion. Reject views at a
        # grazing angle, and contributions behind the first visible surface.
        accum=np.zeros_like(mask)
        mass=np.zeros_like(mask)
        for j,(i,t) in enumerate(zip(INPUT,np.radians(cameras(key,INPUT)))):
            a,b=support(key,ys,[i])[0]
            depth,c,r=calibration(key,j,maps[j],ys,False)
            u=x*np.cos(t)-z*np.sin(t)
            v=x*np.sin(t)+z*np.cos(t)
            location=np.broadcast_arrays((u+.64)*(160/1.28),np.arange(len(ys))[None,:,None])
            nearest=nd.map_coordinates(depth,location,order=1,mode='nearest')
            distance=nearest-v
            weight=np.clip(np.minimum(u-a[:,None],b[:,None]-u)/.095,0,1)**1.2
            if i==4:weight=weight*(y<.55)
            weight=weight*np.clip(1+(distance+.034)/.06,0,1)
            accum+=weight*np.clip(distance,-.065,.065)
            mass+=weight
        # A conservative silhouette constraint closes unsupported gaps.
        v=np.minimum(mask,(accum+.015)/(mass+.32))
    return surface(.5*(v+v[::-1]),axes,1.25)


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--weights',required=True)
    parser.add_argument('--device',default='cpu')
    parser.add_argument('--cache',action='store_true')
    args=parser.parse_args()
    model=None
    for key in REG:
        cache=WORK/f'{key}-relative.npy'
        if args.cache and cache.exists():
            maps=np.load(cache)
        else:
            if model is None:
                import torch
                from transformers import AutoImageProcessor,AutoModelForDepthEstimation
                torch.set_num_threads(6)
                proc=AutoImageProcessor.from_pretrained(args.weights,use_fast=False,local_files_only=True)
                model=AutoModelForDepthEstimation.from_pretrained(args.weights,local_files_only=True)
                model.to(args.device).eval()
            print('Estimating',key,INPUT)
            maps=predict(key,proc,model)
            np.save(cache,maps)
        for label,solo in [('relative',True),('fusion',False)]:
            v,f=volume(key,maps,solo)
            np.savez_compressed(WORK/f'{key}-{label}.npz',v=v,f=f)
    run(['relative','fusion'])


if __name__=='__main__':
    main()
