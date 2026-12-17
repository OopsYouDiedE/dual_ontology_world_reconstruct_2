"""Style pass in millimetres after fitting the body and eyelids."""
import bpy
import numpy as np
from math import sin, cos, pi


def shift(obj, delta):
    keys = obj.data.shape_keys
    for layer in [obj.data.vertices] + ([k.data for k in keys.key_blocks] if keys else []):
        for v, d in zip(layer, delta):
            v.co = np.asarray(v.co) + d
    obj.data.update()


def eyes(col, female):
    from mathutils.bvhtree import BVHTree
    domes = {}
    for obj in col.objects:
        if obj.name.split('.')[1] == 'Sclera':
            mesh = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
            coords = [v.co * (1000 * obj.scale.x) for v in mesh.vertices]
            domes[coords[0].x > 0] = BVHTree.FromPolygons(coords,[f.vertices[:] for f in mesh.polygons])
    # Four concentric rings on the eye dome. Preserve angular order and winding.
    for obj in col.objects:
        name = obj.name.split('.')[1]
        if name not in ('Limbus', 'Iris', 'Pupil', 'Glint'):
            continue
        scale = 1000 * obj.scale.x
        p = np.array([v.co[:] for v in obj.data.shape_keys.reference_key.data])*scale
        assert len(p) == 4*28
        q = p.copy()
        right = p[:,0].mean() > 0
        cx = (1 if right else -1)*27.8135
        cz = 1624.878 - obj.location.z*1000
        radius, depth = dict(Limbus=(6.86,67.26), Iris=(6.11,67.46),
                             Pupil=(4.05,67.66), Glint=(1.12,67.86))[name]
        if right and name == 'Pupil':
            radius *= 1.04
        for j, factor in enumerate((.006,.36,.71,1)):
            ring = slice(j*28,(j+1)*28)
            x,z = p[ring,0],p[ring,2]
            # The two eyes have opposite winding in the source.
            t = np.arange(28)*pi/14 * (1 if np.sum(x*np.roll(z,-1)-z*np.roll(x,-1))>0 else -1)
            q[ring,0] = cx + radius*factor*np.sin(t) - (1.84 if name=='Glint' else 0)
            q[ring,2] = cz - radius*factor*np.cos(t) + (1.95 if name=='Glint' else 0)
        if female:
            q = p.copy()
        # Follow the real sclera instead of assuming a perfect sphere.
        for v in q:
            hit = domes[right].ray_cast((v[0],-120,v[2]),(0,1,0))[0]
            assert hit is not None
            v[1] = hit.y - (depth - 67.0)
        shift(obj,(q-p)/scale)


def style(col, female):
    eyes(col, female)
    ink = bpy.data.materials['Ink']
    offset = .43 if female else -.43

    def lock(points, width, squash=.45, material=ink):
        # Catmull-Rom centreline, transported elliptical profile, tapered ends.
        pts = np.array([points[0], *points, points[-1]],float)
        rows = []
        for a,b,c,d in zip(pts,pts[1:],pts[2:],pts[3:]):
            for t in np.arange(6)/6:
                rows.append(b+.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*b-a-3*c+d))))
        rows.append(pts[-1])
        vertices,faces = [],[]
        axis = np.array([0.,-1.,0.])
        for i,(x,y,z,r) in enumerate(rows):
            v = (rows[min(i+1,len(rows)-1)]-rows[max(0,i-1)])[:3]
            v /= np.linalg.norm(v)
            w = np.cross(axis,v)
            w /= np.linalg.norm(w)
            axis = np.cross(v,w)
            for k in range(12):
                t = k*pi/6
                vertices.append(((x,y,z)+max(.018,r)*width*(w*cos(t)+squash*axis*sin(t)))/1000)
                if i:
                    u = 12*i+k
                    h = 12*i+(k+1)%12
                    faces.append((u-12,h-12,h,u))
        faces += [tuple(reversed(range(12))),tuple(range(len(vertices)-12,len(vertices)))]
        mesh = bpy.data.meshes.new('Wave')
        mesh.from_pydata(vertices,[],faces)
        mesh.materials.append(material)
        for poly in mesh.polygons:
            poly.use_smooth=True
        obj = bpy.data.objects.new(col.name+'.Wave',mesh)
        col.objects.link(obj)
        obj.location.x=offset

    if female:
        # Gather the old bob behind the ears. Replace the round extrusion with staggered waves.
        for obj in list(col.objects):
            name=obj.name.split('.')[1]
            if name=='Ponytail':
                bpy.data.objects.remove(obj,do_unlink=True)
            elif name in ('Swept lock','Combed crown','Dry highlight','Roots','Whorl','Parting'):
                p=np.array([v.co[:] for v in obj.data.vertices])*1000
                q=p.copy()
                weight=np.clip((1580-p[:,2])/125,0,1)*np.clip((p[:,1]+56)/80,0,1)
                q[:,2]+=weight*86
                q[:,0]*=1-.22*weight-.18*np.clip((abs(p[:,0])-63)/40,0,1)
                q[:,1]-=weight*13
                q[:,1]-=.54*np.maximum(p[:,1]-72,0)
                shift(obj,(q-p)/1000)
        red=next(o for o in col.objects if '.Ribbon' in o.name)
        red.location.z=1.625
        red.scale=(.032,.026,.026)
        for s in [-1,1]:
            lock([(0,96,1625,.5),(32*s,85,1647,1),(53*s,90,1641,.78),(10*s,110,1622,.1)],17,.43,red.data.materials[0])
            lock([(50*s,-66,1560,.6),(68*s,-53,1527,1),(59*s,-54,1494,.6),(68*s,-45,1475,0)],4)
        for i in range(11):
            t=i*2*pi/11
            a,b=cos(t),sin(t)
            lock([(0,85,1622,.56),(21+19*a,133,1650+18*b,.87),
                  (45+34*a,191+18*b,1617+29*b,1),(52+42*a,195+27*b,1550+21*a,1),
                  (88+36*a,216+28*b,1486+22*b,.8),(95+27*a,229+24*b,1442+25*b,.61),
                  (64+29*a,203+22*b,1396+32*b,.34),(75+37*a,189+17*b,1374+37*b,0)],
                 26 if i%3 else 13,.66)
    else:
        for s in [-1,1]:
            for i in range(3):
                lock([(8,-73,1711,.4),((32+i*9)*s,-91+i*8,1734-i*6,1),
                      ((64+i*6)*s,-92+i*8,1708-i*10,1),((73+i*8)*s,-78+i*8,1678-i*9,.72),
                      ((90+i*3)*s,-61+i*6,1663-i*10,.48),((98-i*6)*s,-42,1671-i*17,0)],14-i*3)
            lock([(15*s,-70,1710,.6),(60*s,-73,1719,1),(89*s,-41,1670,.88),(83*s,-29,1646,.44),(94*s,-14,1635,0)],15)
            lock([(58*s,-61,1695,.7),(86*s,-48,1660,1),(72*s,-39,1631,.63),(81*s,-24,1613,0)],9)
        lock([(10,-78,1716,.65),(-16,-98,1711,1),(-28,-94,1681,.9),(-48,-82,1660,.55),(-62,-78,1666,0)],17)
        lock([(13,-81,1714,.7),(-5,-105,1693,1),(3,-97,1664,.66),(-4,-89,1641,0)],9)
        lock([(2,-99,1705,.55),(-25,-100,1683,1),(-47,-93,1651,.5),(-43,-91,1634,0)],6)
