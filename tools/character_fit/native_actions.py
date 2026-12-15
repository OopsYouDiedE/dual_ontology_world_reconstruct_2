"""Bake the change in SOMA-X Mid pose correctives relative to the fitted A pose.

Use the body lab Python with Torch. No checkpoint is distributed. Only the
pose-specific surface displacements for the four existing characters are saved.
"""
import subprocess
from unittest.mock import patch
from soma_source import lab, WORK, OUT, HERE, posture, SOMALayer, np, torch, json, Rotation
from soma_fit import source, smooth

# Conjugate rotations from the workshop (Z up) to native SOMA (Y up).
C=np.array([[1,0,0],[0,0,1],[0,-1,0]])
def rot(axis,angle):
    return C@Rotation.from_euler(axis,angle,degrees=True).as_matrix()@C.T

def local_pose(names,rest,config,t):
    result=rest.copy()
    def change(bone,rotation,parent):
        # Prepend the relative world-space swing, expressed in the parent's
        # original local frame. Keep the authored A pose and finger curls.
        i=names.index(bone)-1
        result[i]=parent.T@rotation@parent@rest[i]
    eye=np.eye(3)
    chest=eye
    for bone,portion in [('Spine1',.32),('Spine2',.68),('Chest',1.)]:
        q=rot('z',t*config['turn']*portion)@rot('x',t*config['lean']*portion)
        change(bone,chest.T@q,eye)
        chest=q
    neck=rot('z',t*config['look'])@rot('x',-.86*t*config['lean'])
    half=Rotation.from_rotvec(Rotation.from_matrix(neck).as_rotvec()*.5).as_matrix()
    change('Neck1',half,eye)
    change('Neck2',half,eye)
    for side,s in [('Left',1),('Right',-1)]:
        arm,bend,out,fore,thigh,knee,lateral,foot=np.array(config[side[0]])*t
        upper=rot('y',-s*out)@rot('x',arm)
        elbow=rot('x',-bend)@rot('y',-s*fore)
        leg=rot('y',-s*lateral)@rot('x',thigh)
        shin=rot('x',knee)
        lift,reach=config['girdle'][0:2] if s>0 else config['girdle'][2:4]
        clavicle=rot('z',-s*reach*t)@rot('y',-s*lift*t)
        change(side+'Shoulder',clavicle,eye)
        change(side+'Arm',clavicle.T@upper,eye)
        change(side+'ForeArm',elbow,rest[names.index(side+'Arm')-1])
        change(side+'Leg',leg,eye)
        change(side+'Shin',shin,rest[names.index(side+'Leg')-1])
        leg0=rest[names.index(side+'Leg')-1]@rest[names.index(side+'Shin')-1]
        change(side+'Foot',rot('x',foot-thigh-knee)@rot('y',s*lateral),leg0)
    return result

def bake():
    torch.set_num_threads(4)
    torch.set_grad_enabled(False)
    m=SOMALayer(data_root=str(lab/'assets'),identity_model_type='soma',
                mode='torch',device='cpu',lod='mid').eval()
    s=source()
    actions=json.loads(subprocess.check_output(['node','-p',
          'JSON.stringify(require("./body_motion.js").poses)'],cwd=OUT))
    names=list(m.public_joint_names)
    assert names==list(s['joints'])
    result={}
    cast=json.loads((OUT/'atlas.js').read_text('utf8').split('=',1)[1])
    rig=m.batched_skinning
    for info in cast[:4]:
        key=info['key']
        i=list(s['cast']).index(key)
        m.prepare_identity(torch.from_numpy(s['beta'][i:i+1].copy()))
        rest=posture(info,names)
        poses=[rest]+[local_pose(names,rest,config,t) for config in actions.values()
                     for t in (.25,.5,.75,1.)]
        batch=torch.from_numpy(np.stack(poses))
        plain=m.pose(batch,pose2rot=False,apply_correctives=False)
        # Capture the full set of internal transforms including twist joints,
        # then reskin the corrected A shape under exactly those transforms.
        with patch.object(rig,'linear_blend_skinning',wraps=rig.linear_blend_skinning) as call:
            full=m.pose(batch,pose2rot=False,apply_correctives=True)
            world=call.call_args.args[0]
        fixed=rig.linear_blend_skinning(world,bind_shapes=rig.bind_shapes[:1])
        assert torch.allclose(plain.transforms,full.transforms)
        delta=(full.vertices-fixed).numpy()*1000@C
        assert np.max(np.abs(delta[0]))<.002
        raw=(full.vertices-plain.vertices).numpy()*1000
        # Faces and hands are authored in the fitted character space.
        # Fade out on those boundaries to keep all separate parts registered.
        blend=s['weights']
        def group(*parts):
            return blend[:,[str(n).removeprefix('Left').removeprefix('Right').startswith(parts)
                            for n in s['bones']]].sum(1)
        body=1-smooth(group('Head','Neck','Hand','Foot','Toe','Eye','Jaw'))
        x,y,z=s['v'][i].T
        shoulder=s['frames'][i,0,names.index('LeftArm'),1,3]
        body*=smooth((shoulder+92-y)/90)
        result[key]={}
        for a,name in enumerate(actions):
            end=4*a+4
            q=delta[end-3:end+1]*body[None,:,None]
            length=np.linalg.norm(q[-1],axis=1)
            raw_length=np.linalg.norm(raw[end],axis=1)
            print(key,name,'native max mm',round(raw_length.max(),2),
                  'transferred delta max',round(length.max(),2),
                  'p95',round(np.percentile(length[body>.5],95),2),flush=True)
            result[key][name]=q
    np.savez_compressed(WORK/'native_deltas.npz',**{k+'_'+n:q for k,v in result.items() for n,q in v.items()})

if __name__=='__main__':
    bake()
