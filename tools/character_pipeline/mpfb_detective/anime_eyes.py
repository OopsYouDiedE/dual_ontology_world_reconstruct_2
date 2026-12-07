"""Anime eyes rebuilt on the MPFB eyelid opening (conventions from anime/cel-look modelling guides):

* eye white: a concave shallow bowl fitted to the lid rim, edge tucked behind the lids, plus a
  backward "bag" skirt so no gap shows between lid and eye;
* iris: a separate disc sitting just in front of the white, sized to the opening (its top hides
  under the upper lid), painted with a dark-top/light-bottom anime gradient and pupil;
* highlights: separate small discs (one large, one small) floating in front of the iris;
* upper lash line: a solid dark band with a triangular section along the upper lid, thick toward
  the outer corner and ending in an upturned wing; a short thin lower lash at the outer third;
* double-eyelid crease: a thin mesh line on the skin above the upper lid.
Everything is rigid to the Head bone (the MPFB mixamo rig has no eye bones).
"""
from __future__ import annotations

import math

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from . import meshops as M

HEAD_BONE = "mixamorig:Head"
# Defaults in metres (tuned on the 1.75 m detective; the build and the MPFB panel both use them).
DEFAULT_SPEC = {  # anime eye rebuild on the MPFB eyelid opening (anime_eyes.py), metres
    "rim_segments": 64, "white_rings": 8, "white_overlap": 0.12, "white_back": 0.0012, "white_concave": 0.0022,
    "bag_depth": 0.004,
    "iris_h_ratio": 0.56, "iris_w_ratio": 0.26, "iris_aspect": 1.1, "iris_raise": 0.06, "iris_shift_in": 0.02,
    "iris_ahead": 0.0006, "highlights": [(-0.32, 0.42, 0.28), (0.34, -0.40, 0.12)], "highlight_ahead": 0.0012,
    "lash_width": 0.0028, "lash_thickness": 0.0012, "lash_ahead": 0.0004, "lash_overlap": 0.0007,
    "wing_angle": 22.0, "wing_length": 0.0045, "lower_lash_width": 0.0009, "lower_lash_thickness": 0.0004,
    "crease_from": 0.25, "crease_offset": 0.0055, "crease_width": 0.00035, "crease_lift": 0.00025,
}
# Layered toon normals (see layered_toon_normals); detail 0.6 keeps the nose-side shadow clean.
# facet_keep: share of the ellipsoid mix removed on the facet-sculpt regions (sculpt.GROUP_NAME), so
# the jaw / chin / nose planes keep their own normals and edges.
TOON_DEFAULT = {"face_mix": 0.85, "face_detail": 0.6, "face_smooth": 20, "facet_keep": 0.85,
                "hair_mix": 0.75, "hair_smooth": 4, "hair_scale": 1.15}
FACET_GROUP = "detective-facets"  # sculpt.GROUP_NAME (kept here so this module stays import-light)


