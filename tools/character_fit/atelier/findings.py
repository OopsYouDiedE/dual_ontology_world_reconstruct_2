"""Small detachable hardware, embroidery and topstitched placket markers."""
import numpy as np
from body import unit,norm,stack,merge
from net import quads
from lower import legs
from audit import crossing

def vertex_normals(n,x):
    v=np.zeros((n.count,3))
    a,b,c=n.tri.T
    N=np.cross(x[b]-x[a],x[c]-x[a])
    for k in (a,b,c):np.add.at(v,n.group[k],N)
    return unit(v)[n.group]

def button(sc,key,name,p,N,r,col='horn',offset=1.3):
    # Four quads on a separate shallow cap. No alteration to the host grid.
    N=unit(N)
    ax=unit(np.cross(N,[0.,0.,1.]))
    if norm(ax)<.5:ax=np.array([1.,0.,0.])
    ay=unit(np.cross(N,ax))
    phi=(np.arange(8)*.25+.125)*np.pi
    point=p+N*offset
    rim=point+(np.cos(phi)[:,None]*ax+np.sin(phi)[:,None]*ay)*r
    vs=np.vstack([point+N*.28*r,rim])
    tri=np.array([[0,i+1,1+(i+1)%8] for i in range(8)])
    sc.mesh(key,name,vs,tri,col,'button')
    sc.parts[-1]['button_quads']=np.array([[0,j+1,j+2,1+(j+2)%8] for j in (0,2,4,6)])
    return vs,tri

def badge(sc,key,name,P,col='brass',role='trim',sign=1):
    h,w=P.shape[:2]
    t=quads(np.arange(w*h).reshape(h,w))[:,::sign]
    q=t[:,[0,1,2,0,2,3]].reshape(-1,3)
    sc.mesh(key,name,P.reshape(-1,3),q,col,role)

def strip(sc,key,name,p,n,width,col='brass',rise=1.2,closed=False):
    if len(p)<2:return
    q=p+n*rise
    d=unit(np.cross(np.gradient(q,axis=0),n))
    band=stack(-.5,.5)
    badge(sc,key,name,q[:,None,:]+d[:,None,:]*band[:,None]*width,col)

def at_row(n,x,name,i,j):
    p=x[n[name]]
    return p[i,j]

