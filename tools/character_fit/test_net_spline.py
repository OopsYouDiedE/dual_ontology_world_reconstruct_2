"""Two clamped swatches, nonplanar response to shortening and shear."""
from scipy.optimize import minimize
from threadpoolctl import threadpool_limits
import numpy as np
from net_spline import patch_matrices,membrane
threads=threadpool_limits(1)
grid=np.arange(31*25).reshape(25,31)
q=np.indices(grid.shape)[::-1].reshape(2,-1).T*6.
ops=patch_matrices([grid],q,grid.ravel())
p=np.c_[q,np.zeros(len(q))]
fixed=grid[[0,-1]].ravel()
edge=np.vstack([np.stack([g[:,1:].ravel(),g[:,:-1].ravel()],axis=1) for g in [grid,grid.T]])
a,b=edge.T
def fun(x):
    x=x.reshape(-1,3)
    e,g=membrane(ops,x,stiff=9,bend=1.2)
    d=x[a]-x[b]
    l=np.linalg.norm(d,axis=1)
    v=(1-6/l)[:,None]*d
    np.add.at(g,a,v)
    np.add.at(g,b,-v)
    g[fixed]=0
    return e+.5*np.sum((l-6)**2),g.ravel()
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
im=Image.new('RGB',(1800,550),'#f8f5ee')
pen=ImageDraw.Draw(im)
def label(x,y,s,size):
    pen.text((x,y),s,font=ImageFont.truetype("msyh.ttc",size),anchor="mm",fill="#16394a")
def draw(y,dx,dy):
    i=1 if dy else 2 if dx else 0
    cx=i*600+300
    a,b,z=(y-y.mean(0)).T
    uv=np.column_stack([cx+2.35*(.94*a-.32*b),280+2.35*(.19*a+.67*b-.74*z)])
    grid2=grid[::-1]
    for j in range(len(grid2)-2,-1,-1):
        for k in range(30):
            ids=grid2[[j,j,j+1,j+1],[k,k+1,k+1,k]]
            p=y[ids]
            n=np.cross(p[1]-p[0],p[3]-p[0])
            s=int(36*np.dot(n,[.85,.4,-.3])/np.linalg.norm(n))
            pen.polygon(list(map(tuple,uv[ids])),fill=(164+s,196+s,195+s),outline='#40636a')
    for j in [0,-1]:pen.line(list(map(tuple,uv[grid[j]])),'#ad4a2c',5)
    label(cx,47,['无载','压短 16 mm','横向错剪 25 mm'][i],32)
    label(cx,505,f'离面峰谷差   {np.ptp(z):.2f} mm',23)
for dx,dy in [(0,0),(0,-16),(25,0)]:
    x=p.copy()
    x[:,2]=np.random.default_rng(23).normal(size=len(q))*.002
    x[fixed,2]=0
    x[:,:2]+=q[:,1:2]/144*[dx,dy]
    r=minimize(fun,x.ravel(),jac=True,method='L-BFGS-B',options=dict(maxiter=900))
    y=r.x.reshape(-1,3)
    draw(y,dx,dy)
    amplitude=np.ptp(y[:,2])
    print(dx,dy,round(amplitude,3),np.percentile(abs(np.linalg.norm(y[a]-y[b],axis=1)/6-1)*100,90))
    assert amplitude>2 if dx or dy else amplitude<.01
im.save(Path(__file__).resolve().parents[2]/'docs/design/character_fit/evidence/net-swatches.png')
