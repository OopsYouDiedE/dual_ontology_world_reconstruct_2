"""Local cloth clearance in plate units. Never weld separate articles."""
import numpy as np
from mathutils.bvhtree import BVHTree
from soma_fit import smooth


def tree(v,faces):
    # The mapping from drawing axes to Blender axes reverses orientation.
    return BVHTree.FromPolygons(v.tolist(),np.asarray(faces)[:,::-1].tolist())


def relax(delta,f,weight,count=3):
    src=f.ravel()
    dst=np.roll(f,-1,axis=1).ravel()
    a,b=np.r_[src,dst],np.r_[dst,src]
    num=np.maximum(1,np.bincount(a,minlength=len(delta)))
    for _ in range(count):
        middle=np.stack([np.bincount(a,weights=v[b],minlength=len(delta)) for v in delta.T],axis=1)
        delta+=weight[:,None]*(middle/num[:,None]-delta)
    return delta


def clear(surface,vertices,faces,weight,gap,stick=None,steps=4):
    """Spread a one-sided contact correction through neighbouring cloth faces."""
    active=np.flatnonzero(weight>.001)
    for step in range(steps):
        delta=np.zeros_like(vertices)
        for i in active:
            hit,n,_,distance=surface.find_nearest(vertices[i])
            if hit is None:continue
            normal=np.array(n)
            signed=np.dot(normal,vertices[i]-hit)
            push=max(0.,gap-signed)
            if step==0 and stick is not None and signed>gap:
                push=(gap-signed)*stick[i]
            delta[i]=np.clip(push,-11,10)*normal
        if step<steps-1:
            delta=relax(delta,faces,np.full(len(delta),.55),4-step)
        vertices+=delta*weight[:,None]
    return vertices


def against_skin(c,v,faces,rim):
    # A sleeveless tank exposes part of the same shoulder that supports
    # its strap. Conform the binding and clear the sides of the rib cage.
    b=c.body
    x,y,d=v.T
    top=smooth((c.s+116-y)/46)
    anchor=np.zeros(len(v))
    anchor[rim]=.77
    limit=top*smooth((abs(x)-c.neck+12)/22)
    surface=tree(b.verts,b.f[b.w[b.f].mean(1)<.53])
    original=v.copy()
    v=clear(surface,v,faces,limit,4.4,anchor,steps=4)
    w=smooth((abs(x)-c.chest+18)/15)*smooth((y-c.s-16)/36)
    v=original+relax(v-original,faces,.31+w*.38,5)
    # Relax tension at the bottom of the armscye instead of letting a
    # single point project beyond both the shoulder strap and side seam.
    relax(v,faces,w*.61,5)
    # Support between widely spaced rows across the pectorals.
    v[:,2]+=np.sign(d)*smooth((abs(d)-24)/15)*3.1*np.exp(-((y-c.bust)/37)**2)
    return v


def fabric(c,ob):
    from sewing import read
    return tree(read(c,ob),[p.vertices[:] for p in ob.data.polygons])


def front_ease(c,name,v,faces,arms):
    """Shape the front of Quer's three tops on the fitted chest, across the sternum."""
    b=c.body
    x,y,d=v.T
    surface=tree(b.verts,b.f[b.w[b.f].mean(1)<.30])
    gap={'Cotton jersey':3.6,'Shirt':6.6,'Cropped jacket':10.}.get(name,6.)
    w=smooth((y-c.s-2)/35)*smooth((c.waist-y)/42)
    w*=smooth((d-5)/26)*smooth((c.chest+6-abs(x))/29)*(1-np.abs(arms))
    target=d.copy()
    for j in np.flatnonzero(w>.001):
        # Woven fronts bridge the hollow in the middle. Never transfer the
        # centre crease to the button band or the front of the short coat.
        sample=max(abs(x[j]),12 if name=='Cotton jersey' else 18)
        hit=surface.ray_cast((sample,y[j],160),(0,0,-1))[0]
        if hit is not None:
            target[j]=max(d[j],hit[2]+gap)
    delta=relax((target-d)[:,None]*w[:,None],faces,.38*w,3)[:,0]
    d+=np.maximum(delta,.72*(target-d)*w)
    ease=np.exp(-((y-c.bust-39)/22)**2)
    d+=ease*w*(3. if name=='Cotton jersey' else 6.5 if name=='Shirt' else 9.)
    d[:]=relax(d[:,None].copy(),faces,.51*w,4)[:,0]


def sit(surface,p,side=1,gap=1.6):
    q=p.copy()
    for v in q:
        hit,_,_,_=surface.ray_cast((v[0],v[1],200.*side),(0.,0.,-side))
        if hit is not None:v[2]=hit[2]+gap*side
    return q


