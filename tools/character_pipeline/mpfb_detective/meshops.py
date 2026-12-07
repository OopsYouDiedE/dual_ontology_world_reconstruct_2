"""Mesh operations shared by the MPFB detective build: UV islands, UV/pattern clipping, clearance, weights."""
from __future__ import annotations

import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree


# ---------------------------------------------------------------------------------------------
# UV islands
# ---------------------------------------------------------------------------------------------
def _loop_uv(face, vert, uv):
    for loop in face.loops:
        if loop.vert is vert:
            return loop[uv].uv
    raise KeyError


def is_uv_seam(edge, uv) -> bool:
    if len(edge.link_faces) != 2:
        return False
    f1, f2 = edge.link_faces
    return any((_loop_uv(f1, v, uv) - _loop_uv(f2, v, uv)).length_squared > 1e-10 for v in edge.verts)


def uv_islands(bm, uv) -> list[list]:
    bm.faces.ensure_lookup_table()
    seen, islands = set(), []
    seam = {e.index: is_uv_seam(e, uv) for e in bm.edges}
    for face in bm.faces:
        if face.index in seen:
            continue
        stack, comp = [face], []
        seen.add(face.index)
        while stack:
            f = stack.pop()
            comp.append(f)
            for e in f.edges:
                if seam[e.index]:
                    continue
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index)
                        stack.append(g)
        islands.append(comp)
    return islands


def island_info(faces, uv, mw, index) -> dict:
    us = np.array([tuple(l[uv].uv) for f in faces for l in f.loops])
    cs = np.array([tuple(mw @ l.vert.co) for f in faces for l in f.loops])
    return {"index": index, "faces": len(faces), "u0": us[:, 0].min(), "v0": us[:, 1].min(),
            "u1": us[:, 0].max(), "v1": us[:, 1].max(), "cu": us[:, 0].mean(), "cv": us[:, 1].mean(),
            "x0": cs[:, 0].min(), "x1": cs[:, 0].max(), "y0": cs[:, 1].min(), "y1": cs[:, 1].max(),
            "z0": cs[:, 2].min(), "z1": cs[:, 2].max(), "cx": cs[:, 0].mean(), "cy": cs[:, 1].mean(),
            "cz": cs[:, 2].mean()}


def islands_of(obj) -> list[dict]:
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv = bm.loops.layers.uv.active
    out = [island_info(f, uv, obj.matrix_world, i) for i, f in enumerate(uv_islands(bm, uv))]
    bm.free()
    return out


def keep_islands(obj, predicate) -> list[dict]:
    """Delete every UV island for which predicate(info) is False. Returns kept infos."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv = bm.loops.layers.uv.active
    kept, kill = [], []
    for i, faces in enumerate(uv_islands(bm, uv)):
        info = island_info(faces, uv, obj.matrix_world, i)
        (kept.append(info) if predicate(info) else kill.extend(faces))
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    _drop_loose(bm)
    bm.to_mesh(obj.data)
    obj.data.update()
    bm.free()
    return kept


def _drop_loose(bm):
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")


def tag_faces_by_island(obj, attr, classify):
    """Store an INT face attribute `attr` = classify(info) per UV island (survives later edits)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv = bm.loops.layers.uv.active
    layer = bm.faces.layers.int.get(attr) or bm.faces.layers.int.new(attr)
    for i, faces in enumerate(uv_islands(bm, uv)):
        tag = classify(island_info(faces, uv, obj.matrix_world, i))
        for f in faces:
            f[layer] = tag
    bm.to_mesh(obj.data)
    obj.data.update()
    bm.free()


