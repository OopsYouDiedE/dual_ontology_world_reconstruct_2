"""Parametric tailoring primitives in plate pixels, with +d facing the viewer.

A point is (image x relative to the centre, row from top, forward depth).
The conversion to metres and Blender coordinates happens only when binding a mesh.
"""
import math
from math import sin, cos, pi, sqrt, copysign
from mathutils import Vector
import bpy

TAU = math.tau
SIDES = (-1, 1)
PAPER = "e7cf9b"
CLOTH = "eeddb9"
INK = "201d21"
BRASS = "bd8b48"
LEATHER = "694331"
SHOE = "342a29"
LINEN = "dfc99f"
FORM = "cfbaa3"
ETCH = "864937"


def mix(a, b, t):
    return a + (b - a) * t


def lerp_curve(points, y):
    """Linearly sample the columns of an ordered profile at one row."""
    for a, b in zip(points, points[1:]):
        if y <= b[0]:
            t = max(0, (y - a[0]) / (b[0] - a[0]))
            return tuple(mix(p, q, t) for p, q in zip(a[1:], b[1:]))
    return points[-1][1:]


def power(x, p):
    return copysign(abs(x) ** p, x)


def shade(hex_color, factor):
    return ''.join(f'{min(255, round(int(hex_color[i:i+2],16) * factor)):02x}'
                   for i in (0, 2, 4))


def linear(hex_color):
    def srgb(v):
        return v / 12.92 if v < .04045 else ((v + .055) / 1.055) ** 2.4
    return tuple(srgb(int(hex_color[i:i+2], 16) / 255) for i in (0, 2, 4))


def material(color):
    if color in bpy.data.materials:
        return bpy.data.materials[color]
    mat = bpy.data.materials.new(color)
    mat.diffuse_color = (*linear(color), 1)
    mat.roughness = .84
    if color in (BRASS, 'd9ad65'):
        mat.metallic, mat.roughness = .6, .34
    elif color in (LEATHER, SHOE):
        mat.roughness = .48
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs['Base Color'].default_value = mat.diffuse_color
    bsdf.inputs['Roughness'].default_value = mat.roughness
    bsdf.inputs['Metallic'].default_value = mat.metallic
    bsdf.inputs['Specular IOR Level'].default_value = .25
    return mat


def dense(path, sub=3):
    """Centrally interpolated points; endpoints stay exactly on their landmarks."""
    if sub < 2 or len(path) < 3:
        return path
    pts = [path[0], *path, path[-1]]
    out = []
    for i in range(1, len(pts)-2):
        a, b, c, d = pts[i-1:i+3]
        for j in range(sub):
            t = j / sub
            out.append(tuple(v + .5*t*(w-u + t*(2*u-5*v+4*w-z +
                                 t*(3*v-u-3*w+z))) for u,v,w,z in zip(a,b,c,d)))
    return [*out, path[-1]]


