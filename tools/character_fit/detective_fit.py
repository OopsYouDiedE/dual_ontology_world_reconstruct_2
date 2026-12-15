"""Constrain the wardrobe to the unchanged controller skin, including covered faces."""
import numpy as np
from scipy.spatial import cKDTree
from trimesh.triangles import closest_point

BODY = ('neck', 'limbs', 'anatomy', 'hands', 'head')
TOPS = ('shirt','coat','tee')
HARDWARE = ('button','sleeveButton')


def ramp(t):
    t = np.clip(t,0.,1.)
    return t*t*(3.-2.*t)


class Surface:
    def __init__(self, vertices, faces):
        self.t = vertices[faces]
        self.tree = cKDTree(self.t.mean(1))
        a,b,c = self.t.transpose(1,0,2)
        normal = np.cross(b-a,c-a)
        self.normals = normal / np.maximum(np.linalg.norm(normal,axis=1,keepdims=True),1e-10)

    def project(self,p):
        # Skin triangles are not uniform. Compare points on the candidate
        # triangles, rather than projecting to the nearest vertex.
        _,ix = self.tree.query(p,k=16)
        q = closest_point(self.t[ix.ravel()],np.repeat(p,16,axis=0)).reshape(len(p),16,3)
        row = np.arange(len(p))
        pick = np.sum((q-p[:,None])**2,axis=2).argmin(1)
        return q[row,pick],self.normals[ix[row,pick]]


def constrain(groups, points, positions, copies):
    skin = np.vstack([idx for g,idx in groups if g['piece'] in BODY])
    original = positions[np.unique(skin)].copy()
    surface = Surface(positions,skin)
    for piece in TOPS:
        panels = [idx for g,idx in groups if g['piece']==piece and g.get('part') not in HARDWARE]
        if not panels:
            continue
        ids,faces = np.unique(copies[np.vstack(panels)],return_inverse=True)
        faces = faces.reshape(-1,3)
        p = positions[ids].copy()
        x,y,z = points[ids].T
        # Taper ease at the outer shoulder only. Use the skin surface as a
        # hard lower bound, not a uniform subtraction across the deltoid.
        cap = ramp((abs(x)-.15)/.066)*ramp((y-1.18)/.17)*ramp((1.50-y)/.08)
        p[:,0] -= np.sign(x)*cap*{'tee':.005,'shirt':.006,'coat':.017}[piece]
        p[:,1] -= .011*ramp((y-1.34)/.12)*ramp((1.53-y)/.06)
        gap = {'tee':.002,'shirt':.003,'coat':.007}[piece]
        region = faces[(y[faces].max(1)>1.16)&(y[faces].min(1)<1.54)]
        edges = np.unique(np.sort(np.vstack([region[:,[i,(i+1)%3]] for i in range(3)]),axis=1),axis=0)
        # Keep seam twins together. Sample edge midpoints as well as
        # vertices to protect the narrow space between torso and sleeve.
        samples = np.vstack([edges,np.repeat(np.unique(region)[:,None],2,axis=1)])
        for i in range(9):
            q = p[samples].mean(1)
            hit,n = surface.project(q)
            delta = gap-np.sum((q-hit)*n,axis=1)
            active = (delta>.00005)&(np.linalg.norm(q-hit,axis=1)<.045)
            if not np.any(active):
                break
            rows = samples[active].ravel()
            steps = n[active]*np.minimum(delta[active,None],.007)
            d = np.zeros_like(p)
            np.add.at(d,rows,np.repeat(steps,2,axis=0))
            d /= np.maximum(1,np.bincount(rows,minlength=len(p)))[:,None]
            if i<4:
                smooth = np.zeros_like(p)
                np.add.at(smooth,edges.ravel(),d[edges[:,::-1].ravel()])
                smooth /= np.maximum(1,np.bincount(edges.ravel(),minlength=len(p)))[:,None]
                d = .74*d+.26*smooth
            p += d
            samples = samples[active | (delta>-.008)]
        positions[ids] = p
        all_ids = np.unique(np.vstack(panels))
        positions[all_ids] = positions[copies[all_ids]]
    assert np.array_equal(positions[np.unique(skin)], original)
