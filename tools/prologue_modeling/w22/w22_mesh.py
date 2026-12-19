# Adapted from Chaotic-Pendulum/Gensokyo-3D, Generators/torifune/w22_mesh.py
# Copyright (c) 2026 Chaotic Pendulum. MIT; see LICENSE.
"""Geometry primitives, in metres. No context operators or mesh edits after construction."""
from math import cos,sin,pi,tau,sqrt,dist,atan2
from random import Random
X=(1.,0.,0.)
Y=(0.,1.,0.)
Z=(0.,0.,1.)
O=(0.,0.,0.)
def add(a,b):return (a[0]+b[0],a[1]+b[1],a[2]+b[2])
def sub(a,b):return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def mul(a,k):return (a[0]*k,a[1]*k,a[2]*k)
def dot(a,b):return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def norm(a):
    q=sqrt(dot(a,a))
    if q<1e-10:raise ValueError(('zero vector',a))
    return mul(a,1/q)
def lerp(a,b,t=.5):return add(a,mul(sub(b,a),t))
def frame(axis):
    z=norm(axis)
    x=norm(cross(Y if abs(z[1])<.9 else Z,z))
    return x,cross(z,x),z
def point(c,x,y,u,v):return add(c,add(mul(x,u),mul(y,v)))
def arc(c,r,a,b,n,x=X,y=Z):
    return [point(c,x,y,r*cos(a+(b-a)*i/n),r*sin(a+(b-a)*i/n)) for i in range(n+1)]
def smooth(p,div=5):
    # Centred tangents, endpoints on supports. Also interpolates optional radii.
    out=[]
    for i in range(len(p)-1):
        a,b,c,d=p[max(i-1,0)],p[i],p[i+1],p[min(i+2,len(p)-1)]
        for k in range(div):
            t=k/div
            out.append(tuple(v+.5*t*((w-u)+t*((2*u-5*v+4*w-s)+t*(3*(v-w)+s-u))) for u,v,w,s in zip(a,b,c,d)))
    return out+[p[-1]]

