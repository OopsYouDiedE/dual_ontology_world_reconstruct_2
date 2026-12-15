"""Cartilage relief in a fixed anatomical frame on the native ear loops.

The coordinates live on the neutral mesh. Neither the back of the ear nor
the adjacent scalp should inherit the line of the concha from a side view.
"""
import numpy as np
from soma_fit import smooth
from continuity import diffuse


def chart(b):
    ref=b.data['reference'].astype(float)
    # Use the same drawing coordinates at mirrored topology ids.
    ref=ref[np.where(ref[:,0]<0,b.mirror,np.arange(len(ref)))]
    x,h,z=ref.T
    u=.64*(x-75)+.77*(45-z)
    v=1653-h
    d=.77*(x-75)+.64*(z-45)
    # The outer helix rolls back onto itself. Measure distance from the
    # curved outer surface, not just proximity to a bounding rectangle.
    floor=-9.7-.185*v+.068*np.maximum(0,v-35)
    w=smooth((d-floor)/4.5)*smooth((u+4.)/5)*smooth((60.-v)/8)*smooth((v+.2)/5)
    return np.column_stack((u,v,w*b.ear))


def carve(b,q):
    b.auricle=chart(b)
    u,v,w=b.auricle.T
    def oval(x,y,rx,ry,slope=0.):
        return np.exp(-((u-x-slope*(v-y))/rx)**2-((v-y)/ry)**2)
    # Relief in millimetres. The superior and inferior crura divide
    # around the triangular fossa. Keep the thin posterior wall intact.
    ridge=(1.85*oval(20.4,29,3.3,10,.12)+1.47*oval(19,17,3.2,8,.34)
           +1.35*oval(14,20.5,6,2.6,-.18)+1.42*oval(15.2,40,5.5,3.4,-.9))
    fold=(1.18*oval(7.6,17.4,6,2.8,.65)+1.64*oval(2.1,30,3.2,5.8,.16)
          -.86*oval(11.3,31.2,6.7,7.3)-.83*oval(24.9,23.3,2.5,12,.02)
          -.78*oval(14.1,14.8,4.7,3.3))
    size=b.c.face_height*b.mm
    # Only move the anterior sheet, along the normal of the local chart.
    # Relax the *displacement*, never the ear thickness or the earlobe.
    delta=(w*(1.32*ridge+1.12*fold)/size)[:,None]*np.column_stack(
        (.82*np.sign(q[:,0]),np.zeros_like(v),np.full_like(v,.57)))
    # Let the lower lobe hang nearly vertically below the antitragus.
    drop=smooth((v-37)/17)*smooth((61.-v)/6)*smooth((u+5)/10)*b.ear
    delta[:,0]+=np.sign(q[:,0])*drop*.006
    delta[:,1]+=drop*.007
    q+=diffuse(delta,b.f,.28*b.ear,2)
    return q