# ---------------------------------------------------------------------------------------------
# Eyelid rim: the open boundary loop of the MPFB body around each eye
# ---------------------------------------------------------------------------------------------
def open_sockets(body, eyeballs, reach=0.025):
    """The MPFB skin is closed: inside the lid opening it runs on as a dome tucked ~2 mm inside the
    eyeball. Delete every body face hidden behind the (fitted MPFB) eyeball when seen from the
    front, so the lid margin becomes an open boundary loop. Returns the number of faces removed."""
    mw = body.matrix_world
    bm = bmesh.new()
    bm.from_mesh(body.data)
    covered = set()
    front = Vector((0, -1, 0))
    for eye in eyeballs:
        emw = eye.matrix_world
        ev = [emw @ v.co for v in eye.data.vertices]
        ebvh = BVHTree.FromPolygons(ev, [list(p.vertices) for p in eye.data.polygons])
        centre = sum(ev, Vector()) / len(ev)
        for v in bm.verts:
            p = mw @ v.co
            if (p - centre).length > reach:
                continue
            if ebvh.ray_cast(p, front, 0.03)[0] is not None:
                covered.add(v)
    kill = [f for f in bm.faces if all(v in covered for v in f.verts)]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    removed = len(kill)
    # The lining also runs up behind the lids to the fornix: erode the hole ring by ring while its
    # boundary is hidden behind skin (seen from the front), so it ends at the visible lid margin.
    # Only inside a front-view ellipse around each eyeball (tight sideways, loose up/down where the
    # lining runs to the fornices): next to the inner corner a forward ray from the nose's side wall
    # hits the nose itself, which would otherwise eat holes into the nose.
    eyes_cr = []
    for eye in eyeballs:
        ev = [eye.matrix_world @ v.co for v in eye.data.vertices]
        c = sum(ev, Vector()) / len(ev)
        eyes_cr.append((c, sum((v - c).length for v in ev) / len(ev)))
    for _ in range(30):
        verts = [mw @ v.co for v in bm.verts]
        bm.verts.index_update()
        bvh = BVHTree.FromPolygons(verts, [[v.index for v in f.verts] for f in bm.faces])
        hidden = []
        for v in bm.verts:
            if not v.is_boundary:
                continue
            p = verts[v.index]
            if not any((p - c).length <= reach for c, rad in eyes_cr):
                continue
            hit = bvh.ray_cast(p + front * 2e-4, front, 0.05)
            if hit[0] is not None:
                hidden.append(v)
        if not hidden:
            break
        kill = list({f for v in hidden for f in v.link_faces})
        removed += len(kill)
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        loose = [v for v in bm.verts if not v.link_faces]
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(body.data)
    body.data.update()
    bm.free()
    return removed


def eyelid_rims(body, eye_centers):
    """{side: [Vector world points, ordered]} for the boundary loop nearest each eye centre."""
    bm = bmesh.new()
    bm.from_mesh(body.data)
    mw = body.matrix_world
    adj = {}
    for e in bm.edges:
        if e.is_boundary:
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
    rims = {}
    for side, c in eye_centers.items():
        c = Vector(c)
        best = min(loops, key=lambda l: (sum(l, Vector()) / len(l) - c).length)
        if (sum(best, Vector()) / len(best) - c).length > 0.025:
            raise RuntimeError(f"no eyelid rim near the {side} eye")
        rims[side] = best
    return rims


def rim_frame(rim, side_sign):
    """Opening frame: centre, forward normal f, right r (toward the outer corner), up u, size."""
    pts = np.array([tuple(p) for p in rim])
    c = pts.mean(axis=0)
    _, _, vt = np.linalg.svd(pts - c)
    f = Vector(vt[2])
    if f.y > 0:
        f = -f  # face front (-Y)
    up = Vector((0, 0, 1))
    up = (up - f * up.dot(f)).normalized()
    right = up.cross(f).normalized()  # viewer's right
    if right.x * side_sign < 0:
        right = -right  # point to the outer corner of this eye
    loc = [((p - Vector(c)).dot(right), (p - Vector(c)).dot(up)) for p in rim]
    xs, ys = [q[0] for q in loc], [q[1] for q in loc]
    return {"c": Vector(c), "f": f, "r": right, "u": up, "width": max(xs) - min(xs), "height": max(ys) - min(ys),
            "loc": loc}


def _resample_closed(points, n):
    pts = [Vector(p) for p in points]
    seg = [(pts[(i + 1) % len(pts)] - pts[i]).length for i in range(len(pts))]
    total = sum(seg)
    out, acc, i = [], 0.0, 0
    for k in range(n):
        target = total * k / n
        while acc + seg[i] < target:
            acc += seg[i]
            i += 1
        t = (target - acc) / max(seg[i], 1e-9)
        out.append(pts[i].lerp(pts[(i + 1) % len(pts)], t))
    return out


def _arc(points, n):
    pts = [Vector(p) for p in points]
    seg = [(pts[i + 1] - pts[i]).length for i in range(len(pts) - 1)]
    total = sum(seg)
    out, acc, i = [], 0.0, 0
    for k in range(n):
        target = total * k / (n - 1)
        while i < len(seg) - 1 and acc + seg[i] < target:
            acc += seg[i]
            i += 1
        t = min(1.0, (target - acc) / max(seg[i], 1e-9))
        out.append(pts[i].lerp(pts[i + 1], t))
    return out


