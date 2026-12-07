"""Wardrobe re-cut from MPFB2 system-asset garments (male_elegantsuit01, male_casualsuit03, shoes03).

Every garment starts as an MPFB-fitted proxy (so it inherits the MPFB rig weights). Pieces are chosen
by UV island and re-cut with `meshops.uv_clip` along pattern curves; the long coat skirt is grown from
the jacket hem with UVs extrapolated inside each original UV island, so the coat keeps one atlas.
"""
from __future__ import annotations

import math

import bmesh
import bpy
import numpy as np
from mathutils import Vector

from . import meshops as M

PART = "part"

# Part ids per garment (paint palette keys).
COAT_BODY, COAT_SLEEVE, COAT_COLLAR, COAT_CUFF, COAT_BUTTON = 0, 1, 2, 3, 4
VEST_FRONT, VEST_BACK = 0, 1
BOOT_SHAFT, BOOT_LACE = 2, 3


def bone_head(rig, name):
    return rig.matrix_world @ rig.data.bones[name].head_local


def _is_suit_trousers(i):
    return i["v1"] < 0.53 and i["u1"] < 0.75


def _is_suit_insert(i):  # shirt front + tie under the jacket lapels
    return i["u0"] > 0.345 and i["u1"] < 0.49 and i["v0"] > 0.81


def _is_suit_front_button(i):
    return i["faces"] <= 40 and abs(i["cx"]) < 0.03 and i["u1"] < 0.21 and i["v0"] > 0.9


def _is_suit_front_panel(i):
    return i["faces"] > 500 and 0.38 < i["u0"] < 0.58 and i["v0"] > 0.54


def _is_suit_back(i):
    return i["faces"] > 1000 and i["u0"] < 0.05 and i["v0"] > 0.54


def _is_suit_sleeve(i):
    return i["faces"] > 300 and i["u0"] > 0.72


def _is_suit_sleeve_button(i):  # decorative cuff buttons (the coat gets turned-back cuffs instead)
    return i["faces"] <= 30 and abs(i["cx"]) > 0.4


def _coat_part(i):
    if _is_suit_sleeve(i):
        return COAT_SLEEVE
    if i["faces"] < 160 and 0.32 < i["u0"] < 0.34 and i["v1"] < 0.64:
        return COAT_COLLAR
    if i["faces"] < 80 and 0.32 < i["u0"] < 0.4 and abs(i["cx"]) > 0.4:
        return COAT_CUFF
    if i["faces"] < 40:
        return COAT_BUTTON
    return COAT_BODY


# ---------------------------------------------------------------------------------------------
# Coat
# ---------------------------------------------------------------------------------------------
def build_coat(suit, rig, spec, front_cut=None):
    """Long coat from the suit jacket. `front_cut(coat)` runs right after the open-front cut, while
    the front panels still carry their original UV islands (e.g. the lapel roll-line V)."""
    coat = M.duplicate(suit, "Detective_Coat")
    infos = M.islands_of(coat)
    top_button = max((i for i in infos if _is_suit_front_button(i)), key=lambda i: i["cz"])
    M.keep_islands(coat, lambda i: not (_is_suit_trousers(i) or _is_suit_insert(i) or _is_suit_front_button(i)
                                        or _is_suit_sleeve_button(i)))
    M.tag_faces_by_island(coat, PART, _coat_part)

    # Open front: below the lapel break the front edge swings out and hangs straight to the hem.
    z_break = top_button["z1"] + 0.015
    xv, z_open, x_open = spec["lapel_tip_x"], spec["open_z"], spec["open_x"]

    def x_edge(z):
        if z >= z_break:
            return -1.0
        if z >= z_open:
            return M.lerp(xv, x_open, M.smoothstep(z_break, z_open, z))
        return x_open + (z_open - z) * spec["open_drift"]

    M.uv_clip(coat, lambda co, uv, i: abs(co.x) - x_edge(co.z), restrict=_is_suit_front_panel)
    if front_cut is not None:
        front_cut(coat)

    # Sleeves end a little above the wrist so the shirt cuff shows.
    for side in ("Left", "Right"):
        wrist = bone_head(rig, f"mixamorig:{side}Hand")
        elbow = bone_head(rig, f"mixamorig:{side}ForeArm")
        axis = (elbow - wrist).normalized()
        sign = 1 if side == "Left" else -1
        M.uv_clip(coat, lambda co, uv, i, w=wrist, a=axis, s=sign: (co - w).dot(a) - spec["sleeve_short"]
                  if co.x * s > 0.2 else 1.0)

    z_cut = level_hem(coat, spec)
    extend_hem(coat, rig, spec, z_cut)
    return coat


