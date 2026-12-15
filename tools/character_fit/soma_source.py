"""Generate the frozen fitting input from the project's local SOMA-X study.

Run with Python 3.13 (the body lab's Torch environment). Only the neutral
template, posed identities, skin data and reference deltas go to the workshop.
No inference or external model package is needed to use the fitted .blend.
"""
from pathlib import Path
import argparse
import json
import os
import sys

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
OUT=ROOT/'docs/design/character_fit'
WORK=ROOT/'artifacts/figure_fit'
p=argparse.ArgumentParser()
p.add_argument('--lab',type=Path,default=ROOT.parent/'learn_rebuilt/body_lab')
args=p.parse_args()
lab=args.lab.resolve()
WORK.mkdir(parents=True,exist_ok=True)
os.environ['WARP_CACHE_PATH']=str(WORK/'warp')
sys.path[:0]=[str(lab/'.runtime'),str(lab/'SOMA-X')]
import numpy as np
from scipy.spatial.transform import Rotation
import torch
from soma import SOMALayer

# Target landmarks (mm) on the unclothed neutral mesh. Half widths at the
# chest, waist, hip and jaw, and the relative importance of upper chest depth.
# These are broad priors. Exact plate constraints are applied after posing.
SIZES={
 'detective':(155,129,162,53,116),
 'hale':(193,152,181,73,143),
 'quer':(127,107,174,47,139),
 'lucian':(153,125,165,56,117),
 'porter':(190,168,181,70,134),
 'student':(137,115,154,47,113),
 'conductor':(134,111,173,49,137),
 'elder':(144,147,173,54,137),
 'official':(173,168,179,62,135)
}


def identity(info,data,weights):
    """Regularised landmark solve in SOMA's standardized PCA coordinates."""
    mu=data['mean']*10.
    basis=(data['shapedirs']*np.sqrt(data['eigenvalues'])[:,None]*10).reshape(-1,len(mu),3)
    x,y,z=mu.T
    target=SIZES[info['key']]
    fits=[]
    def add(ids,ax,desired,uncertainty):
        fits.append(np.r_[basis[:,ids,ax].mean(axis=1), desired-mu[ids,ax].mean()]/uncertainty)
    def ends(mask,arr,n=6):
        ids=np.flatnonzero(mask)
        return ids[np.argsort(arr[ids])[-n:]]
    # Use the same vertex labels for each character rather than repeatedly
    # choosing outermost points after each solve.
    trunk=(weights[:,13:84].sum(1)<.07)&(x>0)
    add(ends(y>1550,y),1,info['height']-35,39)
    for station,breadth in zip((1200,1050,875),target[:3]):
        add(ends(trunk&(abs(y-station)<19),x),0,breadth,11)
    add(ends((abs(x)<120)&(abs(y-1190)<30),z),2,target[-1],11)
    add(ends((abs(y-1490)<12)&(z>44),x),0,target[3],9)
    # The six-view fitting stage keeps small mouth and brow features;
    # do not force a character's global shape from those points.
    A=np.array(fits,dtype=float)
    B=A[:,:-1]
    coef=B.T@np.linalg.solve(B@B.T+np.eye(len(B))*.7,A[:,-1])
    return np.clip(coef,-1.75,1.75).astype('f')


def posture(info,names,flex=0):
    pose=np.tile(np.eye(3),(len(names)-1,1,1))
    def setr(key,angles):
        pose[names.index(key)-1]=Rotation.from_euler('xyz',angles,degrees=True).as_matrix()
    def angle(lo,hi):
        x,h=info[lo];xx,hh=info[hi]
        return np.rad2deg(np.arctan2(xx-x,hh-h))
    for side,s in (('Left',1),('Right',-1)):
        shoulder=angle('shoulder','elbow')
        arm=angle('elbow','wrist')
        leg=angle('hip','knee')
        shin=angle('knee','ankle')
        setr(side+'Arm',(0,0,(shoulder-90)*s))
        setr(side+'ForeArm',(0,-s*(6+flex),s*(arm-shoulder)))
        setr(side+'Hand',(-4,0,(5-arm)*s))
        for f in ['Index','Middle','Ring','Pinky']:
            for j in [2,3,4]:
                setr(side+'Hand'+f+str(j),(0,0,-s*(9 if j==2 else 14)))
        setr(side+'Leg',(0,0,s*leg))
        setr(side+'Shin',(0,0,s*(shin-leg)))
        setr(side+'Foot',(0,s*8,-s*shin))
    return pose.astype('f')


def generate():
    torch.set_num_threads(4)
    torch.set_grad_enabled(False)
    source=lab/'assets'
    data=np.load(source/'SOMA_neutral.npz')
    m=SOMALayer(data_root=str(source),identity_model_type='soma',mode='torch',device='cpu',lod='mid').eval()
    def array(t):
        return t.detach().cpu().numpy().copy()
    names=list(m.public_joint_names)
    old=np.load(lab/'results/SOMA.npz')
    weights=old['W']
    quads=data['face_vert_indices'].reshape(-1,4)
    assert np.array_equal(old['faces'],quads)
    assert np.array_equal(m.rig_data['joint_names'],old['names'])
    ids,bodies,plain,transforms,corrections=[],[],[],[],[]
    cast=json.loads((OUT/'atlas.js').read_text('utf8').split('=',1)[1])
    for info in cast:
        key=info['key']
        beta=identity(info,data,weights)
        m.prepare_identity(torch.from_numpy(beta[None]))
        pose=np.stack([posture(info,names),posture(info,names,74)])
        local=torch.from_numpy(pose)
        plain_v=array(m.pose(local,pose2rot=False,apply_correctives=False).vertices)
        result=m.pose(local,pose2rot=False)
        v=array(result.vertices)
        # Posed joint frames including the procedural twist bones.
        T=array(m.batched_skinning.bind_shapes)
        assert np.isfinite(T).all()
        t=array(result.transforms)
        origin=np.array([0.,np.min(v[0,:,1]),0.],dtype=np.float32)
        t[:,:,:3,3]=(t[:,:,:3,3]-origin)*1000
        bodies.append((v[0]-origin)*1000)
        transforms.append(t)
        plain.append((plain_v[0]-origin)*1000)
        corrections.append((v[1]-plain_v[1])*1000)
        ids.append(beta)
        print(key,'PCA',np.round(beta[:7],2),'stature',np.ptp(bodies[-1][:,1]).round(1),
              'wrist',np.round(t[0,names.index('LeftHand'),:3,3],1),flush=True)
    assert np.max(abs(weights-array(m.batched_skinning.skinning_weights)))<1e-6
    # Shipped positions are millimetres, not the native centimetres of PCA.
    bundle=dict(cast=[p['key'] for p in cast],beta=ids,v=bodies,plain=plain,frames=transforms,
                correction=corrections,weights=weights,parents=old['parents'],bones=old['names'],
                joints=names,reference=old['v'][0]*1000,quads=quads.astype('u2'),
                st=data['uv_coord_st'],uvIndex=data['uv_indices_st'].astype('u2'),
                mirror=data['mirror_vert_indices'].astype('u2'),eyes=data['segment_eye_bags'],
                mouth=data['segment_mouth_bag'])
    np.savez_compressed(HERE/'soma_mid.npz',**bundle)


if __name__=='__main__':
    generate()
