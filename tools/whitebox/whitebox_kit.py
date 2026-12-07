"""
Shared Blender whitebox geometry kit for multi-zone architectural levels
(Leyndell m11_00/m35_00 and Stormveil Castle m10_00_00_00).

All public builder functions take Elden Ring world coordinates:
    (x = East, y = Up/Elevation, z = North) in meters.
Internally mapped to Blender Z-up:
    blender_pos = (x, z, y)
When exported to glTF (.glb), Blender maps (bx, by, bz) -> (bx, bz, -by) = (x, y, -z),
which matches Godot 4.7.2 right-handed Y-up with -Z = North and +X = East (zero mirroring).
"""
import os
import json
import math
import bpy
import bmesh
from mathutils import Vector, Matrix

PALETTE = {
    "floor":       (0.76, 0.74, 0.70, 1.0),  # Walkable stone floor (light warm grey)
    "wall":        (0.48, 0.50, 0.53, 1.0),  # Structural wall / masonry
    "roof_walk":   (0.36, 0.45, 0.54, 1.0),  # Walkable rooftop (slate blue)
    "roof_deco":   (0.24, 0.27, 0.31, 1.0),  # Non-walkable spire/trim
    "stairs":      (0.78, 0.64, 0.46, 1.0),  # Stairs & ramps (warm ochre)
    "interactive": (0.88, 0.52, 0.16, 1.0),  # Doors, ladders, lifts, shortcuts (orange)
    "cliff":       (0.30, 0.28, 0.25, 1.0),  # Rock / cliff / terrain massing
    "grace":       (1.00, 0.82, 0.25, 1.0),  # Site of Grace marker (gold)
    "boss":        (0.68, 0.64, 0.58, 1.0),  # Monumental boss arena stone
    "wood":        (0.46, 0.33, 0.21, 1.0),  # Wooden scaffolding / bridges
    "fog":         (0.85, 0.90, 0.96, 1.0),  # Fog gate / Stonesword seal
    "crypt":       (0.26, 0.30, 0.28, 1.0),  # Underground depths / crypt
}

_MAT_CACHE = {}


def repo_root_from(script_file: str) -> str:
    """Resolve repository root from tools/whitebox/<series>/<script>.py."""
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(script_file)))))


