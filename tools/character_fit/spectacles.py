"""Fit the thin wire spectacles to the detective's hair plate in millimetres."""
import bpy
from math import cos, sin, tau
from mathutils import Vector


def spectacles(col):
    for o in list(col.objects):
        if o.name.split('.')[1] in ('Lens rim', 'Bridge', 'Temple'):
            bpy.data.objects.remove(o, do_unlink=True)

    def finish(name, color):
        mat = bpy.data.materials.new(name + ' / line')
        mat.use_nodes = True
        mat.diffuse_color = (*color, 1)
        node = mat.node_tree.nodes.get('Principled BSDF')
        node.inputs['Base Color'].default_value = mat.diffuse_color
        node.inputs['Metallic'].default_value = .56
        node.inputs['Roughness'].default_value = .34
        return mat

    brass = finish('Antique brass', (.34,.177,.076))
    light = finish('Polished brass', (.78,.49,.22))
    dark = finish('Bronze', (.15,.073,.034))

    def wire(name, points, radius, mat, closed=False):
        # Tilt the lens in profile and raise the hinge to clear the pupil.
        path = [Vector((x, y+(5.5-.17*(z+7.35))*min(1,max(0,(-y-30)/50)), z)) for x,y,z in points]
        verts, faces = [], []
        axis = Vector((0,-1,0))
        for i, point in enumerate(path):
            prev = path[i-1] if i or closed else point
            nxt = path[(i+1)%len(path)] if closed or i+1<len(path) else point
            tangent = (nxt-prev).normalized()
            lateral = axis.cross(tangent).normalized()
            axis = tangent.cross(lateral)
            for k in range(12):
                a = tau*k/12
                p = point + radius*(cos(a)*axis + sin(a)*lateral)
                verts.append((p+Vector((0,0,1624.878)))/1000)
                if i or closed:
                    j = 12*((i-1)%len(path))
                    h = (k+1)%12
                    faces.append((j+k,j+h,12*i+h,12*i+k))
        if not closed:
            faces.extend([tuple(reversed(range(12))),tuple(range(len(verts)-12,len(verts)))])
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(verts,[],faces)
        mesh.materials.append(mat)
        for face in mesh.polygons:
            face.use_smooth = True
        obj = bpy.data.objects.new('detective.'+name,mesh)
        col.objects.link(obj)
        obj.location.x = -.43

    # Measured pupil span 113 px. Rim centres at (264,274) and (383,266).
    for sign in (-1,1):
        def rim(a):
            x = 29.25 + 21.25*cos(a)
            return (sign*x, -87.5+.108*(x-8), -7.35+19.7*sin(a))
        wire('Lens rim',[rim(tau*i/96) for i in range(96)],.455,brass,True)
        wire('Lens rim',[(x,y-.42,z+.04) for x,y,z in
                         (rim(.55+i*.035) for i in range(36))],.115,light)
        wire('Bridge',[(sign*(8.2+1.25*cos(tau*i/32)),-87.9,-7+1.9*sin(tau*i/32))
                       for i in range(32)],.36,brass,True)
        wire('Temple',[(sign*x,y,z) for x,y,z in
                       [(50,-83,3),(55,-83,3),(56,-81,3),(60,-53,4),
                        (64,-26,3),(67,-8,4),(67,3,3),(66,13,-7)]],.56,dark)
        wire('Temple',[(sign*49.5,-83.6,3),(sign*54.3,-83.6,3)],1.05,brass)
        wire('Temple',[(sign*51,-84.6,3),(sign*53,-84.6,3)],.35,light)
    wire('Bridge',[(x,-88.2+.015*x*x,-.34-.044*x*x)
                   for x in (i*.4 for i in range(-22,23))],.65,brass)
