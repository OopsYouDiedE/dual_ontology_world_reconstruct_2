"""Stone facing along contact between public tread & real solid parcel backfill."""
from pathlib import Path
import random, math, bpy
p=Path(__file__).parent
src=(p/'abutting.py').read_text()
exec(compile(src.split('sections=0')[0],str(p/'abutting.py'),'exec'))
rng=random.Random(272)
finishes=[m('Granite shade %02d'%i,(.143+i*.012,.135+i*.011,.125+i*.010)) for i in range(6)]
finish_cap=m('Honed sandstone coping',(.207,.195,.170))
headjoint=.013
course=.185
receipts=[]
for key,k,A,B,plot,cap in rows:
 objects=[]
 def boundary(s):return shift(s)+k*edge(s)
 cuts={A,B}
 for i,((a,x),(b,y)) in enumerate(zip(L,L[1:])):
  n={1:15,3:18}.get(i,1)
  cuts.update(a+(b-a)*j/n for j in range(n+1) if A<a+(b-a)*j/n<B)
 cuts=sorted(cuts)
 for j,(a,b) in enumerate(zip(cuts,cuts[1:])):
  T=top((a+b)/2)
  def exposed_gap(s):return k*(plot-boundary(s))
  # Divide partial length exactly where flat parcel existing wall crosses the widening/tapering edge.
  lo,hi=exposed_gap(a),exposed_gap(b)
  if lo<=.025 and hi<=.025:continue
  if lo<=.025:a+=((.025-lo)/(hi-lo))*(b-a)
  elif hi<=.025:b=a+((lo-.025)/(lo-hi))*(b-a)
  if b-a<.004:continue
  # Exposed narrow structural wedge ties directly into outer tread, backed by own plot,
  # downwards by a key extending .65 m below nominal stair top.
  def l(s):return min(plot+k*.077,boundary(s)-k*.016)
  def r(s):return max(plot+k*.077,boundary(s)-k*.016)
  o=shape(key+'Backing',a,b,l,r,min(T,cap)-.65,max(T-.002,cap))
  objects.append(o)
 if objects:
  bpy.ops.object.select_all(action='DESELECT')
  for o in objects:o.select_set(True)
  bpy.context.view_layer.objects.active=objects[0];bpy.ops.object.join()
  bpy.context.object.name='Backing'+key
 # Cosmetic shell follows actual stone face, nominal 18 mm relief only,
 # invisible below adjacent tread. Each floor holds a horizontal datum.
 visual=[]
 minz=min(top(v) for v in cuts)
 topz=cap-.065
 n=max(0,math.ceil((topz-minz)/course))
 for h in range(n):
  z0=topz-(h+1)*course+.007; z1=topz-h*course-.007
  q=A+(.31 if h%2 else .06)
  ends=[A]+[q+j*.63 for j in range(35) if A<q+j*.63<B]+[B]
  for ix,(a,b) in enumerate(zip(ends,ends[1:])):
   a+=headjoint/2;b-=headjoint/2
   if b-a<.035:continue
   fac=[a]+[x for x in cuts if a<x<b]+[b]
   for u,v in zip(fac,fac[1:]):
    ground=top((u+v)/2)
    if z1<=ground+.008:continue
    zz=max(z0,ground-.008)
    if z1-zz<.017:continue
    def front(s):return min(boundary(s),plot) if k>0 else max(boundary(s),plot)
    def l(s):return min(front(s)-k*.025, front(s)+k*.008)
    def r(s):return max(front(s)-k*.025, front(s)+k*.008)
    o=shape(key+'Stone',u,v,l,r,zz,z1);o.data.materials.clear();o.data.materials.append(finishes[rng.randrange(6) if 0<ix<len(ends)-2 else 4]);visual.append(o)
 for a,b in zip(cuts,cuts[1:]):
  if cap<=top((a+b)/2)+.035:continue
  def f(s):return min(boundary(s),plot) if k>0 else max(boundary(s),plot)
  def l(s):return min(f(s)-k*.045, f(s)+k*.14)
  def r(s):return max(f(s)-k*.045, f(s)+k*.14)
  o=shape(key+'Coping',a,b,l,r,cap-.065,cap+.010);o.data.materials.clear();o.data.materials.append(finish_cap);visual.append(o)
 if visual:
  bpy.ops.object.select_all(action='DESELECT')
  for o in visual:o.select_set(True)
  bpy.context.view_layer.objects.active=visual[0];bpy.ops.object.join()
  bpy.context.object.name='Facing'+key
 receipts.append((key,len(objects),len(visual),round(minz,3),cap))
print('MODELED backings + flush-course/cap panels',receipts,'course',course,'joint',headjoint,'front relief <=45 mm')
bpy.ops.wm.save_as_mainfile(filepath=str(p/'BaileyCoursedFoundation.blend'))
bpy.ops.export_scene.gltf(filepath=str(p/'BaileyCoursedFoundation.glb'),export_format='GLB',export_yup=True,export_apply=True)
