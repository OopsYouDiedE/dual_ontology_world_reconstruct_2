"""Fitting allowances, Blender handles and a compact local viewer stream.

Blender is the editable master. The browser payload contains measured positions
and normals and the two optional fit deltas, never the source plate as a texture.
"""
from pathlib import Path
import struct
import base64
import gzip
import json
from math import sin, cos, exp
import bpy
from mathutils import Vector
import numpy as np

from tailor import SIDES
from pigment import coordinates


def clamp(u):
    return min(1., max(0., u))


def smooth(t):
    u=clamp(t)
    return u*u*(3-2*u)


def allowance(c,part,point):
    """Static pattern tests relative to the anchor line, in drawing pixels."""
    x,y,z=point
    side=1 if x>=0 else -1
    dx=dy=dz=0.
    ax=ay=az=0.
    if part in ('Overcoat','Cutaway skirt','Topcoat','Centre front','Back seam','Vent facing',
                'Box pleats','Underpleat','Split leg','Robe',
                'Stripe','Overlapping edge','Happi','Tunic hem','Uniform','Duty tunic','Jacket'):
        q=smooth((y-c.waist)/max(20,c.hem-c.waist))
        dx=.145*q*x
        dz=.13*q*z
        dy=-4*q
        # A leg on character left presses the front of the garment.
        contact=smooth((y-c.waist)/max(30,min(c.k,c.hem)-c.waist))
        local=exp(-((x-c.knee[0])/72)**2)*smooth((z+18)/55)*contact
        ay=-26*local
        az=44*local
        ax=7*local
    elif part in ('Pressed trousers','Pinstripe','Turnup','Puttee','Training shorts'):
        q=smooth((y-c.p-10)/86)
        mid=c.knee[0]+(c.ankle[0]-c.knee[0])*clamp((y-c.k)/(c.a-c.k))
        dx=(x-mid*side)*q*.11
        dz=z*q*.09
        if x>0:
            q=smooth((y-c.p)/70)*exp(-((y-c.k-10*sin(x*.04))/46)**2)
            az=q*(10*smooth(z/30)+7*sin((y-c.k)*.17+x*.034))
            ay=-4*q
    elif part in ('Sleeve','Cuff','Wide work sleeve','Canvas return','Rolled jacket sleeve',
                  'Rolled lining','Rolled undershirt sleeve','Tee sleeve','Cotton sleeve','Kimono sleeve'):
        q=smooth((y-c.s)/47)*(1-smooth((y-c.wr+35)/36))
        dx=(x-side*c.elbow[0])*.052*q
        dz=z*.145*q
        if x>0:
            q=exp(-((y-c.e-8*sin(x*.06))/44)**2)
            az=5.5*q*sin((y-c.e)*.19+x*.071)
            ay=-6*q
    elif part in ('Mantle','Gold braid 1','Gold braid 2','Tassel'):
        t=smooth((y-c.s)/65)
        dx=x*.065*t
        dz=z*.08*t
        local=t*smooth((x+10)/82)
        ax=13*local
        ay=-(y-c.s)*.24*local
    elif part.startswith('Scarf tail') or part=='Tied towel':
        t=smooth((y-(154 if part.startswith('Scarf') else 369))/111)
        dz=-z*.14*t
        dx=x*.08*t
        ax=14*t
        ay=-29*t
        az=-21*t if part.startswith('Scarf') else 16*t
    return Vector((dx,-dz,-dy))*c.scale,Vector((ax,-az,-ay))*c.scale


def controls(c):
    """Use keyed custom properties so Blender users can scrub all pieces together."""
    obj=bpy.data.objects.new(c.key+' | Fit',None)
    c.collection.objects.link(obj)
    obj.empty_display_type='CIRCLE'
    obj.empty_display_size=.29
    obj.rotation_euler.x=0
    for prop,description in [('Ease','Extra hem/sleeve allowance'),('Press','Local left pressure sample')]:
        obj[prop]=0.
        obj.id_properties_ui(prop).update(min=0.,max=1.,description=description)
    c.handle=obj
    for ob in c.parts:
        ob.parent=obj
        part=ob['panel']
        if ob['fit_states']=='4':
            continue
        diffs=[allowance(c,part,(v.co.x/c.scale,c.foot-v.co.z/c.scale,-v.co.y/c.scale)) for v in ob.data.vertices]
        if ob in getattr(c,'sewn',{}):
            for j,arm in enumerate(c.sewn[ob]):
                if not arm:continue
                co=ob.data.vertices[j].co/c.scale
                sleeve=allowance(c,'Sleeve',(co.x,c.foot-co.z,-co.y))
                diffs[j]=tuple(base.lerp(offset,abs(arm)) for base,offset in zip(diffs[j],sleeve))
        for index,prop in enumerate(('Ease','Press')):
            if not any(d[index].length>.00001 for d in diffs):
                continue
            if ob.data.shape_keys is None:
                ob.shape_key_add(name='Basis')
            key=ob.shape_key_add(name=prop)
            for v,d in zip(key.data,diffs):
                v.co+=d[index]
            var=key.driver_add('value').driver
            var.type='AVERAGE'
            target=var.variables.new()
            target.name='amount'
            target.type='SINGLE_PROP'
            target.targets[0].id=obj
            target.targets[0].data_path='["'+prop+'"]'
    return obj


