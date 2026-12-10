"""Head parts for the MPFB detective: anime eyes, solid brows/lashes, procedural brows,
procedural hair blockout, and round spectacles."""
from __future__ import annotations

import math

import bmesh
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
# Head BVH (spectacle, brow & hair fitting)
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
    curve.bevel_resolution = 2
    r = spec["rim_radius"]
    aspect = float(spec.get("aspect", 1.22))
    hw = r
    hh = r / aspect
    r_top = min(hw, hh) * 0.42   # soft classic Boston/Wellington upper corners
    r_bot = min(hw, hh) * 0.78   # generous rounded lower bowl
    taper = 0.84                 # inward lower-side taper hugging cheekbone

    def _rim_pt(cen, cx, cz, rad, ang_deg):
        ang = math.radians(ang_deg)
        lx = cx + rad * math.cos(ang)
        lz = cz + rad * math.sin(ang)
        if lz > 0.0:
            lz += 0.0015 * (1.0 - (lx / max(hw, 1e-6)) ** 2)
        ly = 0.0022 * ((lx / max(hw, 1e-6)) ** 2)
        return cen + Vector((lx, ly, lz))

    def _rounded_rect_pts(cen):
        """Classic Japanese Boston/Wellington rounded-square optical frame."""
        corners = [
            ( hw - r_top,          hh - r_top, r_top,   0.0,  90.0),  # top-right
            (-hw + r_top,          hh - r_top, r_top,  90.0, 180.0),  # top-left
            (-hw * taper + r_bot, -hh + r_bot, r_bot, 180.0, 270.0),  # bottom-left
            ( hw * taper - r_bot, -hh + r_bot, r_bot, 270.0, 360.0),  # bottom-right
        ]
        pts = []
        for cx, cz, rad, a0, a1 in corners:
            for k in range(10):
                pts.append(_rim_pt(cen, cx, cz, rad, a0 + (a1 - a0) * (k / 9.0)))
        return pts

    lens_y = min(lm["eye_L"]["pole"][1], lm["eye_R"]["pole"][1]) - spec["vertex_distance"]
    centers = {}
    for side, sgn in (("L", 1), ("R", -1)):
        px, _, pz = lm[f"eye_{side}"]["pole"]
        centers[side] = Vector((px + sgn * spec["rim_out"], lens_y, pz + spec["rim_up"]))

    # Push the whole front forward if any point on the tapered Wellington rim would touch cheek or nose.
    worst = 0.0
    for side, cen in centers.items():
        for q in _rounded_rect_pts(cen):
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
        poly(_rounded_rect_pts(cen), cyclic=True)

    # Smoothly arched saddle bridge connecting exact upper-inner rim points across the nose bridge.
    cl, cr = centers["L"], centers["R"]
    inner_l = _rim_pt(cl, -hw + r_top, hh - r_top, r_top, 158.0)
    inner_r = _rim_pt(cr,  hw - r_top, hh - r_top, r_top,  22.0)
    bz = 0.5 * (inner_l.z + inner_r.z) + 0.0014
    nose_hit, _, _, _ = bvh.ray_cast(Vector((0, -0.5, bz)), Vector((0, 1, 0)))
    by = min(0.5 * (inner_l.y + inner_r.y), (nose_hit.y - 0.0028) if nose_hit else lens_y)
    bridge_pts = []
    for t in np.linspace(0.0, 1.0, 7):
        bx = inner_l.x * (1.0 - t) + inner_r.x * t
        arch = math.sin(math.pi * t)
        by_t = (inner_l.y * (1.0 - t) + inner_r.y * t) * (1.0 - 0.5 * arch) + by * (0.5 * arch)
        bz_t = (inner_l.z * (1.0 - t) + inner_r.z * t) + 0.0016 * arch
        bridge_pts.append(Vector((bx, by_t, bz_t)))
    poly(bridge_pts, radius=0.90)

    # Temples: attach seamlessly at exact upper-outer rim lug -> compact endpiece -> over ear root -> behind ear.
    for side, sgn in (("L", 1), ("R", -1)):
        cen = centers[side]
        hinge = _rim_pt(cen, sgn * (hw - r_top), hh - r_top, r_top, 22.0 if sgn > 0 else 158.0)
        ear = Vector(lm[f"ear_top_{side}"])
        lug = hinge + Vector((sgn * 0.0028, 0.0045, 0.0))
        hit_l, n_l, _, _ = bvh.find_nearest(lug)
        if hit_l is not None and (lug - hit_l).dot(n_l) < spec["temple_clearance"]:
            lug = hit_l + n_l * spec["temple_clearance"]
        path = [hinge, lug]
        for t in np.linspace(0.15, 1.0, 7):
            q = lug.lerp(ear + Vector((0, 0, spec["ear_lift"])), t)
            hit, n, _, _ = bvh.find_nearest(q)
            if hit is not None and (q - hit).dot(n) < spec["temple_clearance"]:
                q = hit + n * spec["temple_clearance"]
            path.append(q)
        tail = path[-1]
        for t in (0.5, 1.0):
            q = tail + Vector((0, 0.012 * t, -0.020 * t))
            hit, n, _, _ = bvh.find_nearest(q)
            if hit is not None and (q - hit).dot(n) < spec["temple_clearance"]:
                q = hit + n * spec["temple_clearance"]
            path.append(q)
        poly(path, radius=0.88)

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


# ---------------------------------------------------------------------------------------------
# Procedural Brows: stylized-realistic masculine sword eyebrows (zero external assets)
# ---------------------------------------------------------------------------------------------
def _unpack_eye_frame(fr, side_sign, chin_z):
    """Extract an orthonormal eye frame (center, outward, up, forward, width, height) with safe fallbacks."""
    fr = fr if isinstance(fr, dict) else {}
    raw_center = fr.get("center", fr.get("c", fr.get("pole", fr.get("eyeball_center"))))
    center = Vector(raw_center) if raw_center is not None else Vector((side_sign * 0.032, -0.095, chin_z + 0.115))

    raw_fwd = fr.get("forward", fr.get("f"))
    forward = Vector(raw_fwd) if raw_fwd is not None else Vector((0.0, -1.0, 0.0))
    if forward.length < 1e-6:
        forward = Vector((0.0, -1.0, 0.0))
    else:
        forward = forward.normalized()
    if forward.y > 0.0:
        forward = -forward

    raw_up = fr.get("up", fr.get("u"))
    up = Vector(raw_up) if raw_up is not None else Vector((0.0, 0.0, 1.0))
    up = up - forward * up.dot(forward)
    if up.length < 1e-6:
        up = Vector((0.0, 0.0, 1.0))
        up = (up - forward * up.dot(forward)).normalized()
    else:
        up = up.normalized()
    if up.z < 0.0:
        up = -up

    raw_right = fr.get("right", fr.get("r"))
    if raw_right is not None:
        outward = Vector(raw_right)
        outward = outward - forward * outward.dot(forward) - up * outward.dot(up)
        if outward.length < 1e-6:
            outward = up.cross(forward).normalized()
        else:
            outward = outward.normalized()
    else:
        outward = up.cross(forward).normalized()
    # Ensure outward always runs from inner brow head (near nose) toward outer brow tail (temple).
    if outward.x * side_sign < 0.0:
        outward = -outward

    width = float(fr.get("width", 0.032))
    height = float(fr.get("height", 0.015))
    return center, outward, up, forward, width, height


