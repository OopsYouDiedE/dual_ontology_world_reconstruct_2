"""Run with Blender --background --factory-startup -P tools/character_fit/sculpt_pair.py from repository root."""
from pathlib import Path
from math import exp, sin, cos, pi
import sys
import bpy
import numpy as np

root = Path.cwd()
sys.dont_write_bytecode = True
sys.path.insert(0, str(root/'tools/character_fit'))
from body_fit import fit_body
from outer_lids import correct
from body_atlas import bake
from portrait_uv import redraw
from head_fairing import fair_head, fit_contours

out = root / 'docs/design/character_fit/models'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
parts = set('SOMA-X|Combed crown|Roots|Swept lock|Whorl|Parting|Dry highlight|Iris|Sclera|Pupil|Glint|Limbus|Upper eyelid|Lower eyelid|Lens rim|Temple|Bridge'.split('|'))
with bpy.data.libraries.load(str(out/'Transfer.blend')) as (src,dst):
    dst.objects = [n for n in src.objects if n.startswith(('detective.', 'quer.')) and n.split('.')[1] in parts]

def surface(m, image=None, uv='Pigment'):
    if not m.node_tree: m.use_nodes=True
    tree=m.node_tree
    tree.nodes.clear()
    shader=tree.nodes.new('ShaderNodeBsdfPrincipled')
    shader.inputs['Base Color'].default_value=m.diffuse_color
    shader.inputs['Roughness'].default_value=.63
    result=tree.nodes.new('ShaderNodeOutputMaterial')
    result.location=(320,0)
    tree.links.new(shader.outputs[0],result.inputs[0])
    if image:
        tex=tree.nodes.new('ShaderNodeTexImage')
        tex.image=image
        tex.location=(-320,0)
        channel=tree.nodes.new('ShaderNodeUVMap')
        channel.uv_map=uv
        channel.location=(-560,0)
        tree.links.new(channel.outputs[0],tex.inputs[0])
        tree.links.new(tex.outputs[0],shader.inputs[0])
        if not image.packed_file:
            image.pack()
    return m

def paint(actor, skin, female):
    # Projection is confined to the trunk. The original two UV maps stay intact.
    z,x=np.mgrid[.55:1.55:2048j,-.5:.5:2048j]
    x=abs(x)
    if female:
        mask=(z<.945+1.1*x*x)&(z>.782+.133*np.minimum(x/.15,1)**.82)
        mask|=(z>1.143)&(z<1.23+.035*np.exp(-((x-.077)/.044)**2))&(x<.143)
        mask|=(abs(x-.082)<.010)&(z>1.22)&(z<1.395)
    else:
        mask=(z>.796+.01*np.cos(x*20))&(z<.983+.6*x*x)
    pixels=np.ones((*mask.shape,4),dtype='f')
    pixels[:,:,:3]=1.055*np.array(skin[:3])**(1/2.4)-.055
    pixels[mask,:3]=(.045,.047,.06)
    img=bpy.data.images.new(actor+'.BodyPaint',2048,2048,alpha=False)
    img.pixels.foreach_set(pixels.ravel())
    img.update()
    img.pack()
    return surface(bpy.data.materials.new(actor+'.Black paint'),img,'BodyPaint')

def region(x,y,z,f):
    side='.L' if x>0 else '.R'
    x=abs(x)
    eye=1.523 if f else 1.632
    h=z-eye
    if h>-.103 and (h>-.066 or y<-.02):
        if x>.062 and -.06<h<.033 and y>-.042: return 'Ear'+side
        if y>-.018 or h>.071: return 'Scalp'
        if h>.034: return 'Forehead'
        if x<.015 and -.043<h<.025: return 'Nose'
        if h>.014: return 'Brow'+side
        if ((x-.028)/.025)**2+(h/.021)**2<1: return 'Orbit'+side
        if h<-.073: return 'Chin'
        if x<.034 and h<-.038: return 'Mouth'
        return ('Jaw' if h<-.045 else 'Cheek')+side
    if z>eye-.15: return 'Neck'
    if z>.71 and x>(.149 if f else .17)+max(0,(1.26 if f else 1.35)-z)*.22:
        return ('Hand' if z<(.88 if f else .91) else 'Forearm' if z<(.99 if f else 1.07) else 'Elbow' if z<(1.054 if f else 1.125) else 'UpperArm' if z<eye-.28 else 'Shoulder')+side
    if z<.77+min(x,.15)*.65:
        return ('Foot' if z<.108 else 'Calf' if z<.42 else 'Knee' if z<.51 else 'Thigh')+side
    if z<.97: return 'Pelvis'
    if z<eye-.39: return 'Abdomen' if y<0 else 'Lumbar'
    if z>eye-.22: return 'Collar'
    return ('Chest' if y<0 else 'Scapula')+side