def shirts(sc):
    key='blouse' if sc.body.i==2 else 'shirt'
    n,x=sc.nets[key]
    N=vertex_normals(n,x)
    pressed='袖衩闭合'
    center=n['frontL'][:,0]
    limit=sc.body.waist+15.
    z=x[center,2]
    for index,h in enumerate(np.linspace(z[0]-12.,limit,[6,5,5,6][sc.body.i])):
        i=center[np.argmin(abs(z-h))]
        covered=(sc.body.i==3 and index>=3) or (sc.body.i==2 and index>0)
        button(sc,key,'stud'+str(index),x[i],N[i],4.5 if covered else 6.2,'pewter',.72 if covered else 1.9)
    i=n['standL'][(len(n['standL'])-1)//2,0]
    button(sc,key,'stand stud',x[i],N[i],5.6,'pewter',2.65 if sc.body.i==3 else 1.7)
    for sign,side,txt in legs:
        opening=next((j for j in n.joins if j.name==txt+pressed),None)
        if opening is None:continue
        ids=opening.a
        cuff=n['cuff'+side]
        j=cuff[len(cuff)//2,1]
        button(sc,key,'cuff button '+side,x[j],N[j],6.7 if key=='shirt' else 4.6,'pewter',1.8 if key=='shirt' else .92)
        # The buttoned tower sits on the existing surface on both sides.
        g=n['sleeve'+side]
        h=n['under'+side]
        start=len(g)-len(ids)
        panel=np.column_stack([g[start-1:,-2:],h[start-1:,1]])
        layered=x[panel]+N[panel]*1.16
        if sc.body.i==3:layered[0]+=N[panel[0]]*1.25
        layered[0,[0,2]]=layered[1,[0,2]]*.82+layered[0,1]*.18
        badge(sc,key,'tower '+side,layered,'ecru' if sc.body.i==0 else 'cream',sign=-sign)
        for edge in [0,2]:
            strip(sc,key,'topstitch '+side+str(edge),layered[:,edge],N[panel[:,edge]],.96,'pewter',.28)
        j=ids[len(ids)//2]
        button(sc,key,'gauntlet '+side,x[j],N[j],4.85,'pewter',3.05)

def hardware(sc,key):
    n,x=sc.nets[key]
    return n,x,vertex_normals(n,x)

def ring(sc,key,name,center,width,height,axis=np.array([1.,0.,0.]),stroke=3.2,col='brass'):
    # Four narrow bars on one rectangular buckle. The inner edge stays open.
    ex=unit(axis)
    ey=unit(np.cross(ex,[0.,-1.,0.]))*-1
    p=np.array([[-1,1],[1,1],[1,-1],[-1,-1]])
    X=p[:,0,None]*ex
    Y=p[:,1,None]*ey
    outer=X*.5*width+Y*.5*height+center
    inner=outer-(X+Y)*stroke
    badge(sc,key,name,np.stack([outer[[0,1,2,3,0]],inner[[0,1,2,3,0]]]),col,sign=-1)

def buckle(sc):
    key='belt'
    n,x,N=hardware(sc,key)
    L=n['waistbandL']
    R=n['waistbandR']
    H=np.ptp(x[L[:,0],2])
    center=x[L[:,0]].mean(0)-[0.,6.8,0.]
    wide=H*1.57
    ring(sc,key,'buckle',center,wide,H+5.,stroke=H*.118)
    axis=np.array([0.,-1.,0.])
    p=center+np.array([[-wide*.43,-1.,1.],[wide*.37,-1.6,0.]])
    strip(sc,key,'tongue',p,np.broadcast_to(axis,p.shape),2.5)
    for letter,arr in [('L',L),('R',R)]:
        i=np.argmin(abs(abs(x[arr[1],0])-wide*.84))
        ids=arr[:,i]
        strip(sc,key,'keeper '+letter,x[ids],N[ids],9.,'leather',2.)
        for t in range(i+2,min(i+12,arr.shape[1]),3):
            j=arr[len(arr)//2,t]
            button(sc,key,'hole '+letter+str(t),x[j],N[j],2.45,'ink',.9)

def on_panel(x,g,r,c):
    from scipy.ndimage import map_coordinates
    r,c=np.broadcast_arrays(np.atleast_1d(r),np.atleast_1d(c))
    return np.column_stack([map_coordinates(a,[r,c],order=1,mode='nearest') for a in x[g].transpose(2,0,1)])

def track(sc,key,name,g,row,col,width,color,h=1.65):
    n,x,N=hardware(sc,key)
    p=on_panel(x,g,row,col)
    normal=unit(on_panel(N,g,row,col))
    strip(sc,key,name,p,normal,width,color,h)

def chain(sc,key,g,row):
    u=np.linspace(0,1,29)
    rows=row-.42*u+2.8*np.sin(np.pi*u)
    cols=1.9+(2.4 if key=='vest' else 6.6)*u
    track(sc,key,'watch chain',g,rows,cols,2.3,'brass',4.5)
    n,x,N=hardware(sc,key)
    p=on_panel(x,g,rows,cols)
    normals=unit(on_panel(N,g,rows,cols))
    for i in (0,len(p)-1):
        button(sc,key,'fob '+str(i),p[i],normals[i],5.6,'gold',3.6)

def dresscoat(sc,key):
    n,x,N=hardware(sc,key)
    for sign,side,txt in legs:
        g=n['front'+side]
        cut=17 if key=='tailcoat' else 18
        for i,row in enumerate((cut,cut+4,cut+8)):
            idx=g[row,2]
            button(sc,key,'face button '+side+str(i),x[idx],N[idx],8.5,'horn' if key=='tailcoat' else 'bronze',2.5)
        h=n['sleeve'+side]
        for i in range(3):
            idx=h[-2-i,h.shape[1]//2-4]
            button(sc,key,'sleeve button '+side+str(i),x[idx],N[idx],5.25,'horn',1.8)
        # Single welt above each front waist.
        along=np.arange(4.,11.25,.5)
        track(sc,key,'waist welt '+side,g,len(g)-5-.24*(along-4),along,9.,'lapel' if key=='tailcoat' else 'port')
        lapel=n['lapel'+side][:,-1]
        strip(sc,key,'silk lapel edge '+side,x[lapel],N[lapel],2.2,'jet' if key=='tailcoat' else 'aubergine',1.75)
        if key!='tailcoat':continue
        idx=n['tail'+side][1,5]
        button(sc,key,'rear waist '+side,x[idx],N[idx],8.,'horn',2.1)
        if sign<0:
            chain(sc,key,g,len(g)-8.)
            continue
        # Folded linen visible above the breast welt, attached to its own rim.
        a=np.arange(4.5,10.75,.5)
        r=13.5-(a-4.5)*.23
        p=on_panel(x,g,r,a)
        rise=unit(on_panel(N,g,r,a))
        strip(sc,key,'breast pocket',p,rise,10.,'lapel',3.8)
        base=p[1:-1]+rise[1:-1]*2.5
        z=np.array([5.,10.,19.,11.,12.,17.,13.,21.,13.,10.,5.])
        top=base+z[:,None]*np.array([0.,-.24,1.])
        badge(sc,key,'linen square',np.stack([top,base]),'ivory')
    if 'tie' in sc.nets:
        n,x,N=hardware(sc,'tie')
        g=n['blade']
        ids=g[round(len(g)*.5)]
        strip(sc,'tie','tie bar',x[ids],N[ids],5.2,'brass',1.6)
        button(sc,'tie','tie stone',x[ids[1]],N[ids[1]],3.8,'wine',3.5)

def bib(sc):
    n,x,N=hardware(sc,'overalls')
    g=n['bib']
    for sign,side,label in legs:
        base=g[2,-6 if sign>0 else 5]
        target=x[base]
        strap=n['strap'+('R' if sign>0 else 'L')]
        edge=x[strap[-1]]
        peak=edge.mean(0)-np.array([sign*5.,0.,0.])
        y=min(peak[1],target[1])-12.5
        a=peak.copy()
        a[1]=y
        ring(sc,n.key,'strap frame '+side,a,39.,15.,stroke=3.9,col='bronze')
        q=np.array([peak,target])
        q[:,1]=y
        strip(sc,n.key,'strap clasp '+side,q,np.array([[0.,-1.,0.]]*2),13.,'bronze',.75)
        p=target.copy()
        p[1]=y-1.
        button(sc,n.key,'stud '+side,p,[0.,-1.,0.],9.3,'brass')
        # Back adjuster band sits on the strap, not on the torso.
        line=strap[7]
        strip(sc,n.key,'rear slider '+side,x[line],N[line],6.8,'bronze',1.8)
        corner=n['bibPocket'][1,-2 if sign>0 else 1]
        button(sc,n.key,'copper rivet '+side,x[corner],N[corner],3.9,'bronze')

def workcoat(sc):
    n,x,N=hardware(sc,'jacket')
    for sign,side,txt in legs:
        g=n['front'+side]
        for i,j in enumerate(g[2:-1:6,1]):
            if sign<0:button(sc,n.key,'shank '+str(i),x[j],N[j],6.6,'bronze',3.4)
            else:
                v=np.array([-.5,.5])[:,None]
                p=x[j]+v*unit(np.cross(N[j],[0.,0.,1.]))*9.
                strip(sc,n.key,'keyhole '+str(i),p,np.broadcast_to(N[j],(2,3)),2.5,'ink',2.5)
        section=g[1:5,3:13]
        p=x[section]+N[section]*2.4
        col=np.arange(3,13)
        end=4.+.76*np.sin(np.linspace(0,np.pi,p.shape[1]))
        p[-1]=on_panel(x,g,end,col)+2.5*unit(on_panel(N,g,end,col))
        badge(sc,n.key,'pocket flap '+side,p,'denim',sign=-sign)
        strip(sc,n.key,'flap welt '+side,p[-1],N[section[-1]],1.3,'pewter',1.6)
        button(sc,n.key,'flap stud '+side,p[-2,5],N[section[-2,5]],6.6,'bronze',2.)

def double(sc):
    n,x,N=hardware(sc,'overlap')
    for label,ids,kind in n.marks:
        if kind=='buttons':
            for i,j in enumerate(ids):
                button(sc,n.key,label+str(i+1),x[j],N[j],9.3,'horn',2.25)
    n,x,N=hardware(sc,'jacket')
    for sign,side,txt in legs:
        g=n['sleeve'+side]
        for t in (2,3):
            idx=g[-t,4]
            button(sc,n.key,'wrist '+side+str(t),x[idx],N[idx],5.1,'horn',1.8)

def waistcoat(sc):
    n,x,N=hardware(sc,'vest')
    for j in n.joins:
        if j.kind=='zip':
            for i,k in enumerate(j.a[1:-1:3]):
                button(sc,n.key,'vest button '+str(i),x[k],N[k],7.25,'gold',2.4)
    for sign,side,t in legs:
        g=n['front'+side][-1,:-2]
        strip(sc,n.key,'vest piping '+side,x[g],N[g],3.3,'gold',1.65)
    chain(sc,n.key,n['frontR'],len(n['frontR'])-7.)
    g=n['rearL']
    v=n['rearR']
    ids=np.r_[v[-6,5:0:-1],g[-6,:6]]
    strip(sc,n.key,'back tab',x[ids],N[ids],15.,'port',1.16)

def braid(sc):
    n,x,N=hardware(sc,'cape')
    for p in n.panels.values():
        for j,w in [(-2,5.7),(-3,3.3)]:
            path=p.g[j]
            strip(sc,n.key,'braid '+p.key+str(j),x[path],N[path],w,'brass' if j==-2 else 'gold',1.7)

def shoes(sc):
    n,x,N=hardware(sc,'spats')
    for label,ids,kind in n.marks:
        if kind=='buttons':
            for i,j in enumerate(ids):
                button(sc,n.key,label+str(i+1),x[j],N[j],4.85,'horn',1.6)

def outfit(sc):
    for key,callback in [('shirt',shirts),('blouse',shirts),('overalls',bib),('belt',buckle),
                         ('overlap',double),('spats',shoes),('vest',waistcoat),('cape',braid)]:
        if key in sc.nets:callback(sc)
    for key in ['tailcoat','frock']:
        if key in sc.nets:dresscoat(sc,key)
    if sc.body.i==1 and 'jacket' in sc.nets:workcoat(sc)
