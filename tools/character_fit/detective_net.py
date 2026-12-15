"""Detective net pattern, mm. Run cut_source.cjs first. No posed garment input."""
import json
import subprocess
import numpy as np
from scipy.spatial import ConvexHull
from cut_chart import read,work,studio
from shirt_patterns import curve,length,fit
from PIL import Image,ImageDraw,ImageFont

meta,v,faces,bits=read('detective','Shirt')
v*=1000
skinF=np.vstack([faces[g['offset']//3:(g['offset']+g['count'])//3] for g in meta['batches']
                 if g['piece'] in ('neck','head','hands','limbs','anatomy')])
joint=json.loads(subprocess.check_output(['node','-e',
    "console.log(JSON.stringify(require('./tools/character_fit/proof.js').model('detective').info.points))"]))
shoulder,elbow,wrist=[np.array(joint[k+'.L'])*1000 for k in ('Shoulder','Elbow','Wrist')]
def section(z,lo,hi):
    edges=v[skinF[:,[0,1,1,2,2,0]].reshape(-1,2)]
    a,b=edges[(edges[:,0,2]<=z)&(edges[:,1,2]>z)].transpose(1,0,2)
    p=a+(b-a)*((z-a[:,2])/(b[:,2]-a[:,2]))[:,None]
    p=p[(p[:,0]>=lo)&(p[:,0]<=hi),:2]
    return ConvexHull(p).area
chest=section(1290,-157,157)
waist=section(1140,-150,150)
neck=section(1505,-100,100)
biceps=section(1260,160,300)
hand=section(wrist[2],260,390)
arm=length([shoulder,elbow,wrist])
print('neck chest waist biceps wrist arm',neck,chest,waist,biceps,hand,arm)

def sample(p,n):
    t=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
    return np.column_stack([np.interp(np.linspace(0,t[-1],n+1),t,x) for x in np.array(p).T])
def blend(a,b,n):
    return np.linspace(a,b,n+1)
def join(*a):
    return np.concatenate([a[0],*[x[1:] for x in a[1:]]])
def mirror(a):
    return np.concatenate((a[:,1:][:,::-1]*[-1,1],a),axis=1)
def relax(a,n=85):
    for _ in range(n):
        a[1:-1,1:-1]=(a[2:,1:-1]+a[:-2,1:-1]+a[1:-1,2:]+a[1:-1,:-2])/4
    return a
B=(chest+122)/4
W=(waist+206)/4
S=shoulder[0]+15
H=228
D=50
R=12
N=18
M=20
K=6
J=5
A=58
T=35
def frontneck(d):
    return curve((0,d),(32,d),(53,38),(A,0))
backneck=sample(curve((0,18),(36,18),(52,9),(A,0)),J)
d=fit((neck+33)/2-length(backneck),frontneck)
fn=join(np.array([[-R,d],[0,d]]),sample(frontneck(d),8))
sh=blend([A,0],[S,D],M-J)
def regular(q):
    from scipy.optimize import minimize
    def fun(x):
        p=x.reshape(q.shape)
        g=(p-q)*.08
        loss=.04*np.sum((p-q)**2)
        a,b,c,d=(np.s_[:-1,:-1],np.s_[:-1,1:],np.s_[1:,1:],np.s_[1:,:-1])
        for i,j in [(a,b),(a,d),(a,c),(b,d)]:
            r=p[i]-p[j]
            l=np.linalg.norm(r,axis=2)
            z=l-(14 if j==c or i==b else 10)
            loss+=.5*np.sum(z*z)
            delta=r*(z/l)[:,:,None]
            g[i]+=delta
            g[j]-=delta
        for i,j,k in [(a,b,c),(a,c,d),(b,c,d),(b,d,a)]:
            u,w=p[j]-p[i],p[k]-p[i]
            z=np.minimum(0,u[:,:,0]*w[:,:,1]-u[:,:,1]*w[:,:,0]-39)
            loss+=.08*np.sum(z*z)
            for r,y in [(j,w),(k,-u)]:
                dr=.16*z[:,:,None]*y[:,:,::-1]*[1,-1]
                g[r]+=dr
                g[i]-=dr
        g[[0,-1]]=0
        g[:,[0,-1]]=0
        return loss,g.ravel()
    q[:]=minimize(fun,q.ravel(),jac=True,method='L-BFGS-B',options={'maxiter':130}).x.reshape(q.shape)

def torso(front):
    top=join(fn,sh) if front else join(backneck,sh)
    m=len(top)-1
    edge=sample(curve((S,D),(S-(24 if front else 8),D+90),(S-31,H-7),(B,H)),N)
    mid=blend([top[0,0],H],[B,H],m)
    up=blend(top,mid,N)
    up[:,-1]=edge
    up[:,0]=blend(top[0],mid[0],N)
    if front:
        up[:,1]=up[:,0]+[R,0]
        relax(up[:,1:])
    else: relax(up)
    t=np.linspace(0,1,T+1)
    hem=H+395
    w=np.interp(t,[0,.39,.71,1],[B,W,B-16,B+1])
    for _ in range(6): w[1:-1]=(w[:-2]+2*w[1:-1]+w[2:])/4
    low=blend(mid,mid+[0,395],T)
    low[:,:,0]+=np.linspace(0,1,m+1)*(w[:,None]-B)
    low[:,:,1]-=t[:,None]**3*43*np.linspace(0,1,m+1)**4
    if front: low[:,1,0]=0
    q=np.concatenate((up,low[1:]))
    relax(q[:N+9,int(front):],180)
    regular(q[:N+10,int(front):])
    return q
F=torso(True)
Back=torso(False)
Y=mirror(Back[:K+1])
P=mirror(Back[K:])
def capside(w,h,back):
    return sample(curve((0,0),(.49*w,0),((.60 if back else .49)*w,h-9),(w,h)),N)
def widths(h):
    return [fit(length(q[:N+1,-1]),lambda w:capside(w,h,j)) for j,q in enumerate([F,Back])]
from scipy.optimize import brentq
cap=brentq(lambda h:sum(widths(h))-biceps-57,40,155)
a,b=widths(cap)
crown=join(capside(a,cap,False)[::-1]*[-1,1],capside(b,cap,True))
cuff=hand+57
end=cuff+41
sleeve=arm+9
L=42
U=blend(crown,blend([(b-a-end)/2,sleeve],[(b-a+end)/2,sleeve],2*N),L)
# Preserve cap boundary, grade smoothly toward the narrower wrist.
relax(U,115)
# Two 20.5 mm intakes. Keep the vent on a straight grain line.
folds=(14,21)
widths_mm=np.full(2*N,cuff/(2*N-4))
for k in folds:widths_mm[k:k+2]=10.25
for j in range(10):
    shift=np.r_[0,np.cumsum(widths_mm)]-np.linspace(0,end,2*N+1)
    U[-1-j,:,0]+=shift*(1-j/10)
C=blend(blend([0,0],[cuff,0],2*N-4),blend([0,55],[cuff,55],2*N-4),6)

dist=np.r_[0,np.cumsum(np.linalg.norm(np.diff(fn,axis=0),axis=1)),length(fn)+np.cumsum(np.linalg.norm(np.diff(backneck[::-1],axis=0),axis=1))]
def band():
    # Exact chord lengths, separate free ends beyond collar leaf.
    t=(dist/dist[-1]-1)*.26
    lower=np.c_[np.r_[0,np.cumsum(np.diff(dist)*np.cos(t[:-1]))],np.r_[0,np.cumsum(-np.diff(dist)*np.sin(t[:-1]))]]
    lower[:,0]-=lower[-1,0]
    upper=lower.copy()
    upper[:,0]*=.97
    upper[:,1]-=31
    upper[0,0]+=6
    return blend(upper,lower,3)
left=band()
G=np.concatenate((left,left[:,-2::-1]*[-1,1]),axis=1)
root=G[0,1:-1]
t=np.linspace(-1,1,len(root))
leaf=blend(root,root+np.c_[24*t**3,56+16*t**6],6)
parts=[F*[-1,1],Y,P,F,U*[-1,1],U,G,leaf,C,C]
names=['右前片','育克','后片','左前片','右袖','左袖','领座','翻领','右克夫','左克夫']
slit=2*N-8
vent=11
def plot():
    scale=2
    im=Image.new('RGB',(4200,2460),'#f8f5ee')
    p=ImageDraw.Draw(im)
    def label(x,y,s,size=22,anchor='mm'):
        p.text((x*scale,y*scale),s,font=ImageFont.truetype('msyh.ttc',size*scale),fill='#193743',anchor=anchor)
    label(55,54,'侦探   /   正装衬衫     01    平铺网格',35,'lm')
    label(2045,54,'净样修订 B   ·   毫米   /   线框为实际解算网格   /   不含缝份和衬布',23,'rm')
    cells=[(592,136),(1048,120),(1048,282),(1504,136),(230,161),(1866,161),
           (390,941),(970,930),(1430,944),(1800,944)]
    n=0
    for i,q in enumerate(parts):
        x,y=cells[i]
        r=(q-[np.mean([q[:,:,0].min(),q[:,:,0].max()]),q[:,:,1].min()]+[x,y])*scale
        def line(arr,color='#607f86',w=1):
            p.line(list(map(tuple,arr)),color,w)
        loop=np.vstack([r[0],r[1:,-1],r[-1,-2::-1],r[-2::-1,0]])
        p.polygon(list(map(tuple,loop)),'#e0ece9')
        for a in r: line(a)
        for a in r.transpose(1,0,2): line(a)
        line(np.vstack([loop,loop[0]]),'#153844',4)
        if i<6:
            line(r[0],'#aa482f',5)
            if i==1: line(r[-1],'#b64c71',5)
            if i==2: line(r[0],'#b64c71',5)
            if i in (0,3): line(r[:N+1,-1],'#1469b2',6)
            if i in (1,2):
                for j in (0,-1):line(r[:K+1 if i==1 else N-K+1,j],'#1469b2',6)
            if i>=4:
                line(r[0],'#1469b2',6)
                for k in folds:
                    line(r[-5:,k+1],'#aa482f',4)
                    line(r[-1,k:k+3],'#aa482f',8)
                line(r[-vent-1:,slit],'#ad3823',6)
                line(r[-1],'#7d519b',6)
        if i>=8: line(r[0],'#7d519b',6)
        cells_n=(len(q)-1)*(len(q[0])-1)
        n+=cells_n
        label(x,259 if i==1 else 841 if i<6 else 1053,f'{names[i]}   ·   {cells_n}',19)
        # Check both triangles in every quad.
        for tri in [(q[:-1,:-1],q[:-1,1:],q[1:,1:]),(q[:-1,:-1],q[1:,1:],q[1:,:-1])]:
            a,b,c=tri
            z=np.linalg.det(np.stack([b-a,c-a],axis=-1))
            assert z.min()*z.max()>0,(i,z.min(),z.max())
    label(50,1133,f'素体截面    胸围 {chest:.0f}    腰围 {waist:.0f}    颈根 {neck:.0f}    上臂 {biceps:.0f}    腕围 {hand:.0f}         /         成衣    胸围 {4*B:.0f}    腰围 {4*W:.0f}    袖山高 {cap:.1f}          /          {n} 个四边面',24,'lm')
    label(50,1191,'蓝色    袖山与袖窿          玫红    育克下缘          紫色    袖口收量接克夫          红色短线    袖衩与两处折褶          双层件用单层中面表示，袖衩贴边暂略',21,'lm')
    im.resize((2100,1230),Image.Resampling.LANCZOS).save(studio/'evidence/detective-net.png')
    im.resize((1155,676),Image.Resampling.LANCZOS).save(work/'net-small.png')
if __name__=='__main__':plot()
