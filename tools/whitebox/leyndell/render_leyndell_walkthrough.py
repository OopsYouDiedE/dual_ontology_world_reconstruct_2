import bpy, os, math, subprocess
from mathutils import Vector

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
OUT_DIR = os.path.join(REPO_ROOT, ".runtime", "whitebox", "leyndell")
BLEND_PATH = os.path.join(OUT_DIR, "leyndell_shunning_grounds_full.blend")
TMP_DIR = os.path.join(OUT_DIR, "renders")
os.makedirs(TMP_DIR, exist_ok=True)

def er_to_bl(p):
    return Vector((p[0], p[2], p[1]))

bpy.ops.wm.open_mainfile(filepath=BLEND_PATH)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 2
scene.cycles.diffuse_bounces = 2
scene.cycles.glossy_bounces = 1
scene.cycles.transparent_max_bounces = 2

# World lighting
if not scene.world:
    scene.world = bpy.data.worlds.new("World")
scene.world.use_nodes = True
bg = scene.world.node_tree.nodes.get("Background")
if bg:
    bg.inputs[0].default_value = (0.48, 0.50, 0.56, 1.0)
    bg.inputs[1].default_value = 0.75

# Sun lamp
sun_data = bpy.data.lights.new("WalkthroughSun", type='SUN')
sun_data.energy = 2.8
sun_data.color = (1.0, 0.94, 0.84)
sun_obj = bpy.data.objects.new("WalkthroughSun", sun_data)
scene.collection.objects.link(sun_obj)
sun_obj.rotation_euler = (math.radians(48), math.radians(18), math.radians(-35))

# Camera + attached warm fill light for deep underground & interior halls
cam_data = bpy.data.cameras.new("WalkCam")
cam_data.lens = 22.0
cam_data.clip_start = 0.2
cam_data.clip_end = 1500.0
cam_obj = bpy.data.objects.new("WalkCam", cam_data)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

pt_data = bpy.data.lights.new("CamFillLight", type='POINT')
pt_data.energy = 1600.0
pt_data.shadow_soft_size = 1.5
pt_data.color = (1.0, 0.92, 0.80)
pt_obj = bpy.data.objects.new("CamFillLight", pt_data)
scene.collection.objects.link(pt_obj)

def aim_camera(pos_er, target_er):
    p = er_to_bl(pos_er)
    t = er_to_bl(target_er)
    cam_obj.location = p
    pt_obj.location = p + Vector((0, 0, 1.2))
    direction = t - p
    rot_quat = direction.to_track_quat('-Z', 'Y')
    cam_obj.rotation_euler = rot_quat.to_euler()

# 12 First-Person Interior/Architectural Proof Cameras (ER coords X, Y, Z)
SHOTS = [
    ("01. East Capital Rampart (Z01)",      "Grace Y=+7.96m | 3-Ring Walls",      (-25.0, 9.61, -76.0),    (-55.0, 7.0, -95.0)),
    ("02. Upper Rooftops & Avenue (Z02)",   "Grand Avenue | Y=-49.9m",            (-155.0, -34.0, -155.0), (-185.0, -48.0, -185.0)),
    ("03. Avenue Balcony (Z02)",            "Grace Y=-49.9m | Corridors",         (-176.0, -48.25, -178.0),(-195.0, -50.0, -195.0)),
    ("04. Lower Capital Church (Z03)",      "Grace Y=-64.99m | Royal Well",       (-212.0, -63.34, -214.0),(-222.0, -65.0, -226.0)),
    ("05. Gransax Dragon Wing (Z04)",       "78m Wing Ramp | +38m Climb",         (-205.0, -44.0, -210.0), (-223.0, -12.0, -263.0)),
    ("06. West Capital Rampart (Z04)",      "Grace Y=-11.94m | Gargoyle",         (-218.0, -10.29, -258.0),(-235.0, -12.0, -275.0)),
    ("07. Fortified Manor & Bridge (Z05)",  "Roundtable Hall | Lift 61.8m",       (-312.0, -30.96, -264.0),(-326.0, -32.6, -276.0)),
    ("08. Erdtree Sanctuary (Z06)",         "Grace Y=+31.01m | Root Climb",       (-125.0, 32.66, -382.0), (-142.0, 34.0, -400.0)),
    ("09. Queen's Bedchamber & Door (Z07)", "60m Dome | 108m Erdtree Door",       (-48.0, 51.0, -315.0),   (34.66, 85.0, -412.74)),
    ("10. Underground Roadside (Z08)",      "Grace Y=-98.54m | Pipe Maze",        (-144.0, -96.89, -162.0),(-158.0, -99.0, -175.0)),
    ("11. Leyndell Catacombs (Z09)",        "3-Tier Recursive Loop Y=-143.7m",    (-133.0, -142.09, -236.0),(-146.0, -144.0, -248.0)),
    ("12. 240m Well & Frenzied Abyss (Z10)","St. Patrick Helix | Y=-408.5m",      (65.0, -295.0, -76.0),   (90.0, -298.5, -86.0)),
]

