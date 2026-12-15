"""Garment measurements and joint guides in plate pixels for the city cast."""
from math import sin, cos, pi, sqrt, exp
from tailor import (Tailor, SIDES, FORM, ETCH, PAPER, INK, TAU, dense, lerp_curve,
                    LINEN, BRASS, SHOE, CLOTH, LEATHER, material,
                    mix, shade, power)

from dimensions import Measurements


class Figure(Measurements, Tailor):
    def __init__(self, person):
        Measurements.__init__(self,person)
        Tailor.__init__(self,person)
        self.anatomy = [
            (self.chin+11,self.neck+1,self.neck*1.25,0,self.shift),
            (self.s-31,self.neck+7,max(26,self.neck*1.36),0,4),
            (self.s-19,self.chest*.8,32,0,-3),
            (self.s-9,self.shoulder[0]+3,39,0,-3),
            (self.s+12,self.chest+4,43,0,-2),
            (self.bust,self.chest,44+(self.chest-55)*.35,0,1),
            (mix(self.bust,self.mid,.56),mix(self.chest,self.middle,.61),40+(self.middle-42)*.35,0,0),
            (self.mid,self.middle,37+(self.middle-42)*.45,0,1),
            (mix(self.mid,self.p,.60),mix(self.middle,self.seat,.64),44+(self.seat-60)*.4,0,0),
            (self.p,self.seat,49+(self.seat-60)*.35,0,-2),
            (self.p+22,self.seat*.94,47,0,-3),
            (self.p+37,self.seat*.70,36,0,-2),
            (self.p+48,self.seat*.3,23,0,-1),
        ]

    def limb(self, name, color, s, arm, section, **kw):
        path=self.armcurve(s) if arm else self.legcurve(s)
        def expand(row):
            y,w,d,*shift=row
            x,z=lerp_curve(path,y)
            return (y,w,d,x+(s*shift[0] if shift else 0),z+(shift[1] if len(shift)>1 else 0))
        return self.loft(name,color,[expand(row) for row in section],**kw)

    def footwear(self):
        k=self.key
        for s in SIDES:
            x=s*self.ankle[0]
            f=self.foot
            a=self.a
            self.show('12','Footwear')
            boot=k in ('hale','porter','quer','conductor')
            spat=k=='lucian'
            tabi=k=='elder'
            wide=1.15 if self.solid else .94 if self.female else 1
            hide=LEATHER if self.solid else LINEN if tabi else SHOE
            boot_top=a-(46 if k=='quer' else 23 if boot else 24 if spat else -13)
            sole=8 if boot else 5
            def angle(u,y,d,b):
                return u+s*d*.16,y,d
            def shoe(name,color,profile,shape=1.):
                return self.loft(name,color,[(y,w*wide,d,x,z) for y,w,d,z in profile],
                                 shape=angle,exponent=shape,n=32)
            # Thin welt, separate heel block, and a rounded toe break.
            leather='453529' if boot or tabi else '211e21'
            arch=6 if k=='quer' else 4 if boot else 3
            shoe('Stacked sole',leather,[(f-sole-4,22,55,27),(f-sole,24,56,27),
                         (f-arch,24,56,27),(f-arch+1,23,55,27)],.79)
            shoe('Heel lift',leather,[(f-arch-1,21,19,-8),(f-.8,20.5,18.8,-8),(f,20,18,-8)],.65)
            shoe('Fore sole',leather,[(f-arch-1,23.5,29,52),(f-1,22.4,28,52),
                                       (f,21.5,27.5,52)],.84)
            edge='b28759' if self.solid else '735338' if boot else '635044'
            if not tabi:
                self.line('Sole trim',edge,[(x+s*(27+56*cos(t))*.16+24*wide*power(sin(t),.79),
                         f-sole-.5,27+56*power(cos(t),.79)) for t in [j*TAU/40 for j in range(41)]],
                         .78 if boot else .55,n=5,sub=1)
            shoe('Vamp',hide,[(a+5,18,23,1),(f-35,19,30,6),(f-26,19.8,44,17),
                    (f-21,21.3,51,24),(f-15,22.5,54,26),(f-sole,22.6,55,27)],.85)
            if boot or spat:
                shoe('Spat' if spat else 'Boot quarter',CLOTH if spat else hide,
                    [(boot_top,23 if spat else 20,30 if spat else 24,1),(boot_top+6,23 if spat else 20,30 if spat else 24,1),(a+8,21,27,0),
                     (f-34,22,35,5),(f-25,23,46,11)])
                shoe('Welt',LEATHER if self.solid else INK,
                    [(boot_top-.8,23.3 if spat else 20.3,30.4 if spat else 24.4,1),
                    (boot_top+2,23.6 if spat else 20.6,30.6 if spat else 24.6,1)])
            if spat:
                for t in range(5):
                    self.button(x+s*13,boot_top+7+t*9,28.5,1.6,SHOE)
            elif tabi:
                for sign in SIDES:
                    self.line('Sandal strap',LEATHER,
                       [(x+s*12,f-12,84),(x+sign*10+s*9,f-25,61),
                        (x+sign*22+s*5,f-32,34),(x+sign*23,f-12,10)],2.7)
            else:
                lace='c0935e' if self.solid else '8f7b60'
                for j in range(6 if boot else 3):
                    y=boot_top+7+j*9 if boot else f-35+j*4
                    d=25+(max(0,y-(f-46))**1.27)*.73 if boot else 38+j*8
                    for side in SIDES:
                        self.line('Lace',lace,
                                  [(x+side*9+s*d*.16,y,d-1),
                                   (x+s*d*.16,y+2,d+1.6),
                                   (x-side*9+s*d*.16,y+5,d+1)],.71,n=5,sub=2)
            if k=='quer':
                self.limb('Stocking','443a37',s,False,[(self.k,22,28),(self.k+62,24,31,0,-6),
                         (a-58,16,22),(a,14,17)])
            if k=='porter':
                for j in range(8):
                    y=638+j*17
                    r=33-1.75*j
                    self.limb('Puttee','b8956d' if j%2 else 'bfa17b',s,False,
                              [(y,r+2,r+8),(y+11,r,r+6),(y+21,r,r+6)],
                              shape=lambda x,y,d,b:(x,y+4*sin(b+.7*j),d))
            if tabi:
                self.limb('Sock',CLOTH,s,False,[(a-30,17,21),(a+12,16,21)])

    def basewear(self):
        self.show('3','Study wear')
        top='ead7b2'
        bottom='52423b' if not self.female else '393542'
        # Fold the lower edge back into the same jersey. No intersecting
        # cylinder or end cap across the waistband of the shorts.
        self.loft('Cotton jersey',top,[(y,w+2,r+2,x,z) for y,w,r,x,z in self.anatomy[1:8]]
                   +[(self.p-39,self.seat-3,52),(self.p-31,self.seat+1,55),
                     (self.p-29,self.seat+2.5,56),(self.p-19,self.seat+4,58),
                     (self.p-17,self.seat+3.6,57.5)],n=32)
        self.trouser_block('Training shorts',bottom,[(self.p-25,self.seat-4,50),
                            (self.p,self.seat,53),(self.p+40,self.hip[0]+self.thigh+5,53)],
                           [(self.p+62,self.thigh+2,50),
                            (self.k-62,self.thigh*.92,43),(self.k-18,self.thigh*.82,37)])
        for s in SIDES:
            if self.key=='elder':
                self.limb('Cotton sleeve',top,s,True,[(self.s-7,21,25),
                   (self.s+25,29,33),(self.e,23,24),(self.wr,14,17)])
            else:
                if not self.solid:
                    self.limb('Tee sleeve',top,s,True,
                       [(self.s-13,13,20,-7),(self.s+7,self.arm+6,self.arm+7),
                        (self.s+57,self.arm+8,self.arm+9)],
                       shape=lambda x,y,d,b:(x,y+7*s*sin(b),d))

    def trouser_block(self,name,col,seat,legs,crease=None,positions=None,stripes=False):
        """Transition from one waist to two tubes using a narrowing central seam.

        The upper half-ellipse ends on the midsagittal plane. At the fork the arc
        becomes a complete leg loop. Each inseam stays on the medial side.
        """
        split,outer,depth=seat[-1]
        start=seat[0][0]
        n=44
        for s in SIDES:
            rows=[]
            for j in range(24):
                u=j/23
                y=mix(start,split,u)
                w,r=lerp_curve(seat,y)
                p=max(0,(u-.41)/.59)
                a=(1-sqrt(max(0,1-p*p)))*pi/2
                radius=w/(1+sin(a))
                shift=w-radius
                row=[]
                for i in range(n+1):
                    b=mix(-a,pi+a,i/n)
                    x=s*(shift+radius*sin(b))
                    z=r*cos(b)
                    if crease:
                        _,_,new_d=crease(x,y,z,s*b)
                        z=mix(z,new_d,u*.6)
                    row.append((x,y,z))
                rows.append(row)
            low=[(split,outer/2,depth,outer/2,0)]
            for j,vals in enumerate(legs):
                y,w,r,*off=vals
                x,d=lerp_curve(self.legcurve(1),y)
                if positions:
                    x,d=positions[j]
                low.append((y,w,r,x+(off[0] if off else 0),d+(off[1] if len(off)>1 else 0)))
            for y,w,r,mid,d in dense(low,4)[1:]:
                row=[]
                for i in range(n+1):
                    b=mix(-pi/2,1.5*pi,i/n)
                    x=s*(mid+w*sin(b))
                    z=d+r*cos(b)
                    row.append(crease(x,y,z,s*b) if crease else (x,y,z))
                rows.append(row)
            self.grid(name,col,rows,reverse=s<0)
            if stripes:
                for i in range(5,21,3):
                    self.line('Pinstripe',shade(col,.73),
                              [(row[i][0],row[i][1],row[i][2]+.35) for row in rows],.55,5,1)
