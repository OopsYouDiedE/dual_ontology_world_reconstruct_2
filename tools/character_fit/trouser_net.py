"""Detective flat mid-surfaces. Run cut_source.cjs first. Coordinates in mm."""
import json
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.optimize import brentq
from detective_net import section, joint, read, sample, skinF, v
import shirt_patterns as art

blue, green, red, ochre, violet = '#2164ab', '#00806f', '#bd4336', '#bb7218', '#80449d'
line = np.linspace


def strip(l, r, cols):
    return line(l, r, cols+1, axis=1)


def rect(w, h, cols, rows):
    return strip(line([0, 0], [0, h], rows+1), line([w, 0], [w, h], rows+1), cols)


def dist(p):
    return np.linalg.norm(np.diff(p, axis=0), axis=1).sum()


def limits():
    m, v, f, _ = read('detective', 'Coat')
    for part in ('pants', 'coat'):
        ids = np.concatenate([f[g['offset']//3:(g['offset']+g['count'])//3].ravel()
                              for g in m['batches'] if g['piece']==part])
        yield np.round(v[ids, 2]*1000).astype(int)[[v[ids,2].argmin(), v[ids,2].argmax()]]


class Chart:
    def __init__(self, name, title, size, subtitle):
        self.name = 'detective-'+name
        self.points = []
        self.parts = {}
        self.seams = []
        self.marks = []
        self.size = size
        self.measurements = {}
        art.begin(*size)
        self.text(45, 52, title, 36, True)
        self.text(46, 104, subtitle, 22)
        art.line([(45, 140), (size[0]-45, 140)], art.ink, 2)

    def text(self, x, y, s, size=20, bold=False):
        art.label(x, y, s, size, art.ink, bold, 'lm')

    def add(self, key, desc, grid, x, y, flip=False):
        p = grid.copy().astype(float)
        if flip:
            p[:,:,0] *= -1
            p = p[:,::-1]
        p += [x,y]-p.min(axis=(0,1))
        ids = np.arange(p.size//2).reshape(p.shape[:2])+len(self.points)
        self.points.extend(p.reshape(-1,2))
        self.parts[key] = ids
        a,b,c,d = p[:-1,:-1],p[:-1,1:],p[1:,1:],p[1:,:-1]
        for i,j,k in [(a,b,c),(b,c,d),(c,d,a),(d,a,b)]:
            area = np.linalg.det(np.stack([j-i,k-i],axis=-1))
            if area.min() <= .01:
                raise ValueError((key, np.unravel_index(area.argmin(),area.shape), area.min()))
        for lines in (p,p.transpose(1,0,2)):
            for row in lines:
                art.line(row,'#93a8ae',1)
            for row in lines[::len(lines)-1]:
                art.line(row,art.ink,2)
        self.text(x,y-25,desc,18,True)
        return ids[:,::-1] if flip else ids

    def mark(self, name, ids, color=red):
        self.marks.append(dict(name=name, ids=ids.tolist()))
        art.line(np.array(self.points)[ids],color,3)

    def pair(self, name, a, b, color=blue):
        p = np.array(self.points)
        u,v = dist(p[a]),dist(p[b])
        if len(a)!=len(b) or abs(u-v)>.05:
            raise ValueError((name,len(a),len(b),u,v))
        self.seams.append(dict(name=name,edges=len(a)-1,a=a.tolist(),b=b.tolist(),mm=[u,v]))
        for e in (a,b):
            art.line(p[e],color,3)

    def save(self, notes):
        base = art.OUT/self.name
        faces = {}
        for name,g in self.parts.items():
            faces[name] = np.stack([g[:-1,:-1],g[:-1,1:],g[1:,1:],g[1:,:-1]],axis=-1).reshape(-1,4)
        n = sum(map(len,faces.values()))
        h = self.size[1]
        art.line([(45,h-155),(self.size[0]-45,h-155)],art.ink,2)
        self.text(45,h-118,f'{len(faces)} 片    /    {n:,} 四边面    /    {len(self.seams)} 组配边    /    同组边数一致    /    最大总长差 {max(abs(a-b) for a,b in (s["mm"] for s in self.seams)):.3f} mm',22,True)
        for j,t in enumerate(notes):
            self.text(45,h-76+j*36,t)
        art.save(self.name)
        obj = ['# metres, sewing IDs in JSON are zero based']
        obj += [f'v {x/1000:.8f} {-y/1000:.8f} 0' for x,y in self.points]
        for k,q in faces.items():
            obj.append('o '+k)
            obj.extend('f '+' '.join(map(str,row[::-1]+1)) for row in q)
        base.with_suffix('.obj').write_text('\n'.join(obj)+'\n',encoding='ascii')
        data = dict(measurements=self.measurements,unit='mm',origin='upper left',grids={k:g.tolist() for k,g in self.parts.items()},
                    points=np.round(self.points,6).tolist(),seams=self.seams,marks=self.marks)
        base.with_suffix('.json').write_text(json.dumps(data,ensure_ascii=False,separators=(',',':'))+'\n',encoding='utf8')
        print(self.name,n,len(self.seams))


def trousers():
    (hem,top),_ = limits()
    waist = round(section(top,-155,155))
    seat = round(max(section(z,-180,180) for z in range(900,1001,5)))
    knee = top-round(joint['Knee.L'][2]*1000)
    drop = top-hem
    # First intersection of the skin with the sagittal plane above the knees.
    e = v[skinF[:,[0,1,1,2,2,0]].reshape(-1,2)]
    a,b = e[(e[:,0,0]<=0)&(e[:,1,0]>0)].transpose(1,0,2)
    crotch = round(min(a[:,2]-a[:,0]*(b[:,2]-a[:,2])/(b[:,0]-a[:,0])))
    rise = top-crotch+26
    w = round((waist+44)/2)
    front = w//2-6
    back = (w-front)*20/18
    hip = (seat+60)/4
    chart = Chart('trouser-net','01    侦探   /   礼服西裤     ·     净样网格',
                  (1910,1460),f'单位  mm      腰口截面 {waist}    臀围 {seat}    净样腰围 {2*w}    腰至脚口高差 {drop}    腰至膝 {knee}    直裆 {rise}')
    chart.measurements = dict(waist=waist,seat=seat,crotch_z=crotch,top_z=int(top),hem_z=int(hem),
                              knee=int(knee),rise=int(rise),pattern_waist=2*w,seat_target=seat+60)
    y = np.r_[line(0,rise,28),line(rise,knee,29)[1:],line(knee,drop,48)[1:]]
    side = np.c_[PchipInterpolator([0,165,rise,knee,drop],[0,-38,-33,5,12])(y),y]

    def leg(rear, depth):
        width = back if rear else front
        offset = 38 if rear else 0
        x = (width**2-offset**2)**.5
        # Curved fork transitions into the inseam at a separate corner.
        mid = hip-38+(13 if rear else -13)
        turn = 88 if rear else 48
        upper = sample(np.vstack([line([x,-offset],[mid,165],80),
                        art.curve((mid,165),(mid,220),(mid+turn*.38,depth-7),(mid+turn,depth))]),27)
        inside = sample(art.curve(upper[-1],(mid+turn-33,depth+63),
                        (212 if rear else 185,knee-60),(205 if rear else 185,knee)),28)
        foot = line(inside[-1],[192 if rear else 172,drop],48)
        return strip(side,np.vstack([upper,inside[1:],foot[1:]]),20 if rear else 18)
    f = leg(False,rise)
    def diff(d):
        return dist(leg(True,d)[27:56,-1])-dist(f[27:56,-1])
    b = leg(True,brentq(diff,rise-25,rise+65))
    # Match lower inseam lengths by using the same taper on both halves.
    # Straight dart legs ending at one shared apex. Keep the cloth inside.
    u = b[0,-1]/back
    for k in range(1,11):
        mid = b[0,10]+k*10*np.array([-u[1],u[0]])
        b[k,:10] = line(b[k,0],mid-(back/20-.65*k)*u,10)
        b[k,10] = mid
        b[k,11:] = line(mid+(back/20-.65*k)*u,b[k,-1],10)
    b[10,10] += 2.5*np.array([-u[1],u[0]])
    for p in [b,f]:
        for _ in range(42):
            smooth = (p[2:,1:-1]+p[:-2,1:-1]+p[1:-1,:-2]+p[1:-1,2:])/4
            if p is b:
                smooth[:10,8:11] = p[1:11,9:12]
            p[1:-1,1:-1] = smooth
    legs = []
    bands = []
    for i,s in enumerate('LR'):
        a = chart.add('front_'+s,'前裤片  '+s,f,45+286*i,200,i==1)
        r = chart.add('back_'+s,'后裤片  '+s,b,656+357*i,182,i==1)
        legs.append((a,r))
        chart.pair('outseam '+s,a[17:,0],r[17:,0],ochre)
        chart.pair('above pocket '+s,a[:3,0],r[:3,0],ochre)
        chart.pair('inseam '+s,a[27:,-1],r[27:,-1])
        chart.pair('dart '+s,np.r_[r[:11,9],r[10,10]],np.r_[r[:11,11],r[10,10]],red)
        waist_grid = rect(w,35,36,4)
        waist_grid[:,:,0] = np.r_[line(0,front,19),line(front,w,19)[1:]]
        band = chart.add('lining_'+s,'腰里  '+s,waist_grid,1400,200+i*105,i==1)
        bands.append(band)
        chart.pair('waist front '+s,a[0,::-1],band[-1,:19],green)
        chart.pair('waist back '+s,r[0,:10],band[-1,18:28],green)
        chart.pair('waist seat '+s,r[0,11:],band[-1,27:],green)
        # A folded bag with separate facing at the rear lip.
        left = side[2:18]
        q = strip(left,left+[136,0],14)
        q = np.concatenate([q,q[-1:]+line(10,80,8)[:,None,None]*[0,1]])
        q[-8:,:,1] -= line(.125,1,8)[:,None]**1.4 * line(1,0,15)**4 * 36
        # Centre fold stays straight. Reflect the opposite half about it.
        q[:,:,0] += (136-q[:,-1:,0])*line(0,1,15)[None,:]
        bag_grid = np.concatenate([q,q[:,-2::-1]*[-1,1]+[272,0]],axis=1)
        bag = chart.add('bag_'+s,'侧袋布  '+s+'   /   中线对折',bag_grid,1400,460+i*298,i==1)
        chart.mark('fold '+s,bag[:,14],green)
        chart.pair('pocket top '+s,bag[0,:15],bag[0,28:13:-1],ochre)
        chart.pair('bag '+s,np.r_[bag[15:,0],bag[-1,1:15]],np.r_[bag[15:,-1],bag[-1,-2:13:-1]],ochre)
        chart.pair('front mouth '+s,bag[:16,0],a[2:18,0],violet)
        facing = chart.add('facing_'+s,'袋贴 '+s,bag_grid[:16,-4:],1788,460+i*298,i==1)
        chart.pair('facing '+s,bag[:16,-1],facing[:,-1],violet)
        chart.pair('facing inside '+s,bag[:16,-4],facing[:,0],violet)
        chart.pair('rear mouth '+s,facing[:,-1],r[2:18,0],violet)
        lip = f[:21,-1]
        curve = line(0,1,len(lip))
        width = (41+11*i) - (25+6*i)*curve**5 + 4*np.sin(np.pi*curve)
        fly_grid = strip(lip,lip+np.c_[width,-curve**6*12],5)
        fly = chart.add('fly_'+s,['左门襟','右里襟'][i],fly_grid,1400+i*182,1060,i==1)
        chart.pair('fly '+s,fly[:,0],a[:21,-1],violet)
    chart.pair('centre back band',bands[0][:,-1],bands[1][:,-1],green)
    chart.pair('front rise',legs[0][0][20:28,-1],legs[1][0][20:28,-1],red)
    chart.pair('seat',legs[0][1][:28,-1],legs[1][1][:28,-1],red)
    chart.save(['绿   腰里及袋布折线     /     红   裆缝与后腰省     /     蓝   内腿     /     橙   外侧与袋底     /     紫   袋口与门襟',
                '左右片展开，门襟保持分离。腰省保留折量，侧袋夹在侧缝中。无缝份、扣件及外腰头。'])


if __name__=='__main__':
    trousers()
