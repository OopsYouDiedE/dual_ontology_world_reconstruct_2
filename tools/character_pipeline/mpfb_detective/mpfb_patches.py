"""Targeted run-time fixes to MPFB 2 behaviour. MPFB stays untouched on disk; the build and the panel
apply these after locating MPFB's services (see mpfb_link).

* Extended target range: MPFB writes a target's weight into its shape key's `value`, which Blender
  clamps to `[slider_min, slider_max]` (default 0..1). Targets therefore stop at 1.0 even where the
  sheet needs more (e.g. `measure-shoulder-dist-decr` bottoms out near 46 cm deltoid breadth on a
  1.75 m male). `extend_target_range` widens the limits of the key MPFB just wrote, so weights up to
  EXTENDED_LIMIT apply as the target's own linear extrapolation.
* Continuous macros: MPFB's `macrodetails/macro.json` splits the height macro into two parts,
  -0.01..0.49 (minheight) and 0.51..1.01 (maxheight). Between 0.49 and 0.51 no height target is
  active, so the slider is a flat plateau around the average and a solver cannot hit heights in that
  band (measured: 1.6316 m for every value 0.492-0.508). `continuous_macros` joins consecutive parts
  that leave such a gap at their midpoint (height parts meet at 0.5; slopes change by 2 %). It also
  lowers the product-weight cutoff of `calculate_target_stack_from_macro_info_dict` from 0.01 to
  MACRO_CUTOFF, so mixed muscle / weight / height components fade out instead of switching off.
"""
from __future__ import annotations

import sys

EXTENDED_LIMIT = 2.0
MACRO_CUTOFF = 1e-4
MACRO_GAP = 0.005  # parts further apart than this, with nothing defined in between, are joined


def _widen(obj, name, value):
    keys = obj.data.shape_keys if obj is not None else None
    kb = keys.key_blocks.get(name) if keys is not None and name else None
    if kb is None:
        return
    value = max(-EXTENDED_LIMIT, min(EXTENDED_LIMIT, float(value)))
    if value > kb.slider_max:
        kb.slider_max = value
    if value < kb.slider_min:
        kb.slider_min = value
    kb.value = value


def extend_target_range(TargetService):
    """Patch `TargetService.set_target_value` / `load_target` once per session (idempotent)."""
    if getattr(TargetService, "_detective_extended_range", False):
        return TargetService
    orig_set = TargetService.set_target_value
    orig_load = TargetService.load_target

    def set_target_value(blender_object, target_name, value, delete_target_on_zero=False):
        orig_set(blender_object, target_name, value, delete_target_on_zero)
        if value > 1.0 or value < 0.0:
            _widen(blender_object, target_name, value)

    def load_target(blender_object, full_path, *, weight=0.0, name=None):
        result = orig_load(blender_object, full_path, weight=weight, name=name)
        if weight > 1.0 or weight < 0.0:
            _widen(blender_object, name, weight)
        return result

    TargetService.set_target_value = staticmethod(set_target_value)
    TargetService.load_target = staticmethod(load_target)
    TargetService._detective_extended_range = True
    return TargetService


def join_macro_parts(config) -> list:
    """Close plateaus between consecutive macro parts (in place). Returns the joined (macro, point) pairs."""
    joined = []
    for name, macro in config.get("macrotargets", {}).items():
        parts = macro.get("parts", [])
        for a, b in zip(parts, parts[1:]):
            gap = b["lowest"] - a["highest"]
            if gap > MACRO_GAP and not a.get("high") and not b.get("low"):
                mid = 0.5 * (a["highest"] + b["lowest"])
                a["highest"], b["lowest"] = mid, mid
                joined.append((name, mid))
    return joined


def continuous_macros(TargetService, cutoff=MACRO_CUTOFF):
    """Join the macro plateaus in MPFB's loaded macro config and lower the stack cutoff (idempotent)."""
    if getattr(TargetService, "_detective_continuous_macros", False):
        return TargetService
    module = sys.modules.get(TargetService.__module__)
    config = getattr(module, "_MACRO_CONFIG", None)
    if config is None:
        raise RuntimeError("MPFB TargetService has no _MACRO_CONFIG; update mpfb_patches for this MPFB version")
    TargetService._detective_joined_macros = join_macro_parts(config)
    orig = TargetService.calculate_target_stack_from_macro_info_dict

    def calculate_target_stack_from_macro_info_dict(macro_info=None, cutoff=cutoff):
        return orig(macro_info, cutoff=cutoff)

    TargetService.calculate_target_stack_from_macro_info_dict = staticmethod(calculate_target_stack_from_macro_info_dict)
    TargetService._detective_continuous_macros = True
    return TargetService




