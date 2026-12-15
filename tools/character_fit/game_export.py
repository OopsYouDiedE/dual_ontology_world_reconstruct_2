"""Build the player skin using only the new detective and the controller rest rig."""
import json
import struct
from collections import defaultdict

import numpy as np
from measure import ROOT, OUT, read_buffer, unpack

ASSETS = ROOT/'assets/characters'
SOURCE = ASSETS/'animations/whitebox_controller_anims.glb'
TARGET = ASSETS/'scholar/DetectiveRig.glb'
LAYERS = {'Common': '', 'Training': '3', 'Shirt': '2', 'Coat': '1'}


def skeleton():
    data = SOURCE.read_bytes()
    length = struct.unpack_from('<I', data, 12)[0]
    source = json.loads(data[20:20+length])
    skin = source['skins'][0]
    accessor = source['accessors'][skin['inverseBindMatrices']]
    view = source['bufferViews'][accessor['bufferView']]
    offset = 28+length+view.get('byteOffset', 0)+accessor.get('byteOffset', 0)
    binds = np.frombuffer(data, '<f4', 52*16, offset).reshape(-1, 16)
    assert sorted(skin['joints']) == list(range(52))
    nodes = source['nodes'][:52]
    names = [nodes[i]['name'].split(':')[-1] for i in skin['joints']]
    return nodes, skin, names, binds


def ramp(t):
    t = np.clip(t, 0, 1)
    return t*t*(3-2*t)


def skinning(points, names, piece):
    # Weights in the registered A pose. Only the arm and leg centres move
    # into the controller stance. All eye parts follow the skull rigidly.
    x, y, z = points.T
    a = abs(x)
    w = np.zeros((len(points), len(names)))
    def put(key, value):
        w[:, names.index(key)] += value
    face = piece in ('head', 'eyes', 'hair', 'glasses', 'lids')
    if face:
        put('Head', 1)
        return points+[0, -.042, .012], w
    mid = .1665 + np.clip(1.416-y, 0, .52)*.341
    arm = ramp((a-mid+.107)/.069) * ramp((1.522-y)/.151)
    if piece in ('pants','shoes','shorts','belt','neck','tie','_tie','feet'):
        arm *= 0.
    if piece == 'hands':
        arm[:] = 1
    if piece == 'limbs':
        arm = ramp((a-.135)/.07)*ramp((y-.60)/.18)
    leg = (1-arm)*ramp((1.014-y)/.165)
    if piece == 'coat':
        # The long tails start following the thigh below the last button.
        leg = (1-arm)*ramp((1.033-y)/.135)
    core = 1-arm-leg
    neck = ramp((y-1.415)/.065)
    head = ramp((y-1.474)/.063)
    spine = ramp((y-.951)/.145)
    waist = ramp((y-1.06)/.154)
    chest = ramp((y-1.16)/.185)
    put('Hips', core*(1-spine))
    put('Spine', core*(spine-waist))
    put('Spine1', core*(waist-chest))
    put('Spine2', core*(chest-neck))
    put('Neck', core*(neck-head))
    put('Head', core*head)
    elbow = ramp((1.235-y)/.154)
    wrist = ramp((.962-y)/.086)
    knee = ramp((.681-y)/.202)
    foot = ramp((.196-y)/.11)
    toe = ramp((z-.064)/.087)
    if piece == 'shoes':
        foot[:] = 1.
    # A central feather keeps the coat vent and the waist sewn together.
    left = ramp(.5+x/(.062 if piece=='coat' else .074))
    out = points.copy()
    out[:, 1] -= np.interp(y,[0,.12,.58,.97,1.416,1.54],[0,.047,.084,.075,.038,.042])
    out[:, 2] += .012 - leg*.049*ramp((.42-y)/.29)
    for sign, side, l in ((1,'Left',left),(-1,'Right',1-left)):
        upper = arm*(sign*x>0)
        lower = leg*l
        shoulder = ramp((y-1.30)/.161)*ramp((.243-a)/.123)
        put(side+'Shoulder', upper*shoulder)
        put(side+'Arm', upper*(1-shoulder)*(1-elbow))
        put(side+'ForeArm', upper*(elbow-wrist))
        put(side+'Hand', upper*wrist)
        put(side+'UpLeg', lower*(1-knee))
        put(side+'Leg', lower*(knee-foot))
        put(side+'Foot', lower*foot*(1-toe))
        put(side+'ToeBase', lower*foot*toe)
        out[:, 0] += sign*(lower*.013 + upper*np.interp(y,[.76,.92,1.16,1.416],[-.067,-.041,0,.021]))
        out[:, 2] += upper*np.interp(y,[.92,1.16,1.416],[.014,-.008,.007])
    assert w.min() >= -1e-6 and np.allclose(w.sum(1),1)
    if piece == 'neck':
        # Only the covered clavicle shelf recedes under the collar.
        out[:,1] -= .037*ramp((a-.036)/.045)*ramp((1.508-y)/.075)
    if piece == 'coat':
        flare = ramp((1.046-y)/.264)
        out[:,2] += np.sign(z)*flare*(.029 if z.mean()>0 else .024)*ramp(abs(z)/.074)
        out[:,0] += np.sign(x)*.015*flare*ramp(a/.136)
    return out, w


