"""Retarget SOMA-X's 110 skinning transforms to the fitted A-pose bodies.

The motion curves are authored here. SOMALayer expands twist joints and
computes the pre-skinning corrective for each pose. No vertex groups are
combined. The CPU native skinning output is retained for independent tests.
"""
from unittest.mock import patch
from soma_source import lab, WORK, OUT, HERE, posture, SOMALayer, np, torch, json, Rotation
from soma_fit import source
from scipy.spatial import cKDTree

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
        if s<0 and 'roll' in config:
            # Rotate the humerus about its own axis so the forearm folds
            # towards the sternum without a sideways elbow hinge.
            axis=rest[names.index(side+'Arm')-1][:,0]
            upper=upper@Rotation.from_rotvec(axis*np.deg2rad(config['roll']*t)).as_matrix()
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


# Arm swing, elbow flexion, upper/lower spread, thigh swing, knee flexion,
# leg spread and foot angle (degrees). Signature actions use individual arcs.
COMMON={
 'walk':dict(girdle=[1,-4,2,6],lean=5,turn=-10,look=14,
             L=[19,17,2,-10,-25,17,-2,-5],R=[-14,29,0,-15,19,15,-2,29]),
 'brace':dict(girdle=[4,9,4,9],lean=20,turn=0,look=0,
              L=[-35,50,5,-29,-42,61,8,0],R=[-35,50,5,-29,-42,61,8,0]),
 'wave':dict(girdle=[9,7,0,-1],lean=2,turn=8,look=-12,
             L=[-46,85,15,-10,-6,11,2,0],R=[9,21,-2,-7,-6,11,2,0])}
SPECIAL={
 'detective':dict(girdle=[-1,-5,3,7],lean=10,turn=-8,look=8,
                  L=[20,9,-4,-8,-72,77,-1,0],R=[-9,51,0,-22,0,2,0,0]),
 'hale':dict(girdle=[2,5,2,5],lean=4,turn=0,look=0,
             L=[-14,58,4,-38,-5,8,0,0],R=[-14,58,4,-38,-5,8,0,0]),
 'quer':dict(girdle=[1,-6,2,6],lean=6,turn=-8,look=10,
             L=[29,11,-3,-9,-29,13,-3,-9],R=[4,72,3,-23,17,20,-2,24]),
 'lucian':dict(girdle=[0,-2,4,9],lean=0,turn=3,look=-10,
               L=[2,6,-2,-8,-2,4,1,0],roll=78,R=[-19,95,3,-15,-2,4,1,0])}
STEPS=16

def pivots(before,after,anchors):
    """Local regularised affine maps of bone origins through the A-pose fit."""
    distances,ids=cKDTree(before).query(anchors,k=96)
    fitted=[]
    for center,d,idx in zip(anchors,distances,ids):
        h=max(.004,d[-1]*.52)
        w=np.exp(-.5*(d/h)**2)
        w/=w.sum()
        a,b=before[idx],after[idx]
        u,v=w@a,w@b
        # Interior centres are underdetermined in the surface-normal
        # direction. Regularise that component toward translation.
        x=a-u
        linear=np.linalg.solve(x.T@(x*w[:,None])+np.eye(3)*h*h*.09,
                               x.T@((b-v-x)*w[:,None]))
        fitted.append(v+(center-u)@(np.eye(3)+linear))
    return np.array(fitted)

def retarget(world,p,parents):
    """Carry the identity-specific FK translation through the hierarchy.
    Preserve the procedural transforms, including their local translations.
    """
    rotation=world[:,:,:3,:3]@world[:1,:,:3,:3].swapaxes(-2,-1)
    pos=world[:,:,:3,3]
    offset=p-pos[0]
    fitted=world.copy()
    shift=np.empty_like(pos)
    for i,parent in enumerate(parents):
        assert parent<i
        shift[:,i]=offset[i] if parent<0 else (
            shift[:,parent]+rotation[:,parent]@(offset[i]-offset[parent]))
    fitted[:,:,:3,3]+=shift
    return fitted

