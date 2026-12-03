"""Redraw Quer’s cut-and-sewn coat, slip and muffler over the original game rig.

    python tools/character_pipeline/bake_quer_outfit.py
    python tools/character_pipeline/bake_quer_outfit.py --source .runtime/wardrobe_stage/baseline/quer.glb

Requires NumPy. Writes the candidate, its quad-pattern NPZ and a topology summary
under .runtime/wardrobe_quer only. The audited source, rig and clips are read-only.
Coordinates below are metres, Y up and +Z toward the face in the audited GLB.
"""
from __future__ import annotations

import argparse
from collections import Counter
from copy import deepcopy
from hashlib import sha256
import json
from math import cos, pi, sin
from pathlib import Path
import struct
import zlib

import numpy as np

from repair_opening_clothes import Glb, Outfit

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / ".runtime/wardrobe_quer"
# Production may hold a promoted wardrobe; always rebake from the audited archive.
SOURCE = ROOT / ".runtime/wardrobe_stage/baseline/quer.glb"
SOURCE_SHA = "b2d7f5047c7df2203a973c70306bb59026aad563263f5b1ddc94ae829185066e"
# The merged first surface includes non-contiguous hair, so select the scarf wrap
# in its local bounds, not its entire enclosing triangle range. Braids stay intact.
COAT = (9041, 13715)
REMOVED = ((0, 1009), (1042, 1618), (3144, 3695), (4077, 4484),
           (4704, 4923), (4988, 5369), (6242, 7152),
           (8076, 8168), (8378, 8953), COAT, (13958, 14151), (14591, 14592))

# y, half width, front depth, rear depth, z center, front opening angle (radians)
COAT_ROWS = (
    (.425, .224, .177, .167, -.007, .087),
    (.435, .226, .177, .169, -.007, .084),
    (.490, .225, .176, .169, -.009, .065),
    (.555, .216, .167, .167, -.008, .040),
    (.629, .208, .161, .164, -.008, .013),
    (.705, .199, .157, .163, -.009, -.023),
    (.785, .189, .149, .160, -.010, -.038),
    (.868, .181, .147, .155, -.012, -.036),
    (.950, .176, .145, .147, -.014, -.031),
    (1.016, .174, .141, .144, -.016, -.021),
    (1.077, .174, .136, .142, -.018, .044),
    (1.136, .173, .126, .137, -.020, .151),
    (1.190, .175, .113, .132, -.024, .242),
    (1.236, .181, .099, .124, -.028, .320),
    (1.272, .171, .093, .114, -.026, .442),
    (1.303, .139, .087, .099, -.022, .640),
    (1.328, .097, .076, .083, -.018, .650),
    (1.343, .072, .067, .070, -.015, .655),
)


def smooth(t):
    t = float(np.clip(t, 0, 1))
    return t * t * (3 - 2 * t)


def unit(v):
    return v / np.linalg.norm(v)


def blend(a, b, t):
    return {j: a.get(j, 0) * (1 - t) + b.get(j, 0) * t for j in a.keys() | b.keys()}


