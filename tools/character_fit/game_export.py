"""Build calibrated wardrobe skins on the shared player rig."""
import json
import struct
from collections import defaultdict

import numpy as np
from measure import ROOT, OUT
import subprocess

ASSETS = ROOT/'assets/characters'
SOURCE = ASSETS/'animations/whitebox_controller_anims.glb'
WORK = ROOT/'artifacts/figure_fit'
HEIGHT = {'detective':1760,'hale':1810,'quer':1640,'lucian':1850}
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


def skinning(points, names, piece, actor):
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
    if piece in ('pants','shoes','shorts','belt','neck','tie','_tie','feet','skirt','stockings','spats','overalls','towel','vest','cravat','scarf','cape'):
        arm *= 0.
    if piece == 'hands':
        arm[:] = 1
    if piece == 'limbs':
        arm = ramp((a-.135)/.07)*ramp((y-.60)/.18)
    leg = (1-arm)*ramp((1.014-y)/.165)
    if piece=='skirt':
        leg *= .48
    if piece == 'coat':
        # The long tails start following the thigh below the last button.
        leg = (1-arm)*ramp((1.033-y)/.135)*(.30+.36*ramp((z+.075)/.19))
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
    if piece in ('shoes','spats'):
        foot[:] = 1.
    # A central feather keeps the coat vent and the waist sewn together.
    left = ramp(.5+x/(.21 if piece=='skirt' else .062 if piece=='coat' else .074))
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
        if actor == 'detective':
            # Hem ease belongs to the tails, never to the cuffs.
            flare *= 1-arm
        out[:,2] += np.sign(z)*flare*(.029 if z.mean()>0 else .024)*ramp(abs(z)/.074)
        ease = .006 if actor == 'detective' else .015
        out[:,0] += np.sign(x)*ease*flare*ramp(a/.136)
    return out, w


def response(actor,part,xyz,stitched):
    # UV2.x selects the material solver. UV2.y is the mobility of a vertex.
    x,y,z=xyz.T
    field=np.zeros((len(x),2))
    mode={'coat':1,'skirt':1,'cape':1,'jacket':2 if actor=='hale' else 1,
          'pants':2,'overalls':2,'shirt':3,'towel':3,'scarf':4,'tie':4,'cravat':4,
          'tee':5,'shorts':5,'vest':5 if actor=='hale' else 2}.get(part,0)
    if not mode:return field
    field[:,0]=mode/8
    amount=.08*ramp((1.46-y)/.22)
    if part in ('skirt','coat'):
        amount=ramp((1.03-y)/.65)*ramp((.308-np.abs(x))/.065) if part=='coat' else ramp((1.06-y)/.71)
    elif part=='cape':amount=.52*ramp((1.55-y)/.30)
    elif part=='towel':amount=ramp((1.04-y)/.29)
    elif part=='scarf':amount=ramp((x-.09)/.26)*ramp((-z+.04)/.18)
    elif part in ('pants','overalls','shorts'):amount=.12*ramp((.87-y)/.28)
    elif part in ('shirt','jacket','tee'):amount=.16*ramp((1.43-y)/.21)*(.5+.5*ramp((y-.91)/.13))
    elif part=='tie':amount=.21*ramp((1.40-y)/.29)
    field[:,1]=amount*np.where(stitched,.70,1.)
    if part in ('coat','skirt'):
        # Encode signed front/back in the unused fraction of the group.
        # Keep stride clearance continuous at the stitch, damp only inertia.
        field[:,0]=((6 if part=='skirt' else 7)+.42*np.clip(z/.15,-1,1))/8
        field[:,1]=amount*np.where(stitched,.94,1.)
    return field


