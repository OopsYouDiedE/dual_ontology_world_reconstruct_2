"""Blender -b --factory-startup -P tools/character_fit/detective_locks.py [-- --quer]

The annotated rails are the source of every hair strip. The only additional
geometry is the scalp and Que'er's bow. Units here are pixels and millimetres.
"""
import sys
import math
import json
from pathlib import Path
import bpy
from mathutils import Vector
from mathutils.geometry import interpolate_bezier

sys.path.insert(0, str(Path(__file__).parent))
sys.dont_write_bytecode = True
from lock_paint import paint, atlas_uv, scalp_uv

OUT = Path.cwd() / "docs/design/character_fit/models"
quer = "--quer" in sys.argv
actor = "quer" if quer else "detective"
pivot = 1524 if quer else 1625
sin, cos, pi = math.sin, math.cos, math.pi
STEPS = 14
flow, weights, proxies, cutouts = [], [], [], []
verts, faces, uv, strokes, cards, groups = [], [], [], [], [], {}
bpy.ops.wm.read_factory_settings(use_empty=True)


def read_cards():
    data = (OUT/"hair_edges.js").read_text(encoding="utf8").split(chr(96))[1]
    section = ""
    for line in data.strip().splitlines():
        if line.startswith("#"):
            section = line[2:]
        elif section == actor:
            key, label, cover, *knots = line.split()
            rows, flags = [], []
            for knot in knots:
                flag = knot[0] if knot[0] in "ab*" else ""
                flags.append(flag)
                row = tuple(map(float, knot[len(flag):].split(",")))
                assert len(row) == 5
                rows.append(row)
            assert any(flags) == (cover != "-"), key
            yield key, label, cover, rows, flags


def sample(rows, tension):
    for i, (a,b) in enumerate(zip(rows,rows[1:])):
        prev,after = rows[max(0,i-1)],rows[min(len(rows)-1,i+2)]
        for j in range(STEPS):
            t = j/STEPS
            yield tuple(x+(y-x)*t*t*(3-2*t)+tension*t*(1-t)*((y-r)*(1-t)-(s-x)*t)
                        for r,x,y,s in zip(prev,a,b,after))
    yield rows[-1]


def smooth(rows,key):
    # Dampen the handles around tight return curls until both triangles
    # of every projected quad keep their orientation, including the tip.
    for tension in (.5,.42,.32,.2,.1,.04,0):
        path = list(sample(rows,tension))
        signs = set()
        for (a,b,A,B,_),(x,y,X,Y,_) in zip(path,path[1:]):
            for cross in ((A-a)*(Y-B)-(B-b)*(X-A),(X-x)*(y-b)-(Y-y)*(x-a)):
                signs.add(1 if cross>0 else -1 if cross<0 else 0)
        if len(signs)==1 and 0 not in signs:
            return path, tension, signs.pop()
    raise ValueError("Crossed boundaries: "+key)


def project(view,a,b,depth):
    if view in "STLU":
        origin,eye,scale = (913,235,.549) if quer else (936,227,.524)
        return Vector((depth,(a-origin)*scale,(eye-b)*scale))
    if view in "RV":
        origin,eye,scale = (325,873,.549) if quer else (332,854,.508)
        return Vector(((origin-a)*scale,depth,(eye-b)*scale))
    if depth < -70 and view!="W":
        depth+=min(7,(-depth-70)*.3)
    if quer:
        x,z=(a-292.5)*.549,(254-b)*.549
        return Vector((x+.0396*z-3.2,depth,z-.0396*x))
    x,z=(a-324.5)*.491,(254.5-b)*.491
    return Vector((.997*x+.0794*z-2.56,depth,.997*z-.0794*x))


