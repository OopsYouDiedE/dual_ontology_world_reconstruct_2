"""Landmarks on the action drawings and a small orthographic bundle solver.

Observations are in pixels of studies/<name>_pose.png. A missing observation
is not an invitation to pull the surface towards a hidden limb. Left/right
are anatomical. Ankle means the joint inside the shoe, not the trouser hem.
"""
import numpy as np

# Each row gives (x,y) in front, three-quarter, profile and rear three-quarter.
# The last two views are less reliable. Fore/aft comes mainly from the profile.
PLATES={
 'detective':{
 'camera':[(256,391),(719,391),(1190,392),(1614,392)],
 'hip':[(256,391),(719,391),(1190,392),(1614,392)],
 'thorax':[(260,172),(695,170),(1167,166),(1600,169)],
 'crown':[(259,27),(662,26),(1123,26),(1545,26)],
 'Lshoulder':[(337,171),(777,174),(1168,168),(1536,174)],
 'Lelbow':[(359,284),(828,283),(1247,288),None],
 'Lwrist':[(382,392),(863,398),(1284,405),None],
 'Ltip':[(383,469),(881,471),(1302,479),None],
 'Rshoulder':[(180,173),(632,173),None,(1650,171)],
 'Relbow':[(144,291),(578,288),(1142,287),None],
 'Rwrist':[(170,338),(564,330),(1045,335),None],
 'Rtip':[(212,382),(554,382),(988,373),None],
 'Lknee':[(296,446),(614,446),(1035,445),(1495,445)],
 'Lankle':[(296,647),(604,648),(1041,648),(1499,649)],
 'Rknee':[(201,574),None,(1187,562),None],
 'Rankle':[(204,798),(738,796),(1203,797),(1634,798)]},
 'hale':{
 'camera':[(254,398),(701,399),(1151,398),(1585,397)],
 'hip':[(254,398),(701,399),(1151,398),(1585,397)],
 'thorax':[(254,184),(710,183),(1170,183),(1586,186)],
 'crown':[(254,30),(708,31),(1158,30),(1575,30)],
 'Lshoulder':[(344,187),(775,190),(1175,183),(1521,190)],
 'Lelbow':[(362,294),(756,298),(1156,301),(1494,304)],
 'Lwrist':[(331,337),(696,337),(1046,338),(1442,338)],
 'Ltip':[(279,333),(624,335),(969,320),(1378,321)],
 'Rshoulder':[(164,187),(630,190),None,(1654,189)],
 'Relbow':[(145,294),(590,294),None,(1668,299)],
 'Rwrist':[(179,337),(560,337),None,None],
 'Rtip':[(234,333),(518,316),None,None],
 'Lknee':[(324,566),(784,560),(1138,562),(1518,563)],
 'Lankle':[(348,784),(794,784),(1162,784),(1506,785)],
 'Rknee':[(186,566),(627,561),None,(1644,564)],
 'Rankle':[(158,784),(612,784),None,(1654,785)]},
 'quer':{
 'camera':[(235,381),(675,380),(1094,381),(1546,380)],
 'hip':[(235,381),(675,380),(1094,381),(1546,380)],
 'thorax':[(237,188),(668,188),(1111,190),(1552,186)],
 'crown':[(237,30),(657,31),(1094,32),(1550,32)],
 'Lshoulder':[(301,191),(717,197),(1106,189),(1502,187)],
 'Lelbow':[(337,283),(773,284),(1167,288),None],
 'Lwrist':[(361,379),(819,378),(1218,389),None],
 'Ltip':[(366,453),(852,450),(1265,466),None],
 'Rshoulder':[(170,190),(616,186),None,(1593,189)],
 'Relbow':[(126,297),(579,291),(1111,303),None],
 'Rwrist':[(139,324),(539,315),(1013,324),(1434,313)],
 'Rtip':[(172,347),(517,349),(946,339),(1399,315)],
 'Lknee':[(266,551),(602,534),(1010,544),None],
 'Lankle':[(254,785),(521,771),(943,771),(1431,776)],
 'Rknee':[(174,564),(731,550),(1149,557),None],
 'Rankle':[(142,756),(774,747),(1270,748),(1710,753)]},
 'lucian':{
 'camera':[(278,371),(698,372),(1120,372),(1545,372)],
 'hip':[(278,371),(698,372),(1120,372),(1545,372)],
 'thorax':[(278,166),(700,166),(1130,167),(1554,164)],
 'crown':[(277,19),(696,19),(1127,20),(1549,22)],
 'Lshoulder':[(356,173),(763,175),(1139,172),(1492,171)],
 'Lelbow':[(368,287),(775,288),(1145,289),(1470,292)],
 'Lwrist':[(388,405),(787,406),(1114,406),(1442,412)],
 'Ltip':[(381,484),(769,484),(1116,483),(1448,484)],
 'Rshoulder':[(199,172),(634,171),None,(1610,174)],
 'Relbow':[(184,268),(612,267),(1083,260),(1621,278)],
 'Rwrist':[(252,225),(645,224),(1050,232),None],
 'Rtip':[(316,184),(717,184),(1090,187),None],
 'Lknee':[(326,555),(744,553),(1125,555),(1497,555)],
 'Lankle':[(324,790),(746,791),(1139,790),(1503,791)],
 'Rknee':[(227,555),(664,553),None,(1591,555)],
 'Rankle':[(229,790),(674,790),None,(1588,791)]}
}