class Tailor:
    def __init__(self, person):
        self.person = person
        self.__dict__.update(person)
        self.scale = self.height / (1000 * (self.foot - self.top))
        self.collection = bpy.data.collections.new(self.key)
        bpy.context.scene.collection.children.link(self.collection)
        self.collection['height_mm'] = self.height
        self.collection['plate_scale_mm'] = self.scale * 1000
        self.groups = {}
        self.parts = []
        self.show("1234", "Identity")

    def show(self, visible_in, part):
        """Name and membership for a separately editable subassembly."""
        key = visible_in + " " + part
        if key not in self.groups:
            col = bpy.data.collections.new(self.key + ' | ' + key)
            self.collection.children.link(col)
            col['fit_states'] = visible_in
            self.groups[key] = col
        self.group = self.groups[key]

    def point(self, p):
        x, y, d = p
        return Vector((x, -d, self.foot - y))*self.scale

    def mesh(self, name, color, verts, faces, smooth=True, reverse=False):
        data = bpy.data.meshes.new(name)
        data.from_pydata([self.point(v) for v in verts], [],
                         [tuple(reversed(f)) for f in faces] if reverse else faces)
        data.update()
        data.materials.append(material(color))
        if smooth:
            data.polygons.foreach_set("use_smooth", [True]*len(faces))
        obj = bpy.data.objects.new(self.key + '.' + name, data)
        self.group.objects.link(obj)
        obj['fit_states'] = self.group['fit_states']
        obj['piece'] = self.group.name.split(' | ',1)[1].split(' ',1)[1]
        obj['panel'] = name
        self.parts.append(obj)
        return obj

    def grid(self, name, color, rows, wrap=False, caps=False, reverse=False, smooth=True):
        """Ordered top-to-bottom edge loops, with an optional vertical opening."""
        n = len(rows[0])
        verts = [v for row in rows for v in row]
        faces = []
        for i in range(len(rows)-1):
            base = i*n
            for j in range(n if wrap else n-1):
                a, b = base+j, base+(j+1)%n
                faces.append((a, a+n, b+n, b))
        if wrap and caps:
            faces.append(tuple(range(n)))
            faces.append(tuple(reversed(range(len(verts)-n,len(verts)))))
        obj=self.mesh(name,color,verts,faces,smooth,reverse)
        obj['ring']=n
        return obj

    def loft(self, name, color, profile, n=32, sub=2, shape=None, exponent=1.,
             caps=True, opening=None):
        """profile rows = y, half-width, half-depth, optional x and d."""
        rows=[]
        for y,w,r,c,d in dense([tuple(p)+(0,)*(5-len(p)) for p in profile], sub):
            lo,hi = opening(y) if opening else (0,TAU)
            row=[]
            for j in range(n + (1 if opening else 0)):
                a=mix(lo,hi,j/n)
                x = c + w*power(sin(a),exponent)
                z = d + r*power(cos(a),exponent)
                row.append(shape(x,y,z,a) if shape else (x,y,z))
            rows.append(row)
        return self.grid(name,color,rows,not opening,caps)

    def oval(self, name, color, center, radii, n=18, m=10, tilt=0, spin=0):
        """Tilt in the illustration plane, spin about the vertical."""
        x,y,d=center
        w,h,r=radii
        rows=[]
        for j in range(m+1):
            b=mix(-pi/2+.01,pi/2-.01,j/m)
            row=[]
            for i in range(n):
                a=TAU*i/n
                u,v,z=w*cos(b)*sin(a),h*sin(b),r*cos(b)*cos(a)
                u,v=u*cos(tilt)-v*sin(tilt), u*sin(tilt)+v*cos(tilt)
                row.append((x+u*cos(spin)-z*sin(spin), y+v, d+z*cos(spin)+u*sin(spin)))
            rows.append(row)
        return self.grid(name,color,rows,True,True)

    def line(self, name, color, path, size=1., n=6, sub=3, flat=1.):
        """Sweep an elliptical section along a 3-D path. Optional 4th field is radius."""
        pts = dense([(*p,size) if len(p)==3 else p for p in path],sub)
        rows = []
        old = Vector((0,0,1))
        for i,p in enumerate(pts):
            tangent = (Vector(pts[min(i+1,len(pts)-1)][:3]) -
                       Vector(pts[max(i-1,0)][:3])).normalized()
            if abs(tangent.dot(old))>.995:
                old=Vector((1,0,0)) if abs(tangent.x)<.9 else Vector((0,1,0))
            u = tangent.cross(old).normalized()
            v = u.cross(tangent).normalized()
            old = v
            factor = max(.035,float(p[3]))
            c=Vector(p[:3])
            rows.append([tuple(c+factor*(sin(TAU*j/n)*u+flat*cos(TAU*j/n)*v)) for j in range(n)])
        return self.grid(name,color,rows,True,True)

    def patch(self, name, color, pts, thickness=1):
        """Thin cut pattern piece, e.g. lapel or stripe. Give the edges a real return."""
        n=len(pts)
        area=sum(pts[i-1][0]*p[1]-pts[i-1][1]*p[0] for i,p in enumerate(pts))
        if area>0:
            pts=pts[::-1]
        verts=pts+[(x,y,z-thickness) for x,y,z in pts]
        faces=[tuple(range(n)),tuple(reversed(range(n,2*n)))]
        for j in range(n):
            a,b=j,(j+1)%n
            faces.append((a,a+n,b+n,b))
        return self.mesh(name,color,verts,faces,False)

    def button(self, x, y, d, r=3, color=BRASS):
        self.oval("Button",shade(color,.58),(x,y,d), (r*1.06,r*1.06,r*.45),12,6)
        self.oval("Face",color,(x,y,d+r*.28), (r*.85,r*.85,r*.36),12,6)

    def ribbon(self,name,color,path,width,sub=3,reverse=False):
        """Lay a bias strip down the surface, e.g. a shoulder strap."""
        pts=dense(path,sub)
        rows=[]
        for i,(x,y,z) in enumerate(pts):
            x1,y1,_=pts[max(0,i-1)]
            x2,y2,_=pts[min(len(pts)-1,i+1)]
            norm=max(.01,math.hypot(x2-x1,y2-y1))
            dx,dy=(y2-y1)*width/2/norm,(x1-x2)*width/2/norm
            rows.append([(x-dx,y-dy,z),(x,y,z+1),(x+dx,y+dy,z)])
        return self.grid(name,color,rows,reverse=reverse)