def proxy(v, tail):
    # Gradient of a smooth ellipsoid in head-local mm. The ponytail has its
    # own curved axis from the bow to the lower curl, independent of the head.
    x,y,z = v
    if tail:
        t = max(0, min(1, (116-z)/250))
        dx = x-(39+65*t+12*sin(pi*t))
        dy = y-(84+35*t+12*sin(2*pi*t))
        return Vector((dx/46,dy/48,(z+8)/380+.24*dx/46+.14*dy/48)).normalized()
    return Vector((x/81, (y-2)/104, (z-16)/125)).normalized()


def layer_for(key):
    if key[0] in "WTVNU":
        return "silk"
    outer = ("F03 F04 F05 F09 F10 F12 F13 F14 F15 F16 S03 S09 P05 P06 P07 P09 L03 L05 R12"
             if quer else
             "F03 F04 F05 F08 F09 F10 F11 F12 F13 F14 F15 F16 F17 F18 S03 S05 S07 S10 S13 S17 S18 S23 F22 F23 F24 F25 F26 R06 R07 R15 R16 R17 R18 R19 R20 R21 R22 R23")
    return "veil" if key in outer.split() else "core"


def add_card(key,label,cover,rows,flags,mirror=False):
    view=key[0]
    kind=layer_for(key)
    fine=kind=="silk"
    seed=int(key[1:])*1.63+ord(view)*.67
    tail=view in "PNLU"
    width_steps=2 if fine else 8
    path,tension,sign=smooth(rows,key)
    ident=("M"+key) if mirror else key
    assert ident not in groups
    start=len(verts)
    edges=[[],[]]
    normal=Vector((1,0,0) if view in "STLU" else (0,1,0) if view in "RV" else (0,-1,0))
    for j,(a,b,c,d,r) in enumerate(path):
        p,q=project(view,a,b,r),project(view,c,d,r)
        center=(p+q)*.5
        width=(p-q).length
        for k in range(width_steps+1):
            u=k/width_steps
            v=p.lerp(q,u)
            rise=v.z-center.z
            if view in "FR":
                tilt=-.45*rise-.30*(abs(v.x)-abs(center.x))
            elif view=="S":
                tilt=-.42*rise-.26*(abs(v.y)-abs(center.y))
            elif view in "PL":
                tilt=(u-.5)*width*(.44*sin(6*j/len(path)+int(key[1:]))+.32)
            else:
                tilt=0
            v+=normal*(tilt+width*(.04 if fine else .22)*4*u*(1-u))
            if view in "FRWV" and not (quer and key=="W04"):
                # Pull the crown and free nape tips around the head in depth.
                top=max(0,(v.z-54)/56)
                limit=max(6,106-80*top*top-.0044*v.x*v.x)
                if v.z<0 and view in "RV":
                    limit=min(limit,106+.64*v.z)
                if fine:
                    limit+=4
                v.y=math.copysign(min(abs(v.y),limit+max(0,abs(v.y)-limit)*.09),v.y)
            if view in "ST":
                limit=max(21,94-.0042*v.y*v.y-.0049*(v.z-15)**2)
                v.x=min(v.x,limit+max(0,v.x-limit)*.28)
            if view=="S" and flags[0]=="*" and j<STEPS:
                v.x-=min(16,v.x*.46)*(1-j/STEPS)**2
            # Recess the side and rear mass in depth, without moving the
            # measured silhouette in its authored view. Leave flyaways free.
            if not fine and view=="S":
                v.x*=1-(.12 if not quer else .065)*min(1,max(0,(v.x-40)/38))
            if not fine and view=="R":
                v.y*=.94
            if view in "ST" and v.z>5:
                # Restore a small clearance above the scalp near the crown.
                shell=(1-(v.y/90)**2-((v.z-16)/99)**2)
                height=(70 if quer else 73)*math.sqrt(max(0,shell))
                clearance=height+(5 if fine else 1.6)+3.4*4*u*(1-u)
                v.x+=max(0,clearance-v.x)*min(1,(v.z-5)/23)
            if view in "RV":
                shell=1-(v.x/73)**2-((v.z-16)/99)**2
                height=90*math.sqrt(max(0,shell))
                clearance=height+(5 if fine else 1.8)+3.2*4*u*(1-u)
                v.y+=max(0,clearance-v.y)*min(1,max(0,(v.z+24)/35))
            if not quer and view in "FW":
                # Keep the right temple behind the rim at 45 degrees. Change
                # depth only so the frontal rails stay exactly on the tracing.
                v.y += 19*math.exp(-((v.x-55)/26)**2-((v.z-29)/30)**2)
            if mirror:
                v.x=-v.x
                if quer:
                    # The knot sits to the right. The far side must reach it.
                    v.x+=58*max(0,min(1,(v.y-8)/41))*max(0,min(1,(v.z-45)/52))
            if k in (0,width_steps):
                edges[int(k>0)].append([round(x,3) for x in v])
            idx=len(verts)
            verts.append((v+Vector((0,0,pivot)))*.001)
            t=j/(len(path)-1)
            uv.append(atlas_uv(len(cards),u,t))
            flow.append((u,t))
            proxies.append(proxy(v,tail))
            ao=.68+.32*min(1,t*4)
            tips=min(1,.88*t**3+(.76 if fine else .14 if kind=="veil" else 0))
            weights.append((ao,tips,.5+.46*sin(seed),1))
            if j and k:
                quad=(idx-width_steps-2,idx-width_steps-1,idx,idx-1)
                if kind!="core":
                    cutouts.append(len(faces))
                faces.append(quad[::-1] if (sign>0)!=mirror else quad)
    groups[ident]=(start,len(verts))
    cards.append((path,flags,kind,seed,key))
    zone=dict(F="Fringe",W="Wisp",S="Temple",T="Wisp",R="Rear",V="Wisp",
              P="Tail",L="Tail",N="Loose",U="Loose")[view]
    if quer and key in ("S04","S05","S11"):
        zone="Crown"
    if view=="F":
        zone={"01":"Sweep","02":"Sweep","03":"Sweep","06":"Lift","07":"Lift",
              "08":"Lift","17":"Fringe" if quer else "Root","18":"Fringe" if quer else "Root",
              "19":"Fringe" if quer else "Root","20":"Root"}.get(key[1:],zone)
    strokes.append([zone,*edges,ident,tension])