def level_hem(coat, spec):
    """Cut the jacket skirt along one horizontal plane just above its highest hem point, so the
    long-coat extension starts from a clean level edge (suit hems step at the side seams)."""
    mw = coat.matrix_world
    me = coat.data
    part = me.attributes.get(PART)
    body_verts = set()
    for poly in me.polygons:
        if part is None or part.data[poly.index].value == COAT_BODY:
            body_verts.update(poly.vertices)
    co = np.array([tuple(mw @ me.vertices[i].co) for i in body_verts])
    low = co[co[:, 2] < co[:, 2].min() + 0.15]
    ang = np.degrees(np.arctan2(low[:, 0], -low[:, 1]))  # 0 = front, ±180 = back
    mins = []
    for a0 in range(-180, 180, 20):
        sel = (ang >= a0) & (ang < a0 + 20) & ~((np.abs(ang) < 30) & (np.abs(low[:, 0]) < spec["open_x"] + 0.03))
        if sel.sum() > 3:
            mins.append(low[sel, 2].min())
    z_cut = max(mins) + 0.004
    M.uv_clip(coat, lambda c, uv, i: c.z - z_cut)
    return z_cut


def _hem_chains(bm, world_z, z_cut, tol=0.002):
    """Boundary edges lying on the level cut, grouped into ordered vertex chains."""
    edges = [e for e in bm.edges if e.is_boundary and all(abs(world_z(v) - z_cut) < tol for v in e.verts)]
    adj = {}
    for e in edges:
        a, b = e.verts
        adj.setdefault(a, []).append(b)
        adj.setdefault(b, []).append(a)
    seen, chains = set(), []
    starts = [v for v in adj if len(adj[v]) == 1] + list(adj)
    for start in starts:
        if start in seen:
            continue
        chain, prev, cur = [start], None, start
        seen.add(start)
        while True:
            nxt = [n for n in adj[cur] if n is not prev and n not in seen]
            if not nxt:
                break
            prev, cur = cur, nxt[0]
            chain.append(cur)
            seen.add(cur)
        if len(chain) > 3:
            closed = len(adj[chain[-1]]) == 2 and chain[0] in adj[chain[-1]]
            chains.append(chain + [chain[0]] if closed else chain)
    return chains


