"""Pack the original body seams, then bake the three ink views onto the evaluated rest surface."""
import re
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree


def pack(obj, points):
    mesh = obj.data
    source = mesh.uv_layers['SOMA'].data
    faces, corners, verts, lookup = [], [], [], {}
    for poly in mesh.polygons:
        if poly.material_index < 3:
            continue
        face = []
        for loop in poly.loop_indices:
            vi = mesh.loops[loop].vertex_index
            key = vi, tuple(round(t, 5) for t in source[loop].uv)
            if key not in lookup:
                lookup[key] = len(verts)
                verts.append(points[vi])
            face.append(lookup[key])
            corners.append(loop)
        faces.append(face)
    tmp = bpy.data.meshes.new('Body charts')
    tmp.from_pydata(verts, [], faces)
    tmp.update()
    helper = bpy.data.objects.new('Body charts', tmp)
    bpy.context.scene.collection.objects.link(helper)
    bpy.ops.object.select_all(action='DESELECT')
    helper.select_set(True)
    bpy.context.view_layer.objects.active = helper
    layer = tmp.uv_layers.new()
    for i,loop in enumerate(corners):
        layer.data[i].uv = source[loop].uv
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=.004, rotate=True, shape_method='CONVEX')
    bpy.ops.object.mode_set(mode='OBJECT')
    assert len(tmp.loops)==len(corners)
    uv = np.zeros((len(mesh.loops),2))
    uv[corners] = np.array([l.uv[:] for l in tmp.uv_layers.active.data])
    assert uv.min()>=0 and uv.max()<=1
    bpy.data.objects.remove(helper,do_unlink=True)
    bpy.data.meshes.remove(tmp)
    bpy.context.view_layer.objects.active = obj
    return uv


def raster(mesh, uv, points, size):
    # Interpolate both the surface and the old paint coordinates before replacing them.
    samples = np.zeros((size,size,5),dtype='f')
    count = np.zeros((size,size),dtype=np.uint8)
    paint = mesh.uv_layers['BodyPaint'].data
    mesh.calc_loop_triangles()
    for tri in mesh.loop_triangles:
        if tri.material_index<3:
            continue
        p = uv[list(tri.loops)]*size-.5
        x0,y0 = np.ceil(p.min(0)).astype(int)
        x1,y1 = np.floor(p.max(0)).astype(int)+1
        (a,b),(c,d) = p[1:]-p[0]
        det = a*d-b*c
        assert abs(det)>1e-8, tri.index
        if x1<=x0 or y1<=y0:
            continue
        y,x = np.ogrid[y0:y1,x0:x1]
        x,y = x-p[0,0],y-p[0,1]
        u,v = (d*x-c*y)/det,(a*y-b*x)/det
        j,i = np.where((u>=0)&(v>=0)&(u+v<=1))
        data = np.zeros((3,5))
        data[:,:3] = points[list(tri.vertices)]
        if tri.material_index==12:
            data[:,3:] = [paint[l].uv[:] for l in tri.loops]
        base,q,r = data
        samples[j+y0,i+x0] = base+u[j,i,None]*(q-base)+v[j,i,None]*(r-base)
        count[j+y0,i+x0] += 1
    print('Atlas coverage', (count>0).mean(), 'overlap', (count>1).sum(),flush=True)
    assert (count>1).mean()<.00001
    return samples,count>0


def ink_field(path):
    # The project's tapered SVG strokes are paired quadratic Beziers.
    # Sample their centreline and local half-width on a half-mm grid.
    mask = np.zeros((3820,5040),dtype='f')
    strokes = re.findall(r'translate\((\d+) 0\) scale\((-?1) 1\)" opacity="([.\d]+)" d="([^"]+)"',path.read_text())
    assert strokes
    for origin,sign,opacity,curves in strokes:
        for segment in curves.split('M')[1:]:
            p,a,q,b,end = np.array([float(v) for v in re.findall(r'-?[\d.]+',segment)]).reshape(5,2)
            assert np.array_equal(p,end)
            t = np.linspace(0,1,round(np.linalg.norm(p-q)*4)+2)[:,None]
            c = (1-t)**2*p + t*(1-t)*(a+b) + t**2*q
            c[:,0] = float(origin)+float(sign)*c[:,0]
            width = np.linalg.norm(a-b)*t*(1-t)
            i,j = (2*c).astype(int).T
            for dx in range(-4,5):
                for dy in range(-4,5):
                    dist = np.hypot(i+dx+.5-c[:,0]*2,j+dy+.5-c[:,1]*2)
                    alpha = float(opacity)*np.clip(width[:,0]*2+.5-dist,0,1)
                    np.maximum.at(mask,(j+dy,i+dx),alpha)
    return mask


