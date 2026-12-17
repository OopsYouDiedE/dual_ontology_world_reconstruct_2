"""Blender -b --factory-startup -P tools/character_fit/detective_locks.py
Append -- --quer for QuerLocks.blend or to rebuild its exported mesh.
Trace coordinates in detective_head_hair.png. Third coordinate is depth in mm.
Re-export edited guide curves with the same command on DetectiveLocks.blend.
"""
import sys
import math
import json
from pathlib import Path
import bpy
from mathutils import Vector
from mathutils.geometry import interpolate_bezier

OUT = Path.cwd() / "docs/design/character_fit/models"
quer = "--quer" in sys.argv
actor = "quer" if quer else "detective"
pivot = 1524 if quer else 1625
sin, cos, pi = math.sin, math.cos, math.pi


def trace(zone, width, *rows):
    for row in rows:
        data = bpy.data.curves.new(zone, "CURVE")
        data.dimensions = "3D"
        spline = data.splines.new("BEZIER")
        spline.bezier_points.add(len(row)//3-1)
        for i, p in enumerate(spline.bezier_points):
            a,b,d = row[3*i:3*i+3]
            if zone == "Rear":
                xyz = ((332-a)*.49,d,(854-b)*.5)
            elif zone == "Temple":
                xyz = (d,(a-936)*.51,(227-b)*.52)
            else:
                x,y = (a-324.5)*.491,(254.5-b)*.491
                xyz = (.997*x+.0794*y-2.56,d,.997*y-.0794*x)
            if zone=="Lift":
                blend=min(1,max(0,(a-401)/56))
                xyz=(xyz[0],d+blend*36+max(0,b-146)*.12,xyz[2]+blend*16+max(0,b-160)*.12)
            if zone=="Temple" and b>140 and a<990:
                xyz=(d,xyz[1]+min(1,(990-a)/90)*10,xyz[2]+min(1,(990-a)/90)*5)
            if zone=="Sweep" and a<210:
                xyz=(xyz[0],d+(210-a)*.23,xyz[2]+(210-a)*.05)
            p.co = Vector(xyz)*.001
            p.handle_left_type = p.handle_right_type = "AUTO"
            t = i/(len(spline.bezier_points)-1)
            p.radius = width*(.06 if i==0 else 1)*(.48*(1-t)**1.5+.82*sin(pi*t)**1.24+.006)
        obj = bpy.data.objects.new(zone,data)
        guides.objects.link(obj)


def draw():
    trace("Root",8,[360,158,-63,339,143,-76,316,145,-81,298,177,-85],
        [365,158,-63,388,144,-75,408,162,-73,417,196,-69])
    for i in range(6):
        trace("Root",4.8,
            [363-i*5,153-i,-65, 350-i*6,137-i*2,-79, 327-i*5,131-i*3,-84, 300-i*3,153+i*4,-91],
            [366+i*5,153+i,-65, 383+i*5,137+i,-77, 408+i*4,144+i*4,-75, 435+i*4,188+i*4,-63])
    trace("Sweep",16,
        [365,139,-73, 347,91,-86, 307,85,-94, 232,151,-85, 178,178,-67, 135,151,-48],
        [369,125,-70, 345,73,-76, 281,69,-84, 211,123,-77, 160,137,-60, 145,111,-40],
        [369,104,-63, 335,52,-65, 282,48,-70, 225,74,-62, 164,126,-37],
        [371,89,-50, 340,43,-42, 304,34,-38, 251,50,-32, 191,100,-21],
        [370,74,-32, 344,36,-12, 290,34,2, 221,72,5, 190,95,9],
        [347,131,-74, 314,114,-77, 270,150,-85, 225,214,-76, 170,215,-60, 139,197,-44],
        [303,139,-71, 277,171,-75, 250,210,-71, 212,230,-63, 176,277,-40],
        [226,134,-60, 181,162,-56, 140,207,-41, 123,232,-21, 109,201,-9],
        [229,188,-59, 184,218,-56, 156,250,-41, 164,285,-29, 180,278,-14])
    trace("Wisp",2,
        [355,97,-74,311,44,-75,235,55,-60,175,108,-51,154,135,-42,144,110,-31],
        [301,92,-90,253,151,-94,180,175,-78,122,179,-61,113,155,-46],
        [266,168,-85,212,224,-80,151,249,-60,148,277,-38,161,283,-22],
        [381,116,-69,425,95,-71,474,124,-56,514,172,-32,530,152,-21],
        [418,146,-77,451,180,-53,498,191,-18,513,162,-9],
        [368,82,-53,320,22,-45,258,24,-31,202,67,-23])
    trace("Fringe",9,
        [359,147,-72, 338,119,-88, 307,121,-97, 286,168,-104, 292,212,-104, 308,248,-100],
        [359,140,-77, 331,108,-90, 296,116,-96, 274,166,-97, 269,209,-93, 243,243,-87])
    trace("Wisp",2.5,
        [339,120,-88, 311,129,-99, 306,171,-107, 324,226,-104, 316,251,-98],
        [290,149,-99, 285,194,-106, 302,229,-109, 302,255,-105],
        [385,122,-83, 410,152,-93, 407,192,-95, 389,239,-96])
    trace("Lift",13,
        [366,144,-72, 391,121,-86, 428,144,-81, 459,183,-68, 495,189,-44, 516,166,-33],
        [366,131,-70, 401,99,-80, 439,108,-78, 480,155,-62, 509,174,-38],
        [369,112,-66, 397,74,-69, 435,83,-59, 481,114,-41, 503,144,-22],
        [372,91,-54, 391,55,-52, 417,61,-51, 428,84,-44, 469,106,-34],
        [370,74,-35, 392,52,-21, 431,63,-10, 461,105,2, 485,131,12],
        [376,143,-71, 407,150,-81, 427,194,-81, 461,225,-62, 491,220,-43],
        [403,164,-69, 418,200,-74, 442,231,-64, 478,246,-44, 488,274,-25],
        [450,157,-61, 480,183,-54, 504,217,-36, 498,242,-16, 481,246,-8])
    for s in (1,-1):
        trace("Temple",13,*[[v*s if i%3==2 else v for i,v in enumerate(row)] for row in [
            [868,75,15, 947,47,36, 1022,66,47, 1101,119,43, 1146,162,26],
            [850,96,21, 922,97,52, 986,89,66, 1055,125,69, 1101,194,53, 1142,212,31],
            [837,109,42, 885,153,68, 955,145,83, 1022,157,82, 1068,220,68, 1124,234,46],
            [844,130,44, 894,189,69, 973,177,80, 1015,200,77, 1044,255,68, 1092,285,46],
            [858,163,50, 909,208,66, 967,195,72, 1005,217,68, 1030,282,59, 1087,333,37],
            [948,70,38, 1023,76,61, 1082,123,64, 1118,194,50, 1163,223,28],
            [996,182,61, 1035,242,66, 1067,282,53, 1102,292,35, 1129,267,21],
            [994,237,55, 1008,278,56, 1004,309,49, 981,329,39],
        ]])
        trace("Temple",6,[873,170,s*53,903,209,s*60,921,243,s*63,914,286,s*60])
        trace("Temple",14,*[[v*s if i%3==2 else v for i,v in enumerate(row)] for row in [
            [849,85,22, 903,60,46, 959,72,63, 1026,108,70, 1096,147,55],
            [847,109,36, 897,89,61, 951,119,80, 1008,133,83, 1049,102,67],
            [843,136,45, 878,142,62, 928,158,79, 974,131,80],
            [930,47,6, 984,40,24, 1043,54,39, 1105,114,46],
        ]])
    trace("Rear",15,
        [341,691,63, 386,722,84, 379,779,93, 345,825,96, 365,862,95],
        [348,668,27, 406,675,50, 438,719,66, 420,779,81, 382,793,89])
    trace("Rear",17,
        [305,688,8, 327,650,29, 384,661,54, 408,703,72, 378,747,87, 350,732,96],
        [305,679,28, 341,675,64, 344,714,88, 316,774,99, 340,804,100],
        [308,683,34, 277,712,78, 282,755,94, 325,796,99],
        [303,683,19, 255,674,48, 222,732,73, 242,780,88, 289,795,97],
        [410,683,32, 448,736,61, 411,793,85, 348,837,99, 360,873,96],
        [227,711,51, 197,770,65, 231,809,82, 298,833,94, 333,865,92],
        [275,754,74, 302,810,89, 341,859,94, 324,904,82, 286,927,68])
    for s in (1,-1):
        for r in [
            [232,719,44, 182,776,51, 193,823,65, 234,849,74, 282,835,85],
            [186,784,41, 161,832,45, 182,879,54, 238,885,69, 272,873,76],
            [202,812,58, 244,849,77, 289,873,84, 316,923,72, 308,951,65],
            [179,866,41, 216,899,53, 266,919,65, 292,962,58, 284,988,49],
            [216,866,49, 223,913,49, 242,973,43, 233,997,32]]:
            trace("Rear",14,[332+s*(v-332) if i%3==0 else v for i,v in enumerate(r)])
        for i in range(5):
            a=325-17*i
            trace("Rear",8,[332+s*(v-332) if j%3==0 else v for j,v in enumerate([
                a-39,871,73-i*4, a-21,926,70-i*4, a,976,59-i*4, a+1,1005-i*4,57-i*3, a-18,1039-i*7+9*sin(i*4+s),49-i*3])])

verts,faces,uv = [],[],[]


def ring(coords,t,first):
    n = len(coords)
    for i,p in enumerate(coords):
        k=len(verts)
        verts.append((p+Vector((0,0,pivot)))*.001)
        uv.append((i/n,t))
        if not first:
            j=k+1 if i<n-1 else k-i
            faces.append((k-n,j-n,j,k))


def hair(obj,index):
    points=obj.data.splines[0].bezier_points
    path=[]
    for a,b in zip(points,points[1:]):
        for i,p in enumerate(interpolate_bezier(a.co,a.handle_right,b.handle_left,b.co,9)[:-1]):
            path.append((p*1000,a.radius+(b.radius-a.radius)*i/8))
    path.append((points[-1].co*1000,points[-1].radius))
    strokes.append([obj.name.split(".")[0],[[round(x,2) for x in pt] for pt,r in path[::2]]])
    frame=[]
    for i,(p,r) in enumerate(path):
        t=i/(len(path)-1)
        tangent=(path[min(i+1,len(path)-1)][0]-path[max(i-1,0)][0]).normalized()
        out=(p-Vector((0,0,15))).normalized()
        side=tangent.cross(out).normalized()
        if frame:
            last=frame[-1][1]
            if side.dot(last)<0:
                side=-side
            side=(last-tangent*last.dot(tangent)).lerp(side,.28).normalized()
        normal=side.cross(tangent)
        if normal.dot(out)<0:
            normal=-normal
        frame.append((p,side,normal,r,t))
    bow = obj.name.startswith("Bow")
    thin = obj.name.startswith(("Wisp","Loose")) or (not bow and max(p.radius for p in points)<3.6)
    if not thin:
        n=16 if bow else 12
        first_ring=len(verts)
        for i,(p,side,normal,r,t) in enumerate(frame):
            tangent=(path[min(i+1,len(path)-1)][0]-path[max(i-1,0)][0]).normalized()
            up=tangent.cross(side)
            ring([p+r*(side*cos(2*pi*k/n)+up*(.91 if bow else .51)*sin(2*pi*k/n)) for k in range(n)],t,i==0)
        if bow:
            # Tangent export requires quads or triangles even on the ribbon caps.
            end=len(verts)-n
            for k in range(1,n-1):
                faces.append((first_ring,first_ring+k+1,first_ring+k))
                faces.append((end,end+k,end+k+1))
            return

    # A gently arched strip carries both satellite locks and edge flyaways.
    # Each row follows the transported frame of its editable guide.
    cols=3 if thin else 7
    start=len(faces)
    for i,(p,side,normal,r,t) in enumerate(frame):
        for k in range(cols):
            u=k/(cols-1)
            x=2*u-1
            if thin:
                width=min(2.2,r*.94)
                q=p+width*(side*x+normal*.32*(1-x*x))
            else:
                width=r*1.17+sin(pi*t)*(1.2+index%4)
                q=p+side*(width*x+r*.05*sin(6*t+index))
                q+=normal*r*(.545-.32*x*x)
            j=len(verts)
            verts.append((q+Vector((0,0,pivot)))*.001)
            uv.append((u,t))
            if i and k:
                faces.append((j-cols-1,j-cols,j,j-1))
    card_faces.append((start,len(faces),2 if thin else 1))


def cap():
    for i in range(32):
        row=[]
        for k in range(96):
            a=-2*pi*k/96
            end=1.65-.72*cos(a)+.23*max(0,-cos(a))
            if quer:
                end=1.51-.56*cos(a)+.32*max(0,-cos(a))
            b=.002+(end-.002)*i/31
            if quer:
                row.append(Vector((68*sin(a)*sin(b),-83*cos(a)*sin(b),16+86*cos(b))))
                continue
            row.append(Vector((72*sin(a)*sin(b),-89*cos(a)*sin(b),16+90*cos(b))))
        ring(row,i/31,i==0)


guides=bpy.data.collections.get(actor.title()+" guides")
if guides is None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    guides=bpy.data.collections.new(actor.title()+" guides")
    bpy.context.scene.collection.children.link(guides)
    if quer:
        sys.path.insert(0,str(Path(__file__).parent))
        sys.dont_write_bytecode=True
        import quer_locks
        quer_locks.draw(guides)
    else:
        draw()
    for obj in guides.objects:
        obj.location.z=pivot*.001
        obj.data.bevel_depth=.00018
        obj.data.bevel_resolution=2
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT/(actor.title()+"Locks.blend")),compress=True)
card_faces=[]
strokes=[]
cap()
ribbon_faces=set()
for index,obj in enumerate(guides.objects):
    start=len(faces)
    hair(obj,index)
    if obj.name.startswith("Bow"):
        ribbon_faces.update(range(start,len(faces)))
