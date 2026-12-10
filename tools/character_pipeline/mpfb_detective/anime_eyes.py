"""Anime eyes rebuilt on the MPFB eyelid opening (concentric spherical-cap geometry):

* eye white (sclera): a concentric shallow spherical cap centred on the eye-bone pivot
  (`joint-l/r-eye`) with its outer rim tucked behind the eyelids plus a backward "bag" skirt so
  no gap shows from any angle; weighted to `mixamorig:Head`.
* iris: a separate disc on a concentric sphere `iris_ahead` (+0.5 mm) in front of the sclera,
  weighted to `mixamorig:LeftEye` / `mixamorig:RightEye`. Because both surfaces share the exact
  bone pivot, eye-bone rotation (±15°+ yaw/pitch) glides strictly along the concentric sphere with
  zero sclera penetration.
* highlights: two small discs on a concentric sphere `highlight_ahead` (+0.8 mm) in front of the
  sclera, following the eye bone without clipping.
* upper lash line: a solid dark band with a triangular section along the upper lid, thick toward
  the outer corner and ending in an upturned wing; a short thin lower lash at the outer third;
* double-eyelid crease: a thin mesh line on the skin above the upper lid.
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
# Defaults in metres (tuned on the 1.75 m detective; right-sized polycount ~1,200 tris total).
DEFAULT_SPEC = {
    "rim_segments": 32, "white_rings": 4, "white_overlap": 0.12, "white_back": 0.0012, "white_concave": 0.0022,
    "bag_depth": 0.004,
    "iris_segments": 28, "iris_rings": 4, "highlight_segments": 10,
    "iris_h_ratio": 0.68, "iris_w_ratio": 0.34, "iris_aspect": 1.08, "iris_raise": 0.08, "iris_shift_in": 0.02,
    "iris_ahead": 0.0005, "highlights": [(-0.32, 0.42, 0.28), (0.34, -0.40, 0.12)], "highlight_ahead": 0.0008,
    "lash_width": 0.0028, "lash_thickness": 0.0012, "lash_ahead": 0.0004, "lash_overlap": 0.0007,
    "wing_angle": 22.0, "wing_length": 0.0045, "lower_lash_width": 0.0009, "lower_lash_thickness": 0.0004,
    "crease_from": 0.12, "crease_offset": 0.0038, "crease_width": 0.00085, "crease_lift": 0.00060,
}
# Layered toon normals (see layered_toon_normals); detail 0.6 keeps the nose-side shadow clean.
# facet_keep: share of the ellipsoid mix removed on the facet-sculpt regions (sculpt.GROUP_NAME), so
# the jaw / chin / nose planes keep their own normals and edges.
TOON_DEFAULT = {"face_mix": 0.85, "face_detail": 0.6, "face_smooth": 20, "facet_keep": 0.85,
                "hair_mix": 0.75, "hair_smooth": 4, "hair_scale": 1.15,
                "nose_under_normal": None}
FACET_GROUP = "detective-facets"
NOSE_UNDER_ATTR = "anime_nose_under"


# ---------------------------------------------------------------------------------------------
# Eyelid rim: fast local-BVH socket opening (no external MPFB eyeball asset required)
# ---------------------------------------------------------------------------------------------
def _resolve_eye_centers(eyeballs_or_centers) -> list[Vector]:
    """Accept either world coordinates (dict/list of Vectors/tuples) or legacy Blender eye objects."""
    if isinstance(eyeballs_or_centers, dict):
        items = list(eyeballs_or_centers.values())
    else:
        items = list(eyeballs_or_centers)
    centers = []
    for item in items:
        if hasattr(item, "data") and hasattr(item, "matrix_world"):
            emw = item.matrix_world
            ev = [emw @ v.co for v in item.data.vertices]
            centers.append(sum(ev, Vector()) / len(ev))
        else:
            centers.append(Vector(item))
    return centers


def _local_bvh(bm, mw, centers: list[Vector], radius: float):
    """Build a tiny BVHTree strictly from faces near `centers` (~400 faces, <1 ms)."""
    v_map = {}
    bvh_verts, bvh_polys = [], []
    r2 = radius * radius
    for f in bm.faces:
        fc = mw @ f.calc_center_median()
        if not any((fc - c).length_squared <= r2 for c in centers):
            continue
        poly = []
        for v in f.verts:
            idx = v_map.get(v.index)
            if idx is None:
                idx = len(bvh_verts)
                v_map[v.index] = idx
                bvh_verts.append(mw @ v.co)
            poly.append(idx)
        bvh_polys.append(poly)
    return BVHTree.FromPolygons(bvh_verts, bvh_polys)


def open_sockets(body, eyeballs_or_centers, reach=0.025):
    """Delete the closed MPFB eye-socket interior domes and fornix linings using a fast local BVH
    around `eye_centers` (`joint-l/r-eye`), leaving clean open eyelid boundary loops.

    No external MPFB `high-poly.mhclo` eyeball asset is needed (legacy eye objects are still
    accepted for panel compatibility). Returns the number of faces removed.
    """
    centers = _resolve_eye_centers(eyeballs_or_centers)
    mw = body.matrix_world
    front = Vector((0, -1, 0))
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()

    # Phase 1: remove the closed inner socket dome directly around/behind each eye joint centre.
    # On hm08, the closed dome wraps tightly around joint-l/r-eye (radius ~12-15 mm) and is
    # occluded from the front (-Y) by the eyelids or sits behind the eye centre plane (y > c.y - 4 mm).
    bvh = _local_bvh(bm, mw, centers, reach + 0.015)
    covered = set()
    for v in bm.verts:
        p = mw @ v.co
        for c in centers:
            d = p - c
            if d.length > 0.0185:
                continue
            # Strictly inside the orbital dome (behind or occluded from front by eyelids)
            if d.y > -0.003 or bvh.ray_cast(p + front * 2e-4, front, 0.035)[0] is not None:
                covered.add(v)
                break
    kill = [f for f in bm.faces if all(v in covered for v in f.verts)]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    removed = len(kill)

    # Phase 2: ring-by-ring erosion of the hidden conjunctival lining up to the visible lid margin,
    # using a local BVH (~400 faces, <1 ms/pass) and a true elliptical cylinder check so the inner
    # corner never eats into the nose wall.
    rx, rz = 0.0215, 0.0185
    for _ in range(24):
        bvh = _local_bvh(bm, mw, centers, reach + 0.015)
        hidden = []
        for v in bm.verts:
            if not v.is_boundary:
                continue
            p = mw @ v.co
            in_ellipse = False
            for c in centers:
                dx, dy, dz = p.x - c.x, p.y - c.y, p.z - c.z
                if abs(dy) <= reach and (dx / rx) ** 2 + (dz / rz) ** 2 <= 1.0:
                    in_ellipse = True
                    break
            if not in_ellipse:
                continue
            hit = bvh.ray_cast(p + front * 2e-4, front, 0.045)
            if hit[0] is not None:
                hidden.append(v)
        if not hidden:
            break
        kill = list({f for v in hidden for f in v.link_faces})
        removed += len(kill)
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        loose = [v for v in bm.verts if not v.link_faces]
        if loose:
            bmesh.ops.delete(bm, geom=loose, context="VERTS")

    # Clean up any tiny stray disconnected interior socket islands/holes left behind the eye centre
    adj = {}
    for e in bm.edges:
        if e.is_boundary:
            a, b = e.verts
            adj.setdefault(a, []).append(b)
            adj.setdefault(b, []).append(a)
    seen = set()
    stray_faces = set()
    for start in adj:
        if start in seen:
            continue
        loop, stack = [], [start]
        seen.add(start)
        while stack:
            cur = stack.pop()
            loop.append(cur)
            for nb in adj.get(cur, ()):
                if nb not in seen:
                    seen.add(nb)
                    stack.append(nb)
        if len(loop) < 14:
            lc = sum((mw @ v.co for v in loop), Vector()) / len(loop)
            if any((lc - c).length < 0.030 and lc.y > c.y + 0.004 for c in centers):
                for v in loop:
                    stray_faces.update(v.link_faces)
    if stray_faces:
        removed += len(stray_faces)
        bmesh.ops.delete(bm, geom=list(stray_faces), context="FACES")
        loose = [v for v in bm.verts if not v.link_faces]
        if loose:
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
        if len(loop) >= 12:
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


def _behind_skin(q, f, skin, margin=0.0006):
    """A point that must stay hidden: if it sits in front of the skin seen along the eye axis
    (thin skin at the inner corner), move it just behind that skin."""
    hit = skin.ray_cast(q + f * 0.015, -f, 0.03)[0]
    if hit is not None and (q - hit).dot(f) > -margin:
        return hit - f * margin
    return q


def build_eye(side, rim, fr, spec, mb=None, skin=None, bone_center=None):
    """Concentric spherical-cap white + bag (mat 0), iris disc (mat 1), highlights (mat 2).

    The sclera front cap, iris disc, and highlights are built on strictly concentric spheres
    centred at `bone_center` (`joint-l/r-eye`) with radii:
        R_sclera < R_iris = R_sclera + iris_ahead < R_hl = R_sclera + highlight_ahead < R_lid_rim
    Because `LeftEye`/`RightEye` pivots at `bone_center`, any gaze rotation glides the iris and
    highlights strictly along their concentric spheres with zero sclera penetration.
    """
    mb = mb or MeshBuilder()
    c, f, r, u = fr["c"], fr["f"], fr["r"], fr["u"]
    rim_s = _resample_closed(rim, spec["rim_segments"])
    rings = spec["white_rings"]

    # Concentric pivot: exact eye-bone head (fallback: 11 mm behind eyelid centre)
    pivot = Vector(bone_center) if bone_center is not None else (c - f * 0.011)
    # Choose R_sclera safely inside the eyelid rim so neither iris nor highlights poke through skin
    r_rim_min = min((p - pivot).length for p in rim_s)
    d_center = (c - pivot).length
    r_sclera = max(0.0095, min(d_center - spec["white_back"], r_rim_min - spec["highlight_ahead"] - 0.0007))
    r_iris = r_sclera + spec["iris_ahead"]
    r_hl = r_sclera + spec["highlight_ahead"]

    def on_sphere(p: Vector, rad: float) -> Vector:
        d = p - pivot
        return pivot + (d.normalized() if d.length > 1e-8 else f) * rad

    # Sclera: ring 0 = outer flange tucked behind the lid skin; rings 1..rings = concentric cap
    grid = []
    rhos = [1.0 + spec["white_overlap"]] + [1.0 - k / rings for k in range(rings)]
    for k, rho_s in enumerate(rhos):
        rho = min(rho_s, 1.0)
        ring = []
        for p in rim_s:
            d = p - c
            d_plane = d - f * d.dot(f)
            q_flat = c + d_plane * rho_s + f * d.dot(f) * rho
            if k == 0:
                # Outer overlap flange sits slightly behind the sphere & skin to seal the socket 360°
                q = on_sphere(q_flat, r_sclera - 0.0005)
            else:
                q = on_sphere(q_flat, r_sclera)
            uv = (0.5 + (q - c).dot(r) / (fr["width"] * 1.3), 0.5 + (q - c).dot(u) / (fr["height"] * 2.2))
            ring.append(mb.v(q, uv))
        grid.append(ring)
    if skin is not None:
        for i in grid[0]:
            mb.verts[i] = _behind_skin(mb.verts[i], f, skin)
    centre = mb.v(on_sphere(c, r_sclera), (0.5, 0.5))
    n = len(rim_s)
    n_rings = len(rhos) - 1
    for k in range(n_rings):
        for i in range(n):
            j = (i + 1) % n
            mb.f((grid[k][i], grid[k][j], grid[k + 1][j], grid[k + 1][i]), 0)
    for i in range(n):
        mb.f((grid[n_rings][i], grid[n_rings][(i + 1) % n], centre), 0)

    # Bag skirt: extends backward into the head from the outer flange so no oblique gap ever shows
    bag = []
    for i in range(n):
        q = mb.verts[grid[0][i]] - f * spec["bag_depth"]
        q = c + (q - c) * 0.9
        bag.append(mb.v(_behind_skin(q, f, skin) if skin is not None else q, mb.uvs[grid[0][i]]))
    for i in range(n):
        j = (i + 1) % n
        mb.f((grid[0][j], grid[0][i], bag[i], bag[j]), 0)

    # Iris: concentric spherical-cap disc at radius R_iris = R_sclera + iris_ahead
    # Fixed degenerate center bug: k runs 0 .. iris_rings-1 (no rr=0 duplicate ring!)
    ri = min(spec["iris_h_ratio"] * fr["height"], spec["iris_w_ratio"] * fr["width"])
    ic = c + u * (fr["height"] * spec["iris_raise"]) + r * (fr["width"] * spec["iris_shift_in"]) * -1.0
    aspect = spec.get("iris_aspect", 1.0)
    segs = spec.get("iris_segments", 28)
    iris_rings = spec.get("iris_rings", 4)
    iris_grid = []
    for k in range(iris_rings):
        rr = ri * (1.0 - k / iris_rings)
        ring = []
        for s in range(segs):
            a = 2 * math.pi * s / segs
            p = ic + (r * math.cos(a) + u * (math.sin(a) * aspect)) * rr
            uv = (0.5 + 0.5 * (rr / ri) * math.cos(a), 0.5 + 0.5 * (rr / ri) * math.sin(a))
            ring.append(mb.v(on_sphere(p, r_iris), uv))
        iris_grid.append(ring)
    ic_v = mb.v(on_sphere(ic, r_iris), (0.5, 0.5))
    for k in range(iris_rings - 1):
        for s in range(segs):
            t = (s + 1) % segs
            mb.f((iris_grid[k][s], iris_grid[k][t], iris_grid[k + 1][t], iris_grid[k + 1][s]), 1)
    for s in range(segs):
        mb.f((iris_grid[iris_rings - 1][s], iris_grid[iris_rings - 1][(s + 1) % segs], ic_v), 1)

    # Highlights: two small discs on the concentric sphere R_hl = R_sclera + highlight_ahead
    hl_segs = spec.get("highlight_segments", 10)
    viewer_right = Vector((1, 0, 0))
    hr = r if r.dot(viewer_right) > 0 else -r
    for (ox, oy, size) in spec["highlights"]:
        hc = ic + hr * (ox * ri) + u * (oy * ri * aspect)
        ring = []
        for s in range(hl_segs):
            a = 2 * math.pi * s / hl_segs
            p = hc + (hr * math.cos(a) * 1.1 + u * math.sin(a)) * (size * ri)
            ring.append(mb.v(on_sphere(p, r_hl), (0.5, 0.5)))
        cv = mb.v(on_sphere(hc, r_hl), (0.5, 0.5))
        for s in range(hl_segs):
            mb.f((ring[s], ring[(s + 1) % hl_segs], cv), 2)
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
    up_arc = _arc(upper, 18)
    # outer wing: continue past the outer corner, turning up and out
    tail = up_arc[-1]
    tangent = (up_arc[-1] - up_arc[-3]).normalized()
    wing_dir = (tangent * math.cos(math.radians(spec["wing_angle"])) + fr["u"] * math.sin(math.radians(spec["wing_angle"]))).normalized()
    wing = []
    for t in (0.4, 0.75, 1.0):  # laid on the skin as the face wraps back at the outer corner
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
    lo = _arc(lower, 12)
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


def build(body, rig, eye_centers, chin_z, spec, prefix="Detective", head_bone=HEAD_BONE, bone_centers=None):
    """Returns ({side: eye object}, lashes object, rim frames).
    `bone_centers`: optional {side: world Vector} of the exact eye-bone pivots (`joint-l/r-eye`)."""
    rims = eyelid_rims(body, eye_centers)
    bvh = skin_bvh(body, chin_z)
    eyes, frames = {}, {}
    lash_mb = MeshBuilder()
    for side, sgn in (("L", 1), ("R", -1)):
        fr = rim_frame(rims[side], sgn)
        frames[side] = fr
        bc = bone_centers[side] if bone_centers and side in bone_centers else eye_centers.get(side)
        mb = build_eye(side, rims[side], fr, spec, skin=bvh, bone_center=bc)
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


def layered_toon_normals(obj, center, radii, weights, detail=1.0, smooth=20, base="raw", nose_under_normal=None):
    """Custom normals = blend(own, ellipsoid + detail * (own - smoothed own), weight).

    * ellipsoid (centre/radii in world space): the clean source shape that sets the terminator;
    * own - smoothed own: high-pass relief (nose bridge, lips, brow ridge, lid crease) that survives;
    * base="smooth" blends toward the smoothed normals instead of the raw ones (hair: no crumple);
    * nose_under_normal: optional world-space normal applied cleanly to faces tagged with
      `anime_nose_under == 1` so the anime nose underside casts a crisp triangle shadow without
      bleeding onto the philtrum.
    """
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

    under_attr = me.attributes.get(NOSE_UNDER_ATTR) if nose_under_normal is not None else None
    if under_attr is not None:
        u_world = Vector(nose_under_normal).normalized()
        u_local = tuple((obj.matrix_world.to_3x3().inverted() @ u_world).normalized())
        loop_normals = [None] * len(me.loops)
        for poly in me.polygons:
            is_u = bool(under_attr.data[poly.index].value)
            for li in poly.loop_indices:
                loop_normals[li] = u_local if is_u else tuple(out[me.loops[li].vertex_index])
        me.normals_split_custom_set(loop_normals)
    else:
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
    layered_toon_normals(body, centre, radii, mix, detail=toon["face_detail"], smooth=toon["face_smooth"],
                         nose_under_normal=toon.get("nose_under_normal"))
    hair_radii = tuple(r * toon["hair_scale"] for r in radii)
    for hair in hair_objects:
        layered_toon_normals(hair, centre, hair_radii, np.full(len(hair.data.vertices), toon["hair_mix"]),
                             detail=0.0, smooth=toon["hair_smooth"], base="smooth")
