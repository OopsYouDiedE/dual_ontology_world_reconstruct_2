"""Track cross-sections of the post-orbit SOMA mesh against the hair sheets."""
import json
from pathlib import Path
import numpy as np

# Sheet pixels. Stop at the helix/sideburn, never follow it onto the ear.
# The profile follows the lower jaw above the neck, not the neck silhouette.
# The pitched view supplies relative curvature only.
SHEETS = [
    dict(center=[324.5,254.5,.491,.0795], profile=[739,232,.524],
         front=[[230,312],[237,332],[245,354],[254,371],[264,382],[277,394],
                [291,407],[304,419],[314,427],[322,431],[334,432],[348,430],
                [357,425],[368,415],[381,402],[395,387],[408,372],[418,358],
                [424,344],[430,322],[434,306]],
         side=[[781,381],[781,394],[781,403],[783,409],[786,413],[792,417],
               [800,418],[810,417],[821,414],[836,408],[854,399],[870,391],
               [886,382],[901,374],[918,364],[927,355]],
         high=[[791,958],[803,995],[820,1025],[835,1051],[849,1079],[857,1097],
               [864,1104],[875,1108],[889,1109],[900,1107],[919,1095],[945,1076],
               [973,1053],[1000,1027],[1010,1006],[1017,981]]),
    dict(center=[292.5,254,.549,.0396], profile=[743,239,.549],
         front=[[205,294],[211,313],[218,332],[225,346],[235,359],[247,370],
                [260,381],[272,390],[280,396],[289,400],[299,402],[308,400],
                [315,397],[324,391],[336,382],[349,371],[360,360],[371,346],
                [378,330],[384,307],[388,291]],
         side=[[784,364],[784,373],[784,379],[786,384],[789,387],[794,389],
               [799,390],[806,389],[816,386],[828,382],[842,376],[858,368],
               [874,359],[887,350],[895,341]],
         high=[[764,923],[771,957],[780,978],[794,999],[807,1019],[817,1039],
               [823,1045],[831,1048],[840,1049],[851,1047],[866,1041],[886,1030],
               [902,1020],[923,1004],[939,988],[952,964]])
]


def targets(sheet):
    x,y,s,a = sheet['center']
    u,v = (np.array(sheet['front'])-[x,y]).T*s
    lateral = u*np.cos(a)-v*np.sin(a)
    down = v*np.cos(a)+u*np.sin(a)
    chin = down.argmax()
    levels = np.linspace(np.ceil(max(down[0],down[-1])),54,9)
    left = np.interp(levels,down[:chin+1],-lateral[:chin+1])
    right = np.interp(levels,down[:chin:-1],lateral[:chin:-1])
    # Register vertical scale independently. The profile drawing stretches
    # the detective's eye-to-chin distance relative to the frontal sheet.
    x,y,s = sheet['profile']
    u,v = (np.array(sheet['side'])-[x,y]).T
    lo = v.argmax()+1
    heights = v[:lo]*down.max()/v.max()
    rows = np.linspace(heights[0],heights[-1]-4,5)
    return levels,(left+right)/2,rows,np.interp(rows,heights,94-u[:lo]*s)


def part_lips(points,i,j):
    """Separate the two SOMA lip rims by geodesic distance, in mm."""
    from heapq import heappop, heappush
    x,d,h = points.T
    assert abs(x[12])+abs(x[13]) < .01 and 0 < h[12]-h[13] < 1
    # Euclidean smoothing would bind the inner upper and lower edges
    # together. Propagate on connected surfaces and taper at the corners.
    near = (abs(x)<22)&(d>53)&(h<-35)&(h>-71)
    graph = {}
    for a,b in zip(i[near[i]&near[j]],j[near[i]&near[j]]):
        length = np.linalg.norm(points[a]-points[b])
        graph.setdefault(a,[]).append((b,length))
        graph.setdefault(b,[]).append((a,length))

    def influence(seeds):
        distance = np.full(len(points),np.inf)
        todo = []
        for k in seeds:
            distance[k] = 0
            heappush(todo,(0,k))
        while todo:
            cost,k = heappop(todo)
            if cost>distance[k]:
                continue
            for other,length in graph[k]:
                if cost+length<distance[other]:
                    distance[other] = cost+length
                    heappush(todo,(distance[other],other))
        return np.exp(-(distance/10.5)**2)

    top = influence([4518,12,4521])
    bottom = influence([4551,13,4557])
    shift = (.70*top-1.38*bottom)*np.clip(1-(x/17)**2,0,1)**2
    t = np.clip(np.minimum(h+65,-h-39)/6,0,1)
    shift *= t*t*(3-2*t)
    print("Lip spacing",h[12]-h[13],"to",h[12]-h[13]+shift[12]-shift[13])
    return shift


