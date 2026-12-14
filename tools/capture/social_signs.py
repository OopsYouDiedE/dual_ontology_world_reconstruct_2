"""Re-letter the original Blender plaques with intact, camera-facing font curves."""
from pathlib import Path

import bpy
from mathutils import Matrix, Vector


def paint(name, color, glow):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = (*color, 1)
    shader.inputs['Emission Color'].default_value = (*color, 1)
    shader.inputs['Emission Strength'].default_value = glow
    return mat


def replace_signs(scene, kind):
    font = bpy.data.fonts.load(str(Path('assets/typography/StreetKai.ttf').resolve()))
    ivory = paint('Warm ivory sign paint', (.94,.74,.43), .46)
    ink = paint('Sign ink', (.025,.003,.001), 0)
    lacquer = paint('Oxblood lacquer', (.095,.009,.004), 0)
    gold = paint('Backlit amber lettering', (1,.61,.19), 2.4)
    def letter(char, center, right, up, width, height, material):
        curve = bpy.data.curves.new(char, 'FONT')
        curve.font = font
        curve.body = char
        curve.resolution_u = 10
        curve.extrude = .004
        if material == gold:
            curve.bevel_depth = .0015
        curve.materials.append(material)
        obj = bpy.data.objects.new('Letter '+char,curve)
        scene.collection.objects.link(obj)
        bpy.context.view_layer.update()
        corners = [Vector(p) for p in obj.bound_box]
        offset = (corners[0]+corners[6])/2
        scale = min(width/obj.dimensions.x, height/obj.dimensions.y)
        basis = Matrix((right,up,right.cross(up).normalized())).transposed()
        obj.matrix_world = (Matrix.Translation(center) @ basis.to_4x4()
                            @ Matrix.Scale(scale,4) @ Matrix.Translation(-offset))

    if kind == 'hill':
        # The original layout uses a 43 cm pitch, even on the four-letter signs.
        groups = {}
        for obj in list(scene.objects):
            char = obj.name.split('.')[0]
            if len(char)==1 and '\u4e00' <= char <= '\u9fff' and obj.type=='MESH':
                groups.setdefault(tuple(obj.location.xy),[]).append(obj)
        for (x,y), group in groups.items():
            group.sort(key=lambda o:-o.location.z)
            step = .488 if len(group)==4 else .40
            for i,obj in enumerate(group):
                obj.hide_render = True
                pos = Vector((x,y-.007,group[0].location.z-.025-i*step))
                letter(obj.name[0],pos,Vector((1,0,0)),Vector((0,0,1)),
                       step*.91,step*.84,ivory)
        return

    # V3 stores all letters in four heavily decimated meshes. Use the intact
    # panel faces in this shot as anchors, including the back of the near sign.
    for obj in scene.objects:
        if obj.name.startswith('Text3D_Grav'):
            obj.hide_render = True
    panels = {
        'Down': {199:'茶樓'},
        'Up': {195:'雲吞麵'},
        'Left': {115:'麵廠',171:'金行',225:'涼茶舖',279:'燒臘',309:'茶居',
                 363:'洋行',471:'眼鏡行'},
    }
    for wall, signs in panels.items():
        board = scene.objects['Signboards_Grav'+wall]
        for index, text in signs.items():
            face = board.data.polygons[index]
            normal = face.normal.normalized()
            right = Vector((0,0,1)).cross(normal).normalized()
            up = normal.cross(right)
            corners = [board.data.vertices[i].co-face.center for i in face.vertices]
            w,h = [2*max(abs(p.dot(axis)) for p in corners) for axis in (right,up)]
            if min(w,h)<.55:
                raise ValueError('Unexpected sign geometry: '+text)
            horizontal = w>h
            advance = (right if horizontal else -up)
            step = (w if horizontal else h)*.8/len(text)
            size = min(step*.91,(h if horizontal else w)*.80)
            mat = board.material_slots[face.material_index].name
            pigment = ink if 'Cream' in mat else ivory
            if 'Glow' in mat or mat.startswith('Lamp'):
                pigment = gold
                board.data.materials.append(lacquer)
                face.material_index = len(board.data.materials)-1
            # Correct horizontal foreshortening on the oblique wall lightbox.
            if text == '燒臘':
                right *= 1.31
                step = w*.39
            for i,char in enumerate(text):
                pos = face.center+normal*.012+advance*((i-(len(text)-1)/2)*step)
                letter(char,pos,right,up,size,size,pigment)