def ring(coords,t,first):
    n = len(coords)
    for i,p in enumerate(coords):
        k=len(verts)
        verts.append((p+Vector((0,0,pivot)))*.001)
        uv.append(scalp_uv(p))
        flow.append((i/n,t))
        weights.append((.63,0,.5,1))
        proxies.append(proxy(p,False) if "Scalp" not in groups else None)
        if not first:
            j=k+1 if i<n-1 else k-i
            faces.append((k-n,j-n,j,k))


def cap():
    for i in range(32):
        row=[]
        for k in range(96):
            a=-2*pi*k/96
            end=1.59-.63*cos(a)+.28*max(0,-cos(a))+.068*max(0,cos(a))**6
            if quer:
                end=1.62-.60*cos(a)+.39*max(0,-cos(a))+.19*sin(2*a)**2
            b=.002+(end-.002)*i/31
            if quer:
                row.append(Vector((68*sin(a)*sin(b),-85*cos(a)*sin(b),16+95*cos(b))))
                continue
            row.append(Vector((71*sin(a)*sin(b),-89*cos(a)*sin(b),16+97*cos(b))))
        for point in row:
            point.y-=max(0,point.y)*.12*max(0,min(1,(45-point.z)/50))
        ring(row,i/31,i==0)


def add_bow(obj):
    path=[]
    points=obj.data.splines[0].bezier_points
    for a,b in zip(points,points[1:]):
        for i,p in enumerate(interpolate_bezier(a.co,a.handle_right,b.handle_left,b.co,9)[:-1]):
            path.append((p*1000,a.radius+(b.radius-a.radius)*i/8))
    path.append((points[-1].co*1000,points[-1].radius))
    first=len(verts)
    n=16
    for i,(p,r) in enumerate(path):
        tangent=(path[min(i+1,len(path)-1)][0]-path[max(i-1,0)][0]).normalized()
        side=tangent.cross(p-Vector((0,0,15))).normalized()
        if i:
            if side.dot(last)<0:
                side=-side
            side=(last-tangent*last.dot(tangent)).lerp(side,.28).normalized()
        last=side
        up=tangent.cross(side)
        ring([p+r*(side*cos(2*pi*k/n)+up*.91*sin(2*pi*k/n)) for k in range(n)],0,i==0)
    end=len(verts)-n
    for k in range(1,n-1):
        faces.append((first,first+k+1,first+k))
        faces.append((end,end+k,end+k+1))
    strokes.append(["Bow",[[round(x,2) for x in p] for p,r in path]])


