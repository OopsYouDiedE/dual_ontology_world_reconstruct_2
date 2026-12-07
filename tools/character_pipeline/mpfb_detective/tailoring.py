"""Tailoring details modelled as real geometry on the long coat: notched wide lapels, a high
stand-and-fall collar, turned-back cuffs, hip flap pockets and buttons. Every piece is its own
thick mesh (solidified), weighted from the coat and finally joined into the coat object."""
from __future__ import annotations

import math

import bmesh
import bpy
import numpy as np
from mathutils import Vector

from . import meshops as M

FRONT = Vector((0, -1, 0))


# ---------------------------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------------------------
def _new_object(name, verts, faces, uvs=None, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    if uvs is not None:
        layer = me.uv_layers.new(name="UVMap")
        for poly in me.polygons:
            for li in poly.loop_indices:
                layer.data[li].uv = uvs[me.loops[li].vertex_index]
    for p in me.polygons:
        p.use_smooth = smooth
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _grid_faces(rows, cols, offset=0):
    """Quads of a rows x cols vertex grid laid out row-major."""
    return [(offset + r * cols + c, offset + r * cols + c + 1, offset + (r + 1) * cols + c + 1, offset + (r + 1) * cols + c)
            for r in range(rows - 1) for c in range(cols - 1)]


def _planar_uv(points, scale=0.6, offset=(0.04, 0.04)):
    return [(offset[0] + p.x * scale + 0.15, offset[1] + p.z * scale * 0.25) for p in points]


def front_hit(bvh, x, z, lift=0.0, y0=-0.6):
    hit, n, _, _ = bvh.ray_cast(Vector((x, y0, z)), Vector((0, 1, 0)))
    if hit is None:
        return None, None
    if n.dot(FRONT) < 0:
        n = -n
    return hit + n * lift, n


def outward_hit(bvh, axis_point, direction, lift=0.0):
    """Ray from outside toward an axis point (e.g. around the hips)."""
    origin = axis_point + direction * 0.6
    hit, n, _, _ = bvh.ray_cast(origin, -direction)
    if hit is None:
        return None, None
    if n.dot(direction) < 0:
        n = -n
    return hit + n * lift, n


def finish(obj, coat, rig, thickness, material_index=0):
    """Solidify, weight from the coat, parent to the rig."""
    if thickness > 0:
        mod = obj.modifiers.new("Thickness", "SOLIDIFY")
        mod.thickness, mod.offset, mod.use_rim = thickness, -1.0, True
        with bpy.context.temp_override(object=obj, active_object=obj):
            bpy.ops.object.modifier_apply(modifier=mod.name)
    M.ensure_slots(obj, material_index + 1)
    for p in obj.data.polygons:
        p.material_index = material_index
    M.transfer_weights(coat, obj, rig)
    obj.parent = rig
    obj.matrix_parent_inverse = rig.matrix_world.inverted()
    return obj


# ---------------------------------------------------------------------------------------------
# Lapels: cut a clean V roll line into the jacket fronts, then lay a wide notched flap on top
# ---------------------------------------------------------------------------------------------
def x_roll(z, spec):
    t = (z - spec["lapel_break_z"]) / (spec["lapel_gorge_z"] - spec["lapel_break_z"])
    return M.lerp(spec["lapel_break_x"], spec["lapel_gorge_x"], t)


def cut_lapel_v(coat, spec, restrict):
    """Clean V from the break to the gorge on each front panel (signed per panel, so the overlap
    of the two fronts is removed too). Continuous at the break: below it the open-front cut already
    keeps |x| > break_x."""
    zb, zg = spec["lapel_break_z"], spec["lapel_gorge_z"]

    def field(co, uv, info):
        if co.z < zb - 0.03 or co.y > 0.02:
            return 1.0
        sgn = 1.0 if info["cx"] > 0 else -1.0
        return sgn * co.x - x_roll(min(max(co.z, zb), zg), spec)

    M.uv_clip(coat, field, restrict=restrict)


def _lapel_t():
    return list(np.linspace(0.0, 0.80, 15)) + [0.83, 0.87, 0.93, 1.0]


def lapel_width(t, spec):
    w_max, w_gorge = spec["lapel_width"], spec["lapel_gorge_width"]
    if t <= 0.80:
        return w_max * M.smoothstep(0.0, 0.78, t) ** 0.75 + 0.004
    if t <= 0.86:  # the notch: lapel point → notch bottom
        return M.lerp(w_max, w_gorge, (t - 0.80) / 0.06)
    return w_gorge


def build_lapels(coat, rig, spec):
    bvh = M.world_bvh([coat])
    ts = _lapel_t()
    cols = 6
    pieces = []
    for side, sgn in (("L", 1), ("R", -1)):
        rolls, normals = [], []
        for t in ts:
            z = M.lerp(spec["lapel_break_z"], spec["lapel_gorge_z"], t)
            p, n = front_hit(bvh, sgn * (x_roll(z, spec) + 0.005), z)
            if p is None:
                p, n = front_hit(bvh, sgn * (x_roll(z, spec) + 0.02), z)
            p = p + Vector((-sgn * 0.005, 0, 0))
            rolls.append(p)
            normals.append(n)
        verts, uvs = [], []
        for i, t in enumerate(ts):
            d = (rolls[min(i + 1, len(ts) - 1)] - rolls[max(i - 1, 0)]).normalized()
            lateral = normals[i].cross(d).normalized()
            if lateral.x * sgn < 0:
                lateral = -lateral
            w = lapel_width(t, spec)
            for j in range(cols):
                s = j / (cols - 1)
                q = rolls[i] + lateral * (w * s)
                hit, n = front_hit(bvh, q.x, q.z)
                base = hit if hit is not None else q
                nn = n if n is not None else normals[i]
                lift = M.lerp(spec["lapel_roll_lift"], spec["lapel_lift"], s ** 0.6)
                verts.append(base + nn * lift)
                uvs.append((0.05 + 0.25 * s, 0.05 + 0.25 * t))
        faces = _grid_faces(len(ts), cols)
        if sgn < 0:
            faces = [tuple(reversed(f)) for f in faces]
        obj = _new_object(f"CoatLapel_{side}", verts, faces, uvs)
        _orient_outward(obj, FRONT)
        pieces.append(finish(obj, coat, rig, spec["detail_thickness"]))
    return pieces


def _orient_outward(obj, direction_fn):
    """Make winding consistent per piece, then flip pieces whose area-weighted normal points against
    `direction_fn(center)` (or a fixed vector). Per-face flipping would break folded shapes (collar)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    seen = set()
    for start in bm.faces:
        if start in seen:
            continue
        comp, stack = [], [start]
        seen.add(start)
        while stack:
            f = stack.pop()
            comp.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g not in seen:
                        seen.add(g)
                        stack.append(g)
        score = 0.0
        for f in comp:
            c = f.calc_center_median()
            ref = direction_fn(c) if callable(direction_fn) else direction_fn
            score += f.normal.dot(ref) * f.calc_area()
        if score < 0:
            for f in comp:
                f.normal_flip()
    bm.normal_update()
    bm.to_mesh(obj.data)
    obj.data.update()
    bm.free()


# ---------------------------------------------------------------------------------------------
# High stand-and-fall collar around the back of the neck, from gorge to gorge
# ---------------------------------------------------------------------------------------------
def build_collar(coat, rig, spec):
    me = coat.data
    mw = coat.matrix_world
    bm = bmesh.new()
    bm.from_mesh(me)
    top = [mw @ v.co for v in bm.verts if v.is_boundary and (mw @ v.co).z > spec["lapel_gorge_z"] - 0.03
           and abs((mw @ v.co).x) < 0.13]
    bm.free()
    top = np.array([tuple(p) for p in top])
    yc = float(top[:, 1].mean())
    ang = np.degrees(np.arctan2(top[:, 0], -(top[:, 1] - yc)))  # 0 front, ±180 back
    ang = np.where(ang < 0, ang + 360, ang)                       # 0..360, back = 180
    # keep the highest boundary point per 4° bin (cut V edges and inner rims sit lower)
    best = {}
    for a, p in zip(ang, top):
        b = int(a // 4)
        if b not in best or p[2] > best[b][1][2]:
            best[b] = (a, p)
    ang = np.array([v[0] for v in best.values()])
    top = np.array([v[1] for v in best.values()])
    bvh = M.world_bvh([coat])
    gorge = {}
    for sgn in (1, -1):
        z = spec["lapel_gorge_z"]
        p, _ = front_hit(bvh, sgn * (x_roll(z, spec) + lapel_width(1.0, spec) * 0.5), z)
        gorge[sgn] = p
    a_l = math.degrees(math.atan2(gorge[1].x, -(gorge[1].y - yc))) % 360
    a_r = math.degrees(math.atan2(gorge[-1].x, -(gorge[-1].y - yc))) % 360
    order = np.argsort(ang)
    ang_s, pts_s = ang[order], top[order]
    samples = np.linspace(a_l, a_r, 26)
    base = []
    for a in samples:
        if a <= ang_s[0] or a >= ang_s[-1]:
            p = gorge[1] if a < 180 else gorge[-1]
            base.append(Vector(p))
            continue
        base.append(Vector((np.interp(a, ang_s, pts_s[:, 0]), np.interp(a, ang_s, pts_s[:, 1]),
                            np.interp(a, ang_s, pts_s[:, 2]))))
    base[0], base[-1] = Vector(gorge[1]), Vector(gorge[-1])
    for _ in range(4):  # relax the base line (the gorge sits lower than the neck edge)
        base = [base[0]] + [(base[k - 1] + base[k] * 2 + base[k + 1]) / 4 for k in range(1, len(base) - 1)] + [base[-1]]
    verts, uvs = [], []
    n = len(base)
    for k, p in enumerate(base):
        s = k / (n - 1)
        back = math.sin(math.pi * s)  # 1 at the centre back, 0 at the gorges
        r = Vector((p.x, p.y - yc, 0)).normalized()
        u = (Vector((0, 0, 1)) - r * 0.18).normalized()
        end = M.smoothstep(0.0, 0.07, s) * M.smoothstep(1.0, 0.93, s)  # collar ends taper into the gorge
        h_stand = M.lerp(spec["collar_stand_front"], spec["collar_stand"], back) * (0.45 + 0.55 * end)
        h_fall = M.lerp(spec["collar_fall_front"], spec["collar_fall"], back) * (0.45 + 0.55 * end)
        s0 = p + r * 0.002
        s1 = s0 + u * h_stand
        s2 = s1 + r * 0.012
        s3 = s2 - u * h_fall + r * spec["collar_spread"]
        for j, q in enumerate((s0, s1, s2, s3)):
            verts.append(q)
            uvs.append((0.36 + 0.25 * s, 0.05 + 0.05 * j))
    faces = _grid_faces(n, 4)
    obj = _new_object("CoatCollar", verts, faces, uvs)
    center = Vector((0, yc, 0))

    def away(c):
        v = Vector((c.x, c.y - yc, 0))
        return v.normalized() if v.length > 1e-6 else Vector((0, 1, 0))
    _orient_outward(obj, away)
    del center
    return finish(obj, coat, rig, spec["detail_thickness"] * 0.6)  # thin: the stand/fall fold is tight


# ---------------------------------------------------------------------------------------------
# Turned-back cuffs: a band over the sleeve end, rolled at the bottom edge
# ---------------------------------------------------------------------------------------------
def _boundary_loops(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    mw = obj.matrix_world
    edges = [e for e in bm.edges if e.is_boundary]
    adj = {}
    for e in edges:
        a, b = e.verts
        adj.setdefault(a, []).append(b)
        adj.setdefault(b, []).append(a)
    seen, loops = set(), []
    for start in adj:
        if start in seen:
            continue
        loop, prev, cur = [start], None, start
        seen.add(start)
        while True:
            nxt = [x for x in adj[cur] if x is not prev and x not in seen]
            if not nxt:
                break
            prev, cur = cur, nxt[0]
            loop.append(cur)
            seen.add(cur)
        loops.append([mw @ v.co for v in loop])
    bm.free()
    return loops


def build_cuffs(coat, rig, spec):
    bvh = M.world_bvh([coat])
    pieces = []
    for side, sgn in (("Left", 1), ("Right", -1)):
        wrist = rig.matrix_world @ rig.data.bones[f"mixamorig:{side}Hand"].head_local
        elbow = rig.matrix_world @ rig.data.bones[f"mixamorig:{side}ForeArm"].head_local
        axis = (elbow - wrist).normalized()
        loops = [l for l in _boundary_loops(coat) if len(l) > 8 and sgn * np.mean([p.x for p in l]) > 0.3]
        if not loops:
            continue
        loop = min(loops, key=lambda l: (sum(l, Vector()) / len(l) - wrist).length)
        c = sum(loop, Vector()) / len(loop)
        # resample the end loop evenly by angle around the forearm axis
        ref = axis.orthogonal().normalized()
        ref2 = axis.cross(ref)
        angs = [math.atan2((p - c).dot(ref2), (p - c).dot(ref)) for p in loop]
        order = np.argsort(angs)
        ring = [loop[i] for i in order]
        K, rows = len(ring), 6
        verts, uvs = [], []
        for r in range(rows):
            t = r / (rows - 1)
            for k, p in enumerate(ring):
                radial = (p - c - axis * (p - c).dot(axis)).normalized()
                if r == 0:  # rolled bottom edge, just past the sleeve end
                    q = p - axis * 0.003 + radial * 0.0025
                else:
                    q0 = p + axis * (spec["cuff_height"] * t)
                    hit, n, _, _ = bvh.find_nearest(q0)
                    if hit is not None and n.dot(radial) < 0:
                        n = -n
                    q = (hit + n * spec["cuff_lift"]) if hit is not None else q0 + radial * spec["cuff_lift"]
                    q += radial * (spec["cuff_flare"] * t)
                verts.append(q)
                uvs.append((0.05 + 0.25 * k / K, 0.62 + 0.08 * t))
        faces = []
        for r in range(rows - 1):
            for k in range(K):
                a, b = r * K + k, r * K + (k + 1) % K
                faces.append((a, b, b + K, a + K))
        obj = _new_object(f"CoatCuff_{side}", verts, faces, uvs)
        _orient_outward(obj, lambda cc, c=c, axis=axis: (cc - c - axis * (cc - c).dot(axis)).normalized())
        pieces.append(finish(obj, coat, rig, spec["detail_thickness"]))
    return pieces


# ---------------------------------------------------------------------------------------------
# Hip flap pockets
# ---------------------------------------------------------------------------------------------
def build_flaps(coat, rig, spec):
    bvh = M.world_bvh([coat])
    pieces = []
    cols, rows = 9, 4
    for side, sgn in (("L", 1), ("R", -1)):
        verts, uvs = [], []
        for r in range(rows):
            t = r / (rows - 1)
            z = M.lerp(spec["flap_top_z"], spec["flap_top_z"] - spec["flap_height"], t)
            for c in range(cols):
                s = c / (cols - 1)
                half = spec["flap_half_angle"] * (1 - 0.12 * M.smoothstep(0.6, 1.0, t))  # rounded lower corners
                a = math.radians(sgn * (spec["flap_angle"] + M.lerp(-half, half, s)))
                direction = Vector((math.sin(a), -math.cos(a), 0))
                p, n = outward_hit(bvh, Vector((0, 0.0, z)), direction, spec["flap_lift"])
                verts.append(p if p is not None else Vector((0, 0, z)) + direction * 0.2)
                uvs.append((0.05 + 0.2 * s, 0.75 + 0.05 * t))
        faces = _grid_faces(rows, cols)
        obj = _new_object(f"CoatFlap_{side}", verts, faces, uvs)
        _orient_outward(obj, lambda cc: Vector((cc.x, cc.y, 0)).normalized())
        pieces.append(finish(obj, coat, rig, spec["detail_thickness"]))
    return pieces


# ---------------------------------------------------------------------------------------------
# Buttons (discs with a domed cap), placed by front ray-casts
# ---------------------------------------------------------------------------------------------
def build_buttons(target, rig, points, radius, name, lift=0.002, material_index=1):
    bvh = M.world_bvh([target])
    verts, faces = [], []
    for x, z in points:
        p = n = None
        for k in range(8):
            p, n = front_hit(bvh, x + math.copysign(0.005 * k, x if x else 1.0), z, lift)
            if p is not None:
                break
        if p is None:
            continue
        t = n.cross(Vector((0, 0, 1))).normalized()
        u = t.cross(n).normalized()
        base = len(verts)
        for ring, (scale, dz) in enumerate(((1.0, 0.0), (0.92, 0.0012), (0.6, 0.0019))):
            for k in range(12):
                a = 2 * math.pi * k / 12
                verts.append(p + (t * math.cos(a) + u * math.sin(a)) * radius * scale + n * dz)
        verts.append(p + n * 0.0022)
        for ring in range(2):
            for k in range(12):
                a, b = base + ring * 12 + k, base + ring * 12 + (k + 1) % 12
                faces.append((a, b, b + 12, a + 12))
        cap = base + 36
        for k in range(12):
            faces.append((base + 24 + k, base + 24 + (k + 1) % 12, cap))
    if not verts:
        return None
    obj = _new_object(name, verts, faces, [(0.02, 0.02)] * len(verts))
    _orient_outward(obj, FRONT)
    return finish(obj, target, rig, 0.0, material_index=material_index)