def split_lids(rim, fr):
    """Upper and lower lid arcs, each ordered inner corner → outer corner."""
    loc = fr["loc"]
    i_in = min(range(len(rim)), key=lambda i: loc[i][0])
    i_out = max(range(len(rim)), key=lambda i: loc[i][0])
    n = len(rim)
    a = [rim[(i_in + k) % n] for k in range(((i_out - i_in) % n) + 1)]
    b = [rim[(i_in - k) % n] for k in range(((i_in - i_out) % n) + 1)]
    mean_up = lambda arc: np.mean([(p - fr["c"]).dot(fr["u"]) for p in arc])  # noqa: E731
    return (a, b) if mean_up(a) > mean_up(b) else (b, a)


# ---------------------------------------------------------------------------------------------
# Geometry builders
# ---------------------------------------------------------------------------------------------
class MeshBuilder:
    def __init__(self):
        self.verts, self.faces, self.uvs, self.mats = [], [], [], []

    def v(self, p, uv=(0.5, 0.5)):
        self.verts.append(Vector(p))
        self.uvs.append(uv)
        return len(self.verts) - 1

    def f(self, idx, mat=0):
        self.faces.append(tuple(idx))
        self.mats.append(mat)

    def to_object(self, name, facing=None):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(v) for v in self.verts], [], self.faces)
        me.update()
        if facing is not None:
            orient(me, facing)
        layer = me.uv_layers.new(name="UVMap")
        for _ in range(max(self.mats, default=0) + 1):
            me.materials.append(None)  # slots first: material_index is clamped to existing slots
        for poly, mat in zip(me.polygons, self.mats):
            poly.material_index = mat
            poly.use_smooth = True
            for li in poly.loop_indices:
                layer.data[li].uv = self.uvs[me.loops[li].vertex_index]
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
        return obj


def orient(me, facing):
    """Consistent winding per connected piece; closed pieces outward, open sheets toward `facing`."""
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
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
        if any(e.is_boundary for f in comp for e in f.edges):
            if sum(f.normal.dot(facing) * f.calc_area() for f in comp) < 0:
                for f in comp:
                    f.normal_flip()
    bm.to_mesh(me)
    bm.free()


def _sclera_depth(rho, spec):
    """Depth behind the lid plane for a normalised radius rho (0 centre … 1 rim)."""
    return spec["white_back"] + spec["white_concave"] * (1.0 - rho ** 2)


def _behind_skin(q, f, skin, margin=0.0006):
    """A point that must stay hidden: if it sits in front of the skin seen along the eye axis
    (thin skin at the inner corner), move it just behind that skin."""
    hit = skin.ray_cast(q + f * 0.015, -f, 0.03)[0]
    if hit is not None and (q - hit).dot(f) > -margin:
        return hit - f * margin
    return q


