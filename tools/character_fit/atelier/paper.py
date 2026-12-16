"""Vector paths and anti-aliased plotting from the same millimetre coordinates sent to FEM."""
import math
from functools import lru_cache
from PIL import Image,ImageDraw,ImageFont
from body import np,names,actors,out
from net import boundary
from pathlib import Path

ink='#202e39'
teal='#086d67'
tan='#aa6119'
red='#ba4134'
gray='#536b77'
bg='#f6f3eb'
@lru_cache(None)
def font(size,strong=False):
    for root in [Path('C:/Windows/Fonts'),Path('/usr/share/fonts/opentype/noto')]:
        fn=root/(('msyhbd.ttc' if strong else 'msyh.ttc') if 'Windows' in str(root) else 'NotoSansCJK-Regular.ttc')
        if fn.exists():return ImageFont.truetype(str(fn),size,index=0 if 'msyh' in str(fn) else 2)
    raise FileNotFoundError('Microsoft YaHei or Noto Sans CJK')

def pack(dims):
    """Unrotated cuts. Fit a landscape page while reserving a small ID over each."""
    area=np.prod(dims+[43,57],axis=1).sum()
    best=None
    for width in np.linspace(max(dims[:,0].max()+60,area**.5*.94),max(dims[:,0].max()+60,area**.5*1.85),45):
        rects=[]
        xy=np.zeros_like(dims)
        for idx in sorted(range(len(dims)),key=lambda i:-round(dims[i,1]/48)):
            x,y=dims[idx]
            w=max(x,53)+36
            h=y+57
            lefts={0}|{a+c for a,b,c,d in rects}
            opts=[]
            for l in lefts:
                if l+w<=width or l==0:
                    t=max([b+d for a,b,c,d in rects if a<l+w-.001 and a+c>l+.001]+[0])
                    opts.append((t,l))
            t,l=min(opts)
            xy[idx]=[l+(w-x)/2,t+40]
            rects.append((l,t,w,h))
        w=max(a+c for a,b,c,d in rects)
        h=max(b+d for a,b,c,d in rects)
        rank=max(w,h*1.65)+.26*(w+h*1.65)
        if not best or best[0]>rank:best=(rank,w,h,xy)
    return best[1:]

def layout(net):
    # Domains of a single cut share an explicit rest chart.
    groups={}
    for i,p in enumerate(net.panels.values()):
        groups.setdefault(p.parent,[]).append(p)
    pieces=[]
    for k,panels in groups.items():
        pts=np.concatenate([p.g.ravel() for p in panels])
        flat=net.flat[pts].copy()
        if panels[0].flip: flat[:,0]*=-1
        flat-=flat.min(0)
        pieces.append((panels[0].label,pts,flat))
    w,h,xy=pack(np.array([piece[2].max(0) for piece in pieces]))
    result=net.flat.copy()
    labels=[]
    for i,(label,ids,p) in enumerate(pieces):
        result[ids]=p+xy[i]
        labels.append((label,xy[i]+[p[:,0].max()*.5,0],np.ptp(p[:,0])))
    return w,h,result,labels

def draw(net,path=None):
    w,h,flat,labels=layout(net)
    scale=min(1700/w,1180/h)
    count=len(labels)
    width=1800
    columns=min(6,max(3,math.ceil(count/4)))
    rows=math.ceil(count/columns)
    height=int(h*scale+260+40*rows)
    s=2
    canvas=Image.new('RGB',(width*s,height*s),bg)
    d=ImageDraw.Draw(canvas)
    def txt(x,y,string,sz,fg=ink,strong=False,anchor='lm'):
        d.text((round(x*s),round(y*s)),string,fg,font=font(sz*s,strong),anchor=anchor)
    def line(points,color=ink,t=1):
        d.line([tuple(p) for p in (np.asarray(points)*s).round().astype(int)],color,width=max(1,round(t*s)),joint='curve')
    def dot(xy,r,color):
        d.ellipse([tuple((xy-r)*s),tuple((xy+r)*s)],color)
    p=flat*scale+[(width-w*scale)/2,145]
    txt(52,47,names[net.body.key]+'    /    '+net.title,39,ink,True)
    txt(1750,44,'净样   /   毫米     ·     '+str(count)+' 片     ·     '+format(len(net.quad),',')+' 个四边面',24,gray,False,'rm')
    line([[52,87],[1748,87]],ink,2)
    for i,(title,col) in enumerate([('常规拼缝',teal),('收褶或吃量','#7146a7'),('可开启',red),('贴缝与定位',tan),('自由边',ink)]):
        x=52+216*i
        line([[x,119],[x+43,119]],col,4)
        txt(x+57,119,title,21,gray)
    txt(1750,119,str(len(net.report()))+' 组连续配边均等边数',22,teal,True,'rm')
    for a in net.panels.values():
        d.polygon([tuple(v) for v in p[boundary(a.g)]*s],'#fffefa')
        for b in [a.g,a.g.T]:
            for g in b:line(p[g],'#92a5ae',.8)
        line(p[boundary(a.g)],ink,2.2)
    for j in net.joins:
        col={'cut':'#90a3aa','sew':teal,'ease':'#7146a7','zip':red,'bind':tan,'snap':tan}[j.kind]
        for ids in (j.a,j.b):
            if j.kind=='snap':
                for i in ids: dot(p[i],3,col)
            else:line(p[ids],col,1.2 if j.kind=='cut' else 3.3)
    for name,ids,kind in net.marks:
        if kind=='grain':
            a,b=p[ids[[0,-1]]]
            line([a,b],ink,1.6)
            line([b+[-4,-12],b,b+[4,-12]],ink,1.6)
        elif kind=='buttons':
            for i in ids:dot(p[i],3,tan)
        else:
            for a,b in zip(p[ids][::2],p[ids][1::2]):line([a,b],tan,2.5)
    for i,(title,xy,ww) in enumerate(labels):
        x,y=xy*scale+[(width-w*scale)/2,145]
        txt(x,y-21,('%02d'%(i+1))+('  '+title if ww*scale>len(title)*20+40 else ''),19,teal,True,'mm')
        txt(55+(i%columns)*(1720/columns),height-39*rows-29+39*(i//columns),f'{i+1:02d}   '+title,21,ink)
    bottom=height-39*rows-73
    line([[52,bottom],[1748,bottom]],'#9ca6a6',1)
    txt(1750,bottom-24,'经向按纸样放置   /   扣件独立',18,gray,False,'rm')
    line([[55,bottom-28],[55+100*scale,bottom-28]],ink,2)
    for i in range(11):
        x=55+10*i*scale
        line([[x,bottom-28],[x,bottom-28-(11 if i%5==0 else 6)]],ink,1.5)
    txt(70+100*scale,bottom-28,'100 mm',18,gray)
    dest=path or out/(net.body.key+'-'+net.key+'-flat.png')
    from io import BytesIO
    buf=BytesIO()
    canvas.resize((width,height),Image.Resampling.LANCZOS).save(buf,format='PNG',optimize=True)
    if not dest.exists() or dest.read_bytes()!=buf.getvalue():
        dest.write_bytes(buf.getvalue())
    return dest
