"""
Generates high-resolution architectural blueprint & multi-view visual inspection sheets
for Stormveil Castle (m10_00_00_00) directly from the merged Blender 5.3.0 mesh bounds:
  1. Top-Down Master Plan (X vs Z, colored by elevation & architectural role, with all 10 Graces & 17 Portals)
  2. West-East Longitudinal Elevation Cross-Section (Z vs Y, showing full verticality from Crypt Y=22m to Rampart Tower Y=118m)
  3. 3D Isometric Axonometric Whitebox Overview (showing all 10 zones in 3D space)
"""
import json
import os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle
from mpl_toolkits.mplot3d.art3d import Poly3DCollection

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
INTER_DIR = os.path.join(REPO_ROOT, ".runtime", "whitebox", "stormveil")
OUT_DIR = os.path.join(REPO_ROOT, ".runtime", "whitebox", "stormveil")
SPEC_PATH = os.path.join(REPO_ROOT, "levels", "stormveil", "stormveil_master_spec.json")

with open(os.path.join(INTER_DIR, "stormveil_boxes.json")) as f:
    data = json.load(f)
with open(SPEC_PATH) as f:
    spec = json.load(f)

boxes = data["boxes"]
graces = spec["graces"]
portals = spec["shared_portals"]

MAT_COLORS = {
    "WB_floor": "#D6D1C7",
    "WB_wall": "#7A7E85",
    "WB_roof_walk": "#5C768F",
    "WB_roof_deco": "#3D444D",
    "WB_stairs": "#D6A86E",
    "WB_interactive": "#F08424",
    "WB_cliff": "#4D473F",
    "WB_grace": "#FFD13B",
    "WB_boss": "#B8B0A0",
    "WB_wood": "#8C6239",
    "WB_fog": "#C4DDF2",
    "WB_crypt": "#44544E",
}

ZONE_COLORS = {
    "zone_01": "#4E79A7", "zone_02": "#F28E2B", "zone_03": "#E15759", "zone_04": "#76B7B2",
    "zone_05": "#59A14F", "zone_06": "#EDC948", "zone_07": "#B07AA1", "zone_08": "#FF9DA7",
    "zone_09": "#9C755F", "zone_10": "#BAB0AC",
}

# --- Figure 1: Top-Down Master Plan + Longitudinal Elevation Cross-Section ---
fig = plt.figure(figsize=(20, 11), dpi=160, facecolor="#1A1D21")
gs = fig.add_gridspec(1, 2, width_ratios=[1.15, 1.0], wspace=0.14)

ax_top = fig.add_subplot(gs[0, 0], facecolor="#121417")
ax_sec = fig.add_subplot(gs[0, 1], facecolor="#121417")

# Sort boxes by elevation so higher floors draw on top in plan view
boxes_sorted = sorted(boxes, key=lambda b: b["y"][1])
for b in boxes_sorted:
    c = MAT_COLORS.get(b["mat"], "#7A7E85")
    alpha = 0.28 if b["mat"] == "WB_cliff" else (0.75 if b["mat"] in ("WB_floor", "WB_stairs", "WB_boss", "WB_roof_walk") else 0.55)
    x0, x1 = b["x"]
    z0, z1 = b["z"]
    y0, y1 = b["y"]
    ax_top.add_patch(Rectangle((x0, z0), max(0.4, x1 - x0), max(0.4, z1 - z0),
                               facecolor=c, edgecolor="#22252A", linewidth=0.18, alpha=alpha))
    # Section view (South->North Z on horizontal axis, Elevation Y on vertical axis)
    ax_sec.add_patch(Rectangle((z0, y0), max(0.4, z1 - z0), max(0.4, y1 - y0),
                               facecolor=c, edgecolor="#22252A", linewidth=0.15, alpha=alpha * 0.85))

# Plot all 10 Graces
for gid, g in graces.items():
    gx, gy, gz = g["pos"]
    short = g["name"].split("(")[0].strip()
    ax_top.scatter([gx], [gz], c="#FFD13B", s=70, edgecolors="#111111", linewidths=1.0, zorder=20)
    ax_top.annotate(f"{short}\n(Y={gy:.0f}m)", (gx, gz), xytext=(5, 5), textcoords="offset points",
                    color="#FFE89E", fontsize=7.5, fontweight="bold",
                    bbox=dict(boxstyle="round,pad=0.2", fc="#111418", ec="#FFD13B", alpha=0.82, lw=0.6), zorder=21)
    ax_sec.scatter([gz], [gy], c="#FFD13B", s=65, edgecolors="#111111", linewidths=1.0, zorder=20)
    dy_off = -14 if gid == "gateside_chamber" else 6
    ax_sec.annotate(f"{short} ({gy:.0f}m)", (gz, gy), xytext=(4, dy_off), textcoords="offset points",
                    color="#FFE89E", fontsize=7.0, fontweight="bold",
                    bbox=dict(boxstyle="round,pad=0.18", fc="#111418", ec="#FFD13B", alpha=0.82, lw=0.6), zorder=21)

# Plot all shared portals
for pid, pt in portals.items():
    px, py, pz = pt["pos"]
    ax_top.scatter([px], [pz], c="#38BDF8", s=24, marker="D", edgecolors="#0B1220", linewidths=0.6, zorder=19)
    ax_sec.scatter([pz], [py], c="#38BDF8", s=20, marker="D", edgecolors="#0B1220", linewidths=0.6, zorder=19)

ax_top.set_xlim(-305, 60)
ax_top.set_ylim(-55, 460)
ax_top.set_aspect("equal")
ax_top.set_title("Stormveil Castle (m10_00_00_00) — Top-Down Master Plan (X East vs Z North, meters)",
                 color="#F1F5F9", fontsize=12, fontweight="bold", pad=10)
