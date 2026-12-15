"""One continuous SOMA-X mesh from crown to toes; outfit visibility is per face."""
from math import sin,cos,radians
import numpy as np
from pathlib import Path
import json
from tailor import SIDES,TAU,material,power
from soma_fit import Body,smooth
from soma_face import join,marks,MARKS,REG
from mesh_check import inspect


def classify(c,b):
    f=b.f
    x,y,d=b.verts[f].mean(axis=1).T
    head=b.head[f].sum(1)>=2
    ear=b.ear[f].sum(1)>=2
    core=b.cranium[f].sum(1)>=3
    ear&=~core
    hands=b.hand[f].mean(1)>.42
    arm=b.w[f].mean(1)>.25
    leg=b.leg[f].mean(1)>.22
    toes=b.foot[f].mean(1)>.4
    eyes=b.sock[f].all(1)
    neck=(~head)&(y<c.s-20)&(abs(x)<c.neck+14)
    # Only the coverage sets change. These are material islands on a
    # single closed mesh, including the face, eyelids and original neck.
    sets=np.full(len(f),8,np.int32)
    for bit in [1,2,4]:
        cuff=c.wr-18
        if c.key=='hale':
            cuff=c.e-9 if bit==1 else c.s-25
        if c.key=='porter':
            cuff=272 if bit==1 else 225
        if c.key=='elder':
            cuff=363
        if bit==4:
            cuff=c.s-24 if c.solid else c.s+31
            if c.key=='elder':
                cuff=c.wr-14
        # The old horizontal cut left the entire trapezius poking
        # through fitted collars. Retain the native throat inside each
        # neckline, with a hidden margin under the edge of the fabric.
        throat=neck&(abs(x)<c.neck+7)&(y<c.s-24-14*(d<0))
        # At the short sleeve the arm and rib cage share an axillary
        # fold. Expose the biceps, keeping the trunk side under the tee.
        bare=arm
        if bit==4 and not c.solid:bare=b.w[f].mean(1)>.72
        visible=head|throat|hands|(bare&(y>cuff))
        if c.key=='hale' and bit==1:
            visible|=(y<c.s+7)&(abs(x)<51)&(d>-10)
        if (c.solid and bit==4) or (c.key=='hale' and bit==2):
            visible|=(y<c.s+64)&(abs(x)>c.shoulder[0]-48)
            visible|=(y<c.s-2)
        if bit==4:
            visible|=(leg&(y>c.k-29))|toes
        sets[visible]|=bit
    attributes=[]
    slot=np.full(len(f),-1,dtype=np.int32)
    def apply(mask,piece,kind,hexcode):
        for flag in np.unique(sets[mask]):
            subset=mask&(sets==flag)
            states=''.join(str(j+1) for j in range(4) if flag&(1<<j))
            index=len(attributes)
            attributes.append((states,hexcode,piece,kind))
            slot[subset]=index
    principal=c.key in MARKS
    shade={'detective':'edbb8b','hale':'e1a26d','quer':'f4bc8f','lucian':'ecc193'}.get(c.key,c.skin)
    apply(head&~ear,'head','portrait' if principal else 'face',shade)
    apply(ear,'head','helix' if principal else 'ear',shade)
    apply(neck,'neck','throat' if principal else 'skin',shade)
    apply(hands,'hands','skin',shade)
    apply(arm&~hands&~neck,'limbs','skin',shade)
    apply(leg&~toes,'limbs','skin',shade)
    apply(toes,'feet','skin',shade)
    apply(slot<0,'anatomy','skin',shade)
    b.skin_slots=attributes
    b.assign=slot
    b.visible=sets
    b.globe=eyes
    b.face_mask=head
    b.ear_mask=ear
    return slot


