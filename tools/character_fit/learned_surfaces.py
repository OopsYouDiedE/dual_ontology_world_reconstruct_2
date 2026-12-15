"""Two small per-character fits from *input silhouettes only*.

The first learns a continuous 3D occupancy function by ray supervision.
The second optimizes anisotropic 3D Gaussians via orthographic alpha splats
and extracts a density isosurface. These are geometry ablations, not a run
of a pretrained human generator, or a full RGB 3DGS / NeRF viewer.
"""
import argparse
import numpy as np
import torch
from torch import nn
from compare_geometry import (INPUT,REG,WORK,support,cameras,grid,surface,run)


def rays(key,device):
    # Uniform area and near-boundary rays. Use the same samples for both
    # families. Back and 3/4 hidden edges are not negative supervision.
    height=np.linspace(.005,.995,150)
    u,y=np.meshgrid(np.linspace(-.6,.6,168),height)
    bounds=support(key,height)
    data=[]
    for j,i in enumerate(INPUT):
        a,b=bounds[j][:,:,None]
        keep=(u>=a)&(u<=b)
        near=np.minimum(np.abs(u-a),np.abs(u-b))<.039
        valid=np.ones_like(keep)
        if i==1:valid&=(y<=.43)|(u<=((a+b)*.5))
        if i==4:valid&=(y<=.43)
        d=np.stack([u,y,np.full_like(u,j),keep],-1)
        data.extend([d[valid],d[valid&near],d[valid&near]])
    return torch.tensor(np.concatenate(data),dtype=torch.float32,device=device)


def axes(key,device):
    theta=torch.tensor(np.radians(cameras(key,INPUT)),device=device,dtype=torch.float32)
    a,b=theta.cos(),theta.sin()
    zero=torch.zeros_like(a)
    return torch.stack((a,zero,-b,zero,zero+1,zero,b,zero,a),1).reshape(-1,3,3)


class Field(nn.Module):
    def __init__(self):
        super().__init__()
        self.net=nn.Sequential(nn.Linear(12,48),nn.Softplus(12),nn.Linear(48,48),
                    nn.Softplus(12),nn.Linear(48,32),nn.Softplus(12),nn.Linear(32,1))

    def forward(self,p):
        x,y,z=p.unbind(-1)
        a=torch.stack((x.abs(),y-.5,z),-1)
        enc=torch.cat((a,a.square(),torch.cos(5.*a),torch.sin(5.*a)),dim=-1)
        return self.net(enc).squeeze(-1)

    def predict(self,view,pixel):
        n=36
        d=(torch.arange(n,device=pixel.device)[None]+torch.rand(len(pixel),1,device=pixel.device))/n
        start=torch.einsum('bij,bi->bj',view[:,:2],pixel)
        pts=start[:,None,:]+((d-.5)*1.45)[:,:,None]*view[:,None,2,:]
        f=self(pts)
        # A ray is occupied if *any* point on it is. A smooth maximum
        # propagates derivatives through multiple neighbouring samples.
        logits=torch.logsumexp(f*1.5,dim=1)/1.5-.85
        surface_cost=(f.sigmoid()[:,1:]-f.sigmoid()[:,:-1]).abs().mean()
        return logits,.035*surface_cost


class Splats(nn.Module):
    def __init__(self):
        super().__init__()
        n=112
        p=torch.randn(n,3)
        p=p/torch.linalg.norm(p,dim=1,keepdim=True)*torch.rand(n,1)**.333
        self.mu=nn.Parameter(p*torch.tensor([.27,.45,.35])+torch.tensor([0,.47,-.012]))
        self.scales=nn.Parameter(torch.randn(n,3)*.26-2.64)
        self.alpha=nn.Parameter(torch.zeros(n))

    def properties(self):
        mu=torch.cat((self.mu,self.mu*self.mu.new_tensor([-1.,1.,1.])))
        widths=(.009+self.scales.exp().clamp(max=.18)).repeat(2,1)
        alpha=(.97*self.alpha.sigmoid()).repeat(2)
        return mu,widths,alpha

    def predict(self,view,pixel):
        # Project diagonal 3D covariance. Here all training cameras rotate
        # about the vertical, so the projected covariance remains diagonal.
        mu,s,a=self.properties()
        means=torch.einsum('bij,nj->bni',view[:,:2],mu)
        var=torch.einsum('bij,nj->bni',view[:,:2].square(),s.square())+.000017
        dist=((pixel[:,None]-means).square()/var).sum(-1)
        opacity=torch.exp(-.5*dist)*a
        logT=torch.log1p(-opacity).sum(-1)
        logits=torch.log((-logT.expm1()).clamp_min(1e-12))-logT
        return logits,.012*s.mean()+.004*(s.max(1).values-s.min(1).values).mean()

    def forward(self,p):
        mu,s,a=self.properties()
        dist=(((p[:,None]-mu)/s)**2).sum(-1)
        return -torch.log1p(-torch.exp(-.5*dist)*a).sum(-1)


def dense(model,device):
    ax=grid(88)
    samples=np.stack(np.meshgrid(*ax,indexing='ij'),-1)
    coords=torch.tensor(samples.reshape(-1,3),dtype=torch.float32,device=device)
    with torch.inference_mode():
        data=torch.cat([model(pts) for pts in coords.split(4096)]).cpu().numpy()
    return data.reshape(samples.shape[:3]),ax


def train(key,label,device,steps):
    torch.manual_seed(2174)
    data=rays(key,device)
    angles=axes(key,device)
    splats=label=='gaussians'
    model=(Splats() if splats else Field()).to(device)
    opt=torch.optim.Adam(model.parameters(),lr=.009 if splats else .005)
    for step in range(steps):
        sample=data[torch.randint(len(data),(640,),device=device)]
        logits,reg=model.predict(angles[sample[:,2].long()],sample[:,:2])
        loss=nn.functional.binary_cross_entropy_with_logits(logits,sample[:,3])+reg
        opt.zero_grad(set_to_none=True)
        loss.backward()
        opt.step()
        if step in (int(.68*steps),int(.9*steps)):
            for group in opt.param_groups:group['lr']*=.28
    vol,ax=dense(model,device)
    # A fixed threshold, chosen before scoring. Close unobserved vertical
    # extremes at the registered crown and chin rather than extrapolating.
    vol-=np.log(2) if splats else 0.
    vol[:,(ax[1]<0)|(ax[1]>1),:]=-1.
    vol[[0,-1]]=-1.
    vol[:,:,[0,-1]]=-1.
    v,f=surface(vol,ax,.55)
    print(label,key,'loss',round(loss.item(),5),'vertices',len(v))
    np.savez_compressed(WORK/f'{key}-{label}.npz',v=v,f=f)


if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--device',default='cpu')
    p.add_argument('--steps',type=int,default=540)
    p.add_argument('--methods',nargs='+',default=['implicit','gaussians'])
    a=p.parse_args()
    torch.set_num_threads(5)
    for method in a.methods:
        for key in REG:
            train(key,method,a.device,a.steps)
        run([method])
