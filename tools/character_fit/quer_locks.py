"""Que'er's bow. Coordinates relative to the eye plane in mm, +Y toward nape."""
import bpy
from math import sin, cos, pi
from mathutils import Vector


def draw_bow(guides):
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