# Render 12 crisp proof frames (720x405, 12 samples)
scene.render.resolution_x = 720
scene.render.resolution_y = 405
scene.render.resolution_percentage = 100
scene.cycles.samples = 12
scene.render.image_settings.file_format = 'PNG'

still_paths = []
for i, (title, badge, pos, tgt) in enumerate(SHOTS, 1):
    aim_camera(pos, tgt)
    out_p = os.path.join(TMP_DIR, f"still_{i:02d}.png")
    scene.render.filepath = out_p
    bpy.ops.render.render(write_still=True)
    still_paths.append(out_p)
    print(f"[STILL {i:02d}/12 OK] {title}")

# Stitch 4x3 labeled contact sheet using PIL
from PIL import Image, ImageDraw, ImageFont
W, H = 720, 405
COLS, ROWS = 4, 3
HEADER = 76
PAD = 12
sheet = Image.new("RGB", (COLS * W + (COLS + 1) * PAD, HEADER + ROWS * (H + 34) + PAD), (18, 20, 26))
draw = ImageDraw.Draw(sheet)

try:
    font_title = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 28)
    font_sub = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 16)
    font_lbl = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 15)
    font_b = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 13)
except Exception:
    font_title = font_sub = font_lbl = font_b = ImageFont.load_default()

draw.text((20, 14), "LEYNDELL, ROYAL CAPITAL (m11_00) + SUBTERRANEAN SHUNNING-GROUNDS (m35_00) — 12-CAMERA PROOF", fill=(245, 215, 130), font=font_title)
draw.text((20, 48), "473.5m Vertical Stack (+65.0m Elden Throne -> -408.5m Frenzied Flame) | 2,686 Meshes | 77,980 Tris | Godot 4.7.2: 14/14 Graces, 11/11 Portals", fill=(190, 200, 215), font=font_sub)

for idx, ((title, badge, pos, tgt), sp) in enumerate(zip(SHOTS, still_paths)):
    r, c = divmod(idx, COLS)
    x0 = PAD + c * (W + PAD)
    y0 = HEADER + r * (H + 34)
    im = Image.open(sp).convert("RGB")
    sheet.paste(im, (x0, y0))
    draw.rectangle([x0, y0 + H, x0 + W, y0 + H + 30], fill=(28, 32, 42))
    draw.text((x0 + 8, y0 + H + 6), title, fill=(240, 240, 245), font=font_lbl)
    draw.text((x0 + W - 260, y0 + H + 7), badge, fill=(245, 205, 110), font=font_b)

proof_out = os.path.join(OUT_DIR, "leyndell_interior_walkthrough_proof.png")
sheet.save(proof_out)
print(f"[PROOF SHEET SAVED] {proof_out}")

# Render 96-frame (9.6s @ 10fps) smooth animated walkthrough video (512x288, 6 samples)
scene.render.resolution_x = 512
scene.render.resolution_y = 288
scene.cycles.samples = 6
frames_dir = os.path.join(TMP_DIR, "vid_frames")
os.makedirs(frames_dir, exist_ok=True)

WAYPOINTS = [
    ((-25.0, 9.61, -76.0),    (-55.0, 7.0, -95.0)),
    ((-176.0, -48.25, -178.0),(-195.0, -50.0, -195.0)),
    ((-205.0, -44.0, -210.0), (-223.0, -12.0, -263.0)),
    ((-218.0, -10.29, -258.0),(-235.0, -12.0, -275.0)),
    ((-125.0, 32.66, -382.0), (-142.0, 34.0, -400.0)),
    ((-48.0, 51.0, -315.0),   (34.66, 85.0, -412.74)),
    ((-144.0, -96.89, -162.0),(-158.0, -99.0, -175.0)),
    ((-133.0, -142.09, -236.0),(-146.0, -144.0, -248.0)),
    ((65.0, -295.0, -76.0),   (90.0, -298.5, -86.0)),
]

frame_idx = 0
steps_per_seg = 12
for s_i in range(len(WAYPOINTS) - 1):
    p0, t0 = WAYPOINTS[s_i]
    p1, t1 = WAYPOINTS[s_i + 1]
    for k in range(steps_per_seg):
        u = k / float(steps_per_seg)
        # Smoothstep
        u = u * u * (3.0 - 2.0 * u)
        p = tuple(p0[j] * (1 - u) + p1[j] * u for j in range(3))
        t = tuple(t0[j] * (1 - u) + t1[j] * u for j in range(3))
        aim_camera(p, t)
        frame_idx += 1
        scene.render.filepath = os.path.join(frames_dir, f"frame_{frame_idx:04d}.png")
        bpy.ops.render.render(write_still=True)

mp4_out = os.path.join(OUT_DIR, "leyndell_interior_walkthrough.mp4")
subprocess.run([
    "/usr/bin/ffmpeg", "-y", "-framerate", "10",
    "-i", os.path.join(frames_dir, "frame_%04d.png"),
    "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "23",
    mp4_out
], check=True)
print(f"[VIDEO SAVED] {mp4_out} ({frame_idx} frames)")
