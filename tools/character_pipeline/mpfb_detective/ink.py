"""Zoned ink edges: per-vertex outline weights for the cast's inverted-hull ink pass.

Godot side (gameplay/crossing/ProductionCast.gd): every material whose name contains `_Ink` gets the
`CastInkEdge.gdshader` next pass; if the mesh carries the color attribute `ink`, its red channel
scales the edge width per vertex, otherwise the whole mesh is inked evenly. So the zoning is a
material choice (which parts get an edge at all: skin, hair, coat, trousers, boots — not the shirt,
waistcoat, eyes, brows, lashes or spectacles) plus a weight map on the skin:

* the jawline band of the anime face fit (vertex group `detective-jawline`) and the nose ridge
  (facet sculpt, nose region): full width, so the jaw and nose read at game distance (user review
  2026-12-08: 分区描边);
* the rest of the head, ears, the neck above the collar and the hands: `base`;
* none around the eyes and lips (an inverted hull draws lines inside the lids and the mouth) and
  on skin that clothes cover.
"""
from __future__ import annotations

import numpy as np

ATTR = "ink"
SUFFIX = "_Ink"
DEFAULT_SPEC = {
    "base": 0.5,            # head, ears, neck top, hands
    "facet": 1.0,           # jawline / chin / nose ridge
    "eye_clear": (0.003, 0.010),   # m from the eye and lash meshes: 0 inside, full outside
    "lip_clear": (0.002, 0.008),   # m from the lips
    "neck_fade": (0.085, 0.045),   # m below the chin: 0 at the first value, full at the second
}


def _smoothstep(e0, e1, x):
    t = np.clip((np.asarray(x, float) - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def nearest_distance(points, targets, chunk=2048):
    if len(targets) == 0:
        return np.full(len(points), np.inf)
    out = np.empty(len(points))
    for s in range(0, len(points), chunk):
        d = points[s:s + chunk, None, :] - targets[None, :, :]
        out[s:s + chunk] = np.sqrt((d * d).sum(-1).min(1))
    return out


def skin_weights(co, chin_z, *, facets=None, lips=None, hands=None, clear_points=(), spec=None):
    """Ink weights (0..1) of the skin. co: world positions (n,3); facets / lips / hands: per-vertex
    weights (n,) or None; clear_points: world positions of the eye and lash meshes."""
    spec = {**DEFAULT_SPEC, **(spec or {})}
    n = len(co)
    neck = _smoothstep(chin_z - spec["neck_fade"][0], chin_z - spec["neck_fade"][1], co[:, 2])
    w = spec["base"] * neck
    if facets is not None:
        w = np.maximum(w, neck * (spec["base"] + (spec["facet"] - spec["base"]) * np.clip(facets, 0, 1)))
    if hands is not None:
        w = np.maximum(w, spec["base"] * np.clip(hands, 0, 1))
    if len(clear_points):
        pts = np.asarray(clear_points, float)
        near_head = co[:, 2] > chin_z
        d = np.full(n, np.inf)
        d[near_head] = nearest_distance(co[near_head], pts[::2])
        w *= _smoothstep(*spec["eye_clear"], d)
    if lips is not None and (lips > 0.5).any():
        d = nearest_distance(co, co[lips > 0.5][::2])
        w *= _smoothstep(*spec["lip_clear"], d)
    return np.clip(w, 0.0, 1.0)


def write(obj, weights):
    """Store the weights as the point color attribute `ink` (r = g = b = weight)."""
    me = obj.data
    attr = me.color_attributes.get(ATTR) or me.color_attributes.new(ATTR, "FLOAT_COLOR", "POINT")
    rgba = np.repeat(np.asarray(weights, float)[:, None], 4, axis=1)
    rgba[:, 3] = 1.0
    attr.data.foreach_set("color", rgba.ravel())
    me.color_attributes.active_color = attr
    return attr


def inked(name: str) -> str:
    """Material name with the ink suffix (idempotent)."""
    return name if SUFFIX in name else name + SUFFIX