(OUT/(actor+"_guides.js")).write_text("const strokes="+json.dumps(strokes,separators=(",",":"))+";\n")
mesh=bpy.data.meshes.new("Locks")
mesh.from_pydata(verts,[],faces)
mesh.update()
layer=mesh.uv_layers.new()
for poly in mesh.polygons:
    poly.use_smooth=poly.loop_total==4
    for i in poly.loop_indices:
        layer.data[i].uv=uv[mesh.loops[i].vertex_index]
model=bpy.data.objects.new(actor.title()+" locks",mesh)
bpy.context.scene.collection.objects.link(model)
sys.path.insert(0,str(Path(__file__).parent))
sys.dont_write_bytecode=True
from lock_paint import paint
for material in paint(OUT,actor):
    mesh.materials.append(material)
for start,end,slot in card_faces:
    for i in range(start,end):
        mesh.polygons[i].material_index=slot
print("cards",len(card_faces),"fine",sum(slot==2 for _,_,slot in card_faces))
if ribbon_faces:
    red=bpy.data.materials.new("Vermilion")
    red.diffuse_color=(.57,.053,.012,1)
    mesh.materials.append(red)
    for index in ribbon_faces:
        mesh.polygons[index].material_index=3
bpy.ops.object.select_all(action="DESELECT")
model.select_set(True)
print(len(guides.objects),"guides",len(verts),"vertices")
bpy.ops.export_scene.gltf(filepath=str(OUT/(actor+"_locks.glb")),use_selection=True,export_yup=True,export_tangents=True)