def sculpt(o,f):
    mesh=o.data
    for v in mesh.vertices:
        x,y,z=v.co
        if not f:
            v.co.x*=1+.035*exp(-((z-1.38)/.112)**2)
        if abs(x)<.185:
            waist=exp(-((z-(1.063 if f else 1.12))/.092)**2)
            hip=exp(-((z-.879)/.094)**2)
            v.co.x*=1-(.035 if f else .018)*waist+(.025 if f else 0)*hip
            v.co.y*=1-.032*waist
    mesh.update()
    mat=paint(o.name,mesh.materials[4].diffuse_color,f)
    mesh.materials.append(mat)
    uv=mesh.uv_layers.new(name='BodyPaint')
    sets=mesh.attributes.new('.sculpt_face_set','INT','FACE')
    ids={}
    groups={}
    for p in mesh.polygons:
        x,y,z=p.center
        label=region(x,y,z,f)
        sets.data[p.index].value=ids.setdefault(label,len(ids)+1)
        groups.setdefault(label,set()).update(p.vertices)
        if .68<z<(1.41 if f else 1.05) and abs(x)<(.147 if z>1.1 else .193):
            p.material_index=len(mesh.materials)-1
            for i in p.loop_indices:
                a,b,c=mesh.vertices[mesh.loops[i].vertex_index].co
                back=min(1,max(0,b*12))
                if f:
                    c+=back*(.032*exp(-((c-1.25)/.06)**2)-.038*exp(-((c-.855)/.065)**2))
                uv.data[i].uv=(a+.5,c-.55)
    for label,verts in groups.items():
        o.vertex_groups.new(name='Zone.'+label).add(list(verts),1,'REPLACE')
    print(o.name,len(ids),len(mesh.vertices),len(mesh.polygons))

def tail(col,offset):
    for i in range(10):
        curve=bpy.data.curves.new('High ponytail','CURVE')
        curve.dimensions='3D'
        curve.bevel_depth=.018 if i<9 else .031
        curve.bevel_resolution=3
        line=curve.splines.new('BEZIER')
        line.bezier_points.add(6)
        for j,(p,(y,z,r)) in enumerate(zip(line.bezier_points,[(.06,1.59,.65),(.11,1.61,.82),(.16,1.626,1),(.204,1.57,1.18),(.199,1.476,.95),(.211,1.39,.63),(.235,1.33,.02)])):
            phase=i*2*pi/9+j*.32
            spread=.031*min(1,j*.56) if i<9 else 0
            p.co=(.041*sin(j*1.45)*j/6+spread*cos(phase),y+spread*sin(phase),z+spread*cos(phase)*(.4 if j<5 else 1))
            p.radius=r
            p.handle_left_type=p.handle_right_type='AUTO'
        obj=bpy.data.objects.new('quer.Ponytail',curve)
        col.objects.link(obj)
        obj.location=offset
        curve.materials.append(hair)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=16)
    tie=bpy.context.object
    tie.name='quer.Ribbon'
    tie.location=(offset[0],.103,1.61+offset[2])
    tie.scale=(.048,.018,.044)
    for c in list(tie.users_collection): c.objects.unlink(tie)
    col.objects.link(tie)
    red=bpy.data.materials.new('Vermilion')
    red.diffuse_color=(.46,.023,.009,1)
    tie.data.materials.append(surface(red))