# ---------------------------------------------------------------------------------------------
# Clipping along a scalar field defined in UV and/or pattern (world) space
# ---------------------------------------------------------------------------------------------
def uv_clip(obj, field, restrict=None):
    """Cut `obj` along the zero set of field(co_world, uv, island_info) and delete the negative side.

    UV seams are split first, so every vertex owns one UV and one island; crossing edges are split at
    the linear zero, new vertices get interpolated position/UV/bone weights, and the faces are
    re-connected through them, so the cut follows the curve instead of the original face borders.
    `restrict(info)` limits the cut to some islands (others are left untouched).
    """
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv = bm.loops.layers.uv.active
    dl = bm.verts.layers.deform.active
    mw = obj.matrix_world
    # Layers must exist before any element is referenced (adding one invalidates BMesh refs).
    tag = bm.faces.layers.int.get("_island") or bm.faces.layers.int.new("_island")
    infos = {}
    for i, faces in enumerate(uv_islands(bm, uv)):
        infos[i] = island_info(faces, uv, mw, i)
        for f in faces:
            f[tag] = i
    seams = [e for e in bm.edges if is_uv_seam(e, uv)]
    if seams:
        bmesh.ops.split_edges(bm, edges=seams)
    value, vuv, visl = {}, {}, {}
    for v in bm.verts:
        if not v.link_loops:
            continue
        isl = v.link_loops[0].face[tag]
        vuv[v] = v.link_loops[0][uv].uv.copy()
        visl[v] = isl
        info = infos[isl]
        if restrict is not None and not restrict(info):
            value[v] = 1.0
            continue
        f = float(field(mw @ v.co, vuv[v], info))
        value[v] = f if abs(f) > 1e-9 else 1e-9
    cut_verts = set()
    for e in list(bm.edges):
        a, b = e.verts
        if a not in value or b not in value:
            continue
        fa, fb = value[a], value[b]
        if fa * fb >= 0:
            continue
        t = fa / (fa - fb)
        co = a.co.lerp(b.co, t)
        new_uv = vuv[a].lerp(vuv[b], t)
        weights = {}
        if dl is not None:
            for k, w in a[dl].items():
                weights[k] = weights.get(k, 0.0) + (1 - t) * w
            for k, w in b[dl].items():
                weights[k] = weights.get(k, 0.0) + t * w
        _, nv = bmesh.utils.edge_split(e, a, t)
        nv.co = co
        for loop in nv.link_loops:
            loop[uv].uv = new_uv
        if dl is not None:
            d = nv[dl]
            d.clear()
            for k, w in weights.items():
                if w > 1e-5:
                    d[k] = w
        value[nv], vuv[nv], visl[nv] = 0.0, new_uv, visl[a]
        cut_verts.add(nv)
    for face in list(bm.faces):
        cuts = [l.vert for l in face.loops if l.vert in cut_verts]
        if len(cuts) < 2:
            continue
        pairs = [(cuts[i], cuts[i + 1]) for i in range(0, len(cuts) - 1, 2)]
        for p, q in pairs:
            if bm.edges.get((p, q)) is None:
                try:
                    bmesh.ops.connect_verts(bm, verts=[p, q])
                except Exception:
                    pass
    kill = [f for f in bm.faces if sum(value.get(v, 1.0) for v in f.verts) / len(f.verts) < 0]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    _drop_loose(bm)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-6)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=list(bm.edges))
    _drop_loose(bm)
    bm.faces.layers.int.remove(tag)
    bm.to_mesh(obj.data)
    obj.data.update()
    bm.free()


def subdivide(obj, cuts=1):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=cuts, use_grid_fill=True)
    bm.to_mesh(obj.data)
    obj.data.update()
    bm.free()


# ---------------------------------------------------------------------------------------------
# Geometry queries / clearance
# ---------------------------------------------------------------------------------------------
def world_bvh(objects, evaluated=False):
    verts, polys = [], []
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for obj in objects:
        src = obj.evaluated_get(depsgraph) if evaluated else obj
        me = src.to_mesh() if evaluated else obj.data
        mw = obj.matrix_world
        base = len(verts)
        verts.extend(mw @ v.co for v in me.vertices)
        polys.extend([base + i for i in p.vertices] for p in me.polygons)
        if evaluated:
            src.to_mesh_clear()
    return BVHTree.FromPolygons(verts, polys)


def vertex_adjacency(me):
    adj = [[] for _ in me.vertices]
    for e in me.edges:
        a, b = e.vertices
        adj[a].append(b)
        adj[b].append(a)
    return adj