class Pattern:
    def __init__(self, rig):
        self.rig = rig
        self.v, self.w, self.faces, self.uv = [], [], [], []
        self.armholes = []

    def bone(self, name):
        return {self.rig.joint[name]: 1.0}

    def pivot(self, name):
        return self.rig.pivots[self.rig.joint[name]]

    def weight(self, x, y, skirt=True):
        bone = self.bone
        if y < .80:
            if not skirt:
                return bone("Hips")
            # Quadrants swing with the nearer thigh. Keep a gradually blended bridge
            # at front and back, with independent lips below the vent's apex.
            left = smooth(.5 + x / .205)
            limb = blend(bone("RightUpLeg"), bone("LeftUpLeg"), left)
            knee = blend(bone("RightLeg"), bone("LeftLeg"), left)
            limb = blend(limb, knee, .17 * (1 - smooth((y - .41) / .17)))
            return blend(bone("Hips"), limb, 1 - smooth((y - .58) / .22))
        anchors = ((.80, "Hips"), (.895, "Spine"), (1.025, "Spine1"),
                   (1.185, "Spine2"), (1.343, "Spine2"))
        for (lo, a), (hi, b) in zip(anchors, anchors[1:]):
            if y <= hi:
                return blend(bone(a), bone(b), smooth((y - lo) / (hi - lo)))
        return bone("Spine2")

    def point(self, p, w):
        self.v.append(np.array(p, dtype=float))
        self.w.append(w)
        return len(self.v) - 1

    def quad(self, ids, uv, chart, mat):
        self.faces.append((tuple(ids), chart, mat))
        self.uv.append(tuple(uv))

    def strip(self, a, b, v0, v1, chart, mat, *, closed=False, reverse=False):
        n = len(a) if closed else len(a) - 1
        for i in range(n):
            j = (i + 1) % len(a)
            ij = (a[i], a[j], b[j], b[i])
            uv = ((i/n, v0), ((i+1)/n, v0), ((i+1)/n, v1), (i/n, v1))
            self.quad(ij[::-1] if reverse else ij, uv[::-1] if reverse else uv, chart, mat)

    def turn_under(self, edge, offsets, chart, mat, *, closed=False, reverse=False):
        new = [self.point(self.v[k] + d, self.w[k]) for k, d in zip(edge, offsets)]
        self.strip(edge, new, .04, .36, chart, mat, closed=closed, reverse=reverse)
        return new


def coat_outline(row, t):
    y, width, front, rear, center, _ = row
    s, c = sin(t), cos(t)
    below_hip = 1 - smooth((y - .47) / .31)
    grain = .0031 * below_hip * (cos(10*t+.3) + .38*cos(16*t-.5))
    return np.array(((width + grain)*s, y - .009*below_hip*max(-c, 0),
                     center + ((front if c >= 0 else rear) + grain)*c))