# Pixel landmarks on the 1254-square *_head_base and *_head_hair plates.
# Rows: crown, pupil line, nasal base, lip seam, chin. Hair hides the crown.
def head_fit(f):
    if f:
        front = [67, 256, 321, 344, 402]
        styled = [256, 345, 402]
        profile = [65, 234, 307, 337, 390]
        pupils = [(233, 341), (240, 347)]
        old = [97, 278, 360, 389, 451]
        eye_x, ear_y, tip, brow = 54, 315, 349, 245
        ear_bounds, profile_x = (237, 324), (743, 933, 1048)
    else:
        front = [43, 242, 322, 354, 425]
        styled = [256, 364, 431]
        profile = [41, 236, 315, 345, 417]
        pupils = [(255, 367), (268, 384)]
        old = [80, 264, 356, 387, 451]
        eye_x, ear_y, tip, brow = 49, 304, 342, 240
        ear_bounds, profile_x = (223, 330), (731, 968, 1078)

    # Remove translation and pitch discrepancies. Use the frontal eye line
    # and average the facial ratios after aligning eyes and chin separately.
    norm = lambda p: (np.array(p)-p[0])/(p[-1]-p[0])
    old = np.array(old, dtype=float)
    scale = (old[-1]-old[0])/(front[-1]-front[0])
    target = old[0]+(np.array(front)-front[0])*scale
    ratio = .6*norm(front[1:])+.4*norm(profile[1:])
    target[1:] = target[1]+ratio*(old[-1]-target[1])
    target[3] = .8*target[3]+.2*(target[1]+norm(styled)[1]*(target[-1]-target[1]))
    # Cap displacement where the drawings disagree with the original mesh.
    delta = np.clip(.74*(target-old), -18, 18)
    span = np.mean([(r-l)*(front[-1]-front[1])/(p[-1]-p[0])
                    for (l,r),p in zip(pupils,[front[1:],styled])])
    widen = np.clip(.7*(span*scale/2-eye_x), -3, 5)
    ear = np.clip((old[0]+(np.mean(ear_bounds)-front[0])*scale-ear_y)*.65,-12,12)
    nose, canal, occiput = profile_x
    ear_depth = np.clip(((canal-nose)*338/(occiput-nose)-187)*.5,-6,8)
    print('Head fit in 0.5 mm units', old, target, delta, widen, ear_depth)
    unit = 2000*(1.65/1.622 if f else 1.75/1.749)
    center = 1.52 if f else 1.61
    floor = .01777 if f else .01110

    def apply(obj):
        mesh = obj.data
        xyz = np.empty(len(mesh.vertices)*3, dtype=np.float32)
        mesh.vertices.foreach_get('co', xyz)
        xyz = xyz.reshape(-1,3)
        x = abs(xyz[:,0])*unit
        y = 300+xyz[:,1]*unit
        z = 300+center*2000-(xyz[:,2]-floor)*unit
        def bell(v, width):
            return np.exp(-(v/width)**2)
        face = np.clip((282-y)/87,0,1)
        eye = bell(x-eye_x,35)*bell(z-old[1],22)*face
        temple = bell(x-125,29)*bell(y-295,46)*bell(z-ear_y,72)
        lips = bell(z-old[3],29)*face
        dx = widen*bell(z-old[1],47)*bell(x-eye_x,48)*face
        dx += (2 if f else 4)*bell(x-90,35)*bell(z-368,62)*face
        dx *= np.minimum(x/28,1)
        dz = np.interp(z,old,delta)*face + ear*temple
        dz += (.24 if f else .45)*(z-old[1])*eye
        # Relax the inner brow, lift the commissures and soften the chin.
        dz += np.clip((x-49)*.24,-6,5)*bell(z-brow,21)*face*bell(x-50,45)
        dz -= (4 if f else 5)*lips*bell(x-34,23)
        dy = ear_depth*temple
        dy += (5 if f else 6)*bell(z-tip+19,23)*bell(x,25)*face
        dy -= 2*bell(z-tip,14)*bell(x,15)*face
        dy += 3*bell(z-437,23)*face
        # The aligned profiles show excessive projection at the nasal tip
        # and too much volume around the corners of the jaw.
        dy += 5*bell(z-tip,22)*bell(x,28)*face
        dy -= 3*bell(z-400,48)*bell(x,34)*face
        dx -= 5*bell(z-397,38)*bell(x-78,34)*face
        dx += 4*bell(z-old[1],26)*bell(x-74,21)*face
        dx -= 3*bell(z-tip,24)*bell(x-18,12)*face*np.minimum(1,x/14)
        dz += (.14 if f else .25)*(z-old[1])*eye
        dz -= 2*bell(x-79,14)*bell(z-old[1],13)*face
        dz -= 2*lips*bell(x-36,21)
        # Smoothly limit the transform to the head and upper neck.
        fade = np.clip((510-z)/55,0,1)
        dx *= fade
        dy *= fade
        dz *= fade
        xyz[:,0] += np.sign(xyz[:,0])*dx/unit
        xyz[:,1] += dy/unit
        xyz[:,2] -= dz/unit
        # Blender evaluates Basis even with all other shape weights at zero.
        # Apply the same rest-space displacement to each key, preserving deltas.
        if mesh.shape_keys:
            basis = np.empty(xyz.size, dtype=np.float32)
            mesh.vertices.foreach_get('co', basis)
            shift = xyz.ravel()-basis
            for key in mesh.shape_keys.key_blocks:
                key.data.foreach_get('co',basis)
                key.data.foreach_set('co',basis+shift)
        mesh.vertices.foreach_set('co',xyz.ravel())
        mesh.update()
    return apply


