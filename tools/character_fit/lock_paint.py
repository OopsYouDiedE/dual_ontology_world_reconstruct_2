"""Sample each curved UV strip from its own visible area on the reference."""
import bpy
import numpy as np

W, H, PAD = 96, 384, 5
COLS, ROWS = 16, 9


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
    x0,y0,step=(913,235,.549) if actor=="quer" else (936,227,.524)
    def clean(color):
        # Feather bright paper, skin and red ribbon out of the sample.
        r,g,b=np.moveaxis(color,-1,0)
        weight=np.clip(np.minimum.reduce([(.84-r)*3.9,(.57-g)*6,
                                          (g*2.1+.06-r)*7]),0,1)[...,None]
        weight=weight*weight*(3-2*weight)
        return np.array([.203,.148,.135])*(1-weight)+color*weight
    # Blend rear and profile paint on the cap. Side-only projection would
    # compress the temple into horizontal bands when viewed from behind.
    angle=np.linspace(-np.pi,np.pi,COLS*W)[None,:]
    heights=np.arange(H)[:,None]*.64-162*.64
    radius=np.sqrt(np.clip(1-((heights-16)/102)**2,0,1))
    width=radius*69*np.sin(angle)
    depth=radius*86*np.cos(angle)
    rx,ry,rs=(325,873,.549) if actor=="quer" else (332,854,.508)
    rear=clean(rgb[(ry-heights*.78/rs).astype(int),(rx-width/rs).astype(int)])
    side=clean(rgb[(y0-heights*.78/step).astype(int),(x0+depth*.84/step).astype(int)])
    blend=np.clip((np.cos(angle)-.32)*2.3,0,1)[...,None]
    atlas[-H:,:,:3]=(.93*(rear*blend+side*(1-blend)))
    u=np.linspace(0,1,W-2*PAD)
    t=np.linspace(0,1,H-2*PAD)
    for index,(path,flags,fine) in enumerate(cards):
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
        if fine:
            color=np.minimum(color,[.50,.34,.24])
        edge=(np.sin(np.pi*u)**.42)*.135+.865
        tile=np.pad(color*edge[None,:,None],((PAD,PAD),(PAD,PAD),(0,0)),mode='edge')
        x0,y0=index%COLS*W,index//COLS*H
        atlas[y0:y0+H,x0:x0+W,:3]=tile
    image=bpy.data.images.new(actor+"Rails",width=W*COLS,height=H*ROWS,alpha=False)
    image.pixels.foreach_set(atlas.ravel())
    image.pack()
    mat=bpy.data.materials.new("PaintRails")
    mat.use_nodes=True
    mat.use_backface_culling=False
    nodes=mat.node_tree.nodes
    bsdf=nodes.get("Principled BSDF")
    tex=nodes.new("ShaderNodeTexImage")
    tex.image=image
    mat.node_tree.links.new(tex.outputs["Color"],bsdf.inputs["Base Color"])
    bpy.data.images.remove(src)
    return mat
