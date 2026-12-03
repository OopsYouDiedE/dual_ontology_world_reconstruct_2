"""Bake fitted clothing panels and a conservative inner-layer mask in Blender.

blender -b SOURCE.blend --python-exit-code 1 --python wardrobe_bake.py -- RECIPE.json OUTPUT.blend
See README.md for the recipe and safety contract. Source files are never saved.
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import sys

import bmesh
import bpy
import numpy as np


MASK = "wardrobe_occluded"


def mesh_object(name):
    obj = bpy.context.view_layer.objects.get(name)
    if obj is None or obj.type != "MESH" or obj.mode != "OBJECT":
        raise ValueError(f"Expected a mesh in Object Mode on the active view layer: {name}")
    return obj


def positive(value, label, *, zero=False):
    if not math.isfinite(value) or value < 0 or (not zero and value == 0):
        raise ValueError(f"Invalid {label}: {value}")
    return value


def stitch(obj, seams, gap):
    """Weld two authored, fitted boundary chains. Interior weights and UVs stay local."""
    if obj.data.shape_keys:
        raise ValueError(f"Stitch {obj.name} before creating corrective shape keys")
    gap = positive(gap, "seam gap")
    bm = bmesh.new()
    try:
        bm.from_mesh(obj.data)
        bm.verts.ensure_lookup_table()
        # Snapshot before moving anything. The two panels each contribute half the seam weights.
        deform = bm.verts.layers.deform.active
        pairs = {}
        claimed = set()
        segments = []
        for seam in seams:
            a, b = seam["edges"]
            if len(a) != len(b) or len(a) < 2:
                raise ValueError("Match the two seam chains one-to-one before welding")
            indices = a + b
            if min(indices) < 0 or max(indices) >= len(bm.verts):
                raise ValueError("Seam vertex outside source mesh")
            if len(set(indices)) != len(indices) or claimed.intersection(indices):
                raise ValueError("A seam vertex may belong to only one pair per pass")
            claimed.update(indices)
            for index in range(len(a) - 1):
                edges = [bm.edges.get((bm.verts[chain[index]], bm.verts[chain[index + 1]]))
                         for chain in (a, b)]
                if any(edge is None or not edge.is_boundary for edge in edges):
                    raise ValueError("Both seam chains must be existing open edges")
                segments.append((bm.verts[a[index]], bm.verts[a[index + 1]]))
            for left, right in zip(a, b):
                v, other = bm.verts[left], bm.verts[right]
                if ((obj.matrix_world.to_3x3() @ (v.co - other.co)).length > gap):
                    raise ValueError(f"Seam pair {left}/{right} exceeds the fitted gap")
                pairs[other] = v
        source_faces = len(bm.faces)
        arm = obj.find_armature()
        skin = {group.index for group in obj.vertex_groups
                if arm and (bone := arm.data.bones.get(group.name)) and bone.use_deform}
        for other, v in pairs.items():
            v.co = (v.co + other.co) * 0.5
            if deform is not None:
                weights = v[deform]
                combined = {key: (weights.get(key, 0.0) + other[deform].get(key, 0.0)) * 0.5
                            for key in set(weights.keys()) | set(other[deform].keys()) if key in skin}
                if combined:
                    top = sorted(combined, key=lambda key: (-combined[key], key))[:4]
                    total = sum(combined[key] for key in top)
                    for key in list(weights.keys()):
                        if key in skin:
                            del weights[key]
                    if total > 0:
                        for key in top:
                            weights[key] = combined[key] / total
        if pairs:
            bmesh.ops.weld_verts(bm, targetmap=pairs)
        if len(bm.faces) != source_faces or any(
                (edge := bm.edges.get(segment)) is None or not edge.is_manifold or not edge.is_contiguous
                for segment in segments):
            raise ValueError("Weld removed faces or made an inconsistent seam; check panel winding")
        bm.to_mesh(obj.data)
        obj.data.update()
        return len(pairs)
    finally:
        bm.free()


def surface(obj, depsgraph):
    """Read evaluated positions in world space; require matching face indexing."""
    evaluated = obj.evaluated_get(depsgraph)
    mesh = evaluated.to_mesh()
    try:
        faces = [tuple(p.vertices) for p in mesh.polygons]
        if len(mesh.vertices) != len(obj.data.vertices) or faces != [tuple(p.vertices) for p in obj.data.polygons]:
            raise ValueError(f"Topology changes during the bake: {obj.name}")
        points = np.array([tuple(evaluated.matrix_world @ v.co) for v in mesh.vertices], dtype=np.float64)
        if not np.isfinite(points).all():
            raise ValueError(f"Invalid posed positions: {obj.name}")
        return points, faces
    finally:
        evaluated.to_mesh_clear()


def planes(points, faces):
    """Verify one closed, consistently wound convex cell and return inward clearance planes."""
    if len(points) < 4 or len(faces) < 4:
        raise ValueError("A coverage cell needs a closed 3D surface")
    edges = {}
    normals, offsets = [], []
    center = points.mean(axis=0)
    for face in faces:
        polygon = points[list(face)]
        shifted = polygon - polygon[0]
        normal = np.cross(shifted, np.roll(shifted, -1, axis=0)).sum(axis=0)
        length = np.linalg.norm(normal)
        if length <= 1e-10:
            raise ValueError("Degenerate coverage face")
        normal /= length
        offset = normal @ polygon[0]
        if abs(center @ normal - offset) <= 1e-6 or np.max(abs(polygon @ normal - offset)) > 1e-6:
            raise ValueError("Flat cell or warped coverage face; use triangular faces")
        if center @ normal > offset:
            normal, offset = -normal, -offset
        if np.max(points @ normal - offset) > 1e-6:
            raise ValueError("Coverage cell is not convex in this pose")
        normals.append(normal)
        offsets.append(offset)
        for a, b in zip(face, face[1:] + face[:1]):
            edges.setdefault(tuple(sorted((a, b))), []).append((a, b))
    if any(len(edgeset) != 2 or edgeset[0] != edgeset[1][::-1] for edgeset in edges.values()):
        raise ValueError("Coverage cell must be closed and consistently wound")
    return np.array(normals), np.array(offsets)


def tagged_faces(mesh, name):
    attr = mesh.attributes.get(name)
    if attr is None or attr.domain != "FACE" or attr.data_type != "BOOLEAN":
        raise ValueError(f"{mesh.name}: missing Boolean FACE attribute {name}")
    return {i for i, item in enumerate(attr.data) if item.value}


def candidates(obj, guard_rings):
    mesh = obj.data
    selected = tagged_faces(mesh, "wardrobe_candidate")
    protected = tagged_faces(mesh, "wardrobe_protected")
    incident, edges = {}, {}
    for poly in mesh.polygons:
        for vid in poly.vertices:
            incident.setdefault(vid, set()).add(poly.index)
        for key in poly.edge_keys:
            edges.setdefault(key, []).append(poly.index)
    # Both artist-marked openings and actual boundaries/non-manifold edges are guarded.
    protected.update(i for faces in edges.values() if len(faces) != 2 for i in faces)
    for _ in range(guard_rings):
        protected.update({neighbor for i in protected for vid in mesh.polygons[i].vertices
                          for neighbor in incident[vid]})
    return sorted(selected - protected)


def coverage(obj, cells, frames, margin, guard_rings):
    eligible = candidates(obj, guard_rings)
    scene = bpy.context.scene
    old_frame = (scene.frame_current, scene.frame_subframe)
    covered = np.ones((len(cells), len(eligible)), dtype=bool)
    try:
        for frame in frames:
            integer = math.floor(frame)
            scene.frame_set(integer, subframe=frame - integer)
            graph = bpy.context.evaluated_depsgraph_get()
            vertices, faces = surface(obj, graph)
            ids = np.array(sorted({vid for i in eligible for vid in faces[i]}), dtype=int)
            for i, cell in enumerate(cells):
                normals, offsets = planes(*surface(cell, graph))
                # Convexity means every point of a face is covered if all its vertices
                # fit in the SAME cell; the same cell must pass every state.
                safe = np.zeros(len(vertices), dtype=bool)
                safe[ids] = np.all(offsets - vertices[ids] @ normals.T > margin + 1e-6, axis=1)
                covered[i] &= np.array([all(safe[list(faces[fi])]) for fi in eligible], dtype=bool)
    finally:
        scene.frame_set(old_frame[0], subframe=old_frame[1])
    return {fi for fi, ok in zip(eligible, covered.any(axis=0)) if ok}


def mark_or_remove(obj, hidden, apply):
    mesh = obj.data
    attr = mesh.attributes.get(MASK)
    if attr:
        mesh.attributes.remove(attr)
    attr = mesh.attributes.new(MASK, "BOOLEAN", "FACE")
    for i in hidden:
        attr.data[i].value = True
    if apply and hidden:
        if mesh.shape_keys:
            raise ValueError(f"Keep {obj.name} as preview: this mesh has shape keys")
        bm = bmesh.new()
        try:
            bm.from_mesh(mesh)
            bm.faces.ensure_lookup_table()
            bmesh.ops.delete(bm, geom=[bm.faces[i] for i in hidden], context="FACES")
            bm.to_mesh(mesh)
        finally:
            bm.free()
    mesh.update()


def bake(recipe, apply=False):
    stitched, masked = {}, {}
    for name, part in recipe.get("stitch", {}).items():
        obj = mesh_object(name)
        obj.data = obj.data.copy()
        stitched[name] = stitch(obj, part["seams"], part["max_gap_m"])
    bpy.context.view_layer.update()
    # Evaluate all layers before deleting anything; a proxy is never an inner mesh.
    results = {}
    rows = recipe.get("coverage", {})
    for name, part in rows.items():
        obj = mesh_object(name)
        cells = [mesh_object(cell) for cell in part["cells"]]
        frames = sorted(set(part["frames"]))
        if not cells or any(cell.name in rows for cell in cells) or len(frames) < 2 or not all(map(math.isfinite, frames)):
            raise ValueError(f"{name}: use dedicated coverage meshes and at least two distinct finite frames")
        if apply and part.get("reviewed_envelope") is not True:
            raise ValueError(f"{name}: audit outer coverage and between-sample motion before deleting")
        margin = positive(part["clearance_m"], "clearance") + positive(
            part["motion_allowance_m"], "motion allowance", zero=not apply)
        rings = part.get("guard_rings", 1)
        if type(rings) is not int or rings < 1:
            raise ValueError("Protect at least one face ring around openings")
        results[name] = coverage(obj, cells, frames, margin, rings)
    for name, hidden in results.items():
        obj = mesh_object(name)
        obj.data = obj.data.copy()
        mark_or_remove(obj, hidden, apply)
        masked[name] = len(hidden)
    return {"stitched_pairs": stitched, "hidden_faces": masked, "applied_mask": apply}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("recipe", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--apply", action="store_true", help="Delete audited faces in the output copy")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    if args.output.suffix.lower() != ".blend" or args.output.exists() or not bpy.data.filepath:
        parser.error("Open a saved source file and choose a new .blend for output")
    result = bake(json.loads(args.recipe.read_text(encoding="utf-8")), args.apply)
    print(json.dumps(result, ensure_ascii=False, sort_keys=True))
    bpy.ops.wm.save_as_mainfile(filepath=str(args.output.resolve()), check_existing=False)


if __name__ == "__main__":
    main()