def push_outside(obj, inner_objects, clearance, max_push=0.04, smooth=3, mask=None, search=None):
    """Move vertices of `obj` so they sit at least `clearance` outside the inner surfaces.

    Several inner layers are handled one at a time, innermost first (pass them outermost-first, as
    worn). A single union BVH is wrong for layered clothes: where the outer garment dips between
    shirt and skin, the nearest surface is the skin, so it is never pushed out of the shirt.
    """
    inner_objects = [o for o in inner_objects if o is not None]
    if len(inner_objects) > 1:
        for inner in reversed(inner_objects):
            push_outside(obj, [inner], clearance, max_push, smooth, mask,
                         search if search is not None else clearance + 0.035)
        return
    radius = search if search is not None else max_push + clearance + 0.05
    bvh = world_bvh(inner_objects)
    mw, mwi = obj.matrix_world, obj.matrix_world.inverted()
    me = obj.data
    n = len(me.vertices)
    disp = np.zeros((n, 3))
    for v in me.vertices:
        if mask is not None and not mask[v.index]:
            continue
        p = mw @ v.co
        hit, normal, _, dist = bvh.find_nearest(p, radius)
        if hit is None:
            continue
        signed = (p - hit).dot(normal)
        if signed < clearance:
            push = min(clearance - signed, max_push)
            disp[v.index] = np.array(normal) * push
    adj = vertex_adjacency(me)
    for _ in range(smooth):
        nxt = disp.copy()
        for i, nb in enumerate(adj):
            if nb:
                avg = disp[nb].mean(axis=0)
                # keep the larger push (never pull back below the clearance)
                nxt[i] = np.where(np.linalg.norm(avg) > np.linalg.norm(disp[i]), avg, disp[i])
        disp = nxt
    rot = mwi.to_3x3()
    for v in me.vertices:
        if disp[v.index].any():
            v.co += rot @ Vector(disp[v.index])
    me.update()


def pull_inside(obj, outer_objects, inset, z_top, blend=0.02):
    """Move vertices below `z_top` to at least `inset` inside the outer surfaces (tuck into boots)."""
    bvh = world_bvh(outer_objects)
    mw, mwi = obj.matrix_world, obj.matrix_world.inverted()
    me = obj.data
    for v in me.vertices:
        p = mw @ v.co
        if p.z > z_top:
            continue
        hit, normal, _, _ = bvh.find_nearest(p, 0.08)
        if hit is None:
            continue
        signed = (p - hit).dot(normal)
        if signed > -inset:
            k = smoothstep(z_top, z_top - blend, p.z)
            v.co = mwi @ p.lerp(hit - normal * inset, k)
    me.update()


def fit_gap(obj, inner_objects, gap_of_z, smooth=3, by_point=False):
    """Pull loose cloth in so it floats at most gap_of_z(z) off the inner surface (None = untouched).
    With by_point the function receives the world position instead of its height."""
    bvh = world_bvh(inner_objects)
    mw, mwi = obj.matrix_world, obj.matrix_world.inverted()
    me = obj.data
    disp = np.zeros((len(me.vertices), 3))
    for v in me.vertices:
        p = mw @ v.co
        gap = gap_of_z(p if by_point else p.z)
        if gap is None:
            continue
        hit, normal, _, _ = bvh.find_nearest(p, 0.15)
        if hit is None:
            continue
        signed = (p - hit).dot(normal)
        if signed > gap:
            disp[v.index] = -np.array(normal) * (signed - gap)
    adj = vertex_adjacency(me)
    for _ in range(smooth):
        disp = np.array([0.5 * disp[i] + 0.5 * disp[nb].mean(axis=0) if nb else disp[i] for i, nb in enumerate(adj)])
    rot = mwi.to_3x3()
    for v in me.vertices:
        if disp[v.index].any():
            v.co += rot @ Vector(disp[v.index])
    me.update()


def covered_mask(obj, outer_objects, reach=0.05, erode=2, candidates=None):
    """Vertices whose outward normal ray hits an outer layer within `reach`, eroded by `erode` rings."""
    bvh = world_bvh(outer_objects)
    mw = obj.matrix_world
    rot = mw.to_3x3()
    me = obj.data
    me.update()
    covered = np.zeros(len(me.vertices), bool)
    for v in me.vertices:
        if candidates is not None and not candidates[v.index]:
            continue
        p = mw @ v.co
        nrm = (rot @ v.normal).normalized()
        covered[v.index] = bvh.ray_cast(p + nrm * 0.0005, nrm, reach)[0] is not None
    adj = vertex_adjacency(me)
    for _ in range(erode):
        covered = covered & np.array([all(covered[j] for j in nb) for nb in adj])
    return covered


