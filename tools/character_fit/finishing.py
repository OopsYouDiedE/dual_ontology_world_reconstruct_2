"""Blender master with a shared, weighted SOMA mesh and view-layer coverage.

The web stream is packed before changing material nodes. Geometry modifiers
are presentation only. The source body is never deleted or remeshed.
"""
from pathlib import Path
import subprocess

import bpy
import numpy as np

from tailor import linear

HERE=Path(__file__).resolve().parent
MODELS=HERE.parents[1]/'docs/design/character_fit/models'


def bake(cast):
    keys=[m.key for m in cast if hasattr(m,'gesture')]
    if keys:
        for script in ['bake_hair.js','bake_face.js']:
            subprocess.run(['node',str(HERE/script),*keys],check=True)
    subprocess.run(['node',str(HERE/'studio_art.js')],check=True)


def weights(body):
    """Copy the 110 native deform groups without reordering faces or UV loops."""
    import bmesh
    ob=body.object
    groups=[ob.vertex_groups.new(name=n).index for n in body.bones]
    mesh=bmesh.new()
    mesh.from_mesh(ob.data)
    layer=mesh.verts.layers.deform.verify()
    for v in mesh.verts:
        row=body.weights[v.index]
        dest=v[layer]
        for i in np.flatnonzero(row):
            dest[groups[i]]=float(row[i])
    mesh.to_mesh(ob.data)
    mesh.free()
    ob.data.update()


def coverage(c,bit,flag):
    m=c.body.object
    mask=m.data.attributes.new('covered_'+flag,'BOOLEAN','FACE')
    mask.data.foreach_set('value',np.ascontiguousarray((c.body.visible&bit)==0))
    ob=m.copy()
    assert ob.data==m.data
    ob.name=c.key+' | SOMA-X '+flag
    ob['fit_states']=flag
    c.show(flag,'SOMA-X')
    c.group.objects.link(ob)
    mod=ob.modifiers.new('Clothing coverage','NODES')
    name='Coverage '+flag
    if name not in bpy.data.node_groups:
        tree=bpy.data.node_groups.new(name,'GeometryNodeTree')
        tree.interface.new_socket(name='Geometry',in_out='INPUT',socket_type='NodeSocketGeometry')
        tree.interface.new_socket(name='Geometry',in_out='OUTPUT',socket_type='NodeSocketGeometry')
        entry=tree.nodes.new('NodeGroupInput')
        exit_node=tree.nodes.new('NodeGroupOutput')
        attr=tree.nodes.new('GeometryNodeInputNamedAttribute')
        attr.data_type='BOOLEAN'
        attr.inputs['Name'].default_value=mask.name
        delete=tree.nodes.new('GeometryNodeDeleteGeometry')
        delete.domain='FACE'
        delete.mode='ALL'
        entry.location=(-410,230)
        attr.location=(-410,45)
        delete.location=(-110,185)
        exit_node.location=(120,185)
        tree.links.new(entry.outputs['Geometry'],delete.inputs['Geometry'])
        tree.links.new(attr.outputs['Attribute'],delete.inputs['Selection'])
        tree.links.new(delete.outputs['Geometry'],exit_node.inputs['Geometry'])
    mod.node_group=bpy.data.node_groups[name]


def texture(name):
    path=MODELS/(name+'.png')
    im=bpy.data.images.get(path.name)
    if im is None:
        im=bpy.data.images.load(str(path),check_existing=True)
        if name=='pigment' or name.endswith('_folds'):
            im.colorspace_settings.name='Non-Color'
        im.pack()
        im.filepath='//'+path.name
    return im


