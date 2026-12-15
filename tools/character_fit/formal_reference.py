"""Comparative illustrations only. See formal-reference.md for plate numbers."""
import numpy as np
import shirt_patterns as a

ink, grey, blue, green, red, gold, plum = a.ink, a.muted, a.arm, a.neck, a.shoulder, a.side, a.wrist
cloth, lining, accent = a.white, '#dbe8ed', '#f9e4cb'


def text(x, y, t, size=22, color=ink, bold=False, anchor='lm'):
    a.label(x, y, t, size, color, bold, anchor)


def draw(x=0, y=0, sign=1):
    # Each tuple is a line endpoint or two Bezier controls and an endpoint.
    def trace(*commands, fill=None, color=ink, width=3):
        p = [commands[0]]
        for v in commands[1:]:
            if len(v)==2:
                p.append(v)
            else:
                p.extend(a.curve(p[-1],*np.reshape(v,(-1,2)))[1:])
        if fill:
            p.append(p[0])
        q = np.array(p)*[sign,1]+[x,y]
        if fill:
            a.pen.polygon(list(map(tuple,q*a.S)),fill)
        a.line(q,color,width)
    return trace


def dash(start, end, color=grey):
    p = np.linspace(start,end,max(3,int(np.linalg.norm(np.subtract(end,start))/6)|1))
    for i in range(0,len(p)-1,2):
        a.line(p[i:i+2],color,2)


def sheet(n, name, description):
    a.begin(1800,1160)
    text(48,58,n+'     '+name,40,ink,True)
    text(1750,56,'DETECTIVE     /     CUTTING STUDY     •     '+n,21,grey,True,'rm')
    text(50,114,description,23,grey)
    for y in (152,1030):
        a.line([(48,y),(1752,y)],ink,2)


def heading(x,y,t):
    text(x,y,t,23,ink,True)


def trousers():
    sheet('01','礼服西裤   /   纽扣门襟与侧缝袋',
          '四片裤身全部摊开，左右按穿着者标注。后片腰端抬高，后裆伸量更大。虚线标出裤线，红色细线标出省道。')
    for i,(x,s) in enumerate([(55,1),(535,-1),(585,1),(1155,-1)]):
        rear = i>=2
        heading(x if s==1 else x-(270 if rear else 225),198,
                ['A1   右前裤片','A2   左前裤片','B1   左后裤片','B2   右后裤片'][i])
        t = draw(x,240,s)
        outer = [(23,49),(2,124,5,181,10,235),(13,340,23,420,19,486),(17,599,12,679,9,748)]
        if rear:
            fork = [(206,0),(217,103,192,190,274,242)]
            leg = [(274,242),(228,328,206,408,204,486),(198,598,205,677,210,763)]
            hem = [(210,763),(144,769,69,766,9,748)]
        else:
            fork = [(173,54),(175,102,163,152,172,184),(177,208,192,224,221,234)]
            leg = [(221,234),(190,319,178,410,176,486),(174,580,183,672,184,748)]
            hem = [(184,748),(111,734,76,738,9,748)]
        t(*fork,*leg[1:],*hem[1:],(12,679,17,599,19,486),(23,420,13,340,10,235),
          (5,181,2,124,23,49),fill=cloth)
        t(*outer,color=gold,width=5)
        t(*leg,color=blue,width=5)
        t((23,49),fork[0],color=green,width=5)
        if rear:
            t(*fork,color=red,width=5)
            t((85,32),(108,158),(106,27),color=red,width=3)
        else:
            t((173,54),(175,102,163,152,172,184),color=plum,width=5)
            t((172,184),(177,208,192,224,221,234),color=red,width=5)
        t((16,78),(8,120,6,164,9,197),color=plum,width=6)
        mid = x+s*(118 if rear else 100)
        dash([mid,308],[mid,963])
        t((14,486),(28,486),width=2)
        t((leg[1][-2]-10,486),leg[1][-2:],width=2)
    a.line([(1185,180),(1185,998)],'#bbc4c6',2)
    heading(1224,198,'C    左门襟  ×1       /       右里襟  ×1')
    t=draw(1240,244)
    t((0,0),(59,3),(40,96,74,154,90,186),(30,173,0,115,0,0),fill=cloth)
    t((0,0),(0,115,30,173,90,186),color=plum,width=5)
    t((230,0),(310,0),(295,96,275,164,198,185),(226,133,248,70,230,0),fill=cloth)
    t((310,0),(295,96,275,164,198,185),color=plum,width=5)
    for j in range(4):
        x,y=[25,25,31,43][j],26+33*j
        t((x-9,y),(x+8,y),width=2)
        cx=1240+[268,267,262,254][j]
        a.pen.ellipse(((cx-5)*2,(244+y-5)*2,(cx+5)*2,(244+y+5)*2),outline=ink,width=4)
    text(1590,300,'扣位示意',20)
    text(1590,337,'扣件另置',20,grey)
    heading(1224,479,'D    侧袋布  ×2 组     /     袋口贴边  ×2')
    t=draw(1230,520)
    t((0,0),(281,0),(281,145),(281,207,236,205,144,205),
      (42,205,0,204,0,148),fill=lining)
    dash((1371,527),(1371,710))
    t((0,25),(0,145),color=plum,width=5)
    t((281,25),(281,145),color=plum,width=5)
    t((346,0),(391,0),(376,69,379,130,383,164),(344,165),(338,100,338,42,346,0),fill=cloth)
    t((346,0),(338,42,338,100,344,165),color=plum,width=5)
    text(1371,752,'一侧示意，袋布沿中线对折',19,grey,False,'mm')
    heading(1224,811,'E    腰里与包边     /     内层示意')
    t=draw(1228,850)
    t((0,0),(191,18,335,13,494,-9),(493,44),(317,62,150,67,0,47),fill=lining)
    t((0,0),(191,18,335,13,494,-9),color=green,width=5)
    t((0,90),(494,90),(494,105),(0,105),fill=lining)
    text(1228,991,'外腰头是否另裁，取决于选定做法。',20,grey)
    text(48,1070,'橙   外侧缝      蓝   内腿缝      红   裆缝与后省      紫   袋口或门襟接口      绿   腰口      浅蓝底   内层',23,ink,True)
    text(48,1120,'据 W. D. F. Vincent 西裤裁剪书图 7–10、图版 4–6 及礼服裤章节整理。各组独立缩放，轮廓示意，无缝份，不可量裁。',21,grey)
    a.save('detective-trousers-reference')