def build_eye(side, rim, fr, spec, mb=None, skin=None):
    """Concave white + bag (mat 0), iris disc (mat 1), highlights (mat 2) for one eye.
    With `skin` (BVH) the tucked-in white edge and bag are kept behind the skin."""
    mb = mb or MeshBuilder()
    c, f, r, u = fr["c"], fr["f"], fr["r"], fr["u"]
    rim_s = _resample_closed(rim, spec["rim_segments"])
    rings = spec["white_rings"]
    # concave white: ring 0 = rim pushed out and back so the lid edge overlaps it
    grid = []
    rhos = [1.0 + spec["white_overlap"]] + [1.0 - k / rings for k in range(rings)]
    for k, rho_s in enumerate(rhos):
        rho = min(rho_s, 1.0)
        ring = []
        for p in rim_s:
            d = p - c
            d_plane = d - f * d.dot(f)
            q = c + d_plane * rho_s + f * d.dot(f) * rho
            q = q - f * _sclera_depth(rho, spec)
            # UV: planar in the opening frame, normalised to the opening box
            uv = (0.5 + (q - c).dot(r) / (fr["width"] * 1.3), 0.5 + (q - c).dot(u) / (fr["height"] * 2.2))
            ring.append(mb.v(q, uv))
        grid.append(ring)
    if skin is not None:
        for i in grid[0]:
            mb.verts[i] = _behind_skin(mb.verts[i], f, skin)
    centre = mb.v(c - f * _sclera_depth(0.0, spec), (0.5, 0.5))
    n = len(rim_s)
    rings = len(rhos) - 1
    for k in range(rings):
        for i in range(n):
            j = (i + 1) % n
            mb.f((grid[k][i], grid[k][j], grid[k + 1][j], grid[k + 1][i]), 0)
    for i in range(n):
        mb.f((grid[rings][i], grid[rings][(i + 1) % n], centre), 0)
    # bag: skirt from the white's rim straight back into the head
    bag = []
    for i, p in enumerate(rim_s):
        q = mb.verts[grid[0][i]] - f * spec["bag_depth"]
        q = c + (q - c) * 0.9
        bag.append(mb.v(_behind_skin(q, f, skin) if skin is not None else q, mb.uvs[grid[0][i]]))
    for i in range(n):
        j = (i + 1) % n
        mb.f((grid[0][j], grid[0][i], bag[i], bag[j]), 0)

    # iris: disc in front of the white, top tucked under the upper lid
    ri = min(spec["iris_h_ratio"] * fr["height"], spec["iris_w_ratio"] * fr["width"])
    ic = c + u * (fr["height"] * spec["iris_raise"]) + r * (fr["width"] * spec["iris_shift_in"]) * -1.0
    aspect = spec.get("iris_aspect", 1.0)
    white_bvh = BVHTree.FromPolygons(mb.verts, mb.faces)

    def on_white(p, ahead):
        """Project along the eye's forward axis onto the concave white; past its edge (under the
        lids) keep the rim depth."""
        d = p - c
        d_plane = d - f * d.dot(f)
        hit, _, _, _ = white_bvh.ray_cast(c + d_plane + f * 0.02, -f, 0.05)
        if hit is not None:
            return hit + f * ahead
        return c + d_plane - f * (spec["white_back"] - ahead)

    segs, iris_rings = 48, 8
    iris_grid = []
    for k in range(iris_rings + 1):
        rr = ri * (1.0 - k / iris_rings)
        ring = []
        for s in range(segs):
            a = 2 * math.pi * s / segs
            p = ic + (r * math.cos(a) + u * (math.sin(a) * aspect)) * rr
            uv = (0.5 + 0.5 * (rr / ri) * math.cos(a), 0.5 + 0.5 * (rr / ri) * math.sin(a))
            ring.append(mb.v(on_white(p, spec["iris_ahead"]), uv))
        iris_grid.append(ring)
    ic_v = mb.v(on_white(ic, spec["iris_ahead"]), (0.5, 0.5))
    for k in range(iris_rings):
        for s in range(segs):
            t = (s + 1) % segs
            mb.f((iris_grid[k][s], iris_grid[k][t], iris_grid[k + 1][t], iris_grid[k + 1][s]), 1)
    for s in range(segs):
        mb.f((iris_grid[iris_rings][s], iris_grid[iris_rings][(s + 1) % segs], ic_v), 1)

    # highlights: one large upper and one small lower disc (same screen side on both eyes)
    viewer_right = Vector((1, 0, 0))
    hr = r if r.dot(viewer_right) > 0 else -r
    for (ox, oy, size) in spec["highlights"]:
        hc = ic + hr * (ox * ri) + u * (oy * ri * aspect)
        ring = []
        for s in range(12):
            a = 2 * math.pi * s / 12
            p = hc + (hr * math.cos(a) * 1.1 + u * math.sin(a)) * (size * ri)
            ring.append(mb.v(on_white(p, spec["highlight_ahead"]), (0.5, 0.5)))
        cv = mb.v(on_white(hc, spec["highlight_ahead"]), (0.5, 0.5))
        for s in range(12):
            mb.f((ring[s], ring[(s + 1) % 12], cv), 2)
    return mb


