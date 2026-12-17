"""Que'er's guides. Coordinates relative to the eye plane in mm, +Y toward nape."""
import bpy
from math import sin, cos, pi
from mathutils import Vector

TIE = (29, 49, 101)


def draw(guides):
    def lock(zone, width, points, radii=None):
        data = bpy.data.curves.new(zone, "CURVE")
        data.dimensions = "3D"
        curve = data.splines.new("BEZIER")
        curve.bezier_points.add(len(points)-1)
        for i, (p, xyz) in enumerate(zip(curve.bezier_points, points)):
            p.co = Vector(xyz)*.001
            p.handle_left_type = p.handle_right_type = "AUTO"
            t = i/(len(points)-1)
            p.radius = width*(radii[i] if radii else .11*(1-t)+sin(pi*t)**1.13+.007)
        guides.objects.link(bpy.data.objects.new(zone, data))

    # Front tracing in pixels, depth constrained by the forehead and brow.
    def front(zone, width, *rows):
        for row in rows:
            points = []
            for a,b,d in zip(row[::3],row[1::3],row[2::3]):
                x,z = (a-292.5)*.549,(254-b)*.549
                raise_tip = max(0,b-164)*.15 if a<240 else 0
                points.append((x+.0396*z-3.2,d,z-.0396*x+raise_tip))
            lock(zone,width,points)

    front("Sweep",12,
          [312,156,-72,300,102,-89,258,99,-97,197,171,-93,146,192,-75,123,174,-58],
          [317,128,-73,298,79,-78,247,77,-82,180,121,-78,138,126,-62,128,100,-49],
          [319,117,-61,288,57,-66,233,64,-62,177,98,-48,150,145,-31],
          [322,98,-47,287,47,-39,235,56,-29,186,87,-16,160,123,-4],
          [281,130,-80,238,164,-94,192,204,-86,137,228,-63,110,265,-47,127,269,-40],
          [242,145,-77,225,193,-79,193,239,-68,143,275,-53,142,311,-33,161,320,-24],
          [221,151,-65,180,198,-65,165,261,-48,186,304,-27,178,330,-18])
    front("Fringe",6,
          [309,154,-72,293,118,-87,263,131,-101,261,182,-105,275,220,-100,291,234,-94],
          [302,144,-75,272,112,-91,242,151,-99,241,210,-98,217,252,-88,202,251,-77],
          [243,153,-85,222,198,-89,187,245,-75,204,289,-56,226,295,-39])
    for s in (-1,1):
        for i in range(5):
            lock("Fringe",6,[(9+s*i*4,-65,53-i*.7),(9+s*(8+i*4),-79,62-i*.7),
                (9+s*(17+i*4),-80,68-i*2),(9+s*(24+i*4),-74,49-i*3)])
    front("Wisp",1.6,
          [301,132,-82,277,127,-98,266,169,-108,284,208,-101],
          [327,135,-78,351,158,-91,362,197,-92,346,231,-90],
          [289,61,-73,222,46,-76,184,75,-76,215,86,-78,246,80,-80],
          [220,175,-86,169,215,-82,129,267,-69,142,303,-56,157,302,-45],
          [252,88,-75,195,122,-85,120,160,-67,102,191,-49,131,199,-38])
    front("Lift",10,
          [312,156,-71,337,124,-84,379,150,-70,409,189,-42,433,178,-17],
          [315,141,-73,345,98,-76,386,113,-62,420,147,-33,423,120,-10],
          [315,123,-70,338,79,-65,376,84,-48,407,120,-24,421,106,-9],
          [325,155,-72,362,157,-77,384,193,-68,416,222,-38,431,209,-14])
    front("Fringe",3.1,
          [334,148,-76,369,168,-81,389,217,-64,408,248,-26,397,273,-16])
    lock("Wisp",2.6,[(-58,2,5),(-61,6,-31),(-72,7,-62),(-52,-3,-90),
                      (-62,-10,-106),(-59,-10,-119)])
    # Combed sides and nape converge on a single knot.
    for s in (-1,1):
        for j in range(6):
            t=j/5
            lock("Temple",12,[(s*(15+36*t),-70+33*t,68-61*t),
                (s*(41+26*t),-56+30*t,80-68*t),
                (s*(55+18*t),-18+24*t,84-66*t),
                (s*(49+13*t),24+25*t,88-55*t),
                (s*32+9,46+20*t,96-33*t),TIE],[.27,.84,1,.88,.64,.24])
        for j in range(6):
            t=j/5
            lock("Rear",11,[(s*(43-39*t),38+14*t,-4-27*t),
                (s*(60-49*t),43+33*t,-8-24*t),
                (s*(62-47*t),58+31*t,15-9*t),
                (s*(44-36*t)+6,69+19*t,47),
                (s*(24-20*t)+15,65,79),TIE],[.03,.79,1,1,.8,.25])
        lock("Wisp",2,[(s*33,58,2),(s*24,57,-36),(s*28,46,-60),(s*24,39,-73)])
        for k in range(4):
            lock("Rear",6,[(s*(6+k*7),52,-48+k*4),(s*(13+k*7),60,-34+k*4),
                (s*(9+k*8),81,-10+k*6),(s*(18+k*6),86,26+k*3),
                (s*33,73,54),TIE])
    for j in range(7):
        x=(j-3)*11
        lock("Crown",12,[(x,-64,58),(x,-44,89-abs(x)*.27),
            (x,-10,111-abs(x)*.36),(x*.84+8,26,109-abs(x)*.3),TIE],
            [.15,1,1,.85,.26])

    # Vary the phase and final curl around the common ponytail volume.
    for j in range(19):
        a=2*pi*j/13
        u,v=cos(a),sin(a)
        r=1 if j<13 else .44
        dx,dy=28*u*r,31*v*r
        lift=17*sin(3*a)+9*cos(5*a)
        wave=sin(2*a)*8
        curl=.85+.25*v
        lock("Tail",11+j%4,[TIE,(39+dx*.58,74+dy*.48,116+12*u),
            (64+dx,95+dy,101+lift*.6),(79+dx,116+dy,53+lift),
            (80+dx*1.2+wave*.52,100+dy-wave*.62,8+lift),(98+dx+wave,118+dy+wave*.5,-35+lift),
            (110+dx*1.16-wave*.6,126+dy*1.14+wave,-73+lift),(93+dx-wave,110+dy-wave,-107+lift),
            (97+dx*.88-11*curl,109+dy*.85-10*curl,-131+lift),(96+dx*.86+wave*.45,104+dy*.8,-151+lift),
            (96+dx*.85+18*curl,105+dy*.8+14*curl,-144+lift)],
            [.29,.74,.97,1,.94,1,.91,.69,.42,.105,.005])
    for j in range(9):
        a=2*pi*j/9
        x,y=cos(a)*41,sin(a)*41
        lock("Loose",1.6,[TIE,(52+x*.55,83+y*.6,121),(80+x,109+y,74),
            (82+x,105+y,19),(113+x,121+y,-29),(111+x,126+y,-76),
            (91+x,98+y,-109),(70+x,106+y,-93)])

    # Loops, tails and centre wrap use separate vermilion material.
    for s in (-1,1):
        def bow(points, widths):
            lock("Bow",1,[(45+s*x*.83,41+s*x*.81+y,107+z-s*x*.25) for x,y,z in points],widths)
        bow([(0,0,0),(14,-3,9),(26,0,10),(27,1,-4),(16,2,-4),(0,0,0)],
            [4,10,10,9,7,4])
        if s==1:
            lock("Bow",1,[(44,44,107),(56,39,96),(68,37,79),(75,47,65)],[4,8,10,9])
        else:
            lock("Bow",1,[(44,44,107),(32,46,100),(18,49,87),(8,50,78)],[4,7,8,8])
    lock("Bow",1,[(31+16*cos(i*pi/8),51-8*sin(i*pi/8),103+13*sin(i*pi/8))
                  for i in range(17)],[5]*17)
    lock("Bow",1,[(40,36,108),(45,41,107),(50,46,106)],[8,11,8])