def layer_parts(actor,layer,names,inspect=None,body_only=False):
    src=WORK/f'cut_{actor}_{layer}'
    meta=json.loads(src.with_suffix('.json').read_text())
    v=np.fromfile(src.with_suffix('.xyz'),'<f4').reshape(-1,3)
    points=v[:,[0,2,1]].astype(float)*[1,1,-1]
    # Retarget normalized artwork to the controller stance before binding.
    points*=1760/HEIGHT[actor]
    uv=np.fromfile(src.with_suffix('.uv'),'<u2').reshape(-1,2)/65535
    faces=np.fromfile(src.with_suffix('.tri'),'<u4').reshape(-1,3)
    bits=np.fromfile(src.with_suffix('.edges'),'u1')
    copies=np.arange(len(points))
    for i in meta['duplicates']:copies[i]=copies[i-1]
    seam=np.zeros(len(points),bool)
    for j in range(3):
        rows=faces[(bits&(8<<j))>0]
        seam[copies[rows[:,[j,(j+1)%3]]]]=True
    if actor == 'detective':
        # One continuous map for skin, eyes, spectacles, ears and hair. Match
        # the frontal plate at the temples without widening the crown.
        portrait = np.zeros(len(points),bool)
        for g in meta['batches']:
            if g['piece'] in ('head','eyes','hair','glasses','lids'):
                start = g['offset']//3
                portrait[faces[start:start+g['count']//3]] = True
        # Keep the 85 shared neck/head ring vertices at their original
        # socket. The portrait adjustment is confined to the head proper.
        for g in meta['batches']:
            if g['piece']=='neck':
                start=g['offset']//3
                portrait[faces[start:start+g['count']//3]]=False
        x,y,z = points[portrait].T
        temple = ramp((y-1.497)/.084)*(1-ramp((y-1.648)/.053))
        points[portrait,0] *= 1+.11*temple*(1-ramp((abs(x)-.068)/.019))
        fringe = ramp((y-1.65)/.05)*ramp((1.755-y)/.055)*ramp((z-.02)/.046)
        points[portrait,1] -= .011*fringe
        # Relax the four extended fingers around the local palm edge.
        # The wrist and thumb keep their original socket alignment.
        for g in meta['batches']:
            if g['piece'] != 'hands':
                continue
            start = g['offset']//3
            ids = np.unique(faces[start:start+g['count']//3])
            x, y, z = points[ids].T
            radius = .083
            length = np.maximum(.813-y, 0.)
            angle = length/radius
            curl = ramp((abs(x)-.314)/.020)
            points[ids,0] -= np.sign(x)*radius*(1-np.cos(angle))*curl
            points[ids,1] += (length-radius*np.sin(angle))*curl
    groups = [(g,faces[g['offset']//3:(g['offset']+g['count'])//3]) for g in meta['batches']]
    if body_only:
        meta['batches']=[g for g in meta['batches'] if g['piece'] in ('head','hands','hair','eyes','lids','glasses','limbs','feet','neck','anatomy','shoes')]
    positions = points.copy()
    chunks={}
    if actor=='detective' and not body_only:
        from detective_fit import constrain
        from detective_panels import panels
        chunks=panels(groups,copies,bits,points,uv,layer)
        for g,idx in groups:
            ids = np.unique(idx)
            positions[ids] = skinning(points[ids],names,g['piece'],actor)[0]
        # The controller's arms are closer together than in the A pose.
        # Preserve the signed distance of every cuff point along the
        # forearm, including the separate buttons, through this shear.
        binds = np.linalg.inv(skeleton()[3].reshape(-1,4,4).transpose(0,2,1))
        for sign,side in ((1,'Left'),(-1,'Right')):
            axis = np.array([.32*sign,-1,.14])
            axis /= np.linalg.norm(axis)
            bone = binds[names.index(side+'Hand'),:3,3]-binds[names.index(side+'ForeArm'),:3,3]
            bone /= np.linalg.norm(bone)
            pivot = np.array([[sign*.331,.929,.023]])
            dest = skinning(pivot,names,'shirt',actor)[0]
            for g,idx in groups:
                if g['piece'] not in ('shirt','coat'):
                    continue
                ids = np.unique(idx)
                ids = ids[(points[ids,0]*sign>.22)&(points[ids,1]<1.12)]
                depth = (points[ids]-pivot)@axis
                offset = depth-(positions[ids]-dest)@bone
                positions[ids] += (ramp((depth+.17)/.11)*offset)[:,None]*bone
        constrain(groups,points,positions,copies)
        if inspect:
            inspect(groups,points,positions,copies,bits)
    normal=np.zeros_like(points)
    selection=[]
    for g in meta['batches']:
        part=g['piece']
        common=part in ('head','hands','hair','eyes','lids','glasses')
        if common and layer!='Coat':continue
        if part in ('limbs','feet','neck','anatomy') and LAYERS[layer] not in g['states']:continue
        start=g['offset']//3
        idx=faces[start:start+g['count']//3]
        a,b,c=positions[idx].transpose(1,0,2)
        norm=np.cross(b-a,c-a)
        for j in range(3):np.add.at(normal,copies[idx[:,j]],norm)
        selection.append((g,idx,'Common' if common else layer))
    normal=normal[copies]
    scale=np.linalg.norm(normal,axis=1)
    normal[scale<1e-10]=[0,1,0]
    normal/=np.maximum(1e-10,np.linalg.norm(normal,axis=1)[:,None])
    for g,idx,target in selection:
        part,kind,color=g['piece'],g['kind'],g['hex']
        for number,src,split in chunks.get(g['offset'],[(None,idx,idx)]):
            key=split.astype(np.int64)*len(points)+src
            _,first,tri=np.unique(key.ravel(),return_index=True,return_inverse=True)
            ids=src.ravel()[first]
            pos,weights=skinning(points[ids],names,part,actor)
            field=response(actor,part,points[ids],seam[copies[ids]])
            if actor=='detective' and not body_only:
                pos=positions[ids]
                if g.get('part') in ('button','sleeveButton'):
                    # One rigid attachment per button. No shared corners
                    # or sewing constraints between fitting and fabric.
                    weights[:]=weights.mean(0)
                    field[:]=field.mean(0)
            panel='' if number is None else f"{part}.{number+1:02d}.{g.get('part',g.get('neckline','body'))}"
            yield target,panel,kind,color,tri,pos,normal[ids],uv[ids],field,weights


def export(actor, wardrobe=None, pigment=None):
    nodes, skin, names, binds = skeleton()
    target=ASSETS/'scholar'/(actor.title()+'Rig.glb')
    nodes.append(dict(name='DetectiveRig',children=[skin['joints'][names.index('Hips')]]))
    doc = dict(asset=dict(version='2.0',generator='Transfer / calibrated wardrobe SOMA-X'),nodes=nodes,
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
    for tag in (actor+'_skin',actor+'_locks','pigment'):
        view = block(pigment if pigment and tag=='pigment' else (OUT/'models'/(tag+'.png')).read_bytes())
        doc['images'].append(dict(name=tag,bufferView=view,mimeType='image/png'))
        doc['textures'].append(dict(source=len(doc['textures'])))
    shaders = {}
    groups = defaultdict(list)
    for layer in ('Coat','Shirt','Training'):
        for slot,panel,kind,color,tri,pos,normal,uv,cloth,weights in (wardrobe or layer_parts)(actor,layer,names):
            material = ('Portrait' if kind in ('portrait','helix','throat') else
                        'Hair' if kind=='crown' else 'Pigment' if kind in ('cloth','leather','hair') else
                        'Detail' if kind in ('ocular','line','skin') else 'Trim')
            joints = np.argsort(-weights,axis=1)[:,:4]
            wt = np.take_along_axis(weights,joints,axis=1)
            wt /= wt.sum(axis=1,keepdims=True)
            rgb = np.array(list(bytes.fromhex(color)))/255
            shade = np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4)
            if material in ('Hair','Portrait'):
                shade[:] = 1.
            groups[slot,material,panel].append((tri,pos,normal,uv,joints,wt,np.tile(shade,(len(pos),1)),cloth))
    for label in LAYERS:
        parts = []
        for (slot,mat,panel), chunks in groups.items():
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
            for k, key in enumerate(('POSITION','NORMAL','TEXCOORD_0','JOINTS_0','WEIGHTS_0','COLOR_0','TEXCOORD_1'),1):
                col = np.concatenate([c[k] for c in chunks])
                assert np.isfinite(col).all()
                attrs[key] = array(col,'<u2' if k==4 else '<f4',k==1)
            parts.append(dict(attributes=attrs,indices=array(idx[:,None],'<u4'),material=shaders[mat]))
            if panel:parts[-1]['extras']={'panel':panel}
        assert parts
        name = 'Detective'+label
        nodes[52]['children'].append(len(nodes))
        nodes.append(dict(name=name,mesh=len(doc['meshes']),skin=0))
        doc['meshes'].append(dict(name=name,primitives=parts))
    doc['buffers'] = [dict(byteLength=len(blob))]
    meta = json.dumps(doc,separators=(',',':')).encode()
    meta += b' '*(-len(meta)%4)
    result = struct.pack('<4sIIII',b'glTF',2,28+len(blob)+len(meta),len(meta),0x4e4f534a)
    target.write_bytes(result+meta+struct.pack('<I4s',len(blob),b'BIN\0')+blob)
    print(actor,len(blob),'bytes',list(shaders))


if __name__=='__main__':
    subprocess.run(["node","tools/character_fit/cut_source.cjs"],cwd=ROOT,check=True)
    for actor in HEIGHT:export(actor)
