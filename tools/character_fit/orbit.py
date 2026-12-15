"""Editable eyes in the native SOMA sockets, and a separate schematic muscle study.

The six inserts per side are visual guides for rigging. Their attachment arcs
are not measurements or a mechanical model. Keep them out of the beauty pass.
"""
from math import pi,sin,cos,sqrt
from tailor import SIDES,TAU
import numpy as np
from soma_face import EYES

def build(c):
    b=c.body
    width,half,lift,bias=EYES[c.key]
    height=c.face_height
    p=b.local
    center=.5*(p[5032]+p[5138])
    width=center[0]-.003
    y=center[1]-(.005 if c.key=='detective' else .004)
    r=half*1.105
    tip=p[5032,2]-.009
    z=tip-r
    c.orbits=[]
    pigment={'hale':'78472c','lucian':'715038','quer':'663f30','detective':'5b4534'}[c.key]

    def at(x,y,d):
        return x*height,c.portrait_top+y*height,c.shift+d*height

    for s in SIDES:
        c.show('12345','Eyeballs')
        mid=at(s*width,y,z)
        c.orbits.append(list(c.point(mid)))
        c.oval('Sclera','f7e6cb',mid,(r*height,)*3,32,20)
        # Spherical caps share the globe pivot. Raised limbus, pupil, catchlight.
        def disc(name,ink,radius,offset,du=0.,dv=0.):
            rows=[]
            for t in (.012,.45,.78,1.):
                row=[]
                for j in range(28):
                    a=j*TAU/28
                    u=du+t*radius*sin(a)-s*.003
                    v=dv+t*radius*cos(a)
                    row.append(at(s*width+u,y+v,z+sqrt(max(0,r*r-u*u-v*v))+offset))
                rows.append(row)
            c.grid(name,ink,rows,True,False,reverse=True)
        pupil={'quer':.031,'lucian':.0275,'detective':.020,'hale':.022}[c.key]
        disc('Limbus','30211c',pupil*1.2,.0012)
        disc('Iris',pigment,pupil,.0021)
        disc('Pupil','231a19',pupil*.68,.0032)
        disc('Glint','fff4d8',.006 if c.key=='lucian' else .005,.0043,-.006,-.006)
        # Trace the rim on the actual, already deformed skin. At eye corners
        # a tangent ray would graze the head, so use outer adjacent lid loops.
        c.show('1234','Lid strokes')
        upper=[599,604,5127,578,5032,579,5130,580,5230]
        lower=[5145,593,5238,594,5138,585,5136,586,5232,587]
        for is_top,path in [(True,upper),(False,lower)]:
            coords=[]
            for j,i in enumerate(path):
                x0,y0,d0=p[i]
                f=j/(len(path)-1)
                taper=sin(pi*f)**.52
                y1=y0+(.003 if is_top else -.008)
                if c.key=='detective':
                    y1+=(.002 if is_top else -.0005)*taper
                elif c.key=='lucian':
                    y1-=(.0027 if is_top else -.0012)*taper
                x1=x0+(f-.5)*.015
                d1=d0+(.012 if is_top else .025)
                # Avoid hiding a stroke inside the cheek.
                nearby=(abs(p[:,0]-x1)<.014)&(abs(p[:,1]-y1)<.014)&~b.sock
                if nearby.any(): d1=max(d1,p[nearby,2].max()+.002)
                radius=(.14+.56*taper if is_top else .073+.19*taper)*height/92
                if c.key=='detective':
                    radius*=1.0 if is_top else .77
                elif c.key=='quer':
                    radius*=1.37 if is_top else .94
                elif c.key=='lucian' and is_top:
                    radius*=1.09
                coords.append((*at(s*x1,y1,d1),radius))
            if is_top:
                coords.append((*at(s*(p[5230,0]+.026),p[5230,1]-.016,p[5230,2]+.018),.042))
            c.line('Upper eyelid' if is_top else 'Lower eyelid','35211c' if is_top else '935c45',coords,n=6,sub=2)
        c.show('5','Ocular muscles')
        for name,ux,uy in [('Superior rectus',0,-1),('Inferior rectus',0,1),
                          ('Lateral rectus',s,0),('Medial rectus',-s,0)]:
            points=[]
            for t,depth,radius in [(.15,-1.94,.035),(.78,-.93,.17),
                                   (1.06,-.25,.19),(.97,.35,.12),(.84,.57,.035)]:
                points.append((*at(s*width+ux*r*t,y+uy*r*t,z+depth*r),r*height*radius))
            c.line(name,'ab5140',points,n=8,flat=.4)
        for j,up in enumerate((-1,1)):
            path=[(-.9,-1.62,.038),(-1.19,.56,.11),(-.38,.74,.113),(.45,.09,.15),(.69,-.46,.039)]
            c.line(('Superior oblique','Inferior oblique')[j],'bd7154',
                 [(*at(s*(width+x*r),y+up*r*(1.05-.36*x*x),z+d*r),w*r*height) for x,d,w in path],
                 n=8,flat=.48)
