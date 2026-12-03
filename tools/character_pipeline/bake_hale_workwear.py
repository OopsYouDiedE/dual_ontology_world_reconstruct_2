"""Redraw Hale's workwear as skinned sewing panels over the production rig.

    python -B tools/character_pipeline/bake_hale_workwear.py \
        assets/characters/heroes/hale.glb .runtime/wardrobe_hale/hale-workwear.glb

Writes a candidate GLB and its editable quad cage/QA report beside it. Requires NumPy.
"""
from __future__ import annotations

import argparse
from collections import defaultdict, deque
from hashlib import sha256
import json
from pathlib import Path
import struct
import zlib

import numpy as np

from compare_meshes import Glb, world_matrices

SOURCE_SHA = "9351ca1cf40095874d1e7c38927d823428b06eabd388fb23778d63c9ac0f72ee"
# Triangle ranges of the flattened production garment. Preserve the tool pouch, tools,
# fingers, bare forearms, head, goggles and all facial meshes. The old waist/chest
# hardware disappears with its old belt and suspenders.
OLD_GARMENTS = (
    (114, 1858), (2388, 8555), (8778, 8917), (9167, 9278), (9346, 13107),
    (13223, 13305), (13385, 13591), (13643, 13739), (13828, 13860),
    (13902, 14034), (14127, 14505), (14523, 14524),
)
ARM_SKIN = {"Right": (15122, 16329), "Left": (16329, 17542)}
COLORS = {
    "canvas": (63, 75, 84), "facing": (54, 64, 72), "cuff": (111, 88, 72),
    "denim": (87, 108, 118), "bib trim": (73, 90, 99), "shirt": (48, 54, 60),
    "belt": (75, 56, 43), "iron": (143, 135, 117), "boot": (67, 53, 45),
    "welt": (83, 65, 51), "sole": (44, 39, 35),
}
TAU = 2 * np.pi


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


def smooth(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3.0 - 2.0 * x)


def blend(a, b, amount):
    return (1 - amount) * a + amount * b