def uv(c,b):
    """Generate rest-pose UVs at face corners. Keep source UVs separately."""
    m=b.object.data
    original=m.uv_layers.new(name='SOMA')
    source=b.data['st'][b.data['uvIndex'].reshape(-1)].astype('f')
    original.data.foreach_set('uv',source.ravel())
    layer=m.uv_layers.new(name='Pigment')
    m.uv_layers.active_index=1
    layer.active_render=True
    uvs=np.empty((len(b.f),4,2),dtype='f')
    x,y,d=b.local.T
    f=b.f
    mean=b.local[f].mean(1)
    # Undrawn regions take their colour from the skin material. No repeated
    # lips on the nape, nose on the sole or neck hatch on the ear.
    uvs[:,:,0]=.0625
    uvs[:,:,1]=.10
    def paint(mask,u,v):
        uvs[mask,:,0]=u[f[mask]]
        uvs[mask,:,1]=v[f[mask]]
    def tile(mask,index,u,v):
        paint(mask,((index%8)+.016+.968*np.clip(u,0,1))/8,
              ((index//8)+.008+.984*np.clip(v,0,1))/5)
    h=c.face_height
    front=b.face_mask&~b.ear_mask&(mean[:,2]>.138)
    if c.key in MARKS:
        # Use the head island of SOMA's own UV unwrapping. Bag faces lie
        # on the second tile. Their colour is neutral, away from the lips.
        st=source.reshape(-1,4,2).copy()
        st[:,:,1]=1-st[:,:,1]
        tile0=(st[:,:,0].max(1)<1)&(st[:,:,0].min(1)>=0)
        uvs[tile0]=st[tile0]
        uvs[~tile0]=[.5,.215]
        ids=np.unique(f[tile0])
        tiny=np.zeros(len(b.local),int)
        tiny[ids]=np.arange(len(ids))
        root=Path(__file__).resolve().parents[2]/'artifacts/figure_fit'
        data=dict(key=c.key,vertices=b.local[ids].round(6).tolist(),
            uv=st[tile0].round(6).tolist(),faces=tiny[f[tile0]].tolist(),
            ear=b.ear[ids].astype(int).tolist(),auricle=b.auricle[ids].round(4).tolist(),
            camera=REG[c.key]['views'][0]['camera'],
            marks=REG[c.key]['views'][0]['marks'],target=c.face_marks.tolist(),
            side=REG[c.key]['views'][2]['camera'],rear=REG[c.key]['views'][4]['camera'],
            eye=b.local[[5032,5138]].mean(0).tolist())
        (root/(c.key+'.face.json')).write_text(json.dumps(data,separators=(',',':')),'utf8')
        # Only portrait materials read the facial atlas. Bare skin uses
        # neutral paper or its own forearm and hand strokes. Never sample
        # the adjacent sleeve ink with the SOMA-X shoulder coordinates.
        skin=np.array([s[-1]=='skin' for s in b.skin_slots])[b.assign]
        uvs[skin]=[.0625,.10]
        vx,vy,vd=b.verts.T
        elbow=np.array(c.armcurve(1))
        reach=abs(vx)-np.interp(vy,elbow[:,0],elbow[:,1])
        front_arm=skin&(b.w[f].mean(1)>.64)&(b.verts[f,2].mean(1)>0)
        palm=b.hand[f].mean(1)>.42
        tile(front_arm&~palm,29,.5+reach/(2*c.bicep),(vy-c.s)/(c.wr-c.s))
        tile(front_arm&palm,30,.49+reach/54,(vy-c.wr)/74)
    else:
        index={'conductor':34,'elder':35,'porter':33}.get(c.key,32)
        tile(front,index,.5+x*h/(c.head*2.1),(y-c.face_marks[1])/(1-c.face_marks[1]))
    uvs[:,:,1]=1-uvs[:,:,1]
    assert np.isfinite(uvs).all()
    layer.data.foreach_set('uv',uvs.ravel())


def normals(c):
    b=c.body
    mesh=b.object.data
    raw=np.empty((len(mesh.vertices),3),np.float32)
    mesh.vertices.foreach_get('normal',raw.ravel())
    x,y,d=b.local.T
    ellipsoid=np.column_stack((x/.33,-(d+.025)/.435,(.49-y)/.59))
    ellipsoid/=np.maximum(1e-6,np.linalg.norm(ellipsoid,axis=1)[:,None])
    mask=b.head&~b.ear
    raw[mask]=ellipsoid[mask]
    mesh.normals_split_custom_set_from_vertices(raw.tolist())


def glasses(c):
    b=c.body
    x,y,d=b.local.T
    z=c.portrait_eye
    h=c.face_height
    mask=(abs(x)<.036)&(abs(y-c.face_marks[1])<.033)
    bridge=d[mask].max()+.021
    c.show('1234','Spectacles')
    inspector=c.key=='detective'
    # Pitch the pair as one rigid plane around the horizontal eye line.
    # In drawing coordinates +y is down, +depth points away from the face.
    if inspector:
        mm=.001/c.scale
        tilt=radians(7)
        def frame(x,drop,inset=0.):
            return (x,z+drop*cos(tilt),(85.5-inset)*mm-drop*sin(tilt))
        for s in SIDES:
            rim=[]
            for j in range(49):
                a=TAU*j/48
                u=.148+.101*power(cos(a),.84)*(1-.07*sin(a))
                v=.028+.074*power(sin(a),.91)-.006*cos(a)-.003*cos(2*a)
                rim.append(frame(s*h*u,h*v))
            c.line('Lens rim','563d30',rim,1.30*mm,n=7,sub=1)
            temple=[rim[0],(s*.297*h,z-.72,78*mm),
                    (s*63*mm,z-6.1*mm,20*mm),
                    (s*67.4*mm,z-8.2*mm,-3*mm),(s*66*mm,z-3.4*mm,-14*mm)]
            c.line('Temple','503225',temple,1.36*mm,n=7)
        # Join at the inner rims and recess the crest towards the nasal root.
        c.line('Bridge','412a20',[frame(-8.7*mm,4.5*mm),
                frame(0,1.6*mm,1.2),frame(8.7*mm,4.5*mm)],1.52*mm)
        return
    rx=.112
    for s in SIDES:
        rim=[]
        for j in range(49):
            a=TAU*j/48
            u=.148+rx*power(cos(a),.78)*(1-.07*sin(a))
            v=.011+.075*power(sin(a),.82)-.008*cos(a)
            rim.append((s*h*u,z+h*v,c.shift+h*(bridge-u*.121+.19*v)))
        c.line('Lens rim','422f23',rim,.43,n=7,sub=1)
        c.line('Temple','503225',[rim[0],(s*.297*h,z-.72,c.shift+(bridge-.072)*h),
                (s*.331*h,z-1.52,c.shift+.068*h),
                (s*.339*h,z-1.76,c.shift-.085*h),(s*.332*h,z+.46,c.shift-.14*h)],.58,n=7)
    c.line('Bridge','412a20',[(-.045*h,z+.2,c.shift+h*(bridge-.006)),(0,z-.99,c.shift+h*(bridge+.004)),
                                (.045*h,z+.2,c.shift+h*(bridge-.006))],.68)


def assemble(c):
    marks(c)
    b=c.body=join(Body(c))
    c.show('4','SOMA-X')
    ob=b.object=c.mesh('SOMA-X',c.skin,b.verts,b.f.tolist())
    ob['anatomy']=True
    ob['article']='anatomy'
    ob['ink']='skin'
    ob['identity']=[float(v) for v in b.data['beta'][b.index]]
    ob['source']='NVIDIA SOMA-X Mid / modified rest shape, original faces and skin weights'
    from finishing import weights
    weights(b)
    b.stats=inspect(ob.data)
    assert np.array_equal(b.f,np.asarray([p.vertices[:] for p in ob.data.polygons]))
    print('Native',c.key,b.stats)
    for label in ('selfIntersections','nonManifold','badWinding','degenerate','nonQuads','invertedEdges'):
        assert b.stats[label]==0,(c.key,label,b.stats[label])
    slots=classify(c,b)
    ob.data.materials.clear()
    for _,color,piece,kind in b.skin_slots:
        ob.data.materials.append(material(color))
    ob.data.polygons.foreach_set('material_index',slots)
    uv(c,b)
    if c.key in ('detective','official'):
        glasses(c)
    if c.key in MARKS:
        from orbit import build as eyes
        eyes(c)
        from hair_shell import lay_fringe
        lay_fringe(c,c.top,c.portrait_chin,c.section_rows.tolist())
    else:
        from coiffure import style_hair
        style_hair(c,c.section_rows.tolist())
