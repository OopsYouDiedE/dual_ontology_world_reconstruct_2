"""Dusk river district. Coordinates in metres, looking north along the channel."""
from math import sin, cos, pi, exp
from random import Random

import bpy
from mathutils import Vector, noise


def build(scene, camera, sun):
    rng = Random(1912)
    camera.data.type = 'PERSP'
    camera.data.lens = 30
    camera.data.sensor_width = 36
    camera.data.clip_end = 1800
    camera.location = (0, 0, 23)
    camera.rotation_euler = Vector((0, 1, .05)).to_track_quat('-Z', 'Y').to_euler()
    sun.rotation_euler = Vector((.8, .42, .23)).to_track_quat('Z', 'Y').to_euler()
    sun.data.energy = 4.2
    sun.data.color = (1, .52, .21)

    materials = []
    def paint(name, rgb, glow=0):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bs = m.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value = (*rgb, 1)
        if glow:
            bs.inputs['Emission Color'].default_value = (*rgb, 1)
            bs.inputs['Emission Strength'].default_value = glow
        materials.append(m)
        return len(materials)-1

    ink = paint('Cast iron', (.013,.022,.036))
    rim = paint('Brass trim', (.49,.24,.062))
    stone = paint('Limestone', (.41,.32,.23))
    wood = paint('Cedar', (.105,.045,.025))
    copper = paint('Oxidised copper', (.035,.16,.16))
    walls = [paint('Masonry', c) for c in [(.55,.38,.23),(.28,.092,.045),
             (.16,.13,.105),(.35,.31,.27),(.21,.12,.075)]]
    roofs = [paint('Tiles', c) for c in [(.035,.046,.07),(.065,.085,.1),
             (.092,.042,.033),(.024,.055,.06)]]
    glass = paint('Unlit glass', (.025,.046,.064))
    lamps = [paint('Window', (1,.35,.065), k) for k in (.27,1.18,3.2)]
    dial = paint('Clock opal', (1,.59,.21), 3.5)
    verts, faces, colors = [], [], []

    def face(points, color):
        start = len(verts)
        verts.extend(points)
        faces.append(tuple(range(start,len(verts))))
        colors.append(color)

    def flush(name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(verts, [], faces)
        for m in materials:
            mesh.materials.append(m)
        mesh.polygons.foreach_set('material_index', colors)
        scene.collection.objects.link(bpy.data.objects.new(name, mesh))
        verts.clear()
        faces.clear()
        colors.clear()

    def join(a,b,color):
        for i in range(len(a)):
            face([a[i-1],a[i],b[i],b[i-1]],color)

    def rect(x,y,z,w,d):
        return [(x+i*w/2,y+j*d/2,z) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]

    def box(x,y,z,w,d,h,color):
        base = rect(x,y,z,w,d)
        top = rect(x,y,z+h,w,d)
        join(base,top,color)
        face(top,color)
        face(base[::-1],color)

    def beam(a,b,r,color):
        v = Vector(b)-Vector(a)
        q = v.to_track_quat('Z','Y')
        ring = [Vector(a)+q@Vector(p) for p in rect(0,0,0,r,r)]
        join(ring,[p+v for p in ring],color)

    def lathe(x,y,z,profile,color,n=16):
        for dz,r in profile:
            ring = [(x+r*cos(i*2*pi/n), y+r*sin(i*2*pi/n), z+dz) for i in range(n)]
            if dz != profile[0][0]:
                join(prev,ring,color)
            prev = ring
        face(ring,color)

    def eaves(x,y,z,w,d,h,tile,flare):
        # Pitched tile courses rise at all four corners.
        half_ridge = max(.06,(w-d)*.44)
        fronts = []
        for side in (-1,1):
            last = None
            for j in range(7):
                v = j/6
                row = []
                for i in range(17):
                    u = (i-8)/8
                    row.append((x+u*(half_ridge*(1-v)+w*v/2), y+side*v*d/2,
                                z+h*((1-v)**1.55+flare*v*v*u**6)))
                if last:
                    for k in range(16):
                        face([last[k],last[k+1],row[k+1],row[k]],tile)
                    for k in (0,16):
                        beam(last[k],row[k],.14,ink)
                last = row
                if j==0:
                    beam(row[0],row[-1],.24,ink)
                if side == -1:
                    fronts.append(row)
                else:
                    front = fronts[j]
                    for k in (0,16):
                        if j:
                            face([prev_front[k],front[k],row[k],prev_back[k]],tile)
                    prev_front,prev_back = front,row
            for a,b in zip(row,row[1:]):
                beam(a,b,.16,ink)

    def lit(chance):
        return rng.choice(lamps) if rng.random()<chance else glass

    def house(x,y,w,d,floors,style,base=1):
        h = rng.uniform(2.8,3.6)
        z = base+floors*h
        wall = rng.choice(walls)
        tile = rng.choice(roofs)
        box(x,y,base,w,d,z-base,wall)
        pitch = rng.uniform(1.6,2.7)
        chance = rng.uniform(.11,.63)
        for level in range(floors):
            sill = base+level*h+.8
            if style in (0,2):
                box(x,y,sill-.86,w+.45,d+.45,.23,wood if style==0 else stone)
            for axis,length in enumerate((w,d)):
                n = max(2,int(length/pitch))
                for k in range(n):
                    t = length*((k+.5)/n-.5)
                    width = length/n*(.68 if style==0 else .44)
                    a = x+t if not axis else x+(-1 if x>0 else 1)*w/2
                    b = y+t if axis else y-d/2
                    c = lit(chance)
                    box(a,b,sill,.09 if axis else width,width if axis else .09,h*.50,c)
                    if y<155:
                        box(a,b,sill,.14 if axis else .066,.066 if axis else .14,h*.53,wood)
                        box(a,b,sill+h*.34,.14 if axis else width,width if axis else .14,.07,wood)
            if style==0 and y<175:
                for k in range(int(w/2)+1):
                    box(x-w/2+w*k/int(w/2),y-d/2-.12,sill-.8,.16,.2,h,wood)
        if style in (0,1):
            eaves(x,y,z,w+1.8,d+1.8,rng.uniform(1.8,3.4),tile,.36 if style==0 else .06)
        else:
            box(x,y,z,w+.6,d+.6,.42,stone)
            box(x+w*.21,y,z+.42,w*.36,d*.62,1.4,wall)
            if style==3:
                lathe(x-w*.25,y,z,[(0,.48),(4,.33),(4.3,.45)],wood)

    # Staggered plots follow two bends in the river. Leave an open cross street
    # at each bridge and a continuous footway between facades and quay walls.
    def center(y):
        return 8*sin((y-100)/50)+.10*(y-120)

    for side in (-1,1):
        for j in range(21):
            y = 60+j*14
            bank = center(y)+side*21
            box(bank+side*85,y,-3,170,14.02,4,roofs[1])
            box(bank,y,.94,.5,14,.47,stone)
            for delta in (-5,2):
                lathe(bank,y+delta,1,[(0,.09),(2.8,.07),(3,.25)],ink,6)
                box(bank,y+delta,4,.37,.37,.62,lamps[2])
            if j in (5,11):
                continue
            for k in range(8):
                x = bank+side*(11+15*k)
                if abs(x)>y*.64 or (y<113 and abs(x)>38):
                    continue
                if side==1 and j==4 and k==1:
                    continue
                if side==1 and j in (7,8,9) and k>1:
                    continue
                if rng.random()<.13:
                    continue
                style = rng.choice([0,0,1,2,3] if side<0 else [1,2,2,3])
                floors = rng.randint(1,3) + (k>1) + (y>200)
                house(x+rng.uniform(-.6,.6),y,rng.uniform(9,13),rng.uniform(7,11),floors,style)
        flush('West market' if side<0 else 'East wharves')

    # Arcaded stone bridge, then a narrower iron truss upstream.
    x = center(130)
    box(x,130,5.6,47,6,.62,stone)
    for offset in (-14,0,14):
        for i in range(28):
            a,b = i*pi/28,(i+1)*pi/28
            p = (x+offset+7*cos(a),127,1+4.4*sin(a))
            q = (x+offset+7*cos(b),127,1+4.4*sin(b))
            face([p,q,(q[0],127,5.6),(p[0],127,5.6)],walls[2])
            face([p,q,(q[0],133,q[2]),(p[0],133,p[2])],stone)
            beam(p,q,.36,stone)
    for offset in (-21,-7,7,21):
        box(x+offset,130,-1,1.7,7,5,stone)
    for i in range(-11,12):
        box(x+2*i,127,6.2,.16,.22,.8,ink)
        if i%3==0:
            box(x+2*i,127,7,.32,.32,.66,lamps[2])
    box(x,127,7,46,.2,.14,ink)
    x = center(214)
    box(x,214,5,48,4,.56,ink)
    for j in range(12):
        a = x-24+4*j
        beam((a,212,5.4),(a+2,212,8),.28,ink)
        beam((a+2,212,8),(a+4,212,5.4),.28,ink)
    box(x,212,8,45,.4,.3,ink)
    for x in (75,89,105):
        h = rng.uniform(19,26)
        lathe(x,173,1,[(0,1.45),(h,1),(h+.25,1.2),(h+.65,1.2)],walls[1])
        for dz in (5,9,13,17):
            lathe(x,173,dz,[(0,1.49),(.18,1.49)],ink)
    for by,height in [(130,6.2),(214,5.56)]:
        for side in (-1,1):
            for i in range(24):
                box(center(by)+side*(23+i*.7),by,1,.72,5.8,(height-1)*(1-i/24),stone)
    flush('River crossings and kilns')

    # The station clock has two visible dials with individual brass indices.
    x,y = -44,94
    house(x,y,9,9,5,2)
    box(x,y,14,8.4,8.4,11,walls[1])
    for dz in (15,16,18,24.6,25.4):
        box(x,y,dz,9.4,9.4,.29,stone)
    for i in (-4,4):
        for j in (-4,4):
            box(x+i,y+j,14,.6,.6,11,stone)
    for direction in (0,1):
        def point(a,r,depth):
            u = r*sin(a)
            v = 4.24+depth
            return (x+v,y+u,21.4+r*cos(a)) if direction else (x+u,y-v,21.4+r*cos(a))
        face([point(i*pi/32,2.45,0) for i in range(64)],dial)
        for i in range(48):
            beam(point(i*pi/24,2.49,.08),point((i+1)*pi/24,2.49,.08),.22,ink)
        for i in range(12):
            beam(point(i*pi/6,1.91,.12),point(i*pi/6,2.25,.12),.12,wood)
        for a,r in [(-1.06,1.34),(1.05,1.86)]:
            beam(point(a,-.34,.17),point(a,r,.17),.17,ink)
    crown = [(0,5),(.4,5),(1,4.25),(2.6,3.94),(4,3.2),(5,2.1),(5.8,.6)]
    lathe(x,y,25.7,crown,copper,24)
    for i in range(12):
        a = i*pi/6
        path = [(x+r*sin(a),y+r*cos(a),25.7+z) for z,r in crown]
        for p,q in zip(path,path[1:]):
            beam(p,q,.14,rim)
    lathe(x,y,31.5,[(0,.65),(.4,.3),(1,.52),(1.4,.18),(4,.03)],rim)
    flush('Station clock')

    # Five diminishing roof levels over the east gate.
    x,y = 55,119
    box(x,y,0,13,13,8,stone)
    for i in range(5):
        z = 8+i*4.1
        w = 11-i*1.18
        box(x,y,z,w,w,3.5,wood)
        for j in range(-2,3):
            box(x+j*w*.18,y-w/2,z+.65,w*.12,.12,1.55,lit(.65))
        box(x,y,z+.2,w+1,w+1,.32,walls[1])
        eaves(x,y,z+2.8,w+4,w+4,3.3,roofs[0],.46)
        # Gallery rails and corner posts under the swept roofs.
        box(x,y,z+1,w+.8,w+.8,.12,rim)
        for sign in (-1,1):
            box(x+sign*w*.5,y-w*.5,z,.36,.36,3.4,walls[1])
            box(x-w*.51,y+sign*w*.5,z,.36,.36,3.4,walls[1])
        for j in (-1,0,1):
            box(x-w*.5,y+w*.23*j,z+.8,.12,w*.15,1.35,lit(.75))
    lathe(x,y,30,[(0,.58),(.6,.35),(1,.54),(1.3,.19),(4,.025)],rim)
    house(43,86,15,10,4,0)
    house(-35,73,17,11,3,1)
    flush('East gate')

    # A pair of passenger launches, with shaded wheelhouses and navigation lights.
    for x,y,length in [(-6,101,10),(10,158,8)]:
        def hull(z,r):
            return [(x+r*a,y+b*length,z) for a,b in
                    [(0,-.55),(1,-.27),(1,.38),(.72,.5),(-.72,.5),(-1,.38),(-1,-.27)]]
        join(hull(-.28,1),hull(.82,1.6),wood)
        face(hull(.82,1.6),ink)
        join(hull(.80,1.6),hull(.98,1.6),rim)
        box(x,y,.82,2.4,5.4,1.65,wood)
        for dx in (-.72,0,.72):
            box(x+dx,y-2.72,1.35,.56,.06,.78,lamps[1])
        box(x,y,2.47,2.96,6,.24,ink)
        lathe(x,y+1,2.7,[(0,.3),(1.6,.27),(1.85,.37)],ink)
        box(x,y-3.6,1,.13,.13,1.7,wood)
        box(x,y-3.6,2.7,.28,.28,.36,dial)
    flush('Passenger launches')

    # Water ripples, with a warm horizon reflected in the channel.
    water = paint('River',(.06,.115,.15))
    bs = materials[water].node_tree.nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value = .23
    bs.inputs['Metallic'].default_value = .48
    for i in range(610):
        y = 41+i*.66
        row = [(x,y,.072*sin(.57*x+y*2.7)+rng.uniform(-.065,.065)) for x in range(-46,81)]
        if i:
            for j in range(len(row)-1):
                face([prev[j],prev[j+1],row[j+1],row[j]],water)
        prev = row
    flush('River')
    for j in range(4):
        for i in range(18):
            y = 385+j*142+i*7
            row = []
            for x in range(-650,651,4):
                p = Vector((x/83,y/101,j*3.2))
                dz = noise.fractal(p,1.0,2.1,5)
                h = 9+j*3 + 21*dz + 15*sin(x/100+j*4) + 7*cos(x/47)
                row.append((x,y,h-38*((i-9)/9)**2))
            if i:
                for k in range(len(row)-1):
                    face([prev[k],prev[k+1],row[k+1],row[k]],roofs[3])
            prev = row
        flush('Foothills')

    scene.render.use_compositing = True
    tree = scene.compositing_node_group
    scene.view_layers[0].use_pass_z = True
    render = next(n for n in tree.nodes if n.type=='R_LAYERS')
    output = next(n for n in tree.nodes if n.type=='GROUP_OUTPUT')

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
    factor = math_node('MAXIMUM', math_node('SUBTRACT',z,73.),0.)
    factor = math_node('MULTIPLY',math_node('POWER',factor,.7),.0088)
    factor = math_node('MULTIPLY',factor,math_node('LESS_THAN',z,1600.))
    fog = tree.nodes.new('ShaderNodeMix')
    fog.data_type = 'RGBA'
    fog.inputs[7].default_value = (.63,.46,.43,1)
    tree.links.new(factor,fog.inputs[0])
    tree.links.new(render.outputs['Image'],fog.inputs[6])
    tree.links.new(fog.outputs[2],output.inputs[0])
