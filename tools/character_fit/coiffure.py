"""Independent scalp caps and tapered, hand-directed locks in head-local space."""
from math import sin, cos, pi, sqrt
from tailor import SIDES, TAU, dense, lerp_curve, mix, power, shade


def style_hair(c, skull):
    name=c.key
    color=c.hair
    c.show('1234','Hair')
    w=c.head
    eye=c.eye
    long_wave=name in ('quer','lucian')
    brushed=name in ('hale','porter')
    short=name in ('hale','student')
    width=w/33
    height=(eye-c.top)/58
    tint={'quer':'7f614c','lucian':'ad7b4f','detective':'705747','elder':'e5d8bc',
          'official':'aa9986','hale':'6e5142'}.get(name,shade(color,1.96))
    shadow=shade(color,.62)

    # A shell that follows the actual scalp cross sections. Set the edge at the
    # temple and behind the ear before adding individual locks over it.
    def lower(a):
        side=abs(sin(a))
        if cos(a)>0:
            fringe=26 if brushed else 30
            root=mix(-fringe+(3 if brushed else 1.8)*cos(5*a+.32),
                     -10,min(1,side**5))
            return eye+height*(root+3.1*sin(3*a+.2) + (9 if side>.961 else 0))
        return eye+height*(mix(-7,30,min(1,(-cos(a)*1.74)**1.25))+1.4*cos(9*a))

    def cap(a,t):
        end=lower(a)
        y=mix(c.top+7,end,t)
        rx,r,_,d=lerp_curve(skull,y)
        vol=(1.9 if short else 3.8 if long_wave else 2.9)+.46*cos(14*a+2*t)
        top=c.top+(.8 if short else 1.8)
        return ((rx+vol)*power(sin(a),.855),y-(c.top+7-top)*(1-t)**4,
                c.shift+d+(r+vol+.8)*power(cos(a),.855))

    c.grid('Roots',color,[[cap(TAU*i/96,j/24) for i in range(96)] for j in range(25)],True,True)

    def lock(pts,ink=None,glow=0,flat=.46,weight=1.):
        # Each cross-section tapers to a nib. Side and rear sections are rotated
        # toward their radial normal to avoid billboard hair at other azimuths.
        pts=dense(pts,5)
        rows=[]
        yarn=[]
        N=8
        prev=(0,0,1)
        for i,(x,y,z,r) in enumerate(pts):
            from mathutils import Vector
            a=Vector(pts[max(0,i-1)][:3])
            b=Vector(pts[min(i+1,len(pts)-1)][:3])
            tangent=(b-a).normalized()
            out=Vector((x*.55,-max(0.,-y-19)*.38,z*1.6))
            if out.length<.01: out=Vector(prev)
            out.normalize()
            u=tangent.cross(out)
            if u.length<.14: u=tangent.cross(Vector(prev))
            u.normalize()
            v=u.cross(tangent).normalized()
            if i and v.dot(Vector(prev))<0:
                u.negate()
                v.negate()
            prev=tuple(v)
            radius=max(.075,r*weight)
            def vertex(k,j):
                dx,dy,dz=(u*k+v*j)*radius
                return (width*(x+dx),eye+height*(y+dy),c.shift+z+dz)
            rows.append([vertex(sin(j*TAU/N),flat*cos(j*TAU/N)) for j in range(N)])
            yarn.append(vertex(.23,flat*1.045))
        c.grid('Swept lock',ink or color,rows,True,True)
        if glow:
            start=int(len(yarn)*.21)
            end=int(len(yarn)*(.72 if glow>0 else .92))
            track=yarn[start:end]
            c.line('Dry highlight' if glow>0 else 'Comb line',tint if glow>0 else shadow,
                   [(*p,.075+abs(glow)*sin(pi*j/(len(track)-1))**1.3)
                    for j,p in enumerate(track)],sub=1,n=5)

    if name=='hale':
        # Close sides and a short broken brush edge with a widow's peak.
        for i in range(54):
            angle=i*TAU/54
            start=cap(angle,.65 if cos(angle)>0 else .49)
            x=start[0]/width
            y=(start[1]-eye)/height
            z=start[2]-c.shift
            lock([(x*.88,y+2,z*.94,3),(x,y-3,z,3.25),
                  (x*1.08+1.6*sin(i*4),y-11-2*sin(i*2.4),z-4,.12)],
                 glow=.49 if i%5==1 else 0,flat=.75)
        for i in range(-12,13):
            t=i/12
            y=-54+13*t*t
            lock([(t*28,y+13,31-12*t*t,2),(t*30,y+4,23-10*t*t,3.9),
                (t*33+3*sin(i*3.4),y-3+1.8*cos(4*i),8,.12)],
                 glow=.37 if i%3==0 else 0,flat=.72)
        return

    # Asymmetric parting and the two long sweeps across the forehead.
    part=11 if name=='quer' else 8 if name in ('detective','student') else -4
    if name in ('elder','conductor','official'):
        for s in SIDES:
            for i in range(6):
                t=i/5
                lock([(0,-54+t*19,15+24*t,3.8),(s*18,-47+t*18,29+t*8,6),
                      (s*31,-31+t*15,19+t*6,6),(s*34,-23+t*10,3,4.4),
                      (s*30,-17+13*t,-20,.12)],glow=.68 if i%2 else -.37)
    elif name=='porter':
        for i in range(13):
            x=-31+5*i
            lock([(x,-22,32-abs(x)*.4,4),(x+3,-40,24-abs(x)*.45,5.5),
                  (x-7,-50+abs(x)*.41,12,4.4),(x-11,-55+abs(x)*.51,2,.12)],
                 glow=.64 if i%3 else -.5)
    else:
        for i in range(5):
            t=i/4
            lock([(part,-36,30,3),(part-4,-50+t*12,23+15*t,7.7),
                  (-12,-50+t*15,24+t*14,8.4),(-28,-37+t*14,21+8*t,8.4),
                  (-35,-30+t*17,4+15*t,5.5),(-31,-22+t*19,-12+19*t,.15)],
                 glow=.84 if i in (0,3) else -.51)
            lock([(part,-34,34,3.1),(part+10,-45+t*14,16+18*t,7),
                  (30,-35+t*14,13+14*t,7.5),(34,-24+t*15,1+17*t,5.4),
                  (31,-17+19*t,-13+24*t,.11)],glow=.78 if i in (1,4) else -.52)
        if name=='detective':
            lock([(11,-33,38,1.6),(3,-37,41,5),(-14,-32,43,6.4),
                  (-26,-24,36,3),(-27,-12,25,.12)],glow=.8)
            lock([(-30,-28,27,2),(-34,-22,21,4),(-31,-11,16,3),(-30,2,13,.08)])
            lock([(15,-34,31,2),(25,-24,34,4),(30,-13,22,3),(28,-4,18,.1)],glow=-.4)
            lock([(-15,-42,24,2),(-29,-34,24,3),(-39,-34,12,.3),(-39,-38,11,.06)])
        else:
            # Air between the tip and the main wave breaks up the outer silhouette.
            lock([(part,-29,36,2),(part-5,-47,38,7),(-10,-49,37,9),
                  (-23,-40,40,7),(-32,-29,35,5),(-45,-26,20,2.6),
                  (-50,-32,13,.12)],glow=1.07)
            lock([(part,-37,39,2),(-2,-38,45,8),(-10,-26,46,8),(-19,-15,44,5),
                  (-32,-14,33,2.6),(-38,-21,25,.08)],glow=.79)
            lock([(part,-36,41,1.8),(part-6,-48,38,2.3),(-6,-57,31,1.9),
                  (-19,-57,24,1.05),(-22,-51,22,.09)],glow=.4)
            lock([(17,-34,32,2.6),(26,-45,30,2.6),(36,-40,22,1.8),
                  (38,-30,17,1.05),(35,-27,23,.11)])
            if name=='lucian':
                lock([(2,-38,42,2),(-5,-27,46,5.2),(-2,-16,46,3),
                      (-8,-10,44,1.2),(-11,-11,41,.06)],glow=.62)
            if name=='student':
                lock([(-10,-36,31,3),(-15,-22,40,4),(-13,-13,43,3),(-17,-4,41,.16)])
                lock([(3,-36,30,3),(0,-24,43,4),(1,-13,43,2),(-3,-8,41,.11)])

    for s in SIDES:
        for j in range(7):
            t=j/6
            val=-2 if short else 4 if long_wave else 0
            x=s*(33-23*t)
            length=(20 if not short else 13)+val+11*t
            lock([(x*.46,-51,-12,4),(x*.86,-35,-37+t*-7,5.1),
                  (x*1.23,-10,-27-20*t,6.8),(x*1.20,5,-25-17*t,6),
                  (x*.74,length,-23-9*t,.08)],glow=.7 if j%3==2 else -.56)
    if long_wave or name=='student':
        for s in SIDES:
            for j in range(8):
                t=j/7
                d=28-78*t
                amp=(1. if name=='quer' else .91 if name=='lucian' else .78)
                x=s*amp*(48-11*t+3.7*sin(2.7*j+s))
                end=(25 if long_wave else 3)+5.8*sin(j*2.2+s)+s*2
                drift=-6 if name=='quer' else 2
                # Layer arcs over different depths. Some tips turn inward, some flick out.
                lock([(s*18,-42,d*.52,3),(s*31,-26,d*.84,7.1),
                      (x*.91,-13,d,7.3),(x+drift*.55,-2+3*sin(j),d-6,6.4),
                      (x*.80+drift,end*.65,d-5,5.9),
                      (x*.78+drift,end,d-9,3.2),
                      ((x*(1.04 if j%2 else .56))+drift,end-7,d-4,.08)],
                     glow=.96 if j%3==1 else -.52,flat=.80)
            # Tighter, thinner separated curls at the temples. Do not mirror both sides.
            for j in range(4):
                h=(12-6*j if long_wave else 1-5*j) + s*3
                d=22-j*8
                dx=7 if name=='quer' and s<0 else -5 if name=='student' else 0
                r=46+dx+4*sin(j*2+s)
                lock([(s*27,h-16,d+4,2.2),(s*(r-9),h-9,d+5,4.6),
                      (s*r,h-7,d,2.8),(s*(r+8),h-11+5*sin(j),d-6,1.4),
                      (s*(r+8),h-18+5*sin(j),d-9,.59),
                      (s*(r+4),h-19+5*sin(j),d-12,.055)],glow=.62)
        if long_wave:
            for i in range(9):
                x=(i-4)*7.4
                lock([(x*.5,-31,-35,3),(x+3,-5,-48,6),
                      (x-4,14,-43,6),(x,27+3*sin(i),-34,4),(x+7,24,-28,.1)],
                     glow=.79 if i%2 else -.52,flat=.9)
    if name in ('conductor','elder'):
        c.oval('Bun',color,(0,eye+9,-52+c.shift),(31,24,25),26,16)
        for j in range(-2,3):
            c.line('Bun curl',tint,[(j*8-8,eye-9,-47+c.shift),(j*10,eye+7,-76+c.shift),
                         (j*8+8,eye+26,-49+c.shift)],1.1)
