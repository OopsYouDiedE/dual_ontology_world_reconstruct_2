from pathlib import Path
import bpy,math
p=Path(__file__).parent
bpy.ops.wm.read_factory_settings(use_empty=True)
# Heights are the independent LEVEL footing caps from the moderated kit.
rows=[('WestLower',-1,6.15,17.85,-3.99,1.37),('WestUpper',-1,22.15,33.85,-3.99,3.77),
      ('EastLower',1,8.15,19.85,5.31,2.0),('EastUpper',1,24.15,35.85,5.31,4.4)]
L=[(0,0),(6,0),(16,2.4),(24,2.4),(36,5.4),(42.2,5.4)]
def shift(s):
 if s<16:return 2.05*s/16
 if s<=24:return 2.05
 return 2.05*(42.2-s)/18.2
def edge(s):return 1.9+(3.55-1.9)*s/6 if s<6 else 3.55 if s<=36 else 3.55-(3.55-2)*(s-36)/6.2
def top(s):
 for i,((a,x),(b,y)) in enumerate(zip(L,L[1:])):
  if a<=s<b:
   n={1:15,3:18}.get(i,1)
   t=math.floor((s-a)/(b-a)*n+1e-7)+1
   return x+(y-x)*min(n,t)/n
 return L[-1][1]
def m(n,col):
 a=bpy.data.materials.new(n);a.use_nodes=True;a.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(*col,1);return a
stone=m('Grey warm retained foundation',(.155,.146,.135))
lean=m('Lower stone backfill',(.128,.120,.110))
def shape(key,a,b,x0,x1,z0,z1):
 points=[(x0(a),a,z0),(x1(a),a,z0),(x1(b),b,z0),(x0(b),b,z0),(x0(a),a,z1),(x1(a),a,z1),(x1(b),b,z1),(x0(b),b,z1)]
 me=bpy.data.meshes.new(key);me.from_pydata(points,[],[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]);me.update()
 o=bpy.data.objects.new(key,me);bpy.context.scene.collection.objects.link(o);o.data.materials.append(stone)
 return o
sections=0
for key,k,A,B,plot,cap in rows:
 objects=[]
 # Every terrace actually touches the public stair outer top, remaining x beyond its edge.
 # Under a nearer plot that already fits, skip the backfill; do not add clipping volumes.
 cuts={A,B}
 for i,((a,x),(b,y)) in enumerate(zip(L,L[1:])):
  n={1:15,3:18}.get(i,1)
  cuts|={a+(b-a)*j/n for j in range(n+1) if A<a+(b-a)*j/n<B}
 cf=sorted(cuts)
 for a,b in zip(cf,cf[1:]):
  def boundary(s):return shift(s)+k*edge(s)
  if min(k*(plot-boundary(a)), k*(plot-boundary(b)))<=.005:continue
  T=top((a+b)/2)
  # Foundation face extends to same horizon across the parcel; where public stairs
  # have risen above cap, close the side by supported flush infill, never a fence.
  def l(s):return min(plot+k*.09,boundary(s)-k*.02)
  def r(s):return max(plot+k*.09,boundary(s)-k*.02)
  o=shape(key+'StoneWeb',a,b,l,r,T-.7,max(T-.002,cap));objects.append(o);sections+=1
 if objects:
  bpy.ops.object.select_all(action='DESELECT')
  for o in objects:o.select_set(True)
  bpy.context.view_layer.objects.active=objects[0]
  bpy.ops.object.join()
  bpy.context.object.name='DirectFooting'+key
print('Abutting sections',sections)
bpy.ops.wm.save_as_mainfile(filepath=str(p/'BaileyAbuttingFootings.blend'))
bpy.ops.export_scene.gltf(filepath=str(p/'BaileyAbuttingFootings.glb'),export_format='GLB',export_yup=True,export_apply=True)
