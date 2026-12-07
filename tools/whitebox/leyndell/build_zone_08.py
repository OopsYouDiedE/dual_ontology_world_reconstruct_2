"""
Subterranean Shunning-Grounds — Zone 08 Whitebox Builder
("Underground Roadside, Omen Corridors & Multi-Tier Sewer Pipe Maze")

Conforms strictly to leyndell_master_spec.json and whitebox_kit.py.
Coordinate system (Elden Ring meters): X=East, Y=Up, Z=North.
"""
import os
import sys
import json
import math
import bpy
import bmesh
from mathutils import Vector, Matrix

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

import whitebox_kit as wk  # noqa: E402

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


# ---------------------------------------------------------------------------
# Custom architectural primitives for Subterranean Shunning-Grounds
# ---------------------------------------------------------------------------

def add_hollow_pipe(col, name: str, p1_er, p2_er,
                    r_in: float = 2.1, r_out: float = 2.5,
                    segments: int = 20, mat_key: str = "crypt",
                    add_interior_floor: bool = True,
                    add_exterior_catwalk: bool = True):
    """
    Build a true hollow cylindrical sewer pipe from p1_er to p2_er (Elden Ring coords).
    - Inner diameter 4.2m (r_in=2.1m) -> comfortably crawlable / walkable interior.
    - Outer diameter 5.0m (r_out=2.5m) -> walkable exterior pipe top.
    - Optional flat interior walkway strip at bottom of bore & exterior crest strip on top.
    """
    v1 = wk.er_to_bl(*p1_er)
    v2 = wk.er_to_bl(*p2_er)
    axis = v2 - v1
    length = axis.length
    if length < 0.1:
        return None

    direction = axis.normalized()
    up_ref = Vector((0.0, 0.0, 1.0))
    if abs(direction.dot(up_ref)) > 0.99:
        up_ref = Vector((1.0, 0.0, 0.0))
    right = direction.cross(up_ref).normalized()
    local_up = right.cross(direction).normalized()

    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()

    ring_out_0, ring_out_1 = [], []
    ring_in_0, ring_in_1 = [], []

    for i in range(segments):
        theta = (2.0 * math.pi * i) / segments
        radial = right * math.cos(theta) + local_up * math.sin(theta)
        ring_out_0.append(bm.verts.new(v1 + radial * r_out))
        ring_out_1.append(bm.verts.new(v2 + radial * r_out))
        ring_in_0.append(bm.verts.new(v1 + radial * r_in))
        ring_in_1.append(bm.verts.new(v2 + radial * r_in))

    for i in range(segments):
        j = (i + 1) % segments
        # Outer cylindrical wall
        bm.faces.new((ring_out_0[i], ring_out_0[j], ring_out_1[j], ring_out_1[i]))
        # Inner cylindrical wall (reversed winding)
        bm.faces.new((ring_in_0[j], ring_in_0[i], ring_in_1[i], ring_in_1[j]))
        # Start cap annulus
        bm.faces.new((ring_out_0[j], ring_out_0[i], ring_in_0[i], ring_in_0[j]))
        # End cap annulus
        bm.faces.new((ring_out_1[i], ring_out_1[j], ring_in_1[j], ring_in_1[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    wk._link_obj(col, obj, mat_key)

    # Only add horizontal walkable strips for roughly horizontal pipes
    horiz = math.hypot(p2_er[0] - p1_er[0], p2_er[2] - p1_er[2])
    if horiz > abs(p2_er[1] - p1_er[1]) * 2.0:
        if add_interior_floor:
            # Flat interior walkable floor slightly above inner bottom (r_in - 0.15)
            y_off = -(r_in - 0.15)
            wk.add_ramp(
                col, f"{name}_infloor",
                (p1_er[0], p1_er[1] + y_off, p1_er[2]),
                (p2_er[0], p2_er[1] + y_off, p2_er[2]),
                width=1.8, thickness=0.25, mat_key="floor",
            )
        if add_exterior_catwalk:
            # Flat walkable crest strip along the exterior top of the pipe
            y_top = r_out
            wk.add_ramp(
                col, f"{name}_topwalk",
                (p1_er[0], p1_er[1] + y_top, p1_er[2]),
                (p2_er[0], p2_er[1] + y_top, p2_er[2]),
                width=1.6, thickness=0.2, mat_key="roof_walk",
            )
    return obj


def add_iron_bar_gate(col, name: str, center_er, width: float = 2.8, height: float = 3.8,
                      facing_axis: str = "Z", ajar_open: bool = True):
    """
    Build the iconic Subterranean Shunning-Grounds iron-bar shortcut door frame + barred leaves.
    When ajar_open=True, leaves are swung wide open (82 deg) into the flanking recess so the
    doorway remains 100% walkable in whitebox playtests while unmistakably reading as an
    iron-bar shortcut gate. Includes an interactive shortcut lever beside the jamb.
    """
    cx, by, cz = map(float, center_er)
    rot_base = 0.0 if facing_axis.upper() == "Z" else 90.0

    # Stone/iron doorframe jambs + lintel
    jamb_t = 0.32
    half_w = width * 0.5
    rad = math.radians(rot_base)
    ux, uz = math.cos(rad), math.sin(rad)   # along doorway width
    nx, nz = -uz, ux                         # perpendicular (normal)

    for sign, tag in ((-1, "L"), (1, "R")):
        jx = cx + ux * (half_w + jamb_t * 0.5) * sign
        jz = cz + uz * (half_w + jamb_t * 0.5) * sign
        wk.add_box(col, f"{name}_jamb_{tag}", (jx, by + height * 0.5, jz),
                   (jamb_t, height, 0.45), mat_key="wall", rot_y_deg=rot_base)

    wk.add_box(col, f"{name}_lintel", (cx, by + height + 0.2, cz),
               (width + jamb_t * 2.0, 0.4, 0.5), mat_key="wall", rot_y_deg=rot_base)

    # Barred double-leaf iron doors
    leaf_w = width * 0.48
    n_bars = 5
    for sign, tag in ((-1, "L"), (1, "R")):
        hinge_x = cx + ux * half_w * sign
        hinge_z = cz + uz * half_w * sign
        # Swing leaves open by 82 deg into +normal side if ajar_open
        swing_deg = (82.0 * -sign) if ajar_open else 0.0
        leaf_rot = rot_base + swing_deg
        lrad = math.radians(leaf_rot)
        lux, luz = math.cos(lrad), math.sin(lrad)

        # Leaf center is inward from hinge by -sign * leaf_w * 0.5
        dir_in = -sign
        lcx = hinge_x + lux * (dir_in * leaf_w * 0.5)
        lcz = hinge_z + luz * (dir_in * leaf_w * 0.5)

        # Top, middle, bottom horizontal iron crossbars
        for frac, rtag in ((0.06, "bot"), (0.50, "mid"), (0.94, "top")):
            wk.add_box(col, f"{name}_leaf{tag}_{rtag}", (lcx, by + height * frac, lcz),
                       (leaf_w, 0.14, 0.12), mat_key="interactive", rot_y_deg=leaf_rot)

        # Vertical iron bars
        for b in range(n_bars):
            frac = (b + 0.5) / n_bars
            bx = hinge_x + lux * (dir_in * leaf_w * frac)
            bz = hinge_z + luz * (dir_in * leaf_w * frac)
            wk.add_box(col, f"{name}_leaf{tag}_bar{b}", (bx, by + height * 0.5, bz),
                       (0.08, height - 0.16, 0.08), mat_key="interactive", rot_y_deg=leaf_rot)

    # Shortcut lever pedestal just outside the right jamb
    lv_x = cx + ux * (half_w + 0.7) + nx * 0.65
    lv_z = cz + uz * (half_w + 0.7) + nz * 0.65
    wk.add_box(col, f"{name}_lever_base", (lv_x, by + 0.55, lv_z),
               (0.45, 1.1, 0.45), mat_key="interactive", rot_y_deg=rot_base)


def add_floor_grate(col, name: str, center_er, size_x: float, size_z: float,
                    open_hole: bool = True, bar_spacing: float = 0.55):
    """
    Build a sewer floor grate frame; if open_hole=True, leaves a walkable/droppable
    central hatch framed by iron bars on the perimeter.
    """
    cx, top_y, cz = map(float, center_er)
    rim_t = 0.35
    h = 0.25
    cy = top_y - h * 0.5

    # 4 perimeter rim beams
    wk.add_box(col, f"{name}_rim_N", (cx, cy, cz + size_z * 0.5 - rim_t * 0.5), (size_x, h, rim_t), mat_key="interactive")
    wk.add_box(col, f"{name}_rim_S", (cx, cy, cz - size_z * 0.5 + rim_t * 0.5), (size_x, h, rim_t), mat_key="interactive")
    wk.add_box(col, f"{name}_rim_E", (cx + size_x * 0.5 - rim_t * 0.5, cy, cz), (rim_t, h, size_z), mat_key="interactive")
    wk.add_box(col, f"{name}_rim_W", (cx - size_x * 0.5 + rim_t * 0.5, cy, cz), (rim_t, h, size_z), mat_key="interactive")

    if not open_hole:
        n_bars = max(2, int(size_x / bar_spacing))
        for i in range(1, n_bars):
            bx = cx - size_x * 0.5 + i * (size_x / n_bars)
            wk.add_box(col, f"{name}_bar{i}", (bx, cy, cz), (0.08, h * 0.7, size_z - rim_t), mat_key="interactive")


def add_pipe_junction_vault(col, name: str, cx: float, cz: float, pipe_cy: float,
                            half_w: float = 3.2, open_sides=(),
                            r_in: float = 2.1, r_out: float = 2.5,
                            has_floor: bool = True, has_top_pad: bool = True):
    """
    Build a masonry junction chamber where horizontal sewer pipes intersect cleanly.
    - Interior floor at pipe_cy - r_in + 0.15 (flush with pipe interior floor).
    - Top exterior walkway pad at pipe_cy + r_out (flush with exterior pipe tops).
    """
    in_floor_y = pipe_cy - (r_in - 0.15)
    top_pad_y = pipe_cy + r_out
    wall_h = top_pad_y - in_floor_y
    x0, x1 = cx - half_w, cx + half_w
    z0, z1 = cz - half_w, cz + half_w

    if has_floor:
        wk.add_floor(col, f"{name}_infloor", x0, x1, z0, z1, in_floor_y, thickness=0.45, mat_key="floor")
    if has_top_pad:
        wk.add_floor(col, f"{name}_toppad", x0, x1, z0, z1, top_pad_y, thickness=0.35, mat_key="roof_walk")

    sides = {
        "S": ((x0, z0), (x1, z0)),
        "N": ((x0, z1), (x1, z1)),
        "W": ((x0, z0), (x0, z1)),
        "E": ((x1, z0), (x1, z1)),
    }
    for s, (p1, p2) in sides.items():
        if s in open_sides:
            # Leave full pipe mouth open (4.2m wide x 4.0m tall)
            wk.add_wall_with_door(col, f"{name}_wall_{s}", p1, p2,
                                  in_floor_y, wall_h, door_w=4.3, door_h=3.95,
                                  door_offset_frac=0.5, thickness=0.45, mat_key="crypt")
        else:
            wk.add_wall_segment(col, f"{name}_wall_{s}", p1, p2,
                                in_floor_y, wall_h, thickness=0.45, mat_key="crypt")


# ---------------------------------------------------------------------------
# Portal verification helper
# ---------------------------------------------------------------------------

def verify_zone_portals(zone_portals: dict):
    """
    Verify every shared portal assigned to zone_08 has:
      1. A walkable floor mesh directly at (px, pz) with top surface at py (dy = 0.00m).
      2. Unobstructed clearance above the floor slab at the portal center.
    Returns list of verification dicts for the zone manifest.
    """
    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    results = []

    for pid, pinfo in zone_portals.items():
        px, py, pz = map(float, pinfo["pos"])
        pw, ph = float(pinfo["w"]), float(pinfo["h"])

        # Cast downward ray in Blender coords from (px, pz, py + 0.5) to find floor surface
        origin_bl = wk.er_to_bl(px, py + 0.5, pz)
        hit, loc_bl, norm_bl, idx, obj, mat = bpy.context.scene.ray_cast(
            depsgraph, origin_bl, Vector((0.0, 0.0, -1.0)), distance=2.5
        )
        if not hit:
            raise RuntimeError(f"[PORTAL ERROR] {pid}: No walkable floor found at ER ({px}, {py}, {pz})")

        hit_er_y = loc_bl.z  # Blender Z == Elden Ring Y
        dy = hit_er_y - py
        if abs(dy) > 0.01:
            raise RuntimeError(
                f"[PORTAL ERROR] {pid}: Floor elevation mismatch! Expected Y={py:.3f}, got {hit_er_y:.3f} (dy={dy:+.4f}m)"
            )

        # Cast upward ray from (px, py + 0.25, pz) to verify unobstructed doorway headroom >= ph - 0.2
        up_origin_bl = wk.er_to_bl(px, py + 0.25, pz)
        up_hit, up_loc_bl, _, _, up_obj, _ = bpy.context.scene.ray_cast(
            depsgraph, up_origin_bl, Vector((0.0, 0.0, 1.0)), distance=ph - 0.25
        )
        if up_hit:
            raise RuntimeError(
                f"[PORTAL ERROR] {pid}: Headroom obstructed at ER Y={up_loc_bl.z:.2f} by '{up_obj.name}' "
                f"(required clear height {ph:.2f}m from Y={py:.2f})"
            )

        results.append({
            "portal_id": pid,
            "pos_er": [px, py, pz],
            "size_wh": [pw, ph],
            "floor_obj": obj.name,
            "floor_y_er": round(hit_er_y, 4),
            "dy_m": round(dy, 4),
            "headroom_clear": True,
        })
        print(f"[PORTAL OK] {pid} @ ({px}, {py}, {pz}) -> floor='{obj.name}', dy={dy:+.4f}m, headroom>={ph}m CLEAR")

    return results


# ---------------------------------------------------------------------------
# Main Zone 08 Builder
# ---------------------------------------------------------------------------

def build_zone_08():
    spec_path = os.path.join(wb_repo_root(), "levels", "leyndell", "leyndell_master_spec.json")
    with open(spec_path, "r") as f:
        spec = json.load(f)

    zone_spec = next(z for z in spec["zones"] if z["id"] == "zone_08")
    grace_ur = spec["graces"]["underground_roadside"]
    well_anchor = spec["extra_anchor_points"]["shunning_grounds_well_landing"]
    metrics = spec["metrics"]

    zone_portals = {
        pid: spec["shared_portals"][pid]
        for pid in zone_spec["portals"]
    }

    r_in = metrics["sewer_pipe_inner_diameter"] * 0.5   # 2.1m
    r_out = metrics["sewer_pipe_outer_diameter"] * 0.5  # 2.5m

    col = wk.reset_scene("zone_08_shunning_grounds")

    # =========================================================================
    # SECTION 1: ROYAL WELL LANDING CHAMBER & DESCENDING DRAIN TUNNEL
    # Anchor / Portal P_03_08_royal_wellhead_shaft: [-187.5, -83.55, -160.0]
    # =========================================================================
    wx, wy, wz = well_anchor["pos"]  # [-187.5, -83.55, -160.0]

    # Flush walkable cistern floor at exact Y = -83.55 (dy = 0.00m)
    wk.add_floor(col, "WellCistern_floor", -193.5, -181.5, -166.0, -154.0, wy, thickness=0.6, mat_key="floor")

    # Cistern perimeter walls (open doorway East at X = -181.5 -> Descending Tunnel)
    wk.add_wall_segment(col, "WellCistern_wall_W", (-193.5, -166.0), (-193.5, -154.0), wy, 3.55, 0.8, mat_key="wall")
    wk.add_wall_segment(col, "WellCistern_wall_N", (-193.5, -154.0), (-181.5, -154.0), wy, 3.55, 0.8, mat_key="wall")
    wk.add_wall_segment(col, "WellCistern_wall_S", (-193.5, -166.0), (-181.5, -166.0), wy, 3.55, 0.8, mat_key="wall")
    wk.add_wall_with_door(col, "WellCistern_wall_E", (-181.5, -166.0), (-181.5, -154.0),
                          wy, 3.55, door_w=4.2, door_h=3.4, door_offset_frac=0.5, thickness=0.8, mat_key="wall")

    # Hollow masonry well shaft rising from Y=-83.55 to Y=-80.0 (inner diameter 4.6m > 4.0m portal)
    add_hollow_pipe(
        col, "RoyalWell_shaft_collar",
        (wx, wy, wz), (wx, -80.0, wz),
        r_in=2.3, r_out=3.0, segments=16, mat_key="wall",
        add_interior_floor=False, add_exterior_catwalk=False,
    )
    # Well ladder mounted along West interior of shaft (clear of center)
    wk.add_ladder(col, "RoyalWell_entry", (wx - 2.1, wy, wz), height=3.55, width=0.9, facing_deg=90.0)

    # Descending Stone Drain Tunnel: (-181.5, -83.55, -160.0) -> (-154.0, -98.54, -166.331)
    y_ur = grace_ur["pos"][1]   # -98.54
    z_ur = grace_ur["pos"][2]   # -166.331
    y_mid = -91.05

    # Upper tunnel entry landing
    wk.add_room_shell(
        col, "DrainTunnel_upper", -181.5, -177.5, -162.5, -157.5, y_bottom := wy, ceiling_h=3.55,
        wall_t=0.6, open_sides=("W", "E"), mat_floor="floor", mat_wall="crypt", has_roof=True,
    )
    # Flight 1 stairs descending East
    wk.add_stairs(col, "DrainTunnel_stairs_1", (-177.5, wy, -160.0), (-167.5, y_mid, -160.0),
                  width=4.4, step_h=0.25, mat_key="stairs", add_rails=False)
    wk.add_wall_segment(col, "DrainTunnel_s1_N", (-177.5, -157.5), (-167.5, -157.5), y_mid, wy - y_mid + 3.6, 0.6, mat_key="crypt")
    wk.add_wall_segment(col, "DrainTunnel_s1_S", (-177.5, -162.5), (-167.5, -162.5), y_mid, wy - y_mid + 3.6, 0.6, mat_key="crypt")

    # Mid-landing rat cistern (shifts South from Z=-160.0 to Z=-166.331)
    wk.add_room_shell(
        col, "DrainTunnel_mid_cistern", -167.5, -163.5, -169.0, -157.5, y_mid, ceiling_h=5.0,
        wall_t=0.6, open_sides=(),
        doors={"W": (4.4, 4.2, 0.78), "E": (4.4, 4.2, 0.23)},
        mat_floor="floor", mat_wall="crypt", has_roof=True,
    )
    # Flight 2 stairs descending East directly into Underground Roadside Grace chamber
    wk.add_stairs(col, "DrainTunnel_stairs_2", (-163.5, y_mid, z_ur), (-154.0, y_ur, z_ur),
                  width=4.4, step_h=0.25, mat_key="stairs", add_rails=False)
    wk.add_wall_segment(col, "DrainTunnel_s2_N", (-163.5, z_ur + 2.4), (-154.0, z_ur + 2.4), y_ur, y_mid - y_ur + 4.5, 0.6, mat_key="crypt")
    wk.add_wall_segment(col, "DrainTunnel_s2_S", (-163.5, z_ur - 2.4), (-154.0, z_ur - 2.4), y_ur, y_mid - y_ur + 4.5, 0.6, mat_key="crypt")

    # =========================================================================
    # SECTION 2: UNDERGROUND ROADSIDE HUB, GRACE & 3 LOCKED IRON-BAR SHORTCUTS
    # Grace: [-148.974, -98.54, -166.331]
    # =========================================================================
    # Central Grace Hub Chamber (X [-154, -142], Z [-171.2, -161.4], top_y = -98.54)
    wk.add_room_shell(
        col, "UndergroundRoadside_Hub", -154.0, -142.0, -171.2, -161.4, y_ur, ceiling_h=5.6,
        wall_t=0.7,
        open_sides=(),
        doors={
            "W": (4.4, 4.4, 0.50),  # Entry from Well Drain Tunnel
            "N": (3.0, 4.0, 0.50),  # Shortcut Gate #1 -> North Omen Cloister
            "S": (3.0, 4.0, 0.50),  # Shortcut Gate #2 -> South Omen Gallery & Pipe Drop
            "E": (3.2, 4.2, 0.50),  # Shortcut Gate #3 -> Main East Omen Patrol Corridor
        },
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )

    # Site of Grace beacon at exact spec coordinate
    wk.add_grace_marker(col, "underground_roadside", grace_ur["pos"])

    # 3 Iconic Iron-Bar Shortcut Doors (swung open for whitebox navigability + lever pedestals)
    add_iron_bar_gate(col, "ShortcutGate_1_North", (-148.0, y_ur, -161.4), width=2.8, height=3.8, facing_axis="Z", ajar_open=True)
    add_iron_bar_gate(col, "ShortcutGate_2_South", (-148.0, y_ur, -171.2), width=2.8, height=3.8, facing_axis="Z", ajar_open=True)
    add_iron_bar_gate(col, "ShortcutGate_3_East",  (-142.0, y_ur, z_ur),   width=3.0, height=4.0, facing_axis="X", ajar_open=True)

    # Main East Omen Patrol Corridor (X [-142, -112], Z [-170.5, -162.1], top_y = -98.54)
    wk.add_room_shell(
        col, "OmenCorridor_Main", -142.0, -112.0, -170.5, -162.1, y_ur, ceiling_h=5.8,
        wall_t=0.7,
        open_sides=("W", "E"),
        doors={
            "N": (3.2, 4.2, 0.65),  # Cross-passage to North Omen Cloister
            "S": (3.2, 4.2, 0.35),  # Cross-passage to South Omen Gallery
        },
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )
    # Stone buttress piers & Omen jail-cell alcoves along Main Omen Corridor
    for i, px in enumerate((-136.0, -129.0, -122.0, -115.0)):
        wk.add_box(col, f"OmenCorridor_pier_N{i}", (px, y_ur + 2.9, -162.7), (1.0, 5.8, 1.0), mat_key="wall")
        wk.add_box(col, f"OmenCorridor_pier_S{i}", (px, y_ur + 2.9, -169.9), (1.0, 5.8, 1.0), mat_key="wall")

    # North Omen Cloister (X [-154, -112], Z [-161.4, -148.0], top_y = -98.54)
    wk.add_room_shell(
        col, "OmenCloister_North", -154.0, -112.0, -161.4, -148.0, y_ur, ceiling_h=5.6,
        wall_t=0.7,
        open_sides=(),
        doors={
            "S": (3.0, 4.0, 0.143),  # Connects to Shortcut Gate #1 (-148.0)
            "E": (4.0, 4.6, 0.50),   # Connects to East Omen Vestibule
        },
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )
    # Interior arcade columns in North Omen Cloister
    for i, px in enumerate((-144.0, -134.0, -124.0)):
        wk.add_cylinder(col, f"NorthCloister_col_{i}", (px, y_ur + 2.8, -154.7), 0.6, 5.6, segments=12, mat_key="wall")

    # East Omen Vestibule & Descent to Forsaken Depths Wellhead (P_08_10_forsaken_well_upper_entry)
    # Portal P_08_10: [-74.0, -102.0, -158.0], w=5.0, h=6.0
    wk.add_room_shell(
        col, "EastOmen_Vestibule", -112.0, -102.0, -170.5, -152.5, y_ur, ceiling_h=6.2,
        wall_t=0.7,
        open_sides=("W",),
        doors={
            "E": (5.0, 5.2, 0.69),  # Centered near Z=-158.0 -> Forsaken Well descent
            "S": (3.8, 4.4, 0.50),  # Connects down to Upper Pipe Maze East Balcony
        },
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )

    y_well_portal = -102.0
    # Gentle descending staircase East along Z=-158.0: (-102.0, -98.54) -> (-92.0, -102.0)
    wk.add_stairs(col, "ForsakenApproach_stairs", (-102.0, y_ur, -158.0), (-92.0, y_well_portal, -158.0),
                  width=5.4, step_h=0.25, mat_key="stairs", add_rails=False)
    wk.add_wall_segment(col, "ForsakenApproach_wall_N", (-102.0, -155.0), (-92.0, -155.0), y_well_portal, 9.5, 0.7, mat_key="wall")
    wk.add_wall_segment(col, "ForsakenApproach_wall_S", (-102.0, -161.0), (-92.0, -161.0), y_well_portal, 9.5, 0.7, mat_key="wall")

    # Forsaken Depths Wellhead Portal Chamber (X [-92.0, -72.0], Z [-163.0, -153.0], top_y = -102.0)
    # Flush walkable floor at exact Y = -102.0 covering P_08_10 [-74.0, -102.0, -158.0]
    wk.add_floor(col, "ForsakenPortal_floor", -92.0, -72.0, -163.0, -153.0, y_well_portal, thickness=0.6, mat_key="floor")
    wk.add_floor(col, "ForsakenPortal_ceil",  -92.0, -74.0, -163.0, -153.0, y_well_portal + 7.6, thickness=0.6, mat_key="wall")
    wk.add_wall_segment(col, "ForsakenPortal_wall_N", (-92.0, -153.0), (-74.0, -153.0), y_well_portal, 7.0, 0.7, mat_key="wall")
    wk.add_wall_segment(col, "ForsakenPortal_wall_S", (-92.0, -163.0), (-74.0, -163.0), y_well_portal, 7.0, 0.7, mat_key="wall")
    # Portal archway frame at X=-74.0 with 5.6m x 6.5m unobstructed opening (exceeds 5.0m x 6.0m spec)
    wk.add_wall_with_door(col, "ForsakenPortal_arch_E", (-74.0, -163.0), (-74.0, -153.0),
                          y_well_portal, 7.0, door_w=5.6, door_h=6.5, door_offset_frac=0.5, thickness=0.8, mat_key="wall")
    # Iconic shortcut gate just west of the Forsaken Well mouth
    add_iron_bar_gate(col, "ForsakenWell_ShortcutGate", (-84.0, y_well_portal, -158.0),
                      width=3.6, height=4.4, facing_axis="X", ajar_open=True)

    # =========================================================================
    # SECTION 3: SOUTH OMEN GALLERY & FLOOR GRATE DROP INTO SEWER PIPE MAZE
    # =========================================================================
    # South Omen Gallery floor split around the iconic open Floor Grate Drop at (-146.0, -175.0)
    wk.add_floor(col, "SouthGallery_floor_W", -156.0, -148.0, -178.0, -171.2, y_ur, thickness=0.6, mat_key="floor")
    wk.add_floor(col, "SouthGallery_floor_E", -144.0, -126.0, -178.0, -171.2, y_ur, thickness=0.6, mat_key="floor")
    wk.add_floor(col, "SouthGallery_floor_N", -148.0, -144.0, -173.2, -171.2, y_ur, thickness=0.6, mat_key="floor")
    wk.add_floor(col, "SouthGallery_floor_S", -148.0, -144.0, -178.0, -176.8, y_ur, thickness=0.6, mat_key="floor")

    # Iconic open Floor Grate Drop hatch at (-146.0, -98.54, -175.0) dropping onto Upper Pipe Maze
    add_floor_grate(col, "Roadside_FloorGrate_Drop", (-146.0, y_ur, -175.0), size_x=4.0, size_z=3.6, open_hole=True)
    # Ladder down from the floor grate to Upper Pipe Service Balcony (Y=-105.5)
    wk.add_ladder(col, "FloorGrate_descent", (-144.2, -105.5, -175.0), height=y_ur - (-105.5), width=0.9, facing_deg=90.0)

    # Service Staircase from South Omen Gallery East down to Upper Pipe Balcony (Y=-105.5)
    y_upper_top = -105.5   # Exterior top of Tier 1 pipes (pipe_cy = -108.0 + r_out 2.5)
    wk.add_stairs(col, "UpperPipe_EntryStairs", (-128.0, y_ur, -174.5), (-118.0, y_upper_top, -174.5),
                  width=3.6, step_h=0.25, mat_key="stairs", add_rails=True)

    # =========================================================================
    # SECTION 4: MULTI-TIER SEWER PIPE MAZE CAVERN & TIER 1 UPPER PIPES
    # Cavern: X [-168.0, -88.0], Z [-218.0, -174.0], Y [-142.0 .. -92.0]
    # =========================================================================
    y_basin = -142.0
    y_cavern_ceil = -92.0
    cavern_h = y_cavern_ceil - y_basin  # 50.0m

    # Perimeter subterranean masonry walls enclosing the Sewer Pipe Maze Abyss
    wk.add_wall_segment(col, "SewerCavern_wall_W", (-168.0, -218.0), (-168.0, -174.0), y_basin, cavern_h, 1.0, mat_key="crypt")
    wk.add_wall_segment(col, "SewerCavern_wall_E", (-88.0,  -218.0), (-88.0,  -174.0), y_basin, cavern_h, 1.0, mat_key="crypt")
    # North cavern retaining wall below South Omen Gallery
    wk.add_wall_segment(col, "SewerCavern_wall_N", (-168.0, -174.0), (-88.0, -174.0), y_basin, y_ur - y_basin - 0.6, 1.0, mat_key="crypt")
    # South cavern wall at Z=-218.0 with wide unobstructed P_08_09 Culvert Outfall centered on X=-142.0
    # frac = (-142 - (-168)) / 80 = 26 / 80 = 0.325
    wk.add_wall_with_door(
        col, "SewerCavern_wall_S", (-168.0, -218.0), (-88.0, -218.0),
        y_basin, cavern_h, door_w=6.2, door_h=6.8, door_offset_frac=0.325, thickness=1.0, mat_key="crypt",
    )
    # Cavern vaulted ceiling slab (only over Z <= -178 so Floor Grate Drop remains open)
    wk.add_floor(col, "SewerCavern_ceil", -168.0, -88.0, -218.0, -178.0, y_cavern_ceil, thickness=1.0, mat_key="crypt")

    # ---- TIER 1: UPPER SEWER PIPES (center Y = -108.0, interior floor = -109.95, top = -105.5) ----
    y_u = -108.0
    y_u_in = y_u - (r_in - 0.15)  # -109.95

    # Upper Pipe Service Balcony along North wall (connects Floor Grate ladder & Entry Stairs to pipes)
    wk.add_floor(col, "UpperPipe_NorthBalcony", -150.0, -110.0, -179.0, -174.0, y_upper_top, thickness=0.5, mat_key="floor")
    # Wooden catwalk bridge from North Balcony onto Pipe U1 top at X=-142.0 and X=-114.0
    wk.add_floor(col, "UpperPipe_Bridge_W", -144.0, -140.0, -182.0, -179.0, y_upper_top, thickness=0.35, mat_key="wood")
    wk.add_floor(col, "UpperPipe_Bridge_E", -116.0, -112.0, -182.0, -179.0, y_upper_top, thickness=0.35, mat_key="wood")

    # Staircase climbing from Upper Pipe East Balcony (-106.0, -105.5, -176.5) up to East Omen Vestibule (-106.0, -98.54, -170.5)
    wk.add_stairs(col, "UpperPipe_to_EastVestibule_stairs", (-107.0, y_upper_top, -177.5), (-107.0, y_ur, -170.5),
                  width=3.6, step_h=0.25, mat_key="stairs", add_rails=True)

    # Upper Pipe Junction Vaults
    add_pipe_junction_vault(col, "UpperJunc_NW", -142.0, -182.0, y_u, half_w=3.2, open_sides=("W", "E", "S"), r_in=r_in, r_out=r_out)
    add_pipe_junction_vault(col, "UpperJunc_NE", -114.0, -182.0, y_u, half_w=3.2, open_sides=("W", "E", "S"), r_in=r_in, r_out=r_out)
    add_pipe_junction_vault(col, "UpperJunc_MW", -142.0, -196.0, y_u, half_w=3.2, open_sides=("N", "S", "E"), r_in=r_in, r_out=r_out)
    add_pipe_junction_vault(col, "UpperJunc_ME", -114.0, -196.0, y_u, half_w=3.2, open_sides=("N", "S", "W"), r_in=r_in, r_out=r_out)

    # Hollow Upper Sewer Pipe Segments (walkable exterior tops + hollow crawlable interiors)
    # Pipe U1 (East-West Main Upper Culvert along Z=-182.0)
    add_hollow_pipe(col, "Pipe_U1_West", (-166.0, y_u, -182.0), (-145.2, y_u, -182.0), r_in, r_out)
    add_hollow_pipe(col, "Pipe_U1_Mid",  (-138.8, y_u, -182.0), (-117.2, y_u, -182.0), r_in, r_out)
    add_hollow_pipe(col, "Pipe_U1_East", (-110.8, y_u, -182.0), ( -90.0, y_u, -182.0), r_in, r_out)

    # Pipe U2 (North-South West Branch along X=-142.0 -> terminates at Drop Hatch Vault @ Z=-212.0)
    add_hollow_pipe(col, "Pipe_U2_North", (-142.0, y_u, -185.2), (-142.0, y_u, -192.8), r_in, r_out)
    add_hollow_pipe(col, "Pipe_U2_South", (-142.0, y_u, -199.2), (-142.0, y_u, -208.8), r_in, r_out)

    # Pipe U3 (North-South East Branch along X=-114.0)
    add_hollow_pipe(col, "Pipe_U3_North", (-114.0, y_u, -185.2), (-114.0, y_u, -192.8), r_in, r_out)
    add_hollow_pipe(col, "Pipe_U3_South", (-114.0, y_u, -199.2), (-114.0, y_u, -209.0), r_in, r_out)

    # Pipe U4 (East-West Crossover along Z=-196.0 with top-to-interior entry grate in center)
    add_hollow_pipe(col, "Pipe_U4_West", (-138.8, y_u, -196.0), (-130.0, y_u, -196.0), r_in, r_out)
    add_hollow_pipe(col, "Pipe_U4_East", (-126.0, y_u, -196.0), (-117.2, y_u, -196.0), r_in, r_out)
    # Open top-entry hatch chamber at (-128.0, y_u, -196.0) allowing drop from exterior top into hollow interior
    add_pipe_junction_vault(col, "UpperPipe_TopEntryHatch", -128.0, -196.0, y_u, half_w=2.2,
                            open_sides=("W", "E"), r_in=r_in, r_out=r_out, has_floor=True, has_top_pad=False)
    add_floor_grate(col, "UpperPipe_EntryGrate", (-128.0, y_upper_top, -196.0), size_x=4.4, size_z=4.4, open_hole=True)
    wk.add_ladder(col, "UpperPipe_EntryLadder", (-126.0, y_u_in, -196.0), height=y_upper_top - y_u_in, width=0.8, facing_deg=90.0)

    # Upper Drop Hatch Vault directly over P_08_09_pipe_maze_basin_drop: [-142.0, -108.0, -212.0] -> [-142.0, -142.0, -212.0]
    add_pipe_junction_vault(col, "UpperDropHatch_Vault", -142.0, -212.0, y_u, half_w=3.2,
                            open_sides=("N",), r_in=r_in, r_out=r_out, has_floor=False, has_top_pad=False)
    add_floor_grate(col, "PipeMaze_MainDropGrate", (-142.0, y_u_in, -212.0), size_x=5.4, size_z=5.4, open_hole=True)

    # =========================================================================
    # SECTION 5: TIER 2 LOWER SEWER PIPES (center Y = -124.0, in = -125.95, top = -121.5)
    # =========================================================================
    y_l = -124.0
    y_l_in = y_l - (r_in - 0.15)  # -125.95
    y_l_top = y_l + r_out          # -121.5

    # Vertical connector ladder + drop grate shaft at (-114.0, -206.0) from Tier 1 to Tier 2
    wk.add_floor(col, "Tier1_to_Tier2_UpperPad", -117.0, -111.0, -211.0, -208.0, y_u_in, thickness=0.4, mat_key="floor")
    wk.add_ladder(col, "Tier1_to_Tier2_Ladder", (-114.0, y_l_in, -209.5), height=y_u_in - y_l_in, width=0.9, facing_deg=0.0)

    # Lower Pipe Junction Vaults
    add_pipe_junction_vault(col, "LowerJunc_W",  -152.0, -190.0, y_l, half_w=3.2, open_sides=("W", "E", "N", "S"), r_in=r_in, r_out=r_out)
    add_pipe_junction_vault(col, "LowerJunc_E",  -114.0, -190.0, y_l, half_w=3.2, open_sides=("W", "E", "N", "S"), r_in=r_in, r_out=r_out)
    add_pipe_junction_vault(col, "LowerJunc_SW", -152.0, -204.0, y_l, half_w=3.2, open_sides=("N", "E"), r_in=r_in, r_out=r_out)
    add_pipe_junction_vault(col, "LowerJunc_SE", -114.0, -204.0, y_l, half_w=3.2, open_sides=("N", "W", "S"), r_in=r_in, r_out=r_out)

    # Pipe L1 (East-West Lower Main Culvert along Z=-190.0)
    add_hollow_pipe(col, "Pipe_L1_West", (-166.0, y_l, -190.0), (-155.2, y_l, -190.0), r_in, r_out)
    add_hollow_pipe(col, "Pipe_L1_Mid",  (-148.8, y_l, -190.0), (-117.2, y_l, -190.0), r_in, r_out)
    add_hollow_pipe(col, "Pipe_L1_East", (-110.8, y_l, -190.0), ( -90.0, y_l, -190.0), r_in, r_out)

    # Pipe L2 (North-South Lower West Culvert along X=-152.0)
    add_hollow_pipe(col, "Pipe_L2_North", (-152.0, y_l, -176.0), (-152.0, y_l, -186.8), r_in, r_out)
    add_hollow_pipe(col, "Pipe_L2_South", (-152.0, y_l, -193.2), (-152.0, y_l, -200.8), r_in, r_out)

    # Pipe L3 (North-South Lower East Culvert along X=-114.0)
    add_hollow_pipe(col, "Pipe_L3_North", (-114.0, y_l, -178.0), (-114.0, y_l, -186.8), r_in, r_out)
    add_hollow_pipe(col, "Pipe_L3_South", (-114.0, y_l, -193.2), (-114.0, y_l, -200.8), r_in, r_out)

    # Pipe L4 (East-West Lower South Crawl Pipe along Z=-204.0 with open drop grate in center)
    add_hollow_pipe(col, "Pipe_L4_West", (-148.8, y_l, -204.0), (-134.5, y_l, -204.0), r_in, r_out)
    add_hollow_pipe(col, "Pipe_L4_East", (-129.5, y_l, -204.0), (-117.2, y_l, -204.0), r_in, r_out)
    add_pipe_junction_vault(col, "LowerPipe_DropHatch", -132.0, -204.0, y_l, half_w=2.5,
                            open_sides=("W", "E"), r_in=r_in, r_out=r_out, has_floor=False, has_top_pad=True)
    add_floor_grate(col, "LowerPipe_DropGrate", (-132.0, y_l_in, -204.0), size_x=4.6, size_z=4.6, open_hole=True)

    # Safe stepped descent ledges from Lower Pipe (-125.95) down to Flooded Basin (-142.0) (3 drops <= 5.5m)
    wk.add_floor(col, "BasinDescent_Ledge1", -134.0, -129.0, -207.0, -201.5, -131.5, thickness=0.6, mat_key="wood")
    wk.add_floor(col, "BasinDescent_Ledge2", -129.0, -124.0, -207.0, -201.5, -136.8, thickness=0.6, mat_key="wood")
    wk.add_ladder(col, "WestCistern_ReturnLadder", (-162.0, y_basin, -190.0), height=y_u_in - y_basin, width=0.9, facing_deg=90.0)

    # =========================================================================
    # SECTION 6: BASILISK / LOBSTER FLOODED FLOOR & CATACOMBS OUTFALL (Y=-142.0)
    # Portal P_08_09_pipe_maze_basin_drop: [-142.0, -142.0, -212.0], w=5.5, h=6.0
    # =========================================================================
    # Flush walkable Flooded Basin Floor slab at exact Y = -142.0 (dy = 0.00m)
    wk.add_floor(col, "FloodedBasin_floor", -168.0, -88.0, -218.5, -174.0, y_basin, thickness=0.8, mat_key="floor")

    # Structural masonry support piers rising from Flooded Basin (-142.0) to cradle Sewer Pipes
    # (Placed well clear of portal [-142.0, -142.0, -212.0] and culvert path)
    pier_coords = [
        (-158.0, -182.0, y_u - r_out),
        (-128.0, -182.0, y_u - r_out),
        ( -98.0, -182.0, y_u - r_out),
        (-152.0, -196.0, y_l - r_out),
        (-114.0, -196.0, y_l - r_out),
        (-100.0, -204.0, y_l - r_out),
    ]
    for i, (px, pz, top_y) in enumerate(pier_coords):
        h = top_y - y_basin
        wk.add_box(col, f"PipeSupport_Pier_{i}", (px, y_basin + h * 0.5, pz), (2.4, h, 2.4), mat_key="crypt")

    # Flooded Basilisk alcove (West side) & Lobster basin drainage curb details
    wk.add_box(col, "Basilisk_DrainCurb_W", (-158.0, y_basin + 0.35, -204.0), (1.0, 0.7, 16.0), mat_key="crypt")
    wk.add_box(col, "Lobster_DrainCurb_E",  (-104.0, y_basin + 0.35, -198.0), (1.0, 0.7, 22.0), mat_key="crypt")
    # Low rubble plinths in Lobster arena (clear of P_08_09 landing zone around X=-142, Z=-212)
    wk.add_box(col, "LobsterBasin_Rubble_1", (-122.0, y_basin + 0.45, -194.0), (3.5, 0.9, 2.8), mat_key="cliff", rot_y_deg=18.0)
    wk.add_box(col, "LobsterBasin_Rubble_2", (-112.0, y_basin + 0.55, -206.0), (2.8, 1.1, 3.2), mat_key="cliff", rot_y_deg=-25.0)
    wk.add_box(col, "Basilisk_Rubble_3",     (-162.0, y_basin + 0.40, -208.0), (3.0, 0.8, 2.5), mat_key="cliff", rot_y_deg=12.0)

    # Portal P_08_09 Outfall Framing Buttresses (flanking X=-142.0 at Z=-218.0, leaving 6.2m x 6.8m open)
    wk.add_box(col, "CatacombsOutfall_Pier_W", (-145.6, y_basin + 3.5, -218.0), (1.2, 7.0, 1.8), mat_key="wall")
    wk.add_box(col, "CatacombsOutfall_Pier_E", (-138.4, y_basin + 3.5, -218.0), (1.2, 7.0, 1.8), mat_key="wall")

    # =========================================================================
    # VERIFY PORTALS & EXPORT
    # =========================================================================
    portals_verified = verify_zone_portals(zone_portals)
    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "leyndell")
    wk.export_zone("zone_08", out_dir, portals_verified=portals_verified, runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "leyndell"))


if __name__ == "__main__":
    build_zone_08()