def bake(calibrated=False):
    from anatomy_fit import apply, params
    fit=json.loads(params.read_text()) if calibrated else {}
    torch.set_num_threads(4)
    torch.set_grad_enabled(False)
    m=SOMALayer(data_root=str(lab/'assets'),identity_model_type='soma',
                mode='torch',device='cpu',lod='mid').eval()
    s=source()
    names=list(m.public_joint_names)
    assert names==list(s['joints'])
    rig=m.batched_skinning
    weights=s['weights'].astype(float)
    assert np.array_equal(rig.skinning_weights.numpy(),s['weights'])
    assert list(m.rig_data['joint_names'])==list(s['bones'])
    parents=np.array(rig.joint_parent_ids,dtype=int)
    parents[0]=-1
    assert np.array_equal(parents,s['parents'])
    cast=json.loads((OUT/'atlas.js').read_text('utf8').split('=',1)[1])
    bodies=np.load(WORK/'fitted_A.npz')
    for info in cast[:4]:
        key=info['key']
        actions={**COMMON,'signature':SPECIAL[key]}
        i=list(s['cast']).index(key)
        m.prepare_identity(torch.from_numpy(s['beta'][i:i+1].copy()))
        rest=posture(info,names)
        batch=torch.from_numpy(np.stack([rest]+[
            local_pose(names,rest,cfg,f/STEPS) for cfg in actions.values()
            for f in range(1,STEPS+1)]))
        # The public pose only exposes 78 transforms. Capture exactly the
        # expanded input of the native skinning operation, twists included.
        with patch.object(rig,'linear_blend_skinning',wraps=rig.linear_blend_skinning) as call:
            native=m.pose(batch,pose2rot=False,apply_correctives=True)
            world=call.call_args.args[0].numpy().astype(float)
        assert world.shape==(len(batch),110,4,4)
        inv=rig.inverse_bind_transform.numpy().reshape(-1,110,4,4)[0].astype(float)
        bind=rig.bind_shapes.numpy().astype(float)
        delta=bind-bind[:1]
        origin=native.vertices[0].numpy().astype(float)
        expected=(origin-[0,origin[:,1].min(),0])*1000
        np.testing.assert_allclose(expected,s['v'][i],atol=.01)
        target=apply(bodies[key],fit[key]) if calibrated else bodies[key].astype(float)
        fitted=target@C.T
        centers=pivots(origin,fitted,world[0,:,:3,3])
        centers[0]=centers[1]
        # Native vertices are hip-relative. Unskin in the same frame.
        shift=centers[1]-world[0,1,:3,3]
        fitted-=shift
        centers-=shift
        adapted=retarget(world,centers,parents)
        # Align the fitted bind transforms with the new pivot locations.
        # Invert the *blended* reference affine per vertex so the sculpt is
        # recovered exactly at t=0, even inside multi-influence regions.
        invfit=np.linalg.inv(adapted[0])@world[0]@inv
        reference=adapted[0]@invfit
        affine=(weights@reference.reshape(110,16)).reshape(-1,4,4)
        rest_fit=np.linalg.solve(affine[:,:3,:3],(fitted-affine[:,:3,3])[...,None])[...,0]
        assert np.max(np.linalg.cond(affine[:,:3,:3]))<40
        vertices=rig.linear_blend_skinning(torch.from_numpy(adapted).float(),
            bind_shapes=torch.from_numpy(rest_fit[None]+delta).float(),
            inverse_bind_transform=torch.from_numpy(invfit).float()).numpy()@C
        vertices+=shift@C
        adapted[:,:,:3,3]+=shift
        np.testing.assert_allclose(vertices[0],target,atol=2e-6)
        # The only floor adjustment is a rigid root translation. This
        # leaves all relative positions and segment lengths unchanged.
        base_height=0. if calibrated else bodies[key][:,2].min()
        ground=base_height-vertices[:,:,2].min(1)
        vertices[:,:,2]+=ground[:,None]
        adapted[:,:,1,3]+=ground[:,None]
        head=list(s['bones']).index('Head')
        head_motion=adapted[:,head]@np.linalg.inv(adapted[0,head])
        if calibrated:
            # Rigid accessories still originate in the clothed rest frame.
            head_motion[:,:3,3]+=head_motion[:,:3,:3]@np.array([0.,ground[0],0.])
        skin=adapted@invfit
        print(key,'bind error mm',round(np.max(np.abs(vertices[0]-target-[0.,0.,ground[0]]))*1000,6),
              'range',vertices.min((0,1)).round(3),vertices.max((0,1)).round(3),flush=True)
        np.savez(WORK/(('bare_' if calibrated else 'rig_')+key+'.npz'),points=vertices.astype('f'),
                 native=native.vertices.numpy()@C,bind=rest_fit.astype('f'),skin=skin,delta=delta,head=head_motion,
                 joints=adapted[:,:,:3,3]@C,actions=list(actions),steps=STEPS)

if __name__=='__main__':
    bake()
    # Regenerate measurements separately before baking the bare variant.
