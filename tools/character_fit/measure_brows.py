"""Measure visible brow boundaries on both Cycles proofs after inspect_contours.py."""
from pathlib import Path
import json
import numpy as np
from PIL import Image

root = Path(__file__).resolve().parents[2]/'docs/design/character_fit/models'


def scan(path, cy, goal):
    # Relative luminance accounts for the shadow on the right temple.
    grey = np.asarray(Image.open(path).convert('L'), dtype=float)
    rows = np.arange(round(cy)-54, round(cy)-16)
    result = []
    for side in goal:
        upper, lower = [], []
        for x,_ in side[:22]:
            x = int(x)
            signal = grey[rows,x-1:x+1].mean(1)
            base = np.interp(rows, [rows[2], rows[-3]],
                             [signal[:5].mean(), signal[-5:].mean()])
            contrast = base-signal
            peak = contrast.argmax()
            if contrast[peak]<.22*base[peak]:
                upper.append(None)
                lower.append(None)
                continue
            level = max(.25*base[peak],contrast[peak]*.5)
            edges = []
            for step in (-1,1):
                k = peak
                while 0<=k+step<len(rows) and contrast[k+step]>level:
                    k += step
                t = 0 if not 0<=k+step<len(rows) else (contrast[k]-level)/(contrast[k]-contrast[k+step])
                edges.append([x,round(float(rows[k]+.5+step*t),2)])
            upper.append(edges[0])
            lower.append(edges[1])
        result.append(upper+lower)
    return result


for actor in ['detective','quer']:
    path = root/(actor+'_corners.js')
    prefix,source = path.read_text(encoding='utf8').split(' = ',1)
    data = json.loads(source)
    for key,filename in [('oldBrow','eye_before'),('newBrow','detail0')]:
        data[key] = scan(root/(actor+'_'+filename+'.png'),data['cy'],data['brows'])
    for key in ['oldBrow','newBrow']:
        errors = [abs(p[1]-q[1])/2 for i,side in enumerate(data[key]) for j,p in enumerate(side)
                  if p and data['oldBrow'][i][j] and data['newBrow'][i][j]
                  for q in [data['brows'][i][j]]]
        print(actor,key,len(errors),np.mean(errors),max(errors))
    path.write_text(prefix+' = '+json.dumps(data)+'\n',encoding='utf8')
