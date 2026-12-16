"""Bind the fitted archive in controller space, retaining the existing portrait and skin masks."""
import cv2
import subprocess
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import game_export as rig
from body import Body,work,out
from scene import Scene
from package import unpack
from findings import outfit
from collection import sequence

def build(actor):
    b=Body(actor).take()
    sc=Scene(b,work/'runtime'/actor)
    daily=sequence(b)
    sport=sequence(b,True)
    keys=daily+sport
    for key in keys:
        sc.add(*unpack(b,key,out/'wardrobe/mesh'))
    outfit(sc)
    atlas=np.full((3840,3072),128,np.uint8)
    for i,key in enumerate(keys):
        y,x=divmod(i,3)
        atlas[y*1280:(y+1)*1280,x*1024:(x+1)*1024]=cv2.resize(sc.images[key+'.atlas'],(1024,1280),interpolation=cv2.INTER_AREA)
    inner=daily[:next(i for i,k in enumerate(daily) if k in ('jacket','tailcoat','frock'))]

    def layers(actor,layer,names):
        # Preserve only the registered body, hair, footwear and portrait.
        for row in rig.layer_parts(actor,layer,names,body_only=True):
            yield row
        selected={'Coat':daily,'Training':sport,'Shirt':inner}[layer]
        for p in sc.parts:
            key=p['group']
            if key not in selected:continue
            part=dict(tailcoat='coat',frock='coat',blouse='shirt',overlap='belt').get(key,key)
            xyz=p['points'][:,[0,2,1]]*[1,1,-1]*(1760/rig.HEIGHT[actor])
            pos,w=rig.skinning(xyz,names,part,actor)
            tri=p['faces'].astype(int)
            normal=np.zeros_like(pos)
            a,c,d=pos[tri].transpose(1,0,2)
            for j in range(3):np.add.at(normal,tri[:,j],np.cross(c-a,d-a))
            normal/=np.maximum(1e-12,np.linalg.norm(normal,axis=1,keepdims=True))
            field=rig.response(actor,part,xyz,np.zeros(len(pos),bool))
            uv=np.zeros((len(pos),2))
            kind='trim'
            if p['role']=='net':
                kind='cloth'
                y,x=divmod(keys.index(key),3)
                uv=(p['tex']/65535+[x,y])/3
            elif p['role']=='button':
                w[:]=w.mean(0)
                field[:]=field.mean(0)
            yield layer,'',kind,p['hex'].lstrip('#'),tri.ravel(),pos,normal,uv,field,w
    rig.export(actor,layers,cv2.imencode('.png',atlas)[1].tobytes())

if __name__=='__main__':
    subprocess.run(['node','tools/character_fit/cut_source.cjs'],cwd=rig.ROOT,check=True)
    for actor in rig.HEIGHT:build(actor)