ax_top.set_xlabel("ER X — West (-) to East (+) [m]", color="#CBD5E1", fontsize=9)
ax_top.set_ylabel("ER Z — South (-) to North (+) [m]", color="#CBD5E1", fontsize=9)
ax_top.grid(True, color="#2D333B", linestyle="--", linewidth=0.5, alpha=0.6)
ax_top.tick_params(colors="#94A3B8", labelsize=8)

ax_sec.set_xlim(-55, 460)
ax_sec.set_ylim(-35, 130)
ax_sec.set_title("Longitudinal Elevation Profile (South->North Z vs Elevation Y, meters)",
                 color="#F1F5F9", fontsize=12, fontweight="bold", pad=10)
ax_sec.set_xlabel("ER Z — South (-) to North (+) [m]", color="#CBD5E1", fontsize=9)
ax_sec.set_ylabel("ER Y — Elevation [m]", color="#CBD5E1", fontsize=9)
ax_sec.grid(True, color="#2D333B", linestyle="--", linewidth=0.5, alpha=0.6)
ax_sec.tick_params(colors="#94A3B8", labelsize=8)

fig.suptitle(f"Stormveil Castle Architectural Whitebox — 10 Zones | {data['total_meshes']} Meshes | {data['total_tris']:,} Triangles | Blender 5.3.0 + Godot 4.7.2",
             color="#FFFFFF", fontsize=14, fontweight="bold", y=0.97)

out_bp = os.path.join(OUT_DIR, "stormveil_whitebox_blueprint.png")
fig.savefig(out_bp, dpi=160, bbox_inches="tight", facecolor=fig.get_facecolor())
plt.close(fig)
print("SAVED:", os.path.abspath(out_bp))

# --- Figure 2: 3D Isometric Axonometric Overview (Zone-Color Coded) ---
fig3d = plt.figure(figsize=(14, 10), dpi=150, facecolor="#14171C")
ax3 = fig3d.add_subplot(111, projection="3d", facecolor="#14171C")

# Plot structural boxes (skip tiny merlons < 1.8m to keep 3D plot crisp and fast)
for b in boxes:
    sx = b["x"][1] - b["x"][0]
    sy = b["y"][1] - b["y"][0]
    sz = b["z"][1] - b["z"][0]
    if max(sx, sy, sz) < 2.2:
        continue
    x0, x1 = b["x"]
    y0, y1 = b["y"]
    z0, z1 = b["z"]
    # Plot top face + 4 side faces in (X, Z, Y_up)
    verts = [
        [(x0, z0, y1), (x1, z0, y1), (x1, z1, y1), (x0, z1, y1)],  # top
        [(x0, z0, y0), (x1, z0, y0), (x1, z0, y1), (x0, z0, y1)],  # south
        [(x1, z0, y0), (x1, z1, y0), (x1, z1, y1), (x1, z0, y1)],  # east
        [(x0, z1, y0), (x1, z1, y0), (x1, z1, y1), (x0, z1, y1)],  # north
        [(x0, z0, y0), (x0, z1, y0), (x0, z1, y1), (x0, z0, y1)],  # west
    ]
    col = ZONE_COLORS.get(b["zone"], "#888888")
    alpha = 0.18 if b["mat"] == "WB_cliff" else 0.72
    poly = Poly3DCollection(verts, facecolors=col, edgecolors="#101216", linewidths=0.12, alpha=alpha)
    ax3.add_collection3d(poly)

for gid, g in graces.items():
    gx, gy, gz = g["pos"]
    ax3.scatter([gx], [gz], [gy + 3.0], c="#FFD13B", s=60, edgecolors="#000000", depthshade=False)

ax3.set_xlim(-300, 50)
ax3.set_ylim(-50, 450)
ax3.set_zlim(-25, 130)
ax3.view_init(elev=32, azim=-130)
ax3.set_xlabel("X (East) [m]", color="#CBD5E1")
ax3.set_ylabel("Z (North) [m]", color="#CBD5E1")
ax3.set_zlabel("Y (Elevation) [m]", color="#CBD5E1")
ax3.tick_params(colors="#94A3B8", labelsize=8)
ax3.set_title("Stormveil Castle 3D Axonometric Whitebox (10 Color-Coded SubAgent Zones)",
              color="#FFFFFF", fontsize=13, fontweight="bold", pad=12)

# Legend for 10 zones
handles = [Rectangle((0, 0), 1, 1, fc=ZONE_COLORS[f"zone_{i:02d}"]) for i in range(1, 11)]
labels = [
    "Z01: Tunnel & Margit Bridge", "Z02: Main Gatehouse & West Cliff",
    "Z03: Cliffside Keep (Rusty Key)", "Z04: Rampart Tower & West Wall",
    "Z05: Rooftops & Rogier Chapel", "Z06: Grafted Hall & Cellar",
    "Z07: Main Avenue & Courtyard", "Z08: Liftside & Secluded Cell",
    "Z09: Godrick Arena & Throne", "Z10: Depths Crypt & East Gate"
]
ax3.legend(handles, labels, loc="upper left", facecolor="#1E232B", edgecolor="#3A414E",
           labelcolor="#E2E8F0", fontsize=8, ncol=2)

out_iso = os.path.join(OUT_DIR, "stormveil_whitebox_3d_axonometric.png")
fig3d.savefig(out_iso, dpi=150, bbox_inches="tight", facecolor=fig3d.get_facecolor())
plt.close(fig3d)
print("SAVED:", os.path.abspath(out_iso))