cap()
groups["Scalp"]=(0,len(verts))
for spec in read_cards():
    add_card(*spec)
    if spec[0][0] in "ST":
        add_card(*spec,mirror=True)
print(actor,"cards",len(cards),"layers",{k:sum(row[2]==k for row in cards) for k in ("core","veil","silk")})
ribbon=len(faces)
if quer:
    import quer_locks
    add_bow_to=bpy.data.collections.new("Bow source")
    quer_locks.draw_bow(add_bow_to)
    for obj in list(add_bow_to.objects):
        add_bow(obj)
        bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.collections.remove(add_bow_to)
(OUT/(actor+"_guides.js")).write_text("const "+actor+"Edges="+json.dumps(strokes,separators=(",",":"))+";\n")
mesh=bpy.data.meshes.new("Locks")
mesh.from_pydata(verts,[],faces)
if mesh.validate():
    raise ValueError("Unexpected mesh repair")
mesh.update()
mesh.uv_layers.new(name="UVMap")
mesh.uv_layers.new(name="Flow")
layer,local=mesh.uv_layers
color=mesh.color_attributes.new(name="Hair",type="FLOAT_COLOR",domain="POINT")
for i,w in enumerate(weights):
    color.data[i].color=w
for poly in mesh.polygons:
    poly.use_smooth=poly.loop_total==4
    for i in poly.loop_indices:
        j=mesh.loops[i].vertex_index
        layer.data[i].uv=uv[j]
        local.data[i].uv=flow[j]
# Analytic equivalent of custom normal transfer, with 10% local relief.
normals=[]
for vert,n in zip(mesh.vertices,proxies,strict=True):
    m=vert.normal.copy()
    if n is not None:
        if m.dot(n)<0:
            m.negate()
        m=m.lerp(n,.90).normalized()
    normals.append(m)
mesh.normals_split_custom_set_from_vertices(normals)
mesh.update()
model=bpy.data.objects.new(actor.title()+" locks",mesh)
bpy.context.scene.collection.objects.link(model)
for name,(i,j) in groups.items():
    model.vertex_groups.new(name=name).add(list(range(i,j)),1,"REPLACE")
for mat in paint(OUT,actor,cards):
    mesh.materials.append(mat)
for i in cutouts:
    mesh.polygons[i].material_index=1
if quer:
    red=bpy.data.materials.new("Vermilion")
    red.diffuse_color=(.57,.053,.012,1)
    mesh.materials.append(red)
    for i in range(ribbon,len(faces)):
        mesh.polygons[i].material_index=2
model.select_set(True)
bpy.context.view_layer.objects.active=model
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/(actor.title()+"Locks.blend")),compress=True)
bpy.ops.export_scene.gltf(filepath=str(OUT/(actor+"_locks.glb")), use_selection=True, export_yup=True,export_tangents=True,
                           export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_normals=True,
                           export_draco_mesh_compression_enable=False)
