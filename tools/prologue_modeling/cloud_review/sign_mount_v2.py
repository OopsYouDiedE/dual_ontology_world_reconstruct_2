"""Avenue V3 North_Timber_02 visual-only joinery. Blender world axes X along avenue, Y into shop, Z up.
Reference: Virtual Shanghai #191: dated 1920 in catalogue, estimated 1920–1939, Nanking Road Shanghai, archive original view shows raised framed facias, plaques with vertical text at shopfront opening, and multiple hierarchy levels. Not metrological data. Lettering deliberately deferred (fictional shop names)."""
import bpy
from pathlib import Path
P=Path('/tmp/sign-audit')
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n,col):
 m=bpy.data.materials.new(n);m.use_nodes=True;m.diffuse_color=(*col,1);bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*col,1);bs.inputs['Roughness'].default_value=.76
 return m
rim=mat('Oiled bronze-dark trim',(.13,.075,.035))
plate=mat('Deep bottle lacquer',(.030,.067,.047))
fastener=mat('Dull brass visible fastener',(.24,.15,.07))
def box(n,c,s,m):
 bpy.ops.mesh.primitive_cube_add(size=1,location=c);o=bpy.context.object;o.name=n
 o.scale=s;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m)
 return o
for i,(a,b) in enumerate([(28.5,31.75),(31.75,35)]):
 x=(a+b)*.5; z=.14-.28+.6*31.75/55+3.7-.45
 # Whole assembly sits in existing deep fascia's shadow; mast max outward y=8.279.
 box(f'SignNorth02_{i}_HorizontalFrame',(x,8.353,z),(b-a-.62,.097,.243),rim)
 box(f'SignNorth02_{i}_HorizontalField',(x,8.299,z),(b-a-.73,.014,.137),plate)
 # The vertical plaques go on outer piers rather than the entrances or shop windows.
 px=a+.16 if i==0 else a
 box(f'SignNorth02_{i}_VerticalFrame',(px,8.321,z-.58),(.151,.084,.836),rim)
 box(f'SignNorth02_{i}_VerticalField',(px,8.273,z-.58),(.097,.012,.757),plate)
 for dz in (-.275,.275):
  box(f"SignNorth02_{i}_WallCleat_{dz}",(px,8.39 if i else 8.43,z-.58+dz),(.082,.080 if i else .160,.048),rim)
 for dx in (-.022,.022):
  for dz in (-.382,.382):
   box(f'SignNorth02_{i}_Nail',(px+dx,8.263,z-.58+dz),(.012,.012,.013),fastener)
bounds=[o.matrix_world @ v.co for o in bpy.context.scene.objects for v in o.data.vertices]
mn=[min(v[i] for v in bounds) for i in range(3)];mx=[max(v[i] for v in bounds) for i in range(3)]
assert mn[2]>2.45 and mn[0]>=28.5 and mx[0]<=35 and mn[1]>8.25
print('VISUAL ONLY',len(bpy.data.objects),len(bounds),mn,mx)
bpy.ops.wm.save_as_mainfile(filepath=str(P/'North02RetailSigns.blend'))
bpy.ops.export_scene.gltf(filepath=str(P/'North02RetailSigns.glb'), export_format='GLB',export_yup=True)
