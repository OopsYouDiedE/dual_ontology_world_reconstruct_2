"""Measure body landmarks in mm and project onto body_plates.py sheets."""
from pathlib import Path
import json
import bpy
import numpy as np

out = Path.cwd() / 'docs/design/character_fit/models'
data = []
for female, actor in enumerate(['detective', 'quer']):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(out / (actor + '_sculpt.glb')))
    bpy.context.view_layer.update()
    objects = list(bpy.context.scene.objects)
    body = next(o for o in objects if o.name.endswith('.SOMA-X'))

    def world(o):
        return np.array([o.matrix_world @ v.co for v in o.data.vertices], dtype=float)*1000

    p = world(body)
    x, y, z = p.T
    a, b = p[np.array([e.vertices[:] for e in body.data.edges])].transpose(1, 0, 2)
    rows = []
    data.append(rows)

    def add(label, point, kind='表面', pair=True):
        u, v, h = point
        assert np.isfinite(point).all()
        offsets = [-abs(u), abs(u)] if pair else [0]
        rows.append([label, kind, *np.round([u,v,h], 2).tolist(),
                     *[[round(c+d,2) for d in ds] for c,ds in
                       [(420,offsets),(1260,[v]),(2100,offsets)]]])

    def section(row, low, high):
        h = 1845-row
        mask = (a[:,2] > h) != (b[:,2] > h)
        s,t = a[mask], b[mask]
        q = s + (t-s)*((h-s[:,2:])/(t-s)[:,2:])
        return q[(q[:,0] >= low) & (q[:,0] < high)]

    def center(label, row, low, high):
        q = section(row, low, high)
        add(label, (q.min(0)+q.max(0))/2, '截面中心估计')

    def bottom(label, mask, pair=True):
        q = p[mask]
        add(label, q[q[:,2].argmin()], '最低点', pair)

    eyes = [world(o).mean(0) for o in objects if '.Pupil' in o.name]
    add('瞳心', max(eyes,key=lambda q:q[0]), '瞳孔中心')
    mid = abs(x)<.01
    eye = eyes[0][2]
    bottom('颏底',mid & (y < -55) & (z > eye-128) & (z < eye-52),False)
    center('肩区',510 if female else 452,100 if female else 144,260)
    for label,row in zip(['上胸','胸前截面','胸下截面'], [535,635,690] if female else [480,565,600]):
        q = section(row, 0, 118 if female else 140)
        add(label, q[q[:,1].argmin()], '截面前缘')
    for label,row in [('腰侧',747 if female else 709),('髋侧',930 if female else 902)]:
        q = section(row, 0, 178)
        add(label, q[q[:,0].argmax()], '截面外缘')
    center('肘区',726 if female else 700,156 if female else 190,330)
    center('腕区',930,220,400)
    bottom('裆底',mid,False)
    q = section(1030 if female else 1005,0,180)
    add('大腿内缘',q[q[:,0].argmin()],'截面内缘')
    bottom('指尖',x>250)
    center('膝区',1273 if female else 1237,1,222)
    center('踝区',1748,1,222)
    bottom('足底',x>0)
    rows.sort(key=lambda r:-r[4])
    print(actor,[(r[0],r[2:5]) for r in rows])
(out/'plate_points.js').write_text('const platePoints = '+json.dumps(data,ensure_ascii=False)+'\n',encoding='utf8')