def export():
    nodes, skin, names, binds = skeleton()
    model, raw, offset = read_buffer('detective')
    xyz, faces, batches = unpack('detective')
    points = xyz[0][:,[0,2,1]]*[1,1,-1]
    uv = np.frombuffer(raw,'<u2',len(points)*2,offset+21*len(points)).reshape(-1,2)/65535
    normals = np.frombuffer(raw,'i1',len(points)*3,offset+18*len(points)).reshape(-1,3)[:,[0,2,1]]*[1.,1.,-1.]
    size = np.linalg.norm(normals,axis=1)
    normals[size==0] = [0,1,0]
    normals /= np.maximum(1,size[:,None])
    nodes.append(dict(name='DetectiveRig',children=[skin['joints'][names.index('Hips')]]))
    doc = dict(asset=dict(version='2.0',generator='Transfer / detective SOMA-X'),nodes=nodes,
               scenes=[dict(nodes=[52])],scene=0,skins=[skin],meshes=[],accessors=[],
               bufferViews=[],textures=[],images=[],materials=[])
    blob = bytearray()

    def block(data):
        view = dict(buffer=0,byteOffset=len(blob),byteLength=len(data))
        blob.extend(data)
        blob.extend(bytes(-len(blob)%4))
        doc['bufferViews'].append(view)
        return len(doc['bufferViews'])-1

    def array(a, dtype='<f4', bounds=False):
        a = np.ascontiguousarray(a,dtype=dtype)
        item = dict(bufferView=block(a.tobytes()),count=len(a),
                    type={1:'SCALAR',2:'VEC2',3:'VEC3',4:'VEC4',16:'MAT4'}[a.shape[1]],
                    componentType={'<f4':5126,'<u2':5123,'<u4':5125}[dtype])
        if bounds:
            item.update(min=a.min(0).tolist(),max=a.max(0).tolist())
        doc['accessors'].append(item)
        return len(doc['accessors'])-1

    skin['inverseBindMatrices'] = array(binds)
    for tag in ('detective_skin','detective_locks','pigment'):
        view = block((OUT/'models'/(tag+'.png')).read_bytes())
        doc['images'].append(dict(name=tag,bufferView=view,mimeType='image/png'))
        doc['textures'].append(dict(source=len(doc['textures'])))
    shaders = {}
    groups = defaultdict(list)
    for first, (show, color, length, part, kind) in batches.items():
        if not set(show).intersection('123'):
            continue
        use = ['Common'] if set('123').issubset(show) else [k for k,v in LAYERS.items() if v and v in show]
        material = ('Portrait' if kind in ('portrait','helix','throat') else
                    'Hair' if kind=='crown' else 'Pigment' if kind in ('cloth','leather','hair') else
                    'Detail' if kind in ('ocular','line','skin') else 'Trim')
        idx = faces[int(first)//3:(int(first)+length)//3]
        ids, tri = np.unique(idx.ravel(),return_inverse=True)
        pos, weights = skinning(points[ids],names,part)
        joints = np.argsort(-weights,axis=1)[:,:4]
        wt = np.take_along_axis(weights,joints,axis=1)
        wt /= wt.sum(axis=1,keepdims=True)
        rgb = np.array(list(bytes.fromhex(color)))/255
        shade = np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4)
        if material in ('Hair','Portrait'):
            shade[:] = 1.
        for name in use:
            groups[name,material].append((tri,pos,normals[ids],uv[ids],joints,wt,np.tile(shade,(len(ids),1))))
    for label in LAYERS:
        parts = []
        for (slot,mat), chunks in groups.items():
            if slot!=label:
                continue
            if mat not in shaders:
                pbr = dict(metallicFactor=0.,roughnessFactor=1.)
                if mat in ('Portrait','Hair','Pigment'):
                    pbr['baseColorTexture'] = dict(index=['Portrait','Hair','Pigment'].index(mat))
                shaders[mat] = len(doc['materials'])
                doc['materials'].append(dict(name='Detective'+mat,doubleSided=True,pbrMetallicRoughness=pbr))
            starts = np.cumsum([0]+[len(c[1]) for c in chunks[:-1]])
            idx = np.concatenate([c[0]+start for c,start in zip(chunks,starts)])
            attrs = {}
            for k, key in enumerate(('POSITION','NORMAL','TEXCOORD_0','JOINTS_0','WEIGHTS_0','COLOR_0'),1):
                col = np.concatenate([c[k] for c in chunks])
                assert np.isfinite(col).all()
                attrs[key] = array(col,'<u2' if k==4 else '<f4',k==1)
            parts.append(dict(attributes=attrs,indices=array(idx[:,None],'<u4'),material=shaders[mat]))
        assert parts
        name = 'Detective'+label
        nodes[52]['children'].append(len(nodes))
        nodes.append(dict(name=name,mesh=len(doc['meshes']),skin=0))
        doc['meshes'].append(dict(name=name,primitives=parts))
    doc['buffers'] = [dict(byteLength=len(blob))]
    meta = json.dumps(doc,separators=(',',':')).encode()
    meta += b' '*(-len(meta)%4)
    result = struct.pack('<4sIIII',b'glTF',2,28+len(blob)+len(meta),len(meta),0x4e4f534a)
    TARGET.write_bytes(result+meta+struct.pack('<I4s',len(blob),b'BIN\0')+blob)
    print('Detective',len(blob),'bytes',list(shaders))


if __name__=='__main__':
    export()
