"""Outfit blocks and individual trim. All dimensions refer to atlas.js plate rows."""
from math import sin, cos, pi, sqrt, exp, asin
from tailor import (BRASS,CLOTH,INK,LEATHER,LINEN,PAPER,SHOE,SIDES,TAU,
                    dense,lerp_curve,mix,shade)
from figure import Figure

NAVY='343a52'
ASH='564349'
CARGO='383443'
MOSS='766438'
PLUM='613744'
SLATE='414356'
GOLD='d0a254'


def front(profile,x,y,e=1.):
    """Forward depth on a superelliptic bodice panel."""
    w,r,*rest=lerp_curve(profile,y)
    dx,offset=(rest+[0,0])[:2]
    return offset+r*max(.012,1-abs((x-dx)/w)**(2/e))**(e/2)


class Wardrobe(Figure):
    def build(self):
        from human import assemble
        assemble(self)
        self.footwear()
        self.basewear()
        getattr(self,self.key+'_costume')()

    def collar(self, color=CLOTH, tie=False, stand=False, top=None):
        n=self.neck
        t=top if top else self.chin+1
        r=n*1.22+4
        self.loft('Stand collar',color,[(t,n+4,r,0,self.shift),
           (t+14,n+6,r+3,0,self.shift),(self.s-9,n+11,42)])
        if stand:
            self.line('Collar seam',shade(color,.70),[(0,t,r+self.shift+.7),
                       (0,t+14,r+self.shift+3.7),(0,self.s-9,42.7)],.75)
        else:
            for s in SIDES:
                self.patch('Collar point',color,
                       [(0,t+20,44),(s*(n+3),t+2,13),(s*(n+13),self.s-17,46),
                        (s*18,self.s+10,58),(s*6,self.s-8,52)],2)
        if tie:
            self.oval('Tie knot',INK,(0,self.s-17,52),(8,11,6))
            self.patch('Necktie',INK,[(-4,self.s-9,55),(-11,self.bust+8,61),
                (-11,self.waist-18,49),(0,self.waist-7,51),
                (11,self.waist-18,49),(11,self.bust+8,61),(4,self.s-9,55)],2)

    def shirt(self,tie=False,stand=False,loose=False):
        w=self.middle
        b=self.chest
        t=self.s
        bottom=self.waist
        self.loft('Shirt',CLOTH,[(self.chin+18,self.neck+5,28,0,self.shift),
                  (t-22,b*.76,38),(t-8,self.shoulder[0]+3,44),
                  (t+14,b+1,47),(self.bust,b+1,54),
                  (bottom-25,w+7,45),(bottom-10,w+6,46),(bottom+10,w-1,43)],
                  n=44,shape=lambda x,y,d,a:(x,y,d+min(1,abs(x)/25)*min(1,max(0,(y-t)/80))*2.7*sin(12*a+y*.02)))
        self.collar(tie=tie,stand=stand)
        if not tie:
            for y in range(t+11,bottom-6,30):
                self.button(0,y,54-8*max(0,(y-self.bust)/(bottom-self.bust)),2.3,LINEN)
        for s in SIDES:
            self.sleeve(s,CLOTH,0,puff=loose,cuff=LINEN)

    def sleeve(self,s,color,extra,puff=False,cuff=None,finish=None):
        u=self.arm+extra
        e=self.e
        w=finish or self.wr-4
        r=(15 if self.solid else 13)+extra*.81
        def folds(x,y,d,a):
            # Elbow compression from two oblique folds, smooth at upper arm.
            ang=a*s
            f=(y-e-10*sin(ang))
            delta=exp(-(f/30)**2)*sin(f*.206+.63*cos(ang))*3.5
            delta+=2*cos(5*a+.012*y)
            return x+sin(a)*delta,y+6*sin(ang)*max(0,(y-e)/(w-e)),d+cos(a)*delta
        self.limb('Sleeve',color,s,True,
             [(self.s-13,u*.40,u*.65,-6),
              (self.s-5,u*.83,u*.96,-2),
              (self.s+18,u+1,u+8),
              (e-32,u*.91,u+4),(e-8,u*.95,u+6),
              (e+20,u+1,u+4),
              (w-43,u+4 if puff else mix(u,r,.69),u+4 if puff else u-2),
              (w-23,r+10 if puff else r+3,u+4 if puff else u-2),
              (w-13,r+3,r+9),(w,r+3,r+8)],sub=4,shape=folds,n=28)
        if cuff:
            self.limb('Cuff',cuff,s,True,[(w-18,r+2,r+8),(w-15,r+3,r+9),
                        (w+4,r+2.5,r+8)],shape=lambda x,y,d,a:(x,y+6*s*sin(a),d))
        if extra>0:
            x,z=lerp_curve(self.armcurve(s),w-8)
            for i in range(3):
                self.button(x+s*(r-3-i*3.6),w-9-i*9,z+12-i*.8,2.5,BRASS if color==NAVY else shade(color,.6))

    def pants(self,color,ankle=20,wide=0,pinstripe=False):
        hip=self.p
        t=self.thigh
        knee=self.k
        end=self.a+10 if self.key!='lucian' else self.a-9
        hiprad=self.seat+3+wide*.3
        if self.key=='hale':
            end=754
        if self.key=='lucian':
            end=773
        if self.key=='porter':
            end=642
        def creases(x,y,d,a):
            side=a*(1 if x>=0 else -1)
            f=y-knee+16*sin(side)
            dw=exp(-(f/31)**2)*(2+wide*.18)*cos(f*.158)
            dw+=exp(-((y-end+25)/26)**2)*sin(y*.18+2*side)*(2+wide*.31)
            dw+=1.25*cos(7*a+.009*y)
            dw+=1.6*max(0,cos(2*a))**28
            return x+dw*sin(a),y,d+dw*cos(a)
        seat=[(self.waist-4,self.middle+4,47),(hip-20,hiprad-2,53),
              (hip+11,hiprad+2,56),(hip+46,self.hip[0]+t+5+wide*.5,51+wide*.4)]
        sec=[(hip+79,t+3+wide*.74,50+wide*.5),(knee-47,t+wide-2,42+wide),
             (knee-12,t+wide-6,36+wide),(knee+18,t+wide-8,33+wide)]
        if self.key=='porter':
            sec.extend([(619,51,50),(635,41,38),(646,33,33)])
        else:
            sec.extend([(knee+56,t+wide-6,36+wide,-2,-4),
                 (end-68,ankle+3,ankle+9),(end-33,ankle+2,ankle+8),
                 (end-14,ankle+1,ankle+7),(end,ankle,ankle+6)])
        if self.key=='hale':
            sec[-3:]=[(715,39,45),(729,34,39),(end,32,38)]
        self.trouser_block('Pressed trousers',color,seat,sec,creases,stripes=pinstripe)

    def belt(self,w,d,y,col=LEATHER,half=8):
        self.loft('Belt',col,[(y-half,w,d),(y,w+1,d+1),(y+half,w,d)],n=40,exponent=.9)
        self.line('Buckle',BRASS,[(-10,y-half+1,d+3),(10,y-half+1,d+3),
                    (10,y+half-1,d+3),(-10,y+half-1,d+3),(-10,y-half+1,d+3)],1.7,7,1)
        self.line('Tongue',BRASS,[(-1,y,d+4),(11,y,d+4)],1.3,6)

    def applique(self,name,col,pts,profile,lift=3,edge=.88):
        """Subdivide a flat pattern over the curved front of a garment.

        The concave notch must be cut from an interior diagonal. A fan
        starting from the wrong corner overlaps itself at the lapel.
        """
        def valid_fan(corners):
            (x,y),*rim=corners
            area=[(u-x)*(t-y)-(v-y)*(s-x) for (u,v),(s,t) in zip(rim,rim[1:])]
            return min(area)>0 or max(area)<0
        if not valid_fan(pts):
            pts=next(pts[i:]+pts[:i] for i in range(1,len(pts)) if valid_fan(pts[i:]+pts[:i]))
        n=7
        verts=[]
        faces=[]
        seen={}
        def vert(x,y):
            ix=(round(x,4),round(y,4))
            if ix not in seen:
                seen[ix]=len(verts)
                verts.append((x,y,front(profile,x,y,edge)+lift))
            return seen[ix]
        for i in range(1,len(pts)-1):
            a,b,c=pts[0],pts[i],pts[i+1]
            if (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])>0:
                b,c=c,b
            def at(u,v):
                return vert(*[p+((q-p)*u+(r-p)*v)/n for p,q,r in zip(a,b,c)])
            for j in range(n):
                for k in range(n-j):
                    faces.append((at(j,k),at(j+1,k),at(j,k+1)))
                    if j+k+1<n:
                        faces.append((at(j+1,k),at(j+1,k+1),at(j,k+1)))
        obj=self.mesh(name,col,verts,faces)
        mod=obj.modifiers.new('Fold thickness','SOLIDIFY')
        mod.thickness=self.scale*max(1,lift-.3)
        mod.offset=-1
        return obj

    def lapels(self,profile,col,trim,start,end,span,low=0,edge=.88):
        for s in SIDES:
            neck=self.neck
            y=self.s-5
            flap=[(s*neck,start+2),(s*span*.62,y+2),
                  (s*span,y+6),(s*span*.72,y-32)]
            self.applique('Collar velvet',trim,flap,profile,5,edge)
            lapel=[(s*neck*1.44,start+24),(s*span*.77,y+3),
                   (s*span,y+18),(s*low,end)]
            self.applique('Notch lapel',shade(col,1.16),lapel,profile,4,edge)
            seam=[]
            for j in range(9):
                x=mix(lapel[2][0],lapel[3][0],j/8)
                yy=mix(lapel[2][1],lapel[3][1],j/8)
                seam.append((x,yy,front(profile,x,yy,edge)+4.1))
            self.line('Lapel edge',shade(col,.57),seam,.86,5,1)

    def detective_costume(self):
        self.show('12','Trousers and shirt')
        self.pants('716963',21,2)
        self.belt(56,51,self.waist,SHOE)
        self.show('2','Shirt')
        self.shirt(tie=True)
        self.show('1','Exposed shirt')
        self.collar(tie=False)
        self.loft('Shirt insert',CLOTH,[(136,26,30),(157,45,42),(178,54,47),(205,48,50)])
        self.patch('Tie knot',INK,[(0,145,44),(-7,155,48),(-6,165,50),(-9,190,53),
                                    (0,212,54),(9,190,53),(6,165,50),(7,155,48)],3)
        for s in SIDES:
            self.limb('White cuff',CLOTH,s,True,[(self.wr-25,16,21),(self.wr+3,16,20)],
                      shape=lambda x,y,d,a:(x,y+6*s*sin(a),d))
        self.show('1','Chesterfield')
        profile=[(129,25,33),(148,47,45),(173,95,53),(180,98,56),(199,88,57),(232,80,61),
                 (280,73,59),(318,68,58),(379,78,60),(432,86,65),
                 (502,90,67),(573,95,71),(self.hem,103,76)]
        def cuts(y):
            gap=max(0,(213-y)/84)*.94+max(0,y-374)*.000009
            return gap,TAU-gap
        def cloth(x,y,d,a):
            return x,y-6*abs(sin(a))**2,d+min(1,max(0,(y-400)/200))*3*sin(9*a)
        self.loft('Overcoat',SLATE,profile,n=64,sub=3,shape=cloth,
                  exponent=.88,opening=cuts)
        self.loft('Velvet collar',INK,[(124,25,33),(137,35,44),(154,58,49)],
                  opening=lambda y:(.99,TAU-.99))
        self.lapels(profile,SLATE,'24222b',130,248,59,4)
        self.applique('Gorge','26242c',[(0,222),(-8,209),(-1,201),(9,208)],profile,1.5)
        for s in SIDES:
            self.sleeve(s,SLATE,6,finish=414)
            self.line('Slant pocket',shade(SLATE,.5),
                   [(s*x,y,front(profile,x,y,.88)+1.25) for x,y in [(62,346),(68,374),(74,408)]],2.3,7)
        for y in [265,318,373]:
            self.button(0,y,front(profile,0,y)+1.8,5,'322a26')
        self.line('Centre front',shade(SLATE,.61),
                  [(-10,y,r+1.3) for y,w,r in profile if y>230],1.17,n=6)
        self.line('Back seam',shade(SLATE,.65),
                  [(0,y,-r-1) for y,w,r in profile if y>136],.78)
        self.patch('Vent facing',shade(SLATE,.49),[(0,475,-67),(-11,663,-77),
                  (11,663,-80)],1)

    def hale_costume(self):
        self.show('12','Dungarees')
        self.pants(CARGO,38,11)
        self.loft('Tank top','d6c0a4',[
            (self.s-39,31,34),(self.s-25,62,42),(self.s-15,85,50),
            (self.bust,88,63),(312,71,51),(344,67,48)],
            opening=lambda y: (max(0,(202-y)*.014),TAU-max(0,(202-y)*.014)))
        # Continuous curved neckline, dark open bias at back and front seam.
        self.loft('Undershirt',CLOTH,[(151,33,37),(173,50,49),(195,71,61),(257,70,58)],
                  n=48,caps=False,shape=lambda x,y,d,a:(x,y+28*max(0,cos(a))**2*max(0,1-(y-151)/65),d))
        self.line('Neck rib','b89373',
            [(-33,160,28),(-24,174,43),(0,181,48),(24,174,43),(33,160,28)],1.36)
        self.loft('Bib',CARGO,[(199,49,10,0,57),(224,49,13,0,55),
             (274,50,14,0,52),(312,55,15,0,42),(341,64,16,0,34)],exponent=.72)
        self.loft('High waistband',CARGO,[(326,72,53),(345,74,54),(365,79,58)])
        self.patch('Chest pocket',shade(CARGO,.93),[(-35,237,71),(35,237,71),
            (35,290,65),(27,302,63),(-27,302,63),(-35,290,65)],2)
        self.line('Bib pocket seam','ae7c4f',[(-32,238,72),(-32,289,66),
                  (-26,300,64),(26,300,64),(32,289,66),(32,238,72)],.8,5,1)
        for s in SIDES:
            self.show('2','Shoulder straps')
            self.ribbon('Back strap',CARGO,[(s*46,167,-14),(s*48,176,-40),
                    (s*28,231,-62),(s*2,274,-60),(-s*25,332,-54)],19,reverse=True)
            self.show('12','Dungarees')
            self.ribbon('Bib strap',CARGO,[(s*46,167,-18),(s*45,156,3),
                     (s*43,160,35),(s*38,172,53),(s*34,200,66),(s*34,227,69)],19)
            self.line('Shoulder clip',BRASS,[(s*22,199,69),(s*46,202,69),
                    (s*45,211,69),(s*21,208,69),(s*22,199,69)],1.65,7,1)
            self.button(s*33,224,69,4)
            self.button(s*61,336,32,4.2)
            # Fold the return inside the ankle. Taper the hidden trouser
            # leg before bending or grading these pieces together.
            self.limb('Turnup','8b7464',s,False,[(731,41,49),(725,46,54),(730,48,56),
                        (756,47,55),(765,44,52),(763,39,47),(754,36,42)],n=32,sub=2,caps=False,
                       shape=lambda x,y,d,a:(x,y+4*sin(a*2+s)+1.6*cos(a*5),d))
        self.show('1','Work jacket')
        col='455571'
        shell=[(132,34,40),(155,68,55),(180,115,63),(220,106,75),
               (270,96,75),(311,89,70),(356,93,67),(384,104,73),(405,105,75)]
        def gap(y):
            g=.49+max(0,y-302)*.0029
            return g,TAU-g
        self.loft('Work collar stand',shade(col,.88),[(121,32,36,0,3),(129,35,37,0,3),(151,50,48,0,1),(164,72,56,0,0)],
            n=44,opening=lambda y:(.79,TAU-.79))
        self.loft('Jacket',col,shell,opening=gap,n=54,
           shape=lambda x,y,d,a:(x+sin(a)*2*cos(11*a+y*.025),y-3*cos(8*a)*min(1,(y-132)/43),d+cos(a)*3*sin(10*a+y*.034)))
        self.loft('Back yoke',shade(col,1.21),[(154,70,57),(181,115,66),(192,115,69)],
                   opening=lambda y:(pi*.52,1.48*pi),shape=lambda x,y,d,a:(x,y+8*cos(a*3),d))
        for s in SIDES:
            self.limb('Rolled jacket sleeve',col,s,True,
                   [(166,17,28,-5),(181,34,40,-3),(220,37,44),(244,35,43),
                    (255,43,46),(270,41,50),(284,38,45),(299,35,44),(309,33,43)],
                   n=32,sub=3,shape=lambda x,y,d,a:(x,y+6*s*sin(a)+3*sin(3*a),d))
            # Two folded returns with a hollow mouth. The last ring rolls
            # inward to meet the forearm instead of closing with a solid disc.
            def folds(x,y,d,a):
                h=(s*sin(a)*7+3*sin(2*a+.045*y))
                return x+1.5*sin(a*5),y+h,d+1.3*cos(a*6)
            self.limb('Rolled lining','b1997e',s,True,[(270,37,42),(275,41,48),
                  (287,39,46),(290,36,43),(294,41,46),(309,39,43),(318,37,42),
                  (320,34,39),(317,29,34),(307,25,29)],n=36,sub=2,caps=False,shape=folds)
            self.limb('Cuff shadow','59433a',s,True,[(313,31,35),(310,24,25),(303,20,20)],
                      n=32,caps=False,shape=folds)
            self.patch('Work collar',shade(col,1.13),[(s*26,128,23),(s*49,147,47),
                      (s*73,177,57),(s*46,171,63),(s*34,195,66)],3)
            self.applique('Flap',shade(col,1.15),
                        [(s*56,207),(s*89,207),(s*87,226),(s*72,236),(s*55,227)],shell,4,1.)
            self.button(s*72,224,front(shell,72,224)+5,3.8,'ae8252')
            edge=[]
            for y in (165,193,228,257,290,324,357,384,403):
                a=gap(y)[0]+.035
                w,r=lerp_curve(shell,y)
                edge.append((s*w*sin(a),y,r*cos(a)+2))
            self.line('Button band',shade(col,.76),edge,2.3)
        for j in range(1,9):
            x,y,z=edge[j]
            self.button(-x-4,y,z,3.6,'a58055')
        self.belt(79,63,358,LEATHER,11)
        self.show('1','Waist rag')
        self.loft('Tied towel',CLOTH,[(369,6,5,-51,51),(389,12,9,-55,58),
             (436,20,12,-60,64),(485,25,14,-62,66),(515,26,9,-64,62)],
             n=30,shape=lambda x,y,d,a:(x,y+max(0,(y-432)/82)*(13*sin(a)+8*cos(a*3)),
                                      d+4*sin(a*5+y*.018)))
        self.oval('Towel loop',LINEN,(-52,375,56),(10,11,7))

    def quer_costume(self):
        self.show('12','Split culottes')
        col='473835'
        def crease(x,y,d,a):
            amount=min(1,(y-320)/240)
            # Front pleats are ridges in a single umber cloth. Their light side
            # must change with illumination, so keep all faces the same colour.
            f=abs(x)
            phase=(a+.057*sin(f*.04+y*.018))*(1 if x>0 else -1)
            fold=7*(2/pi)*asin(sin(10*phase+.26))+1.85*cos(6*phase)
            return (x+1.9*amount*sin(a)*fold*.36,
                    y-max(0,(y-520)/145)*(11*sin(a)*(1 if x>0 else -1)+5*sin(a)**2),
                    d+amount*fold*cos(a))
        self.trouser_block("Split leg",col,[(303,44,44),(339,64,52),(377,79,58),(410,86,60)],
              [(434,45,60),(504,52,64),(570,59,67),(627,66,72),(663,70,76)],
              crease,[(47,0),(55,0),(63,0),(71,0),(76,0)])
        self.belt(48,46,305,LEATHER,8)
        self.show('2','Blouse')
        self.shirt(stand=True,loose=True)
        self.show('1','Bolero')
        for s in SIDES:
            self.sleeve(s,MOSS,3.7,finish=373)
            self.limb('Cream sleeve cuff',CLOTH,s,True,[(356,14,17),(373,15,18),
                      (391,14,17)],shape=lambda x,y,d,a:(x,y+6*s*sin(a),d))
        shell=[(144,29,34),(165,70,46),(186,69,52),(219,61,61),(244,56,53),
               (275,46,47),(296,50,49)]
        self.loft('Cropped jacket',MOSS,shell,n=48,exponent=.88,
           shape=lambda x,y,d,a:(x,y+max(0,(y-256)/40)*4*sin(a)**2,d))
        self.applique('Diagonal lapel',shade(MOSS,1.13),[(-41,186),(-13,157),
                       (37,229),(-22,201)],shell,4)
        self.applique('Lower lapel',shade(MOSS,1.07),[(12,184),(28,162),
                       (40,193),(25,207)],shell,3)
        self.line('Asymmetric closure',shade(MOSS,.48),
            [(x,y,front(shell,x,y,.88)+1.1) for x,y in [(35,228),(29,248),(25,269),(26,296)]],1)
        for s in SIDES:
            for j in range(3):
                y=205+j*32
                x=s*(33-5*j)
                self.button(x,y,front(shell,x,y,.88)+3,5,'382826')
        self.scarf()

    def scarf(self):
        self.show('1','Scarf')
        red='a43225'
        for i in range(3):
            self.loft('Scarf coil '+str(i+1),shade(red,.85+.09*i),
                   [(130+i*9,35+i*6,39+i*7),(140+i*9,44+i*6,46+i*7),
                    (150+i*9,42+i*7,49+i*8),(153+i*9,39+i*7,44+i*8)],
                   n=40,shape=lambda x,y,d,a:(x,y+6*sin(2*a+i)+4*cos(a),d))
        self.oval('Knot',red,(36,154,-18),(18,16,21))
        for i in (0,1):
            path=[(36,154,-21,12),(62,155,-63,15),(83,173,-94,17),
                  (120,193+i*32,-118-i*10,21),(156-6*i,215+i*45,-129,15),
                  (180-18*i,251+i*50,-134,1)]
            rows=[]
            for x,y,z,w in dense(path,5):
                rows.append([(x+u*w*.14,y+u*w,z+4*sin(5*u+x*.05)) for u in (-1,-.5,0,.5,1)])
            tail=self.grid('Scarf tail '+str(i+1),shade(red,1-i*.14),rows,reverse=True)
            thick=tail.modifiers.new('Wool return','SOLIDIFY')
            thick.thickness=.003

    def waistcoat(self,col):
        t=self.s
        w=self.waist
        h=self.middle
        shell=[(t-44,self.neck+5,32),(t-24,self.chest,48),(t+2,self.chest+9,56),
               (self.bust,self.chest+8,61),(w-29,h+9,58),(w,h+10,57),(w+39,h+13,58)]
        def cut(y):
            a=max(0,(t+33-y)/73)*1.12+max(0,(y-w-22)/17)*.21
            return a,TAU-a
        self.loft('Waistcoat',col,shell,opening=cut,n=52,
           shape=lambda x,y,d,a:(x,y+max(0,(y-w)/39)*(10-27*abs(abs(sin(a))-.18)),d))
        for i in range(4):
            y=mix(t+45,w-4,i/3)
            self.button(3,y,front(shell,3,y)+1,3.25)
        chain=[]
        for i in range(23):
            u=i/22
            x=mix(-h*.73,h*.47,u)
            y=w-7+20*sin(pi*u)
            chain.append((x,y,front(shell,x,y)+5.5))
        self.line('Watch chain',BRASS,chain,1.35,n=6,sub=1)
        for j in range(0,23,2):
            self.oval('Chain glint',GOLD,chain[j],(1.45,1.5,1.2),8,5)
        for s in SIDES:
            hem=[]
            for j in range(15):
                a=s*mix(.22,1.08,j/14)
                x=(h+13)*sin(a)
                y=w+39+(10-27*abs(abs(sin(a))-.18))
                hem.append((x,y,59*cos(a)))
            self.line('Waistcoat piping',BRASS if self.key=='lucian' else SHOE,hem,1,n=6,sub=1)

    def lucian_costume(self):
        self.show('12','Host suit')
        self.pants('523642',18,0)
        self.waistcoat('55303c')
        self.show('2','Bloused shirt')
        self.collar(stand=True)
        self.loft('Shirt inset',CLOTH,[(116,22,28),(151,57,42),(190,65,51),(220,55,46)])
        for s in SIDES:
            self.sleeve(s,CLOTH,0,puff=True,cuff=LINEN)
        self.show('1','Cravat')
        self.collar(stand=True)
        self.loft('Shirt front',CLOTH,[(124,23,32),(153,52,43),(193,44,52),
                  (226,40,46)])
        for s in SIDES:
            self.patch('Bow leaf',CLOTH,[(s*4,141,71),(s*21,131,57),(s*40,151,62),
                      (s*27,177,72),(s*10,163,71),(s*3,150,73)],3)
            self.patch('Silk return','b99b78',[(s*5,145,74),(s*23,151,70),
                         (s*26,169,73),(s*17,158,73)],1)
            self.line('Silk edge','f6dfb8',[(s*8,144,73,.42),(s*24,138,65,1.4),
                      (s*39,151,63,.52)],.9)
            self.line('Cravat fold',LINEN,[(s*5,143,73),(s*19,153,73),
                      (s*31,165,66)],1.45)
            self.ribbon('Cravat tail',CLOTH,[(s*4,149,63),(s*7,175,67),
                      (s*11,195,71),(s*12,211,69)],19)
            self.limb('Shirt cuff',CLOTH,s,True,[(383,15,18),(408,15,21)],
                      shape=lambda x,y,d,a:(x,y+5*s*sin(a),d))
        self.oval('Cravat knot',LINEN,(0,144,72),(8,9,7))
        self.show('1','Frock coat')
        shell=[(116,29,37),(138,55,50),(163,88,55),(218,81,68),
               (278,68,63),(304,67,65),(385,88,70),(489,111,79),(632,136,87)]
        def cut(y):
            a=.50+max(0,(222-y)/106)*.5+max(0,y-300)*.00021
            return a,TAU-a
        def tail(x,y,d,a):
            v=max(0,(y-360)/272)
            return x+v**2*(6*sin(3*a)-5),y-v*(72*cos(a)+7*sin(3*a)+6*sin(a)),d+v*5*cos(a*10)-v*10
        # Split the back along its seam. The cutaway front edge is shorter than the back.
        for s in SIDES:
            def side_open(y):
                a=cut(y)[0]
                slit=max(0,y-480)*.00030
                return (a,pi-slit) if s>0 else (pi+slit,TAU-a)
            self.loft('Cutaway skirt',PLUM,shell,n=32,sub=4,shape=tail,opening=side_open,exponent=.88)
            self.sleeve(s,PLUM,4.5,finish=396)
            for y in (266,299):
                self.button(s*43,y,front(shell,43,y,.88)+2,3.9,BRASS)
        self.lapels(shell,PLUM,'2e2028',117,259,76,33)
        self.show('1','Shoulder mantle')
        mantle=[(111,24,31),(134,46,47),(157,89,58),(174,103,66),(202,118,74),
                (230,134,83),(251,144,89)]
        def wave(x,y,d,a):
            f=min(1,max(0,(y-150)/101))
            return (x+4*f*sin(a)*cos(10*a), y+5*f*cos(7*a)-4*f*abs(sin(a)),
                    d+6*f*cos(a)*cos(10*a))
        def front_gap(y):
            a=.89-max(0,(y-112)/140)*.62
            return a,TAU-a
        self.loft('Mantle',shade(PLUM,1.08),mantle,n=72,sub=3,shape=wave,opening=front_gap)
        for i,y in enumerate([241,247]):
            rows=[]
            for t in [y-1,y+1]:
                w,r=lerp_curve(mantle,t)
                lo,hi=front_gap(t)
                row=[]
                for j in range(73):
                    a=mix(lo,hi,j/72)
                    row.append(wave((w+1.6)*sin(a),t,(r+1.7)*cos(a),a))
                rows.append(row)
            self.grid('Gold braid '+str(i+1),GOLD,rows)

    def porter_costume(self):
        self.show('12','Work trousers')
        self.pants('493f3b',38,16)
        self.show('2','Crossed undershirt')
        self.loft('Work shirt',CLOTH,[(154,32,35),(172,82,43),(204,94,56),
                   (255,90,62),(316,84,59),(359,74,56)])
        self.belt(80,60,366,SHOE,13)
        self.line('Cross-over',LINEN,[(31,151,19),(24,183,44),
                  (7,205,58),(-33,280,61),(-53,354,44)],6.4,10,flat=.44)
        for s in SIDES:
            self.limb('Rolled undershirt sleeve',CLOTH,s,True,[(177,13,20,-6),
                      (193,35,42),(225,35,45),(251,32,43)])
        self.show('1','Happi and crest')
        blue='374760'
        profile=[(145,33,37),(171,80,46),(189,107,54),(225,98,63),
                 (279,99,68),(335,88,63),(355,75,60),(379,80,60),
                 (425,109,69),(488,119,78),(527,126,84)]
        self.loft('Happi',blue,profile,n=64,sub=3,exponent=.89,
           shape=lambda x,y,d,a:(x,y+max(0,(y-434)/93)*5*cos(8*a),
                     d+cos(a)*max(0,(y-350)/177)*5*sin(12*a)))
        self.applique('Wrap',CLOTH,[(-29,157),(0,194),(31,153),(0,233)],profile,3)
        self.applique('Collar fold',NAVY,[(-51,166),(-28,145),(19,233),(0,289)],profile,5)
        self.applique('Crossed band','262939',[(31,146),(55,160),
                         (-21,358),(-46,358)],profile,7)
        for s in SIDES:
            self.limb('Wide work sleeve',blue,s,True,
                [(180,20,30,-5),(204,39,46),(247,36,42),(267,43,51),
                 (282,32,38),(293,29,34)],n=28)
            self.limb('Canvas return','bba383',s,True,
                [(261,43,49),(269,49,54),(286,46,52),(309,46,51),(321,42,47)],
                n=28,shape=lambda x,y,d,a:(x,y+16*s*sin(a)+4*sin(3*a),d))
        for i in range(4):
            band=[]
            for j in range(17):
                a=(i+j/16)*pi/2+.055-.11*j/16
                row=[]
                for r in (33,40,47):
                    x=r*cos(a)
                    y=224+r*sin(a)
                    row.append((x,y,-front(profile,x,y,.89)-2.8))
                band.append(row)
            self.grid('Broken ring',PAPER,band,reverse=True)
        self.loft('Sash','685041',[(347,81,65),(363,84,68),(381,87,68)],exponent=.87)
        for j in range(3):
            self.line('Rope coil','b7905b',[(82*sin(i*TAU/48),
                       352+j*10+4*sin(i*TAU/24+j),68*cos(i*TAU/48)) for i in range(49)],5.6,8,1)
        self.oval('Knot','b59266',(-16,366,73),(15,14,12))
        for i in (-1,1):
            self.line('Hanging cord','b08a5b',[(-15+i*6,374,75),(-18+i*5,401,81),
                       (-23+i*10,430+17*i,85)],5)
        self.loft('Headband',LINEN,[(54,48,59,0,2),(64,49,60,0,2),(73,48,59,0,2)],
                  shape=lambda x,y,d,a:(x,y+6*sin(a)+2*sin(2*a),d))
        for s in SIDES:
            self.ribbon('Tie end',CLOTH,[(-13,60,-49),(-22,70,-58),
                     (-33+s*12,103+s*13,-54),(-40+s*14,122+s*10,-48)],15,reverse=True)

    def shoulder_bag(self,small=False):
        self.show('1','Shoulder bag')
        dx=-70 if small else -79
        y=422 if small else 416
        col='7c4e31' if small else '9b633a'
        band=15 if small else 14
        self.ribbon('Satchel strap',col,[(46,self.s-33,-6),(42,self.s-26,46),
                    (31,self.s+12,62),(19,self.s+50,67),(-11,306,61),(-43,363,62),
                    (dx,399,60)],band)
        self.ribbon('Rear strap',col,[(46,self.s-33,6),(42,self.s-26,-46),
                     (22,self.s+31,-64),(-11,304,-61),(-43,365,-63),
                     (dx,392,-53),(-85,406,21)],band,reverse=True)
        self.loft('Bag',col,[(y-47,25,15,dx+5,50),(y-39,31,18,dx+4,50),
                   (y+33,31,18,dx,52),(y+44,27,16,dx,52)],exponent=.32)
        self.patch('Bag flap',shade(col,1.17),[(dx-27,y-41,70),(dx+32,y-41,70),
                   (dx+30,y-13,73),(dx+24,y-7,73),(dx-28,y-7,73)],3)
        self.button(dx+4,y-10,74,3.65)
        self.patch('Clasp',LEATHER,[(dx,y-16,74),(dx+9,y-16,74),
                   (dx+8,y+20,74),(dx,y+20,74)])
        self.line('Clasp edge',BRASS,[(dx-1,y,76),(dx+10,y,76),(dx+10,y+10,76),
                  (dx-1,y+10,76),(dx-1,y,76)],1.55,7,1)

    def student_costume(self):
        self.show('12','School trousers')
        self.pants('393437',27,5)
        self.show('2','Band collar')
        self.belt(57,53,335)
        self.shirt(stand=True,loose=True)
        self.show('1','Tunic')
        col='333239'
        shell=[(150,28,31),(173,71,48),(191,79,52),(234,66,57),
               (313,59,56),(377,74,61),(450,81,66)]
        self.loft('Uniform',col,shell,exponent=.86,n=48)
        self.collar(col,stand=True)
        for s in SIDES:
            self.sleeve(s,col,4,finish=399)
            self.limb('Cuff',CLOTH,s,True,[(381,13,16),(407,14,18)],shape=lambda x,y,d,a:(x,y+6*s*sin(a),d))
            self.applique('Pocket',shade(col,1.16),[(s*25,358),(s*59,354),
                          (s*70,380),(s*25,377)],shell,3)
        self.line('Opening',INK,[(0,y,r+1) for y,_,r in shell],1)
        for y in range(176,376,39):
            self.button(0,y,front(shell,0,y)+1.6,5)
        self.shoulder_bag()

    def conductor_costume(self):
        self.show('12','Uniform skirt')
        self.loft('Underpleat',shade(NAVY,.85),
                  [(369,76,53),(500,88,69),(777,106,86)],n=40)
        def box_pleat(x,y,d,a):
            amt=min(1,max(0,(y-330)/365))
            z=4*cos(12*a)+6*min(0,abs(sin(a))*6-1)
            return x,y+3*cos(4*a),d+z*amt*cos(a)
        self.loft('Box pleats',NAVY,
           [(319,50,48),(354,73,52),(413,89,65),(563,106,76),(748,125,93)],
           shape=box_pleat,opening=lambda y:(max(.02,(y-362)/3620),TAU-max(.02,(y-362)/3620)),
           n=64,sub=4)
        self.show('2','Shirt')
        self.shirt(tie=True,loose=True)
        self.loft('Waistband',NAVY,[(316,56,49),(334,57,51)])
        self.show('1','Duty jacket')
        self.loft('Shirt inset',CLOTH,[(159,27,35),(183,42,48),(233,41,54)])
        self.collar()
        self.patch('Tie',INK,[(0,177,49),(-8,191,51),(0,233,56),(8,191,51)])
        profile=[(158,26,32),(179,54,44),(195,82,52),(241,71,60),
                 (318,58,51),(380,81,67),(441,92,71)]
        def gap(y):
            a=max(0,(231-y)/83)*1.12
            return a,TAU-a
        self.loft('Duty tunic',NAVY,profile,n=48,exponent=.88,opening=gap)
        self.lapels(profile,NAVY,'282937',162,246,43,6)
        for s in SIDES:
            self.sleeve(s,NAVY,4.5,finish=408)
            self.limb('Shirt cuff',LINEN,s,True,[(391,14,18),(416,14,18)],shape=lambda x,y,d,a:(x,y+6*s*sin(a),d))
            self.applique('Pocket',shade(NAVY,1.1),[(s*40,354),(s*70,357),
                           (s*76,380),(s*35,377)],profile,3)
        for i in range(4):
            y=246+36*i
            self.button(5,y,front(profile,5,y)+1,5)
        self.loft('Duty belt',shade(NAVY,.68),[(311,63,55),(328,64,56)])
        self.loft('Nape',NAVY,[(155,29,43),(186,65,52),(209,70,55)],opening=lambda y:(1.14,TAU-1.14))
        self.shoulder_bag(True)
        self.show('1','Peaked cap')
        self.loft('Cap crown',NAVY,[(23,36,37),(32,56,57),(48,60,64),(65,45,49)])
        self.loft('Cap band',INK,[(56,49,55),(72,43,53)])
        self.oval('Peak',SHOE,(0,72,45),(45,5,35),32,10)
        self.oval('Badge',BRASS,(0,45,64),(10,11,5))
        self.oval('Badge boss',GOLD,(0,45,68),(7,8,2))

    def official_costume(self):
        col='917259'
        self.show('12','Town suit')
        self.pants('846f5f',26,4,True)
        self.waistcoat('503f36')
        self.collar()
        self.patch('Small knot',INK,[(0,149,48),(-10,166,51),(-6,183,53),(-8,205,55),(0,222,57),(8,205,55),(6,183,53),(10,166,51)])
        self.loft('Bib',CLOTH,[(143,24,31),(167,61,42),(210,55,49),(228,45,50)])
        self.show('2','Shirtsleeves')
        for s in SIDES:
            self.sleeve(s,CLOTH,1,puff=True,cuff=LINEN)
        self.show('1','Town coat')
        profile=[(138,28,37),(155,56,51),(177,90,56),(224,88,66),
                 (300,76,66),(371,92,69),(454,98,73),(657,120,85)]
        def gap(y):
            a=.27+max(0,257-y)*.005
            return a,TAU-a
        self.loft('Topcoat',col,profile,n=64,exponent=.88,opening=gap,
           shape=lambda x,y,d,a:(x,y+7*cos(a),d+max(0,y-407)*.014*sin(a*11)))
        self.lapels(profile,col,shade(col,.84),139,299,63,25)
        for s in SIDES:
            self.sleeve(s,col,5,finish=405)
            self.limb('Shirt cuff',CLOTH,s,True,[(389,14,18),(414,14,18)],shape=lambda x,y,d,a:(x,y+6*s*sin(a),d))
            self.applique('Welt flap',shade(col,1.13),[(s*58,359),(s*82,365),
                  (s*88,397),(s*55,389)],profile)
        for y in (250,314,371):
            self.button(-39,y,front(profile,39,y,.88)+2,5,SHOE)
        self.show('1','Bowler')
        self.loft('Bowler',SHOE,[(18,12,19),(22,27,38),(31,43,56),(52,47,66),(64,46,62)])
        self.loft('Hat band',INK,[(47,48,67),(61,48,65)])
        self.oval('Brim',SHOE,(0,62,1),(57,5,69),38,9)

    def elder_costume(self):
        silk='c18540'
        self.show('12','Striped kimono')
        profile=[(161,28,39),(184,66,54),(203,86,59),(274,76,71),
                 (309,67,64),(352,75,69),(402,92,72),(498,96,76),(634,91,71),(779,93,69)]
        self.loft('Robe',silk,profile,n=60,exponent=.86)
        self.applique('Linen inset',CLOTH,[(-25,166),(25,166),(0,213)],profile,2.3)
        self.applique('Inner collar',shade(silk,1.14),[(-35,174),(-23,164),
                       (17,220),(8,255)],profile,4)
        self.applique('Crossed collar',shade(silk,1.17),[(28,163),(43,181),
                        (-30,304),(-50,302)],profile,6)
        for j in range(40):
            a=(j+.5)*TAU/40
            path=[((w+1)*sin(a)*abs(sin(a))**(-.14),y,
                   (r+.85)*cos(a)*abs(cos(a))**(-.14)) for y,w,r in dense(profile,4)]
            self.line('Stripe',shade(silk,.63),path,.56,4,1)
        self.line('Overlapping edge',shade(silk,.53),[(x,y,front(profile,x,y,.86)+1.7)
                  for x,y in dense([(-56,375),(-44,472),(5,557),(42,603),(90,681)],5)],1.5)
        self.loft('Obi',LEATHER,[(285,76,72),(318,75,72),(351,77,74)],exponent=.85)
        self.loft('Obi cord',SHOE,[(314,78,74),(320,78,75),(324,78,74)],exponent=.85)
        self.oval('Obi knot',LEATHER,(0,320,-73),(53,31,11))
        for s in SIDES:
            self.limb('Kimono sleeve',silk,s,True,[(190,14,24,-7),
                      (218,31,42),(253,36,54),(324,37,55),
                      (391,31,46,-19),(418,28,35,-29),(471,24,33,-45),
                      (510,17,25,-48),(524,6,16,-49)],
                      n=36,shape=lambda x,y,d,a:(x,y+12*cos(a),d-max(0,y-340)*.37))
        self.show('1','Fringed shawl')
        wool='536073'
        def cut(y):
            a=max(.115,.72-(y-152)*.00185)
            return a,TAU-a
        def drape(x,y,d,a):
            v=max(0,(y-168)/280)
            return (x, y+v*(74-183*abs(sin(a)))+10*v*cos(4*a),
                    d*(1 + (.45 if d<0 else .07)*sin(a)**2) + cos(a)*sin(v*19+4*cos(a))*(v+1)*4)
        profile=[(155,39,46),(177,85,68),(206,105,80),
                 (281,154,103),(362,178,116),(450,195,124)]
        self.loft('Mantle',wool,profile,n=84,sub=6,shape=drape,opening=cut)
        for j in range(56):
            a=mix(*cut(450),j/55)
            x,y,d=drape(195*sin(a),450,124*cos(a),a)
            self.line('Tassel',shade(wool,.76+.2*sin(j)),[(x,y,d,2.9),
                       (x+2,y+20,d-1,3.3),(x-2,y+48+8*sin(j),d,2.9),
                       (x-1,y+54+8*sin(j),d,4.1)],n=7,sub=3)
