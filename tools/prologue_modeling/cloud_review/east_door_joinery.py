"""East central bay joinery, raised RedBrickTealArcade local space.
Graham #26A–C (HK AAB N40) supplies narrow frontage and timber/brick context;
Historic AMO Central Magistracy supplies dressed granite recess analogy, not a storefront.
All dimensions are fitted to the fiction's existing arch, not archival measurements.
Blender X negative faces lane, Z up. Godot GLB Y up, Z reverses Blender Y.
"""
import bpy,math
from mathutils import Vector
from pathlib import Path
P=Path('/tmp/east-door-minireview')
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n,c,r=.75):
 m=bpy.data.materials.new(n);m.diffuse_color=(*c,1.);m.use_nodes=True
 bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*c,1.);bs.inputs['Roughness'].default_value=r
 return m
mats={'Granite':mat('Rough dressed blue grey granite',(.24,.27,.269)),
      'GraniteEdge':mat('Closed fine dressing',(.33,.35,.337)),
      'Bed':mat('Shadowed fine stone joint',(.145,.147,.133)),
      'Timber':mat('Deep oiled timber',(.123,.073,.046)),
      'TimberBead':mat('Timber stop bevel',(.201,.122,.070)),
      'Dark':mat('Reveal crease',(.066,.041,.032)),
      'Iron':mat('Dark fitting',(.104,.105,.09))}
pieces={}
def append(key,verts,polys):
 va,fa=pieces.setdefault(key,([],[]));i=len(va);va.extend(verts);fa.extend(tuple(i+j for j in f) for f in polys)
Q=((0,3,2,1),(4,5,6,7),(0,1,5,4),(2,3,7,6),(0,4,7,3),(1,2,6,5))
def box(k,x0,x1,y0,y1,z0,z1):
 append(k,[(x0,y0,z0),(x1,y0,z0),(x1,y1,z0),(x0,y1,z0),(x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1)],Q)
def curve(k,x0,x1,sp,inner,outer,a,b):
 def v(x,r,t):return (x,r*math.cos(t),sp+r*math.sin(t))
 append(k,[v(x,r,t) for x,r,t in [(x0,inner,a),(x0,outer,a),(x0,outer,b),(x0,inner,b),(x1,inner,a),(x1,outer,a),(x1,outer,b),(x1,inner,b)]],Q)
# Stone reveals are on the inner faces of existing masonry jambs, not replacement piers.
# Retain 2.11m between the inner faces (historical visual proportional treatment only).
for s in (-1,1):
 def side(a,b):return tuple(sorted((s*a,s*b)))
 a,b=side(1.056,1.139)
 for row in range(5):
  z0=(.928,1.445,1.964,2.483,3.002)[row]
  z1=(1.437,1.956,2.475,2.994,3.516)[row]
  box('Granite',-1.94,-1.69,a,b,z0,z1)
  box('GraniteEdge',-1.956,-1.934,*side(1.062,1.132),z0+.021,z1-.02)
 box('Bed',-1.904,-1.89,*side(1.058,1.138),.928,3.517)
 box('Timber',-1.394,-1.309,*side(1.020,1.097),.921,3.52)
 box('TimberBead',-1.415,-1.385,*side(1.015,1.035),.925,3.52)
 box('Dark',-1.341,-1.333,*side(1.004,1.015),.93,3.518)
 for z in (1.16,3.10):
  box('Iron',-1.425,-1.409,*side(1.013,1.044),z,z+.054)
for i in range(13):
 a=i*math.pi/13+.004;b=(i+1)*math.pi/13-.004
 curve('Granite',-1.948,-1.714,3.52,1.064,1.131,a,b)
 curve('GraniteEdge',-1.958,-1.942,3.52,1.078,1.131,a,b)
 curve('Timber',-1.398,-1.321,3.52,1.018,1.071,a,b)
 curve('TimberBead',-1.413,-1.391,3.52,1.013,1.03,a,b)
# Dress the already existing raised plinth top as a threshold; stays above
# existing .92m top by 0.021m, separate from street/steps and does not assign collision.
box('Granite',-1.995,-1.370,-1.054,1.054,.915,.939)
box('GraniteEdge',-2.010,-1.995,-1.035,1.035,.921,.938)
for name,(verts,polys) in pieces.items():
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],polys);mesh.update()
 uv=mesh.uv_layers.new(name='UVMap')
 for face in mesh.polygons:
  n=[abs(i) for i in face.normal]; axis=n.index(max(n));a,b=[i for i in range(3) if i!=axis]
  for li in face.loop_indices:
   v=mesh.vertices[mesh.loops[li].vertex_index].co;uv.data[li].uv=(v[a]*.5,v[b]*.5)
 assert all(f.area>1e-7 for f in mesh.polygons)
 obj=bpy.data.objects.new('EastDoorDetail_'+name,mesh);bpy.context.collection.objects.link(obj);mesh.materials.append(mats[name])
 print(name,len(mesh.vertices),len(mesh.polygons))
assert min(v[0] for vs,fs in pieces.values() for v in vs)>-2.08
print("Clear jambs 2.112m; original radius 1.14m; reveal x[-1.958,-1.69] inside x=-2.08 face; timber deeper than bay front.")
bpy.ops.wm.save_as_mainfile(filepath=str(P/'EastDoorJoineryNoMicroGroove.blend'))
bpy.ops.export_scene.gltf(filepath=str(P/'EastDoorJoineryNoMicroGroove.glb'),export_format='GLB',export_yup=True)
