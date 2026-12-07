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


def apply_all(TargetService):
    """Every targeted fix the detective build relies on."""
    return continuous_macros(extend_target_range(TargetService))
