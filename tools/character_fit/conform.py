"""Reconcile independent front, profile and rear drawings on one head mesh."""
import json
from pathlib import Path
from math import sin, cos, pi
import numpy as np

OUT=Path(__file__).resolve().parents[2]/'docs/design/character_fit'
REG=json.loads((OUT/'registration.js').read_text('utf8').split('=',1)[1])


def smooth(a):
    t=np.clip(a,0,1)
    return t*t*(3-2*t)


def sampled(table,y):
    t=np.asarray(table)
    return (np.interp(y,t[:,0],t[:,1]),np.interp(y,t[:,0],t[:,2]))


def hair_guides(c,total):
    data=REG[c.key]
    # Interpolate over isolated flyaways. Large locks use the main mass, finer
    # wisps are placed on the outside of the resulting silhouette.
    guides=[]
    for t in np.linspace(0,1,81):
        ext=[]
        for name in ('lockSide','lockRear'):
            x,y,h=data['anchors'][name]
            lo,hi=sampled(data[name],min(data[name][-1][0],y+t*h))
            ext.extend([(x-lo)*total/h,(hi-x)*total/h])
        guides.append((t,*ext))
    guides=np.array(guides)
    for j in range(1,5):
        a=np.pad(guides[:,j],(2,2),mode='edge')
        guides[:,j]=np.convolve(a,[.1,.2,.4,.2,.1],mode='valid')
    return guides.tolist()
