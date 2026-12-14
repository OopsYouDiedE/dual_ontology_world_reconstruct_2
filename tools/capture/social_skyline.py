"""Build an original skyline from the alley modules in Overhead.blend."""
from math import radians, sin
from random import Random
from pathlib import Path
import bpy
from mathutils import Vector


def build(scene, camera, sun):
    source = Path('.runtime/pv2257/open_sky/Overhead.blend').resolve()
    with bpy.data.libraries.load(str(source)) as (src, dst):
        dst.collections = [n for n in src.collections if n.startswith(('MOD_', '02_Chongqing'))]
    modules = {c.name[:6]: c for c in dst.collections}
    rng = Random(1912)

    def place(index, x, y, z, size, angle=0):
        key = f'MOD_0{index}' if index else '02_Cho'
        obj = bpy.data.objects.new(key, None)
        obj.instance_type = 'COLLECTION'
        obj.instance_collection = modules[key]
        obj.location = x,y,z
        obj.scale = (size,)*3
        obj.rotation_euler.z = radians(angle)
        scene.collection.objects.link(obj)

    def tower(x,y,top,size):
        for i in range(4):
            place(1,x,y,top-(4*i+4)*size,size)
        place(4,x-.45*size,y-.6*size,top,size)

    camera.data.type = 'ORTHO'
    camera.data.ortho_scale = 120
    camera.location = (0,-100,43)
    camera.rotation_euler = (Vector((0,0,23))-camera.location).to_track_quat('-Z','Y').to_euler()
    sun.rotation_euler = Vector((-1,-.45,.32)).to_track_quat('Z','Y').to_euler()
    sun.data.energy = 3.6
    sun.data.color = (1,.48,.19)

    for j in range(4):
        y = 8+j*18
        for i in range(-7,8):
            x = i*9 + rng.uniform(-2,2)
            z = -6-j*3.2+rng.uniform(-3,1)
            place(0,x,y,z,rng.uniform(.47,.7),rng.choice([0,90,180,270]))
            if rng.random() < .09:
                tower(x,y+5,z+10,rng.uniform(.4,.75))
    for i,x in enumerate(range(-65,68,16)):
        place(0,x,-8,rng.uniform(-11,-6),rng.uniform(.85,1.1),(-12,6,15)[i%3])
    for x in range(-60,61,15):
        place(0,x,-26,rng.uniform(-17,-12),1.1,rng.choice([-18,12,0]))
    tower(-50,-9,17,1.65)
    tower(36,7,4,.85)
    place(0,57,-20,-6,1.65,90)
    place(0,-61,-22,-6,1.45,90)
    # Distant ridgelines beyond the rooftops.
    for layer in range(3):
        mat = bpy.data.materials.new('Dusk ridge')
        mat.use_nodes = True
        nodes = mat.node_tree.nodes
        shader = nodes.new('ShaderNodeEmission')
        shader.inputs[0].default_value = [
            (.15,.19,.24,1),(.30,.30,.33,1),(.49,.39,.37,1)][layer]
        mat.node_tree.links.new(shader.outputs[0],nodes['Material Output'].inputs[0])
        verts = []
        y = 132 + layer*15
        for i in range(641):
            x = i/5-64
            z = 9 + layer*2.4 + 1.35*sin(.14*x+layer*3) + .66*sin(.44*x+layer)
            z += .24*sin(1.2*x+layer) + rng.uniform(-.15,.15) - y*.2
            verts.extend([(x,y,-70), (x,y,z)])
        mesh = bpy.data.meshes.new('Distant hills')
        mesh.from_pydata(verts,[],[(i,i+2,i+3,i+1) for i in range(0,1280,2)])
        mesh.materials.append(mat)
        scene.collection.objects.link(bpy.data.objects.new('Ridgeline',mesh))

    # Depth fog on architecture only. The sky keeps its own cloud colors.
    scene.render.use_compositing = True
    tree = scene.compositing_node_group
    scene.view_layers[0].use_pass_z = True
    render = next(n for n in tree.nodes if n.type=='R_LAYERS')
    output = next(n for n in tree.nodes if n.type=='GROUP_OUTPUT')
    original = render.outputs['Image']
    def math_node(op,a,b):
        n = tree.nodes.new('ShaderNodeMath')
        n.operation = op
        tree.links.new(a,n.inputs[0])
        if isinstance(b,float):
            n.inputs[1].default_value = b
        else:
            tree.links.new(b,n.inputs[1])
        return n.outputs[0]
    z = render.outputs['Depth']
    factor = math_node('MULTIPLY',math_node('SUBTRACT',z,76.),.010)
    factor = math_node('MAXIMUM',factor,0.)
    factor = math_node('MULTIPLY',factor,math_node('LESS_THAN',z,220.))
    fog = tree.nodes.new('ShaderNodeMix')
    fog.data_type = 'RGBA'
    fog.inputs[7].default_value = (.52,.39,.36,1)
    tree.links.new(factor,fog.inputs[0])
    tree.links.new(original,fog.inputs[6])
    tree.links.new(fog.outputs[2],output.inputs[0])