hair=bpy.data.materials.new('Ink')
hair.diffuse_color=(.026,.015,.012,1)
surface(hair)
done=set()
for actor,f in [('detective',False),('quer',True)]:
    col=bpy.data.collections.new(actor)
    scene.collection.children.link(col)
    offset=(.43 if f else -.43,0,-.01777 if f else -.01110)
    fit = head_fit(f)
    for o in dst.objects:
        if not o.name.startswith(actor+'.'): continue
        col.objects.link(o)
        o.parent=None
        o.location=offset
        o.hide_viewport=o.hide_render=False
        o.hide_set(False)
        for m in o.data.materials:
            if m not in done:
                surface(m,next((n.image for n in m.node_tree.nodes if n.type=='TEX_IMAGE'),None))
                done.add(m)
        if o.name.split('.')[1] in ('Iris','Sclera','Glint'):
            for m in o.data.materials:
                shader = next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
                shader.inputs['Emission Color'].default_value=m.diffuse_color
                shader.inputs['Emission Strength'].default_value=.48
        if o.name.split('.')[1] in ('Swept lock','Dry highlight','Whorl','Parting','Roots'):
            o.data.materials.clear()
            o.data.materials.append(hair)
        if f and o.name.split('.')[1] in ('Swept lock','Combed crown','Roots'):
            for v in o.data.vertices:
                x,y,z=v.co
                gather=min(1,max(0,(1.57-z)*9))*min(1,abs(x)*12)
                v.co.x*=1-.19*gather
                v.co.z+=.019*gather
            o.data.update()
        fit(o)
        if o.name.endswith('SOMA-X'): sculpt(o,f)
    fair_head(bpy.data.objects[actor+'.SOMA-X'],f)
    fit_contours(col,f)
    redraw(bpy.data.objects[actor+'.SOMA-X'],f,out,surface)
    fit_body(bpy.data.objects[actor+'.SOMA-X'],f,out)
    if f: tail(col,offset)
    scale=(1.65/1.622 if f else 1.75/1.749)
    for o in col.objects:
        o.scale*=scale
        o.location.z*=scale
        o.location.y*=scale
    bpy.context.view_layer.update()
    correct(col,f,out)
    bake(bpy.data.objects[actor+'.SOMA-X'],out,surface)
    bpy.ops.object.select_all(action='DESELECT')
    for o in col.objects:
        o.select_set(True)
        o.location.x=0
    bpy.context.view_layer.update()
    # Leave the original SOMA map in the editable file only.
    body=bpy.data.objects[actor+'.SOMA-X']
    source=body.data
    temp=source.copy()
    body.data=temp
    temp.uv_layers.remove(temp.uv_layers['SOMA'])
    # Compute export tangents on the same body chart even in UV0-only readers.
    temp.uv_layers.active = temp.uv_layers['Pigment']
    for poly in temp.polygons:
        if poly.material_index==3:
            for i in poly.loop_indices:
                temp.uv_layers['Pigment'].data[i].uv = temp.uv_layers['BodyPaint'].data[i].uv
    bpy.ops.export_scene.gltf(filepath=str(out/(actor+'_sculpt.glb')),export_tangents=True,use_selection=True,export_apply=True,export_extras=False)
    body.data=source
    bpy.data.meshes.remove(temp)
    for o in col.objects: o.location.x=offset[0]
bpy.ops.object.select_all(action='DESELECT')
scene.world=bpy.data.worlds.new('Studio')
scene.world.color=(.46,.49,.53)
bpy.ops.object.camera_add(location=(0,-5,.89),rotation=(pi/2,0,0))
scene.camera=bpy.context.object
scene.camera.data.type='ORTHO'
scene.camera.data.ortho_scale=1.91
bpy.ops.object.light_add(type='AREA',location=(-2,-3,3.5),rotation=(.82,0,-.52))
bpy.context.object.data.energy=340
bpy.context.object.data.shape='DISK'
bpy.context.object.data.size=3
scene.render.engine='CYCLES'
scene.cycles.samples=5
scene.cycles.use_denoising=True
scene.render.resolution_x=scene.render.resolution_y=900
scene.render.resolution_percentage=100
scene.render.filepath='//pair.png'
scene.render.film_transparent=False
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_perspective='CAMERA'
            area.spaces.active.overlay.show_overlays=False
            area.spaces.active.shading.color_type='TEXTURE'