def coat():
    sheet('02','晚礼服燕尾服   /   戗驳领、分裁驳头',
          '按单侧展开，A 至 E 各裁左右一对。色线标明接口，虚线表示折转位置。主体沿用 Vincent 图 90，右栏为另列的配套结构。')
    heading(49,201,'A    后中长片')
    heading(272,201,'B    侧身')
    heading(460,201,'C    前身')
    heading(892,201,'D    驳头')
    t=draw(60,255)
    back_arm = [(143,73),(146,91,144,110,146,122)]
    back_curve = [(146,122),(57,162,48,317,46,372)]
    back_tail = [(80,394),(61,528,44,648,42,740)]
    t((0,9),(18,13,39,9,50,0),*back_arm,*back_curve[1:],(46,396),(80,394),
      *back_tail[1:],(0,740),fill=cloth)
    t((50,0),(143,73),color=red,width=5)
    t(*back_arm,color=blue,width=5)
    t(*back_curve,color=plum,width=5)
    t(*back_tail,color=gold,width=5)
    t((0,9),(0,395),color=green,width=5)
    t((0,395),(0,740),color=grey,width=2)
    text(91,411,'A',28,grey,True)
    text(157,752,'腰下连裁',19)
    text(157,787,'后中开衩',19)
    a.line([(145,750),(99,750)],grey,2)
    t=draw(264,255)
    side_arm=[(105,122),(106,150,130,181,150,184)]
    side_edge=[(150,184),(143,263,130,330,129,379)]
    side_waist=[(129,379),(102,378,78,382,51,393)]
    t(*side_arm,*side_edge[1:],*side_waist[1:],(44,312,18,196,105,122),fill=cloth)
    t(*side_arm,color=blue,width=5)
    t(*side_edge,color=green,width=5)
    t(*side_waist,color=red,width=5)
    t((51,393),(44,312,18,196,105,122),color=plum,width=5)
    text(350,495,'B',26,grey,True)
    t=draw(458,255)
    armhole=[(0,184),(100,242,110,151,25,41)]
    leading=[(155,0),(211,120,288,259,274,399)]
    waist=[(262,396),(170,373,92,366,-13,379)]
    t(*armhole,(76,13,117,9,155,0),*leading[1:],(262,396),*waist[1:],
      (-12,290,-9,234,0,184),fill=cloth)
    t(*armhole,color=blue,width=5)
    t((25,41),(67,18,100,12,130,6),color=red,width=5)
    t(*leading,color=plum,width=5)
    t(*waist,color=red,width=5)
    t((-13,379),(-12,290,-9,234,0,184),color=green,width=5)
    t((75,371),(112,273),(91,371),color=red,width=2)
    dash((588,268),(723,593))
    text(592,485,'C',27,grey,True)
    text(590,582,'可选腰省',18,grey)
    t=draw(895,255)
    t((0,48),(37,9),(74,119,64,296,43,425),(6,425),(26,267,18,161,0,48),fill=accent)
    t((0,48),(18,161,26,267,6,425),color=plum,width=5)
    text(932,487,'D',25,grey,True,'mm')
    text(779,440,'前缘',20,plum,True,'mm')
    text(779,472,'接驳头',19,plum,False,'mm')
    heading(314,705,'E    侧尾片与前腰窄条连裁')
    t=draw(275,752)
    top=[(53,9),(150,-9,286,-4,430,33)]
    tail=[(53,9),(30,109,8,204,6,248)]
    t(*top,(420,69),(304,37),(214,235,141,251,6,248),
      (8,204,30,109,53,9),fill=cloth)
    t(*top,color=red,width=5)
    t(*tail,color=gold,width=5)
    text(399,866,'E',28,grey,True)
    text(569,916,'窄条延伸至前腰',20)
    a.line([(643,884),(643,807)],grey,2)
    text(752,773,'腰缝怎么接',23,ink,True)
    for i,(tag,info,c) in enumerate([('B + C','下缘接 E 上缘',red),('A + E','腰以下纵缝',gold),
                                     ('A + B','弧形背缝',plum),('B + C','腋下侧缝',green)]):
        text(752,824+44*i,tag,20,c,True)
        text(832,824+44*i,info,20)
    a.line([(1040,182),(1040,1001)],'#bbc4c6',2)
    heading(1080,201,'F    两片袖    /    大袖、小袖各一对')
    t=draw(1084,254)
    cap=[(0,132),(40,107,29,5,141,0),(224,0,237,59,245,95)]
    t(*cap,(279,270,235,391,175,493),(29,459),
      (62,342,63,252,0,132),fill=cloth)
    t(*cap,color=blue,width=5)
    t((245,95),(279,270,235,391,175,493),color=gold,width=5)
    t((29,459),(62,342,63,252,0,132),color=green,width=5)
    text(1224,491,'大袖',23,ink,True,'mm')
    t=draw(1436,254)
    under=[(0,132),(46,167,111,165,147,95)]
    t(*under,(178,257,144,373,81,493),(-14,459),(39,321,40,238,0,132),fill=cloth)
    t(*under,color=blue,width=5)
    t((147,95),(178,257,144,373,81,493),color=gold,width=5)
    t((-14,459),(39,321,40,238,0,132),color=green,width=5)
    text(1511,503,'小袖',22,ink,True,'mm')
    text(1633,468,'蓝   袖山',19,blue)
    text(1633,509,'橙   后袖缝',19,gold)
    text(1633,550,'绿   前袖缝',19,green)
    heading(1080,794,'G    领面与领底    /    领底后中拼接示意')
    t=draw(1085,838)
    t((0,0),(114,35,206,35,323,0),(303,78),(196,103,121,103,20,78),fill=cloth)
    t((361,0),(402,15,476,27,496,24),(496,93),(441,93,407,85,379,78),fill=lining)
    t((516,24),(566,24,615,10,651,0),(636,78),(591,89,555,93,516,93),fill=lining)
    t((496,24),(496,93),color=green,width=4)
    t((516,24),(516,93),color=green,width=4)
    text(1248,974,'领面  ×1',20,grey,False,'mm')
    text(1595,974,'领底  ×2',20,grey,False,'mm')
    text(48,1070,'衣身    红   肩缝、腰缝与省道      蓝   袖窿      绿   后中缝与侧缝      紫   背缝与驳头接缝      橙   侧尾接缝',22,ink,True)
    text(48,1120,'A–E 据 Vincent 图 90、90½ 整理。F、G 为补充示意。各组独立缩放，未展开挂面、衬料、里布和袋件，不可量裁。',21,grey)
    a.save('detective-tailcoat-reference')


if __name__=='__main__':
    trousers()
    coat()