def _band(mb, arc, frame, width_fn, thick_fn, ahead, mat, skin=None, overlap=0.0):
    """Solid band with a triangular section along `arc` (inner → outer), tapering at both ends.
    The inner edge overlaps the eye opening by `overlap`; the outer edge is laid on the lid skin."""
    c, f = frame["c"], frame["f"]
    sections = []
    n = len(arc)
    for i, p in enumerate(arc):
        s = i / (n - 1)
        out = p - c
        out = (out - f * out.dot(f)).normalized()
        w, th = width_fn(s), thick_fn(s)
        base_in = p + f * ahead - out * overlap
        base_out = p + out * w
        nrm = f
        if skin is not None:
            hit, hn, _, _ = skin.ray_cast(base_out + f * 0.01, -f, 0.02)
            if hit is None:
                hit, hn, _, _ = skin.find_nearest(base_out)
            if hit is not None:
                hn = hn if hn.dot(f) > 0 else -hn
                base_out, nrm = hit + hn * ahead, hn
        sections.append([base_in, base_out, nrm, th])
    for _ in range(2):  # relax the projected outer edge (lid creases make it zig-zag)
        outs = [s[1] for s in sections]
        for i in range(1, n - 1):
            sections[i][1] = (outs[i - 1] + outs[i] * 2 + outs[i + 1]) / 4
    for i, (base_in, base_out, nrm, th) in enumerate(sections):
        apex = base_in.lerp(base_out, 0.4) + (f + nrm).normalized() * th
        sections[i] = [mb.v(base_in), mb.v(apex), mb.v(base_out)]
    for i in range(n - 1):
        a, b = sections[i], sections[i + 1]
        for k in range(3):
            k2 = (k + 1) % 3
            mb.f((a[k], b[k], b[k2], a[k2]), mat)
    mb.f(tuple(reversed(sections[0])), mat)
    mb.f(tuple(sections[-1]), mat)


def build_lashes(side, rim, fr, skin_bvh, spec, mb=None):
    """Upper lash band with an outer wing, short lower lash, double-eyelid crease (mat 0 lash, 1 crease)."""
    mb = mb or MeshBuilder()
    upper, lower = split_lids(rim, fr)
    up_arc = _arc(upper, 24)
    # outer wing: continue past the outer corner, turning up and out
    tail = up_arc[-1]
    tangent = (up_arc[-1] - up_arc[-3]).normalized()
    wing_dir = (tangent * math.cos(math.radians(spec["wing_angle"])) + fr["u"] * math.sin(math.radians(spec["wing_angle"]))).normalized()
    wing = []
    for t in (0.35, 0.7, 1.0):  # laid on the skin as the face wraps back at the outer corner
        q = tail + wing_dir * spec["wing_length"] * t
        hit, hn, _, _ = skin_bvh.find_nearest(q)
        if hit is not None:
            hn = hn if hn.dot(fr["f"]) > 0 else -hn
            q = hit + hn * 0.0003
        wing.append(q)
    arc = up_arc + wing
    n_main = len(up_arc)

    def width(s):
        k = s * (len(arc) - 1)
        if k <= n_main - 1:
            t = k / (n_main - 1)
            return spec["lash_width"] * (0.45 + 0.55 * M.smoothstep(0.0, 0.7, t))
        t = (k - (n_main - 1)) / (len(arc) - n_main)
        return spec["lash_width"] * (1.0 - 0.85 * t)

    def thick(s):
        k = s * (len(arc) - 1)
        if k <= n_main - 1:
            t = k / (n_main - 1)
            return spec["lash_thickness"] * (0.35 + 0.65 * M.smoothstep(0.0, 0.75, t)) * (0.4 if t < 0.04 else 1.0)
        t = (k - (n_main - 1)) / (len(arc) - n_main)
        return spec["lash_thickness"] * (1.0 - 0.9 * t)

    _band(mb, arc, fr, width, thick, spec["lash_ahead"], 0, skin_bvh, spec["lash_overlap"])
    # lower lash: thin, outer third only
    lo = _arc(lower, 14)
    lo = lo[int(len(lo) * 0.6):]
    if len(lo) > 2:
        _band(mb, lo, fr, lambda s: spec["lower_lash_width"] * (0.3 + 0.7 * s),
              lambda s: spec["lower_lash_thickness"] * (0.3 + 0.7 * s), spec["lash_ahead"] * 0.5, 0, skin_bvh,
              spec["lash_overlap"] * 0.3)
    # crease: a thin strip on the skin above the upper lid
    crease = []
    for i, p in enumerate(up_arc):
        s = i / (len(up_arc) - 1)
        if s < spec["crease_from"] or s > 0.97:
            continue
        out = p - fr["c"]
        out = (out - fr["f"] * out.dot(fr["f"])).normalized()
        q = p + out * spec["crease_offset"] * (0.7 + 0.3 * math.sin(math.pi * s)) + fr["f"] * 0.004
        hit, nrm, _, _ = skin_bvh.find_nearest(q)
        if hit is None:
            continue
        if nrm.dot(fr["f"]) < 0:
            nrm = -nrm
        crease.append((hit, nrm))
    if len(crease) > 2:
        rows = []
        for i, (p, nrm) in enumerate(crease):
            s = i / (len(crease) - 1)
            tangent = (crease[min(i + 1, len(crease) - 1)][0] - crease[max(i - 1, 0)][0]).normalized()
            side_v = nrm.cross(tangent).normalized()
            w = spec["crease_width"] * math.sin(math.pi * min(1.0, 0.15 + 0.85 * s)) + 1e-5
            base = p + nrm * spec["crease_lift"]
            rows.append([mb.v(base - side_v * w), mb.v(base + nrm * 0.00015), mb.v(base + side_v * w)])
        for i in range(len(rows) - 1):
            a, b = rows[i], rows[i + 1]
            mb.f((a[0], b[0], b[1], a[1]), 1)
            mb.f((a[1], b[1], b[2], a[2]), 1)
    return mb