def _finalize_head_mesh(obj, rig):
    for p in obj.data.polygons:
        p.use_smooth = True
    M.rigid_weight(obj, HEAD_BONE)
    obj.parent = rig
    obj.matrix_parent_inverse = rig.matrix_world.inverted()
    M.ensure_armature(obj, rig)
    return obj


def build_procedural_brows(body, rig, eye_frames, chin_z, spec=None):
    """Build symmetric 10-segment 3D masculine sword eyebrows fitted to the head skin."""
    cfg = dict(spec) if spec else {}
    segments = max(4, int(cfg.get("segments", 10)))
    surface_offset = float(cfg.get("surface_offset", 0.0010))
    thickness = float(cfg.get("thickness", 0.00085))
    head_width = float(cfg.get("head_width", 0.0038))
    mid_width = float(cfg.get("mid_width", 0.0040))
    peak_width = float(cfg.get("peak_width", 0.0028))
    tail_width = float(cfg.get("tail_width", 0.00028))
    peak_t = float(cfg.get("peak_t", 0.70))
    lid_gap_ratio = float(cfg.get("lid_gap_ratio", 0.48))
    lid_gap_m = float(cfg.get("lid_gap_m", 0.0062))

    bvh, _ = _head_bvh(body, chin_z)
    frames = eye_frames if isinstance(eye_frames, dict) else {}
    bm = bmesh.new()

    for side, sgn in (("L", 1), ("R", -1)):
        center, outward, up, forward, eye_w, eye_h = _unpack_eye_frame(frames.get(side), sgn, chin_z)
        # Keep strictly horizontal world-X outward and world-Z up so brows stay clean and level.
        outward = Vector((float(sgn), 0.0, 0.0))
        up = Vector((0.0, 0.0, 1.0))
        forward = Vector((0.0, -1.0, 0.0))
        base_up = 0.5 * eye_h + lid_gap_ratio * eye_h + lid_gap_m
        u_start = -0.56 * eye_w
        u_end = 0.76 * eye_w

        rings = []
        for i in range(segments + 1):
            t = i / segments
            u_off = M.lerp(u_start, u_end, t)

            # Rim-hugging sword brow (C2): focused inner brow, crisp straight rise to peak, decisive tapered tail.
            if t <= peak_t:
                s = t / max(peak_t, 1e-4)
                arch_z = M.lerp(-0.0022, 0.0014, s)
            else:
                s = (t - peak_t) / max(1.0 - peak_t, 1e-4)
                arch_z = M.lerp(0.0014, 0.0006, s ** 1.1)

            if t <= 0.42:
                w = M.lerp(head_width, mid_width, M.smoothstep(0.0, 0.42, t))
            elif t <= peak_t:
                w = M.lerp(mid_width, peak_width, M.smoothstep(0.42, peak_t, t))
            else:
                s = (t - peak_t) / max(1.0 - peak_t, 1e-4)
                w = M.lerp(peak_width, tail_width, s ** 1.35)

            local_thick = thickness * M.lerp(1.0, 0.45, M.smoothstep(peak_t, 1.0, t))

            # Raycast inward from 8 cm in front of the brow ridge so it NEVER snaps into the eye socket rim.
            target_pt = center + outward * u_off + up * (base_up + arch_z)
            ray_dir = (Vector((-0.22 * sgn * max(0.0, t - 0.35), 1.0, 0.0))).normalized()
            ray_origin = target_pt - ray_dir * 0.08
            hit, n, _, _ = bvh.ray_cast(ray_origin, ray_dir)
            if hit is None or n.length < 1e-6:
                hit, n, _, _ = bvh.find_nearest(target_pt + forward * 0.015)
            if hit is None or n.length < 1e-6:
                hit = target_pt
                n = forward.copy()
            else:
                n = n.normalized()
                if n.dot(forward) < -0.35:
                    n = -n

            v_dir = up - n * up.dot(n)
            v_dir = v_dir.normalized() if v_dir.length > 1e-6 else up.copy()

            # Inner/back surface stays proud of skin; outer/front surface adds 3D thickness with subtle bevel.
            back_off = max(0.0004, surface_offset - 0.5 * local_thick)
            front_off = surface_offset + 0.5 * local_thick
            hw_back = 0.5 * w
            hw_front = 0.42 * w

            p_back = hit + n * back_off
            p_front = hit + n * front_off

            v_tb = bm.verts.new(p_back + v_dir * hw_back)
            v_tf = bm.verts.new(p_front + v_dir * hw_front)
            v_bf = bm.verts.new(p_front - v_dir * hw_front)
            v_bb = bm.verts.new(p_back - v_dir * hw_back)
            rings.append((v_tb, v_tf, v_bf, v_bb))

        for i in range(len(rings) - 1):
            r0, r1 = rings[i], rings[i + 1]
            for k in range(4):
                kn = (k + 1) % 4
                bm.faces.new((r0[k], r1[k], r1[kn], r0[kn]))
        # Cap brow head and brow tail cleanly.
        bm.faces.new((rings[0][3], rings[0][2], rings[0][1], rings[0][0]))
        bm.faces.new((rings[-1][0], rings[-1][1], rings[-1][2], rings[-1][3]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Detective_Brows")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Detective_Brows", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return _finalize_head_mesh(obj, rig)


# ---------------------------------------------------------------------------------------------
# Procedural Hair Blockout: VRoid-style 360-degree crown-radiating layered diamond-tube clumps
# ---------------------------------------------------------------------------------------------
def _clamp_to_skin(bvh, pt, min_gap, max_gap=None):
    """Push a point outside the head BVH by at least `min_gap` (and optionally pull in to `max_gap`)."""
    hit, n, _, _ = bvh.find_nearest(pt)
    if hit is None or n.length < 1e-6:
        return pt
    n = n.normalized()
    gap = (pt - hit).dot(n)
    if gap < min_gap:
        return hit + n * min_gap
    if max_gap is not None and gap > max_gap:
        return hit + n * max_gap
    return pt


def _resolve_hair_landmarks(body, lm):
    """Extract head landmarks needed for hair placement, with body-mesh fallbacks."""
    lm = lm if isinstance(lm, dict) else {}
    mw = body.matrix_world
    co = np.array([tuple(mw @ v.co) for v in body.data.vertices])
    top_z = float(lm.get("top", co[:, 2].max()))
    chin_z = float(lm.get("chin", top_z - 0.225))
    head = co[co[:, 2] > chin_z]
    if len(head) == 0:
        head = co

    hc = lm.get("head_center")
    if hc is not None:
        head_center = Vector(hc)
    else:
        head_center = Vector((0.0, float(0.5 * (head[:, 1].min() + head[:, 1].max())), chin_z + 0.55 * (top_z - chin_z)))

    def _eye_pos(side, sgn):
        entry = lm.get(f"eye_{side}")
        if isinstance(entry, dict) and "pole" in entry:
            return Vector(entry["pole"])
        if isinstance(entry, dict) and "eyeball_center" in entry:
            return Vector(entry["eyeball_center"]) + Vector((0.0, -0.011, 0.0))
        return Vector((sgn * 0.032, float(head[:, 1].min()) + 0.018, chin_z + 0.52 * (top_z - chin_z)))

    eye_l = _eye_pos("L", 1)
    eye_r = _eye_pos("R", -1)
    eye_z = 0.5 * (eye_l.z + eye_r.z)
    pole_y = min(eye_l.y, eye_r.y)

    def _ear_pos(side, sgn):
        if f"ear_top_{side}" in lm:
            return Vector(lm[f"ear_top_{side}"])
        return Vector((sgn * 0.074, head_center.y + 0.008, eye_z + 0.012))

    ear_l = _ear_pos("L", 1)
    ear_r = _ear_pos("R", -1)
    # Estimate true cranial ellipsoid center (slightly behind face center)
    skull_y_min = float(head[:, 1].min())
    skull_y_max = float(head[:, 1].max())
    skull_x_max = float(np.percentile(np.abs(head[head[:, 2] > eye_z, 0]), 98))
    skull_center = Vector((0.0, 0.5 * (skull_y_min + skull_y_max) + 0.012, eye_z + 0.028))
    return {
        "chin_z": chin_z,
        "top_z": top_z,
        "head_center": head_center,
        "skull_center": skull_center,
        "skull_rx": max(skull_x_max, 0.075),
        "skull_ry": max(0.5 * (skull_y_max - skull_y_min), 0.092),
        "eye_L": eye_l,
        "eye_R": eye_r,
        "eye_z": eye_z,
        "pole_y": pole_y,
        "ear_L": ear_l,
        "ear_R": ear_r,
        "ear_y": 0.5 * (ear_l.y + ear_r.y),
        "ear_z": 0.5 * (ear_l.z + ear_r.z),
    }


def _build_scalp_backing_bmesh(bm, uv_layer, body, bvh, hlm):
    """Build a smooth procedural inner scalp cap tucked cleanly inside the hair dome.

    Replaces raw hm08 polygon-cut scalp selection so the back hairline NEVER shows jagged
    polygon staircase edges in side or back views.
    """
    eye_z = hlm["eye_z"]
    top_z = hlm["top_z"]
    chin_z = hlm["chin_z"]
    sc = hlm["skull_center"]
    rx = hlm["skull_rx"] + 0.003
    ry = hlm["skull_ry"] + 0.003
    ear_z = hlm["ear_z"]

    cap_c = Vector((0.0, sc.y + 0.004, sc.z + 0.010))
    rz = max(0.075, (top_z - cap_c.z) + 0.008)

    n_az = 36
    n_rings = 10
    v_top = bm.verts.new(_clamp_to_skin(bvh, Vector((cap_c.x, cap_c.y, cap_c.z + rz)), 0.003))
    rings = []
    for r_i in range(1, n_rings + 1):
        frac = r_i / n_rings
        ring = []
        for a_i in range(n_az):
            az_deg = -180.0 + 360.0 * (a_i / n_az)
            az = math.radians(az_deg)
            a_abs = abs(az_deg)
            # Smoothly vary lower hem Z around the head: high over forehead, clear above ears, clean mid-occiput
            if a_abs < 55.0:
                # High recessed front hairline so it NEVER appears as a straight horizontal band through parted bangs
                z_floor = M.lerp(eye_z + 0.068, eye_z + 0.044, M.smoothstep(20.0, 55.0, a_abs))
            elif a_abs < 115.0:
                z_floor = M.lerp(eye_z + 0.044, ear_z + 0.012, M.smoothstep(55.0, 105.0, a_abs))
            else:
                # Smoothly covers occiput behind overlapping back clumps while staying above the jagged nape tips
                z_floor = M.lerp(ear_z + 0.012, chin_z + 0.052, M.smoothstep(115.0, 155.0, a_abs))

            # Spherical interpolation from crown top down to z_floor
            cos_max = max(-0.85, min(0.85, (z_floor - cap_c.z) / rz))
            phi_max = math.acos(cos_max)
            phi = frac * phi_max
            pt = Vector((
                cap_c.x + rx * math.sin(phi) * math.sin(az),
                cap_c.y - ry * math.sin(phi) * math.cos(az),
                cap_c.z + rz * math.cos(phi),
            ))
            # Keep cleanly above skin without bulging outside the outer hair clumps
            min_g = 0.0022 if r_i < n_rings else 0.0012
            pt = _clamp_to_skin(bvh, pt, min_g, max_gap=0.0085)
            ring.append(bm.verts.new(pt))
        rings.append(ring)

    # Top fan
    for a_i in range(n_az):
        a_n = (a_i + 1) % n_az
        try:
            f = bm.faces.new((v_top, rings[0][a_i], rings[0][a_n]))
            f.smooth = True
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 0.06)
        except ValueError:
            pass
    # Ring quads
    for r_i in range(len(rings) - 1):
        r0, r1 = rings[r_i], rings[r_i + 1]
        for a_i in range(n_az):
            a_n = (a_i + 1) % n_az
            try:
                f = bm.faces.new((r0[a_i], r1[a_i], r1[a_n], r0[a_n]))
                f.smooth = True
                for lp in f.loops:
                    lp[uv_layer].uv = (0.5, 0.06)
            except ValueError:
                pass


def _loft_diamond_strand(bm, uv_layer, points, skull_center, half_width, thickness, u_range=(0.15, 0.45),
                         width_curve=None, flip_flat=False):
    """Loft a single VRoid-style closed 4-point flat-diamond prismatic hair clump along `points`.

    Uses a skull-normal-aligned frame at every ring so the clump NEVER twists edge-on, marks the
    two lateral crease edges sharp (`e.smooth = False`) for crisp anime cel highlights, tapers
    to a sharp merged tip, and writes clean vertical strip UVs (V: 0 root -> 1 tip).
    """
    n_pts = len(points)
    if n_pts < 3:
        return

    u0, u1 = u_range
    um = 0.5 * (u0 + u1)
    rings = []

    for i, p in enumerate(points):
        t = i / (n_pts - 1)
        if i == 0:
            tang = (points[1] - points[0])
        elif i == n_pts - 1:
            tang = (points[-1] - points[-2])
        else:
            tang = (points[i + 1] - points[i - 1])
        tang = tang.normalized() if tang.length > 1e-6 else Vector((0.0, 0.0, -1.0))

        out_raw = p - skull_center
        if out_raw.length < 1e-6:
            out_raw = Vector((0.0, -1.0, 0.0))
        # Orthogonalize outward normal against strand tangent
        n_out = out_raw - tang * out_raw.dot(tang)
        if n_out.length < 1e-6:
            n_out = Vector((0.0, -1.0, 0.0)) - tang * tang.y
        n_out.normalize()
        # Tangent-to-skull width axis
        b_side = tang.cross(n_out)
        if b_side.length < 1e-6:
            b_side = Vector((1.0, 0.0, 0.0))
        b_side.normalize()
        if flip_flat:
            b_side = -b_side

        if width_curve is not None:
            w_fac = width_curve(t)
        else:
            # VRoid-style clump width: starts tucked at root, full body through mid-strand, crisp needle tip
            if t < 0.18:
                w_fac = M.lerp(0.42, 1.0, M.smoothstep(0.0, 0.18, t))
            elif t < 0.68:
                w_fac = 1.0 + 0.08 * math.sin(math.pi * (t - 0.18) / 0.50)
            else:
                s = (t - 0.68) / 0.32
                w_fac = max(0.0, 1.0 - s) ** 1.25

        hw = half_width * w_fac
        th = thickness * (0.45 + 0.55 * w_fac) if t < 0.99 else 0.0

        if i == n_pts - 1:
            # Single merged sharp tip vertex
            rings.append((bm.verts.new(p),))
        else:
            v_l = bm.verts.new(p - b_side * hw - n_out * (0.18 * th))
            v_t = bm.verts.new(p + n_out * th)
            v_r = bm.verts.new(p + b_side * hw - n_out * (0.18 * th))
            v_b = bm.verts.new(p - n_out * (0.48 * th))
            rings.append((v_l, v_t, v_r, v_b))

    # UV U coordinates around the 4 corners: left -> top -> right -> bot
    u_quad = (u0, um, u1, um)
    # Build quad segments between consecutive rings
    for i in range(n_pts - 2):
        r0, r1 = rings[i], rings[i + 1]
        v0 = i / (n_pts - 1)
        v1 = (i + 1) / (n_pts - 1)
        for k in range(4):
            kn = (k + 1) % 4
            try:
                f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
                f.smooth = True
                uvs = ((u_quad[k], v0), (u_quad[kn], v0), (u_quad[kn], v1), (u_quad[k], v1))
                for loop, uv in zip(f.loops, uvs):
                    loop[uv_layer].uv = uv
            except ValueError:
                pass
        # Mark left (k=0) and right (k=2) longitudinal crease edges sharp (VRoid split-normal look)
        for crease_k in (0, 2):
            e = bm.edges.get((r0[crease_k], r1[crease_k]))
            if e is not None:
                e.smooth = False

    # Tip fan (triangles into merged tip vertex)
    r_last = rings[-2]
    v_tip = rings[-1][0]
    v_prev = (n_pts - 2) / (n_pts - 1)
    for k in range(4):
        kn = (k + 1) % 4
        try:
            f = bm.faces.new((r_last[k], r_last[kn], v_tip))
            f.smooth = True
            uvs = ((u_quad[k], v_prev), (u_quad[kn], v_prev), (um, 1.0))
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv
        except ValueError:
            pass
    # Root cap
    r0 = rings[0]
    try:
        f = bm.faces.new((r0[3], r0[2], r0[1], r0[0]))
        f.smooth = False
        for loop in f.loops:
            loop[uv_layer].uv = (um, 0.0)
    except ValueError:
        pass


def _trace_tousled_clump(bvh, hlm, root_pt, azim_deg, tip_z, dome_height=0.032, base_radius_add=0.009,
                         flare_out=0.016, flare_up=0.005, sway_deg=14.0, wave_amp=0.007, n_steps=16,
                         eye_guard=False, hug_nape=False, tip_inward=0.0):
    """Generate a fluffy wavy C/S-curve hair clump on a TRUE ROUNDED DOME (high rounded crown,
    soft tucked upper shoulders so the silhouette NEVER forms a flat square box).
    """
    sc = hlm["skull_center"]
    rx, ry = hlm["skull_rx"], hlm["skull_ry"]
    top_z = hlm["top_z"]
    eye_z = hlm["eye_z"]
    eye_l, eye_r = hlm["eye_L"], hlm["eye_R"]

    pts = []
    for i in range(n_steps):
        t = i / (n_steps - 1)
        # Genuine C/S-curve lateral flow along the strand (natural inward-then-outward wavy flick)
        az = math.radians(azim_deg + sway_deg * math.sin(1.60 * math.pi * (t ** 0.92)))
        dir_xy = Vector((math.sin(az), -math.cos(az), 0.0))

        # Slower spherical shoulder expansion (t/0.64) + sin^1.18 tucks upper-left/right corners inward into a true round dome
        theta = min(1.0, t / 0.64) * (0.5 * math.pi)
        r_ell = math.hypot(rx * math.sin(az), ry * math.cos(az))
        wave = wave_amp * math.sin(2.1 * math.pi * t) * math.sin(math.pi * t)
        flick = flare_out * (max(0.0, (t - 0.54) / 0.46) ** 1.65)

        r_dome = (r_ell + base_radius_add) * (math.sin(theta) ** 1.18)
        r_cur = max(0.008, r_dome) + wave + flick
        if tip_inward > 0.0 and t > 0.52:
            r_cur -= tip_inward * ((t - 0.52) / 0.48) ** 1.25
        if hug_nape and t > 0.56:
            r_cur -= 0.018 * ((t - 0.56) / 0.44)

        # High rounded crown peak sloping smoothly down over temples/sides
        dome_z = top_z + dome_height * (math.cos(theta) ** 0.92)
        drape_t = max(0.0, (t - 0.22) / 0.78)
        z_base = M.lerp(dome_z, tip_z, drape_t ** 1.32)
        z_flick = flare_up * (max(0.0, (t - 0.68) / 0.32) ** 1.45)
        z_cur = z_base + z_flick

        xy_root = Vector((root_pt.x, root_pt.y, 0.0))
        xy_target = Vector((sc.x, sc.y, 0.0)) + dir_xy * r_cur
        xy = xy_root.lerp(xy_target, M.smoothstep(0.0, 0.24, t))
        q = Vector((xy.x, xy.y, z_cur))

        min_g = M.lerp(0.0085, 0.0040, M.smoothstep(0.1, 1.0, t))
        q = _clamp_to_skin(bvh, q, min_g, max_gap=None)

        if eye_guard and q.y < sc.y:
            for ex in (eye_l.x, eye_r.x):
                if abs(q.x - ex) < 0.022 and q.z < eye_z + 0.014:
                    q.y = min(q.y, min(eye_l.y, eye_r.y) - 0.015)
        pts.append(q)

    for _ in range(2):
        sm = [pts[0]]
        for i in range(1, len(pts) - 1):
            sm.append(pts[i] * 0.52 + (pts[i - 1] + pts[i + 1]) * 0.24)
        sm.append(pts[-1])
        pts = sm
    return pts


def _cubic_bezier(p0, p1, p2, p3, n=12):
    """Sample n points along a 3D cubic Bezier curve."""
    pts = []
    for i in range(n):
        t = i / (n - 1)
        u = 1.0 - t
        pt = (p0 * (u ** 3)
              + p1 * (3.0 * (u ** 2) * t)
              + p2 * (3.0 * u * (t ** 2))
              + p3 * (t ** 3))
        pts.append(pt)
    return pts


def _clamp_lock_outside(bvh, pts, min_gap=0.003):
    """Keep a Bezier sculpted hair lock cleanly outside the head skin without flattening its C-curve."""
    out = []
    n = len(pts)
    for i, p in enumerate(pts):
        t = i / max(n - 1, 1)
        # Keep root tucked, mid-body & tips free to flick away from skin
        g = min_gap * (1.0 if t < 0.75 else 0.5)
        out.append(_clamp_to_skin(bvh, p, g, max_gap=None))
    return out


def build_hair_blockout(body, rig, lm, spec=None):
    """Build cohesive 3D sculpted anime short hair matching the 3D reference wireframe (image_d1a21f/d1a21a):
    - Tight 4.5 mm root-shadow inner liner (NEVER pokes through outer hair locks in Back/Side views!).
    - Full-coverage overlapping swept-back base layer (14 wide shingled locks wrapping crown -> occiput -> nape
      with zero bald gaps and zero smooth-sphere poke-through).
    - Off-center parted sweeping volumetric side-curtain masses with outward-flicked anime side wings.
    - Slender asymmetric C-curved bangs arching over the glasses with a natural parting window.
    - Outer shingled swept-back accent locks (upper & mid tiers) with lively upturned/outward C-curved tips.
    - Clean nape fringe + curved sideburns + 3 graceful sweeping crown ahoge.
    """
    hlm = _resolve_hair_landmarks(body, lm)
    bvh, _ = _head_bvh(body, hlm["chin_z"])

    eye_z = hlm["eye_z"]
    top_z = hlm["top_z"]
    chin_z = hlm["chin_z"]
    sc = hlm["skull_center"]
    rx = hlm["skull_rx"]
    ry = hlm["skull_ry"]
    pole_y = hlm["pole_y"]
    ear_z = hlm["ear_z"]
    ear_y = hlm["ear_y"]

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # --- 1. Tight 4.5 mm Root-Shadow Inner Liner (sits strictly INSIDE all outer sculpted locks!) ---
    part_x = -0.016
    cap_c = Vector((0.0, sc.y + 0.004, sc.z + 0.008))
    cap_rx = rx + 0.004
    cap_ry = ry + 0.005
    cap_rz = max(0.074, (top_z - cap_c.z) + 0.005)
    n_az, n_rings = 48, 10
    v_top = bm.verts.new(_clamp_to_skin(bvh, Vector((cap_c.x, cap_c.y, cap_c.z + cap_rz)), 0.0025))
    rings = []
    for r_i in range(1, n_rings + 1):
        frac = r_i / n_rings
        ring = []
        for a_i in range(n_az):
            az_deg = -180.0 + 360.0 * (a_i / n_az)
            az = math.radians(az_deg)
            a_abs = abs(az_deg)
            if a_abs < 44.0:
                z_floor = M.lerp(eye_z + 0.056, eye_z + 0.026, M.smoothstep(18.0, 44.0, a_abs))
            elif a_abs < 105.0:
                z_floor = M.lerp(eye_z + 0.026, ear_z - 0.008, M.smoothstep(44.0, 95.0, a_abs))
            else:
                z_floor = M.lerp(ear_z - 0.002, chin_z + 0.040, M.smoothstep(105.0, 150.0, a_abs))
            cos_max = max(-0.86, min(0.86, (z_floor - cap_c.z) / cap_rz))
            phi = frac * math.acos(cos_max)
            px = cap_c.x + cap_rx * math.sin(phi) * math.sin(az)
            py = cap_c.y - cap_ry * math.sin(phi) * math.cos(az)
            pz = cap_c.z + cap_rz * math.cos(phi)
            pt = _clamp_to_skin(bvh, Vector((px, py, pz)), 0.0020, max_gap=0.0050)
            ring.append(bm.verts.new(pt))
        rings.append(ring)
    for a_i in range(n_az):
        a_n = (a_i + 1) % n_az
        try:
            f = bm.faces.new((v_top, rings[0][a_i], rings[0][a_n]))
            f.smooth = True
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 0.06)
        except ValueError:
            pass
    for r_i in range(len(rings) - 1):
        r0, r1 = rings[r_i], rings[r_i + 1]
        for a_i in range(n_az):
            a_n = (a_i + 1) % n_az
            try:
                f = bm.faces.new((r0[a_i], r1[a_i], r1[a_n], r0[a_n]))
                f.smooth = True
                for lp in f.loops:
                    lp[uv_layer].uv = (0.5, 0.08)
            except ValueError:
                pass

    def add_sculpted_lock(p0, p1, p2, p3, hw, th, u0=0.15, n_pts=12, min_gap=0.006, clamp_skin=True,
                          taper_start=0.52, taper_pow=1.25):
        pts = _cubic_bezier(p0, p1, p2, p3, n=n_pts)
        if clamp_skin:
            pts = _clamp_lock_outside(bvh, pts, min_gap=min_gap)
        def w_curve(t):
            if t < 0.14:
                return M.lerp(0.55, 1.0, M.smoothstep(0.0, 0.14, t))
            elif t < taper_start:
                return 1.0 + 0.06 * math.sin(math.pi * (t - 0.14) / max(taper_start - 0.14, 1e-4))
            else:
                s = (t - taper_start) / max(1.0 - taper_start, 1e-4)
                return max(0.0, 1.0 - s) ** taper_pow
        _loft_diamond_strand(bm, uv_layer, pts, sc, hw, th,
                             u_range=(u0, min(0.95, u0 + 0.28)), width_curve=w_curve)

    whorl = Vector((part_x * 0.3, sc.y + 0.014, top_z + 0.017))
    part = Vector((part_x, sc.y - 0.014, top_z + 0.015))
    fore_y = pole_y - 0.012

    # --- 2. Full-Coverage Overlapping Swept-Back Base Layer (13 wide shingled locks, tucked nape) ---
    # Varied nape tip heights + inward neck-hugging tips eliminate the uniform sawtooth skirt.
    base_back_locks = [
        # (az_deg, tip_z_above_chin, hw, th, r_mid, r_tip, sweep_deg)
        ( 180, 0.021, 0.040, 0.011, 0.012, 0.002,   4.0),
        ( 160, 0.033, 0.038, 0.011, 0.012, 0.003,   8.0),
        ( 140, 0.019, 0.037, 0.010, 0.011, 0.002,  12.0),
        ( 118, 0.034, 0.036, 0.010, 0.011, 0.004,  15.0),
        (  96, 0.044, 0.034, 0.010, 0.010, 0.006,  16.0),
        (  74, 0.052, 0.032, 0.009, 0.009, 0.007,  16.0),
        (  58, 0.058, 0.028, 0.009, 0.008, 0.006,  12.0),
        (-160, 0.027, 0.038, 0.011, 0.012, 0.003,  -8.0),
        (-140, 0.036, 0.037, 0.010, 0.011, 0.003, -12.0),
        (-118, 0.023, 0.036, 0.010, 0.011, 0.002, -15.0),
        ( -96, 0.043, 0.034, 0.010, 0.010, 0.006, -16.0),
        ( -74, 0.052, 0.032, 0.009, 0.009, 0.007, -16.0),
        ( -58, 0.058, 0.028, 0.009, 0.008, 0.006, -12.0),
    ]
    for idx, (az_deg, dz_c, hw, th, rm, rt, sw) in enumerate(base_back_locks):
        az0 = math.radians(az_deg)
        az1 = math.radians(az_deg + sw * 0.55)
        az2 = math.radians(az_deg + sw)
        d0 = Vector((math.sin(az0), -math.cos(az0), 0.0))
        d1 = Vector((math.sin(az1), -math.cos(az1), 0.0))
        d2 = Vector((math.sin(az2), -math.cos(az2), 0.0))
        re = math.hypot(rx * math.sin(az0), ry * math.cos(az0))
        occ = 0.004 * max(0.0, math.cos(az0 - math.pi))
        p0 = whorl + d0 * 0.008
        p1 = Vector((sc.x, sc.y, top_z + 0.011)) + d1 * (re * 0.84 + rm * 0.6)
        p2 = Vector((sc.x, sc.y, eye_z + 0.012)) + d2 * (re + rm + occ)
        p3 = Vector((sc.x, sc.y, chin_z + dz_c)) + d2 * (re * 0.96 + rt + occ * 0.1)
        u0 = 0.08 + 0.52 * ((idx * 31) % 10) / 10.0
        add_sculpted_lock(p0, p1, p2, p3, hw=hw, th=th, u0=u0, n_pts=14,
                          min_gap=0.0055, taper_start=0.66, taper_pow=1.20)

    # --- 3. Streamlined Sweeping Front-Side Curtain Masses (skull-hugging backward-downward flow) ---
    curtain_wings = [
        # Track 1 Front-Arch 6:4 Big-Wave Masses (wrap forehead corners cleanly without side flare)
        (part + Vector((0.004, -0.002, 0.000)),
         Vector((0.036, sc.y - 0.042, top_z + 0.018)),
         Vector((rx * 0.94, sc.y - 0.054, eye_z + 0.044)),
         Vector((rx + 0.022, sc.y - 0.028, eye_z + 0.004)), 0.027, 0.0115, 0.08),
        (part + Vector((-0.004, -0.002, 0.000)),
         Vector((-0.044, sc.y - 0.038, top_z + 0.014)),
         Vector((-(rx * 0.90), sc.y - 0.050, eye_z + 0.038)),
         Vector((-(rx + 0.020), sc.y - 0.026, eye_z + 0.002)), 0.024, 0.0105, 0.44),
        # Right side (+X)
        (part + Vector((0.004, 0.002, 0.002)),
         Vector((0.048, sc.y - 0.028, top_z + 0.016)),
         Vector((rx + 0.014, sc.y - 0.014, eye_z + 0.048)),
         Vector((rx + 0.022, sc.y + 0.016, eye_z + 0.022)), 0.026, 0.011, 0.10),
        (part + Vector((0.006, -0.004, 0.000)),
         Vector((0.052, sc.y - 0.040, top_z + 0.006)),
         Vector((rx + 0.015, sc.y - 0.026, eye_z + 0.026)),
         Vector((rx + 0.020, sc.y + 0.002, eye_z - 0.002)), 0.024, 0.010, 0.22),
        (Vector((rx * 0.65, sc.y - 0.040, top_z - 0.006)),
         Vector((rx + 0.012, sc.y - 0.032, eye_z + 0.026)),
         Vector((rx + 0.015, sc.y - 0.018, eye_z + 0.002)),
         Vector((rx + 0.018, sc.y - 0.002, eye_z - 0.022)), 0.019, 0.0085, 0.34),
        # Left side (-X)
        (part + Vector((-0.004, 0.002, 0.002)),
         Vector((-0.044, sc.y - 0.026, top_z + 0.014)),
         Vector((-(rx + 0.013), sc.y - 0.012, eye_z + 0.048)),
         Vector((-(rx + 0.021), sc.y + 0.018, eye_z + 0.024)), 0.025, 0.010, 0.48),
        (part + Vector((-0.006, -0.004, 0.000)),
         Vector((-0.048, sc.y - 0.038, top_z + 0.004)),
         Vector((-(rx + 0.014), sc.y - 0.024, eye_z + 0.024)),
         Vector((-(rx + 0.019), sc.y + 0.004, eye_z - 0.004)), 0.023, 0.0095, 0.60),
        (Vector((-rx * 0.65, sc.y - 0.038, top_z - 0.008)),
         Vector((-(rx + 0.011), sc.y - 0.030, eye_z + 0.024)),
         Vector((-(rx + 0.014), sc.y - 0.016, eye_z + 0.000)),
         Vector((-(rx + 0.017), sc.y - 0.000, eye_z - 0.024)), 0.018, 0.0080, 0.72),
    ]
    for p0, p1, p2, p3, hw, th, u0 in curtain_wings:
        add_sculpted_lock(p0, p1, p2, p3, hw, th, u0=u0, n_pts=14, min_gap=0.0065, taper_start=0.44, taper_pow=1.35)

    # --- 4. 4 Strongly Curved Inward-Hooking C-Bangs Framing Narrow Glabella Window ---
    bang_specs = [
        # +X Inner C-Hook (peels off inner edge of 6-side wave, bows out then hooks inward over bridge)
        (part + Vector((0.005, -0.006, 0.002)),
         Vector((0.020, fore_y - 0.006, eye_z + 0.058)),
         Vector((0.030, fore_y - 0.016, eye_z + 0.025)),
         Vector((0.002, fore_y - 0.012, eye_z + 0.001)), 0.0100, 0.0052, 0.14),
        # +X Second C-Hook (frames right eye inner-mid brow, hooks inward)
        (part + Vector((0.012, -0.006, 0.000)),
         Vector((0.040, fore_y - 0.004, eye_z + 0.052)),
         Vector((0.048, fore_y - 0.012, eye_z + 0.018)),
         Vector((0.022, fore_y - 0.010, eye_z - 0.004)), 0.0110, 0.0055, 0.30),
        # -X Inner C-Hook (peels off inner edge of 4-side wave, bows out then hooks inward toward center)
        (part + Vector((-0.005, -0.006, 0.000)),
         Vector((-0.028, fore_y - 0.006, eye_z + 0.054)),
         Vector((-0.036, fore_y - 0.014, eye_z + 0.022)),
         Vector((-0.012, fore_y - 0.011, eye_z + 0.002)), 0.0098, 0.0050, 0.52),
        # -X Outer C-Hook (frames left eye brow, hooks inward)
        (part + Vector((-0.010, -0.006, -0.002)),
         Vector((-0.048, fore_y - 0.002, eye_z + 0.046)),
         Vector((-0.056, fore_y - 0.008, eye_z + 0.014)),
         Vector((-0.034, fore_y - 0.007, eye_z - 0.005)), 0.0105, 0.0052, 0.70),
    ]
    for p0, p1, p2, p3, hw, th, u0 in bang_specs:
        add_sculpted_lock(p0, p1, p2, p3, hw, th, u0=u0, n_pts=14, min_gap=0.006, taper_start=0.32, taper_pow=1.35)

    # --- 4b. Flush Temple-Bridge Locks (seals temple gap completely between outer bangs and side curtains) ---
    for sgn in (1.0, -1.0):
        add_sculpted_lock(
            Vector((sgn * (rx * 0.48), sc.y - 0.032, top_z + 0.002)),
            Vector((sgn * (rx * 0.86), fore_y + 0.006, eye_z + 0.048)),
            Vector((sgn * (rx + 0.006), ear_y - 0.030, eye_z + 0.016)),
            Vector((sgn * (rx + 0.003), ear_y - 0.024, eye_z - 0.014)),
            hw=0.026, th=0.0085, u0=0.35, n_pts=12, min_gap=0.0040, taper_start=0.58, taper_pow=1.25,
        )
        add_sculpted_lock(
            Vector((sgn * (rx * 0.58), sc.y - 0.022, top_z + 0.004)),
            Vector((sgn * (rx * 0.94), fore_y + 0.022, eye_z + 0.046)),
            Vector((sgn * (rx + 0.008), ear_y - 0.014, eye_z + 0.018)),
            Vector((sgn * (rx + 0.006), ear_y - 0.004, eye_z - 0.006)),
            hw=0.024, th=0.0080, u0=0.52, n_pts=12, min_gap=0.0042, taper_start=0.60, taper_pow=1.25,
        )

    # --- 5. Slender Inward-Curved Sideburns ---
    for sgn in (1.0, -1.0):
        add_sculpted_lock(
            Vector((sgn * (rx * 0.88), ear_y - 0.014, eye_z + 0.038)),
            Vector((sgn * (rx + 0.009), ear_y - 0.020, eye_z + 0.004)),
            Vector((sgn * (rx + 0.003), ear_y - 0.024, eye_z - 0.024)),
            Vector((sgn * (rx - 0.008), ear_y - 0.030, chin_z + 0.038)),
            hw=0.011, th=0.0052, u0=0.25, n_pts=12, min_gap=0.0035, taper_start=0.35, taper_pow=1.40,
        )

    # --- 6. Streamlined Skull-Hugging Outer Accent Locks (sweeping backward & downward, zero pinecone flare) ---
    def _add_outer_tier(tier_specs, u_offset):
        for idx, (az_deg, z2_e, z3_e, hw, th, r2_add, r3_add, sweep_deg) in enumerate(tier_specs):
            az0 = math.radians(az_deg)
            az1 = math.radians(az_deg + sweep_deg * 0.45)
            az2 = math.radians(az_deg + sweep_deg)
            d0 = Vector((math.sin(az0), -math.cos(az0), 0.0))
            d1 = Vector((math.sin(az1), -math.cos(az1), 0.0))
            d2 = Vector((math.sin(az2), -math.cos(az2), 0.0))
            re1 = math.hypot(rx * math.sin(az1), ry * math.cos(az1))
            re2 = math.hypot(rx * math.sin(az2), ry * math.cos(az2))
            occ = 0.003 * max(0.0, math.cos(az2 - math.pi))
            p0 = whorl + d0 * 0.016
            p1 = Vector((sc.x, sc.y, top_z + 0.013)) + d1 * (re1 * 0.88 + r2_add * 0.70 + occ)
            p2 = Vector((sc.x, sc.y, eye_z + z2_e)) + d2 * (re2 + r2_add + occ)
            p3 = Vector((sc.x, sc.y, eye_z + z3_e)) + d2 * (re2 + r3_add + occ * 0.5)
            u0 = u_offset + 0.55 * ((idx * 29) % 10) / 10.0
            add_sculpted_lock(p0, p1, p2, p3, hw=hw, th=th, u0=u0, n_pts=14,
                              min_gap=0.0070, taper_start=0.48, taper_pow=1.35)

    # Upper & Mid Streamlined Swept-Back Accents (hug cranium and taper smoothly downward-backward)
    outer_accents = [
        # (az_deg, z2_rel_eye, z3_rel_eye, hw, th, r2, r3, sweep_deg)
        (  68, 0.044, 0.014, 0.021, 0.0080, 0.012, 0.014,  22.0),
        ( 100, 0.038, 0.008, 0.022, 0.0080, 0.013, 0.015,  20.0),
        ( 134, 0.034, 0.002, 0.023, 0.0080, 0.013, 0.013,  14.0),
        ( 168, 0.032, 0.000, 0.023, 0.0080, 0.013, 0.011,   6.0),
        ( -68, 0.044, 0.014, 0.021, 0.0080, 0.012, 0.014, -22.0),
        (-100, 0.038, 0.008, 0.022, 0.0080, 0.013, 0.015, -20.0),
        (-134, 0.034, 0.002, 0.023, 0.0080, 0.013, 0.013, -14.0),
        (-168, 0.032, 0.000, 0.023, 0.0080, 0.013, 0.011,  -6.0),
        # Lower-mid occiput streamlined tapers (flow down toward nape rather than flaring out)
        (  88, 0.012, -0.022, 0.020, 0.0075, 0.011, 0.011,  16.0),
        ( 126, 0.008, -0.028, 0.021, 0.0075, 0.012, 0.009,  12.0),
        ( 164, 0.006, -0.026, 0.021, 0.0075, 0.012, 0.008,   5.0),
        ( -88, 0.012, -0.022, 0.020, 0.0075, 0.011, 0.011, -16.0),
        (-126, 0.008, -0.028, 0.021, 0.0075, 0.012, 0.009, -12.0),
        (-164, 0.006, -0.026, 0.021, 0.0075, 0.012, 0.008,  -5.0),
    ]
    _add_outer_tier(outer_accents, 0.14)

    # --- 7. 3 Long Graceful Sweeping Crown Ahoge (big airy C-curves) ---
    ahoge_root = part + Vector((0.002, 0.016, -0.004))
    add_sculpted_lock(
        ahoge_root,
        ahoge_root + Vector((-0.016, -0.002, 0.054)),
        ahoge_root + Vector((0.004, 0.050, 0.078)),
        ahoge_root + Vector((0.030, 0.108, 0.048)),
        hw=0.0082, th=0.0038, u0=0.20, n_pts=16, clamp_skin=False, taper_start=0.28, taper_pow=1.25,
    )
    add_sculpted_lock(
        ahoge_root + Vector((0.004, 0.006, -0.002)),
        ahoge_root + Vector((0.014, 0.018, 0.044)),
        ahoge_root + Vector((0.034, 0.068, 0.058)),
        ahoge_root + Vector((0.054, 0.114, 0.026)),
        hw=0.0072, th=0.0034, u0=0.42, n_pts=16, clamp_skin=False, taper_start=0.28, taper_pow=1.25,
    )
    add_sculpted_lock(
        ahoge_root + Vector((-0.006, 0.008, -0.002)),
        ahoge_root + Vector((-0.024, 0.016, 0.038)),
        ahoge_root + Vector((-0.042, 0.056, 0.046)),
        ahoge_root + Vector((-0.034, 0.098, 0.018)),
        hw=0.0065, th=0.0031, u0=0.60, n_pts=14, clamp_skin=False, taper_start=0.28, taper_pow=1.25,
    )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Detective_Hair")
    bm.to_mesh(mesh)
    bm.free()

    hair_obj = bpy.data.objects.new("Detective_Hair", mesh)
    bpy.context.scene.collection.objects.link(hair_obj)
    return _finalize_head_mesh(hair_obj, rig)