def braces(c,tank):
    """One bent ribbon per side over the actual tank, crossing on the back."""
    surface=fabric(c,tank)
    c.show('12','Dungarees')
    for s in (-1,1):
        rows=[]
        # Turn around the shoulder rather than clipping straight through it.
        for t in np.linspace(0.,np.pi,45):
            row=[]
            for u in np.linspace(-1,1,5):
                x=s*(34+12*np.sin(t*.85))+u*8.6
                direction=np.array([0,-np.sin(t),np.cos(t)])
                center=np.array([x,c.s+21,-1.])
                hit,_,_,_=surface.ray_cast(center,direction)
                if hit is None:
                    hit=center+direction*60.
                q=np.array(hit)+direction*(2.2+.48*(1-u*u))
                # Lay the front ends outside the overalls bib.
                if t<.62:q[2]=max(q[2],69.9-18*t)
                row.append(q)
            rows.append(row)
        edge=np.asarray(rows[-1])
        for t in np.linspace(0,1,26)[1:]:
            row=edge.copy()
            row[:,1]=edge[:,1]*(1-t)+334*t
            row[:,0]-=s*64*t
            rows.append(sit(surface,row,-1,2.4+1.5*(s>0)))
        first=np.array(rows[0])
        rows.insert(0,first+[0,18,1])
        rows.insert(1,first+[0,9,1])
        # Create the ribbon in its own material. Its lower crossing is free.
        c.grid('Bib strap','383443',rows,reverse=True)


def attachments(c):
    from sewing import read,write
    panels={ob['panel']:ob for ob in c.sewn}
    if 'Tank top' in panels:
        tank=panels['Tank top']
        braces(c,tank)
        # Under a jacket only the placket area is exposed. Keep the full
        # sleeveless cut for daywear and the separate garment inspection.
        p=read(c,tank)
        copy=tank.copy()
        copy.data=tank.data.copy()
        copy.name=c.key+'.Tucked vest'
        copy['panel']='Tucked vest'
        copy['fit_states']='1'
        c.show('1','Dungarees')
        c.group.objects.link(copy)
        c.parts.append(copy)
        c.show('2','Dungarees')
        for group in list(tank.users_collection):group.objects.unlink(tank)
        c.group.objects.link(tank)
        tank['fit_states']='2'
        x,y,d=p.T
        tuck=smooth((abs(x)-25)/35)
        x*=1-.25*tuck
        d*=.91-.23*tuck
        y+=smooth((c.s+6-y)/38)*(7+13*tuck)
        write(c,copy,p)
    if 'Waistcoat' in panels and 'Shirt' in panels:
        # The waistcoat ends at the armhole. Move it over the shirt
        # instead of fusing it to the shirt or its sleeves.
        vest=panels['Waistcoat']
        p=read(c,vest)
        f=np.array([poly.vertices[:] for poly in vest.data.polygons])
        x,y,d=p.T
        w=smooth((c.bust+61-y)/34)*smooth((abs(x)-(12 if c.key=='official' else 29))/26)
        clear(fabric(c,panels['Shirt']),p,f,w,2.6,steps=5)
        write(c,vest,p)
    # Attach details to their actual cut, after the measured adjustments.
    mounts={'Shirt','Cropped jacket','Uniform','Waistcoat','Overcoat','Duty tunic','Jacket','Topcoat','Cutaway skirt'}
    for name in mounts.intersection(panels):
        base=panels[name]
        surface=fabric(c,base)
        for ob in c.parts:
            if ob['piece']!=base['piece']:continue
            piece=ob['panel']
            if piece in ('Button','Face'):
                p=read(c,ob)
                midpoint=p.mean(0,keepdims=True)
                if abs(midpoint[0,0])>c.elbow[0]-8:continue
                rise=(4.9 if name=='Jacket' else 1.45)+(.9 if piece=='Face' else 0)
                if name=='Overcoat':rise+=.6
                fit=sit(surface,midpoint,1,rise)
                write(c,ob,p+(fit-midpoint))
            if piece in ('Notch lapel','Lapel edge','Diagonal lapel','Lower lapel','Flap','Asymmetric closure'):
                p=read(c,ob)
                # Only lift corners that fell behind the new shoulder cut.
                drape=sit(surface,p,1,4.95 if piece=='Lapel edge' else 1.3 if piece=='Asymmetric closure' else 3.9)
                p[:,2]=np.maximum(drape[:,2],p[:,2])
                write(c,ob,p)
