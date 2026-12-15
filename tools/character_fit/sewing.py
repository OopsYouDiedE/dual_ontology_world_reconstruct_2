"""Pattern construction in the drawing plane, after the multi-view fit.

Join only the two cuts of one garment. Each set-in sleeve and its armhole
reference one vertex cycle. UVs may split across it, positions never do.
"""
from math import pi,cos,sin
import numpy as np
import bpy
from pigment import UV_TILES
from soma_fit import smooth


def read(c,ob):
    v=np.empty((len(ob.data.vertices),3),'f')
    ob.data.vertices.foreach_get('co',v.ravel())
    return v[:,[0,2,1]].astype(float)/c.scale*[1,-1,-1]+[0,c.foot,0]


def write(c,ob,p):
    q=((p[:,[0,2,1]]-[0,0,c.foot])*[1,-1,-1]*c.scale).astype('f')
    ob.data.vertices.foreach_set('co',q.ravel())
    ob.data.update()


def discard(c,ob):
    c.parts.remove(ob)
    me=ob.data
    bpy.data.objects.remove(ob,do_unlink=True)
    if not me.users:
        bpy.data.meshes.remove(me)


def lower(c,ob,y):
    p=read(c,ob).reshape(-1,ob['ring'],3)
    heights=p[:,:,1].mean(1)
    # Keep all lower measurement stations and introduce the exact joining row.
    k=np.clip(np.searchsorted(heights,y+2),1,len(p)-1)
    t=np.clip((y-heights[k-1])/(heights[k]-heights[k-1]),0,1)
    if t>.973:return p[k:]
    return np.concatenate([p[k-1:k]*(1-t)+p[k:k+1]*t,p[k:]])