def extend_hem(coat, rig, spec, z_cut):
    """Grow the long-coat skirt from the level cut down to `hem_z` (UVs extrapolated per island)."""
    coat_mw = coat.matrix_world
    bm = bmesh.new()
    bm.from_mesh(coat.data)
    uv = bm.loops.layers.uv.active
    dl = bm.verts.layers.deform.active
    part = bm.faces.layers.int.get(PART)
    world = lambda v: coat_mw @ v.co  # noqa: E731
    inv = coat_mw.inverted()
    chains = _hem_chains(bm, lambda v: world(v).z, z_cut)
    group_names = {g.index: g.name for g in coat.vertex_groups}
    name_to_index = {g.name: g.index for g in coat.vertex_groups}
    for side in ("Left", "Right"):
        n = f"mixamorig:{side}UpLeg"
        if n not in name_to_index:
            name_to_index[n] = coat.vertex_groups.new(name=n).index
            group_names[name_to_index[n]] = n
    rings = spec["hem_rings"]
    flare = math.tan(math.radians(spec["flare_deg"]))
    columns = {}
    new_faces = []

    def column(v):
        if v in columns:
            return columns[v]
        p = world(v)
        radial = Vector((p.x, p.y - spec["center_y"], 0))
        radial = radial.normalized() if radial.length > 1e-6 else Vector((0, 1, 0))
        drop = p.z - spec["hem_z"]
        base_w = {group_names[k]: w for k, w in v[dl].items()} if dl else {}
        col = []
        for k in range(1, rings + 1):
            s = k / rings
            q = p.copy()
            q.z = p.z - drop * s
            q += radial * (drop * s * flare)
            nv = bm.verts.new(inv @ q)
            a = spec["leg_follow"] * s ** 0.8
            wl = min(1.0, max(0.0, 0.5 + p.x / 0.12))
            weights = {nm: w * (1 - a) for nm, w in base_w.items()}
            weights["mixamorig:LeftUpLeg"] = weights.get("mixamorig:LeftUpLeg", 0) + a * wl
            weights["mixamorig:RightUpLeg"] = weights.get("mixamorig:RightUpLeg", 0) + a * (1 - wl)
            if dl:
                d = nv[dl]
                for nm, w in weights.items():
                    if w > 1e-4:
                        d[name_to_index[nm]] = w
            col.append(nv)
        columns[v] = col
        return col

    for chain in chains:
        for j in range(len(chain) - 1):
            va, vb = chain[j], chain[j + 1]
            e = bm.edges.get((va, vb))
            if e is None or not e.link_faces:
                continue
            f = e.link_faces[0]

            def above(v, f=f, va=va, vb=vb):
                for l in f.loops:
                    if l.vert is v:
                        nb = [l.link_loop_next.vert, l.link_loop_prev.vert]
                        other = [x for x in nb if x is not va and x is not vb]
                        return other[0] if other else nb[0]
                return v

            def uv_of(v, f=f):
                return next(l[uv].uv.copy() for l in f.loops if l.vert is v)

            uva, uvb = uv_of(va), uv_of(vb)
            aa, ab = above(va), above(vb)
            ga = (uva - uv_of(aa)) / max((world(va) - world(aa)).length, 1e-5)
            gb = (uvb - uv_of(ab)) / max((world(vb) - world(ab)).length, 1e-5)
            col_a, col_b = column(va), column(vb)
            # keep the winding of the face above the hem edge
            forward = any(l.vert is va and l.link_loop_next.vert is vb for l in f.loops)
            prev_a, prev_b = va, vb
            dist_a = dist_b = 0.0
            for k in range(rings):
                na, nb_ = col_a[k], col_b[k]
                seg_a = (world(na) - world(prev_a)).length
                seg_b = (world(nb_) - world(prev_b)).length
                quad = (prev_b, prev_a, na, nb_) if forward else (prev_a, prev_b, nb_, na)
                face = bm.faces.new(quad)
                face[part] = COAT_BODY
                face.smooth = True
                loops = {l.vert: l for l in face.loops}
                loops[prev_a][uv].uv = uva + ga * dist_a
                loops[prev_b][uv].uv = uvb + gb * dist_b
                dist_a += seg_a
                dist_b += seg_b
                loops[na][uv].uv = uva + ga * dist_a
                loops[nb_][uv].uv = uvb + gb * dist_b
                prev_a, prev_b = na, nb_
                new_faces.append(face)
    bm.normal_update()
    for face in new_faces:  # skirt normals point away from the legs, like the jacket above
        c = coat_mw @ face.calc_center_median()
        radial = Vector((c.x, c.y - spec["center_y"], 0))
        if (coat_mw.to_3x3() @ face.normal).dot(radial) < 0:
            face.normal_flip()
    bm.normal_update()
    bm.to_mesh(coat.data)
    coat.data.update()
    bm.free()


