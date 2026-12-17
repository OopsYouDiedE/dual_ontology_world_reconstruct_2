"""Pack the original body seams, bake flat pigment and a separate tangent-space relief."""
import bpy
import numpy as np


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


def raster(mesh, uv, points, size, frame=None):
    # Interpolate both the surface and the old paint coordinates before replacing them.
    width = 5 if frame is None else 9
    samples = np.zeros((size,size,width),dtype='f')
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
        data = np.zeros((3,width))
        data[:,:3] = points[list(tri.vertices)]
        if frame is not None:
            data[:,3:] = frame[list(tri.loops)]
        elif tri.material_index==12:
            data[:,3:] = [paint[l].uv[:] for l in tri.loops]
        base,q,r = data
        samples[j+y0,i+x0] = base+u[j,i,None]*(q-base)+v[j,i,None]*(r-base)
        count[j+y0,i+x0] += 1
    print('Atlas coverage', (count>0).mean(), 'overlap', (count>1).sum(),flush=True)
    assert (count>1).mean()<.00001
    return samples,count>0


def bake(obj, out, surface, size=4096):
    mesh = obj.data
    actor = obj.name.split('.')[0]
    assert len(mesh.materials)==13 and 'Black paint' in mesh.materials[12].name
    p = np.array([v.co[:] for v in mesh.shape_keys.key_blocks[0].data])
    p = (p*obj.scale.x+[0,0,obj.location.z])*1000
    uv = pack(obj,p/1000)
    samples,valid = raster(mesh,uv,p,size)
    hits = np.flatnonzero(valid)
    paint = next(n.image for n in mesh.materials[12].node_tree.nodes if n.type=='TEX_IMAGE')
    raw = np.empty((2048,2048,4),dtype='f')
    paint.pixels.foreach_get(raw.ravel())
    skin = np.array(mesh.materials[4].diffuse_color[:3])
    skin = 1.055*skin**(1/2.4)-.055
    print('skin',actor,skin,raw[0,0],flush=True)
    pixels = np.ones((size,size,4),dtype='f')
    pixels[:,:,:3] = skin
    for start in range(0,len(hits),250000):
        indices = hits[start:start+250000]
        xyz = samples.reshape(-1,5)[indices]
        x,y,z,u,v = xyz.T
        color = raw[(v*2048).astype(int),(u*2048).astype(int),:3]
        color[u==0] = skin
        if actor=="quer":
            # The legacy planar band crossed the inner arms below the axilla.
            color[(z>1100)&(abs(x)>127)] = skin
        pixels.reshape(-1,4)[indices,:3] = color
    del samples,hits
    extend(pixels,valid)
    name = actor+'_body_atlas'
    img = store(out,name,pixels)
    del pixels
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

    normal = relief(obj,uv,p,out,actor)
    tree = material.node_tree
    tex = tree.nodes.new('ShaderNodeTexImage')
    tex.image = normal
    tex.location = (-560,-420)
    node = tree.nodes.new('ShaderNodeNormalMap')
    node.uv_map = 'BodyPaint'
    node.location = (-280,-420)
    tree.links.new(next(n for n in tree.nodes if n.type=='UVMAP').outputs[0],tex.inputs[0])
    tree.links.new(tex.outputs[0],node.inputs['Color'])
    shader = next(n for n in tree.nodes if n.type=='BSDF_PRINCIPLED')
    tree.links.new(node.outputs[0],shader.inputs['Normal'])


def extend(pixels,valid):
    # Dilate chart borders without wrapping.
    for step in range(7):
        for axis in (0,1):
            for shift in (-1,1):
                fill = ~valid & np.roll(valid,shift,axis)
                fill.swapaxes(0,axis)[0 if shift>0 else -1] = False
                j,i = np.where(fill)
                pixels[j,i] = pixels[j-shift*(axis==0),i-shift*(axis==1)]
                valid[fill] = True