def redraw_coat(m):
    n, lo, hi = 40, 10, 14
    left_right = (("Left", 7, 13), ("Right", 27, 33))
    grid, vent = {}, {}
    for r, row in enumerate(COAT_ROWS):
        opening = row[-1]
        for c in range(n+1):
            if any(lo < r < hi and a < c < b for _, a, b in left_right):
                continue
            p = coat_outline(row, opening + (2*pi-2*opening)*c/n)
            # The underlap is under the visible front and can open below the last button.
            if c == 0:
                p[2] += .004 * smooth((1.24-p[1])/.14)
            if c == n:
                p[2] -= .004 * smooth((1.24-p[1])/.14)
            grid[r, c] = m.point(p, m.weight(*p[:2]))
            if c == n//2 and r < 4:
                # Sewn rear panels end in independent, slightly overlapped vent lips.
                gap = .0085 - r*.0016
                m.v[grid[r, c]][0] += gap
                m.w[grid[r, c]] = m.weight(.025, p[1])
                p[0] -= gap
                p[2] += .004
                vent[r] = m.point(p, m.weight(-.025, p[1]))
    for r in range(len(COAT_ROWS)-1):
        for c in range(n):
            if any(lo <= r < hi and a <= c < b for _, a, b in left_right):
                continue
            chart = c // 10
            ij = [(r,c), (r,c+1), (r+1,c+1), (r+1,c)]
            ids = [vent[rr] if rr in vent and c == col == n//2 else grid[rr,col] for rr,col in ij]
            # Separate front/back sewn UV panels, grain aligned with the vertical size.
            uv = [((col-10*chart)/10, (COAT_ROWS[rr][0]-.425)/.918) for rr,col in ij]
            m.quad(ids, uv, chart, 0)

    for i, (side, a, b) in enumerate(left_right):
        perimeter = ([grid[lo,c] for c in range(a,b)] + [grid[r,b] for r in range(lo,hi)]
                     + [grid[hi,c] for c in range(b,a,-1)] + [grid[r,a] for r in range(hi,lo,-1)])
        m.armholes.append(perimeter)
        redraw_sleeve(m, i, side, perimeter, (b-a, hi-lo, b-a, hi-lo))

    def under(edge, chart, scale, dy=0):
        return m.turn_under(edge, [np.array((-m.v[k][0]*scale,dy,-(m.v[k][2]+.01)*scale))
                                   for k in edge], chart, 1, reverse=True)

    # 3–6 mm facings: independent cloth turns at hem, neckline and placket.
    for i, col in enumerate((0, n)):
        under([grid[r,col] for r in range(11)], 8+i, .024)
        under([grid[r,col] for r in range(16,len(COAT_ROWS))], 8+i, .024)
    for cols, corner in ((range(n//2+1), grid[0,n//2]), (range(n//2,n+1), vent[0])):
        under([corner if c == n//2 else grid[0,c] for c in cols], 10, .025, .005)
    under([grid[len(COAT_ROWS)-1,c] for c in range(n+1)], 11, .033, -.004)
    for ids in ([grid[r,n//2] for r in range(5)], [vent.get(r,grid[r,n//2]) for r in range(5)]):
        under(ids, 10, .027, .002)

    # Cut lapels roll across the high collar instead of bulking out around the scarf.
    for s, col in ((1,0),(-1,n)):
        rows = range(10, 17)
        lip, outer = [], []
        for r, width in zip(rows, [.008,.028,.043,.050,.034,.050,.021]):
            k = grid[r,col]
            p = m.v[k]
            lip.append(k)
            q = p + np.array([s*width, .007*width/.05, .009*width/.05])
            outer.append(m.point(q, m.weight(q[0],q[1])))
        m.strip(lip, outer, 0, 1, 8 if s > 0 else 9, 1, reverse=s>0)

    for s in (-1, 1):
        patch_pocket(m,s)
    for i, y in enumerate((.769,.865,.961,1.057)):
        x = .028
        z = front_depth(x,y) + .006
        button(m, x, y, z, .0092 if i < 3 else .0077)


def redraw_sleeve(m, index, side, perimeter, edges):
    sg = 1 if side == "Left" else -1
    arm, elbow, wrist = [m.pivot(side+s) for s in ("Arm","ForeArm","Hand")]
    upper, lower = unit(elbow-arm), unit(wrist-elbow)
    # Cuff rings use the tighter hand motion envelope with no hand bone influence.
    A, B = m.bone(side+"Arm"), m.bone(side+"ForeArm")
    for k in perimeter:
        x = abs(m.v[k][0]); m.w[k] = blend(m.w[k], A, .52*smooth((x-.120)/.065))
    angles = np.deg2rad(np.concatenate([(45 if sg==1 else -135)-90*i-np.arange(k)*90/k
                                       for i,k in enumerate(edges)]))
    specs = (
        (.34, -.044,.049,.068,.00), (.55,-.043,.052,.066,.00),
        (.75,-.038,.055,.064,.10), (.92,-.034,.055,.062,.29),
        (1.00,-.032,.053,.061,.52), (1.12,-.027,.057,.059,.77),
        (1.33,-.024,.056,.056,.96), (1.55,-.013,.052,.052,1),
        (1.70,-.008,.046,.047,1), (1.72,-.006,.053,.052,1),
        (1.81,-.001,.053,.051,1), (1.96,.003,.052,.049,1),
        (2.08,.005,.048,.046,1), (2.10,.005,.045,.043,1),
    )
    previous = perimeter
    for i, (t, dz, width, depth, fore) in enumerate(specs):
        center = arm + (elbow-arm)*t if t<=1 else elbow+(wrist-elbow)*(t-1)
        center = center + [0,0,dz]
        axis = upper if t<1 else unit(upper+lower) if t==1 else lower
        cross = unit(np.cross(axis,[0,0,1])); back = unit(np.cross(cross,axis))
        row = []
        for k,a in enumerate(angles):
            notch = .997 if k in (edges[0]//2,sum(edges)//2+edges[2]//2) else 1.
            p = center + notch*(width*cos(a)*cross+depth*sin(a)*back)
            if i == 0:
                p = p*.88+m.v[perimeter[k]]*.12
            row.append(m.point(p,blend(A,B,fore)))
        # Two sleeve patterns share seam vertices and the corresponding UV cut.
        seam = edges[0]//2
        last = len(row)
        for panel, (a,b) in enumerate(((seam,seam+last//2),(seam+last//2,seam+last))):
            idx = [k%last for k in range(a,b+1)]
            m.strip([previous[k] for k in idx], [row[k] for k in idx], i/len(specs),
                    (i+1)/len(specs), 4+index*2+panel, 0 if t<1.72 else 1, reverse=False)
        previous = row
    m.turn_under(row,[.11*(center-m.v[k])-.003*axis for k in row],12+index,1,closed=True)


def front_depth(x, y):
    rows = np.asarray(COAT_ROWS)
    w, front, center = (np.interp(y,rows[:,0],rows[:,i]) for i in (1,2,4))
    return center + front*np.sqrt(max(.02,1-(x/w)**2))


def patch_pocket(m, s):
    # Patch sits on the front quarter, not the side seam or the skirt vent.
    chart = 14 if s>0 else 15
    prev = None
    for i,(y,width,bulge) in enumerate(((.653,.033,.002),(.668,.044,.008),
                                       (.715,.050,.015),(.758,.048,.010),
                                       (.768,.048,.006),(.775,.048,.005))):
        row=[]
        for j in range(7):
            f = j/6
            x = s*(.133 + width*(f-.50))
            yy = y + .013 * (f-.5) + .007 * (1-sin(pi*f)) * (1-i/5)
            z = front_depth(x,yy)+.005+bulge*sin(pi*f)
            row.append(m.point((x,yy,z),m.weight(x,yy)))
        if prev:
            m.strip(prev,row,(i-1)/5,i/5,chart,1 if i>4 else 0,reverse=s<0)
        prev=row
    m.turn_under(row,[np.array([0,-.010,-.006])]*len(row),chart,1,reverse=s<0)


def button(m,x,y,z,r):
    n=12
    rows=[]
    for radius,d in ((1,.0),(.89,.0022),(.16,.0025)):
        rows.append([m.point((x+r*radius*cos(2*pi*i/n),y+r*radius*sin(2*pi*i/n),z+d),
                             m.weight(x,y)) for i in range(n)])
    for a,b in zip(rows,rows[1:]):
        m.strip(a,b,0,1,16,2,closed=True)
    # Tiny faces close the front center without degeneracy.
    center=m.point((x,y,z+.0025),m.weight(x,y))
    for i in range(n):
        m.quad((rows[-1][i],rows[-1][(i+1)%n],center),((0,0),(1,0),(.5,1)),16,2)


def redraw_slip(m):
    # A smooth bias-cut wine-charcoal slip, recessed from the coat’s fronts and
    # 25–40 mm shorter at rest. It shares the skirt's deformation law.
    patterns = ((.462,.189,.134,.129),(.473,.190,.133,.129),(.535,.183,.125,.122),
                (.606,.173,.116,.115),(.681,.163,.106,.106),(.750,.152,.097,.096),
                (.822,.139,.091,.089),(.874,.134,.086,.084))
    prev=None
    n=36
    for i,(y,w,f,b) in enumerate(patterns):
        current=[]
        for j in range(n):
            t=2*pi*j/n
            pleat=(.003*cos(8*t)+.0015*sin(12*t))*(1-i/(len(patterns)-1))
            x=(w+pleat)*sin(t)
            p=(x,y-.006*max(-cos(t),0),-.009+((f if cos(t)>0 else b)+pleat)*cos(t))
            current.append(m.point(p,m.weight(x,y)))
        if prev:
            for p in range(2):
                loop=[j%n for j in range(p*n//2,(p+1)*n//2+1)]
                m.strip([prev[j] for j in loop],[current[j] for j in loop],
                        (i-1)/(len(patterns)-1),i/(len(patterns)-1),17+p,3,reverse=True)
        else:
            m.turn_under(current,[-.024*m.v[j]+[0,.016,-.0003] for j in current],19,3,closed=True)
        prev=current


def redraw_scarf(m):
    n=44
    prev=None
    # The bias-cut wrap curves higher over the nape. Several shallow roll stations
    # replace the source’s dense irregular triangles; open ends turn under.
    for i,(y,w,f,b,tilt) in enumerate(((1.253,.106,.110,.095,.031),
                                     (1.261,.117,.125,.106,.038),
                                     (1.275,.113,.116,.113,.032),
                                     (1.282,.106,.108,.106,.027),
                                     (1.296,.114,.122,.118,.023),
                                     (1.315,.106,.113,.112,.018),
                                     (1.326,.091,.098,.096,.015),
                                     (1.336,.083,.087,.086,.010))):
        ring=[]
        for j in range(n):
            t=2*pi*j/n
            fold=.0034*sin(t*2-i*.45)+.0018*sin(t*5+i*.62)
            x=(w+fold)*sin(t)+.005*sin(i*.6)
            z=-.004+((f if cos(t)>0 else b)+fold)*cos(t)
            yy=y-tilt*cos(t)+.009*sin(t+i*.22)
            wgt=blend(m.bone("Spine2"),m.bone("Neck"),(.12+.57*i/7)*(.9-.1*cos(t)))
            ring.append(m.point((x,yy,z),wgt))
        if prev:
            m.strip(prev,ring,(i-1)/7,i/7,20,4,closed=True,reverse=True)
        else:
            m.turn_under(ring,[np.array([-.045*m.v[k][0],.005,-.045*m.v[k][2]]) for k in ring],21,4,closed=True)
        prev=ring
    m.turn_under(ring,[np.array([-.06*m.v[k][0],-.003,-.06*m.v[k][2]]) for k in ring],21,4,closed=True,reverse=True)
    scarf_tail(m,[(1.249,-.058,.109,.067),(1.223,-.070,.132,.076),
                  (1.181,-.071,.145,.071),(1.12,-.063,.158,.068),
                  (1.054,-.055,.159,.075),(.987,-.048,.164,.081),
                  (.969,-.045,.163,.083)],22,True)
    scarf_tail(m,[(1.247,.025,.103,.063),(1.213,.027,.118,.063),
                  (1.174,.021,.123,.054),(1.126,.023,.132,.047),
                  (1.091,.028,.139,.048)],23,False)


def scarf_tail(m,specs,chart,long):
    prev=None
    for i,(y,c,z,w) in enumerate(specs):
        row=[]
        for j in range(9):
            u=j/8
            x=c+w*(u-.5)
            zz=z+.005*cos(3*pi*u+i*.13)+.002*cos(7*pi*u-i*.52)
            yy=y+.009*(u-.5)
            wgt=m.weight(x,yy,skirt=False)
            if i < 2:
                wgt=blend(wgt,m.bone("Neck"),.37 if i==0 else .17)
            row.append(m.point((x,yy,zz),wgt))
        if prev:
            m.strip(prev,row,(i-1)/(len(specs)-1),i/(len(specs)-1),chart,4,reverse=True)
        prev=row
    # Small separated tassels, tapered across the uneven end rather than an opaque fringe block.
    for j, k in enumerate(row):
        p=m.v[k]
        length=(.035 if long else .019)*(.88+.15*sin(j*2.1))
        a=[m.point(p+[d,0,-.0004],m.w[k]) for d in (-.00175,.00175)]
        middle=[m.point(p+[d,-length*.56,.0016+.0013*cos(j)],m.w[k]) for d in (-.0015,.0015)]
        b=[m.point(p+[d,-length,.001+.0015*sin(j)],m.w[k]) for d in (-.00085,.00085)]
        m.strip(a,middle,0,.61,24,5,reverse=True)
        m.strip(middle,b,.61,1,24,5,reverse=True)

MATERIALS = (("Wardrobe_Quer_OliveGabardine", .91), ("Wardrobe_Quer_OliveFacings", .94),
             ("Wardrobe_Quer_BurnishedHorn", .58), ("Wardrobe_Quer_CharcoalSlip", .78),
             ("Wardrobe_Quer_OxbloodWool", .96), ("Wardrobe_Quer_WovenFringe", .98))
CHART_MATERIAL = (0,0,0,0,0,0,0,0,1,1,1,1,1,1,0,0,2,3,3,3,4,4,4,4,5)
COLORS = np.array([[102,104,77],[94,98,70],[74,66,55],[65,58,56],[105,53,46],[120,80,64]])


def atlas():
    # One deterministic atlas with chart-local dyes. Bands and facings intentionally
    # share the fibre scale of the neighboring cloth panels.
    size = 1000
    y,x = np.indices((size,size))
    tile=size//5
    chart=((y//tile)*5+(x//tile))
    u=(x%tile)/tile; v=(y%tile)/tile
    tint_id=np.asarray(CHART_MATERIAL)[chart]
    amplitude=np.take([1.1,1.2,.26,.7,1.5,1.2],tint_id)
    grain=(np.cos((x+2*y)*1.43)+.52*np.cos((x-y)*2.13))*amplitude
    wash=1.15*np.sin(7*u+3*v)+.54*np.cos(17*v-u)+.38*(chart%4-1.5)
    sel=np.isin(chart,[0,1,2,3,4,5,6,7,14,15,22,23])
    edge=np.minimum(abs(u-.094),abs(u-.906))
    seam=9.0*np.exp(-((edge/.012)**2))*sel
    wrapped = (chart == 20) * (7.5*np.exp(-((v-.449)/.029)**2) + 5.5*np.exp(-((v-.676)/.027)**2))
    pix=np.clip(COLORS[tint_id]+(grain+wash-seam-wrapped)[:,:,None],0,255).astype(np.uint8)

    def chunk(k, data):
        return struct.pack(">I",len(data))+k+data+struct.pack(">I",zlib.crc32(k+data))

    scan=b"".join(b"\0"+line.tobytes() for line in pix)
    return (b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",size,size,8,2,0,0,0))
            +chunk(b"IDAT",zlib.compress(scan))+chunk(b"IEND",b""))


def scarf_wrap(o):
    # Hash lock keeps seed and topology stable; positional welding bridges UV seams.
    tris=o.triangles
    _,inverse=np.unique(o.rest.round(5),axis=0,return_inverse=True)
    incident={}
    possible=np.arange(22500,24637)
    for i in possible:
        for k in inverse[tris[i]]:
            incident.setdefault(k,[]).append(i)
    todo=[22500]
    seen=set(todo)
    while todo:
        for k in inverse[tris[todo.pop()]]:
            for i in incident[k]:
                if i not in seen:
                    todo.append(i)
                    seen.add(i)
    if len(seen)!=1256:
        raise ValueError(f"Unexpected scarf component: {len(seen)} triangles")
    return sorted(seen)


def arrays(m):
    points=np.asarray(m.v)
    triangles=[]; tri_uv=[]; chart_ids=[]; mats=[]
    for (face,chart,mat), uv in zip(m.faces,m.uv):
        if not all(0 <= p <= 1 for pair in uv for p in pair):
            raise ValueError("UV chart bounds violated")
        for ia in ((0,1,2),(0,2,3)) if len(face)==4 else ((0,1,2),):
            triangles.append([face[j] for j in ia]); tri_uv.append([uv[j] for j in ia])
            chart_ids.append(chart); mats.append(mat)
    t=np.asarray(triangles); tri_uv=np.asarray(tri_uv)
    d1, d2 = tri_uv[:,1]-tri_uv[:,0], tri_uv[:,2]-tri_uv[:,0]
    uv_area = np.abs(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0])*.5
    if uv_area.min() < 1e-8:
        raise ValueError("Collapsed UV triangle")
    edges={}
    def edge(a,b): return tuple(sorted((a,b)))
    for i,tri in enumerate(t):
        for a,b in zip(tri,np.roll(tri,-1)):
            edges.setdefault(edge(a,b),[]).append((i,a<b))
    for ring in m.armholes:
        if any(len(edges[edge(a,b)])!=2 for a,b in zip(ring,ring[1:]+ring[:1])):
            raise ValueError("Armhole must be welded all the way around")
    if any(len(i)>2 for i in edges.values()):
        raise ValueError("Non-manifold skirt/coat/scarf seam")

    adj={}
    for i in edges.values():
        if len(i)==2:
            (a,x),(b,y)=i
            adj.setdefault(a,[]).append((b,x==y)); adj.setdefault(b,[]).append((a,x==y))
    winding={}
    for i in range(len(t)):
        if i in winding: continue
        winding[i]=False; stack=[i]; component=[]
        while stack:
            j=stack.pop(); component.append(j)
            for k,flip in adj.get(j,[]):
                bit=winding[j]^flip
                if k not in winding:
                    winding[k]=bit; stack.append(k)
                elif bit!=winding[k]:
                    raise ValueError("Mismatched pattern winding")
        # Closed-ish body, skirt and wrap face away from the center. Buttons,
        # pockets and hanging tails instead face +Z. UVs follow the same winding.
        sl=np.asarray(component)
        p=points[t[sl]]
        n=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0])
        mids=p.mean(axis=1)
        if chart_ids[i] in (0,17,20):
            n[:,1]=0; mids[:,1]=0; mids[:,2]+=.01
            score=(n*mids).sum(axis=1)
        else:
            score=n[:,2]
        if (score*np.array([-1 if winding[j] else 1 for j in component])).sum()<0:
            for j in component: winding[j]=not winding[j]
    flipped=np.array([i for i in range(len(t)) if winding[i]],dtype=int)
    t[flipped]=t[flipped][:,[0,2,1]]; tri_uv[flipped]=tri_uv[flipped][:,[0,2,1]]
    p=points[t]
    cross=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]); area=np.linalg.norm(cross,axis=1)
    if np.min(area)<1e-11:
        raise ValueError(f"Collapsed pattern triangle: {area.argmin()}")
    normals=np.zeros_like(points)
    for j in range(3): np.add.at(normals,t[:,j],cross)
    normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-10)
    if not np.allclose(np.linalg.norm(normals,axis=1),1,atol=1e-5):
        raise ValueError("Isolated point or opposing panel normals")
    joints,weights=[],[]
    for w in m.w:
        ordered=sorted(((v,k) for k,v in w.items() if v>1e-7),reverse=True)[:4]
        den=sum(v for v,_ in ordered)
        joints.append([k for _,k in ordered]+[0]*(4-len(ordered)))
        weights.append([v/den for v,_ in ordered]+[0.]*(4-len(ordered)))
    weight=np.asarray(weights,np.float32)
    if not np.allclose(weight.sum(1),1): raise ValueError("Invalid skin weights")
    mapped={}; sources=[]; tex=[]; idx=np.zeros_like(t,np.uint32)
    for i, tri in enumerate(t):
        chart=chart_ids[i]
        for j,k in enumerate(tri):
            u,v=tri_uv[i,j]; key=(k,chart,round(u,7),round(v,7))
            if key not in mapped:
                mapped[key]=len(sources); sources.append(k)
                tex.append(((chart%5+.065+.87*u)/5,(chart//5+.065+.87*(1-v))/5))
            idx[i,j]=mapped[key]
    mats=np.asarray(mats,np.uint8)
    support=np.asarray(joints,np.uint16)
    report=dict(sewn_vertices=len(points),quads=sum(len(x[0])==4 for x in m.faces),
                triangles=len(t),uv_vertices=len(sources),finite=bool(np.isfinite(points).all()),
                min_area_m2=float(area.min()*.5), min_local_chart_uv_area=float(uv_area.min()),
                welded_armhole_edges=sum(map(len,m.armholes)), non_manifold_edges=0,
                boundary_edges=sum(len(i)==1 for i in edges.values()), positive_weights=int((weight>0).sum(1).max()),
                triangles_per_material={MATERIALS[k][0]:v for k,v in Counter(map(int,mats)).items()})
    attributes={"POSITION":points[sources].astype("f"),"NORMAL":normals[sources].astype("f"),
                "TEXCOORD_0":np.asarray(tex,np.float32),"JOINTS_0":support[sources],"WEIGHTS_0":weight[sources]}
    return attributes,idx,mats,report,dict(positions=points,triangles=t,material=mats,chart=chart_ids,
                        uv=tex,uv_triangles=idx,joints=support,weights=weight)


def pack(g, kept, attributes, faces, materials):
    doc=deepcopy(g.j); blob=bytearray(g.bin)
    def payload(data,target=None):
        blob.extend(b"\0"*(-len(blob)%4))
        view=dict(buffer=0,byteOffset=len(blob),byteLength=len(data))
        if target: view["target"]=target
        i=len(doc["bufferViews"]); doc["bufferViews"].append(view)
        blob.extend(data)
        return i

    def accessor(a, target):
        width=a.shape[1] if a.ndim==2 else 1
        entry=dict(bufferView=payload(a.tobytes(),target),
                   componentType={"float32":5126,"uint16":5123,"uint32":5125}[a.dtype.name],
                   count=len(a),type=[None,"SCALAR","VEC2","VEC3","VEC4"][width])
        if a is attributes["POSITION"]: entry.update(min=a.min(0).tolist(),max=a.max(0).tolist())
        n=len(doc["accessors"]); doc["accessors"].append(entry)
        return n

    primitive=doc["meshes"][0]["primitives"]
    primitive[0]["indices"]=accessor(kept.astype("<u4").ravel(),34963)
    attrs={k:accessor(a,34962) for k,a in attributes.items()}
    image=len(doc["images"]); texture=len(doc["textures"])
    doc["images"].append(dict(name="Wardrobe_Quer_Atlas",bufferView=payload(atlas()),mimeType="image/png"))
    doc["textures"].append(dict(source=image))
    for k,(name,rough) in enumerate(MATERIALS):
        mat=len(doc["materials"])
        doc["materials"].append(dict(name=name,doubleSided=True,pbrMetallicRoughness=dict(
            baseColorTexture=dict(index=texture),metallicFactor=0,roughnessFactor=rough)))
        primitive.append(dict(attributes=attrs,indices=accessor(faces[materials==k].ravel(),34963),material=mat))
    blob.extend(b"\0"*(-len(blob)%4)); doc["buffers"][0]["byteLength"]=len(blob)
    j=json.dumps(doc,separators=(",",":"),ensure_ascii=True).encode(); j+=b" "*(-len(j)%4)
    return (struct.pack("<4sIIII",b"glTF",2,28+len(j)+len(blob),len(j),0x4e4f534a)+j
            +struct.pack("<II",len(blob),0x004e4942)+blob)


def bake(output, source=SOURCE):
    output = output.resolve()
    source = source.resolve()
    if output == source:
        raise ValueError("The candidate path must differ from the read-only baseline")
    if output.parent!=OUT.resolve() or output.suffix.lower()!=".glb":
        raise ValueError("Write a new candidate .glb directly in .runtime/wardrobe_quer/")
    if not source.is_file():
        raise ValueError(f"Quer baseline not found: {source}; pass the audited original with --source")
    if sha256(source.read_bytes()).hexdigest() != SOURCE_SHA:
        raise ValueError(f"Quer baseline does not match the audited source: {source}; "
                         "pass an archived original with --source")
    g = Glb(source)
    o = Outfit(g, COAT)
    pattern=Pattern(o)
    redraw_coat(pattern); redraw_slip(pattern); redraw_scarf(pattern)
    attr,faces,mats,report,npz=arrays(pattern)
    removed=np.unique([i for lo,hi in REMOVED for i in range(lo,hi)]+scarf_wrap(o))
    keep=np.delete(o.triangles,removed,axis=0)
    report.update(source_sha=SOURCE_SHA,original_faces_removed=len(removed),original_faces_kept=len(keep),
                  original_animations=[a["name"] for a in g.j["animations"]],original_joint_count=len(o.joint))
    output.parent.mkdir(parents=True,exist_ok=True)
    result=pack(g,keep,attr,faces,mats)
    output.write_bytes(result)
    npz.update(quads=np.asarray([x[0] for x in pattern.faces if len(x[0])==4]),removed=removed)
    np.savez(output.with_suffix('.npz'),**npz)
    output.with_suffix('.json').write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    # Re-open the written bytes, assert that export didn't touch rig, skins or other surfaces.
    candidate=Glb(output)
    for k in ("nodes","skins","animations","scenes"):
        if candidate.j[k]!=g.j[k]: raise ValueError(f"Original {k} changed")
    if candidate.bin[:len(g.bin)]!=g.bin: raise ValueError("Original channel data changed")
    if candidate.j["meshes"][1:]!=g.j["meshes"][1:]: raise ValueError("Other actor meshes changed")
    if len(candidate.j["meshes"][0]["primitives"])!=1+len(MATERIALS):
        raise ValueError("Some new clothing surfaces were lost during export")
    print(json.dumps(report,indent=2))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=SOURCE,
                        help="Audited original GLB, including a byte-identical archived copy")
    parser.add_argument("--output", type=Path, default=OUT/"quer_wardrobe.glb")
    args = parser.parse_args()
    try:
        bake(args.output, args.source)
    except ValueError as exc:
        parser.error(str(exc))