def rig(c):
    rest={'hip':[0,c.p,0],'thorax':[0,c.s,0],'crown':[0,c.top,c.shift]}
    for sign,label in ((1,'L'),(-1,'R')):
        for keys,rows in [('shoulder elbow wrist',c.armcurve(sign)),('hip knee ankle',c.legcurve(sign))]:
            for k,(y,x,z) in zip(keys.split(),rows):
                if k=='ankle': y,z=c.foot-40,0
                rest[label+k]=[x,y,z]
        rest[label+'tip']=[sign*(c.wrist[0]+16),c.wr+(88 if c.solid else 79),21]
    return {k:np.array(v,dtype=float) for k,v in rest.items()}


def projection(angles):
    yaw,pitch=np.radians(angles)
    a,b=np.cos(yaw),np.sin(yaw)
    h,k=np.sin(pitch),np.cos(pitch)
    return np.array([[a,0,-b],[b*h,k,a*h]])


def score(stats,joints,key):
    """Reproject the final joint guides after grounding and collar corrections."""
    data=stats['observations']
    names=[name for name in data if name not in ('camera','hip')]
    cams=np.asarray(stats['cameras'])
    points=np.array([joints[k] for k in names])-stats['origin']
    diff=[]
    for i,m in enumerate(cams):
        obs=np.array([data[k][i] or [np.nan,np.nan] for k in names])
        pred=points@projection(m[3:]).T*m[2]+m[:2]
        diff.append(np.linalg.norm(pred-obs,axis=1))
    err=np.array(diff)
    w=np.isfinite(err)*np.array([1,.31,.95,.22])[:,None]
    if key=='detective':
        w[3,[names.index('Lknee'),names.index('Lankle')]]*=.27
    return dict(after=round(float(np.sqrt(np.nansum(w*err**2)/w.sum())),2),
                perView=np.nanmean(err,axis=1).round(3).tolist(),
                count=np.isfinite(err).sum(1).tolist())