def seal_nostrils_mesh(obj) -> tuple[int, int]:
    """Runtime topological nostril-cavity removal & flush cap on an MPFB hm08 mesh.

    Deletes the recessed inner nostril-cavity faces and loose interior tube vertices, then caps
    both nostril openings flush with clean polygons (`bmesh.ops.holes_fill`) while preserving
    all existing shape keys (e.g. FACS expressions). Call after target/FACS loading and before
    export so MPFB target vertex-index maps stay intact during target loading.
    """
    import bmesh
    import bpy

    if obj is None or obj.type != "MESH":
        return (0, 0)
    mw = obj.matrix_world
    mw3 = mw.to_3x3()
    me = obj.data
    basis = me.shape_keys.key_blocks[0].data if (me.shape_keys and me.shape_keys.key_blocks) else me.vertices
    nose_pts = [
        mw @ v.co
        for v in basis
        if abs((mw @ v.co).x) < 0.016 and 1.35 < (mw @ v.co).z < 1.90 and (mw @ v.co).y < -0.06
    ]
    if not nose_pts:
        return (0, 0)
    tip_p = min(nose_pts, key=lambda p: p.y)
    z_tip, y_tip = tip_p.z, tip_p.y
    z_base = z_tip - 0.0115

    prev_active = bpy.context.view_layer.objects.active
    prev_mode = getattr(prev_active, "mode", "OBJECT") if prev_active else "OBJECT"
    if prev_active and prev_mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")

    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bm = bmesh.from_edit_mesh(me)
    bm.faces.ensure_lookup_table()
    bm.verts.ensure_lookup_table()

    to_delete = []
    for f in bm.faces:
        c = mw @ f.calc_center_median()
        if 0.0014 < abs(c.x) < 0.0135 and z_base - 0.0025 < c.z < z_tip + 0.006 and y_tip + 0.0025 < c.y < y_tip + 0.022:
            n = (mw3 @ f.normal).normalized()
            t_u = max(0.0, min(1.0, (y_tip + 0.016 - c.y) / 0.014))
            z_plane = z_base + (z_tip - z_base) * t_u
            if (c.z > z_plane + 0.0003 and (n.z < -0.20 or n.y > 0.12 or (c.x * n.x < -0.18))) or (
                n.z < -0.58 and c.y > y_tip + 0.0035
            ):
                to_delete.append(f)

    n_del = len(to_delete)
    n_cap = 0
    if n_del > 0:
        bmesh.ops.delete(bm, geom=to_delete, context="FACES")
        loose_verts = [v for v in bm.verts if not v.link_faces]
        if loose_verts:
            bmesh.ops.delete(bm, geom=loose_verts, context="VERTS")
        boundary_edges = [
            e
            for e in bm.edges
            if e.is_boundary
            and abs((mw @ (0.5 * (e.verts[0].co + e.verts[1].co))).x) < 0.016
            and z_base - 0.005 < (mw @ (0.5 * (e.verts[0].co + e.verts[1].co))).z < z_tip + 0.008
            and y_tip < (mw @ (0.5 * (e.verts[0].co + e.verts[1].co))).y < y_tip + 0.025
        ]
        res = bmesh.ops.holes_fill(bm, edges=boundary_edges, sides=0)
        new_faces = res.get("faces", [])
        n_cap = len(new_faces)
        uv_layer = bm.loops.layers.uv.active
        if uv_layer is not None:
            for f in new_faces:
                for loop in f.loops:
                    v = loop.vert
                    for other_l in v.link_loops:
                        if other_l.face not in new_faces:
                            loop[uv_layer].uv = other_l[uv_layer].uv.copy()
                            break
                f.smooth = True
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))

    bmesh.update_edit_mesh(me)
    bpy.ops.object.mode_set(mode="OBJECT")
    me.update()
    return (n_del, n_cap)


def no_nostril_holes(TargetService):
    """Hook `TargetService.bake_targets` so baking an MPFB human automatically seals nostrils."""
    if getattr(TargetService, "_detective_no_nostril_holes", False):
        return TargetService
    orig_bake = getattr(TargetService, "bake_targets", None)
    if orig_bake is not None:
        def bake_targets(blender_object, *args, **kwargs):
            res = orig_bake(blender_object, *args, **kwargs)
            seal_nostrils_mesh(blender_object)
            return res
        TargetService.bake_targets = staticmethod(bake_targets)
    TargetService._detective_no_nostril_holes = True
    return TargetService


def apply_all(TargetService, seal_nostrils: bool = True):
    """Every targeted fix the detective build relies on."""
    ts = continuous_macros(extend_target_range(TargetService))
    return no_nostril_holes(ts) if seal_nostrils else ts
