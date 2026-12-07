"""Head parts for the MPFB detective: anime eyes, solid brows/lashes, round spectacles. The head stays
bald (user decision 2026-12-08: hair is not modelled in this pipeline)."""
from __future__ import annotations

import math

import bpy
import numpy as np
from mathutils import Vector

from . import meshops as M

HEAD_BONE = "mixamorig:Head"


# ---------------------------------------------------------------------------------------------
# Eyes: MPFB high-poly eyes → two separate eyeballs (cornea shells dropped: the toon shader is opaque)
# ---------------------------------------------------------------------------------------------
def split_eyes(eyes):
    me = eyes.data
    mw = eyes.matrix_world
    uv = me.uv_layers.active.data
    vert_uv = {}
    for poly in me.polygons:
        for li in poly.loop_indices:
            vert_uv[me.loops[li].vertex_index] = Vector(uv[li].uv)
    out = {}
    for comp in M.separate_loose(eyes):
        uvs = [vert_uv[i] for i in comp if i in vert_uv]
        if np.mean([u.x for u in uvs]) > 0.86 and np.mean([u.y for u in uvs]) < 0.14:
            continue  # cornea shell
        cx = np.mean([(mw @ me.vertices[i].co).x for i in comp])
        out["L" if cx > 0 else "R"] = comp
    result = {}
    for side, comp in out.items():
        obj = M.duplicate(eyes, f"Detective_Eye_{side}")
        M.keep_vertices(obj, comp)
        result[side] = obj
    bpy.data.objects.remove(eyes, do_unlink=True)
    return result


def iris_frame(eye):
    """Iris centre and the UV directions of world-up and viewer-right from the eyeball's front cap."""
    me = eye.data
    mw = eye.matrix_world
    uv = me.uv_layers.active.data
    co = np.array([tuple(mw @ v.co) for v in me.vertices])
    front_y = co[:, 1].min()
    rows = []
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            if co[vi, 1] < front_y + 0.0035:
                rows.append((co[vi, 0], co[vi, 2], uv[li].uv[0], uv[li].uv[1]))
    rows = np.array(rows)
    pole = co[co[:, 1].argmin()]
    A = np.c_[rows[:, 0] - pole[0], rows[:, 1] - pole[2], np.ones(len(rows))]
    sol, *_ = np.linalg.lstsq(A, rows[:, 2:], rcond=None)
    right, up, center = sol[0], sol[1], sol[2]
    scale = 0.5 * (np.linalg.norm(right) + np.linalg.norm(up))  # UV units per metre
    return {"center": tuple(center), "up": tuple(up / np.linalg.norm(up)),
            "right": tuple(right / np.linalg.norm(right)), "uv_per_m": float(scale),
            "pole": tuple(pole), "eyeball_center": tuple(co.mean(axis=0)),
            "radius": float(np.linalg.norm(co - co.mean(axis=0), axis=1).mean())}


# ---------------------------------------------------------------------------------------------
# Alpha-card proxies (brows, lashes) → solid meshes: clip the card along its blurred alpha contour
# ---------------------------------------------------------------------------------------------
def alpha_field(image_path, blur_px, threshold):
    img = bpy.data.images.load(str(image_path), check_existing=True)
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    alpha = px.reshape(h, w, 4)[..., 3]
    k = max(1, int(blur_px))
    for axis in (0, 1):  # separable box blur, twice ≈ gaussian
        for _ in range(2):
            c = np.cumsum(np.pad(alpha, [(k, k) if a == axis else (0, 0) for a in (0, 1)], mode="edge"), axis=axis)
            if axis == 0:
                alpha = (c[2 * k:] - c[:-2 * k]) / (2 * k)
            else:
                alpha = (c[:, 2 * k:] - c[:, :-2 * k]) / (2 * k)
    hh, ww = alpha.shape

    def field(co, uv, info):
        x = min(max(uv.x * (ww - 1), 0), ww - 1.001)
        y = min(max(uv.y * (hh - 1), 0), hh - 1.001)
        x0, y0 = int(x), int(y)
        fx, fy = x - x0, y - y0
        a = (alpha[y0, x0] * (1 - fx) * (1 - fy) + alpha[y0, x0 + 1] * fx * (1 - fy)
             + alpha[y0 + 1, x0] * (1 - fx) * fy + alpha[y0 + 1, x0 + 1] * fx * fy)
        return a - threshold

    return field


def solidify_card(obj, image_path, blur_px, threshold, cuts=3, keep=None):
    if keep is not None:
        M.keep_vertices(obj, [i for comp in M.separate_loose(obj) if keep(obj, comp) for i in comp])
    M.subdivide(obj, cuts)
    M.uv_clip(obj, alpha_field(image_path, blur_px, threshold))