# ---------------------------------------------------------------------------------------------
# Shirt / waistcoat (from male_casualsuit03's shirt)
# ---------------------------------------------------------------------------------------------
def _is_jeans(i):
    return i["z0"] < 0.3


def _is_shirt_torso(i):
    return i["faces"] >= 140 and abs(i["cx"]) < 0.2 and i["z0"] < 1.1 and not _is_jeans(i)


def vest_hem_z(co, spec):
    ax = abs(co.x)
    front = spec["vest_point_z"] + spec["vest_hem_rise"] * M.smoothstep(spec["vest_point_x"], 0.17, ax)
    t = M.smoothstep(-0.02, 0.06, co.y)  # 0 front, 1 back
    return M.lerp(front, spec["vest_back_z"], t)


def build_shirt(casual, spec):
    shirt = M.duplicate(casual, "Detective_Shirt")
    M.keep_islands(shirt, lambda i: not _is_jeans(i))
    M.tag_faces_by_island(shirt, PART, lambda i: 0)
    # Hem hidden under the waistcoat.
    M.uv_clip(shirt, lambda co, uv, i: co.z - (vest_hem_z(co, spec) + spec["shirt_tuck"]), restrict=_is_shirt_torso)
    return shirt


def build_vest(casual, rig, spec):
    vest = M.duplicate(casual, "Detective_Waistcoat")
    M.keep_islands(vest, _is_shirt_torso)
    M.tag_faces_by_island(vest, PART, lambda i: VEST_BACK if i["cy"] > 0.0 else VEST_FRONT)
    zv, kx = spec["vest_v_z"], spec["vest_v_slope"]

    def neckline(co, uv, i):
        if i["cy"] > 0.0:  # back panel keeps its neckline
            return 1.0
        return (zv + abs(co.x) * kx) - co.z

    M.uv_clip(vest, neckline)
    M.uv_clip(vest, lambda co, uv, i: co.z - vest_hem_z(co, spec))
    for side, sign in (("Left", 1), ("Right", -1)):
        sh = bone_head(rig, f"mixamorig:{side}Arm")
        cx, cz = sh.x - sign * spec["armhole_in"], sh.z - spec["armhole_drop"]
        a, b = spec["armhole_rx"], spec["armhole_rz"]
        M.uv_clip(vest, lambda co, uv, i, cx=cx, cz=cz, a=a, b=b, s=sign:
                  ((co.x - cx) / a) ** 2 + ((co.z - cz) / b) ** 2 - 1.0 if co.x * s > 0.05 else 1.0)
    return vest


def add_vest_buttons(vest, rig, spec):
    """Five horn buttons down the waistcoat front, merged into the waistcoat mesh (own material)."""
    bvh = M.world_bvh([vest])
    inv = vest.matrix_world.inverted()
    bm = bmesh.new()
    bm.from_mesh(vest.data)
    part = bm.faces.layers.int.get(PART)
    zs = np.linspace(spec["button_top_z"], spec["button_bottom_z"], spec["button_count"])
    created = []
    for z in zs:
        origin = Vector((spec["button_x"], -0.5, z))
        hit, normal, _, _ = bvh.ray_cast(origin, Vector((0, 1, 0)))
        if hit is None:
            continue
        r = spec["button_radius"]
        center = hit + normal * 0.0022
        tangent = normal.cross(Vector((0, 0, 1))).normalized()
        up = tangent.cross(normal).normalized()
        ring, ring2 = [], []
        for k in range(12):
            a = 2 * math.pi * k / 12
            off = tangent * math.cos(a) * r + up * math.sin(a) * r
            ring.append(bm.verts.new(inv @ (center + off)))
            ring2.append(bm.verts.new(inv @ (center + off * 0.82 + normal * 0.0016)))
        cap = bm.faces.new(ring2)
        cap[part] = 9
        for k in range(12):
            f = bm.faces.new((ring[k], ring[(k + 1) % 12], ring2[(k + 1) % 12], ring2[k]))
            f[part] = 9
            created.append(f)
        created.append(cap)
    for f in created:
        f.material_index = 1
        f.smooth = True
    bm.to_mesh(vest.data)
    vest.data.update()
    bm.free()


