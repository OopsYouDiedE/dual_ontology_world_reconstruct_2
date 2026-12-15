"""Single-layer detective dress coat net in mm, after Vincent diagram 90."""
import numpy as np
from scipy.optimize import brentq, least_squares
from detective_net import shoulder, chest, section, arm, biceps, neck, sample
from trouser_net import Chart, art, dist, limits, line, strip, blue, red, violet, green, ochre


def arc(n,*points):
    return sample(art.curve(*points),n)


def join(*parts):
    return np.concatenate([parts[0],*(p[1:] for p in parts[1:])])


def patch(top,left,right,bottom):
    # Transfinite interpolation with all four boundary polylines locked.
    assert np.allclose([top[0],top[-1],bottom[0],bottom[-1]],
                       [left[0],right[0],left[-1],right[-1]])
    grid = strip(left,right,len(top)-1)
    grid += line(top-grid[0],bottom-grid[-1],len(left))
    for _ in range(60):
        grid[1:-1,1:-1] = (grid[2:,1:-1]+grid[:-2,1:-1]+grid[1:-1,2:]+grid[1:-1,:-2])/4
    return grid


def coat():
    (_,waist_z),(hem,_) = limits()
    waist = section(waist_z,-155,155)
    h = int(1500-waist_z)
    drop = int(waist_z-hem)
    y = 225
    half = round((chest+136)/2)
    across = round(shoulder[0]+22)
    n = round(neck*.21)
    # A. The centre back and its tail are one uninterrupted grid.
    bn = arc(5,(0,19),(32,19),(n-9,12),(n,0))
    sh = line([n,0],[across,42],12)
    a_cap = arc(10,sh[-1],(across-5,77),(across-5,107),(across-14,137))
    curved = arc(28,a_cap[-1],(93,183),(80,300),(70,h))
    a_tail = arc(61,curved[-1],(86,h+130),(71,h+350),(65,h+drop))
    centre = join(line([0,19],[0,h],39),line([0,h],[0,h+drop],62))
    a = patch(join(bn,sh),centre,join(a_cap,curved,a_tail),line([0,h+drop],a_tail[-1],17))

    # B. The blade seam shares arc length with A, with a different curvature.
    def blade(x):
        return arc(28,(x,137),(56,212),(-6,283),(0,h))
    back = blade(brentq(lambda x:dist(blade(x))-dist(curved),55,210))
    b_cap = arc(12,back[0],back[0]+[8,42],(166,218),(199,y))
    b_side = arc(28,b_cap[-1],(159,276),(115,313),(83,h))
    b = patch(b_cap,back,b_side,line([0,h],[83,h],13))

    # C. Shoulder to gorge, side to waist. The lapel is cut separately.
    front_width = half-237
    c_sh = sh[::-1]*[-1,1]+[across+35,0]
    fn = arc(8,c_sh[-1],c_sh[-1]+[7,38],(194,64),(225,71))
    c_cap = arc(22,c_sh[0],(92,130),(60,y-22),(0,y))
    def side_at(z):
        return arc(28,(0,y),(6,263),(26,307),(19,z))
    side = side_at(brentq(lambda z:dist(side_at(z))-dist(b_side),340,480))
    width = round((waist+170)/2)-70-83
    leading = arc(32,fn[-1],(245,161),(front_width+10,233),(width+side[-1,0],side[-1,1]))
    c = patch(join(c_sh,fn),join(c_cap,side),sample(leading,50),
              line(side[-1],leading[-1],20))
    d = strip(c[:,-1],c[:,-1]+np.c_[42+17*np.sin(line(0,np.pi,51)),line(-29,0,51)],5)

    # E. Full-width strap plus long curved skirt with no seam at the join.
    ex = np.r_[line(0,83,13),line(83,83+width,20)[1:]]
    belt = np.stack([np.c_[ex+i*(a_tail[4,0]-70)/4,ex*0+i*(a_tail[4,1]-h)/4] for i in range(5)])
    belt[:,0] = a_tail[:5]-[70,h]
    count = 22
    end = belt[-1,count]
    e_left = a_tail[4:]-[70,h]
    e_right = arc(57,end,end+[-32,113],(153,drop-57),(96,drop))
    e = patch(belt[-1,:count+1],e_left,e_right,line(e_left[-1],e_right[-1],count+1))
    e[0] = belt[-1,:count+1]

    # F. Solve the cap halves, the underarm hollow and the bicep ease together.
    targets = [dist(a_cap)+dist(b_cap[:7]),dist(c_cap[:16]),
               dist(b_cap[6:])+dist(c_cap[15:])]
    def split_curve(m,n,first,*points):
        p = art.curve(*points)
        lengths = np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
        def segment(t):
            ts = np.r_[line(0,t,m+1),line(t,lengths[-1],n+1)[1:]]
            return np.stack([np.interp(ts,lengths,col) for col in p.T],axis=1)
        x = brentq(lambda t:dist(segment(t)[:m+1])-first,0,lengths[-1])
        return segment(x)

    def caps(params):
        x1,x2,rise = params
        narrow = biceps+64-x1-x2
        rear = split_curve(6,10,dist(b_cap[6::-1]),(0,rise),(30,rise*.58),(x1*.4,0),(x1,0))
        front = arc(15,(x1,0),(x1+x2*.7,0),(x1+x2*.76,rise*.88),(x1+x2,rise))
        under = split_curve(6,7,dist(b_cap[6:]),(0,rise),(narrow*.31,rise+29),(narrow*.74,rise+31),(narrow,rise))
        return rear,front,under
    def cost(z):
        return np.array(list(map(dist,caps(z))))-targets
    fit = least_squares(cost,[118,115,125],bounds=([80,75,65],[144,143,200]))
    assert max(abs(cost(fit.x)))<.001,fit
    rear,front,under = caps(fit.x)
    full = join(rear,front)
    z = round(arm-9)
    def sleeve(head):
        l = arc(41,head[0],head[0]+[8,125],(17,z-125),(78,z))
        r = arc(41,head[-1],head[-1]+[23,124],(head[-1,0]-24,z-148),(head[-1,0]+24,z-16))
        return patch(head,l,r,line(l[-1],r[-1],len(head)))
    big,small = sleeve(full),sleeve(under)

    # G. The neckline determines the lower edge of each half collar.
    run = np.r_[0,np.cumsum(np.linalg.norm(np.diff(join(bn,fn-fn[0]+bn[-1]),axis=0),axis=1))]
    angles = line(0,-.35,len(run)-1)
    base = np.vstack([[0,0],np.cumsum(np.diff(run)[:,None]*np.c_[np.cos(angles),np.sin(angles)],axis=0)])
    collar = line(base+[0,64]+np.c_[line(0,15,len(base)),line(0,9,len(base))],base,8)[::-1]
    collar_top = np.concatenate([collar[:,1:][:,::-1]*[-1,1],collar],axis=1)

    chart = Chart('tailcoat-net','02    侦探   /   戗驳领燕尾服     ·     净样网格',(2390,1510),
                  f'单位  mm      素体胸围 {chest:.0f}    腰围 {waist:.0f}    颈围 {neck:.0f}    上臂 {biceps:.0f}    臂长 {arm:.0f}    后腰至尾端 {drop}')
    chart.measurements = dict(chest=chest,waist=waist,neck=neck,arm=arm,biceps=biceps,
                              shoulder_half=across,waist_z=int(waist_z),tail=drop,sleeve_length=z)
    top = chart.add('upper_collar','G    领面',collar_top,1930,211)
    halves = []
    for i,s in enumerate('LR'):
        def add(key,title,grid,x,y,ext=None):
            return chart.add(key+'_'+s,title+'  '+s,grid,x,y,bool(i),ext)
        aa = add('back','A    后中长片',a,40+219*i,199)
        bb = add('side','B    侧身',b,492+235*i,201)
        cc = add('front','C    前身',c,983+309*i,203)
        dd = add('lapel','D    驳头',d,1595+148*i,225)
        ee = add('skirt','E    侧尾连前腰',belt,491+391*i,700,e)
        big_id = add('upper','F    大袖',big,1280+527*i,710)
        small_id = add('under','F    小袖',small,1600+527*i,710)
        gg = add('under_collar','G    领底',collar,1930+224*i,417)
        halves.append((aa,gg))
        pair = lambda k,x1,x2,col:chart.pair(k+' '+s,x1,x2,col)
        pair('shoulder',aa[0,5:],cc[0,11::-1],red)
        pair('blade',aa[10:39,-1],bb[:,0],violet)
        pair('side',bb[:,-1],cc[22:,0],green)
        pair('lapel',cc[:,-1],dd[:,0],violet)
        pair('side waist',bb[-1],ee[0,:13],red)
        pair('front waist',cc[-1],ee[0,12:],red)
        pair('tail',aa[38:,-1],ee[:,0],ochre)
        pair('back cap',aa[:11,-1],big_id[0,16:5:-1],blue)
        pair('side cap',bb[0,:7],big_id[0,6::-1],blue)
        pair('side hollow',bb[0,6:],small_id[0,:7],blue)
        pair('front hollow',cc[15:23,0],small_id[0,13:5:-1],blue)
        pair('front cap',cc[:16,0],big_id[0,16:],blue)
        pair('elbow',big_id[:,0],small_id[:,0],ochre)
        pair('forearm',big_id[:,-1],small_id[:,-1],green)
        pair('back neck',aa[0,:6],gg[0,:6],blue)
        pair('gorge',cc[0,11:],gg[0,5:],blue)
        half = top[:,13:] if i else top[:,13::-1]
        pair('collar inner',gg[0],half[0],blue)
        pair('collar rim',gg[-1],half[-1],violet)
        pair('collar end',gg[:,-1],half[:,-1],violet)
    chart.pair('centre back',halves[0][0][:39,0],halves[1][0][:39,0],green)
    chart.pair('collar centre',halves[0][1][:,0],halves[1][1][:,0],green)
    chart.save(['红   肩与腰     /     蓝   袖窿与领口     /     紫   背缝、驳头与领外缘     /     橙   侧尾与后袖缝     /     绿   后中、侧缝与前袖缝',
                'A 后中腰下开衩，E 前腰条与侧尾连裁。两片袖肩点分段配准。表布净样，不含挂面、袋件、胸衬与里布。'])


if __name__=='__main__':
    coat()