class Mesh:
    def __init__(self):
        self.v=[]; self.f=[]; self.m=[]; self.s=[]
    def verts(self,vs):
        start=len(self.v)
        self.v.extend(vs)
        return start
    def face(self,ids,m,soft=False):
        self.f.append(tuple(ids)); self.m.append(m); self.s.append(soft)
    def poly(self,m,vs,soft=False):
        j=self.verts(vs)
        self.face(range(j,len(self.v)),m,soft)
    def strip(self,m,rows,loop=False,soft=True,caps=False,ring=False):
        n=len(rows[0]); start=self.verts(v for row in rows for v in row)
        for j in range(len(rows)-1+int(ring)):
            s=start+j*n; t=start+(j+1)%len(rows)*n
            for i in range(n-1+int(loop)):
                k=(i+1)%n
                self.face((s+i,s+k,t+k,t+i),m,soft)
        if caps:
            self.face(range(start+n-1,start-1,-1),m)
            self.face(range(len(self.v)-n,len(self.v)),m)
    def box(self,m,c,size,e=0,axes=(X,Y,Z)):
        # For rounded trim, cut all twelve edges and eight corners explicitly.
        x,y,z=axes
        a,b,d=mul(size,.5)
        if min(size)<=0:raise ValueError((m,c,size))
        if e<=0:
            q=self.verts(add(point(c,x,y,u,v),mul(z,k))
                         for k in (-d,d) for u,v in ((-a,-b),(a,-b),(a,b),(-a,b)))
            for f in ((3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)):
                self.face([q+i for i in f],m)
            return
        e=min(e,min(size)*.45)
        idx={}
        for i in (0,1,2):
            u,v,w=axes[i],axes[(i+1)%3],axes[(i+2)%3]
            for h in (-1,1):
                ids=[]
                for j,k in ((-1,-1),(1,-1),(1,1),(-1,1)):
                    signs=[0]*3
                    signs[i]=h;signs[(i+1)%3]=j;signs[(i+2)%3]=k
                    p=add(c,mul(u,size[i]*.5*h))
                    idx[(i,*signs)]=len(self.v)
                    ids.append(len(self.v))
                    self.v.append(point(p,v,w,j*(size[(i+1)%3]*.5-e),k*(size[(i+2)%3]*.5-e)))
                self.face(ids if h==1 else ids[::-1],m)
        for i in (0,1,2):
            j=(i+1)%3;k=(i+2)%3
            for a in (-1,1):
                for b in (-1,1):
                    sg=[0]*3;sg[i]=a;sg[j]=b
                    sg[k]=-1;ids=[idx[(i,*sg)],idx[(j,*sg)]]
                    sg[k]=1;ids.extend([idx[(j,*sg)],idx[(i,*sg)]])
                    self.face(ids if a*b>0 else ids[::-1],m)
                    if i==0:
                        for h in (-1,1):
                            ids=[idx[(l,a,b,h)] for l in range(3)]
                            self.face(ids if a*b*h>0 else ids[::-1],m)
    def bar(self,m,p,q,w,h=None,e=0,up=Z):
        x=norm(sub(q,p))
        if abs(dot(x,up))>.999:up=Y
        y=norm(cross(up,x))
        self.box(m,lerp(p,q),(dist(p,q),w,h or w),e,(x,y,cross(x,y)))
    def rod(self,m,a,b,r,n=10,end=None):
        x,y,z=frame(sub(b,a))
        row=[add(mul(x,cos(tau*i/n)),mul(y,sin(tau*i/n))) for i in range(n)]
        self.strip(m,[[add(p,mul(v,s)) for v in row] for p,s in ((a,r),(b,end if end is not None else r))],True,True,True)
    def tube(self,m,path,r,n=8,groove=0,flat=1,loop=False,phase=0):
        rows=[]; x=None
        for i,p in enumerate(path):
            a=path[i-1] if i or loop else p
            b=path[(i+1)%len(path)] if i+1<len(path) or loop else p
            z=norm(sub(b,a))
            if x is None or abs(dot(x,z))>.995:
                x=frame(z)[0]
            else:x=norm(sub(x,mul(z,dot(z,x))))
            y=cross(z,x)
            rad=r[i] if isinstance(r,(tuple,list)) else r
            row=[]
            for j in range(n):
                t=tau*j/n
                rr=rad*(1+groove*(.64*cos(5*t+i*.053+phase)+.36*sin(t*9-i*.031)))
                row.append(point(p,x,y,cos(t)*rr,sin(t)*rr*flat))
            rows.append(row)
        self.strip(m,rows,True,True,not loop,loop)
    def hoop(self,m,c,R,r,n=48,k=8,x=X,y=Z):
        self.tube(m,arc(c,R,0,tau,n,x,y)[:-1],r,k,loop=True)
    def rim(self,m,c,R,w,d,n=72,x=X,y=Z,span=(0,tau)):
        # Rectangular annular section. x,y form a positive basis facing the observer.
        a,b=span;closed=abs(b-a-tau)<1e-6;z=cross(x,y)
        rows=[]
        for i in range(n+1-int(closed)):
            t=a+(b-a)*i/n
            v=point(O,x,y,cos(t),sin(t))
            rows.append([point(c,v,z,R+u,h) for u,h in ((-w/2,-d/2),(-w/2,d/2),(w/2,d/2),(w/2,-d/2))])
        self.strip(m,rows,True,False,not closed,closed)
    def oval(self,m,c,r,n=10,k=6,axes=(X,Y,Z)):
        x,y,z=axes
        rows=[]
        for i in range(1,k):
            a=-pi/2+pi*i/k
            rows.append(arc(add(c,mul(z,r[2]*sin(a))),cos(a),0,tau,n,mul(x,r[0]),mul(y,r[1]))[:-1])
        j=len(self.v)
        self.strip(m,rows,True)
        l=self.verts([add(c,mul(z,-r[2])),add(c,mul(z,r[2]))])
        for i in range(n):
            q=(i+1)%n
            self.face((l,j+q,j+i),m,True)
            self.face((l+1,l-n+i,l-n+q),m,True)

class Work:
    def __init__(self):
        self.parts={};self.instances=[];self.prototypes={}
    def part(self,group,name,role="solid"):
        return self.parts.setdefault((group,name,role),Mesh())
    def plant(self,key,p,s,yaw,lean=0):
        self.instances.append((key,p,s,yaw,lean))
    def prototype(self,key):
        m=Mesh(); self.prototypes[key]=m
        return m