def bake(obj, out, surface, size=4096):
    mesh = obj.data
    actor = obj.name.split('.')[0]
    assert len(mesh.materials)==13 and 'Black paint' in mesh.materials[12].name
    p = np.array([v.co[:] for v in mesh.shape_keys.key_blocks[0].data])
    p = (p*obj.scale.x+[0,0,obj.location.z])*1000
    uv = pack(obj,p/1000)
    samples,valid = raster(mesh,uv,p,size)
    hits = np.flatnonzero(valid)
    bvh = BVHTree.FromPolygons(p.tolist(),[t.vertices[:] for t in mesh.loop_triangles],all_triangles=True)
    field = ink_field(out/(actor+'_muscle.svg'))
    paint = next(n.image for n in mesh.materials[12].node_tree.nodes if n.type=='TEX_IMAGE')
    raw = np.empty((2048,2048,4),dtype='f')
    paint.pixels.foreach_get(raw.ravel())
    skin = np.array(mesh.materials[4].diffuse_color[:3])
    skin = 1.055*skin**(1/2.4)-.055
    print('skin',actor,skin,raw[0,0],flush=True)
    pixels = np.ones((size,size,4),dtype='f')
    pixels[:,:,:3] = skin
    counts = np.zeros(3,dtype=int)
    for start in range(0,len(hits),250000):
        indices = hits[start:start+250000]
        xyz = samples.reshape(-1,5)[indices]
        x,y,z,u,v = xyz.T
        color = raw[(v*2048).astype(int),(u*2048).astype(int),:3]
        color[u==0] = skin
        if actor=="quer":
            # The legacy planar band crossed the inner arms below the axilla.
            color[(z>1100)&(abs(x)>127)] = skin
        for view,(column,axis) in enumerate(((420+x,(0,-1,0)),(1260+y,(1,0,0)),(2100-x,(0,1,0)))):
            alpha = field[(2*(1845-z)).astype(int),(2*column).astype(int)]
            for k in np.flatnonzero(alpha):
                # Reflect the near-side profile onto the opposite limb.
                direction = axis if view!=1 or x[k]>=0 else (-1,0,0)
                origin = xyz[k,:3]+np.array(direction)*.08
                if bvh.ray_cast(origin,direction,900)[0] is not None:
                    alpha[k]=0
            if view==1:
                alpha[z>1370] *= .45
            counts[view] += np.count_nonzero(alpha)
            color += alpha[:,None]*(np.array([116,56,38])/255-color)
        pixels.reshape(-1,4)[indices,:3] = color
    print(actor,'ink texels',counts,flush=True)
    assert min(counts)>1000
    del samples,field,hits
    # Extend chart colours into the gutters without wrapping across the canvas.
    for step in range(7):
        for axis in (0,1):
            for shift in (-1,1):
                fill = ~valid & np.roll(valid,shift,axis)
                fill.swapaxes(0,axis)[0 if shift>0 else -1] = False
                j,i = np.where(fill)
                pixels[j,i] = pixels[j-shift*(axis==0),i-shift*(axis==1)]
                valid[fill] = True
    name = actor+'_body_atlas'
    img = bpy.data.images.new(name,size,size,alpha=False)
    img.pixels.foreach_set(pixels.ravel())
    img.update()
    img.filepath_raw = str(out/(name+'.png'))
    img.file_format = 'PNG'
    img.save()
    img.pack()
    chart = mesh.uv_layers['BodyPaint']
    material = surface(bpy.data.materials.new(name),img,'BodyPaint')
    for poly in mesh.polygons:
        if poly.material_index>=3:
            for loop in poly.loop_indices:
                chart.data[loop].uv = uv[loop]
            poly.material_index=3
    mesh.materials[3]=material
    while len(mesh.materials)>4:
        mesh.materials.pop(index=len(mesh.materials)-1)
    mesh.update()