def skin_bvh(body, chin_z):
    mw = body.matrix_world
    verts = [mw @ v.co for v in body.data.vertices]
    polys = [list(p.vertices) for p in body.data.polygons if min(verts[i].z for i in p.vertices) > chin_z]
    return BVHTree.FromPolygons(verts, polys)


def build(body, rig, eye_centers, chin_z, spec, prefix="Detective", head_bone=HEAD_BONE):
    """Returns ({side: eye object}, lashes object, rim frames)."""
    rims = eyelid_rims(body, eye_centers)
    bvh = skin_bvh(body, chin_z)
    eyes, frames = {}, {}
    lash_mb = MeshBuilder()
    for side, sgn in (("L", 1), ("R", -1)):
        fr = rim_frame(rims[side], sgn)
        frames[side] = fr
        mb = build_eye(side, rims[side], fr, spec, skin=bvh)
        eyes[side] = mb.to_object(f"{prefix}_Eye_{side}", facing=fr["f"])
        build_lashes(side, rims[side], fr, bvh, spec, lash_mb)
    lashes = lash_mb.to_object(f"{prefix}_Lashes", facing=Vector((0, -1, 0)))
    for obj in (*eyes.values(), lashes):
        M.rigid_weight(obj, head_bone)
        obj.parent = rig
        obj.matrix_parent_inverse = rig.matrix_world.inverted()
        M.ensure_armature(obj, rig)
    return eyes, lashes, frames


# ---------------------------------------------------------------------------------------------
# Layered toon normals (aVersionOfReality "custom normals workflow"): a clean source shape carries
# the cel terminator, the mesh's own small-scale relief is layered back on top of it
# ---------------------------------------------------------------------------------------------
def _unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-12)


def smooth_vectors(vectors, edges, iterations):
    """Laplacian smoothing of per-vertex unit vectors over the mesh edges."""
    out = vectors.copy()
    deg = np.bincount(edges.ravel(), minlength=len(vectors)).astype(np.float64)[:, None]
    for _ in range(iterations):
        acc = np.zeros_like(out)
        np.add.at(acc, edges[:, 0], out[edges[:, 1]])
        np.add.at(acc, edges[:, 1], out[edges[:, 0]])
        out = _unit(out + acc / np.maximum(deg, 1.0))
    return out