def track(mesh, points, female):
    sheet = SHEETS[int(female)]
    levels,widths,rows,depths = targets(sheet)
    i,j = np.array([e.vertices[:] for e in mesh.edges]).T
    controls,values,records = [],[],[]

    def sample(p,level,axis):
        down = -p[:,2]
        cross = (down[i] < level) != (down[j] < level)
        a,b = i[cross],j[cross]
        t = (level-down[a])/(down[b]-down[a])
        pts = p[a]+(p[b]-p[a])*t[:,None]
        valid = (pts[:,1]>12) if axis==0 else (abs(pts[:,0])<9)
        k = np.argmax(np.where(valid,pts[:,axis],-np.inf))
        assert valid[k]
        return pts[k], [int(a[k]),int(b[k]),round(float(t[k]),5)]

    for axis,(h,goal) in enumerate(((levels,widths),(rows,depths))):
        for level,w in zip(h,goal):
            p,edge = sample(points,level,axis)
            delta = np.zeros(2)
            delta[axis] = np.clip(w-p[axis],-7 if female and axis else -5,5)
            controls.append(p)
            values.append(delta)
            records.append(dict(axis=axis,level=round(float(level),3),edge=edge,
                                target=round(float(w),3),before=round(float(p[axis]),3)))

    # Anisotropic Gaussian RBF with ridge regularization. Mirror about the
    # sagittal plane. Odd lateral displacements, even depth displacements.
    origin = np.array(controls)
    origin[levels.size:,0] = 0
    def kernel(p):
        diff = (p[:,None,:]-origin)/[23,30,15]
        return np.exp(-.5*np.sum(diff*diff,axis=2))

    weights = np.linalg.solve(kernel(origin)+.12*np.eye(len(origin)),values)
    result = np.zeros_like(points)
    x,d,h = points.T
    valid = (h < -12) & (h > -116) & (d > 0)
    q = points[valid].copy()
    q[:,0] = abs(q[:,0])
    r,depth,z = q.T
    def fade(t):
        t = np.clip(t,0,1)
        return t*t*(3-2*t)

    mask = fade((-z-12)/14)*fade((z+116)/26)*fade(depth/15)
    move = kernel(q)@weights
    move[:,0] *= np.sign(x[valid])*fade(r/32)
    move[:,1] *= fade((-z-51)/21)
    result[valid,:2] = move*mask[:,None]
    # Ease the muzzle back on both sides of the vermilion and retain the
    # two lip rolls. Suppress the field at the philtrum and the nose tip.
    muzzle = np.exp(-((z+51)/17)**2-(r/31)**2)*fade((depth-40)/32)
    lips = np.exp(-((z+(51 if female else 54))/7.2)**2-(r/18)**2)
    result[valid,1] += mask*muzzle*(2.1*lips-1.65)*fade((-z-33)/12)
    # Round the return underneath the pad. Avoid pulling the recessed
    # neck forward to meet the final line of the profile drawing.
    roll = np.exp(-((depth-49)/12)**2-(r/24)**2)
    result[valid,2] = mask*fade((-z-64)/15)*(roll*2.05-
        (.65 if female else .45)*np.exp(-((depth-70)/9)**2-(r/23)**2))
    for row,level in zip(records,np.r_[levels,rows]):
        axis = row['axis']
        p,_ = sample(points+result,level,axis)
        row['after'] = round(float(p[axis]),3)
        print('track',axis,row['level'],row['target'],row['before'],row['after'])

    # Lock the front projection and the midline profile while opening the
    # line of sight to the far iris. Orthographic 45/45 rays gain 1 mm in
    # depth and 1 mm in X for every sqrt(2) mm in height.
    facing = points+result
    radius = abs(x)
    pupil = (28.5,71.5) if female else (27.6,70.0)
    probes = []
    control = []
    for sign in (-1,1):
        for dx,dy in [(-4,0),(0,-2),(0,0),(0,2),(4,0)]:
            px,pd = sign*(pupil[0]+dx),pupil[1]-.08*dx
            probes.append([px,pd,dy])
            for z0 in (9,12,15,18):
                t = (z0-dy)/np.sqrt(2)
                # Nearest anterior brow surface directly above this sample.
                idx = np.argmin((x-px-t)**2+(h-z0)**2+1e4*(d<60))
                gap = pd+(h[idx]-dy)/np.sqrt(2)-d[idx]
                control.append([abs(x[idx]),h[idx],np.clip(gap-3,-4,0)])
    nodes = np.array(control)
    affected = (h>5)&(h<30)&(d>48)&(radius>6)&(radius<50)
    u,v = radius[affected],h[affected]
    w = np.exp(-((u[:,None]-nodes[:,0])/8)**2-((v[:,None]-nodes[:,1])/6)**2)
    adjustment = (w@nodes[:,2])/(w.sum(1)+.3)
    adjustment *= fade((v-5)/5)*fade((30-v)/10)*fade((u-6)/7)*fade((50-u)/10)
    adjustment *= fade((d[affected]-48)/18)
    result[affected,1] += adjustment

    # Register lip rolls and the groove against the side drawing. Constrain
    # each depth step so it cannot flatten the lips or change the nose.
    profile = ([[765,321],[764,326],[767,330],[774,335],[773,341],[775,347],[781,352]]
               if female else [[765,333],[763,340],[766,344],[774,350],[773,355],[774,360],[780,367]])
    nose,eye,scale = sheet['profile']
    yscale = (rows[-1]+4)/(max(b for a,b in sheet["side"])-eye)
    samples = []
    for a,b in profile:
        level = (b-eye)*yscale
        point,edge = sample(facing,level,1)
        target = 94-(a-nose)*scale
        samples.append([level,target,point[1]])
    params = np.array(samples)
    w = np.exp(-((z[:,None]+params[:,0])/7.5)**2)
    correction = w@np.clip(params[:,1]-params[:,2],-3.3,1.5)/(w.sum(1)+.12)
    correction *= fade((-z-37)/9)*fade((65+z)/7)*fade((depth-49)/24)*np.exp(-(r/25)**2)
    result[valid,1] += correction
    result[:,2] += part_lips(points+result,i,j)
    for level,target,before in samples:
        p,edge = sample(points+result,level,1)
        records.append(dict(axis=1,level=round(float(level),3),edge=edge,target=round(float(target),3),
                            before=round(float(before),3),after=round(float(p[1]),3)))
    sheet = dict(sheet,profile_lips=profile,probes=probes)
    # At yaw 45 the far contour is the support of x + depth. Re-register
    # the *shape* of the visible study between two fixed mesh sections.
    # The drawing's pitch is unknown, so do not copy its pixel extents.
    steps = np.arange(12,61,4)
    def cheek(p,level):
        cut = (-p[i,2]<level)!=(-p[j,2]<level)
        a,b = i[cut],j[cut]
        t = (level+p[a,2])/(p[a,2]-p[b,2])
        xyz = p[a]+(p[b]-p[a])*t[:,None]
        support = xyz[:,0]+xyz[:,1]
        k = np.argmax(np.where((xyz[:,0]>19)&(xyz[:,1]>36),support,-np.inf))
        assert xyz[k,0]>19 and xyz[k,1]>36
        return xyz[k],(int(a[k]),int(b[k]),float(t[k]))

    prior = points+result
    rays = [cheek(prior,level) for level in steps]
    support = np.array([p[0]+p[1] for p,_ in rays])
    arc = np.array(sheet["high"][:5],dtype=float)
    progress = (steps-steps[0])/(steps[-1]-steps[0])
    shape = np.interp(progress,(arc[:,1]-arc[0,1])/(arc[-1,1]-arc[0,1]),
                        (arc[:,0]-arc[0,0])/(arc[-1,0]-arc[0,0]))
    goal = support[0]+shape*(support[-1]-support[0])
    # Smooth displacement across the lateral cheek. Do not move the outermost
    # frontal cut, the nose, lips or the side-view extremum.
    width = np.exp(-((z[:,None]+steps)/9)**2)
    shift = width@np.clip(goal-support,-4.5,2.5)/np.maximum(.001,width.sum(1))
    influence = fade((r-15)/15)*fade((depth-28)/25)*fade((-z-10)/9)*fade((61+z)/10)
    result[valid,1] += shift*influence
    final = points+result
    oblique = []
    for level,(start,edge),target in zip(steps,rays,goal):
        a,b,t = edge
        end = final[a]+(final[b]-final[a])*t
        limit,_ = cheek(final,level)
        oblique.append(dict(edge=[a,b,round(t,5)],before=start.round(3).tolist(),
                             after=end.round(3).tolist(),goal=round(float(target/np.sqrt(2)),3),
                             support=round(float((limit[0]+limit[1])/np.sqrt(2)),3)))
    assert np.array_equal(final[:,0],facing[:,0])
    assert np.array_equal(final[abs(facing[:,0])>=17,2],facing[abs(facing[:,0])>=17,2])
    for level in levels:
        assert abs(sample(facing,level,0)[0][0]-sample(final,level,0)[0][0]) < .01
    for level in np.r_[np.arange(-24,37),rows]:
        assert abs(sample(facing,level,1)[0][1]-sample(final,level,1)[0][1]) < .01, level
    # Mark projection occlusion against the actual skin, excluding accessories.
    # A far cheek point hidden behind the nose is not a surface landmark.
    from mathutils.bvhtree import BVHTree
    skin = BVHTree.FromPolygons(final.tolist(),[p.vertices[:] for p in mesh.polygons])
    direction = np.array([.5,.5,np.sqrt(.5)])
    def hidden(point):
        return skin.ray_cast(np.array(point)+direction*.35,direction,150)[0] is not None

    for row in oblique:
        row["hidden"] = [hidden(np.array(row["after"])*[sign,1,1]) for sign in (-1,1)]
    sheet = dict(sheet,oblique=oblique,blocked=[hidden(p) for p in probes])
    actor = 'quer' if female else 'detective'
    output = Path.cwd()/'docs/design/character_fit/models'/(actor+'_tracks.js')
    output.write_text('const '+actor+'Tracks='+json.dumps(dict(sheet,tracks=records),
                      separators=(',',':'))+';\n',encoding='utf8')
    return result
