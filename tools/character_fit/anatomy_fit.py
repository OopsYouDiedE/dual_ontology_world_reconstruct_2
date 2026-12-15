"""Three independent ink elevations -> conservative bare-body shape parameters.

Coordinates in the measurements are millimetres above the bare sole. The
master uses the unshifted rest frame so head attachments still match.
"""
from pathlib import Path
import json
import numpy as np
from soma_fit import source, smooth

root=Path(__file__).resolve().parents[2]
studio=root/'docs/design/character_fit'
work=root/'artifacts/figure_fit'
params=studio/'studies/anatomy_fit.json'
views=('front','back','side')
bounds=[100,465,867,1250,1690]
# Patella, popliteal crease and lateral knee centre, in source pixels.
knees=[[603,608,601],[602,606,601],[616,617,612],[601,606,602]]
# Trace rows at the deltoids, natural waist, seat, thigh and calf.
rows=[[220,330,430,520,672],[210,330,430,520,675],[262,358,445,520,680],[212,330,430,520,676]]
# The outer contour includes the arms. Mark the waist/seat ink separately
# on the two frontal projections instead of treating the hands as pelvis.
thigh_span=[[143,141],[182,184],[153,153],[151,151]]
trunk=[[[245,345,226,363],[246,339,224,360]],
       [[592,727,576,745],[592,721,573,742]],
       [[1014,1099,985,1128],[1010,1095,981,1126]],
       [[1409,1516,1389,1537],[1407,1514,1389,1534]]]


def curve(y,knots,values):
    i=np.searchsorted(knots,y).clip(1,len(knots)-1)
    q=smooth((y-knots[i-1])/(knots[i]-knots[i-1]))
    return values[i-1]+q*(values[i]-values[i-1])


def apply(points,c):
    floor=c['floor']
    p=points.astype(float)*1000
    z=p[:,2]-floor
    pivot=np.array([135.,c['knee']-76.,c['knee']+76.,c['hip']-65.])
    arm=source()['weights'][:,12:84].sum(1).clip(0,1)
    z+=curve(z,pivot,np.array([0.,c['lower'],c['lower'],0.]))*(1-arm)
    p[:,2]=z+floor
    # Smooth, bounded changes per section. Preserve fingers by fading out
    # at the wrist, and preserve the foot, head and neck attachment.
    band=np.array([135.,*c['levels'][::-1],c['neck']])
    # Preserve the joint folds that close under elbow and knee flexion.
    wrist=1-arm*(1-smooth((z-c['elbow']-78.)/130.))
    preserve=smooth((np.abs(z-c['knee']-c['lower'])-70.)/102.)
    for i,axis in enumerate(('width','depth')):
        scale=curve(z,band,np.array([0.,*c[axis][::-1],0.]))
        p[:,i]*=1+wrist*preserve*scale
    return p/1000


def slices(points,c):
    faces=source()['quads']
    pairs=np.vstack([faces[:,[i,(i+1)%4]] for i in range(4)])
    p=points*1000
    a,b=pairs.T
    arms=source()['weights'][:,12:84].sum(1)
    result=[]
    for r,level in enumerate(c['levels']):
        inside=(p[a,2]>level+c['floor'])!=(p[b,2]>level+c['floor'])
        i,j=a[inside],b[inside]
        t=(level+c['floor']-p[i,2])/(p[j,2]-p[i,2])
        pts=p[i]+t[:,None]*(p[j]-p[i])
        mask=(arms[i]+t*(arms[j]-arms[i]))<.45 if r in (1,2,3) else np.ones(len(i),bool)
        result.append([np.ptp(pts[mask,0]),np.ptp(pts[:,1])])
    return np.array(result)


def fit():
    from PIL import Image
    masks=[np.array(Image.open(studio/'studies'/('anatomy_'+v+'.png')))[:,:,1]<145 for v in views]
    bodies=np.load(work/'fitted_A.npz')
    actors=json.loads((studio/'atlas.js').read_text('utf8').split('=',1)[1])
    records={}
    for n,actor in enumerate(actors[:4]):
        key=actor['key']
        positions=bodies[key].astype(float)
        floor=float(positions[:,2].min()*1000)
        height=actor['height']-floor
        joints=np.load(work/('rig_'+key+'.npz'))['joints'][0]*1000
        def joint(name):
            return float(np.mean([joints[list(source()['bones']).index(s+name),2] for s in ('Left','Right')])-floor)
        c=dict(floor=floor,height=height,knee=joint('Shin'),hip=joint('Leg'),
               wrist=joint('Hand'),elbow=joint('ForeArm'),neck=joint('Arm')+85,views=[])
        for k,mask in enumerate(masks):
            crop=mask[:,bounds[n]:bounds[n+1]]
            ys,xs=np.where(crop)
            base,top=int(ys.max()),int(ys.min())
            center=int(round(np.median(np.where(crop[425:455])[1])))+bounds[n]
            ratio=height/(base-top)
            spans=[]
            for r,y in enumerate(rows[n]):
                if k<2 and r==3:
                    # The fingertips descend next to the outer thigh here.
                    span=thigh_span[n][k]
                elif k<2 and r in (1,2):
                    lo,hi=trunk[n][k][(r-1)*2:r*2]
                    span=hi-lo
                else:
                    span=np.median([np.ptp(np.flatnonzero(crop[t])) for t in range(y-2,y+3)])
                spans.append(float(span*ratio))
            c['views'].append(dict(base=base,top=top,center=center,ratio=ratio,spans=spans,
                                   knee=(base-knees[n][k])*ratio))
        c['levels']=[float(np.median([(v['base']-y)*v['ratio'] for v in c['views']])) for y in rows[n]]
        c['targetKnee']=float(np.median([v['knee'] for v in c['views']]))
        # Allow stylized lengths to survive small disagreements between views.
        c['lower']=float(np.clip(.78*(c['targetKnee']-c['knee']),-40,40))
        target=np.array([v['spans'] for v in c['views']]).T
        target=np.column_stack((target[:,:2].mean(axis=1),target[:,2]))
        before=slices(positions,c)
        c.update(width=[0.]*5,depth=[0.]*5)
        for _ in range(4):
            current=slices(apply(positions,c),c)
            for i,axis in enumerate(('width','depth')):
                limit=np.array([.04,.08,.07,.06,.07]) if i==0 else np.array([.12,.09,.15,.14,.12])
                scale=np.array(c[axis])+.43*(target[:,i]/current[:,i]-1)
                c[axis]=np.clip(scale,-limit,limit).tolist()
        after=slices(apply(positions,c),c)
        c.update(before=before.round(2).tolist(),after=after.round(2).tolist(),target=target.round(2).tolist())
        records[key]=c
        print(key,'knee',round(c['knee']),round(c['targetKnee']),'shift',round(c['lower'],1),
              'mean errors',np.abs(before-target).mean().round(2),np.abs(after-target).mean().round(2))
        print(np.hstack((before,target,after)).round().astype(int))
        assert np.abs(after-target).mean()<np.abs(before-target).mean()
    params.write_text(json.dumps(records,indent=2)+'\n',encoding='utf8')


if __name__=='__main__':
    fit()