def landmarks(c):
    """Scene helpers, deliberately independent of the gameplay skeleton."""
    col=bpy.data.collections.new(c.key+' | alignment')
    c.collection.children.link(col)
    col['fit_states']='1234'
    pts={'Crown':(0,c.top,0),'Chin':(0,getattr(c,'portrait_chin',c.chin),31),
         'Pelvis':(0,c.p,-4),'Sternum':(0,c.s,2)}
    if hasattr(c,'portrait_chin'):
        pts['Scalp']=(0,c.portrait_top,c.shift)
        pts['Eye']=(0,c.portrait_eye,c.shift)
        pts['Chin']=(0,c.portrait_chin,c.shift)
    for side in SIDES:
        suffix='.L' if side==1 else '.R'
        for name,row in zip(('Shoulder','Elbow','Wrist'),c.armcurve(side)):
            y,x,d=row
            pts[name+suffix]=(x,y,d)
        for name,row in zip(('Hip','Knee','Ankle'),c.legcurve(side)):
            y,x,d=row
            pts[name+suffix]=(x,y,d)
        pts['Palm'+suffix]=(side*(c.wrist[0]+6),c.wr+24,11)
        pts['Toe'+suffix]=(side*(c.ankle[0]+12),c.foot,75)
    for name,v in pts.items():
        marker=bpy.data.objects.new(c.key+' | '+name,None)
        marker.empty_display_type='SPHERE'
        marker.empty_display_size=.011
        marker.location=c.point(v)
        marker.parent=c.handle
        marker.show_in_front=True
        marker.hide_render=True
        col.objects.link(marker)
    return {name:[round(x,6) for x in c.point(p)] for name,p in pts.items()}


def surface(c,ob):
    """Preserve split UVs at island boundaries when converting loops to vertices."""
    me=ob.data
    me.calc_loop_triangles()
    n=len(me.vertices)
    pos=np.empty((n,3),np.float32)
    normal=np.empty_like(pos)
    me.vertices.foreach_get('co',pos.ravel())
    me.vertices.foreach_get('normal',normal.ravel())
    # Preserve actual surface normals for unpainted structural proofs.
    tris=np.empty((len(me.loop_triangles),3),np.int32)
    me.loop_triangles.foreach_get('loops',tris.ravel())
    col=np.empty(len(me.loops),np.int32)
    me.loops.foreach_get('vertex_index',col)
    uv=np.empty((len(me.loops),2),np.float32)
    me.uv_layers['Pigment'].data.foreach_get('uv',uv.ravel())
    uv[:,1]=1-uv[:,1]
    uv=np.rint(65535*uv).astype('<u2')
    code=(col.astype('int64')<<32)+(uv[:,0].astype('int64')<<16)+uv[:,1]
    _,first,lookup=np.unique(code,return_index=True,return_inverse=True)
    indices=col[first]
    slots=np.empty(len(tris),np.int32)
    me.loop_triangles.foreach_get('material_index',slots)
    deltas=[]
    for key in ('Ease','Press'):
        delta=np.zeros_like(pos)
        if me.shape_keys and key in me.shape_keys.key_blocks:
            me.shape_keys.key_blocks[key].data.foreach_get('co',delta.ravel())
            delta-=pos
        deltas.append(delta)
    # Preserve only true polygon edges. Blender loop triangulation introduces
    # diagonals which are NOT SOMA-X edges.
    starts=np.empty(len(me.polygons),np.int32)
    me.polygons.foreach_get('loop_start',starts)
    spans=np.diff(np.r_[starts,len(col)])
    end=np.repeat(starts+spans-1,spans)
    nextloop=np.where(np.arange(len(col))==end,np.repeat(starts,spans),np.arange(len(col))+1)
    adj=np.roll(tris,-1,axis=1)
    sides=(nextloop[tris]==adj)|(nextloop[adj]==tris)
    bits=(sides@[1,2,4]).astype('u1')
    if ob.get('stitch_count'):
        # High three bits refer to stitches on original polygon edges.
        seam=np.asarray([e.use_seam for e in me.edges])
        ei=np.empty(len(me.loops),np.int32)
        me.loops.foreach_get('edge_index',ei)
        marked=sides & seam[ei[np.where(nextloop[tris]==adj,tris,adj)]]
        bits|=(marked@[8,16,32]).astype('u1')
    posed=pos.copy()
    if me.shape_keys and 'Gesture' in me.shape_keys.key_blocks:
        me.shape_keys.key_blocks['Gesture'].data.foreach_get('co',posed.ravel())
    # The UV sort also groups consecutive copies of the same mesh point.
    # Retain that relationship for computing normals on the deformed mesh.
    dup=np.flatnonzero(indices[1:]==indices[:-1])+1
    wear=pos.copy()
    if me.shape_keys and 'Dress' in me.shape_keys.key_blocks:
        me.shape_keys.key_blocks['Dress'].data.foreach_get('co',wear.ravel())
    return pos[indices],normal[indices],lookup[tris],slots,[d[indices] for d in deltas],uv[first],bits,posed[indices],dup,wear[indices]


