from pathlib import Path
import bpy, math
p=Path(__file__).parent
exec(compile((p/'abutting.py').read_text().split('sections=0')[0],__file__,'exec'))
cap_mat=m('Arch matching blue-grey cap',(.342,.309,.258))
def h(s):
 if s<=41.30:return .48
 if s<=41.8:return .48-(s-41.3)*.28
 return .34*(1.-min(1.,(s-41.8)/.58))
rng=[('West',-1,33.80,42.38),('East',1,37.30,42.38)]
for name,k,a,b in rng:
 def line(t):return shift(t)+k*edge(t)
 def q(r,s):return line(s)+k*r
 n=math.ceil(41.30-a)
 cuts=[a+(41.30-a)*i/n for i in range(n+1)]+[41.42,41.62,41.8,42.05,42.38]
 for j,(s,t) in enumerate(zip(cuts,cuts[1:])):
  y=top(min(42.2,(s+t)/2))
  def bounds(lo,hi):
   def at(r,u):return q(r,min(42.2,u))
   return (lambda ss:min(at(lo,ss),at(hi,ss)),lambda ss:max(at(lo,ss),at(hi,ss)))
  def peak(u):return y+h(u) if u<41.8 else 5.418+h(u)
  lo,hi=bounds(-.018,.52)
  o=shape(f'WingBacking{name}{j}',s,t,lo,hi,-.6,0.)
  for v in o.data.vertices:
   if v.co.z>-.5:v.co.z=peak(v.co.y)-.048 if v.co.y<42.375 else 5.40
  lo,hi=bounds(-.045,.548)
  o=shape(f'WingCoping{name}{j}',s,t,lo,hi,-.10,0.)
  for v in o.data.vertices:
   z=peak(v.co.y) if v.co.y<42.375 else 5.411
   v.co.z=z+(0. if v.co.z>-.05 else -.064)
  o.data.materials.clear()
  o.data.materials.append(cap_mat)
# Smooth terminal is visually cut by intersecting existing arch base at s=41.9;
# it is not a freestanding fence or continuous flank wall down the alley.
bpy.ops.wm.save_as_mainfile(filepath=str(p/'BaileyHighArchReturnsEased.blend'))
bpy.ops.export_scene.gltf(filepath=str(p/'BaileyHighArchReturnsEased.glb'),export_format='GLB',export_yup=True,export_apply=True)