def reset_scene(zone_name: str):
    """Clear default Blender scene and create a dedicated collection for the zone."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _MAT_CACHE.clear()
    col = bpy.data.collections.new(zone_name)
    bpy.context.scene.collection.children.link(col)
    return col


def get_mat(key: str):
    if key in _MAT_CACHE:
        return _MAT_CACHE[key]
    rgba = PALETTE.get(key, PALETTE["wall"])
    mat = bpy.data.materials.new(name=f"WB_{key}")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = 0.85 if key != "grace" else 0.2
        if key == "grace":
            bsdf.inputs["Emission Color"].default_value = rgba
            bsdf.inputs["Emission Strength"].default_value = 2.5
    mat.diffuse_color = rgba
    _MAT_CACHE[key] = mat
    return mat


def er_to_bl(x: float, y: float, z: float) -> Vector:
    """Convert Elden Ring (X=East, Y=Up, Z=North) to Blender (X=East, Y=North, Z=Up)."""
    return Vector((float(x), float(z), float(y)))


def _link_obj(col, obj, mat_key="wall"):
    col.objects.link(obj)
    mat = get_mat(mat_key)
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)
    return obj


def add_box(col, name: str, center_er, size_er, mat_key="wall", rot_y_deg=0.0):
    """
    Create an axis-aligned or yaw-rotated box.
    center_er: (cx, cy, cz) in Elden Ring meters (X=East, Y=Up, Z=North).
    size_er:   (sx, sy, sz) = (width_X, height_Y, depth_Z) in meters.
    rot_y_deg: yaw around vertical Y-up axis (counter-clockwise from East toward North).
    """
    sx, sy, sz = float(size_er[0]), float(size_er[1]), float(size_er[2])
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((sx, sz, sy, 1.0)))
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = er_to_bl(*center_er)
    if rot_y_deg != 0.0:
        obj.rotation_euler = (0.0, 0.0, math.radians(rot_y_deg))
    return _link_obj(col, obj, mat_key)


def add_floor(col, name: str, x_min, x_max, z_min, z_max, top_y, thickness=0.6, mat_key="floor"):
    """Create a horizontal floor slab whose walkable TOP surface is exactly at `top_y`."""
    cx = 0.5 * (x_min + x_max)
    cz = 0.5 * (z_min + z_max)
    cy = top_y - 0.5 * thickness
    sx = max(0.1, abs(x_max - x_min))
    sz = max(0.1, abs(z_max - z_min))
    return add_box(col, name, (cx, cy, cz), (sx, thickness, sz), mat_key=mat_key)


def add_wall_segment(col, name: str, p1_xz, p2_xz, y_bottom, height, thickness=0.8, mat_key="wall"):
    """Build a vertical wall from (x1, z1) to (x2, z2) with bottom at y_bottom and height `height`."""
    x1, z1 = float(p1_xz[0]), float(p1_xz[1])
    x2, z2 = float(p2_xz[0]), float(p2_xz[1])
    dx, dz = x2 - x1, z2 - z1
    length = math.hypot(dx, dz)
    if length < 0.05:
        return None
    cx, cz = 0.5 * (x1 + x2), 0.5 * (z1 + z2)
    cy = y_bottom + 0.5 * height
    angle_deg = math.degrees(math.atan2(dz, dx))
    return add_box(col, name, (cx, cy, cz), (length, height, thickness), mat_key=mat_key, rot_y_deg=angle_deg)


def add_wall_with_door(col, name: str, p1_xz, p2_xz, y_bottom, height, door_w=2.6, door_h=3.6,
                       door_offset_frac=0.5, thickness=0.8, mat_key="wall"):
    """Build a wall from p1 to p2 with a clean rectangular doorway cut out (left pier, right pier, lintel)."""
    x1, z1 = float(p1_xz[0]), float(p1_xz[1])
    x2, z2 = float(p2_xz[0]), float(p2_xz[1])
    dx, dz = x2 - x1, z2 - z1
    length = math.hypot(dx, dz)
    if length <= door_w + 0.2:
        if height > door_h + 0.1:
            add_wall_segment(col, f"{name}_lintel", p1_xz, p2_xz, y_bottom + door_h, height - door_h, thickness, mat_key)
        return
    ux, uz = dx / length, dz / length
    center_d = max(door_w * 0.5 + 0.1, min(length - door_w * 0.5 - 0.1, length * door_offset_frac))
    d_start = center_d - door_w * 0.5
    d_end = center_d + door_w * 0.5

    p_ds = (x1 + ux * d_start, z1 + uz * d_start)
    p_de = (x1 + ux * d_end, z1 + uz * d_end)

    add_wall_segment(col, f"{name}_L", p1_xz, p_ds, y_bottom, height, thickness, mat_key)
    add_wall_segment(col, f"{name}_R", p_de, p2_xz, y_bottom, height, thickness, mat_key)
    if height > door_h + 0.1:
        add_wall_segment(col, f"{name}_lintel", p_ds, p_de, y_bottom + door_h, height - door_h, thickness, mat_key)


def add_room_shell(col, name: str, x_min, x_max, z_min, z_max, floor_y, ceiling_h,
                   wall_t=0.8, open_sides=(), doors=None, mat_floor="floor", mat_wall="wall", has_roof=True):
    """
    Build a rectangular room with floor, optional roof, and 4 walls (N=+Z, S=-Z, E=+X, W=-X).
    open_sides: tuple of 'N','S','E','W' to leave open.
    doors: dict like {'N': (door_w, door_h, frac), ...}
    """
    doors = doors or {}
    add_floor(col, f"{name}_floor", x_min, x_max, z_min, z_max, floor_y, thickness=0.6, mat_key=mat_floor)
    if has_roof:
        add_floor(col, f"{name}_ceil", x_min, x_max, z_min, z_max, floor_y + ceiling_h + 0.6, thickness=0.6, mat_key=mat_wall)

    sides = {
        "S": ((x_min, z_min), (x_max, z_min)),
        "N": ((x_min, z_max), (x_max, z_max)),
        "W": ((x_min, z_min), (x_min, z_max)),
        "E": ((x_max, z_min), (x_max, z_max)),
    }
    for side, (p1, p2) in sides.items():
        if side in open_sides:
            continue
        if side in doors:
            dw, dh, frac = doors[side]
            add_wall_with_door(col, f"{name}_wall_{side}", p1, p2, floor_y, ceiling_h, dw, dh, frac, wall_t, mat_wall)
        else:
            add_wall_segment(col, f"{name}_wall_{side}", p1, p2, floor_y, ceiling_h, wall_t, mat_wall)


def add_stairs(col, name: str, start_er, end_er, width=3.0, step_h=0.25, mat_key="stairs", add_rails=False):
    """
    Build a solid stepped staircase (as a single clean merged mesh!) from start_er (x1,y1,z1)
    to end_er (x2,y2,z2). Both start and end are walkable top-surface elevations.
    """
    x1, y1, z1 = map(float, start_er)
    x2, y2, z2 = map(float, end_er)
    dx, dy, dz = x2 - x1, y2 - y1, z2 - z1
    horiz = math.hypot(dx, dz)
    if horiz < 0.2:
        return None
    n_steps = max(2, int(round(abs(dy) / step_h)))
    n_steps = min(n_steps, 80)

    ux, uz = dx / horiz, dz / horiz
    rx, rz = -uz, ux
    tread = horiz / n_steps
    riser = dy / n_steps

    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    base_y = min(y1, y2) - 0.5

    for i in range(n_steps):
        s0 = i * tread
        s1 = (i + 1) * tread
        top_y = y1 + (i + 1) * riser if dy >= 0 else y1 + i * riser
        bot_y = max(base_y, top_y - max(0.8, abs(riser) * 2.5))
        cx = x1 + ux * (0.5 * (s0 + s1))
        cz = z1 + uz * (0.5 * (s0 + s1))
        cy = 0.5 * (top_y + bot_y)
        h = max(0.3, top_y - bot_y)

        ang = math.atan2(dz, dx)
        mat_loc = Matrix.Translation(er_to_bl(cx, cy, cz)) @ Matrix.Rotation(ang, 4, 'Z') @ Matrix.Diagonal((tread + 0.04, width, h, 1.0))
        bmesh.ops.create_cube(bm, size=1.0, matrix=mat_loc)

    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    _link_obj(col, obj, mat_key)

    if add_rails:
        for sign, tag in ((-1, "L"), (1, "R")):
            ox = rx * (width * 0.5 + 0.2) * sign
            oz = rz * (width * 0.5 + 0.2) * sign
            add_ramp(col, f"{name}_rail_{tag}",
                     (x1 + ox, y1 + 1.0, z1 + oz),
                     (x2 + ox, y2 + 1.0, z2 + oz),
                     width=0.4, thickness=1.2, mat_key="wall")
    return obj


def add_ramp(col, name: str, start_er, end_er, width=4.0, thickness=0.6, mat_key="stairs"):
    """Build a sloped ramp or bridge whose top surface runs smoothly from start_er to end_er."""
    x1, y1, z1 = map(float, start_er)
    x2, y2, z2 = map(float, end_er)
    dx, dy, dz = x2 - x1, y2 - y1, z2 - z1
    horiz = math.hypot(dx, dz)
    length = math.hypot(horiz, dy)
    if length < 0.1:
        return None
    cx, cy, cz = 0.5 * (x1 + x2), 0.5 * (y1 + y2) - 0.5 * thickness, 0.5 * (z1 + z2)
    yaw = math.atan2(dz, dx)
    pitch = -math.atan2(dy, horiz)

    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((length, width, thickness, 1.0)))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = er_to_bl(cx, cy, cz)
    obj.rotation_euler = (0.0, pitch, yaw)
    return _link_obj(col, obj, mat_key)


def add_cylinder(col, name: str, center_er, radius, height, segments=16, mat_key="wall"):
    """Create a vertical cylinder centered at center_er."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments,
                          radius1=radius, radius2=radius, depth=height)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = er_to_bl(*center_er)
    return _link_obj(col, obj, mat_key)


