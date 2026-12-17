"""Preview frontal illustration on the saved SculptPair Pigment UV. Run in Blender."""
from pathlib import Path
import json
import sys
import bpy
import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from portrait_uv import raster
from body_atlas import extend, store

out = Path(bpy.data.filepath).parent
art = out.parents[2] / 'rendering/stepped_alley'


def pixels(path):
    img = bpy.data.images.load(str(path), check_existing=False)
    img.colorspace_settings.name = 'Non-Color'
    w,h = img.size
    buf = np.empty((h,w,4), dtype='f')
    img.pixels.foreach_get(buf.ravel())
    return buf


def sample(tex,x,y):
    i,j = x.astype(int),y.astype(int)
    u,v = (x-i)[:,None],(y-j)[:,None]
    return ((1-u)*tex[j,i]+u*tex[j,i+1])*(1-v)+((1-u)*tex[j+1,i]+u*tex[j+1,i+1])*v


def ramp(t):
    u = np.clip(t,0,1)
    return u*u*(3-2*u)


def fit(actor, female):
    d = json.loads((out/(actor+'_corners.js')).read_text().split('=',1)[1].strip().rstrip(';'))
    eyes = np.array(d['eyes'])
    angle = np.arctan2(*(eyes[1]-eyes[0])[::-1])
    c,s = np.cos(angle),np.sin(angle)
    inv = np.array([[c,s],[-s,c]]) / d['scale']
    centre = np.array([300,d['cy']])
    # Inverse fit from measured mesh projection to original drawing coordinates.
    marks = json.loads((out/'landmarks.html').read_text(encoding='utf8').split('const sets=')[1].split('//')[0])
    pairs = list(np.array(marks[2*int(female)])[[0,1,2,17,18,19,20,21,22,23,24,25,26,27]])
    for model,ref in [('after','goal'),('newBrow','brows')]:
        for a,b in zip(d[model],d[ref]):
            for p,q in zip(a[::4],b[::4]):
                if p and q:
                    pairs.append([*((np.array(q)-centre)@inv+eyes.mean(0)),*p])
    target,anchors = np.split(np.array(pairs),2,axis=1)
    residual = target-((anchors-centre)@inv+eyes.mean(0))
    def kernel(p):
        return np.exp(-np.sum((p[:,None]-anchors)**2,axis=2)/(2*33**2))
    weights = np.linalg.solve(kernel(anchors)+.09*np.eye(len(pairs)),residual)
    # Interpolate the smooth displacement field on a 2 px grid.
    grid = np.stack(np.meshgrid(np.arange(301)*2,np.arange(301)*2),axis=-1)
    warp = (kernel(grid.reshape(-1,2))@weights).reshape(301,301,2)
    du,dv = np.gradient(warp,2,axis=(1,0))
    jac = (du+inv[0])[...,0]*(dv+inv[1])[...,1]-(du+inv[0])[...,1]*(dv+inv[1])[...,0]
    assert jac.min() > .25
    return d,eyes,centre,inv,pairs,anchors,weights,warp,jac


def project(actor, female):
    obj = bpy.data.objects[actor+'.SOMA-X']
    mesh = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    xyz,valid = raster(mesh,2048,last_slot=0)
    tex = pixels(out/(actor+'_portrait.png'))
    source = pixels(art/(actor+'_head_base.png'))[::-1]
    d,eyes,centre,inv,pairs,anchors,weights,warp,jac = fit(actor,female)
    x,y,z = xyz[valid].T * (2000*obj.scale.x)
    x += 300
    z = (3340 if female else 3520)-2000*obj.location.z-z
    mask = ramp((-y-54)/48)*ramp((118-abs(x-300))/27)*ramp((452-z)/28)*ramp((z-119)/63)
    # Stay inside the illustrated jaw. Outside its silhouette the source is paper.
    half_width = np.interp(z,[290,327,355,380,403,425,443,452],
                           [120,110,99,84,66,43,20,0] if female else
                           [119,106,96,84,65,41,16,0])
    mask *= ramp((half_width-abs(x-300)-6*ramp((z-300)/36))/26)
    # Exclude the painted eyeball while retaining the lid crease.
    for eye in d['after']:
        def edge(a):
            u,v = np.array(sorted(a)).T
            return np.interp(x,u,v)
        upper,lower = edge(eye[:25]),edge(eye[25:50])
        left,right = sorted([eye[50][0],eye[51][0]])
        mask *= 1-ramp((x-left+3)/4)*ramp((right+3-x)/4)*ramp((z-upper+3)/3)*ramp((lower+2-z)/3)
    active = mask>0
    p = np.stack((x[active],z[active]),axis=1)
    uv = (p-centre)@inv+eyes.mean(0)+sample(warp,p[:,0]/2,p[:,1]/2)
    ink = sample(source,uv[:,0]-.5,uv[:,1]-.5)
    j,i = np.where(valid)
    at = j[active],i[active]
    tex[at] += mask[active,None]*(ink-tex[at])
    print(actor,len(pairs),'controls, minimum Jacobian',jac.min(),'texels',active.sum())
    extend(tex,valid)
    store(out,actor+'_projected',tex,True)


for f,name in enumerate(('detective','quer')):
    if '--direct' in sys.argv:
        d,eyes,centre,inv,pairs,anchors,weights,warp,jac = fit(name,f)
        data = dict(origin=eyes.mean(0).tolist(), centre=centre.tolist(), axes=inv.tolist(),
                    controls=np.column_stack((anchors,weights)).tolist())
        (out/(name+'_direct.json')).write_text(json.dumps(data,indent=1)+'\n')
        print(name,len(pairs),jac.min())
    else:
        project(name,f)
