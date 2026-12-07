"""Locate the installed MPFB 2 extension (whatever extension repository holds it) and its services.

The toolkit never copies MPFB or edits it on disk: it imports MPFB's own services at run time (and
applies the targeted run-time fixes in mpfb_patches), so MPFB can be updated independently.
"""
from __future__ import annotations

import importlib

import addon_utils
import bpy


def _is_mpfb(name: str) -> bool:
    return name == "mpfb" or name.endswith(".mpfb")


def module_name(enable: bool = True) -> str:
    """Python package of the enabled MPFB add-on, e.g. `bl_ext.user_default.mpfb`."""
    for key in bpy.context.preferences.addons.keys():
        if _is_mpfb(key):
            return key
    if enable:
        for mod in addon_utils.modules():
            if _is_mpfb(mod.__name__) and addon_utils.enable(mod.__name__, default_set=True) is not None:
                return mod.__name__
    raise RuntimeError("MPFB 2 is not installed in this Blender (Preferences > Get Extensions > MPFB)")


def service(module: str, attr: str):
    """`service("humanservice", "HumanService")` → MPFB's HumanService."""
    return getattr(importlib.import_module(f"{module_name()}.services.{module}"), attr)


def entity(module: str, attr: str):
    return getattr(importlib.import_module(f"{module_name()}.entities.{module}"), attr)


def ui_category(default: str = "MPFB") -> str:
    """The sidebar tab MPFB draws its panels in (only if MPFB is already loaded)."""
    try:
        name = module_name(enable=False)
        ui = importlib.import_module(f"{name}.services.uiservice").UiService
        return ui.get_value("OPERATIONSCATEGORY") or default
    except Exception:  # noqa: BLE001 - MPFB not loaded yet: fall back to its default tab name
        return default