def add_pitched_roof(col, name: str, center_er, size_x, size_z, ridge_h, axis="Z", mat_key="roof_walk"):
    """Create a triangular prism pitched roof. center_er is the BASE center (eave elevation)."""
    cx, cy, cz = map(float, center_er)
    hx, hz = size_x * 0.5, size_z * 0.5
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    if axis.upper() == "Z":
        v0 = bm.verts.new((-hx, -hz, 0))
        v1 = bm.verts.new(( hx, -hz, 0))
        v2 = bm.verts.new(( hx,  hz, 0))
        v3 = bm.verts.new((-hx,  hz, 0))
        v4 = bm.verts.new((  0, -hz, ridge_h))
        v5 = bm.verts.new((  0,  hz, ridge_h))
        bm.faces.new((v0, v1, v2, v3))
        bm.faces.new((v0, v4, v5, v3))
        bm.faces.new((v1, v2, v5, v4))
        bm.faces.new((v0, v1, v4))
        bm.faces.new((v2, v3, v5))
    else:
        v0 = bm.verts.new((-hx, -hz, 0))
        v1 = bm.verts.new(( hx, -hz, 0))
        v2 = bm.verts.new(( hx,  hz, 0))
        v3 = bm.verts.new((-hx,  hz, 0))
        v4 = bm.verts.new((-hx,   0, ridge_h))
        v5 = bm.verts.new(( hx,   0, ridge_h))
        bm.faces.new((v0, v1, v2, v3))
        bm.faces.new((v0, v1, v5, v4))
        bm.faces.new((v2, v3, v4, v5))
        bm.faces.new((v0, v4, v3))
        bm.faces.new((v1, v2, v5))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = er_to_bl(cx, cy, cz)
    return _link_obj(col, obj, mat_key)