# ---------------------------------------------------------------------------------------------
# Trousers, boots
# ---------------------------------------------------------------------------------------------
def build_trousers(suit, spec):
    tr = M.duplicate(suit, "Detective_Trousers")
    M.keep_islands(tr, _is_suit_trousers)
    M.tag_faces_by_island(tr, PART, lambda i: 0)
    M.uv_clip(tr, lambda co, uv, i: co.z - spec["trouser_cut_z"])
    return tr


def build_boots(shoes, spec):
    boots = M.duplicate(shoes, "Detective_Boots")
    me = boots.data
    mw, inv = boots.matrix_world, boots.matrix_world.inverted()
    parts = M.separate_loose(boots)
    shaft = set()
    lace = set()
    for comp in parts:
        zs = [(mw @ me.vertices[i].co).z for i in comp]
        if max(zs) > 0.15:
            shaft.update(comp)
        elif len(comp) < 80:
            lace.update(comp)
    z_low, top_old = spec["shaft_from_z"], max((mw @ me.vertices[i].co).z for i in shaft)
    for i in shaft:
        p = mw @ me.vertices[i].co
        if p.z > z_low:
            p.z = z_low + (p.z - z_low) * (spec["shaft_top_z"] - z_low) / (top_old - z_low)
            me.vertices[i].co = inv @ p
    me.update()
    bm = bmesh.new()
    bm.from_mesh(me)
    layer = bm.faces.layers.int.get(PART) or bm.faces.layers.int.new(PART)
    bm.verts.ensure_lookup_table()
    for f in bm.faces:
        idx = f.verts[0].index
        f[layer] = BOOT_SHAFT if idx in shaft else (BOOT_LACE if idx in lace else 0)
    bm.to_mesh(me)
    me.update()
    bm.free()
    mask = np.zeros(len(me.vertices), bool)
    mask[list(shaft)] = True
    return boots, mask


def add_boot_laces(boots, rig, spec):
    """Criss-cross laces up the front of each shaft (curve tubes converted to mesh, foot-weighted)."""
    bvh = M.world_bvh([boots])
    curve = bpy.data.curves.new("BootLacesCurve", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = spec["lace_radius"]
    curve.bevel_resolution = 1
    for side, sign in (("Left", 1), ("Right", -1)):
        foot = bone_head(rig, f"mixamorig:{side}Foot")
        cx = foot.x
        levels = np.arange(spec["lace_from_z"], spec["shaft_top_z"] - 0.02, spec["lace_step"])
        pts_l, pts_r = [], []
        for z in levels:
            row = []
            for dx in (-spec["lace_half_gap"], spec["lace_half_gap"]):
                origin = Vector((cx + dx, -0.4, z))
                hit, normal, _, _ = bvh.ray_cast(origin, Vector((0, 1, 0)))
                row.append(hit + normal * 0.0025 if hit else None)
            pts_l.append(row[0])
            pts_r.append(row[1])
        for k in range(len(levels) - 1):
            for a, b in ((pts_l[k], pts_r[k + 1]), (pts_r[k], pts_l[k + 1])):
                if a is None or b is None:
                    continue
                sp = curve.splines.new("POLY")
                sp.points.add(1)
                sp.points[0].co = (*a, 1)
                sp.points[1].co = (*b, 1)
    obj = bpy.data.objects.new("Detective_BootLaces", curve)
    bpy.context.scene.collection.objects.link(obj)
    with bpy.context.temp_override(active_object=obj, selected_editable_objects=[obj], object=obj):
        bpy.ops.object.convert(target="MESH")
    obj = bpy.data.objects["Detective_BootLaces"]
    return obj
