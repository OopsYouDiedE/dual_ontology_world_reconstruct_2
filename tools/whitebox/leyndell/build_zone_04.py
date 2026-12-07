"""
Leyndell, Royal Capital (m11_00_00_00) — Zone 04 Whitebox Builder
Zone: Gransax Petrified Dragon Wing & West Capital Rampart
Coordinate system: Elden Ring meters (X=East, Y=Up, Z=North), mapped via whitebox_kit.py.

Run with:
    $HOME/tools/blender --background --python scripts/build_zone_04.py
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

import whitebox_kit as wb

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))

ZONE_ID = "zone_04"
SPEC_PATH = os.path.join(wb_repo_root(), "levels", "leyndell", "leyndell_master_spec.json")
OUT_DIR = os.path.join(wb_repo_root(), "assets", "architecture", "leyndell")


def add_exact_ramp(col, name: str, start_er, end_er, width=4.0, thickness=0.8, mat_key="stairs"):
    """
    Build a sloped ramp whose TOP walkable surface passes through start_er and end_er
    with zero vertical seam (dy = 0.00m at both endpoints).
    """
    x1, y1, z1 = map(float, start_er)
    x2, y2, z2 = map(float, end_er)
    dx, dy, dz = x2 - x1, y2 - y1, z2 - z1
    horiz = math.hypot(dx, dz)
    length = math.hypot(horiz, dy)
    if length < 0.1 or horiz < 0.05:
        return None

    # Unit upward normal in the vertical plane of the ramp (ER coords)
    nx = -(dy / length) * (dx / horiz)
    ny = horiz / length
    nz = -(dy / length) * (dz / horiz)

    # Shift box center down along normal by thickness/2 so top face lies on start->end
    cx = 0.5 * (x1 + x2) - 0.5 * thickness * nx
    cy = 0.5 * (y1 + y2) - 0.5 * thickness * ny
    cz = 0.5 * (z1 + z2) - 0.5 * thickness * nz

    yaw = math.atan2(dz, dx)
    pitch = -math.atan2(dy, horiz)

    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((length, width, thickness, 1.0)))
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = wb.er_to_bl(cx, cy, cz)
    obj.rotation_euler = (0.0, pitch, yaw)
    return wb._link_obj(col, obj, mat_key)


def add_beam(col, name: str, start_er, end_er, width=1.2, height=1.2, mat_key="cliff"):
    """Create a 3D oriented structural beam/bone/spear shaft centered along start_er -> end_er."""
    x1, y1, z1 = map(float, start_er)
    x2, y2, z2 = map(float, end_er)
    dx, dy, dz = x2 - x1, y2 - y1, z2 - z1
    horiz = math.hypot(dx, dz)
    length = math.hypot(horiz, dy)
    if length < 0.1:
        return None

    cx, cy, cz = 0.5 * (x1 + x2), 0.5 * (y1 + y2), 0.5 * (z1 + z2)
    yaw = math.atan2(dz, dx)
    pitch = -math.atan2(dy, horiz)

    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((length, width, height, 1.0)))
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = wb.er_to_bl(cx, cy, cz)
    obj.rotation_euler = (0.0, pitch, yaw)
    return wb._link_obj(col, obj, mat_key)


def add_portal_arch(col, name: str, center_er, opening_w, opening_h, axis="X",
                    pier_w=1.8, pier_d=1.8, lintel_h=2.2, mat_key="wall"):
    """
    Build a monumental stone gateway framing a portal without obstructing the opening.
    axis='X': archway faces East-West (piers offset along Z).
    axis='Z': archway faces North-South (piers offset along X).
    axis='NE': archway faces NE-SW (45 deg).
    """
    cx, cy, cz = map(float, center_er)
    half_span = 0.5 * opening_w + 0.5 * pier_w
    total_h = opening_h + lintel_h

    if axis == "X":
        wb.add_box(col, f"{name}_pier_S", (cx, cy + 0.5 * total_h, cz - half_span),
                   (pier_d, total_h, pier_w), mat_key=mat_key)
        wb.add_box(col, f"{name}_pier_N", (cx, cy + 0.5 * total_h, cz + half_span),
                   (pier_d, total_h, pier_w), mat_key=mat_key)
        wb.add_box(col, f"{name}_lintel", (cx, cy + opening_h + 0.5 * lintel_h, cz),
                   (pier_d, lintel_h, opening_w + 2.0 * pier_w), mat_key=mat_key)
    elif axis == "Z":
        wb.add_box(col, f"{name}_pier_W", (cx - half_span, cy + 0.5 * total_h, cz),
                   (pier_w, total_h, pier_d), mat_key=mat_key)
        wb.add_box(col, f"{name}_pier_E", (cx + half_span, cy + 0.5 * total_h, cz),
                   (pier_w, total_h, pier_d), mat_key=mat_key)
        wb.add_box(col, f"{name}_lintel", (cx, cy + opening_h + 0.5 * lintel_h, cz),
                   (opening_w + 2.0 * pier_w, lintel_h, pier_d), mat_key=mat_key)
    else:
        # Diagonal pier framing (open sky above for Gransax wing foot)
        ux, uz = -0.7071, 0.7071
        wb.add_box(col, f"{name}_pier_L", (cx + ux * half_span, cy + 0.5 * total_h, cz + uz * half_span),
                   (pier_w, total_h, pier_d), mat_key=mat_key, rot_y_deg=45.0)
        wb.add_box(col, f"{name}_pier_R", (cx - ux * half_span, cy + 0.5 * total_h, cz - uz * half_span),
                   (pier_w, total_h, pier_d), mat_key=mat_key, rot_y_deg=45.0)


def build_gransax_colossal_dragon(col, wing_base, wing_crest, head_pos):
    """
    Build the colossal petrified Ancient Dragon Gransax:
    - Walkable 7.5m wide diagonal wing ramp (+38.06m climb from Avenue Balcony to West Rampart)
    - Sculpted wing finger spars, membrane under-buttresses, and shoulder joint
    - Petrified torso, vertebral spine, arching ribcage, and collapsed capital masonry
    - Dragon skull, jaws, swept horns at head_pos
    - Monumental Bolt of Gransax spear piercing the mid-terrace with walkable spear approach
    """
    bx, by, bz = wing_base
    tx, ty, tz = wing_crest
    hx, hy, hz = head_pos

    # 1. Primary walkable diagonal wing ramp (exact flush top surface, 7.5m wide)
    add_exact_ramp(col, "Gransax_Wing_Walkway_Main", wing_base, wing_crest,
                   width=7.5, thickness=1.4, mat_key="stairs")

    # Subtle stone leading-edge wing-arm bone flanking the eastern side of the walkable spine
    dx, dy, dz = tx - bx, ty - by, tz - bz
    horiz = math.hypot(dx, dz)
    # Right-hand perpendicular vector (pointing East-NE from ascent vector SW)
    rx, rz = -dz / horiz, dx / horiz  # since dx<0, dz<0 -> rx>0, rz<0 (SE/East side)

    # Leading-edge humerus/radius bone ridge along the outer (West-NW) edge, low enough as parapet curb
    curb_offset = -4.25
    add_beam(col, "Gransax_Wing_LeadingArm",
             (bx + rx * curb_offset, by + 0.4, bz + rz * curb_offset),
             (tx + rx * curb_offset, ty + 0.4, tz + rz * curb_offset),
             width=1.3, height=1.6, mat_key="cliff")

    # 5 colossal petrified wing finger spars fanning SE/East from the wing crest/mid-arm down toward torso
    finger_specs = [
        (0.22, 18.0, -7.0, 1.3),
        (0.40, 24.0, -10.5, 1.5),
        (0.58, 26.0, -13.0, 1.5),
        (0.76, 22.0, -14.5, 1.4),
        (0.92, 15.0, -12.0, 1.2),
    ]
    for idx, (t, span, drop_y, thick) in enumerate(finger_specs):
        sx = bx + dx * t + rx * 3.6
        sy = by + dy * t - 0.5
        sz = bz + dz * t + rz * 3.6
        ex = min(-168.0, sx + rx * span)
        ey = sy + drop_y
        ez = max(-282.0, min(-194.0, sz + rz * span))
        add_beam(col, f"Gransax_Wing_Finger_{idx+1}", (sx, sy, sz), (ex, ey, ez),
                 width=thick, height=thick * 1.1, mat_key="cliff")
        # Thin petrified wing membrane plate suspended slightly below walkway level
        mx = 0.5 * (sx + ex)
        my = 0.5 * (sy + ey) - 1.2
        mz = 0.5 * (sz + ez)
        add_beam(col, f"Gransax_Wing_Membrane_{idx+1}",
                 (sx, sy - 1.1, sz), (ex, ey - 1.1, ez),
                 width=5.2, height=0.6, mat_key="roof_deco")

    # Structural under-wing stone/bone piers anchoring the colossal wing to the lower city
    for idx, t in enumerate((0.25, 0.50, 0.75)):
        px = bx + dx * t
        py_top = by + dy * t - 1.4
        pz = bz + dz * t
        pier_bot = -56.0
        pier_h = max(2.0, py_top - pier_bot)
        wb.add_box(col, f"Gransax_Wing_UnderSupport_{idx+1}",
                   (px, pier_bot + 0.5 * pier_h, pz),
                   (4.2, pier_h, 4.2), mat_key="cliff", rot_y_deg=24.0)

    # 2. Petrified Torso, Spine & Arching Ribcage (sprawled SE of wing between X=-206..-176, Z=-242..-212)
    spine_pts = [
        (-204.0, -47.0, -218.0),  # Hindquarters / pelvis
        (-196.0, -40.0, -224.0),  # Lower lumbar
        (-188.0, -32.0, -229.0),  # Mid-thorax
        (-181.0, -25.0, -233.0),  # Upper chest / shoulder
        (hx, hy, hz),             # Neck & skull base (-172, -18, -238)
    ]
    for i in range(len(spine_pts) - 1):
        add_beam(col, f"Gransax_Spine_Seg_{i+1}", spine_pts[i], spine_pts[i + 1],
                 width=6.5 - i * 0.6, height=5.8 - i * 0.5, mat_key="cliff")

    # 7 pairs of monumental petrified ribs arching off the thoracic spine
    for i in range(7):
        frac = i / 6.0
        rx0 = -200.0 + frac * 22.0
        ry0 = -43.0 + frac * 19.0
        rz0 = -221.0 - frac * 13.0
        rib_r = 7.5 + math.sin(frac * math.pi) * 4.5
        # Left rib arch (toward NW / under wing)
        add_beam(col, f"Gransax_Rib_L_{i+1}",
                 (rx0, ry0 + 2.0, rz0),
                 (rx0 - rib_r * 0.65, ry0 - 6.5, rz0 + rib_r * 0.55),
                 width=1.4, height=1.6, mat_key="cliff")
        # Right rib arch (toward SE / inner capital)
        add_beam(col, f"Gransax_Rib_R_{i+1}",
                 (rx0, ry0 + 2.0, rz0),
                 (min(-167.0, rx0 + rib_r * 0.65), ry0 - 7.5, rz0 - rib_r * 0.55),
                 width=1.4, height=1.6, mat_key="cliff")

    # Crushed masonry podium beneath Gransax's chest & neck
    wb.add_box(col, "Gransax_Crushed_Basilica_Base", (-178.0, -39.0, -235.0),
               (18.0, 26.0, 18.0), mat_key="wall", rot_y_deg=18.0)

    # 3. Colossal Petrified Dragon Head, Jaw & Swept Horns at head_pos (-172, -18, -238)
    wb.add_box(col, "Gransax_Skull_Cranium", (hx, hy + 2.0, hz),
               (9.0, 7.5, 11.5), mat_key="cliff", rot_y_deg=-28.0)
    wb.add_box(col, "Gransax_Skull_Snout", (hx + 2.5, hy + 0.5, hz - 6.2),
               (5.2, 4.8, 8.5), mat_key="cliff", rot_y_deg=-28.0)
    wb.add_box(col, "Gransax_Skull_LowerJaw", (hx + 1.8, hy - 3.2, hz - 5.0),
               (4.8, 2.6, 7.5), mat_key="cliff", rot_y_deg=-28.0)
    # Four iconic ancient-dragon swept stone horns
    add_beam(col, "Gransax_Horn_L1", (hx - 2.5, hy + 5.0, hz + 2.0),
             (hx - 10.5, hy + 16.5, hz + 10.5), width=1.6, height=1.6, mat_key="cliff")
    add_beam(col, "Gransax_Horn_R1", (hx + 2.5, hy + 5.0, hz + 2.0),
             (min(-166.0, hx + 6.0), hy + 16.0, hz + 12.0), width=1.6, height=1.6, mat_key="cliff")
    add_beam(col, "Gransax_Horn_L2", (hx - 3.2, hy + 3.0, hz + 3.5),
             (hx - 12.0, hy + 10.0, hz + 14.0), width=1.1, height=1.1, mat_key="cliff")
    add_beam(col, "Gransax_Horn_R2", (hx + 3.2, hy + 3.0, hz + 3.5),
             (min(-166.5, hx + 5.0), hy + 9.5, hz + 15.0), width=1.1, height=1.1, mat_key="cliff")

    # 4. Monumental Bolt of Gransax Spear piercing the terrace & walkable access ledge
    # Side landing branching off the mid-wing (t=0.44 -> around (-207.9, -33.25, -223.3))
    spear_terrace_y = -33.25
    wb.add_floor(col, "Gransax_Spear_Access_Terrace", -207.0, -193.0, -234.0, -222.0,
                 top_y=spear_terrace_y, thickness=1.2, mat_key="floor")
    wb.add_box(col, "Gransax_Spear_Terrace_Pier", (-200.0, -45.5, -228.0),
               (12.0, 23.0, 10.0), mat_key="wall")
    # Monumental golden spear shaft piercing diagonally from terrace up toward sky (+22m)
    spear_bot = (-196.0, -35.5, -231.0)
    spear_top = (-182.0, 21.5, -247.0)
    add_beam(col, "Bolt_of_Gransax_Shaft", spear_bot, spear_top,
             width=1.5, height=1.5, mat_key="interactive")
    # Twin lightning-prong crossguard near the upper third
    add_beam(col, "Bolt_of_Gransax_Crossguard_L", (-187.5, 1.0, -241.0),
             (-193.5, 6.0, -237.5), width=0.9, height=1.1, mat_key="interactive")
    add_beam(col, "Bolt_of_Gransax_Crossguard_R", (-187.5, 1.0, -241.0),
             (-181.5, 6.0, -244.5), width=0.9, height=1.1, mat_key="interactive")
    # Spear tip blade
    add_beam(col, "Bolt_of_Gransax_Tip", (-182.0, 21.5, -247.0),
             (-179.5, 27.5, -250.0), width=2.2, height=0.8, mat_key="grace")


def build_portal_wing_foot(col, pos):
    """P_02_04_gransax_wing_foot at [-196.0, -50.0, -196.0], w=8.0, h=10.0."""
    px, py, pz = pos
    # Flush walkable plaza at exact Y = -50.00
    wb.add_floor(col, "P02_04_WingFoot_Plaza", px - 6.5, px + 6.5, pz - 6.5, pz + 6.5,
                 top_y=py, thickness=1.0, mat_key="floor")
    # Solid masonry sub-foundation
    wb.add_box(col, "P02_04_WingFoot_Foundation", (px, py - 4.5, pz),
               (12.5, 7.0, 12.5), mat_key="wall")
    # Flanking monumental piers leaving 9.5m clear opening (w >= 8.0m, open sky h >= 10.0m)
    add_portal_arch(col, "P02_04_WingFoot_Gateway", (px + 2.5, py, pz + 2.5),
                    opening_w=9.5, opening_h=11.0, axis="NE", pier_w=2.0, pier_d=2.0, lintel_h=2.0)


def build_portal_lower_church_alley(col, pos, wing_foot_pos):
    """
    P_03_04_lower_church_alley at [-220.0, -58.0, -238.0], w=4.5, h=5.5.
    Builds flush courtyard floor at Y=-58.00, unobstructed North archway, and
    a two-flight walkable stone stair climbing from Y=-58.00 up to Y=-50.00 wing foot.
    """
    px, py, pz = pos
    wx, wy, wz = wing_foot_pos

    # Flush walkable arrival landing at exact Y = -58.00
    wb.add_floor(col, "P03_04_Alley_Landing", px - 4.5, px + 4.5, pz - 4.5, pz + 4.5,
                 top_y=py, thickness=0.8, mat_key="floor")
    # Unobstructed portal archway on North side (w=5.2m >= 4.5m, h=6.5m >= 5.5m)
    add_portal_arch(col, "P03_04_Alley_Arch", (px, py, pz + 4.0),
                    opening_w=5.2, opening_h=6.5, axis="Z", pier_w=1.5, pier_d=1.4, lintel_h=1.8)
    # Flanking alley retaining walls on West & South of landing
    wb.add_wall_segment(col, "P03_04_Wall_W", (px - 4.5, pz - 4.5), (px - 4.5, pz + 4.5),
                        py, 8.0, thickness=1.0, mat_key="wall")
    wb.add_wall_segment(col, "P03_04_Wall_S", (px - 4.5, pz - 4.5), (px + 4.5, pz - 4.5),
                        py, 8.0, thickness=1.0, mat_key="wall")

    # Two-flight stone staircase climbing from P_03_04 (Y=-58.0) up to P_02_04 Wing Foot (Y=-50.0)
    mid_y = -54.0
    wb.add_stairs(col, "Underbelly_Stair_Flight1",
                  (px + 2.0, py, pz + 1.5),
                  (-212.0, mid_y, -222.0),
                  width=3.8, step_h=0.25, mat_key="stairs", add_rails=True)
    wb.add_floor(col, "Underbelly_Mid_Landing", -215.5, -208.5, -225.5, -218.5,
                 top_y=mid_y, thickness=0.8, mat_key="floor")
    wb.add_box(col, "Underbelly_Mid_Pier", (-212.0, mid_y - 3.0, -222.0),
               (6.5, 4.5, 6.5), mat_key="wall")
    wb.add_stairs(col, "Underbelly_Stair_Flight2",
                  (-210.5, mid_y, -219.0),
                  (wx - 4.5, wy, wz - 3.5),
                  width=3.8, step_h=0.25, mat_key="stairs", add_rails=True)


def build_west_capital_rampart_and_gargoyle_terrace(col, grace_pos, wing_crest_pos, roots_portal_pos):
    """
    Build the West Capital Rampart bastion (Y=-11.94), Site of Grace marker,
    battlement corridors, Gargoyle overlook terrace, and P_04_06_erdtree_roots_base gateway.
    """
    gx, gy, gz = grace_pos          # (-223.01, -11.94, -263.87)
    rx, ry, rz = roots_portal_pos   # (-210.0, -11.94, -278.0)

    # 1. Main West Capital Rampart Bastion Floor (exact top_y = -11.94)
    # Spans X=-236..-212, Z=-272..-256 (seamlessly meets Gransax wing crest at (-223, -11.94, -258))
    wb.add_floor(col, "WestRampart_Bastion_Floor", -236.0, -212.0, -272.0, -256.0,
                 top_y=gy, thickness=1.2, mat_key="floor")
    # Deep masonry fortress sub-wall supporting bastion down to Lower Capital
    wb.add_box(col, "WestRampart_Bastion_Subwall", (-224.0, -32.0, -264.0),
               (23.0, 38.0, 15.0), mat_key="wall")

    # Site of Grace beacon at exact coordinate (-223.01, -11.94, -263.87)
    wb.add_grace_marker(col, "west_capital_rampart", grace_pos)

    # Battlement parapets on the North overlook (split cleanly around the 7.5m Gransax wing crest at X=-223)
    wb.add_battlement_parapet(col, "WestRampart_Parapet_NW", (-235.5, -256.4), (-227.5, -256.4),
                              gy, wall_h=1.3, merlon_h=0.9, thickness=0.8)
    wb.add_battlement_parapet(col, "WestRampart_Parapet_NE", (-218.5, -256.4), (-212.4, -256.4),
                              gy, wall_h=1.3, merlon_h=0.9, thickness=0.8)
    # East parapet overlooking Gransax torso & skull
    wb.add_battlement_parapet(col, "WestRampart_Parapet_E", (-212.4, -256.4), (-212.4, -270.0),
                              gy, wall_h=1.3, merlon_h=0.9, thickness=0.8)

    # Iconic West Capital Rampart Watchtower & Royal Colonnade framing the Grace
    wb.add_cylinder(col, "WestRampart_Tower_NW", (-235.0, gy + 9.0, -256.5),
                    radius=3.2, height=20.0, segments=16, mat_key="wall")
    wb.add_cylinder(col, "WestRampart_Tower_NW_Spire", (-235.0, gy + 21.5, -256.5),
                    radius=2.2, height=5.0, segments=12, mat_key="roof_deco")
    wb.add_cylinder(col, "WestRampart_Tower_NE", (-212.5, gy + 8.0, -256.5),
                    radius=2.8, height=18.0, segments=16, mat_key="wall")
    # Decorative royal columns flanking the Grace alcove on the South-West wall
    for idx, cx in enumerate((-231.0, -227.0, -219.0, -215.0)):
        wb.add_cylinder(col, f"WestRampart_Col_{idx+1}", (cx, gy + 4.5, -270.5),
                        radius=0.65, height=9.0, segments=12, mat_key="wall")

    # 2. Gargoyle Overlook Terrace & South-East Battlement Corridor (exact top_y = -11.94)
    # Connects Bastion (-223, -11.94, -264) smoothly SE to P_04_06_erdtree_roots_base (-210, -11.94, -278)
    wb.add_floor(col, "Gargoyle_Terrace_Floor", -230.0, -201.0, -284.0, -271.5,
                 top_y=ry, thickness=1.2, mat_key="boss")
    wb.add_box(col, "Gargoyle_Terrace_Subwall", (-215.5, -32.0, -278.0),
               (28.0, 38.0, 12.0), mat_key="wall")

    # Gargoyle plinth & battle overlook balustrade on the West-South side of Gargoyle Terrace
    wb.add_box(col, "Gargoyle_Overlook_Plinth", (-225.5, ry + 0.6, -279.0),
               (3.6, 1.2, 3.6), mat_key="wall")
    wb.add_battlement_parapet(col, "Gargoyle_Parapet_W", (-229.6, -272.0), (-229.6, -283.6),
                              ry, wall_h=1.3, merlon_h=0.9, thickness=0.8)
    wb.add_battlement_parapet(col, "Gargoyle_Parapet_SW", (-229.6, -283.6), (-216.0, -283.6),
                              ry, wall_h=1.3, merlon_h=0.9, thickness=0.8)
    wb.add_battlement_parapet(col, "Gargoyle_Parapet_E", (-201.4, -271.5), (-201.4, -283.6),
                              ry, wall_h=1.3, merlon_h=0.9, thickness=0.8)

    # 3. Portal P_04_06_erdtree_roots_base at [-210.0, -11.94, -278.0], w=7.0, h=9.0
    # Ensure exact flush slab extending past Z=-286 for seamless handoff to Zone 06
    wb.add_floor(col, "P04_06_RootsBase_Slab", rx - 6.0, rx + 6.0, rz - 8.0, rz + 6.0,
                 top_y=ry, thickness=1.2, mat_key="floor")
    # Unobstructed monumental royal archway (w=8.2m >= 7.0m, h=10.5m >= 9.0m) on South threshold
    add_portal_arch(col, "P04_06_RootsBase_Arch", (rx, ry, rz - 5.5),
                    opening_w=8.2, opening_h=10.5, axis="Z", pier_w=2.0, pier_d=2.2, lintel_h=2.5)
    # Framing starter Erdtree Root tendrils flanking the southern portal piers (outside the 8.2m opening!)
    add_beam(col, "Erdtree_Root_Tendril_W", (rx - 5.8, ry - 2.0, rz - 4.0),
             (rx - 7.5, ry + 7.5, rz - 11.0), width=2.2, height=2.2, mat_key="wood")
    add_beam(col, "Erdtree_Root_Tendril_E", (rx + 5.8, ry - 2.0, rz - 4.0),
             (rx + 7.5, ry + 8.5, rz - 11.0), width=2.4, height=2.4, mat_key="wood")


def build_west_manor_descent(col, grace_y, manor_portal_pos):
    """
    Build the westward battlement corridor and two-flight monumental stone descent staircase
    from West Capital Rampart (X=-236, Y=-11.94) down to P_04_05_manor_east_gate (-268.0, -26.0, -266.0).
    """
    mx, my, mz = manor_portal_pos  # (-268.0, -26.0, -266.0)
    mid_y = 0.5 * (grace_y + my)   # -18.97m

    # Flight 1: X=-236.0 -> X=-248.0 (12m run, -7.03m drop -> 30.4 deg comfortable castle stair)
    wb.add_stairs(col, "WestDescent_Stair_Flight1",
                  (-236.0, grace_y, -264.0),
                  (-248.0, mid_y, -264.8),
                  width=6.0, step_h=0.25, mat_key="stairs", add_rails=True)
    # Sub-wall under Flight 1
    wb.add_box(col, "WestDescent_Subwall_1", (-242.0, -35.0, -264.4),
               (12.0, 32.0, 6.2), mat_key="wall")

    # Mid-Terrace Bastion & Guardhouse Overlook (X=-253.0..-247.5, Z=-271.0..-259.0, top_y = -18.97)
    wb.add_floor(col, "WestDescent_MidTerrace", -253.0, -247.5, -271.0, -259.0,
                 top_y=mid_y, thickness=1.0, mat_key="floor")
    wb.add_box(col, "WestDescent_MidTerrace_Subwall", (-250.25, -36.0, -265.0),
               (5.5, 33.0, 11.5), mat_key="wall")
    wb.add_battlement_parapet(col, "WestDescent_Mid_Parapet_N", (-252.8, -259.4), (-247.7, -259.4),
                              mid_y, wall_h=1.3, merlon_h=0.9, thickness=0.7)
    wb.add_battlement_parapet(col, "WestDescent_Mid_Parapet_S", (-252.8, -270.6), (-247.7, -270.6),
                              mid_y, wall_h=1.3, merlon_h=0.9, thickness=0.7)

    # Flight 2: X=-252.5 -> X=-264.5 (12m run, -7.03m drop -> 30.4 deg)
    wb.add_stairs(col, "WestDescent_Stair_Flight2",
                  (-252.5, mid_y, -265.2),
                  (-264.5, my, mz),
                  width=6.0, step_h=0.25, mat_key="stairs", add_rails=True)
    wb.add_box(col, "WestDescent_Subwall_2", (-258.5, -39.0, -265.6),
               (12.0, 26.0, 6.2), mat_key="wall")

    # Portal P_04_05_manor_east_gate Plaza at [-268.0, -26.0, -266.0], w=6.0, h=8.0
    # Exact flush walkable slab at top_y = -26.00
    wb.add_floor(col, "P04_05_ManorGate_Plaza", mx - 6.0, mx + 4.5, mz - 6.0, mz + 6.0,
                 top_y=my, thickness=1.0, mat_key="floor")
    wb.add_box(col, "P04_05_ManorGate_Subwall", (mx - 0.75, my - 13.0, mz),
               (10.0, 24.0, 11.5), mat_key="wall")
    # Unobstructed gateway archway facing West (w=6.8m >= 6.0m, h=9.0m >= 8.0m)
    add_portal_arch(col, "P04_05_ManorGate_Arch", (mx - 3.5, my, mz),
                    opening_w=6.8, opening_h=9.0, axis="X", pier_w=2.0, pier_d=2.2, lintel_h=2.4)
    # Twin gatehouse turrets flanking the Manor East Gate
    wb.add_cylinder(col, "P04_05_GateTower_N", (mx - 3.5, my + 7.0, mz + 5.2),
                    radius=2.1, height=16.0, segments=12, mat_key="wall")
    wb.add_cylinder(col, "P04_05_GateTower_S", (mx - 3.5, my + 7.0, mz - 5.2),
                    radius=2.1, height=16.0, segments=12, mat_key="wall")


def verify_portals(portal_specs):
    """
    Raycast-verify every shared portal assigned to zone_04 directly against the Blender scene:
    - Confirm a walkable floor hit at exact portal elevation (dy == 0.00m within 0.01m)
    - Confirm unobstructed doorway clearance from y+0.25 to y+h-0.25 at portal center
    """
    depsgraph = bpy.context.evaluated_depsgraph_get()
    scene = bpy.context.scene
    verified = []

    for pid, pinfo in portal_specs.items():
        px, py, pz = pinfo["pos"]
        pw, ph = pinfo["w"], pinfo["h"]

        # Raycast straight down from y + 1.5m to find floor top surface
        origin_bl = wb.er_to_bl(px, py + 1.5, pz)
        hit, loc, normal, idx, obj, mat = scene.ray_cast(depsgraph, origin_bl, Vector((0.0, 0.0, -1.0)), distance=5.0)
        if not hit:
            raise RuntimeError(f"Portal {pid} FAILED floor raycast at {pinfo['pos']}!")
        hit_y = loc.z  # Blender Z = ER Y
        dy = round(hit_y - py, 4)
        if abs(dy) > 0.01:
            raise RuntimeError(f"Portal {pid} floor elevation mismatch: expected {py}, got {hit_y} (dy={dy}m) on {obj.name}")

        # Raycast upward from y + 0.2m to verify unobstructed headroom up to y + h - 0.1m
        up_origin_bl = wb.er_to_bl(px, py + 0.2, pz)
        up_hit, up_loc, _, _, up_obj, _ = scene.ray_cast(
            depsgraph, up_origin_bl, Vector((0.0, 0.0, 1.0)), distance=ph - 0.3
        )
        if up_hit:
            raise RuntimeError(
                f"Portal {pid} doorway obstructed at y={up_loc.z:.2f} (need clear up to {py + ph:.2f}) by {up_obj.name}!"
            )

        entry = {
            "id": pid,
            "pos": pinfo["pos"],
            "w": pw,
            "h": ph,
            "floor_hit_y": round(hit_y, 4),
            "dy": dy,
            "floor_obj": obj.name,
            "headroom_clear": True,
        }
        verified.append(entry)
        print(f"[PORTAL OK] {pid}: pos={pinfo['pos']} floor_y={hit_y:.2f} (dy={dy:+.3f}m, obj={obj.name}), headroom {ph}m clear")

    return verified


def main():
    with open(SPEC_PATH, "r") as f:
        spec = json.load(f)

    zone_spec = next(z for z in spec["zones"] if z["id"] == ZONE_ID)
    grace_pos = spec["graces"]["west_capital_rampart"]["pos"]
    dragon_spec = spec["verified_smithbox_landmarks"]["gransax_petrified_dragon"]
    portal_ids = zone_spec["portals"]
    portal_specs = {pid: spec["shared_portals"][pid] for pid in portal_ids}

    col = wb.reset_scene(ZONE_ID)

    # 1. Portal P_02_04 (Gransax wing foot)
    build_portal_wing_foot(col, portal_specs["P_02_04_gransax_wing_foot"]["pos"])

    # 2. Colossal petrified Ancient Dragon Gransax + walkable diagonal wing ramp + Bolt of Gransax
    build_gransax_colossal_dragon(
        col,
        dragon_spec["wing_base_pos"],
        dragon_spec["wing_crest_pos"],
        dragon_spec["head_and_spear_pos"],
    )

    # 3. Portal P_03_04 (Lower Capital Church alley) + underbelly ascent staircase
    build_portal_lower_church_alley(
        col,
        portal_specs["P_03_04_lower_church_alley"]["pos"],
        portal_specs["P_02_04_gransax_wing_foot"]["pos"],
    )

    # 4. West Capital Rampart Grace bastion, battlement corridors, Gargoyle terrace, & P_04_06 (Erdtree Roots base)
    build_west_capital_rampart_and_gargoyle_terrace(
        col,
        grace_pos,
        dragon_spec["wing_crest_pos"],
        portal_specs["P_04_06_erdtree_roots_base"]["pos"],
    )

    # 5. Westward battlement descent terrace & P_04_05 (Fortified Manor East Gate)
    build_west_manor_descent(
        col,
        grace_pos[1],
        portal_specs["P_04_05_manor_east_gate"]["pos"],
    )

    # Update depsgraph and raycast-verify every shared portal before export
    bpy.context.view_layer.update()
    portals_verified = verify_portals(portal_specs)

    wb.export_zone(ZONE_ID, OUT_DIR, portals_verified=portals_verified, runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "leyndell"))


if __name__ == "__main__":
    main()
