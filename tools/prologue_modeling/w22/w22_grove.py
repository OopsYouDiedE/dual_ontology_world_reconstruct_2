# Adapted from Chaotic-Pendulum/Gensokyo-3D, Generators/torifune/w22_grove.py
# Copyright (c) 2026 Chaotic Pendulum. MIT; see LICENSE.
"""Strangler architecture, leaf prototypes, shade and edge planting."""
from w22_mesh import O, Z, Random, add, cos, mul, pi, point, sin, smooth, tau

def leaf(g,m,p,angle,L,W,rise,droop,n=5,vein=False,curl=.14):
    v=(cos(angle),sin(angle),0); h=(-v[1],v[0],0)
    rows=[];mid=[]
    for j in range(n+1):
        t=j/n
        q=point(p,v,Z,L*t,L*(rise*t-droop*t*t))
        w=W*(.032+.968*sin(pi*t)**.81)*(.85+.25*t)
        t1=curl*sin(6*t+angle)+.084*sin(20*t)
        rows.append([point(q,h,Z,-w,w*(.18-t1)),q,point(q,h,Z,w,w*(.18+t1))])
        mid.append(add(q,(0,0,.002)))
    # Order so that the upper surface points up.
    g.strip(m,[r[::-1] for r in rows])
    if vein:g.tube('vein',mid,[W*(.048-.041*j/n) for j in range(n+1)],5)
    return mid

def types(w, seed):
    rng=Random(seed)
    # A twig fans out into five leaf files. All instance origins are growth nodes.
    for i in range(5):
        g=w.prototype('crown'+str(i))
        for j in range(5):
            a=tau*(j+rng.random()*.47)/5
            p=mul(Z,rng.uniform(.06,.39))
            q=point(p,(cos(a),sin(a),0),Z,rng.uniform(.43,.82),rng.uniform(.017,.31))
            g.rod('twig',O,q,.016,6,.004)
            for k in range(9):
                t=.19+k*.1
                leaf(g,rng.choice([('fern','jade','bay'),('lime','bay','jade'),('fern','bay','lime'),('deep','jade','bay'),('bay','fern','lime')][i]),
                     mul(q,t),a+(-1)**k*rng.uniform(.56,1.21),rng.uniform(.15,.39),rng.uniform(.068,.145),rng.uniform(.12,.65),rng.uniform(.31,.79),3)
    for i in range(4):
        g=w.prototype('nest'+str(i))
        for j in range(16):
            t=(j+.5)/16
            leaf(g,rng.choice(['jade','bay','fern','lime'] if j>6 else ['deep','jade','bay']),
                 O,2.4*j+i+rng.uniform(-.23,.23),rng.uniform(.48,.83)*(1-.81*t),rng.uniform(.058,.122),.69+3.78*t**1.65,.71+.78*t,9,True,.354)
        for j in range(5):
            a=j*2.4
            g.rod('ochre',O,(.045*cos(a),.045*sin(a),.412),.009,5,.004)
    for i in range(3):
        g=w.prototype('fern'+str(i))
        for j in range(6):
            a=tau*(j+rng.random()*.45)/6
            mid=leaf(g,'bay',O,a,rng.uniform(.38,.74),.008,rng.uniform(.84,1.95),.902,12)
            for k,p in enumerate(mid[1:-1]):
                for s in (-1,1):
                    leaf(g,('fern','lime','jade')[i],p,a+s*(1.23-k*.033),.021+.126*sin((k+2)*pi/13),.023,.31,.392,3)
    for i in range(3):
        g=w.prototype('reed'+str(i))
        for j in range(19):
            angle=rng.random()*tau
            leaf(g,rng.choice(['vein','bay','fern','reed']),O,angle,rng.uniform(.072,.487),rng.uniform(.009,.029),rng.uniform(1.19,3.1),1.12,4)
    for i in range(3):
        g=w.prototype('bloom'+str(i))
        for j in range(7):
            leaf(g,'jade' if j%2 else 'bay',O,j*2.4,.274+rng.random()*.39,.106,1.87,.935,6,True)
        for j in range(3):
            a=j*2.094+i
            q=(.291*cos(a),.291*sin(a),.914+rng.random()*.347)
            g.rod('fern',O,q,.011,6)
            for k in range(9):
                t=.734+k*.03
                p=mul(q,t)
                leaf(g,('coral','pearl','ochre')[i] if k<7 else 'pollen',p,a+pi*k,.175-.011*k,.052-.003*k,.33,.144,4)
    for i in range(3):
        g=w.prototype('ivy'+str(i))
        for k in range(7):
            leaf(g,('bay','lime','jade')[i],O,k*2.4+i+rng.uniform(-.18,.18),.121+.044*sin(k),.061,.24,-.21*sin(k),4)

def trunk(g,P,m='bark',n=18,div=5,groove=.118,flat=1):
    path=smooth(P,div)
    g.tube(m,[q[:3] for q in path],[max(.003,q[3]) for q in path],n,groove,flat,phase=P[0][0]*6)
    return path
