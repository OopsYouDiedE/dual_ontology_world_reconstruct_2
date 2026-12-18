import bpy
from pathlib import Path
p=Path(__file__).parent
T=(p/'abutting.py').read_text().split('sections=0')[0]
exec(compile(T,str(p/'abutting.py'),'exec'))
trim=m('Hewn Granite Quoin',(.193,.18,.165))
cap_m=m('Tooled Granite Return Cap',(.213,.20,.176))
metal=m('Blackened oxidized copper shoe',(.087,.097,.083))
count=0
for key,k,A,B,plot,cap in rows:
 if k!=-1:continue
 for s,sgn in [(A,1),(B,-1)]:
  def face(t):return max(shift(t)-edge(t),plot)
  f=face(s)
  if f-plot<.12:continue
  G=top(s+.004*sgn)
  height=cap-G
  if height<=.21:continue
  for r in range(int(height/.185)):
   z=cap-.075-r*.185
   if z-.176<G:continue
   length=.42 if r%2==0 else .25
   a,b=sorted((s+.008*sgn,s+length*sgn))
   depth=.095 if r%2==0 else .153
   o=shape(key+'Quoin',a,b,lambda t: face(t)-depth,lambda t:face(t)+.023,z-.176,z)
   o.data.materials.clear();o.data.materials.append(trim);count+=1
  a,b=sorted((s+.008*sgn,s+.285*sgn))
  o=shape(key+'ReturnedCap',a,b,lambda t:face(t)-.165,lambda t:face(t)+.039,cap-.061,cap+.012)
  o.data.materials.clear();o.data.materials.append(cap_m)
print('QUOIN COUNT',count)
assert count>4
bpy.ops.wm.save_as_mainfile(filepath=str(p/'BaileyWestQuoinReturns.blend'))
bpy.ops.export_scene.gltf(filepath=str(p/'BaileyWestQuoinReturns.glb'),export_format="GLB",export_yup=True,export_apply=True)