def layered_toon_normals(obj, center, radii, weights, detail=1.0, smooth=20, base="raw"):
    """Custom normals = blend(own, ellipsoid + detail * (own - smoothed own), weight).

    * ellipsoid (centre/radii in world space): the clean source shape that sets the terminator;
    * own - smoothed own: high-pass relief (nose bridge, lips, brow ridge, lid crease) that survives;
    * base="smooth" blends toward the smoothed normals instead of the raw ones (hair: no crumple).
    Writes per-vertex custom normals (object space)."""
    me = obj.data
    n = len(me.vertices)
    co = np.empty(n * 3)
    me.vertices.foreach_get("co", co)
    raw = np.empty(n * 3)
    me.vertex_normals.foreach_get("vector", raw)
    edges = np.empty(len(me.edges) * 2, np.int64)
    me.edges.foreach_get("vertices", edges)
    co, raw, edges = co.reshape(-1, 3), _unit(raw.reshape(-1, 3)), edges.reshape(-1, 2)
    soft = smooth_vectors(raw, edges, smooth)
    m = np.array(obj.matrix_world)
    m3 = m[:3, :3]
    grad = (co @ m3.T + m[:3, 3] - np.asarray(center)) / np.asarray(radii, float) ** 2
    target = _unit(_unit(grad @ m3) + detail * (raw - soft))
    under = soft if base == "smooth" else raw
    w = np.clip(np.asarray(weights, float), 0.0, 1.0)[:, None]
    out = _unit(under * (1.0 - w) + target * w)
    me.normals_split_custom_set_from_vertices([tuple(v) for v in out])
    return out


def head_ellipsoid(body, chin_z, top_z):
    """Centre and radii (world) of the head ellipsoid fitted to the skin above the chin."""
    mw = np.array(body.matrix_world)
    co = np.empty(len(body.data.vertices) * 3)
    body.data.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3]
    head = co[co[:, 2] > chin_z]
    centre = (0.0, float(0.5 * (head[:, 1].min() + head[:, 1].max())), chin_z + 0.55 * (top_z - chin_z))
    radii = (float(np.percentile(np.abs(head[:, 0]), 95)), float(0.5 * (head[:, 1].max() - head[:, 1].min())),
             float(0.6 * (top_z - chin_z)))
    return centre, radii, co[:, 2]


def group_weights(obj, name):
    """Per-vertex weights of a vertex group (0 where unassigned); None if the group is missing."""
    group = obj.vertex_groups.get(name)
    if group is None:
        return None
    out = np.zeros(len(obj.data.vertices))
    for v in obj.data.vertices:
        for g in v.groups:
            if g.group == group.index:
                out[v.index] = g.weight
                break
    return out


def apply_head_toon_normals(body, hair_objects, chin_z, top_z, toon=None, facets=None):
    """Face (fading out below the chin) and hair custom normals for cel shading. Facet-sculpt regions
    keep most of their own normals (`facet_keep`), so the planes and ridges survive the ellipsoid."""
    toon = {**TOON_DEFAULT, **(toon or {})}
    centre, radii, z = head_ellipsoid(body, chin_z, top_z)
    t = np.clip((z - (chin_z - 0.03)) / 0.04, 0.0, 1.0)
    mix = toon["face_mix"] * t * t * (3 - 2 * t)
    if facets is None:
        facets = group_weights(body, FACET_GROUP)
    if facets is not None:
        mix = mix * (1.0 - toon["facet_keep"] * np.clip(facets, 0.0, 1.0))
    layered_toon_normals(body, centre, radii, mix, detail=toon["face_detail"], smooth=toon["face_smooth"])
    hair_radii = tuple(r * toon["hair_scale"] for r in radii)
    for hair in hair_objects:
        layered_toon_normals(hair, centre, hair_radii, np.full(len(hair.data.vertices), toon["hair_mix"]),
                             detail=0.0, smooth=toon["hair_smooth"], base="smooth")
