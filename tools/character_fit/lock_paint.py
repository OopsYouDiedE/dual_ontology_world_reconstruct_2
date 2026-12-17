"""Bake broad reference pigment, tapered ink and cutout coverage in rail space."""
import bpy
import numpy as np

W, H, PAD = 96, 384, 5
COLS, ROWS = 16, 10


def atlas_uv(index,u,v):
    assert index < COLS*(ROWS-1)
    return ((index%COLS+(PAD+.5+u*(W-1-2*PAD))/W)/COLS,
            (index//COLS+(PAD+.5+v*(H-1-2*PAD))/H)/ROWS)


def scalp_uv(p):
    # Reserve the last atlas row for the scalp, unfolding the back along longitude.
    longitude=np.arctan2(p.x,p.y)
    return (.5+longitude/(2*np.pi),((ROWS-1)*H+162+p.z/.64)/(ROWS*H))


def paint(out,actor,cards):
    src = bpy.data.images.load(str(out.parents[2]/"rendering"/"stepped_alley"/(actor+"_head_hair.png")))
    w,h=src.size
    pixels=np.empty(w*h*4,dtype=np.float32)
    src.pixels.foreach_get(pixels)
    rgb=pixels.reshape(h,w,4)[::-1,:,:3]
    atlas=np.empty((H*ROWS,W*COLS,4),dtype=np.float32)
    atlas[:]=[.166,.120,.117,1]
    # The byte-backed reference and atlas both expose sRGB channel values.
    # Keep the same colour encoding on the cap and strips.
    def clean(color):
        # Feather bright paper, skin and red ribbon out of the sample.
        r,g,b=np.moveaxis(color,-1,0)
        weight=np.clip(np.minimum.reduce([(.84-r)*3.9,(.57-g)*6,
                                          (g*2.1+.06-r)*7]),0,1)[...,None]
        weight=weight*weight*(3-2*weight)
        return np.array([.203,.148,.135])*(1-weight)+color*weight
    # Cap stays flat. Each tile stores pigment and internal ink, never a
    # painted lighting pass. A five-pixel gutter guards the first mip levels.
    atlas[-H:,:,:3]=[.18,.127,.116]
    u=np.linspace(0,1,W-2*PAD)
    t=np.linspace(0,1,H-2*PAD)
    for index,(path,flags,kind,seed,key) in enumerate(cards):
        ax,ay,bx,by,_=[np.interp(t,np.linspace(0,1,len(path)),col)[:,None]
                       for col in zip(*path)]
        # Never borrow another lock or the face behind this one. Transport the
        # nearest visible row along this lock, including at partially hidden edges.
        mask=np.array([flags[min(len(flags)-2,int(v*(len(flags)-1)))] for v in t])
        keep=np.where(mask=="")[0]
        if len(keep):
            nearest=keep[np.argmin(abs(np.arange(len(t))[:,None]-keep),axis=1)]
        else:
            nearest=np.arange(len(t))
        x=ax+(bx-ax)*u
        y=ay+(by-ay)*u
        i,j=x.astype(int),y.astype(int)
        a,b=(x-i)[...,None],(y-j)[...,None]
        sample=(rgb[j,i]*(1-a)+rgb[j,i+1]*a)*(1-b)+(rgb[j+1,i]*(1-a)+rgb[j+1,i+1]*a)*b
        hide=(mask=="*")[:,None] | ((mask=="a")[:,None] & (u<.6)) | ((mask=="b")[:,None] & (u>.4))
        color=clean(sample)
        borrowed=color[nearest]
        # A partially hidden rail has no reliable surface detail of its own.
        # Use the darker base shade here instead of stretching painted highlights.
        masked=np.minimum(borrowed,[.237,.177,.159])
        # Soften the join but keep the inferred segment fully covered.
        strength=hide.astype(float)
        for distance in range(1,10):
            strength[distance:]=np.maximum(strength[distance:],hide[:-distance]*(1-distance/10))
            strength[:-distance]=np.maximum(strength[:-distance],hide[distance:]*(1-distance/10))
        color+=strength[:,:,None]*(masked-color)
        # Low-pass the source over the width and length. Limit residual
        # variation so highlights cannot split at the boundary of two tiles.
        v=t[:,None]
        tone=color[:,:,0]
        for axis,radius in [(1,12),(0,28),(1,9),(0,16)]:
            rows=np.moveaxis(tone,axis,0)
            prefix=np.pad(rows,((radius+1,radius),(0,0)),mode="edge").cumsum(axis=0)
            span=2*radius+1
            tone=np.moveaxis((prefix[span:]-prefix[:-span])/span,0,axis)
        wave=np.sin(v*5+seed)
        edge=np.minimum(u,1-u)
        width=np.hypot(ax-bx,ay-by)
        curve=.42+.17*np.sin(seed)+.065*wave
        glint=np.exp(-((u-curve)/.23)**2)
        base=.88+.32*glint+.68*np.clip(tone-.25,-.15,.21)
        base*=.74+.26*np.clip(edge*6,0,1)
        pigment=base[:,:,None]*np.array([.258,.181,.155])
        # Two tapered strokes follow the strand. Use measured width to
        # avoid turning an already narrow tip into a solid black triangle.
        envelope=np.sin(np.pi*v)**.65
        ink=np.zeros_like(base)
        for xline,weight in [(curve-.18,.92),(.86-.058*wave,.64)]:
            distance=abs(u-xline)*np.maximum(12,width)
            ink=np.maximum(ink,np.clip(weight*envelope*1.1+.36-distance,0,1))
        alpha=np.ones_like(base)
        if kind=="silk":
            # A single fine thread, not an enlarged multi-strand card.
            radius=(.23+.16*envelope)*(1-.84*v**9)
            alpha=np.clip(.5+(radius-abs(u-.5-.075*wave))*17,0,1)
            ink=.32+.54*np.clip(abs(u-.5)*3,0,1)
        elif kind=="veil":
            # Split a narrow filament away from the tapered end.
            span=(.47-.06*wave)*(1-.84*v**4)
            centre=.50+.048*wave
            dist=span-abs(u-centre)
            outside=1 if np.sin(seed)>0 else -1
            strand=centre+outside*(span+.13*envelope)
            split=.047*envelope-abs(u-strand)
            if actor=="detective" and key=="R06":
                # The outer rail seen from the rear crosses the frontal
                # parting. Keep the inner sweep and peel off the upper lip.
                limit=.29+.69*np.clip((v-.33)*3.7,0,1)
                dist=np.minimum(dist,limit-u)
                split=.028*envelope-abs(u-limit-.115*envelope)
                split=np.minimum(split,span+.12-abs(u-centre))
            alpha=np.clip(.5+np.maximum(dist,split)*38,0,1)
            ink=np.maximum(ink,.80*np.clip(1.48-dist*np.maximum(width,12),0,1))
        # Warm tapered dry-brush accents inside the main ink lines.
        if kind!="silk":
            strand=curve+.18+.037*np.cos(8*v+seed)
            pen=np.exp(-((u-strand)*27)**2)*envelope
            pen+=.55*np.exp(-((u-strand+.057)*41)**2)*envelope
            pigment+=pen[...,None]*np.array([.127,.074,.030])
        # Keep low-amplitude brush texture from the drawing. Reject hot
        # spots and dark seams by subtracting the broad wash and clipping.
        detail=np.clip(color[:,:,0]-tone,-.075,.095)
        pigment*=1+1.35*detail[...,None]
        pigment*=1-.48*ink[...,None]
        tile=np.pad(np.dstack((pigment,alpha)),((PAD,PAD),(PAD,PAD),(0,0)),mode='edge')
        x0,y0=index%COLS*W,index//COLS*H
        atlas[y0:y0+H,x0:x0+W]=tile
    image=bpy.data.images.new(actor+"Rails",width=W*COLS,height=H*ROWS,alpha=True)
    image.pixels.foreach_set(atlas.ravel())
    image.pack()
    mats=[]
    for name in ("HairCore","HairSilk"):
        mat=bpy.data.materials.new(name)
        mat.use_nodes=True
        mat.use_backface_culling=False
        nodes=mat.node_tree.nodes
        bsdf=nodes.get("Principled BSDF")
        tex=nodes.new("ShaderNodeTexImage")
        tex.image=image
        mat.node_tree.links.new(tex.outputs["Color"],bsdf.inputs["Base Color"])
        if name=="HairSilk":
            mat.surface_render_method="DITHERED"
            cut=nodes.new("ShaderNodeMath")
            cut.operation="ROUND"
            mat.node_tree.links.new(tex.outputs["Alpha"],cut.inputs[0])
            mat.node_tree.links.new(cut.outputs[0],bsdf.inputs["Alpha"])
        mats.append(mat)
    bpy.data.images.remove(src)
    return mats
