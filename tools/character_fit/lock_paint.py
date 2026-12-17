"""Bake the painted sweep along the length of a bent hair card in Blender."""
import bpy
import numpy as np


def paint(out, actor):
    source = bpy.data.images.load(str(out.parents[2]/"rendering"/"stepped_alley"/(actor+"_head_hair.png")))
    w,h = source.size
    pixels = np.empty(w*h*4, dtype=np.float32)
    source.pixels.foreach_get(pixels)
    rgb = pixels.reshape(h,w,4)[::-1,:,:3]
    # Follow the interior of the painted lock, away from the paper and eyebrows.
    rail = ([(303,119),(285,91),(254,96),(226,123),(202,159),(175,177),(153,185)]
            if actor=="quer" else
            [(358,123),(334,90),(303,97),(276,116),(252,142),(226,162),(197,173)])
    n=512
    v,u=np.mgrid[:n,:n].astype(np.float32)/(n-1)
    x,y=[np.interp(v[:,0],np.linspace(0,1,len(rail)),axis) for axis in zip(*rail)]
    dx,dy=np.gradient(x),np.gradient(y)
    norm=np.hypot(dx,dy)
    across=(u-.5)*22
    sx=x[:,None]-across*(dy/norm)[:,None]
    sy=y[:,None]+across*(dx/norm)[:,None]
    i,j=sx.astype(int),sy.astype(int)
    a,b=(sx-i)[...,None],(sy-j)[...,None]
    sample=(rgb[j,i]*(1-a)+rgb[j,i+1]*a)*(1-b)+(rgb[j+1,i]*(1-a)+rgb[j+1,i+1]*a)*b
    grain=np.sin(119*u+1.2*np.sin(9*v))+np.cos(273*u+np.sin(17*v))
    color=np.minimum(sample,[.37,.19,.095])*(1+.048*grain[...,None])
    # Keep the near-black shafts cool, reserving copper for the illuminated tips.
    value=color[:,:,0:1]
    color=np.array([.008,.006,.009])+value*np.array([.47,.31,.26])
    color+=np.maximum(value-.115,0)*np.array([.41,.14,.026])
    # Four edge fibres plus soft broken streaks inside the same curved strip.
    mask=np.zeros_like(u)
    for k,(centre,width) in enumerate([(0.066,.006),(.24,.032),(.70,.039),(.925,.0055),
                                       (.31,.006),(.76,.007),(.19,.004),(.95,.0025)]):
        line=centre+.026*np.sin(7*v+k)+.012*np.sin(13*v-k)
        mask=np.maximum(mask,np.clip((width*(.36+.64*np.sin(np.pi*v))-abs(u-line))*n+0.5,0,1))
    # The narrow strip uses a central tapered strand and two hairline splits.
    single=np.maximum.reduce([np.clip((radius-abs(u-centre-amp*np.sin(6*v)))*n+.5,0,1)
                              for centre,radius,amp in [(.5,.16,.054),(.21,.038,.11),(.80,.026,-.09)]])
    result=[]
    for name,alpha in [('Paint',np.ones_like(u)),('Fan',mask),('Silk',single)]:
        image=bpy.data.images.new(actor+name,width=n,height=n,alpha=True)
        image.pixels.foreach_set(np.dstack((color,alpha)).astype(np.float32).ravel())
        image.pack()
        mat=bpy.data.materials.new(name)
        mat.use_nodes=True
        mat.use_backface_culling=False
        nodes=mat.node_tree.nodes
        bsdf=nodes.get("Principled BSDF")
        tex=nodes.new("ShaderNodeTexImage")
        tex.image=image
        mat.node_tree.links.new(tex.outputs["Color"],bsdf.inputs["Base Color"])
        if name!="Paint":
            mat.surface_render_method="DITHERED"
            mat.node_tree.links.new(tex.outputs["Alpha"],bsdf.inputs["Alpha"])
        result.append(mat)
    bpy.data.images.remove(source)
    return result