class Pattern:
    def __init__(self, g):
        world, _ = world_matrices(g.j)
        nodes = g.j["skins"][0]["joints"]
        self.bones = {g.j["nodes"][n]["name"].split(":")[-1]: i for i, n in enumerate(nodes)}
        self.pivots = np.array([world[n][:3, 3] for n in nodes])
        self.p, self.w, self.faces = [], [], []
        self.charts = []
        self.part = ""

    def one(self, bone):
        a = np.zeros(len(self.bones))
        a[self.bones[bone]] = 1
        return a

    def torso(self, y, x=0.0):
        side = "Left" if x > 0 else "Right"
        keys = [(0.88, "Hips"), (1.015, "Hips"), (1.12, "Spine"), (1.23, "Spine1"),
                (1.375, "Spine2"), (1.51, "Spine2"), (1.58, "Neck")]
        for (lo, a), (hi, b) in zip(keys, keys[1:]):
            if y <= hi:
                w = blend(self.one(a), self.one(b), smooth((y - lo) / (hi - lo)))
                shoulder = 0.20 * smooth((y - 1.30) / .13) * smooth((abs(x) - .075) / .105)
                return blend(w, self.one(side + "Shoulder"), shoulder)
        return blend(self.one("Spine2"), self.one("Neck"), .88)

    def leg(self, y, side, pelvis=0.0):
        knee = self.pivots[self.bones[side + "Leg"], 1]
        w = blend(self.one(side + "Leg"), self.one(side + "UpLeg"), smooth((y - knee + .11) / .22))
        w = blend(w, self.one("Hips"), pelvis)
        return blend(w, self.one(side + "Foot"), 0.78 * (1 - smooth((y - .08) / .11)))

    def v(self, p, w):
        self.p.append(np.array(p, dtype=float))
        self.w.append(w)
        return len(self.p) - 1

    def chart(self, color, stitches=False):
        self.charts.append((color, stitches))
        return len(self.charts) - 1

    def face(self, vertices, tex, chart, outward):
        self.faces.append((list(vertices), list(tex), chart, unit(np.asarray(outward)), self.part))

    def strips(self, rows, chart, normal, split=None):
        """UV at the wrap seam lives in face corners; the sewing cage stays welded."""
        columns = len(rows[0]) - (0 if split is None else 1)
        for r, (a, b) in enumerate(zip(rows, rows[1:])):
            for i in range(columns):
                j = (i + 1) % len(a)
                uv = [(i / columns, r / (len(rows) - 1)), ((i + 1) / columns, r / (len(rows) - 1)),
                      ((i + 1) / columns, (r + 1) / (len(rows) - 1)), (i / columns, (r + 1) / (len(rows) - 1))]
                ids = [a[i], a[j], b[j], b[i]]
                self.face(ids, uv, chart, normal(np.mean([self.p[k] for k in ids], axis=0), r, i))

    def jacket(self):
        self.part = "jacket"
        # Half width, front/rear depth and opening from the production coat's sections.
        # Side openings are integrated into the torso and bridged by sewn sleeve rings.
        specs = [(.820,.220,.167,.154,31),(.843,.218,.167,.153,31),(.912,.209,.161,.141,30),
                 (1.006,.206,.155,.125,31),(1.095,.213,.150,.121,29),(1.179,.218,.147,.124,28),
                 (1.238,.227,.143,.128,28),(1.308,.229,.139,.135,27),(1.373,.223,.133,.137,26),
                 (1.442,.210,.116,.126,29),(1.483,.173,.099,.109,34),(1.511,.111,.075,.100,41)]
        n, lo, hi = 32, 5, 9
        holes = [(4, 10, "Left"), (22, 28, "Right")]
        rows = []
        for y, width, front, rear, opening in specs:
            ring = []
            for c in range(n + 1):
                t = np.deg2rad(opening) + (TAU - 2 * np.deg2rad(opening)) * c / n
                ct, st = np.cos(t), np.sin(t)
                # Measured coat is flatter across the canvas panels than an ellipse.
                x = width * np.sign(st) * abs(st)**.86
                z = .021 + (front if ct >= 0 else rear) * np.sign(ct) * abs(ct)**.72
                # Local nape ease over the retained MPFB neck, not a scaled jacket.
                z -= .022 * max(0, -ct)**1.7 * np.exp(-((y-1.453)/.074)**2)
                yy = y - .012 * max(ct, 0) * smooth((y - 1.40) / .111)
                ring.append(self.v((x, yy, z), self.torso(yy, x)))
            rows.append(ring)
        panels = [self.chart("canvas", True) for _ in range(4)]
        for r in range(len(rows) - 1):
            for c in range(n):
                if any(lo <= r < hi and a <= c < b for a, b, _side in holes):
                    continue
                q = c // 8
                u = (c % 8) / 8
                v0 = (specs[r][0] - .820) / .691
                v1 = (specs[r + 1][0] - .820) / .691
                ids = [rows[r][c], rows[r][c+1], rows[r+1][c+1], rows[r+1][c]]
                p = np.mean([self.p[i] for i in ids], axis=0)
                self.face(ids, [(u,v0),(u+.125,v0),(u+.125,v1),(u,v1)], panels[q], (p[0],.07,p[2]-.021))
        for a, b, side in holes:
            perimeter = (rows[lo][a:b] + [rows[r][b] for r in range(lo,hi)]
                         + rows[hi][a+1:b+1][::-1] + [rows[r][a] for r in range(hi,lo,-1)])
            self.sleeve(perimeter, side)
        self.part = "jacket"
        self.lapels(rows)
        hem = rows[0]
        underside = [self.v((p[0]*.975, p[1]+.008, .021+(p[2]-.021)*.97), self.w[i])
                     for i in hem for p in (self.p[i],)]
        self.strips([hem, underside], self.chart("facing"), lambda *_: (0,-1,0), split=True)

    def sleeve(self, seam, side):
        # Leave the armhole sewn into the same cage; articulate at the actual elbow.
        sign = 1 if side == "Left" else -1
        shoulder, elbow, wrist = self.pivots[[self.bones[side + s] for s in ("Arm", "ForeArm", "Hand")]]
        down = unit(elbow - shoulder)
        fore = unit(wrist - elbow)
        axis = unit(down + fore)
        across = unit(np.cross(axis, (0, 0, 1)))
        front = unit(np.cross(across, axis))
        pts = np.array([self.p[i] for i in seam])
        bearings = np.arctan2((pts-pts.mean(0)) @ front, (pts-pts.mean(0)) @ across)
        u = np.arange(len(seam)) * TAU / len(seam)
        direction, phase = max(((s, np.mean(np.exp(1j*(bearings-s*u)))) for s in (1,-1)), key=lambda f: abs(f[1]))
        angles = direction * u + np.angle(phase)
        # A wrapped sleeve cap has more ease at the outside shoulder than the underarm.
        for i in seam:
            p = self.p[i]
            self.w[i] = blend(self.w[i], self.one(side + "Arm"), .51*smooth((abs(p[0])-.115)/.107))
        rows = [seam]
        stations = [(.50,.074,.089,.06),(.72,.071,.084,.16),(.92,.069,.077,.31),
                    (1.035,.073,.082,.48),(1.084,.073,.081,.57),(1.112,.067,.073,.62),
                    (1.085,.054,.057,.59)]
        for i, (t, w, d, bend) in enumerate(stations):
            c = shoulder + (elbow-shoulder)*min(1,t) + fore*(max(0,t-1)*np.linalg.norm(elbow-shoulder))
            c += np.array([sign*.015, 0, .003])
            skin = blend(self.one(side + "Arm"), self.one(side + "ForeArm"), bend)
            row = []
            for j, theta in enumerate(angles):
                p = c + w*np.cos(theta)*across + d*np.sin(theta)*front
                if i == 0:
                    p = blend(p, pts[j], .15)
                row.append(self.v(p, skin))
            rows.append(row)
        self.strips(rows[:4], self.chart("canvas", True), lambda p,*_: (p-shoulder)-down*np.dot(p-shoulder,down))
        self.strips(rows[3:], self.chart("cuff", True), lambda p,*_: (p-elbow)-axis*np.dot(p-elbow,axis))

    def lapels(self, rows):
        # Continuous fold and piping from the open hem into a short standing back collar.
        for c, sign in ((0,1),(-1,-1)):
            edge = [row[c] for row in rows]
            fold = []
            for i in edge:
                x,y,z = self.p[i]
                width = np.interp(y,(.82,1.12,1.26,1.37,1.43,1.51),(.016,.018,.027,.058,.046,.019))
                # Folded lapel lies 2–5 mm over jacket canvas, not an inflated duplicate shell.
                fold.append(self.v((x+sign*width,y+.006*smooth((y-1.20)/.18),z-.30*width+.005),self.w[i]))
            mapping = self.chart("facing", True)
            for k in range(len(edge)-1):
                t, u = k/(len(edge)-1),(k+1)/(len(edge)-1)
                self.face([edge[k],edge[k+1],fold[k+1],fold[k]],[(0,t),(0,u),(1,u),(1,t)],mapping,(sign*.25,.04,1))
        top = rows[-1]
        raised = []
        turned = []
        for c, i in enumerate(top):
            x,y,z = self.p[i]
            f = np.sin(np.pi*c/(len(top)-1))**.7
            wp = blend(self.w[i], self.one("Neck"), .43*f)
            raised.append(self.v((x*.82,y+.076*f+.011,z*.90-.013*f),wp))
            turned.append(self.v((x*.80,y+.071*f+.012,z*.89-.010*f),wp))
        self.strips([top,raised], self.chart("facing", True), lambda p,*_: (p[0],.12,p[2]-.01), split=True)
        self.strips([raised,turned], self.chart("facing"), lambda *_: (0,1,0), split=True)

    def overalls(self):
        self.part = "overalls"
        hips = []
        for y,a,front,back in ((.823,.188,.145,.100),(.910,.183,.141,.097),(.969,.161,.130,.092),(1.058,.140,.127,.081)):
            row=[]
            for i in range(24):
                t = i*TAU/24
                x = a*np.sin(t)
                z = .027+(front if np.cos(t)>=0 else back)*np.cos(t)
                w = self.torso(y,x)
                if y < .91:
                    leg = self.one("LeftUpLeg" if x >= 0 else "RightUpLeg")
                    w = blend(w, leg, .33*smooth(abs(x)/.11))
                row.append(self.v((x,y,z),w))
            hips.append(row)
        self.strips(hips,self.chart("denim",True),lambda p,*_:(p[0],0,p[2]-.027))
        # A common sagittal gusset joins the two inseams to the same pelvis (no leg tubes
        # floating inside a belt). The saddle is lower than the hip ring at its center.
        crotch = [self.v((0,.823-.049*np.sin(t*np.pi),-.073+t*.245),self.one("Hips")) for t in np.arange(1,6)/6]
        for side, sign in (("Left",1),("Right",-1)):
            ordered = [hips[0][(sign*i)%24] for i in range(13)] + crotch
            rows=[ordered]
            for y,x,r,zfront,zback in ((.770,.113,.103,.147,-.063),(.714,.120,.097,.143,-.045),
                                       (.620,.132,.087,.139,-.040),(.535,.138,.086,.127,-.046),
                                       (.495,.140,.088,.129,-.055),(.454,.141,.085,.119,-.071),
                                       (.388,.142,.084,.105,-.078),(.297,.149,.084,.092,-.083),
                                       (.204,.154,.075,.077,-.090),(.155,.158,.064,.062,-.089)):
                row=[]
                z=(zfront+zback)*.5
                for j in range(18):
                    t = np.deg2rad(-45+270*j/12 if j <= 12 else 225+90*(j-12)/6)
                    crease = .0024*np.sin(5*t+17*y) * (.45 + .55*np.exp(-((y-.45)/.11)**2))
                    xx = sign*(x+(r+crease)*np.sin(t))
                    zz = z+((zfront-zback)*.5+crease)*np.cos(t)
                    pelvis=.42*(1-smooth((.781-y)/.115))*smooth((.095-abs(xx))/.095)
                    row.append(self.v((xx,y,zz),self.leg(y,side,pelvis)))
                rows.append(row)
            self.strips(rows,self.chart("denim",True),lambda p,*_:(p[0]-sign*np.interp(p[1],[.15,.78],[.157,.112]),0,p[2]-.028))
            end = rows[-1]
            turn = [self.v((self.p[i][0]*.993+sign*.001,self.p[i][1]+.008,self.p[i][2]*.96),self.w[i]) for i in end]
            self.strips([end,turn], self.chart("bib trim"),lambda *_:(0,-1,0))
        bib=[ [hips[-1][i%24] for i in range(-3,4)] ]
        for y,width,z in ((1.110,.100,.156),(1.195,.095,.160),(1.267,.088,.159),(1.328,.082,.151),(1.350,.077,.147)):
            row=[]
            for a in np.linspace(-1,1,7):
                x=a*width
                row.append(self.v((x,y,z-abs(a)**2*.015),self.torso(y,x)))
            bib.append(row)
        self.strips(bib,self.chart("denim",True),lambda *_:(0,0,1),split=True)
        self.bib_details()

    def bib_details(self):
        self.part = "bib pocket"
        facechart = self.chart("bib trim", True)
        rows=[]
        for y, width, z in ((1.172,.046,.160),(1.187,.062,.163),(1.238,.065,.167),(1.251,.065,.167)):
            rows.append([self.v((x,y,z-.009*(x/width)**2),self.torso(y,x)) for x in np.linspace(-width,width,5)])
        self.strips(rows,facechart,lambda *_:(0,0,1),split=True)
        self.part = "suspenders"
        for sign in (-1,1):
            row=[]
            for x,y,z in ((.069,1.317,.148),(.080,1.381,.145),(.092,1.433,.117),(.107,1.470,.071),
                          (.117,1.479,.027),(.120,1.467,-.026),(.108,1.423,-.074),(.086,1.348,-.081),
                          (.083,1.204,-.070),(.091,1.057,-.043)):
                row.append([self.v((sign*(x+u),y,z),self.torso(y,sign*x)) for u in (-.012,-.009,.009,.012)])
            self.strips(row,self.chart("bib trim",True),lambda p,*_:(0,.6,p[2]))
            self.stud(sign*.069,1.334,.146,.009,"iron")

    def stud(self, x, y, z, size, color):
        chart = self.chart(color)
        a= self.v((x,y,z+.003),self.torso(y,x))
        n=10
        angles=np.arange(n)*TAU/n
        ring=[self.v((x+size*np.cos(t),y+size*np.sin(t),z),self.torso(y,x)) for t in angles]
        for i,t in enumerate(angles):
            j=(i+1)%n
            uv=[(.5,.5),(.5+.44*np.cos(t),.5+.44*np.sin(t)),(.5+.44*np.cos(angles[j]),.5+.44*np.sin(angles[j]))]
            self.face((a,ring[i],ring[j]),uv,chart,(0,0,1))

    def undershirt(self):
        self.part = "undershirt"
        rows=[]
        for y,width,front,back in ((1.053,.134,.122,.074),(1.195,.145,.133,.083),
                                   (1.310,.153,.134,.084),(1.388,.145,.128,.077),
                                   (1.474,.078,.085,.062)):
            row=[]
            for t in np.linspace(0,TAU,25)[:-1]:
                x=width*np.sin(t)
                z=.016+(front if np.cos(t)>0 else back)*np.cos(t)
                yy=y-.085*(max(0,np.cos(t))**5)*smooth((y-1.32)/.154)
                row.append(self.v((x,yy,z),self.torso(yy,x)))
            rows.append(row)
        self.strips(rows,self.chart("shirt",True),lambda p,*_:(p[0],.04,p[2]-.016))
        neck=rows[-1]
        binding=[self.v((self.p[i][0]*.957,self.p[i][1]-.004,.016+(self.p[i][2]-.016)*.96),self.w[i]) for i in neck]
        self.strips([neck,binding],self.chart("shirt"),lambda *_:(0,1,0))

    def belt_boots(self):
        self.part = "belt"
        rows=[]
        for y,a,front,back in ((.985,.171,.128,.094),(.994,.175,.134,.098),(1.022,.168,.135,.094),(1.029,.162,.13,.09)):
            ring=[]
            for theta in np.arange(32)*TAU/32:
                x=a*np.sin(theta)
                z=.025+(front if np.cos(theta)>0 else back)*np.cos(theta)
                ring.append(self.v((x,y,z),self.torso(y,x)))
            rows.append(ring)
        self.strips(rows,self.chart("belt",True),lambda p,*_:(p[0],0,p[2]-.025))
        # Forged open buckle around the belt tongue.
        perimeter=[(-.039,.985),(.019,.985),(.019,1.027),(-.039,1.027)]
        loops=[]
        for inset in (0,.006):
            loops.append([self.v((x+np.sign(-.01-x)*inset,y+np.sign(1.006-y)*inset,.166),self.torso(y)) for x,y in perimeter])
        self.strips(loops,self.chart("iron"),lambda *_:(0,0,1))
        self.part = "boots"
        for side,sign in (("Left",1),("Right",-1)):
            rows=[]
            for y,ax,front,rear,cx in ((.015,.083,.232,-.078,.178),(.028,.087,.241,-.081,.178),
                                       (.047,.086,.237,-.080,.178),(.057,.080,.229,-.077,.178),
                                       (.083,.078,.204,-.071,.174),(.112,.073,.150,-.074,.166),
                                       (.148,.070,.097,-.082,.157),(.178,.068,.076,-.084,.153),(.188,.064,.070,-.079,.153)):
                ring=[]
                dz=(front-rear)*.5
                mid=(front+rear)*.5
                for t in np.arange(24)*TAU/24:
                    sn,cs=np.sin(t),np.cos(t)
                    x=sign*(cx+ax*np.sign(sn)*abs(sn)**.84+.012*max(0,cs)*max(0,1-y/.15))
                    z=mid+dz*np.sign(cs)*abs(cs)**.83
                    weight=blend(self.one(side+"Foot"),self.one(side+"ToeBase"),smooth((z-.056)/.099)*(1-smooth((y-.053)/.075)))
                    weight=blend(weight,self.one(side+"Leg"),smooth((y-.091)/.116)*.77)
                    ring.append(self.v((x,y,z),weight))
                rows.append(ring)
            direction=lambda p,*_:(p[0]-sign*.17,0,p[2]-.061)
            self.strips(rows[:3],self.chart("sole"),direction)
            self.strips(rows[2:4],self.chart("welt",True),direction)
            self.strips(rows[3:],self.chart("boot",True),direction)
            base=rows[0]; center=self.v((sign*.178,.015,.073),self.one(side+"Foot"))
            chart=self.chart("sole")
            for i in range(len(base)):
                j=(i+1)%len(base)
                circle=lambda k:(.5+.45*np.sin(k*TAU/len(base)),.5+.45*np.cos(k*TAU/len(base)))
                self.face((base[i],center,base[j]),(circle(i),(.5,.5),circle(j)),chart,(0,-1,0))
            end=rows[-1]
            inner=[self.v((sign*.153+(self.p[i][0]-sign*.153)*.92,self.p[i][1]-.012,-.004+(self.p[i][2]+.004)*.91),self.w[i]) for i in end]
            self.strips([end,inner],self.chart("boot"),lambda *_:(0,1,0))

    def compile(self):
        """Orient each sewn surface coherently; reject winding, topology and UV defects."""
        points = np.asarray(self.p)
        edges = defaultdict(list)
        for i,(ids,uv,chart,out,part) in enumerate(self.faces):
            if len(set(ids)) != len(ids):
                raise ValueError(f"Repeated polygon vertex in {part}")
            for a,b in zip(ids, ids[1:]+ids[:1]):
                edges[tuple(sorted((a,b)))].append((i,a < b))
        neighbors = defaultdict(list)
        for edge, incident in edges.items():
            if len(incident) > 2:
                raise ValueError(f"Non-manifold seam at {edge}: {incident}")
            if len(incident)==2:
                (a,d),(b,e)=incident
                neighbors[a].append((b,d==e))
                neighbors[b].append((a,d==e))
        area = lambda p: sum((np.cross(p[k]-p[0],p[k+1]-p[0]) for k in range(1,len(p)-1)), np.zeros(3))
        flip = {}
        for i in range(len(self.faces)):
            if i in flip:
                continue
            stack = deque([i])
            group=[]
            flip[i]=False
            score=0
            while stack:
                q=stack.popleft()
                group.append(q)
                ids,_,_,out,_=self.faces[q]
                score += np.dot(area(points[ids]),out)*(-1 if flip[q] else 1)
                for j,reverse in neighbors[q]:
                    want=flip[q]^reverse
                    if j in flip and flip[j]!=want:
                        raise ValueError(f"Non-orientable panel edges {q} {j}")
                    if j not in flip:
                        flip[j]=want
                        stack.append(j)
            if score < 0:
                for j in group:
                    flip[j]=not flip[j]
        normal=np.zeros_like(points)
        export_ids={}
        export_pos, export_uv, export_j, export_w, normals_source=[],[],[],[],[]
        indices=[]
        w=np.array(self.w)
        x = np.argsort(-w,axis=1,kind="stable")[:,:4]
        w = np.take_along_axis(w,x,axis=1)
        w /= w.sum(1,keepdims=True)
        topology=[]
        for i,(ids,uv,chart,direction,part) in enumerate(self.faces):
            if flip[i]:
                ids,uv=ids[::-1],uv[::-1]
            topology.append({"part":part,"chart":chart,"vertices":ids,"uv":uv})
            tex=np.asarray(uv)
            render=[]
            for k,(u,v) in zip(ids,uv):
                key=(k,chart,round(float(u),7),round(float(v),7))
                if key not in export_ids:
                    export_ids[key]=len(export_pos)
                    export_pos.append(points[k])
                    normals_source.append(k)
                    export_j.append(x[k])
                    export_w.append(w[k])
                    export_uv.append(((chart%8+.092+.816*u)/8,(chart//8+.092+.816*(1-v))/8))
                render.append(export_ids[key])
            for k in range(1,len(ids)-1):
                tri=[ids[q] for q in (0,k,k+1)]
                p=points[tri]
                n=np.cross(p[1]-p[0],p[2]-p[0])
                u,v=tex[k:k+2]-tex[0]
                if np.linalg.norm(n)<1e-8 or abs(u[0]*v[1]-u[1]*v[0])<1e-8:
                    raise ValueError(f"Collapsed face {i} in {part}")
                np.add.at(normal,tri,n)
                indices.extend(render[q] for q in (0,k,k+1))
        normals=normal[normals_source]
        normals /= np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-9)
        # Preserve polygon and per-corner UV data before glTF's required triangulation.
        used = sorted({v for f in topology for v in f["vertices"]})
        compact={v:i for i,v in enumerate(used)}
        for face in topology:
            face["vertices"]=[compact[v] for v in face["vertices"]]
        report={"vertices":points[used].round(7).tolist(),"polygons":topology,
                "charts":[{"finish":color,"stitched":stitch} for color,stitch in self.charts],
                "summary":{"quad_count":sum(len(f[0])==4 for f in self.faces),"tri_count":sum(len(f[0])==3 for f in self.faces),
                           "boundary_edges":sum(len(v)==1 for v in edges.values()),"nonmanifold_edges":0,
                           "render_triangles":len(indices)//3,"uv_chart_count":len(self.charts)}}
        return (np.array(export_pos,dtype="<f4"), normals.astype("<f4"),np.array(export_uv,dtype="<f4"),
                np.array(export_j,dtype="<u2"),np.array(export_w,dtype="<f4"),np.array(indices,dtype="<u2"),report)


def cloth_atlas(charts):
    size=96
    if len(charts)>64:
        raise ValueError("UV chart count exceeds atlas capacity")
    field=np.zeros((size*8,size*8,3),dtype=np.uint8)
    yy,xx=np.mgrid[:size,:size]
    rng=np.random.default_rng(1103)
    for i,(color,stitched) in enumerate(charts):
        yarn=.62*((xx%3==0).astype(float)-.33)+.45*((yy%2==0).astype(float)-.50)
        cloud=1.1*np.sin(xx*.064+yy*.047)+.73*np.cos(yy*.108-xx*.032)
        pix=np.array(COLORS[color])+ (yarn+cloud+rng.normal(0,.48,(size,size)))[...,None]
        if stitched and color not in ("sole","iron"):
            # Seam allowance and subtle dashed thread at the pattern edges.
            seam=(abs(xx-13)<2)|(abs(xx-(size-14))<2)|(abs(yy-13)<2)|(abs(yy-(size-14))<2)
            pix[seam] *= .83
            thread=(((xx==15)|(xx==size-16)) & (yy%5<3) & (yy>12) & (yy<size-12))
            thread|=(((yy==15)|(yy==size-16)) & (xx%5<3) & (xx>12) & (xx<size-12))
            pix[thread]+=np.array([13,11,8])
        r,c=divmod(i,8)
        field[r*size:(r+1)*size,c*size:(c+1)*size]=np.clip(pix,0,255)
    def chunk(kind,value):
        return struct.pack(">I",len(value))+kind+value+struct.pack(">I",zlib.crc32(kind+value))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR",struct.pack(">IIBBBBB",size*8,size*8,8,2,0,0,0))
            + chunk(b"IDAT",zlib.compress(b"".join(b"\x00"+r.tobytes() for r in field),9))+chunk(b"IEND",b""))


class GlbWriter:
    def __init__(self, source):
        self.doc=source.j
        self.bin=bytearray(source.bin)

    def payload(self,data,target=None):
        self.bin.extend(bytes(-len(self.bin)%4))
        view={"buffer":0,"byteOffset":len(self.bin),"byteLength":len(data)}
        if target:
            view["target"]=target
        self.doc["bufferViews"].append(view)
        self.bin.extend(data)
        return len(self.doc["bufferViews"])-1

    def accessor(self,a,indices=False):
        shape=a.shape[1] if a.ndim>1 else 1
        accessor={"bufferView":self.payload(a.tobytes(),34963 if indices else 34962),"count":len(a),
                  "componentType":{np.dtype("uint32"):5125,np.dtype("uint16"):5123,np.dtype("float32"):5126}[a.dtype],
                  "type":{1:"SCALAR",2:"VEC2",3:"VEC3",4:"VEC4"}[shape]}
        if shape==3:
            accessor["min"],accessor["max"]=a.min(0).tolist(),a.max(0).tolist()
        self.doc["accessors"].append(accessor)
        return len(self.doc["accessors"])-1

    def save(self,path):
        self.bin.extend(bytes(-len(self.bin)%4))
        self.doc["buffers"][0]["byteLength"]=len(self.bin)
        meta=json.dumps(self.doc,separators=(",",":")).encode("utf8")
        meta+=b" "*(-len(meta)%4)
        with path.open("wb") as f:
            f.write(struct.pack("<4sIIII",b"glTF",2,28+len(meta)+len(self.bin),len(meta),0x4e4f534a))
            f.write(meta)
            f.write(struct.pack("<II",len(self.bin),0x004e4942))
            f.write(self.bin)


def bake(source: Path, output: Path):
    if source.resolve() == output.resolve() or ".runtime" not in output.resolve().parts:
        raise ValueError("Write a candidate under .runtime; the shipped GLB is read-only")
    if sha256(source.read_bytes()).hexdigest() != SOURCE_SHA:
        raise ValueError("The audited production Hale GLB changed; recheck its mesh component ranges")
    g=Glb(source)
    work=Pattern(g)
    work.jacket()
    work.overalls()
    work.undershirt()
    work.belt_boots()
    pos,normal,uv,joints,weights,new_indices,report=work.compile()
    writer=GlbWriter(g)
    base=g.j["meshes"][0]["primitives"][0]
    triangles=g.accessor(base["indices"]).reshape(-1,3)
    keep=np.ones(len(triangles),dtype=bool)
    for a,b in OLD_GARMENTS:
        keep[a:b]=False
    base["indices"]=writer.accessor(triangles[keep].reshape(-1),indices=True)
    # The old scan incorporates the previous rolled cuff in the skin patch. Hide only
    # its proximal bulge underneath the new roll; the exposed forearm and fingers stay put.
    base_attrs=base["attributes"]
    old_pos=g.accessor(base_attrs["POSITION"]).copy()
    for side,(a,b) in ARM_SKIN.items():
        ids=np.unique(triangles[a:b])
        shoulder,elbow,wrist=work.pivots[[work.bones[side+s] for s in ("Arm","ForeArm","Hand")]]
        axis=unit(wrist-elbow)
        center=elbow+np.array([.015 if side=="Left" else -.015,0,.003])
        delta=old_pos[ids]-center
        axial=delta@axis
        radial=delta-axial[:,None]*axis
        radius=np.linalg.norm(radial,axis=1)
        squeeze=(1-smooth((axial-.052)/.026))*np.maximum(radius-.049,0.)
        old_pos[ids]-=radial*(squeeze/np.maximum(radius,1e-4))[:,None]
    base_attrs["POSITION"]=writer.accessor(old_pos)
    image=writer.payload(cloth_atlas(work.charts))
    g.j.setdefault("images",[]).append({"name":"Hale Workwear Canvas and Leather","mimeType":"image/png","bufferView":image})
    g.j.setdefault("textures",[]).append({"source":len(g.j["images"])-1})
    material=len(g.j["materials"])
    g.j["materials"].append({"name":"Wardrobe_Hale_Sewn_Workwear","doubleSided":True,"pbrMetallicRoughness":{
        "baseColorTexture":{"index":len(g.j["textures"])-1},"roughnessFactor":.83,"metallicFactor":0}})
    g.j["meshes"][0]["primitives"].append({"indices":writer.accessor(new_indices,indices=True),"material":material,
        "attributes":{key:writer.accessor(values) for key,values in zip(
            ("POSITION","NORMAL","TEXCOORD_0","JOINTS_0","WEIGHTS_0"),(pos,normal,uv,joints,weights))}})
    report["summary"].update({"old_garment_triangles_replaced":int((~keep).sum()),"retained_scan_triangles":int(keep.sum()),
                             "bone_count":len(work.bones),"animation_count":len(g.j["animations"]),"source_sha256":SOURCE_SHA})
    output.parent.mkdir(parents=True,exist_ok=True)
    writer.save(output)
    output.with_suffix(".pattern.json").write_text(json.dumps(report,separators=(",",":")),encoding="utf-8")
    print(json.dumps(report["summary"],indent=2))


def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("source",type=Path)
    cli.add_argument("output",type=Path)
    args=cli.parse_args()
    bake(args.source,args.output)


if __name__ == "__main__":
    main()
