"""Redraw Lucian's long coat and left-shoulder mantle over the shipped MPFB rig.

python tools/character_pipeline/bake_lucian_outfit.py .runtime/wardrobe_stage/baseline/lucian.glb .runtime/wardrobe_lucian/lucian-armhole-fix.glb

The resulting GLB keeps the existing nodes, inverse binds, animation and non-garment
triangles. Only the candidate output directory is writable by this tool.
"""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import copy
from hashlib import sha256
import json
import math
from pathlib import Path
import struct
import zlib

import numpy as np

from repair_opening_clothes import Glb, Outfit

ROOT = Path(__file__).resolve().parents[2]
CANDIDATE = ROOT / '.runtime' / 'wardrobe_lucian'
APPROVED = {
    'b7d0936b18efb6058dfbd2ef56f9c452c71423e9d20443802fc3a2a754eb4b52',
    '9fd475691fd7588a2651a2c2c954e1a7a2bcc6ca12e572f6798b6d1b0dd00327',
}
COAT = (2658, 6018)
MANTLE = (16131, 18121)


def mix(a, b, t):
    return a * (1 - t) + b * t


def smooth(a, b, t):
    t = np.clip((t - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    return v / np.linalg.norm(v)


class Pattern:
    def __init__(self, outfit):
        self.outfit = outfit
        self.pos = []
        self.bind = []
        self.faces = []
        self.eye = np.eye(len(outfit.joint))
        self.piv = outfit.pivots

    def bone(self, name):
        return self.eye[self.outfit.joint[name]]

    def vertex(self, pos, bind):
        i = len(self.pos)
        self.pos.append(np.array(pos))
        self.bind.append(bind)
        return i

    def quad(self, ids, tile, uv, material):
        self.faces.append((tuple(ids), tile, tuple(uv), material))

    def trunk(self, x, y, skirt=True):
        left = self.bone('LeftUpLeg')
        right = self.bone('RightUpLeg')
        l = smooth(-0.062, 0.062, x)
        leg = mix(right, left, l)
        knee = mix(self.bone('RightLeg'), self.bone('LeftLeg'), l)
        leg = mix(leg, knee, 0.38 * (1 - smooth(0.49, 0.72, y)))
        pelvis = self.bone('Hips')
        first = mix(leg, pelvis, smooth(0.72, 1.02, y)) if skirt else pelvis
        fit = [(1.02, first), (1.11, self.bone('Spine')), (1.235, self.bone('Spine1')),
               (1.435, self.bone('Spine2')), (1.626, self.bone('Neck'))]
        if y <= fit[0][0]:
            return first
        for (lo, a), (hi, b) in zip(fit, fit[1:]):
            if y <= hi:
                return mix(a, b, (y - lo) / (hi - lo))
        return fit[-1][1]

    def coat(self):
        # Edges: left front -> left side -> back/vent -> right side -> right front.
        # y, half-width, front reach, back reach, depth origin, front opening angle.
        rows = [(.528,.237,.137,.166,.042,40),(.612,.240,.154,.160,.047,37),
                (.707,.223,.166,.152,.050,34),(.80,.214,.168,.146,.055,31),
                (.90,.190,.155,.134,.051,30),(.983,.162,.156,.124,.052,26),
                (1.065,.157,.157,.115,.052,30),(1.145,.167,.158,.116,.049,34),
                (1.240,.178,.165,.123,.046,35),(1.315,.187,.158,.129,.041,36),
                (1.406,.195,.146,.125,.035,37),(1.487,.194,.120,.106,.028,38),
                (1.536,.164,.103,.088,.034,40),(1.569,.107,.077,.071,.042,41),
                (1.607,.093,.072,.065,.044,43),(1.637,.099,.065,.065,.044,44)]
        sections = (0, 9, 20, 31, 40)
        holes = [(6, 13, 'Left'), (27, 34, 'Right')]
        low, high = 8, 11
        shell = {}
        vent = {}
        for r, (y, width, front, back, zc, start) in enumerate(rows):
            for c in range(41):
                a, b = math.radians(start), c / 40
                t = mix(a, math.tau - a, b)
                sx, sz = math.sin(t), math.cos(t)
                x, z = width * sx, zc + (front if sz >= 0 else back) * sz
                yy = y
                if r < 5:
                    # The front curves up and away from the lead leg; the rear tails keep
                    # the original near-knee length. A real split leaves each tail free.
                    yy += 0.17 * max(sz, 0.0) ** 2 * (1 - smooth(0, 4.5, r))
                    yy -= 0.046 * max(-sz, 0.0) * (1 - smooth(0, 4, r))
                    z += .007 * math.sin(t * 5.0) * (1 - r / 5)
                if r >= 12:
                    yy -= 0.035 * max(sz, 0) * smooth(11, 15, r)
                bind = self.trunk(x, yy)
                if low <= r <= high and any(lo <= c <= hi for lo, hi, _ in holes):
                    side = 'Left' if c < 20 else 'Right'
                    bind = mix(bind, self.bone(side + 'Arm'), (.20 + .44 * smooth(1.24, 1.48, yy)) * smooth(.127, .200, abs(x)))
                if c == 20 and r < 4:
                    gap = mix(.011, 0, r / 4)
                    # At center back use each tail's leg distribution, easing to the pelvis.
                    shell[r,c] = self.vertex((gap, yy, z), self.trunk(.080, yy))
                    vent[r] = self.vertex((-gap, yy, z + .002), self.trunk(-.080, yy))
                else:
                    shell[r,c] = self.vertex((x, yy, z), bind)
        for r in range(len(rows) - 1):
            for c in range(40):
                if low <= r < high and any(a <= c < b for a,b,_ in holes):
                    continue
                tile = next(k for k in range(4) if sections[k] <= c < sections[k+1])
                def slot(rr, cc):
                    return vent[rr] if cc == 20 and c >= 20 and rr in vent else shell[rr,cc]
                corners = ((r,c),(r+1,c),(r+1,c+1),(r,c+1))
                self.quad([slot(*q) for q in corners], tile,
                          [((cc-sections[tile])/(sections[tile+1]-sections[tile]),
                            1 - (rr / (len(rows)-1))) for rr,cc in corners], 0)
        for a,b,side in holes:
            perimeter = ([shell[low,c] for c in range(a,b)] + [shell[r,b] for r in range(low,high)]
                         + [shell[high,c] for c in range(b,a,-1)] + [shell[r,a] for r in range(high,low,-1)])
            self.sleeve(perimeter, [b-a, high-low, b-a, high-low], side)
        self.facing([shell[r, c] for r in range(3, len(rows)) for c in [0]], 1, 10)
        self.facing([shell[r, 40] for r in range(3, len(rows))][::-1], -1, 10)

    def facing(self, edge, sign, tile):
        # A slim rolled inner facing, attached to the front edge instead of floating above it.
        hem = []
        for i in edge:
            x,y,z = self.pos[i]
            hem.append(self.vertex((x + sign*.022, y + .004, z + .001), self.bind[i]))
        for row,(a,b) in enumerate(zip(edge,edge[1:])):
            v = row / (len(edge)-1)
            vv = (row+1) / (len(edge)-1)
            self.quad([a,b,hem[row+1],hem[row]],tile,[(0,v),(0,vv),(1,vv),(1,v)],1)

    def sleeve(self, edge, counts, side):
        # Cuff centres follow the authored cuffs, which are medial to the hand joint.
        arm, elbow, wrist = [self.piv[self.outfit.joint[side+n]] for n in ('Arm','ForeArm','Hand')]
        sg = 1 if side == 'Left' else -1
        cuff_center = np.array([sg*.284,1.010,.048])
        elbow_center = elbow + np.array([-sg*.016, 0,.046])
        upper = unit(elbow_center-arm)
        fore = unit(cuff_center-elbow_center)
        mid = unit(upper + fore)
        # Positive local X is world +X; the lower left seam is medial (-X),
        # while the lower right seam is medial (+X). Walking either armhole
        # advances from lower to back/outer to upper in the same angular sense.
        first_angle = 135 if sg == 1 else -45
        angles = np.deg2rad(np.concatenate([first_angle + 90*(k + np.arange(n)/n) for k,n in enumerate(counts)]))
        sections = [(mix(arm,elbow_center,.37), upper,.065,.079,0.0),
                    (mix(arm,elbow_center,.51), upper,.060,.072,.03),
                    (mix(arm,elbow_center,.67), upper,.057,.065,.10),
                    (mix(arm,elbow_center,.88), mid,.053,.058,.30),
                    (elbow_center,mid,.049,.057,.59),
                    (mix(elbow_center,cuff_center,.24),fore,.047,.055,.87),
                    (mix(elbow_center,cuff_center,.55),fore,.048,.055,.99),
                    (mix(elbow_center,cuff_center,.79),fore,.046,.054,1),
                    (cuff_center,fore,.048,.056,1),
                    (cuff_center + .017*fore,fore,.047,.054,1)]
        last = edge
        count = len(edge)
        # Two UV islands on the sewn sleeve; both share geometry at the underarm/top seam.
        first = 3 if sg == 1 else 13
        split = [(first,first+10),(first+10,first+count)]
        for row,(center,axis,rx,rz,flex) in enumerate(sections):
            cross_x = unit(np.cross([0,0,1],axis))
            cross_z = unit(np.cross(axis,cross_x))
            strip = []
            for i,t in enumerate(angles):
                w = mix(self.bone(side+'Arm'),self.bone(side+'ForeArm'),flex)
                crease = .003*math.cos(t*3 + row*.9) * (1-smooth(6,8,row))
                p = center+(rx+crease)*math.cos(t)*cross_x+rz*math.sin(t)*cross_z
                if row == 0:
                    sleeve_cap = np.array(self.pos[edge[i]]) + .026 * upper
                    p = mix(sleeve_cap, p, .76)
                    w = mix(self.bind[edge[i]], w, .73)
                strip.append(self.vertex(p, w))
            for tile_local,(begin,end) in enumerate(split):
                tile = (4 if sg == 1 else 6) + tile_local
                for k in range(begin,end):
                    i,j=k%count,(k+1)%count
                    u,v=(k-begin)/(end-begin),(k+1-begin)/(end-begin)
                    yy,zz=1-row/len(sections),1-(row+1)/len(sections)
                    self.quad([last[i],last[j],strip[j],strip[i]],tile,[(u,yy),(v,yy),(v,zz),(u,zz)],0)
            last = strip

    def mantle(self):
        # Cross-grain from front clasp across the LEFT shoulder, down the arm and over
        # the back. Longitudinal specs are measured at the original mantle's folds/hem.
        # Each row is a cross section at front edge, near-front, lateral break, back and spine.
        rows = np.array([
            [[.060,1.483,.157],[.120,1.544,.111],[.196,1.545,.069],[.163,1.531,-.035],[.073,1.523,-.054]],
            [[.105,1.439,.179],[.184,1.479,.154],[.261,1.464,.051],[.220,1.456,-.057],[.054,1.447,-.083]],
            [[.163,1.375,.187],[.233,1.411,.152],[.300,1.383,.035],[.248,1.363,-.094],[.046,1.354,-.106]],
            [[.209,1.282,.172],[.276,1.325,.135],[.331,1.294,.023],[.273,1.275,-.105],[.042,1.249,-.124]],
            [[.263,1.170,.140],[.315,1.212,.111],[.365,1.180,.015],[.296,1.154,-.120],[.038,1.130,-.144]],
            [[.315,1.055,.113],[.359,1.082,.086],[.389,1.057,.004],[.310,1.031,-.141],[.032,1.001,-.168]],
            [[.337,.941,.105],[.391,.958,.064],[.407,.929,-.017],[.323,.909,-.160],[.029,.876,-.192]],
            [[.328,.859,.115],[.385,.861,.045],[.397,.830,-.047],[.327,.797,-.165],[.026,.740,-.214]],
            [[.309,.784,.108],[.355,.779,.024],[.366,.744,-.076],[.287,.665,-.168],[.019,.524,-.184]],
        ])
        div = 7  # Seven new quad columns per drape panel; no original cape faces survive.
        old = None
        split_row = 3
        for row, points in enumerate(rows):
            panels = []
            for panel in range(2):
                strip = []
                for i in range(2*div+1):
                    p = i / div + panel*2
                    j = min(3, int(p))
                    t = p-j
                    # Catmull-Rom bends through the cross sections, adding the fabric rolls.
                    p0,p1,p2,p3=points[max(0,j-1)],points[j],points[j+1],points[min(4,j+2)]
                    q=.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t*t*t)
                    x,y,z=q
                    fold = .007*math.sin(5.9*p+.55*row)*smooth(0,6,row)*math.sin(math.pi*i/(2*div))
                    z += fold
                    w = self.trunk(x,y,skirt=False)
                    upper = self.bone('LeftArm')
                    fore = self.bone('LeftForeArm')
                    shoulder = self.bone('LeftShoulder')
                    if panel == 0:
                        arm_mass = .85*smooth(.18, 1.45, p)*smooth(0,5,row)
                        fore_mass = .39*smooth(3,7,row)
                        w = mix(mix(w,shoulder,.34*smooth(.09, .21,x)),mix(upper,fore,fore_mass),arm_mass)
                    else:
                        w = mix(w,shoulder,.42*(1-smooth(1,5,row))*smooth(.06,.19,x))
                        w = mix(w,upper,.13*(1-smooth(2,3.5,p))*smooth(1,4,row))
                        if row >= 6:
                            w = mix(w,self.bone('LeftUpLeg'),.24*smooth(6,8,row)*smooth(.13,.25,x))
                    if panel == 1 and i == 0 and row <= split_row:
                        strip.append(panels[0][-1])
                        continue
                    if row > split_row:
                        # Vented overlap: the front/arm falls in front of the back cloth.
                        # Limited to the slit edges; the back never uses a forearm influence.
                        ease = smooth(split_row,split_row+2,row)
                        if panel == 0:
                            z += .010*ease*smooth(1.52,2.0,p)
                            x += .019*ease*smooth(1.65,2.0,p)
                        else:
                            z -= .015*ease*(1-smooth(2,2.35,p))
                            y -= .023*ease*(1-smooth(2,2.35,p))
                    strip.append(self.vertex((x,y,z),w))
                panels.append(strip)
            if old is not None:
                for panel,strip in enumerate(panels):
                    for i in range(len(strip)-1):
                        u0,u1=i/(len(strip)-1),(i+1)/(len(strip)-1)
                        v0,v1=(row-1)/(len(rows)-1),row/(len(rows)-1)
                        self.quad([old[panel][i],strip[i],strip[i+1],old[panel][i+1]],8+panel,
                                  [(u0,v0),(u0,v1),(u1,v1),(u1,v0)],2)
            old=panels

    def payload(self):
        verts = np.array(self.pos, dtype=np.float64)
        weights = np.array(self.bind)
        if np.any(weights < -1e-8) or not np.allclose(weights.sum(axis=1),1):
            raise ValueError('Invalid sewn weight interpolation')
        # Shared geometry is validated before splitting UV seams for glTF.
        # Resolve winding across sewn edges (merely swapping triangle corners loses
        # orientation at armholes). Choose the major coat and mantle faces by design.
        quads = [list(q) for q, *_ in self.faces]
        links = defaultdict(list)
        for fi,q in enumerate(quads):
            for a,b in zip(q,q[1:]+q[:1]):
                links[tuple(sorted((a,b)))].append((fi,a<b))
        if max(map(len,links.values())) > 2:
            raise ValueError('Three pieces at a seam')
        adj = defaultdict(list)
        for chain in links.values():
            if len(chain)==2:
                (i,b),(j,c)=chain
                adj[i].append((j,b==c))
                adj[j].append((i,b==c))
        # First coat face trends front/outward; the mantle leading face faces forward.
        flip={}
        components=[]
        for seed in range(len(quads)):
            if seed in flip:
                continue
            q=quads[seed]
            a,b,c=verts[q[:3]]
            normal=np.cross(b-a,c-a)
            flip[seed]=bool(normal[2] < 0)
            comp=[]
            active=[seed]
            while active:
                i=active.pop(); comp.append(i)
                for j,d in adj[i]:
                    f=flip[i]^d
                    if j in flip:
                        if flip[j]!=f:
                            raise ValueError('Inconsistent seam winding')
                        continue
                    flip[j]=f;active.append(j)
            components.append(comp)
        if len(components) != 2:
            raise ValueError('Coat and opened mantle should each remain one sewn shell')
        export_lut={}
        export_ids=[]
        export_uv=[]
        topology=[]
        exports=[]
        materials=[]
        for fi,(poly,tile,uv,kind) in enumerate(self.faces):
            face=[]
            for i,(s,t) in zip(poly,uv):
                key=(i,tile,round(s,7),round(t,7))
                if key not in export_lut:
                    export_lut[key]=len(export_ids)
                    export_ids.append(i)
                    export_uv.append(((tile%4 + .052 + .896*s)/4,(tile//4 + .052 + .896*t)/4))
                face.append(export_lut[key])
            a,b,c,d = (0,3,2,1) if flip[fi] else (0,1,2,3)
            for order in [(a,b,c),(a,c,d)]:
                topology.append([poly[i] for i in order]); exports.append([face[i] for i in order]); materials.append(kind)
        tris=np.array(topology)
        normals=np.zeros_like(verts)
        a,b,c=verts[tris].transpose(1,0,2)
        n=np.cross(b-a,c-a)
        if np.min(np.linalg.norm(n,axis=1)) < 1e-7:
            raise ValueError('Degenerate sewn triangle')
        for i in range(3):
            np.add.at(normals,tris[:,i],n)
        used=np.array(export_ids)
        normals=normals[used]
        normals /= np.linalg.norm(normals,axis=1)[:,None]
        unwrapped=np.array(export_uv)
        t=np.array(exports,dtype=np.uint32)
        u0,u1,u2=unwrapped[t].transpose(1,0,2)
        d1,d2=u1-u0,u2-u0
        if np.min(np.abs(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0]))<1e-8:
            raise ValueError('Sewn triangle collapsed in UV')
        joints=np.argsort(-weights[used],axis=1,kind='stable')[:,:4].astype(np.uint16)
        wts=np.take_along_axis(weights[used],joints,1)
        wts/=wts.sum(axis=1)[:,None]
        return (dict(POSITION=verts[used].astype('<f4'),NORMAL=normals.astype('<f4'),
                     TEXCOORD_0=unwrapped.astype('<f4'),JOINTS_0=joints.astype('<u2'),
                     WEIGHTS_0=wts.astype('<f4')), t, np.array(materials),
                dict(sewn_vertices=int(np.unique(tris).size),uv_vertices=len(used),
                     coat_quads=len(components[0]),mantle_quads=len(components[1]),
                     triangles=len(tris), max_edges_per_seam=max(map(len,links.values())),
                     uv_charts=11,min_twice_triangle_area=float(np.min(np.linalg.norm(n,axis=1)))))


def cloth_atlas():
    size=1024; tile=size//4
    y,x=np.indices((size,size)); chart=y//tile*4+x//tile
    u,v=x%tile/tile,y%tile/tile
    coat=np.array([87,57,69]); mantle=np.array([113,50,51]); facing=np.array([74,47,60])
    color=np.where(((chart==8)|(chart==9))[:,:,None],mantle,coat)
    color=np.where((chart==10)[:,:,None],facing,color)
    dye=1.05*np.sin(u*5.0+v*2.7)+.73*np.cos(u*18.0-v*5)
    weave=1.1*np.cos((x+2*y)*1.31)+.58*np.sin((2*x-y)*1.1)
    edge=np.minimum(abs(u-.064),abs(u-.936))
    binding=-9.0*np.exp(-((edge/.013)**2))*(chart!=10)
    local=np.take(np.array([1,-1,-1,1,0,-1,0,-1,2,-1,0,0,0,0,0,0]),chart)
    rgb=np.clip(color+(dye+weave+binding+local)[:,:,None],0,255).astype(np.uint8)
    def chunk(kind,data):
        return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data))
    scan=b''.join(b'\0'+row.tobytes() for row in rgb)
    return (b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',size,size,8,2,0,0,0))
            +chunk(b'IDAT',zlib.compress(scan))+chunk(b'IEND',b''))


def bake(source, dest):
    if not dest.resolve().is_relative_to(CANDIDATE.resolve()) or dest.resolve() == source.resolve():
        raise ValueError('Candidate must be inside .runtime/wardrobe_lucian/')
    digest=sha256(source.read_bytes()).hexdigest()
    if digest not in APPROVED:
        raise ValueError('Source asset fingerprint changed; the component intervals require review')
    glb=Glb(source)
    outfit=Outfit(glb,COAT)
    pattern=Pattern(outfit)
    pattern.coat();pattern.mantle()
    attrs,tris,kinds,report=pattern.payload()
    doc=copy.deepcopy(glb.j); data=bytearray(glb.bin)
    def buffer(payload,target=None):
        data.extend(b'\0'*(-len(data)%4)); off=len(data); data.extend(payload)
        view=dict(buffer=0,byteOffset=off,byteLength=len(payload))
        if target is not None:
            view['target']=target
        doc['bufferViews'].append(view)
        return len(doc['bufferViews'])-1
    def accessor(a, is_index=False):
        length=len(a); n=1 if a.ndim==1 else a.shape[1]
        c={('f', 4):5126, ('u', 4):5125, ('u', 2):5123}[(a.dtype.kind,a.dtype.itemsize)]
        view=buffer(a.tobytes(),34963 if is_index else 34962)
        at=dict(bufferView=view,count=length,componentType=c,type='SCALAR' if n==1 else f'VEC{n}')
        if n==3 or is_index:
            at.update(min=np.atleast_1d(a.min(axis=0)).tolist(),max=np.atleast_1d(a.max(axis=0)).tolist())
        doc['accessors'].append(at)
        return len(doc['accessors'])-1
    primitives=doc['meshes'][0]['primitives']
    keep=np.ones(len(outfit.triangles),dtype=bool)
    for a,b in (COAT,MANTLE):
        keep[a:b]=False
    primitives[0]['indices']=accessor(outfit.triangles[keep].astype('<u4').ravel(),True)
    attr={k:accessor(v) for k,v in attrs.items()}
    doc['images'].append(dict(name='Lucian_wool_and_mantle_atlas',bufferView=buffer(cloth_atlas()),mimeType='image/png'))
    doc['textures'].append(dict(source=len(doc['images'])-1))
    for kind,(name,rough) in enumerate([('Wardrobe_Lucian_Plum_Wool',.925),('Wardrobe_Lucian_Plum_Facing',.88),('Wardrobe_Lucian_Oxblood_Mantle',.93)]):
        doc['materials'].append(dict(name=name,doubleSided=True,pbrMetallicRoughness=dict(
            baseColorTexture=dict(index=len(doc['textures'])-1), metallicFactor=0,roughnessFactor=rough)))
        primitives.append(dict(attributes=attr,indices=accessor(tris[kinds==kind].ravel(),True),material=len(doc['materials'])-1))
    data.extend(b'\0'*(-len(data)%4));doc['buffers'][0]['byteLength']=len(data)
    payload=json.dumps(doc,separators=(',',':')).encode(); payload+=b' '*(-len(payload)%4)
    dest.parent.mkdir(parents=True,exist_ok=True)
    dest.write_bytes(struct.pack('<4sIIII',b'glTF',2,len(payload)+len(data)+28,len(payload),0x4E4F534A)
                     +payload+struct.pack('<II',len(data),0x004E4942)+data)
    check=Glb(dest)
    for unchanged in ('nodes','skins','animations'):
        if check.j[unchanged]!=glb.j[unchanged]:
            raise ValueError(f'Lost original {unchanged}')
    if check.bin[:len(glb.bin)]!=glb.bin:
        raise ValueError('Lost original binary payload')
    report.update(source_sha256=digest, source_faces_replaced=int((~keep).sum()),
                  preserved_source_faces=int(keep.sum()), animations=len(doc['animations']),
                  skeleton_joints=len(doc['skins'][0]['joints']),
                  candidate_sha256=sha256(dest.read_bytes()).hexdigest(),
                  material_triangles={str(i):int(n) for i,n in sorted(Counter(kinds.tolist()).items())})
    dest.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(report,indent=2))


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source',type=Path)
    parser.add_argument('output',type=Path)
    args=parser.parse_args()
    bake(args.source,args.output)