# ---------------------------------------------------------------------------------------------
# Head BVH (spectacle fitting)
# ---------------------------------------------------------------------------------------------
def _head_bvh(body, chin_z):
    me = body.data
    mw = body.matrix_world
    verts = [mw @ v.co for v in me.vertices]
    polys = [list(p.vertices) for p in me.polygons if min(verts[i].z for i in p.vertices) > chin_z - 0.06]
    from mathutils.bvhtree import BVHTree
    return BVHTree.FromPolygons(verts, polys), verts


# ---------------------------------------------------------------------------------------------
# Spectacles: thin round wire frames fitted to the pupils, nose bridge and ear roots
# ---------------------------------------------------------------------------------------------
def build_glasses(body, rig, lm, spec):
    bvh, _ = _head_bvh(body, lm["chin"])
    curve = bpy.data.curves.new("GlassesCurve", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = spec["wire"]
    curve.bevel_resolution = 1
    r = spec["rim_radius"]
    lens_y = min(lm["eye_L"]["pole"][1], lm["eye_R"]["pole"][1]) - spec["vertex_distance"]
    centers = {}
    for side, sgn in (("L", 1), ("R", -1)):
        px, _, pz = lm[f"eye_{side}"]["pole"]
        centers[side] = Vector((px + sgn * spec["rim_out"], lens_y, pz + spec["rim_up"]))
    # Push the whole front forward if a rim would touch cheek or nose.
    worst = 0.0
    for side, cen in centers.items():
        for k in range(32):
            a = 2 * math.pi * k / 32
            q = cen + Vector((math.cos(a) * r, 0, math.sin(a) * r))
            hit, n, _, _ = bvh.find_nearest(q)
            if hit is not None:
                gap = (q - hit).dot(n)
                worst = max(worst, spec["clearance"] - gap)
    for side in centers:
        centers[side].y -= max(worst, 0.0)

    def poly(points, cyclic=False, radius=None):
        sp = curve.splines.new("POLY")
        sp.points.add(len(points) - 1)
        for pt, co in zip(sp.points, points):
            pt.co = (*co, 1)
            pt.radius = 1.0 if radius is None else radius
        sp.use_cyclic_u = cyclic

    for side, cen in centers.items():
        poly([cen + Vector((math.cos(2 * math.pi * k / 48) * r, 0.0018 * math.sin(2 * math.pi * k / 48) ** 2,
                            math.sin(2 * math.pi * k / 48) * r)) for k in range(48)], cyclic=True)
    # Keyhole bridge resting on the nose.
    cl, cr = centers["L"], centers["R"]
    inner_l = cl + Vector((-r * 0.96, 0, r * 0.28))
    inner_r = cr + Vector((r * 0.96, 0, r * 0.28))
    bz = (inner_l.z + inner_r.z) / 2 + 0.004
    nose_hit, _, _, _ = bvh.ray_cast(Vector((0, -0.5, bz)), Vector((0, 1, 0)))
    by = min(lens_y - max(worst, 0.0), (nose_hit.y - 0.003) if nose_hit else lens_y)
    poly([inner_l, (inner_l + Vector((0, by - inner_l.y, bz - inner_l.z)) * 0.5) + Vector((-0.003, 0, 0.003)),
          Vector((0, by, bz)), (inner_r + Vector((0, by - inner_r.y, bz - inner_r.z)) * 0.5) + Vector((0.003, 0, 0.003)),
          inner_r])
    # Temples: hinge → along the head side (kept off the skin) → over the ear root → down behind it.
    for side, sgn in (("L", 1), ("R", -1)):
        cen = centers[side]
        hinge = cen + Vector((sgn * r, 0, r * 0.25))
        ear = Vector(lm[f"ear_top_{side}"])
        path = [hinge, hinge + Vector((sgn * 0.006, 0.010, 0.0))]
        for t in np.linspace(0.15, 1.0, 7):
            q = path[1].lerp(ear + Vector((0, 0, spec["ear_lift"])), t)
            hit, n, _, _ = bvh.find_nearest(q)
            if hit is not None and (q - hit).dot(n) < spec["temple_clearance"]:
                q = hit + n * spec["temple_clearance"]
            path.append(q)
        tail = path[-1]
        for t in (0.5, 1.0):
            q = tail + Vector((0, 0.012 * t, -0.022 * t))
            hit, n, _, _ = bvh.find_nearest(q)
            if hit is not None and (q - hit).dot(n) < spec["temple_clearance"]:
                q = hit + n * spec["temple_clearance"]
            path.append(q)
        poly(path)
    obj = bpy.data.objects.new("Detective_Glasses", curve)
    bpy.context.scene.collection.objects.link(obj)
    with bpy.context.temp_override(active_object=obj, selected_editable_objects=[obj], object=obj):
        bpy.ops.object.convert(target="MESH")
    obj = bpy.data.objects["Detective_Glasses"]
    for p in obj.data.polygons:
        p.use_smooth = True
    M.rigid_weight(obj, HEAD_BONE)
    obj.parent = rig
    obj.matrix_parent_inverse = rig.matrix_world.inverted()
    M.ensure_armature(obj, rig)
    return obj