def solve(c,views=range(4),free=True):
    """Optimize four independent cameras around a shared, fixed-length skeleton.

    The front and profile supply the metric anchor. The obliques contribute
    robust residuals, not hard bilateral constraints. Keep camera translations
    near the trouser centre even under occlusion by the long coat.
    """
    obs=PLATES[c.key]
    rest=rig(c)
    origin=rest['hip']
    scale=(obs['hip'][0][1]-obs['crown'][0][1])/(c.p-c.top)
    cameras=np.array([[*p,scale,a,0.] for p,a in zip(obs['camera'],[0,44,90,137])])
    keys=[k for k in obs if k not in ('camera','hip')]
    xyz=[]
    def back(k,v):
        return (np.subtract(obs[k][v],obs['camera'][v]))/scale
    for k in keys:
        x,y=back(k,0)
        d=-back(k,2)[0] if obs[k][2] else -back('L'+k[1:],2)[0]
        xyz.append([x,y+c.p,d])
    xyz=np.array(xyz)
    ix={k:i for i,k in enumerate(keys)}
    for side,s in (('L',1),('R',-1)):
        if c.key=='lucian' and side=='R':
            # Shirt, bow, palm: this hand has to stay above the lapel.
            xyz[ix['Relbow'],2]=77
            xyz[ix['Rwrist'],2]=99
            xyz[ix['Rtip'],2]=96
        if c.key=='hale':
            xyz[ix[side+'elbow'],2]=0
            xyz[ix[side+'wrist'],2]=102
            xyz[ix[side+'tip'],2]=164
        if c.key=='quer':
            xyz[ix[side+'knee'],2]=111 if s==1 else -46
        if c.key=='detective' and s==-1:
            xyz[ix['Relbow'],2]=57
            xyz[ix['Rwrist'],2]=160
    data=np.array([[obs[k][j] or [np.nan]*2 for k in keys] for j in range(4)])
    confidence=np.array([1,.31,.95,.22])[:,None,None]*np.isfinite(data)
    if c.key=='detective':
        confidence[3,[ix['Lknee'],ix['Lankle']]]*=.27
    # Keep the fixed drawing axes for cameras with no observations in a trial.
    confidence[[i for i in range(4) if i not in views]]=0
    assert 0 in views and 2 in views
    # Allow for foreshortened limbs, but favour the measured bone lengths.
    lengths=[]
    for side in 'LR':
        for chain in [('shoulder','elbow','wrist','tip'),('hip','knee','ankle')]:
            chain=[side+k for k in chain]
            for a,b in zip(chain,chain[1:]):
                lengths.append((a,b,np.linalg.norm(rest[a]-rest[b])))
    target=xyz.copy()
    def unpack(x):
        return x[:-20].reshape(-1,3),x[-20:].reshape(4,5)
    def residual(x):
        v,cam=unpack(x)
        j={k:v[i] for i,k in enumerate(keys)}
        proj=np.array([((v-origin)@projection(m[3:]).T)*m[2]+m[:2] for m in cam])
        diff=np.nan_to_num(proj-data)
        r=diff/10
        # Pseudo-Huber cost reduces the influence of switched sides in ink.
        r=r/np.sqrt((1+np.sqrt(1+(r/1.65)**2))*.5)
        camera=(cam-cameras)/[[7,6,.035,4,4],[15,8,.05,11,6],[9,6,.04,4,4],[13,8,.05,12,6]]
        out=[(r*confidence**.5).ravel(),camera.ravel(),((v-target)/[29,31,37]).ravel()]
        for side in 'LR':
            j[side+'hip']=rest[side+'hip']
            out.append((j[side+'shoulder']-rest[side+'shoulder']+rest['thorax']-j['thorax'])/[6,6,13])
        out.append([(np.linalg.norm(j[a]-j[b])-l)/(4.7 if b.endswith('tip') else 2.6) for a,b,l in lengths])
        out.append([(np.linalg.norm(j['thorax']-origin)-(c.p-c.s))/3,
                    (np.linalg.norm(j['crown']-j['thorax'])-(c.s-c.top))/5])
        if c.key=='lucian':
            out.append([(j['Rwrist'][2]-100)/3,(j['Rtip'][2]-95)/3,(j['Relbow'][2]-77)/6])
        if c.key=='hale':
            out.append((j['Rwrist']-j['Lwrist']*[-1,1,1])/4)
            out.append((j['Rtip']-j['Ltip']*[-1,1,1])/4)
        return np.concatenate(out)
    x=np.r_[xyz.ravel(),cameras.ravel()]
    anchor_cost=np.linalg.norm(residual(x))
    for _ in range(9):
        r=residual(x)
        jac=np.stack([(residual(x+dx)-r)*1000 for dx in np.eye(len(x))*.001],axis=1)
        step=np.linalg.solve(jac.T@jac+.0001*np.eye(len(x)),-jac.T@r)
        if not free:step[-20:]=0.
        proposal=x+step
        p,cam=unpack(proposal)
        cam[:,3:]=np.clip(cam[:,3:],cameras[:,3:]-[15,12],cameras[:,3:]+[15,12])
        for alpha in (1.,.5,.25,.125):
            trial=x+alpha*(proposal-x)
            value=np.linalg.norm(residual(trial))
            if value < anchor_cost:
                x,anchor_cost=trial,value
                break
        else: break
    v,cam=unpack(x)
    out=rest.copy()
    out.update(zip(keys,v))
    def rms(pts,lens):
        q=np.array([(pts-origin)@projection(m[3:]).T*m[2]+m[:2] for m in lens])
        return np.sqrt(np.nansum((q-data)**2*confidence)/(confidence.sum()/2))
    base=np.array([rest[k] for k in keys])
    stats=dict(before=round(float(rms(base,cameras)),2),preGround=round(float(rms(v,cam)),2),
               cameras=cam.round(4).tolist(),origin=origin.tolist(),observations=obs)
    return rest,out,stats
