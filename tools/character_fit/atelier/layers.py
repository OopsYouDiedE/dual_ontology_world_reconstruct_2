"""Layer-aware obstacle fields for already sewn, open garment surfaces."""
import numpy as np
from body import merge,norm,unit
from package import unpack
from drape import Obstacle

class Cloth(Obstacle):
    def __init__(self,n,x,gap=2.6):
        super().__init__(merge(x,n.tri),n.key,'out',gap)
        self.n=n
        self.x=x
    def nearest(self,x):
        d,ids,hit=self.tree.squared_distance(self.v,self.f,np.ascontiguousarray(x,float))
        normal=self.normal[ids]
        delta=x-hit
        tangent=np.sum(delta*normal,axis=1)
        l=np.sqrt(d)
        # Only use signed distance inside a cone around the normal.
        # Beyond a free edge the outward direction is intrinsically ambiguous.
        inside=(tangent<-.52*l)&(l<33.)
        direction=unit(delta)
        direction=np.where((inside|(l<1.e-7))[:,None],normal,direction)
        return np.where(inside,tangent,l),direction,hit

def dress(b,keys,gap=2.6):
    return [Obstacle(b.skin)]+[Cloth(*unpack(b,key),gap) for key in keys]

main_parts=[['shirt','pants'],['tank','overalls'],['blouse','skirt'],['shirt','pants']]

class Wrap(Cloth):
    """Contact envelope around the waist. Uses actual section curves at 4 mm
    increments and a local radial slope. The fixed IPC mesh is still complete.
    """
    def __init__(self,n,x,gap=2.35,lo=-215,hi=28,blocks=()):
        super().__init__(n,x,gap)
        from scipy.spatial import ConvexHull
        from scipy.ndimage import gaussian_filter
        from body import stack
        b=n.body
        self.z0=b.waist+lo
        self.z1=b.waist+hi
        y=x[n.tri]
        if blocks:
            names=np.asarray(list(n.panels))[n.owner[n.tri[:,0]]]
            y=y[np.array([s.startswith(blocks) for s in names])]
        a=np.arange(144)*np.pi/72.
        ray=stack(np.cos(a),np.sin(a))
        table=[]
        l0,l1=y[:,:,2].min(1),y[:,:,2].max(1)
        for z in np.arange(self.z0,self.z1+8.,4.):
            z0=np.clip(z,l0.min()+6,l1.max()-6.)
            q=y[(l0<=z0)&(l1>=z0)]
            pts=q.reshape(-1,3)
            if len(pts)<5:raise ValueError(z0)
            d=q[:,:,2]-z0
            r,j=np.where((d<0)!=(np.roll(d,-1,1)<0))
            t=(j+1)%3
            p=q[r,j,:2]+(q[r,t,:2]-q[r,j,:2])*(d[r,j]/(d[r,j]-d[r,t]))[:,None]
            # Capture the rest of an uneven shirt or waistband rim.
            p=np.vstack((p,pts[np.abs(pts[:,2]-z0)<3.,:2],[[5,4],[0,-5],[-4,3]]))
            eq=ConvexHull(p).equations
            table.append(np.min(-eq[:,2:]/np.maximum(eq[:,:2]@ray.T,1e-9),axis=0))
        r=gaussian_filter(table,[.9,1],mode=('nearest','wrap'))
        grad=np.stack([r,np.gradient(r,4,axis=0),(np.roll(r,-1,1)-np.roll(r,1,1))*36/np.pi])
        self.table=np.concatenate((grad,grad[:,:,:1]),axis=2)
    def barriers(self,x,pad=0,margin=5):
        from scipy.ndimage import map_coordinates
        z=x[:,2]
        p=np.flatnonzero((z>=self.z0)&(z<=self.z1))
        phi=np.arctan2(x[p,1],x[p,0])*72/np.pi%144
        R,Z,T=[map_coordinates(field,[(z[p]-self.z0)/4,phi],order=1,mode='nearest') for field in self.table]
        ray=unit(x[p]*[1,1,0])
        closest=R[:,None]*ray
        closest[:,2]=z[p]
        n=ray-np.cross([0.,0.,1.],ray)*(T/np.maximum(R,2.))[:,None]
        n[:,2]=-np.clip(Z,-1.4,1.4)
        n=unit(n)
        gap=self.gap+pad
        good=((x[p]-closest)*n).sum(1)<gap+margin
        ids,N,h=super().barriers(x,pad,margin)
        keep=(z[ids]<self.z0)|(z[ids]>self.z1)
        return np.r_[ids[keep],p[good]],np.vstack([N[keep],n[good]]),np.r_[h[keep],(closest[good]*n[good]).sum(1)+gap]