class Sewing:
    def __init__(self,c,ob):
        self.c,self.ob=c,ob
        self.coords=[]
        self.faces=[]
        self.field=[]
        self.arms=[]
        self.seams=[]
        self.panels=[]
        self.darts=set()

    def point(self,v,arm=0.):
        self.coords.append(v)
        self.arms.append(arm)
        return len(self.coords)-1

    def quad(self,f,tile,uv,panel):
        self.faces.append(f)
        self.field.append((tile,uv))
        self.panels.append(panel)

    def finish_edge(self,ids,kind):
        """Turn the free edge into a binding. Keep the opening unfilled."""
        vertices=set(ids)
        labels={(a,b):panel for f,panel in zip(self.faces,self.panels) for a,b in zip(f,f[1:]+f[:1])
               if a in vertices and b in vertices}
        edges=sorted((a,b) for a,b in labels if (b,a) not in labels)
        assert len(vertices)==len(edges) and {a for a,b in edges}==vertices
        loop=sorted(vertices)
        coords=np.array([self.coords[i] for i in loop])
        radial=coords-coords.mean(axis=0)
        if kind=='neck':
            radial[:,1]=0
            along=np.array([0.,-1.,0.])
            turns=[(.18,.9),(-.52,2.),(-2.9,2.5),(-3.8,1.2)]
        else:
            radial[:,1]=0
            along=np.array([0.,1.,0.])
            turns=[(.34,.8),(.16,1.9),(-1.55,2.1),(-2.,1.15)]
        radial/=np.maximum(1e-6,np.linalg.norm(radial,axis=1))[:,None]
        row={i:i for i in loop}
        for k,(r,h) in enumerate(turns):
            nxt={i:self.point(p,self.arms[i]) for i,p in zip(loop,coords+radial*r+along*h)}
            for a,b in edges:
                u=.38+.01*(a%16)
                v=.02+.02*k
                cut='neck binding' if kind=='neck' else labels[a,b]
                self.quad([row[b],row[a],nxt[a],nxt[b]],0,[(u,v),(u+.01,v),(u+.01,v+.02),(u,v+.02)],cut)
            row=nxt

    def end(self):
        c,ob=self.c,self.ob
        me=bpy.data.meshes.new(ob['panel']+' | sewn')
        verts=np.asarray(self.coords)
        xyz=(verts[:,[0,2,1]]-[0,0,c.foot])*[1,-1,-1]*c.scale
        from pattern import stitch
        stitch(ob,me,xyz,self.faces,self.panels,self.darts)
        me.update()
        me.polygons.foreach_set('use_smooth',np.ones(len(self.faces),bool))
        me.materials.append(ob.data.materials[0])
        old=ob.data
        ob.data=me
        if not old.users:bpy.data.meshes.remove(old)
        if 'ring' in ob:del ob['ring']
        tile=np.asarray([t for t,_ in self.field])[:,None]
        u,v=np.transpose(np.asarray([values for _,values in self.field]),(2,0,1)).clip(0,1)
        uv=np.stack((((tile%8)+.01+.98*u)/8,1-((tile//8)+.006+.988*v)/5),axis=-1)
        layer=me.uv_layers.new(name='Pigment')
        layer.data.foreach_set('uv',uv.astype('f').ravel())
        seams={tuple(sorted((a,b))) for ring in self.seams for a,b in zip(ring,ring[1:]+ring[:1])}
        sleeve=me.attributes.new('armhole','BOOLEAN','EDGE')
        sleeve.data.foreach_set('value',np.array([tuple(sorted(e.vertices)) in seams for e in me.edges],bool))
        ob['sewn_edges']=len(seams)
        ob['tile']=UV_TILES.get(ob['panel'],7)
        c.sewn[ob]=np.array(self.arms)
        # Store the sleeve field as a named attribute for editing the master.
        influence=me.attributes.new('sleeve_side','FLOAT','POINT')
        influence.data.foreach_set('value',np.asarray(self.arms,'f'))


def shirt(c,ob,sleeves):
    name=ob['panel']
    tee=name=='Cotton jersey'
    vest=name=='Waistcoat'
    tank=name=='Tank top' or (tee and not sleeves)
    outer=ob['fit_states']=='1' or name=='Robe'
    tail=name=='Cutaway skirt'
    opening=tail or name in ('Overcoat','Topcoat','Jacket','Duty tunic','Waistcoat','Tank top')
    # Row just below the armscye. The long skirt, folds and hem stay intact.
    height=c.s+(33 if tee else 40 if not outer else 45)
    if tank:height=c.s+68
    base=lower(c,ob,height)
    if c.key=='quer':
        # Add cross-sections where the side silhouette rolls into the waist.
        rows=[]
        for a,b in zip(base,base[1:]):
            divisions=max(1,int(np.ceil(abs((b-a)[:,1].mean())/6)))
            rows.extend(a+(b-a)*j/divisions for j in range(divisions))
        base=np.stack(rows+[base[-1]])
    buttoned=name=='Shirt'
    princess=name=='Cropped jacket'
    tailored=name in ('Overcoat','Topcoat','Cutaway skirt','Cropped jacket','Duty tunic')
    if buttoned or princess:
        # Two selvages. Their button pairs can be released independently
        # of the permanent sleeve, yoke and side seams.
        opening=True
        base=np.concatenate([base,base[:,:1].copy()],axis=1)
        base[:,0,0]=-1.1
        base[:,-1,0]=1.1
        base[:,0,2]+=1.25
        base[:,-1,2]-=.65
    if name in ('Overcoat','Topcoat','Waistcoat'):
        # Cloth thickness at the fastening. The two placket edges may
        # meet in front projection, but one must sit over the other.
        lap=smooth((4.-abs(base[:,0,0]))/4.)
        base[:,0,2]+=.76*lap
        base[:,-1,2]-=.76*lap
    if tail:
        other=next(p for p in c.parts if p!=ob and p['panel']==name)
        left=lower(c,other,height)
        if base[0,:,0].mean()<0:base,left=left,base
        assert base[0,0,0]>0 and left[0,-1,0]<0
        base=np.concatenate([base,left[:,1:]],axis=1)
        discard(c,other)
    if name=='Tank top':
        # the original front duplicated its first column below the neckline
        base=base[:,:-1]
        opening=False
    if name=='Jacket':
        # An open jacket must reserve a continuous opening for the bib.
        base[:,:,1]+=(height-base[0,:,1])[None,:]*np.exp(-((base[:,:,1]-height)/24)**2)
    if name in ('Work shirt','Shirt','Shirt inset','Cotton jersey') and c.key=='quer':
        # Ease over the bust; return gradually to the waist.
        x,y,d=base.transpose(2,0,1)
        d+=8*smooth(d/34)*np.exp(-((y-c.bust)/43)**2)
    if tank:
        # The edge goes around the chest, not through the upper arm.
        base[0,:,0]*=(c.chest+3)/np.max(abs(base[0,:,0]))
        base[0,:,2]*=(c.chest*.63+5)/np.max(abs(base[0,:,2]))
    if sleeves:
        # Reserve a channel between rib cage and inner arm. The outside
        # of the sleeve and the registered chest depth stay fixed.
        x,y,d=base.transpose(2,0,1)
        ease=6. if outer else 3.5
        bound=c.shoulder[0]-(11 if outer else 14)
        narrow=np.maximum(np.max(abs(x),axis=1,keepdims=True)-bound,0.)
        pad=np.maximum(narrow,ease)*np.exp(-((y-height)/55)**2)
        x-=np.sign(x)*pad*(abs(x)/np.max(abs(x),axis=1,keepdims=True))**4
    n=base.shape[1]
    mid=n//2
    assert n%2==int(opening),(name,n,opening)
    tile=UV_TILES.get(name,7)
    rear={1:2,8:2,16:2,23:2}.get(tile,tile)
    below_vest=name=='Shirt' and c.key in ('lucian','official')
    top=c.s-(47 if tee else 54 if tank or vest else 47 if below_vest else 50)
    pattern=Sewing(c,ob)
    points=pattern.coords
    # Use a separate rest-space UV parameterization for each side of the
    # body. The sleeve cap has its own island on the same atlas.
    hem=base[-1,:,1].mean()
    def shirt_uv(i,width):
        x,y,d=points[i]
        return (.5+x/(2*width),(y-top)/(hem-top))
    lower_ids=[[pattern.point(v) for v in row] for row in base]
    right,left_cut=np.argmax(base[0,:,0]),np.argmin(base[0,:,0])
    def torso_panel(s,front,col,yoke=False):
        side=' L' if s>0 else ' R'
        end=right if s>0 else left_cut
        if front<0:
            if yoke and (buttoned or name=='Jacket'):return 'back yoke'
            if tailored and not princess and abs(col-end)<max(2,round(.25*abs(mid-end))):return 'side'+side
            return 'back'+side if tailored else 'back'
        if princess and abs(col-end)<.62*abs(end-(0 if s>0 else n-1)):return 'side front'+side
        return 'front' if not opening else 'front'+side
    vent={}
    if tail:
        for k,y in enumerate(left[:,0,1]):
            if y>480:vent[k]=pattern.point(left[k,0])
    if name=='Overcoat':
        for k,y in enumerate(base[:,mid,1]):
            if y>475:
                gap=min(2.,(y-475)*.012)
                p=pattern.coords[lower_ids[k][mid]]
                p[0]=gap
                vent[k]=pattern.point(p-[gap*2,0,0])
    waist_row=int(np.argmin(abs(base[:,:,1].mean(1)-c.waist)))
    spans=np.max(abs(base[:,:,0]),axis=1)
    for k,(row,nxt) in enumerate(zip(lower_ids,lower_ids[1:])):
        for i in range(n-int(opening)):
            j=(i+1)%n
            f=[row[i],nxt[i],nxt[j],row[j]]
            cut=torso_panel(1 if i<mid else -1,-1 if right<=i<left_cut else 1,i+.5)
            if i==mid and vent:
                f[:2]=[vent.get(k,f[0]),vent.get(k+1,f[1])]
            if tail:
                if k>=waist_row:cut='skirt L' if i<mid else 'skirt R'
                u=(i if i<mid else i-mid)/mid
                v0=(k+9)/(len(base)+8)
                v1=(k+10)/(len(base)+8)
                pattern.quad(f,21 if i<mid else 20,[(u,v0),(u,v1),(u+1/mid,v1),(u+1/mid,v0)],cut)
            else:
                block=tile if base[k,i,2]+base[k,j,2]>0 else rear
                pattern.quad(f,block,[shirt_uv(l,spans[k+int(l in nxt)]) for l in f],cut)
    armholes={}
    plackets={}
    neckline=set()
    shared={}
    s_top=c.shoulder[0]+(4.5 if outer else -3)
    if vest:s_top-=9
    if tank:s_top-=28
    # The back rises above the front around the neck. Front and back
    # edges meet along the shoulder, then part to admit the upper arm.
    levels=sleeves[0]['ring']//2 if sleeves else 16
    R=c.neck+(8 if tee else 6.5)
    if tee and not tank:R+=4.8
    if name in ('Shirt','Work shirt'):R+=2.3
    if outer:R+=3
    if vest:R+=1.5
    if tank:R+=3
    cuts={'Jacket':.64,'Topcoat':.73,'Overcoat':.8,'Duty tunic':.9,'Waistcoat':1.04,'Cutaway skirt':.89}
    edge_y=c.s-(29 if outer else 25 if not tank else 32)
    if vest:edge_y-=6
    depth=(c.bicep+9 if not outer else c.bicep+15)
    if vest:depth+=8.
    if tank:depth+=2.
    for s in (1,-1):
        split=int(np.argmax(base[0,:,0]*s))
        for front in (1,-1):
            start=(0 if s==1 or not opening else n-1) if front==1 else mid
            if front==1 and start==0 and s==-1:
                seq=[0]+list(range(n-1,split-1,-1))
            else:
                step=1 if split>start else -1
                seq=list(range(start,split+step,step))
            N=len(seq)-1
            foot=base[0,seq]
            end=foot[-1]
            assert N>=4,(name,N,split)
            width=min(abs(mid-split),split,n-split-int(opening))
            neck=N-min(8,max(2,round(width*.58)))
            rows=[]
            for j in range(levels+1):
                t=j/levels
                turn=pi*t
                F=.5-.5*cos(turn)
                bow=sin(turn)
                row=[]
                for a,k in enumerate(seq):
                    if j==levels:
                        row.append(lower_ids[0][k])
                        continue
                    # Reuse the point on an actual sewn edge only. The
                    # throat, collar stand and placket remain open edges.
                    token=None
                    if j==0 and a>=neck:token=(s,'shoulder',N-a,round((a-neck)/(N-neck),3))
                    if a==0 and (front<0 or not opening):token=(front,'centre',j)
                    if token in shared:
                        row.append(shared[token])
                        continue
                    p=a/N
                    alpha=cuts.get(name,0.) if front==1 else 0.
                    th=alpha+(pi/2-alpha)*min(a/neck,1.)
                    g=max(0,(a-neck)/(N-neck))
                    x0=R*sin(th)+(s_top-R)*g
                    y0=top+(edge_y-top)*g+(18 if tee else 12)*max(0,cos(th))*int(front==1)
                    d0=(R+5)*cos(th)*front-2
                    if tank and front>0:y0+=13*cos(th)
                    if vest and front>0:y0-=3*cos(th)
                    x=x0*(1-F)+s*foot[a,0]*F
                    # Broaden the chest above the lower ring. Leave a
                    # shallow concavity where the sleeve turns inwards.
                    scoop=15 if tank else (13 if vest else 6-11*F**2)
                    x-=bow*p**3*scoop
                    if opening and front==1:
                        g0={'Jacket':11,'Topcoat':7,'Cutaway skirt':9,'Waistcoat':6}.get(name,0)
                        x+=bow*(1-p)**2*g0
                    y=y0*(1-F)+foot[a,1]*F
                    # Solve for a mid-chest station, rather than adding
                    # a uniform bulge at the armhole, sternum and nape.
                    peak=.5*(R+5+max(abs(base[0,:,2])))+5
                    if outer:peak+=3
                    if name=='Jacket':peak+=3
                    if vest:peak+=10
                    if below_vest:peak-=3.5
                    crest=peak*max(.61,1-.32*alpha)
                    profile=crest+(depth-crest)*p**1.6
                    extra=front*profile-.5*(d0+foot[a,2])
                    d=(1-F)*d0+F*foot[a,2]+bow**(2-p**5)*extra
                    if (buttoned or princess) and front>0 and not a:
                        x=-1.1
                        d+=(1-F)*(1.25 if s>0 else -.65)
                    if a==N:
                        x=s_top*(1-F)+s*end[0]*F-bow*scoop
                        y=edge_y*(1-F)+end[1]*F
                        d=-2*(1-F)+end[2]*F+front*bow*depth
                    i=pattern.point(np.array([s*x,y,d]))
                    if token is not None:shared[token]=i
                    row.append(i)
                rows.append(row)
            armholes[s,front]=[row[-1] for row in rows]
            if opening and front==1:
                plackets[s]=[row[0] for row in rows[:-1]]+[row[start] for row in lower_ids]
            neckline.update(rows[0][:neck+1])
            for j,(row,nxt) in enumerate(zip(rows,rows[1:])):
                for a in range(N):
                    f=[row[a],nxt[a],nxt[a+1],row[a+1]]
                    if s*front<0:f.reverse()
                    block=(21 if s==1 else 20) if tail else tile if front>0 else rear
                    col=(seq[a]+(.5 if seq[a+1]>seq[a] else -.5))%n
                    pattern.quad(f,block,[shirt_uv(i,max(abs(points[i][0]),spans[0])) for i in f],
                                 torso_panel(s,front,col,j<levels*2//3))
    boundaries=[]
    for s in (1,-1):
        # Panel boundaries close over the clavicle and at the armpit. The
        # opposite panels can have different numbers of front/back columns.
        front=armholes[s,1]
        back=armholes[s,-1]
        assert front[0]==back[0] and front[-1]==back[-1],(name,s,front,back)
        ring=front[:-1]+back[:0:-1]
        boundaries.extend(ring)
        if sleeves:
            sleeve=next(o for o in sleeves if s*read(c,o)[:,0].mean()>0)
            inset(c,pattern,sleeve,s,ring,tee,outer)
    from clearance import against_skin,relax
    v=np.asarray(pattern.coords)
    f=np.asarray(pattern.faces)
    # Match the curvature at the transition from the upper panels to
    # the measured torso. Leave the set-in roll and free edges intact.
    x,y,d=v.T
    w=smooth((38-abs(y-height))/23)
    if not tank:
        w*=smooth((s_top-abs(x))/20)*(1-np.abs(pattern.arms))
        w[boundaries]=0.
    if buttoned or princess:
        w[plackets[1]+plackets[-1]]=0.
    relax(v,f,w*.61,6 if tee or tank else 3)
    if c.key=='quer':
        from clearance import front_ease
        front_ease(c,name,v,f,pattern.arms)
    if buttoned or princess:
        a,b=plackets[1],plackets[-1]
        centre=(v[a,2]+v[b,2])*.5
        v[a,2]=centre+.94
        v[b,2]=centre-.94
    if tank:
        v=against_skin(c,v,f,boundaries)
        if c.key=='porter':
            w=smooth((c.s+48-v[:,1])/51)*smooth((abs(v[:,0])-28)/15)
            relax(v,f,w*.53,7)
    pattern.coords=list(v)
    if tee or tank:pattern.finish_edge(neckline,'neck')
    if tank:
        for side in (-1,1):
            rim=set(armholes[side,1]+armholes[side,-1])
            for j,face in enumerate(pattern.faces):
                if len(rim.intersection(face))>=2:pattern.panels[j]='arm binding '+('L' if side>0 else 'R')
    pattern.end()
    if buttoned or vest or princess or name=='Overcoat':
        import json
        ob['plackets']=json.dumps([plackets[1],plackets[-1]])
    for sleeve in sleeves:discard(c,sleeve)


def inset(c,pattern,ob,s,ring,tee,outer):
    """A set-in sleeve with a recessed seam and a short folded seam allowance."""
    n=len(ring)
    raw=read(c,ob).reshape(-1,n,3)
    raw=raw[-1:] if tee and ob['panel']=='Tee sleeve' else lower(c,ob,c.s+(66 if outer else 63))
    # Start at the shoulder high point, pass down the front and around
    # the inner arm. Keep the orientation of the source cuff.
    indices=((n//4-np.arange(n))*s)%n
    start=np.array([pattern.coords[i] for i in ring])
    phase=np.arange(n)*2*pi/n
    # The lowest point on the seam is the end of the torso side seam.
    # The two panels diverge there, including in thick workwear.
    center=abs(start[n//2,0])
    x,y,d=raw.transpose(2,0,1)
    minimum=center+(3.8 if tee else 6.)+np.clip((y-c.s-67)*.09,0,5)
    if pattern.ob['panel']=='Happi':minimum+=7
    x+=s*np.maximum(minimum-s*x,0.)*smooth((c.e+18-y)/42.)
    target=raw[0,indices].copy()
    outer_lobe=(.5+.5*np.cos(phase))[:,None]
    across=np.sin(phase)[:,None]
    rings=[ring]
    pattern.seams.append(ring)
    # Curve out over the deltoid, then meet the tangent of the sleeve
    # below it. Keep the inner curve short to avoid a folded axilla.
    rise=outer_lobe**1.3
    for t in (.039,.091,.175,.30,.47,.66,.84):
        bow=sin(pi*t)
        p=start*(1-t)+target*t
        p[:,0:1]+=s*bow*(rise*(9.5 if tee else 11.5)+1.1*across**2+2.9*(1-outer_lobe)**3)
        p[:,1:2]-=bow*rise*(13 if tee else 17)
        p[:,2:3]+=bow*across*(4.2 if outer else 3.35)
        roll=(.93 if t==.039 else .42 if t==.091 else 0.)
        p[:,1:2]-=rise*roll
        p[:,2:3]+=across*roll
        rings.append([pattern.point(v,s*smooth(t/.94)) for v in p])
    for row in raw:
        rings.append([pattern.point(v,s) for v in row[indices]])
    stop=raw[-1,:,1].mean()
    for j,(r,q) in enumerate(zip(rings,rings[1:])):
        for k in range(n):
            l=(k+1)%n
            f=[r[k],q[k],q[l],r[l]]
            uv=[]
            for i,a in zip(f,(k,k,l,l)):
                # Roll ink around the sleeve. Distinct left and right
                # islands preserve the asymmetry of painted folds.
                u=.5+.5*s*cos(phase[a])
                v=(pattern.coords[i][1]-c.s+26)/(stop-c.s+26)
                uv.append((u,v))
            if s>0:
                f.reverse()
                uv.reverse()
            cut='sleeve L' if s>0 else 'sleeve R'
            if pattern.ob['panel'] in ('Overcoat','Topcoat','Cutaway skirt','Cropped jacket','Duty tunic'):
                cut+=' lower' if .31*n<=k<.69*n else ' upper'
            elif k==n//2:
                pattern.darts.add(tuple(sorted((r[k],q[k]))))
            pattern.quad(f,3+int(s>0),uv,cut)
    if tee:pattern.finish_edge(rings[-1],'sleeve')


def sew(c):
    c.sewn={}
    c.leg_panels={}
    for ob in list(c.parts):
        if ob not in c.parts:continue
        panel=ob['panel']
        if panel not in ('Cotton jersey','Shirt','Overcoat','Cropped jacket','Jacket',
                         'Work shirt','Uniform','Duty tunic','Topcoat','Happi','Robe',
                         'Waistcoat','Tank top','Cutaway skirt'):continue
        sleeves=[p for p in c.parts if p['piece']==ob['piece'] and p['panel'] in
                 ('Sleeve','Tee sleeve','Cotton sleeve','Rolled jacket sleeve',
                  'Rolled undershirt sleeve','Wide work sleeve','Kimono sleeve')]
        if sleeves or panel in ('Tank top','Waistcoat','Cotton jersey'):
            shirt(c,ob,sleeves)
    for name in ('Training shorts','Pressed trousers','Split leg'):
        legs=[p for p in c.parts if p['panel']==name]
        if legs:inseams(c,legs)
    from clearance import attachments
    attachments(c)
    from pattern import measure
    for ob in c.parts:
        if 'sewn_edges' in ob:measure(c,ob)


def inseams(c,legs):
    """Join the pattern centre up to the fork, then close each inner leg.

    Only corresponding pattern edges are sewn. Do not weld by distance:
    the two wide culotte hems can be arbitrarily close in a stride.
    """
    a,other=legs
    assert len(legs)==2 and a['ring']==other['ring']
    n=a['ring']
    panel=Sewing(c,a)
    shared={}
    sides=[]
    for ob in legs:
        r=read(c,ob).reshape(-1,n,3)
        s=1 if r[:,:,0].mean()>0 else -1
        tile=UV_TILES[ob['panel']]
        if tile==5 and c.key=='hale':tile=12
        if tile!=7 and s>0:tile+=1
        # Preserve the pleat silhouette; keep a narrow gap just beneath
        # the fork even when a crease would cross the sagittal plane.
        x,y,d=r.transpose(2,0,1)
        if ob['panel']=='Training shorts':
            # Ease the opening around the knee. Stay on this leg even
            # near the narrow space between the thighs.
            from clearance import clear,tree
            b=c.body
            mask=(s*b.verts[b.f,0].mean(1)>0)&(b.leg[b.f].mean(1)>.35)
            m=np.arange(y.size).reshape(y.shape)
            f=np.stack([m[:-1,:-1],m[1:,:-1],m[1:,1:],m[:-1,1:]],axis=-1)
            r=clear(tree(b.verts,b.f[mask]),r.reshape(-1,3),f.reshape(-1,4),
                    smooth((y.ravel()-c.k+85)/42),3.6,steps=3).reshape(r.shape)
            x,y,d=r.transpose(2,0,1)
        margin=np.minimum(1.45,.034*np.maximum(0.,y-y[23]))
        x[24:]=s*np.maximum(s*x[24:],margin[24:])
        v=(y-y.min())/np.ptp(y)
        u=(x-x.min(1)[:,None])/np.maximum(np.ptp(x,axis=1)[:,None],.1)
        ids=[]
        for j,row in enumerate(r):
            loop=[]
            for k,p in enumerate(row):
                token=None
                if k in (0,n-1):
                    if j<=23:
                        token=(j,0 if j==23 else k)
                        p[0]=0.
                    else:token=(s,j,'inside')
                if token in shared:
                    i=shared[token]
                    panel.coords[i]=.5*(panel.coords[i]+p)
                else:
                    i=panel.point(p.copy())
                    sides.append(0 if p[0]==0 else s)
                    if token is not None:shared[token]=i
                loop.append(i)
            ids.append(loop)
        for j in range(len(ids)-1):
            for k in range(n-1):
                corners=[(j,k),(j+1,k),(j+1,k+1),(j,k+1)]
                if s<0:corners.reverse()
                panel.quad([ids[r0][k0] for r0,k0 in corners],tile,
                           [(u[r0,k0],v[r0,k0]) for r0,k0 in corners],
                           ('leg L' if s>0 else 'leg R')+(' front' if k<(n-1)//2 else ' back'))
    panel.end()
    del c.sewn[a]
    c.leg_panels[a]=np.asarray(sides)
    a['centre_seam']=True
    discard(c,other)