def store(out,name,pixels,linear=False):
    size = len(pixels)
    img = bpy.data.images.new(name,size,size,alpha=False)
    if linear:
        img.colorspace_settings.name = 'Non-Color'
    img.pixels.foreach_set(pixels.ravel())
    img.update()
    img.filepath_raw = str(out/(name+'.png'))
    img.file_format = 'PNG'
    img.save()
    img.pack()
    return img


def slope(points,f):
    # Ellipsoidal muscle bellies in rest-space mm. Differentiate in 3D,
    # then project onto each chart's MikkTSpace frame, including mirrored UVs.
    x,y,z = points.T
    grad = np.zeros_like(points)
    def belly(cx,cy,cz,w,d,h,tilt,peak):
        u = abs(x)-cx-tilt*(z-cz)
        v = y-cy
        t = z-cz
        r = (u/w)**2+(v/d)**2+(t/h)**2
        mask = r<16
        a = peak*np.exp(-.5*r[mask])
        dx = u[mask]/w**2
        grad[mask,0] += a*dx*np.sign(x[mask])
        grad[mask,1] += a*v[mask]/d**2
        grad[mask,2] += a*(t[mask]/h**2-tilt*dx)
    if not f:
        belly(72,-94,1301,42,42,31,.17,4.1)
        belly(67,-93,1262,39,31,15,.18,-1.35)
        belly(97,-53,1191,19,34,67,.27,2.1)
    for i in range(3):
        belly(32,-93,(1144 if f else 1219)-i*53,20,34,23,.04,1.35 if f else 2.95)
    belly(74 if f else 91,-59,1075 if f else 1112,18,29,59,.21,2.3)
    belly(144 if f else 181,-14,1310 if f else 1375,32,47,45,-.35,3.7)
    belly(176 if f else 216,-30,1200 if f else 1245,20,27,64,-.32,3.1)
    belly(187 if f else 226,41,1170 if f else 1210,23,27,68,-.34,2.5)
    belly(245 if f else 289,-26,1040,17,26,56,-.45,2.1)
    # Scapula, lats and spinal erectors.
    belly(69,72,1280 if f else 1340,32,37,46,.46,3.3)
    belly(82 if f else 105,48,1190 if f else 1245,24,32,71,.32,3.5)
    belly(29,71,1130 if f else 1190,18,39,109,.07,2.9)
    # Quadriceps, hamstrings and two calf heads.
    knee = 572 if f else 608
    belly(91,-64,knee+161,25,36,93,-.12,3.5)
    belly(127,-30,knee+130,22,37,82,-.05,3.2)
    belly(72,-47,knee+63,17,32,41,.09,2.6)
    belly(109,55,knee+155,26,38,98,-.13,3.1)
    belly(107,59,knee-157,19,33,67,-.09,3.3)
    belly(142,52,knee-137,18,34,60,-.11,2.7)
    return grad*(.76 if f else 1.0)


def relief(obj,uv,p,out,actor,size=2048):
    bpy.context.view_layer.update()
    mesh = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    mesh.calc_tangents(uvmap='BodyPaint')
    frame = np.array([(*l.tangent,*l.bitangent) for l in mesh.loops])
    samples,valid = raster(mesh,uv,p,size,frame)
    pixels = np.ones((size,size,4),dtype='f')
    pixels[:,:,:2] = .5
    hits = np.flatnonzero(valid)
    for start in range(0,len(hits),200000):
        indices = hits[start:start+200000]
        a = samples.reshape(-1,9)[indices]
        g = slope(a[:,:3],actor=='quer')
        n = np.column_stack(((a[:,3:6]*g).sum(1),(a[:,6:9]*g).sum(1),np.ones(len(a))))
        n /= np.linalg.norm(n,axis=1,keepdims=True)
        assert np.min(n[:,2])>.92
        pixels.reshape(-1,4)[indices,:3] = .5+.5*n
    extend(pixels,valid)
    return store(out,actor+'_body_normal',pixels,True)
