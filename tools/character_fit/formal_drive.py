"""Shared deformation field in metres, using local rigid fits to SOMA-X samples."""
from pathlib import Path
import json, itertools
import numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import csr_matrix

root=Path(__file__).resolve().parents[2]
d=root/'artifacts/figure_fit/formal-trim'
out=root/'docs/design/character_fit/evidence'
def read(name,dtype='<f4'):
    return np.fromfile(d/name,dtype).reshape(-1,3).astype(float if dtype=='<f4' else int)
parts=json.loads((d/'scene.json').read_text())
body=read('base.xyz')
skin=np.unique(read('skin.tri','<u4'))
shoes=np.unique(read('shoes.tri','<u4'))
cloth=np.concatenate([np.reshape(a['points'],(-1,3)) for a in parts])
q=np.vstack([cloth,body[shoes]])
b=body[skin]
tree=cKDTree(b)
nearest=tree.query(q)[1]
# Only allocate lattice nodes touched by clothing, accessories or shoes.
h=.018
samples=np.vstack([q,b])
cell=np.floor(samples/h).astype(int)
corners=np.array(list(itertools.product([0,1],repeat=3)))
nodes,ii=np.unique((cell[:,None]+corners).reshape(-1,3),axis=0,return_inverse=True)
nodes=nodes*h
weight=np.prod(1-np.abs((samples/h-cell)[:,None]-corners),axis=2)
A=csr_matrix((weight.ravel(),ii.ravel(),8*np.arange(len(samples)+1)),shape=(len(samples),len(nodes)))
dist,idx=tree.query(nodes,96)
B=A[len(q):]
A=A[:len(q)]
from scipy.sparse import diags
from scipy.sparse.linalg import factorized
i,j=cKDTree(nodes).query_pairs(h*1.01,output_type='ndarray').T
D=csr_matrix((np.tile([-1.,1.],len(i)),np.stack([i,j],1).ravel(),2*np.arange(len(i)+1)),shape=(len(i),len(nodes)))
anchor=.08+5*np.exp(-(dist[:,0]/.016)**2)
solve=factorized((D.T@D+diags(anchor)).tocsc())
residual=factorized((B.T@B+.045*(D.T@D)+diags(np.full(len(nodes),.025))).tocsc())
feet=np.unique(read('feet.tri','<u4'))
tail=np.where(np.repeat([a['name'].startswith(('tailcoat_skirt','tailcoat_back')) for a in parts],[len(a['points'])//3 for a in parts]) & (cloth[:,2]<1.07))[0]
def separate(pos,delta,clear=False,extra=False):
    # Shoe follows the whole foot. A free tail hangs from the pelvis.
    for s in [-1,1]:
        ids=feet[body[feet,0]*s>0]
        x=body[ids]
        U,_,V=np.linalg.svd((x-x.mean(0)).T@(x+delta[ids]))
        mask=body[shoes,0]*s>0
        pos[len(cloth):][mask]=(body[shoes[mask]]-x.mean(0))@U@V+(x+delta[ids]).mean(0)
        a=tail[q[tail,0]*s>=0]
        hip=delta[skin[(abs(b[:,2]-1.07)<.025)&(abs(b[:,0])<.145)]].mean(0)
        knee=delta[skin[(abs(b[:,2]-.55)<.035)&(b[:,0]*s>0)]].mean(0)
        angle=np.arcsin(np.clip((knee[1]-hip[1])/.41,0,.8))
        c,u=np.cos(angle),np.sin(angle)
        pivot=np.array([0,.12,.96])
        hang=(q[a]-pivot)@np.array([[1,0,0],[0,c,u],[0,-u,c]])+pivot+hip
        if clear:
            reach=np.linalg.norm(knee-hip)
            hang[:,1]+=min(.042,reach*.32)
            hang[:,0]+=s*min(.013,reach*.09)
        if extra:
            hang[:,0]+=s*np.clip((abs(q[a,0])-.10)/.04,0,1)*min(.028,np.linalg.norm(delta[skin],axis=1).max()*.066)
        t=np.clip((1.07-q[a,2:3])/.20,0,1)
        pos[a]+=(hang-pos[a])*t*t*(3-2*t)
def field(width,regularize=False):
    w=np.exp(-.5*(dist**2-dist[:,:1]**2)/width**2)
    w/=w.sum(1,keepdims=True)
    W=csr_matrix((w.ravel(),idx.ravel(),96*np.arange(len(w)+1)),shape=(len(w),len(b)))
    center=W@b
    X=(b[idx]-center[:,None])*w[:,:,None]
    def pose(target):
        U,_,V=np.linalg.svd(X.transpose(0,2,1)@target[idx])
        U[:, :,2]*=np.sign(np.linalg.det(U@V))[:,None]
        R=U@V
        moved=W@target+np.einsum('ni,nij->nj',nodes-center,R)
        if regularize:
            desired=np.einsum('ni,nij->nj',nodes[j]-nodes[i],(R[i]+R[j])*.5)
            moved=solve(anchor[:,None]*moved+D.T@desired)
        if not regularize:
            pose.error=A@residual(B.T@(target-B@moved))
        return A@moved
    return pose
methods={'nearest':lambda t:q+(t-b)[nearest],'local':field(.016),'smooth':field(.036),'hinge':field(.016,True)}
mix=np.clip((tree.query(q)[0]-.008)/.026,0,1)[:,None]
for clip in ['walk','wave','brace','signature']:
    for frame in range(13):
        stem=clip+str(frame)
        delta=read(stem+'.delta')
        for key,fn in methods.items():
            if key in ['nearest','smooth'] and frame not in (6,12):continue
            pos=fn(b+delta[skin])
            if key=='local':local=pos
            if key=='hinge':
                hybrid=local+(pos-local)*mix
                correct=hybrid+methods['local'].error*(1-mix)
                separate(correct,delta,True,True)
                separate(hybrid,delta,True)
                separate(pos,delta)
            base=body.copy()
            base[:len(delta)]+=delta
            base[shoes]=pos[len(cloth):]
            assert np.isfinite(pos).all()
            if frame==0:assert np.max(abs(pos-q))<1e-6
            np.vstack([base,pos[:len(cloth)]]).astype('<f4').tofile(d/(key+stem+'.xyz'))
        base[shoes]=correct[len(cloth):]
        np.vstack([base,correct[:len(cloth)]]).astype('<f4').tofile(d/('correct'+stem+'.xyz'))
        base[shoes]=hybrid[len(cloth):]
        np.vstack([base,hybrid[:len(cloth)]]).astype('<f4').tofile(d/('hybrid'+stem+'.xyz'))
    print(clip,flush=True)
