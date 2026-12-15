"""Measure the independent fitting drawing. No image or mesh writes."""
import numpy as np
from PIL import Image
from measure import OUT, project, unpack, read_buffer

p, tri, batches = unpack("quer")
f = np.concatenate([tri[int(i)//3:(int(i)+n)//3]
                    for i, (_, _, n, part, _) in batches.items()
                    if part in ("head", "anatomy", "neck", "limbs", "hands", "feet")])
points = read_buffer("quer")[0]["points"]
crown = points["Crown"][2]
# One millimetre per row, measured down from the fitted crown.
x, y, z = p[0].T
surface = project(850, 650, np.stack([325 + 1000*x, 1000*(crown-z)], axis=1), f)
drawing = np.array(Image.open(OUT/"studies/quer_fit.png"))
assert drawing.shape[:2] == (887, 1774)
ink = drawing[:, :750, 0] < 176

def landmarks(mask, cx, offset, first, end, start):
    # Sample away from the neckline, average both shoulder tops.
    shoulder = np.mean([start + np.argmax(mask[start:, cx+s*offset]) for s in (-1, 1)])
    waist = mask[first:end]
    widths = np.argmax(~waist[:, cx:], axis=1) + np.argmax(~waist[:, :cx][:, ::-1], axis=1)
    pivot = first + np.median(np.flatnonzero(widths <= widths.min()+2))
    crotch = end + np.argmax(~mask[end:, cx])
    return np.array([shoulder, pivot, crotch])

mesh = landmarks(surface, 325, 120, 500, 580, 220)
plate = landmarks(ink, 375, 86, 390, 465, 225)
# The arm is behind the torso in the profile. Measure the outside ink edge.
outline = drawing[294:369, 1300:1410, 0] < 100
assert outline.any(axis=1).all()
left = outline.argmax(axis=1)
rows = np.flatnonzero(left == left.min()) + 294
assert rows[-1]-rows[0]+1 == len(rows)
target = np.mean(rows)
ids = np.unique(f)
h = points["Sternum"][2]
ids = ids[(np.abs(x[ids])<.1) & (z[ids]<h) & (z[ids]>h-.20)]
current = z[ids[np.argmin(y[ids])]]
trial = h-.23*(h-points["Pelvis"][2])
candidates = 1000*(crown-np.array([current,trial]))
print("Shoulder, waist, crotch:", mesh, plate, "profile plateau:", rows[[0,-1]])
print("Distances below crown in mm:", candidates)
for end in (1, 2):
    scale = (plate[end]-plate[0])/(mesh[end]-mesh[0])
    prediction = (candidates-mesh[0])*scale+plate[0]
    print("Predicted rows:", prediction, "lift to midpoint (mm):", (prediction[0]-target)/scale)
    assert rows[0] <= prediction[1] <= rows[-1] < prediction[0]
    assert (prediction[1]+prediction[0])/2 > rows[-1]