# ---------------------------------------------------------------------------------------------
# Crisp Anime Mouth Line: minimal dark slit ribbon projected cleanly onto closed lip seam
# ---------------------------------------------------------------------------------------------
def build_mouth_line(body, rig, chin_z, spec=None):
    """Build a single ultra-clean, surface-hugging, sharp-tipped anime 一字 mouth line."""
    cfg = dict(spec) if spec else {}
    bvh, _ = _head_bvh(body, chin_z)
    mw = body.matrix_world
    me = body.data

    # Locate closed mouth slit height and width from `lips` vertex group
    lips_vg = body.vertex_groups.get("lips")
    lip_pts = []
    if lips_vg is not None:
        for v in me.vertices:
            for g in v.groups:
                if g.group == lips_vg.index and g.weight > 0.35:
                    p_w = mw @ v.co
                    if p_w.y < -0.09:
                        lip_pts.append(p_w)
                    break
    if lip_pts:
        xs = [p_w.x for p_w in lip_pts]
        zs = [p_w.z for p_w in lip_pts]
        ys = [p_w.y for p_w in lip_pts]
        mouth_half = min(0.0205, max(0.0170, max(abs(min(xs)), abs(max(xs))) * 0.86))
        z_slit = float(np.median(zs)) + 0.0032
        y_front = float(min(ys))
    else:
        mouth_half = 0.0185
        z_slit = chin_z + 0.046
        y_front = -0.125

    half_w = float(cfg.get("half_width", mouth_half))
    line_thick = float(cfg.get("line_height", 0.0011))
    corner_drop = float(cfg.get("corner_drop", 0.00012))
    surface_off = float(cfg.get("surface_offset", 0.0008))

    bm = bmesh.new()
    segs = 16
    tip_left = None
    tip_right = None
    rings = []

    for i in range(segs + 1):
        s = -1.0 + 2.0 * (i / segs)  # -1..+1
        x = s * half_w
        z = z_slit - corner_drop * (s * s)

        ray_dir = Vector((-0.10 * s, 1.0, 0.0)).normalized()
        ray_orig = Vector((x, y_front - 0.05, z))
        hit, n, _, _ = bvh.ray_cast(ray_orig, ray_dir)
        if hit is None or n.length < 1e-6:
            hit, n, _, _ = bvh.find_nearest(Vector((x, y_front, z)))
        if hit is None:
            hit = Vector((x, y_front, z))
        n = n.normalized() if (n is not None and n.length > 1e-6) else Vector((0.0, -1.0, 0.0))
        if n.y > 0.0:
            n = -n

        p_surf = hit + n * surface_off
        if i == 0:
            tip_left = bm.verts.new(p_surf)
        elif i == segs:
            tip_right = bm.verts.new(p_surf)
        else:
            h = line_thick * ((1.0 - s * s) ** 0.65)
            up_tan = Vector((0.0, 0.0, 1.0)) - n * n.z
            up_tan = up_tan.normalized() if up_tan.length > 1e-6 else Vector((0.0, 0.0, 1.0))
            v_top = bm.verts.new(p_surf + up_tan * (0.5 * h))
            v_bot = bm.verts.new(p_surf - up_tan * (0.5 * h))
            rings.append((v_top, v_bot))

    if tip_left is not None and rings:
        bm.faces.new((tip_left, rings[0][0], rings[0][1]))
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        bm.faces.new((r0[0], r1[0], r1[1], r0[1]))
    if tip_right is not None and rings:
        bm.faces.new((rings[-1][0], tip_right, rings[-1][1]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Detective_MouthLine")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Detective_MouthLine", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return _finalize_head_mesh(obj, rig)


# ---------------------------------------------------------------------------------------------
# 2D Cel Nose Line & Subtle Facial/Neck Detail Accents (Scheme B N·V view-faded nose + under-eye/SCM)
# ---------------------------------------------------------------------------------------------
def build_nose_line(body, rig, chin_z, eye_z):
    """Build a crisp, clean 2D anime nose bridge/tip line + conformed under-tip shadow wedge.

    Offset along surface normal > CelInk thickness (0.9mm) to eliminate z-fighting, and shaped
    with a straighter bridge taper + subdivided under-tip shadow so Front and 3/4 views stay clean.
    """
    bvh, _ = _head_bvh(body, chin_z)
    mw = body.matrix_world
    verts_w = [mw @ v.co for v in body.data.vertices]
    nose_cand = [p for p in verts_w if abs(p.x) < 0.006 and chin_z + 0.045 < p.z < eye_z - 0.005]
    if not nose_cand:
        tip = Vector((0.0, -0.145, eye_z - 0.036))
    else:
        tip = min(nose_cand, key=lambda p: p.y)

    bm = bmesh.new()

    def _proj(x, z, off=0.0014):
        hit, n, _, _ = bvh.ray_cast(Vector((x, tip.y - 0.05, z)), Vector((0.0, 1.0, 0.0)))
        if hit is None:
            hit, n, _, _ = bvh.find_nearest(Vector((x, tip.y, z)))
        if hit is None:
            return Vector((x, tip.y - off, z))
        out_dir = (n + Vector((0.0, -0.7, 0.0))).normalized()
        return hit + out_dir * off

    # A. Clean, straight-tapered vertical shadow-side nose line (material 0: dark warm ink)
    segs = 12
    z_top = tip.z + 0.017
    z_bot = tip.z - 0.0010
    rings = []
    for i in range(segs + 1):
        t = i / segs
        z = M.lerp(z_top, z_bot, t)
        x_c = M.lerp(0.0020, 0.0025, math.sin(math.pi * t)) - 0.0009 * (t ** 2.5)
        w = 0.00062 * (math.sin(math.pi * t) ** 0.75) + 0.00008
        p = _proj(x_c, z, off=0.00145)
        rings.append((bm.verts.new(p + Vector((-w * 0.5, 0.0, 0.0))), bm.verts.new(p + Vector((w * 0.5, 0.0, 0.0)))))
    for i in range(segs):
        f = bm.faces.new((rings[i][0], rings[i + 1][0], rings[i + 1][1], rings[i][1]))
        f.material_index = 0
        f.smooth = True

    # B. Conformed compact under-nose-tip shadow wedge (subdivided triangle fan so it never clips)
    p_c = _proj(0.0006, tip.z - 0.0028, off=0.00135)
    p_l = _proj(-0.0026, tip.z - 0.0018, off=0.00135)
    p_m = _proj(0.0006, tip.z - 0.0015, off=0.00135)
    p_r = _proj(0.0036, tip.z - 0.0016, off=0.00135)
    p_b = _proj(0.0008, tip.z - 0.0058, off=0.00135)
    vc = bm.verts.new(p_c)
    vl = bm.verts.new(p_l)
    vm = bm.verts.new(p_m)
    vr = bm.verts.new(p_r)
    vb = bm.verts.new(p_b)
    for tri in ((vc, vl, vm), (vc, vm, vr), (vc, vr, vb), (vc, vb, vl)):
        f_tri = bm.faces.new(tri)
        f_tri.material_index = 1
        f_tri.smooth = True

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("Detective_NoseLine")
    me.materials.append(None)
    me.materials.append(None)
    bm.to_mesh(me)
    bm.free()

    obj = bpy.data.objects.new("Detective_NoseLine", me)
    bpy.context.scene.collection.objects.link(obj)
    return _finalize_head_mesh(obj, rig)


def build_face_details(body, rig, eye_frames, chin_z):
    """Build clean, non-clipping lower-eyelid accents + subtle neck SCM cel lines."""
    bvh, _ = _head_bvh(body, chin_z - 0.14)
    bm = bmesh.new()

    # 1. Clean, continuous subtle lower-eyelid accent (normal-offset > CelInk 0.9mm so zero z-fighting)
    for side, sgn in (("L", 1), ("R", -1)):
        center, _, _, _, eye_w, eye_h = _unpack_eye_frame(eye_frames.get(side), sgn, chin_z)
        rings = []
        segs = 16
        for i in range(segs + 1):
            t = i / segs
            x = center.x + sgn * M.lerp(-0.14 * eye_w, 0.34 * eye_w, t)
            z = center.z - 0.55 * eye_h - 0.0015 - 0.0005 * math.sin(math.pi * t)
            h = 0.00042 * (math.sin(math.pi * t) ** 0.85) + 0.00008
            hit, n, _, _ = bvh.ray_cast(Vector((x, center.y - 0.05, z)), Vector((0.0, 1.0, 0.0)))
            if hit is None:
                hit, n, _, _ = bvh.find_nearest(Vector((x, center.y, z)))
            if hit is not None:
                out_dir = (n + Vector((0.0, -0.5, 0.0))).normalized()
                p = hit + out_dir * 0.00145
            else:
                p = Vector((x, center.y - 0.002, z))
            rings.append((bm.verts.new(p + Vector((0.0, 0.0, 0.5 * h))), bm.verts.new(p - Vector((0.0, 0.0, 0.5 * h)))))
        for i in range(segs):
            f = bm.faces.new((rings[i][0], rings[i + 1][0], rings[i + 1][1], rings[i][1]))
            f.smooth = True

    # 2. Delicate converging sternocleidomastoid (SCM) lines on the slender neck
    for sgn in (1, -1):
        rings = []
        segs = 8
        for i in range(segs + 1):
            t = i / segs
            x = sgn * M.lerp(0.029, 0.011, t)
            z = M.lerp(chin_z - 0.014, chin_z - 0.072, t)
            w = 0.0010 * (0.25 + 0.75 * math.sin(math.pi * t))
            ray_dir = Vector((-0.25 * sgn, 1.0, 0.0)).normalized()
            hit, n, _, _ = bvh.ray_cast(Vector((x, -0.20, z)) - ray_dir * 0.02, ray_dir)
            if hit is None:
                continue
            p = hit - ray_dir * 0.0013
            rings.append((bm.verts.new(p + Vector((-w * 0.5, 0.0, 0.0))), bm.verts.new(p + Vector((w * 0.5, 0.0, 0.0)))))
        for i in range(len(rings) - 1):
            f = bm.faces.new((rings[i][0], rings[i + 1][0], rings[i + 1][1], rings[i][1]))
            f.smooth = True

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("Detective_FaceDetails")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("Detective_FaceDetails", me)
    bpy.context.scene.collection.objects.link(obj)
    return _finalize_head_mesh(obj, rig)