def pack(c,path,points):
    """Flat typed arrays. Quantization is at 0.1 mm for xyz and both fit deltas."""
    batches={}
    index_list={}
    edge_list={}
    gestured=[]
    dressing=[]
    positions=[]
    directions=[]
    texcoords=[]
    morphs=[[],[]]
    copies=[]
    start=0
    for ob in c.parts:
        pos,norm,tris,slots,diff,uv,bits,posed,dup,wear=surface(c,ob)
        dressing.append(wear)
        copies.extend((dup+start).tolist())
        gestured.append(posed)
        assert np.isfinite(pos).all() and np.isfinite(norm).all()
        positions.append(pos)
        directions.append(norm)
        texcoords.append(uv)
        for i in range(2):
            morphs[i].append(diff[i])
        for i,slot in enumerate(ob.data.materials):
            attrib=c.body.skin_slots[i] if ob.get('anatomy') else (ob['fit_states'],slot.name[:6],ob['article'],ob['ink'])
            if attrib not in index_list:
                index_list[attrib]=[]
            index_list[attrib].append(tris[slots==i]+start)
            edge_list.setdefault(attrib,[]).append(bits[slots==i])
        start+=len(pos)
    pos=np.concatenate(positions)
    normals=np.concatenate(directions)
    indices=[]
    offset=0
    for (vis,color,piece,ink),parts in index_list.items():
        idx=np.concatenate(parts).ravel()
        if not len(idx):
            continue
        batches[str(offset)]=[vis,color,len(idx),piece,ink]
        indices.append(idx)
        offset+=len(idx)
    tris=np.concatenate(indices).astype('<u4')
    assert tris.max()<len(pos)
    def shorts(a):
        q=np.rint(10000*a)
        assert np.abs(q).max()<32767
        return q.astype('<i2').tobytes()
    header={'key':c.key,'count':len(pos),'batches':batches,'points':points,'uv':True}
    header['topology']=c.body.stats
    header['uvCopies']=copies
    if hasattr(c,'finished'): header['sections']=c.finished
    if hasattr(c,'orbits'): header['orbits']=c.orbits
    header['edgeCount']=len(tris)//3
    edges=np.concatenate([x for group in edge_list.values() for x in group])
    assert len(edges)==header['edgeCount']
    extension=edges.tobytes()
    if hasattr(c,'gesture'):
        header['gesture']=c.gesture.report
        extension+=shorts(np.concatenate(gestured)-pos)
    if getattr(c,'dress_modes',None):
        header['dress']=c.dress_modes
        extension+=shorts(np.concatenate(dressing)-pos)
    if hasattr(c,'portrait_chin'):
        header['egg']=[*c.point((0,(c.portrait_top+c.portrait_chin)*.5,c.shift-3)),
                       c.portrait_width*c.scale,39*c.scale,.6*c.h*c.scale]
    meta=json.dumps(header,separators=(',',':')).encode()
    body=(struct.pack('<I',len(meta))+meta+shorts(pos)+shorts(np.concatenate(morphs[0]))+
          shorts(np.concatenate(morphs[1]))+np.rint(normals*127).astype('i1').tobytes()+
          np.concatenate(texcoords).tobytes()+tris.tobytes()+extension)
    data=base64.b64encode(gzip.compress(body,compresslevel=6,mtime=0)).decode()
    path.write_text('readFit("'+c.key+'","'+data+'")\n',encoding='ascii')
    return len(pos),len(tris)//3


def verify_keys(c):
    """Test actual driver evaluation on a positive and zero input."""
    tests=[]
    for prop in (('Ease','Press','Gesture') if hasattr(c,'gesture') else ('Ease','Press')):
        driven=[ob for ob in c.parts if ob.data.shape_keys and prop in ob.data.shape_keys.key_blocks]
        assert driven, (c.key,prop)
        for value in (0.,.5,1.,0.):
            c.handle[prop]=value
            c.handle.update_tag()
            bpy.context.view_layer.update()
            assert all(abs(ob.data.shape_keys.key_blocks[prop].value-value)<1e-5 for ob in driven)
        tests.append(len(driven))
    return tests