bpy.context.preferences.filepaths.save_version=0
for obj in scene.objects: obj.select_set(False)
bpy.context.view_layer.objects.active=bpy.data.objects['quer.SOMA-X']
bpy.context.view_layer.objects.active.select_set(True)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'SculptPair.blend'),compress=True)
bpy.ops.render.render(write_still=True)

origins={o:o.location.copy() for col in scene.collection.children for o in col.objects}
for name,angle in [('back',pi),('side',-pi/2)]:
    for col in scene.collection.children:
        for o in col.objects:
            o.location=origins[o]
            o.rotation_euler.z=angle
            o.location.x=(-.43 if col.name=='detective' else .43)-sin(angle)*o.location.y
            o.location.y*=cos(angle)
    scene.render.filepath=str(out/('pair_'+name+'.png'))
    bpy.ops.render.render(write_still=True)

# A separate render of the actual sculpt face sets, with hair hidden.
from colorsys import hsv_to_rgb
for col in scene.collection.children:
    for o in col.objects:
        o.location=origins[o]
        o.rotation_euler.z=0
        if not o.name.endswith('SOMA-X'):
            o.hide_render=True
            continue
        mesh=o.data
        first=len(mesh.materials)
        labels=mesh.attributes['.sculpt_face_set']
        for i in range(max(v.value for v in labels.data)):
            m=bpy.data.materials.new('Zone')
            m.diffuse_color=(*hsv_to_rgb((i*.618)%1,.32,.57),1)
            mesh.materials.append(surface(m))
        for p in mesh.polygons:
            p.material_index=first+labels.data[p.index].value-1
scene.render.filepath=str(out/'pair_zones.png')
bpy.ops.render.render(write_still=True)


# Render the exported geometry, independently of Blender shape key evaluation.
from mathutils import Matrix, Vector
import bmesh
for col in scene.collection.children:
    col.hide_render=True
scene.camera.location=(0,-5,0)
scene.camera.data.ortho_scale=1.62
scene.render.resolution_x=1920
scene.render.resolution_y=1080
scene.world.color=(.68,.70,.73)
scene.cycles.samples=6
styles=[]
for actor,f in [('detective',False),('quer',True)]:
    bpy.ops.import_scene.gltf(filepath=str(out/(actor+'_sculpt.glb')))
    objects=list(bpy.context.selected_objects)
    pivot=1.52 if f else 1.61
    for i,angle in enumerate((0,-pi/2,pi,-pi/4)):
        rot=Matrix.Rotation(angle,4,'Z')
        if i==3:
            rot=Matrix.Rotation(pi/6,4,'X')@rot
        transform=(Matrix.Translation(([-.60,-.262,.214,.552][i],0,(-.20 if f else .21)))@
                   rot@Matrix.Translation((0,0,-pivot)))
        for obj in objects:
            instance=obj.copy()
            scene.collection.objects.link(instance)
            instance.matrix_world=transform@obj.matrix_world
            # Clip the shoulders of each bust below the neck in world space.
            if 'SOMA-X' in obj.name:
                instance.data=obj.data.copy()
                bm=bmesh.new()
                bm.from_mesh(instance.data)
                cut=instance.matrix_world.inverted()@Vector((0,0,-.35 if f else .065))
                bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
                                       plane_co=cut,plane_no=instance.matrix_world.to_3x3().transposed()@Vector((0,0,1)),clear_inner=True)
                bm.to_mesh(instance.data)
                bm.free()
            elif obj.name.split('.')[1] not in ('Iris','Pupil','Limbus','Glint','Sclera','Lower eyelid','Upper eyelid'):
                styles.append(instance)
    for obj in objects:
        obj.hide_render=True
for bare in [False,True]:
    for obj in styles:
        obj.hide_render=bare
    scene.render.filepath=str(out/('heads_base.png' if bare else 'heads_hair.png'))
    bpy.ops.render.render(write_still=True)

