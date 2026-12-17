"""Re-unwrap the sculpt's portrait and bake skin in rest-space coordinates."""
import bpy
import numpy as np


def unwrap(obj):
    # Build a temporary head with split seams. Body UVs and shape keys
    # never enter Edit mode. Preserve the original corner order on transfer.
    mesh = obj.data
    chart = mesh.uv_layers['Pigment']
    faces, corners, points, lookup = [], [], [], {}
    for poly in mesh.polygons:
        if poly.material_index > 3:
            continue
        face = []
        for loop in poly.loop_indices:
            vi = mesh.loops[loop].vertex_index
            key = vi, tuple(round(t, 5) for t in chart.data[loop].uv)
            if key not in lookup:
                lookup[key] = len(points)
                points.append(mesh.vertices[vi].co[:])
            face.append(lookup[key])
            corners.append(loop)
        faces.append(face)
    tmp = bpy.data.meshes.new('Head charts')
    tmp.from_pydata(points, [], faces)
    tmp.update()
    helper = bpy.data.objects.new('Head charts', tmp)
    bpy.context.scene.collection.objects.link(helper)
    bpy.ops.object.select_all(action='DESELECT')
    helper.select_set(True)
    bpy.context.view_layer.objects.active = helper
    tmp.uv_layers.new()
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.unwrap(method='ANGLE_BASED', margin=.008)
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.pack_islands(margin=.008, rotate=True, shape_method='CONVEX')
    bpy.ops.object.mode_set(mode='OBJECT')
    assert len(tmp.loops) == len(corners)
    # Align the largest chart to the midline of the face. Put detached
    # islands along the unused strip, leaving an external bleed margin.
    edges = [set() for _ in points]
    for edge in tmp.edges:
        a,b = edge.vertices
        edges[a].add(b)
        edges[b].add(a)
    unseen = set(range(len(points)))
    islands = []
    while unseen:
        group = {unseen.pop()}
        stack = list(group)
        while stack:
            more = edges[stack.pop()] & unseen
            group.update(more)
            unseen.difference_update(more)
            stack.extend(more)
        islands.append(sorted(group))
    islands.sort(key=len, reverse=True)
    coords = np.zeros((len(points),2))
    for loop in tmp.loops:
        coords[loop.vertex_index] = tmp.uv_layers.active.data[loop.index].uv
    main = islands[0]
    x,y,z = np.array(points)[main].T
    mid = (abs(x)<.006)&(y<-.05)
    up = (z[mid]-z[mid].mean()) @ coords[main][mid]
    up /= np.linalg.norm(up)
    coords[main] = coords[main] @ np.array([[up[1],up[0]],[-up[0],up[1]]])
    # Concentrate texels around the face with a monotone, symmetric warp.
    # Keep the perimeter and all seam correspondences intact.
    charts = coords[main]
    lo = charts.min(0)
    span = np.ptp(charts,axis=0)
    normal = (charts-lo)/span
    centre = np.median(normal[mid],axis=0)
    centre[0] = .5
    radius = np.where(normal<centre,centre,1-centre)
    rel = (normal-centre)/radius
    strength = 1.55 if obj.name.startswith('quer') else 2.05
    warped = np.arctan(strength*rel)/np.arctan(strength)
    coords[main] = lo + span*(centre+radius*warped)
    dims = np.ptp(coords[main],axis=0)
    axis = int(dims[0]>dims[1])
    factor = min(.97/dims[1-axis],.805/dims[axis])
    start = (.97-dims*factor)/2+.015
    start[axis] = .985-dims[axis]*factor
    coords[main] = (coords[main]-coords[main].min(0))*factor+start
    sizes = [np.ptp(coords[g],axis=0) for g in islands[1:]]
    gap = .012
    ratio = min((start[axis]-.03)/max(s[axis] for s in sizes),
                (.97-gap*len(sizes))/sum(s[1-axis] for s in sizes))
    cursor = .015
    for g,dim in zip(islands[1:],sizes):
        origin = np.full(2,.015)
        origin[1-axis] = cursor
        coords[g] = (coords[g]-coords[g].min(0))*ratio+origin
        cursor += dim[1-axis]*ratio+gap
    assert np.isfinite(coords).all() and coords.min()>0 and coords.max()<1
    for i, loop in enumerate(corners):
        chart.data[loop].uv = coords[tmp.loops[i].vertex_index]
    bpy.data.objects.remove(helper, do_unlink=True)
    bpy.data.meshes.remove(tmp)
    bpy.context.view_layer.objects.active = obj
    mesh.uv_layers.active = chart
    mesh.update()


def raster(mesh, size):
    # Rasterise each triangle at texel centres in Blender's lower-left system.
    xyz = np.zeros((size, size, 3), dtype='f')
    count = np.zeros((size, size), dtype=np.uint8)
    uv = mesh.uv_layers['Pigment'].data
    mesh.calc_loop_triangles()
    for tri in mesh.loop_triangles:
        if tri.material_index > 3:
            continue
        p = np.array([uv[i].uv[:] for i in tri.loops])*size-.5
        x0, y0 = np.maximum(0, np.ceil(p.min(0)).astype(int))
        x1, y1 = np.minimum(size, np.floor(p.max(0)).astype(int)+1)
        if x1 <= x0 or y1 <= y0:
            continue
        (a,b),(c,d) = p[1:]-p[0]
        det = a*d-b*c
        if abs(det) < 1e-8:
            continue
        y,x = np.ogrid[y0:y1,x0:x1]
        x,y = x-p[0,0], y-p[0,1]
        u,v = (d*x-c*y)/det, (a*y-b*x)/det
        j,i = np.where((u>=0)&(v>=0)&(u+v<=1))
        base,q,r = np.array([mesh.vertices[k].co[:] for k in tri.vertices])
        xyz[j+y0,i+x0] = base + u[j,i,None]*(q-base) + v[j,i,None]*(r-base)
        count[j+y0,i+x0] += 1
    print('Portrait coverage', (count>0).mean(), 'overlap', (count>1).mean())
    assert (count>1).mean()<.00001, 'Overlapping portrait UV charts'
    return xyz, count>0