def paint(c,ink,hexcolor,dressed):
    key=c.key
    portrait=ink in ('portrait','helix','throat')
    sheet=key+'_skin' if portrait else key+'_locks' if ink=='crown' else (
        'pigment' if ink in ('cloth','leather','face','hair') else '')
    flex=ink=='cloth' and dressed and hasattr(c,'gesture')
    title=' / '.join([hexcolor,ink,sheet,key if flex else '']).rstrip(' /')
    if title in bpy.data.materials:
        return bpy.data.materials[title]
    mat=bpy.data.materials.new(title)
    base=(*linear(hexcolor),1)
    mat.diffuse_color=base
    graph=mat.node_tree
    graph.nodes.clear()
    def node(t,x,y):
        n=graph.nodes.new('ShaderNode'+t)
        n.location=(x,y)
        return n
    def set_in(n,i,v):
        if isinstance(v,bpy.types.NodeSocket):
            graph.links.new(v,n.inputs[i])
        else:
            n.inputs[i].default_value=v
    result=base
    if sheet:
        uv=node('UVMap',-1090,370)
        uv.uv_map='Pigment'
        image=node('TexImage',-890,370)
        image.image=texture(sheet)
        image.extension='EXTEND'
        set_in(image,0,uv.outputs[0])
        result=image.outputs['Color']
        if sheet=='pigment':
            if flex:
                # An action residual of 128 is neutral. The base texture
                # stays in place when the movement handle returns to zero.
                patch=node('TexImage',-895,740)
                patch.image=texture(key+'_folds')
                patch.extension='EXTEND'
                set_in(patch,0,uv.outputs[0])
                off=node('Math',-594,718)
                off.operation='SUBTRACT'
                set_in(off,0,patch.outputs['Color'])
                set_in(off,1,128/255)
                add=node('Math',-366,712)
                add.operation='MULTIPLY_ADD'
                add.label='Fold transfer'
                set_in(add,0,off.outputs[0])
                set_in(add,2,result)
                amount=add.inputs[1].driver_add('default_value').driver
                amount.type='AVERAGE'
                var=amount.variables.new()
                var.type='SINGLE_PROP'
                var.targets[0].id=c.handle
                var.targets[0].data_path='["Gesture"]'
                result=add.outputs[0]
            ramp=node('ValToRGB',-560,320)
            ramp.label='Ink, cloth, dry brush'
            set_in(ramp,0,result)
            cr=ramp.color_ramp
            cr.elements[0].color=(*linear('211b1e'),1)
            cr.elements[1].color=(*linear('fbe4b8' if ink=='leather' else 'f1c486'),1)
            cr.elements.new(128/255).color=base
            result=ramp.outputs['Color']
    clean=portrait or ink in ('line','ocular')
    if not clean:
        normal=node('NewGeometry',-810,-45)
        dot=node('VectorMath',-580,-45)
        dot.operation='DOT_PRODUCT'
        set_in(dot,0,normal.outputs['Normal'])
        set_in(dot,1,(-.45,-.615,.647))
        step=node('Math',-352,-45)
        step.operation='LESS_THAN'
        set_in(step,0,dot.outputs['Value'])
        set_in(step,1,{'skin':.08,'face':-.19,'crown':-.13}.get(ink,.22))
        tone=node('MixRGB',-114,260)
        tone.label='Hard cel shadow'
        tone.blend_type='MULTIPLY'
        set_in(tone,0,step.outputs[0])
        set_in(tone,1,result)
        set_in(tone,2,(.69,.58,.54,1) if ink in ('skin','face','crown') else (.39,.31,.38,1))
        result=tone.outputs[0]
        if ink=='leather':
            gloss=node('Math',-114,-70)
            gloss.operation='GREATER_THAN'
            set_in(gloss,0,dot.outputs['Value'])
            set_in(gloss,1,.967)
            glint=node('MixRGB',110,210)
            set_in(glint,0,gloss.outputs[0])
            set_in(glint,1,result)
            set_in(glint,2,(*linear('a48976'),1))
            result=glint.outputs[0]
    emission=node('Emission',346,245)
    set_in(emission,'Color',result)
    surface=node('OutputMaterial',562,245)
    set_in(surface,'Surface',emission.outputs[0])
    return mat


def bare_study(c):
    """Add a reversible A-pose study. All four wardrobe views share the mesh."""
    from anatomy_fit import params,apply as fit
    import json
    records=json.loads(params.read_text('utf8'))
    if c.key not in records:
        return
    body=c.body.object
    points=np.empty((len(body.data.vertices),3),dtype=np.float32)
    body.data.vertices.foreach_get('co',points.ravel())
    calibrated=fit(points,records[c.key])
    if not body.data.shape_keys:
        body.shape_key_add(name='Basis',from_mix=False)
    key=body.shape_key_add(name='Bare anatomy study',from_mix=False)
    key.data.foreach_set('co',calibrated.astype('f').ravel())
    key.value=0.0


def apply(c):
    bare_study(c)
    for ob in c.parts:
        for slot,mat in enumerate(ob.data.materials):
            if ob.get('anatomy'):
                _,color,_,ink=c.body.skin_slots[slot]
            else:
                color,ink=mat.name[:6],ob['ink']
            ob.data.materials[slot]=paint(c,ink,color,'1' in ob['fit_states'])
    for i in range(3):
        coverage(c,1<<i,str(i+1))
    if hasattr(c,'gesture'):
        for frame,value in [(1,0.),(25,1.),(49,0.)]:
            c.handle['Gesture']=value
            c.handle.keyframe_insert(data_path='["Gesture"]',frame=frame)
    scene=bpy.context.scene
    scene.frame_start=1
    scene.frame_end=49
    scene.frame_set(1)