def offset_along_normals(obj, distance, mask=None):
    me = obj.data
    me.update()
    normals = [Vector(v.normal) for v in me.vertices]
    for v, nrm in zip(me.vertices, normals):
        if mask is None or mask[v.index]:
            v.co += nrm * distance
    me.update()


# ---------------------------------------------------------------------------------------------
# Weights and objects
# ---------------------------------------------------------------------------------------------
def ensure_armature(obj, rig):
    for m in list(obj.modifiers):
        if m.type == "ARMATURE":
            m.object = rig
            return
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig


def rigid_weight(obj, bone):
    for g in list(obj.vertex_groups):
        obj.vertex_groups.remove(g)
    g = obj.vertex_groups.new(name=bone)
    g.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")


def bone_groups(obj, rig):
    names = {b.name for b in rig.data.bones}
    return [g for g in obj.vertex_groups if g.name in names]


def strip_non_bone_groups(obj, rig):
    names = {b.name for b in rig.data.bones}
    for g in list(obj.vertex_groups):
        if g.name not in names:
            obj.vertex_groups.remove(g)


def transfer_weights(src, dst, rig, max_influences=4):
    """Nearest-surface weight copy from src (e.g. the body) to dst, limited to `max_influences`."""
    bvh_verts = [src.matrix_world @ v.co for v in src.data.vertices]
    polys = [list(p.vertices) for p in src.data.polygons]
    bvh = BVHTree.FromPolygons(bvh_verts, polys)
    names = {b.name for b in rig.data.bones}
    src_groups = {g.index: g.name for g in src.vertex_groups if g.name in names}
    vw = [{src_groups[g.group]: g.weight for g in v.groups if g.group in src_groups} for v in src.data.vertices]
    out = {}
    for v in dst.data.vertices:
        p = dst.matrix_world @ v.co
        hit, _, fi, _ = bvh.find_nearest(p)
        if hit is None:
            continue
        poly = polys[fi]
        acc = {}
        ws = [1.0 / max((bvh_verts[i] - hit).length, 1e-4) for i in poly]
        tot = sum(ws)
        for i, w in zip(poly, ws):
            for name, gw in vw[i].items():
                acc[name] = acc.get(name, 0.0) + gw * w / tot
        top = sorted(acc.items(), key=lambda kv: -kv[1])[:max_influences]
        s = sum(w for _, w in top) or 1.0
        out[v.index] = [(name, w / s) for name, w in top]
    for g in list(dst.vertex_groups):
        dst.vertex_groups.remove(g)
    groups = {}
    for idx, entries in out.items():
        for name, w in entries:
            g = groups.get(name) or dst.vertex_groups.new(name=name)
            groups[name] = g
            g.add([idx], w, "REPLACE")


def normalize_weights(obj, rig, max_influences=4):
    names = {b.name for b in rig.data.bones}
    gname = {g.index: g.name for g in obj.vertex_groups}
    for v in obj.data.vertices:
        entries = [(g.group, g.weight) for g in v.groups if gname[g.group] in names and g.weight > 0]
        entries.sort(key=lambda e: -e[1])
        keep = entries[:max_influences]
        total = sum(w for _, w in keep)
        for gi, _ in entries[max_influences:]:
            obj.vertex_groups[gi].remove([v.index])
        if total > 0:
            for gi, w in keep:
                obj.vertex_groups[gi].add([v.index], w / total, "REPLACE")


def apply_modifiers(obj, keep=("ARMATURE",)):
    bpy.context.view_layer.objects.active = obj
    for m in list(obj.modifiers):
        if m.type in keep:
            continue
        with bpy.context.temp_override(object=obj, active_object=obj):
            bpy.ops.object.modifier_apply(modifier=m.name)


def join(objects, name):
    objects = [o for o in objects if o is not None]
    if len(objects) == 1:
        objects[0].name = name
        return objects[0]
    with bpy.context.temp_override(active_object=objects[0], selected_editable_objects=objects,
                                   object=objects[0]):
        bpy.ops.object.join()
    objects[0].name = name
    return objects[0]


def duplicate(obj, name):
    new = obj.copy()
    new.data = obj.data.copy()
    new.name = name
    new.data.name = name
    for c in obj.users_collection:
        c.objects.link(new)
    return new