def add_ladder(col, name: str, base_er, height, width=0.9, facing_deg=0.0):
    """Build a visible orange whitebox ladder from base_er upward by height."""
    cx, by, cz = map(float, base_er)
    add_box(col, f"{name}_ladder", (cx, by + height * 0.5, cz), (width, height, 0.25),
            mat_key="interactive", rot_y_deg=facing_deg)


def add_grace_marker(col, name: str, pos_er):
    """Place a glowing golden Site of Grace beacon (pedestal + vertical light pillar)."""
    x, y, z = map(float, pos_er)
    add_cylinder(col, f"Grace_{name}_base", (x, y + 0.25, z), 0.7, 0.5, segments=12, mat_key="grace")
    add_cylinder(col, f"Grace_{name}_beam", (x, y + 2.5, z), 0.15, 4.5, segments=8, mat_key="grace")


def add_battlement_parapet(col, name: str, p1_xz, p2_xz, floor_y, wall_h=1.2, merlon_h=0.9, thickness=0.7):
    """Build a crenellated castle battlement parapet along p1 -> p2."""
    add_wall_segment(col, f"{name}_base", p1_xz, p2_xz, floor_y, wall_h, thickness, mat_key="wall")
    x1, z1 = p1_xz
    x2, z2 = p2_xz
    length = math.hypot(x2 - x1, z2 - z1)
    if length < 2.0:
        return
    ux, uz = (x2 - x1) / length, (z2 - z1) / length
    ang = math.degrees(math.atan2(z2 - z1, x2 - x1))
    n = max(1, int(length // 3.0))
    for i in range(n):
        d = (i + 0.5) * (length / n)
        mx, mz = x1 + ux * d, z1 + uz * d
        add_box(col, f"{name}_m{i}", (mx, floor_y + wall_h + merlon_h * 0.5, mz),
                (1.4, merlon_h, thickness), mat_key="wall", rot_y_deg=ang)


def export_zone(zone_id: str, glb_dir: str, portals_verified=None, runtime_dir: str = None):
    """
    Export current Blender scene:
      - <glb_dir>/<zone_id>.glb (tracked asset under assets/architecture/<series>/)
      - <runtime_dir>/<zone_id>.blend and <zone_id>_manifest.json (temporary artifacts in .runtime/)
    """
    os.makedirs(glb_dir, exist_ok=True)
    rt_dir = runtime_dir or glb_dir
    os.makedirs(rt_dir, exist_ok=True)

    glb_path = os.path.join(glb_dir, f"{zone_id}.glb")
    blend_path = os.path.join(rt_dir, f"{zone_id}.blend")
    manifest_path = os.path.join(rt_dir, f"{zone_id}_manifest.json")

    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format='GLB',
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_materials='EXPORT',
    )

    min_er = [1e9, 1e9, 1e9]
    max_er = [-1e9, -1e9, -1e9]
    obj_count = 0
    tri_count = 0
    for obj in bpy.data.objects:
        if obj.type != 'MESH':
            continue
        obj_count += 1
        tri_count += sum(max(0, len(p.vertices) - 2) for p in obj.data.polygons)
        for corner in obj.bound_box:
            wc = obj.matrix_world @ Vector(corner)
            ex, ey, ez = wc.x, wc.z, wc.y
            min_er[0] = min(min_er[0], ex); max_er[0] = max(max_er[0], ex)
            min_er[1] = min(min_er[1], ey); max_er[1] = max(max_er[1], ey)
            min_er[2] = min(min_er[2], ez); max_er[2] = max(max_er[2], ez)

    manifest = {
        "zone_id": zone_id,
        "glb_path": glb_path,
        "blend_path": blend_path,
        "object_count": obj_count,
        "triangle_count": tri_count,
        "bounds_er_min": [round(v, 2) for v in min_er],
        "bounds_er_max": [round(v, 2) for v in max_er],
        "portals_verified": portals_verified or [],
    }
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
    print(f"[EXPORT OK] {zone_id}: {obj_count} objects, {tri_count} tris, ER bounds {manifest['bounds_er_min']} -> {manifest['bounds_er_max']}")
    return manifest
