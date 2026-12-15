"""Original schematic net patterns for comparing shirt construction, not graded cutting files."""
from pathlib import Path
from functools import lru_cache
import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parents[2]/"docs/design/character_fit/evidence"
ink, muted, paper = "#182f42", "#50677a", "#f3f1ea"
shoulder, arm, neck, side, wrist, join = "#c64c3b","#1669b0","#00816d","#c67b14","#884799","#ae3567"
white = "#fffefa"
S = 2

def begin(w,h):
    global image, pen
    image = Image.new("RGB",(w*S,h*S),paper)
    pen = ImageDraw.Draw(image)

def save(name):
    image.resize(tuple(i//S for i in image.size),Image.Resampling.LANCZOS).save(OUT/(name+".png"))

@lru_cache(None)
def font(size,b):
    return ImageFont.truetype("msyhbd.ttc" if b else "msyh.ttc",size*S)

def label(x,y,s,size=25,c=ink,b=False,a="mm"):
    pen.text((x*S,y*S),s,font=font(size,b),fill=c,anchor=a)

def line(p,c=ink,w=3):
    pen.line([tuple(v) for v in np.array(p)*S],fill=c,width=w*S,joint="curve")

def curve(*p):
    p=np.array(p,float)
    t=np.linspace(0,1,121)[:,None,None]
    while p.shape[-2]>1:
        p=p[...,1:,:]*t+p[...,:-1,:]*(1-t)
    return p[:,0]

def length(p):
    return np.linalg.norm(np.diff(p,axis=0),axis=1).sum()

def reflect(p):
    return p[::-1]*[-1,1]

def part(x,y,*edges,flip=False):
    global origin,direction
    origin=np.array([x,y])
    direction=np.array([-1 if flip else 1,1])
    full=origin+np.vstack([p for p,c in edges])*direction
    pen.polygon(list(map(tuple,full*S)),white)
    line([*full,full[0]])
    for p,c in edges:
        if c: line(origin+np.array(p)*direction,c,6)

def mark(p,c=muted,w=2):
    line(origin+np.array(p)*direction,c,w)

def dash(a,b):
    n=max(1,int(np.linalg.norm(np.subtract(a,b))/16))
    for i in range(n):
        mark(np.linspace(a,b,2*n+1)[2*i:2*i+2])

def dot(x,y,n=1):
    for k in range(n):
        u,v=(origin+direction*[x,y+12*k])*S
        pen.ellipse((u-5*S,v-5*S,u+5*S,v+5*S),ink,white,S)

def fit(target,fn):
    lo,hi=0.,800.
    for _ in range(40):
        w=(lo+hi)/2
        if length(fn(w))<target: lo=w
        else: hi=w
    assert abs(length(fn(w))-target)<.001
    return w

styles=[
    ("合体正装长袖","弧形下摆  /  连裁门襟  /  分体领座",275,232,46,252,755,134,578,25,58),
    ("宽松落肩长袖","延长肩线  /  加深袖窿  /  降低袖山",334,301,53,289,780,83,510,4,28),
    ("古巴领短袖","平下摆  /  整后片  /  独立前挂面",300,255,46,265,710,102,265,0,0),
    ("立领全开襟","弧形下摆  /  窄袖克夫  /  无翻领",283,238,45,255,742,122,586,16,42)
]

def draw(i,X,Y,detail=False):
    name,note,b,s,d,h,l,cap,sl,tuck,rise=styles[i]
    camp=i==2
    n=86 if camp else 70
    f=curve((0,79),(46,77),(n,45),(n,0))
    if camp: f=curve((20,74),(44,70),(78,36),(n,0))
    sh=[(n,0),(s,d)]
    fa=curve((s,d),(s-35,d+110),(s-47,h-6),(b,h))
    ba=curve((s,d),(s-12,d+104),(s-30,h-9),(b,h))
    bn=curve((n,0),(72,26),(33,25),(0,25))
    seam=curve((b,h),(b-2,h+135),(b-tuck*1.7,l-160),(b-4,l-rise))
    hem=curve((b-4,l-rise),(b-75,l-rise),(b-80,l),(0,l))
    k=40
    yoke=ba[:k+1]
    u,v=yoke[-1]
    def front(x,flip):
        extra=[(0,l),(-14,l),(-14,79),(0,79)]
        if camp: extra=[(0,l),(-14,l),(-14,183),(-39,102),(20,74)]
        part(x,Y,(f,neck),(sh,shoulder),(fa,arm),(seam,side),(hem,None),(extra,None),flip=flip)
        dash((16,79 if not camp else 193),(16,l))
        if camp: dash((20,74),(-14,245))
        for j in range(200 if camp else 133,int(l-40),92):
            if detail and not flip: mark([(0,j-8),(0,j+8)],ink,3)
            else: dot(0,j)
        if not camp: mark([(-14,79),(0,79)],neck,6)
        dot(*fa[73])
        label(x+(-1 if flip else 1)*b*.51,Y+330,("钉扣侧" if flip else "扣眼侧") if detail else "前片",26,ink,True)
        if not detail: label(x+b*.51,Y+376,"镜像 × 2",21,muted)
    front(X+55 if not detail else X+295,detail)
    if detail: front(X+373,False)
    bx=X+(1030 if detail else (751 if i==1 else 710))
    lower=[(ba[k:],arm),(seam,side),(hem,None),(reflect(hem),None),(reflect(seam),side),(reflect(ba[k:]),arm)]
    top=[(reflect(yoke),arm),(reflect(np.array(sh)),shoulder),(np.vstack((bn,reflect(bn))),neck),(sh,shoulder),(yoke,arm)]
    if camp:
        part(bx,Y,*top,*lower)
    else:
        part(bx,Y,*top,([(u,v),(-u,v)],join))
        label(bx,Y+v*.59,"育克 × 2",23,ink,True)
        part(bx,Y+38,([(-u,v),(u,v)],join),*lower)
    dot(*ba[74],2)
    dot(-ba[74,0],ba[74,1],2)
    dash((0,40 if camp else v+10),(0,l-16))
    label(bx-b*.49,Y+377,"后片",26,ink,True)
    label(bx-b*.49,Y+420,"整幅 × 1",21,muted)
    # Solve each sleeve half against its own armscye. Zero cap ease by design.
    def half(w,back):
        return curve((0,0),(.5*w,0),(.55*w if back else .49*w,cap-5),(w,cap))
    wf,wb=[fit(length(p),lambda w:half(w,j)) for j,p in enumerate([fa,ba])]
    left,right=reflect(half(wf,0)),half(wb,1)
    sw=wf+wb
    end=sw-34 if camp else (350 if i==1 else 308)
    e=(wb-wf-end)/2
    cuff=262 if i==1 else 248
    sx=X+(1610 if detail else (1400 if i==1 else 1350))
    def sleeve(cx,flip):
        part(cx,Y+12,(left,arm),(right,arm),([(wb,cap),(e+end,sl)],side),
             ([(e+end,sl),(e,sl)],None if camp else wrist),([(e,sl),(-wf,cap)],side),flip=flip)
        for j,p in enumerate([fa,ba]):
            a=half([wf,wb][j],j)
            index=np.argmin(abs(np.r_[0,np.cumsum(np.linalg.norm(np.diff(a,axis=0),axis=1))]-length(p[:74+j])))
            dot(a[index,0]*(1 if j else -1),a[index,1],j+1)
        mark([(0,-9),(0,11)],ink,3)
        if not camp:
            mark([(e+end-64,sl),(e+end-64,sl-125)],ink,3)
            for q in [e+end-112,e+end-177]:
                mark([(q,sl),(q,sl-33),(q-(end-cuff)/2,sl)],wrist)
        label(cx,Y+(167 if camp else 252),"短袖 × 2" if camp else ("袖片" if detail else "长袖 × 2"),26,ink,True)
        if not camp: label(cx,Y+296,f"袖山高 {cap}",22,muted)
    sleeve(sx,False)
    if detail: sleeve(X+2110,True)
    print(name,"armhole F/B",round(length(fa),1),round(length(ba),1),"width",round(sw,1))
    cx=X+(320 if detail else 1920)
    cy=Y+(813 if detail else 45)
    if camp: cx,cy=X+1370,Y+300
    def arc(w):
        return curve((-w,0),(0,48),(w,0))
    halfneck=length(f)+length(bn)+(0 if camp else 14)
    w=fit(2*halfneck,arc)
    if not camp:
        height=30 if i==3 else 37
        upper=arc(w-10)
        part(cx,cy,(upper[5:-5],"#47764a") if i!=3 else (upper,None),
             (curve((w-10,0),(w+10,-1),(w,height)),None),
             (arc(w)[::-1]+[0,height],neck),
             (curve((-w,height),(-w-10,-1),(-w+10,0)),None))
        label(cx,cy+94,"立领 × 2" if i==3 else "领座 × 2",25,ink,True)
    if i!=3:
        base=arc(w) if camp else upper[5:-5]
        a=base[-1,0]
        part(cx,cy+161,(base,neck if camp else "#47764a"),
             (curve((a+34,91),(0,55),(-a-34,91)),None))
        label(cx,cy+295,"开领领片 × 2" if camp else "翻领 × 2",25,ink,True)
    if camp:
        part(X+1860,Y+4,(f,neck),([(n,0),(n+35,d*35/(s-n)),(57,150),(57,l),(-14,l),(-14,183),(-39,102),(20,74)],None))
        label(X+2070,Y+430,"挂面 × 2",25,ink,True)
    else:
        x=X+(850 if detail else 1790)
        y=Y+(928 if detail else 467)
        ch=49 if i==3 else 65
        part(x,y,([(0,0),(cuff,0)],wrist),([(cuff,ch-9),(cuff-9,ch),(9,ch),(0,ch-9)],None))
        dot(14,ch/2)
        mark([(cuff-22,ch/2),(cuff-8,ch/2)],ink,3)
        label(x+cuff/2,y+ch+40,"袖克夫 × 4",25,ink,True)
        x=X+(1360 if detail else 1200)
        y=Y+(840 if detail else 629)
        part(x,y,([(0,17),(15,0),(30,17),(30,156),(0,156)],None))
        part(x+70,y+31,([(0,0),(14,0),(14,125),(0,125)],None))
        label(x+112,y+94,"袖衩大、小襟",23,ink,True,"lm")
        label(x+112,y+133,"各 × 2",22,muted,False,"lm")
    if detail:
        label(X+1760,Y+822,"装配核对   /   mm",28,ink,True,"lm")
        for j,t in enumerate([f"前袖窿 {length(fa):.1f}   +   后袖窿 {length(ba):.1f}   =   袖山 {length(fa)+length(ba):.1f}",
                              f"袖口 {end}   −   两道褶共 {end-cuff}   =   克夫 {cuff}",
                              f"左右前领口含搭量   +   后领口   =   领座底 {2*halfneck:.1f}",
                              "单点对前袖，双点对后袖。袖衩朝后。"]):
            label(X+1760,Y+881+j*44,t,24,muted,False,"lm")

def header(title):
    label(65,72,title,49,ink,True,"lm")
    for j,(t,c) in enumerate(zip(["肩缝","育克下缘","袖窿与袖山","领口","领座接翻领","侧缝与袖底","袖口"],[shoulder,join,arm,neck,"#47764a",side,wrist])):
        x=820+j*220
        line([(x,74),(x+40,74)],c,7)
        label(x+55,72,t,25,ink,False,"lm")

if __name__=="__main__":
    begin(4600,2180)
    header("四种衬衫   /   净样结构对照")
    label(4530,72,"同一比例绘制     ·     尺寸为示例值，单位 mm     ·     数量按面布裁片计，镜像件只画一侧",31,muted,False,"rm")
    for i,(name,note,*_) in enumerate(styles):
        x=65+i%2*2280
        y=143+i//2*982
        line([(x,y),(x+2180,y)],ink,3)
        label(x,y+58,f"0{i+1}    {name}",40,ink,True,"lm")
        label(x+2180,y+58,note,30,muted,False,"rm")
        draw(i,x,y+124)
    label(65,2120,"单点为前袖，双点为后袖。虚线表示门襟内缘、驳折线或后中线。短袖款采用整后片，挂面与前片外缘贴合。",30,muted,False,"lm")
    save("shirt-families")
    begin(2500,1510)
    header("正装衬衫   /   缝合边与裁片")
    line([(65,135),(2435,135)],ink)
    draw(0,100,196,True)
    line([(65,1350),(2435,1350)],ink)
    label(65,1401,"本例采用连裁门襟、双层育克和无褶后片。两片育克夹住后片上缘。纽扣独立安装，扣眼只在门襟定位。",29,ink,True,"lm")
    label(65,1456,"示意净样，省略缝份、折入量和衬布。袖山按零吃势配长。图中数字用于模型对照，未经真人试版。",26,muted,False,"lm")
    save("shirt-seams")