def separate_loose(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    seen, parts = set(), []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack, comp = [v], []
        seen.add(v.index)
        while stack:
            x = stack.pop()
            comp.append(x.index)
            for e in x.link_edges:
                y = e.other_vert(x)
                if y.index not in seen:
                    seen.add(y.index)
                    stack.append(y)
        parts.append(comp)
    bm.free()
    return parts


def keep_vertices(obj, keep_indices):
    keep = set(keep_indices)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in keep], context="VERTS")
    bm.to_mesh(obj.data)
    obj.data.update()
    bm.free()


def look_at(src, dst):
    return (Vector(dst) - Vector(src)).to_track_quat("-Z", "Y").to_euler()


def smoothstep(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def ensure_slots(obj, count):
    """Blender clamps polygon.material_index to the existing slots: add empty ones first."""
    while len(obj.data.materials) < count:
        obj.data.materials.append(None)


def push_out_of_shells(obj, inner_objects, clearance, reach=0.05, max_push=0.045, smooth=3):
    """Ray-based companion to push_outside for multi-shell inner garments (a shirt sleeve plus its
    turned cuff): cast along each outward vertex normal and move the vertex past the farthest inner
    surface found within `reach`, plus `clearance`. Nearest-surface tests miss a vertex that sits
    between two shells of the same garment."""
    bvh = world_bvh(inner_objects)
    mw, mwi = obj.matrix_world, obj.matrix_world.inverted()
    rot = mw.to_3x3()
    me = obj.data
    disp = np.zeros((len(me.vertices), 3))
    for v in me.vertices:
        p = mw @ v.co
        n = (rot @ v.normal).normalized()
        far, start, travelled = None, p, 0.0
        while travelled < reach:
            hit, _, _, d = bvh.ray_cast(start, n, reach - travelled)
            if hit is None:
                break
            travelled += d + 1e-5
            far = travelled
            start = hit + n * 1e-5
        if far is not None:
            disp[v.index] = np.array(n) * min(far + clearance, max_push)
    adj = vertex_adjacency(me)
    for _ in range(smooth):
        nxt = disp.copy()
        for i, nb in enumerate(adj):
            if nb:
                avg = disp[nb].mean(axis=0)
                nxt[i] = np.where(np.linalg.norm(avg) > np.linalg.norm(disp[i]), avg, disp[i])
        disp = nxt
    moved = 0
    for v in me.vertices:
        if disp[v.index].any():
            v.co += mwi.to_3x3() @ Vector(disp[v.index])
            moved += 1
    me.update()
    return moved


def smooth_weights(obj, rig, centers, radius, iterations=10, factor=0.5, max_influences=4):
    """Laplacian-smooth the bone weights of vertices within `radius` of any centre (world), e.g. the
    shoulder joints: lowering a sleeve from MPFB's A-pose otherwise lifts a hard corner at the top of
    the shoulder where the weights jump from Shoulder to Arm."""
    me = obj.data
    mw = obj.matrix_world
    names = [g.name for g in obj.vertex_groups if g.name in rig.data.bones]
    if not names:
        return 0
    col = {obj.vertex_groups[nm].index: k for k, nm in enumerate(names)}
    W = np.zeros((len(me.vertices), len(names)))
    for v in me.vertices:
        for g in v.groups:
            if g.group in col:
                W[v.index, col[g.group]] = g.weight
    mask = np.array([min(((mw @ v.co) - c).length for c in centers) < radius for v in me.vertices])
    falloff = np.array([max(0.0, 1.0 - min(((mw @ v.co) - c).length for c in centers) / radius) for v in me.vertices])
    adj = vertex_adjacency(me)
    idx = np.nonzero(mask)[0]
    for _ in range(iterations):
        nxt = W.copy()
        for i in idx:
            nb = adj[i]
            if nb:
                f = factor * (0.3 + 0.7 * falloff[i])
                nxt[i] = (1 - f) * W[i] + f * W[nb].mean(axis=0)
        W = nxt
    for i in idx:
        row = W[i]
        keep = np.argsort(row)[::-1][:max_influences]
        total = row[keep].sum()
        for k in range(len(names)):
            g = obj.vertex_groups[names[k]]
            if k in keep and row[k] > 1e-4 and total > 0:
                g.add([int(i)], float(row[k] / total), "REPLACE")
            else:
                g.remove([int(i)])
    return len(idx)