def colour(points, female, skin):
    # Coordinates in half millimetres, from the orthographic fitting camera.
    unit = 2000*(1.65/1.622 if female else 1.75/1.749)
    x,y,z = points.T*unit
    x = abs(x)
    z = 300 + (3040 if female else 3220) - z + (.01777 if female else .0111)*unit
    rgb = np.tile(1.055*np.array(skin[:3])**(1/2.4)-.055,(len(x),1))
    def mix(t, target):
        rgb[:] += np.clip(t,0,1)[:,None]*(np.array(target)/255-rgb)
    def g(v,w):
        return np.exp(-(v/w)**2)
    face = np.clip((-y-52)/55,0,1)
    eye = 292 if female else 271
    mix(.34*g(x-81,34)*g(z-eye-44,31)*face, (249,138,111))
    ear = g(x-130,16)*g(z-310,46)*g(y,53)
    mix(.40*ear, (246,144,110))
    mix(.42*ear*g(y+13,18)*g(z-308,25), (134,60,45))
    mix(.28*ear*g(x-136,4), (255,216,177))
    mix(.18*g(x-65,40)*g(z-eye-20,11)*face,(245,135,103))
    mix(.25*g(x,10)*g(z-eye-41,32)*face,(255,221,175))
    mix(.24*g(x,24)*g(z-(356 if female else 339),18)*face, (252,146,112))
    mix(.19*g(x-55,33)*g(z-eye+8,17)*face, (156,68,47))
    # Tapered arches, without the old baked frown and cheek hatch marks.
    t = np.clip((x-18)/79,0,1)
    arc = eye-(22 if female else 25)-(18 if female else 10)*np.sin(t**1.55*2.57)+4*t**5
    width = (5.5 if female else 5.9)*(1-t**2.6)*np.minimum(1,t*5)**.7
    ink = np.clip(width+.45-abs(z-arc),0,1)*(x>18)*(x<97)
    mix(ink*face*(.84+.12*np.cos(x*.7+z*1.8)**2), (51,28,22) if female else (55,35,28))
    # Taper at the outer canthus and preserve the separate eyelid meshes.
    t = np.clip((x-28)/60,0,1)
    fold = eye-8-9*np.sin(t*2.95)-4*t
    mix(g(z-fold,1.5)*np.sin(t*np.pi)*face*.38,(117,54,32))
    mix(g(z-eye-12,2)*np.sin(t*np.pi)*face*.22,(252,199,153))
    mouth = (390 if female else 381) - 5*(x/37)**2
    lip = np.clip(1-(x/38)**2,0,1)
    mix(np.sqrt(lip)*g(z-mouth,9 if female else 6)*face*.84,(214,101,79) if female else (199,124,94))
    mix(g(z-mouth,1.5)*np.minimum(1,lip*5)*face*.72,(97,39,29))
    mix(g(z-mouth-5,1.6)*g(x,15)*face*.52,(255,199,157))
    mix(g(z-mouth,2.1)*g(x-34,4)*face*.65,(141,61,39))
    return rgb


def redraw(obj, female, out, surface):
    mesh = obj.data
    unwrap(obj)
    size = 2048
    xyz, valid = raster(mesh, size)
    pixels = np.ones((size,size,4),dtype='f')
    pixels[:,:,:3] = (.91,.70,.55)
    pixels[valid,:3] = colour(xyz[valid],female,mesh.materials[4].diffuse_color)
    # Bleed edge colours into the gutter for bilinear filtering and mipmaps.
    for step in range(8):
        for axis in (0,1):
            for shift in (-1,1):
                fill = ~valid & np.roll(valid,shift,axis)
                fill.swapaxes(0,axis)[0 if shift>0 else -1] = False
                j,i = np.where(fill)
                pixels[j,i] = pixels[j-shift*(axis==0),i-shift*(axis==1)]
                valid[fill] = True
    name = ('quer' if female else 'detective')+'_portrait'
    wireframe(mesh, out/(name+".svg"))
    img = bpy.data.images.new(name,size,size,alpha=False)
    img.pixels.foreach_set(pixels.ravel())
    img.update()
    img.filepath_raw = str(out/(name+'.png'))
    img.file_format = 'PNG'
    img.save()
    img.pack()
    for m in list(mesh.materials)[:4]:
        surface(m,img)


def wireframe(mesh, path):
    chart = mesh.uv_layers['Pigment'].data
    with path.open('w', encoding='utf8', newline='\n') as out:
        out.write('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 2048 2048">\n')
        out.write('<path fill="none" stroke="#20434a" stroke-width="0.8" d="\n')
        for poly in mesh.polygons:
            if poly.material_index < 4:
                uv = [chart[i].uv for i in poly.loop_indices]
                out.write('M'+' '.join(f'{2048*u:.1f},{2048*(1-v):.1f}' for u,v in uv)+'Z\n')
        out.write('"/></svg>\n')

