"""MPFB sidebar panel of the project's character toolkit (Blender extension `mpfb_detective`).

The buttons run the same functions as the detective build, so a human made in the MPFB UI can be
finished by hand:

0. facet sculpt: planar jaw / chin / cheek / nose facets with crisp edges, as one more shape key
   (run it after the MPFB sliders, before baking; it reads MPFB's joint helpers);
1. bake the body (target mix baked, helper geometry removed; MPFB sliders stop working after this);
2. anime eyes rebuilt on the eyelid opening, and layered toon normals for face and hair;
3. suit jacket → long coat with real lapel/collar/cuff/flap/button geometry, and layer-by-layer
   cloth clearance;
4. one click that re-runs the whole detective build.

MPFB itself is not modified on disk: its services are looked up at run time (`mpfb_link`) and the
targeted fixes of `mpfb_patches` (target range past 1.0, continuous macros) are applied once loaded.
"""
from __future__ import annotations

import importlib.util
import json
import shutil
import subprocess
import sys
import tempfile
import traceback
from pathlib import Path

import bpy
import numpy as np
from bpy.props import BoolProperty, FloatProperty, FloatVectorProperty
from mathutils import Vector

from . import anime_eyes as E
from . import headgear as H
from . import meshops as M
from . import anime_face as AF
from . import mpfb_link as L
from . import mpfb_patches as P
from . import sculpt as F
from . import tailoring as T
from . import wardrobe as W

PIPELINE = Path(__file__).resolve().parent.parent  # tools/character_pipeline (extension link resolved)
HEAD_BONES = ("mixamorig:Head", "head", "Head", "DEF-spine.006")
CHIN_KEY, TOP_KEY = "toolkit_chin_z", "toolkit_top_z"


# ---------------------------------------------------------------------------------------------
# MPFB relations and small helpers
# ---------------------------------------------------------------------------------------------
def _objects():
    return L.service("objectservice", "ObjectService")


def find_human(obj):
    """(basemesh, rig) of the MPFB human that `obj` belongs to; (None, None) if none."""
    if obj is None:
        return None, None
    S = _objects()
    base = obj if S.object_is_basemesh(obj) else S.find_object_of_type_amongst_nearest_relatives(obj, "Basemesh")
    rig = S.find_object_of_type_amongst_nearest_relatives(base, "Skeleton") if base else None
    return base, rig


def head_bone(rig):
    for name in HEAD_BONES:
        if rig is not None and name in rig.data.bones:
            return name
    raise RuntimeError("the rig has no head bone (" + ", ".join(HEAD_BONES) + ")")


def world_coords(obj):
    me = obj.data
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    m = np.array(obj.matrix_world)
    return co.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]


def estimate_chin(co, eye_z):
    """Chin height from the mid-sagittal profile; the search window assumes eyes at mid head."""
    top = co[:, 2].max()
    h = 2.0 * (top - eye_z)
    mid = co[np.abs(co[:, 0]) < 0.004]
    neck = mid[(mid[:, 2] > top - 1.33 * h) & (mid[:, 2] < top - 1.16 * h)]
    jaw = mid[(mid[:, 2] > top - 1.37 * h) & (mid[:, 2] < top - 0.51 * h)]
    if len(neck):
        jaw = jaw[jaw[:, 1] < neck[:, 1].min() - 0.025]
    if not len(jaw):
        return float(top - h)
    return float(jaw[:, 2].min())


def _srgb(rgb):
    return tuple(((c / 255 + 0.055) / 1.055) ** 2.4 if c / 255 > 0.04045 else c / 255 / 12.92 for c in rgb)


def _material(name, color, roughness=0.6, image=None, double_sided=False):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    if image is not None:
        tex = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None) or nt.nodes.new("ShaderNodeTexImage")
        tex.image = image
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    mat.diffuse_color = (*color, 1.0)
    mat.use_backface_culling = not double_sided
    return mat


def _fill_slots(obj, mats):
    """Assign materials slot by slot (keeps each face's material index)."""
    for i, mat in enumerate(mats):
        if i < len(obj.data.materials):
            obj.data.materials[i] = mat
        else:
            obj.data.materials.append(mat)


def _paint_eye_textures(folder, iris_rgb):
    """Iris gradient + sclera shadow PNGs via the project painter (system Python with numpy + Pillow).
    Returns {kind: path} or {} when no such Python is available."""
    python = shutil.which("python") or shutil.which("py")
    if python is None:
        return {}
    folder.mkdir(parents=True, exist_ok=True)
    r, g, b = iris_rgb
    jobs = [{"kind": "iris", "out": str(folder / "iris.png"), "size": 512,
             "palette": {"iris_top": [int(r * 0.55), int(g * 0.55), int(b * 0.6)], "iris_mid": [r, g, b],
                         "iris_bot": [min(255, int(r * 1.45)), min(255, int(g * 1.45)), min(255, int(b * 1.45))]}},
            {"kind": "sclera", "out": str(folder / "sclera.png"), "size": 256, "white": [246, 244, 240],
             "shadow": [196, 198, 214], "shadow_from": 0.55, "shadow_span": 0.25}]
    job_file = folder / "eye_jobs.json"
    job_file.write_text(json.dumps(jobs), encoding="utf-8")
    run = subprocess.run([python, "-I", str(PIPELINE / "mpfb_detective" / "paint.py"), str(job_file)],
                         capture_output=True, text=True)
    if run.returncode != 0:
        print("eye painter failed:", run.stderr[-400:])
        return {}
    return {"iris": folder / "iris.png", "sclera": folder / "sclera.png"}


def _texture_folder():
    if bpy.data.filepath:
        return Path(bpy.path.abspath("//textures"))
    return Path(tempfile.gettempdir()) / "mpfb_toolkit_textures"


def _build_module():
    """Fresh import of build_detective_mpfb.py (and its `mpfb_detective` copy) so edits apply."""
    for name in [n for n in sys.modules if n == "mpfb_detective" or n.startswith("mpfb_detective.")]:
        del sys.modules[name]
    spec = importlib.util.spec_from_file_location("build_detective_mpfb", PIPELINE / "build_detective_mpfb.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class _Op(bpy.types.Operator):
    bl_options = {"REGISTER", "UNDO"}

    @classmethod
    def poll(cls, context):
        return context.mode == "OBJECT" and context.active_object is not None

    def human(self, context):
        base, rig = find_human(context.active_object)
        if base is None:
            raise RuntimeError("the active object does not belong to an MPFB human")
        return base, rig

    def execute(self, context):
        try:
            message = self.run(context)
        except Exception as ex:  # noqa: BLE001 - shown to the user in the status bar
            traceback.print_exc()
            self.report({"ERROR"}, str(ex))
            return {"CANCELLED"}
        if message:
            self.report({"INFO"}, message)
        return {"FINISHED"}


# ---------------------------------------------------------------------------------------------
# Operators
# ---------------------------------------------------------------------------------------------
class MPFBDET_OT_anime_face(_Op):
    """Anime face fit on the current MPFB shape: flat cheeks, a high-gonion straight V jaw with a taut
    side-view jaw line, a small sharp nose, a minimal mouth, narrower eyes with shallow sockets, wider
    upper temples and a lower crown; stored as the shape key `detective-anime-face`"""
    bl_idname = "mpfb_detective.anime_face"
    bl_label = "动漫脸型拟合（平脸颊/V 下颌/尖鼻/薄唇）"
    strength: FloatProperty(name="强度", min=0.0, max=2.0, default=AF.DEFAULT_SPEC["strength"])
    gonion_narrow: FloatProperty(name="下颌角收窄", min=0.8, max=1.0, default=AF.DEFAULT_SPEC["jaw"]["gonion_narrow"])
    chin_half: FloatProperty(name="下巴半宽 (m)", min=0.008, max=0.03, default=AF.DEFAULT_SPEC["jaw"]["chin_half"])
    line_z: FloatProperty(name="侧面下颌线终点 (相对嘴角, m)", min=-0.03, max=0.01, default=AF.DEFAULT_SPEC["jaw"]["line_z"])
    chin_lift: FloatProperty(name="下巴上收 (m)", min=0.0, max=0.015, default=AF.DEFAULT_SPEC["proportion"]["chin_lift"])
    mouth_raise: FloatProperty(name="嘴上提 (m)", min=0.0, max=0.006, default=AF.DEFAULT_SPEC["proportion"]["mouth_raise"])

    def run(self, context):
        base, _ = self.human(context)
        if "joint-l-eye" not in base.vertex_groups or "body" not in base.vertex_groups:
            raise RuntimeError("run the anime face fit before 烘焙素体 (it needs MPFB's helper geometry)")
        kb, report = AF.add_anime_face_key(base, {
            "strength": self.strength,
            "proportion": {"chin_lift": self.chin_lift, "mouth_raise": self.mouth_raise},
            "jaw": {"gonion_narrow": self.gonion_narrow, "chin_half": self.chin_half, "line_z": self.line_z}})
        return f"anime face key {kb.name} = {kb.value:.2f}, max {report['max_mm']} mm"


class MPFBDET_OT_facet_sculpt(_Op):
    """Planar facets with crisp edges on the jaw, chin, cheekbones and nose (normal-driven ARAP on the
    current MPFB shape), stored as the shape key `detective-facets`; re-run after changing sliders"""
    bl_idname = "mpfb_detective.facet_sculpt"
    bl_label = "棱面雕刻（下颌/下巴/颧骨/鼻梁）"
    strength: FloatProperty(name="强度", min=0.0, max=2.0, default=F.DEFAULT_SPEC["strength"])
    jaw: FloatProperty(name="下颌与下巴", min=0.0, max=80.0, default=F.DEFAULT_SPEC["regions"]["jaw"]["rho"])
    cheek: FloatProperty(name="颧骨", min=0.0, max=80.0, default=F.DEFAULT_SPEC["regions"]["cheek"]["rho"])
    nose: FloatProperty(name="鼻梁", min=0.0, max=80.0, default=F.DEFAULT_SPEC["regions"]["nose"]["rho"])

    def run(self, context):
        base, _ = self.human(context)
        if "joint-l-eye" not in base.vertex_groups or "body" not in base.vertex_groups:
            raise RuntimeError("run the facet sculpt before 烘焙素体 (it needs MPFB's helper geometry)")
        regions = {k: {**v} for k, v in F.DEFAULT_SPEC["regions"].items()}
        for name in regions:
            regions[name]["rho"] = getattr(self, name)
        kb = F.add_facet_key(base, {"strength": self.strength, "regions": regions})
        return f"facet key {kb.name} = {kb.value:.2f}"


class MPFBDET_OT_prepare_body(_Op):
    """Bake the current target mix into the basemesh and delete MPFB helper geometry
    (needed by the eye and normal tools; MPFB body sliders no longer work afterwards)"""
    bl_idname = "mpfb_detective.prepare_body"
    bl_label = "烘焙素体"

    def run(self, context):
        base, _ = self.human(context)
        prepare_body(base)
        return f"chin {base[CHIN_KEY]:.3f} m, top {base[TOP_KEY]:.3f} m"


def prepare_body(base):
    if base.data.shape_keys is not None:
        L.service("targetservice", "TargetService").bake_targets(base)
    group = base.vertex_groups.get("body")
    if group is not None:
        keep = [v.index for v in base.data.vertices
                if any(g.group == group.index and g.weight >= 0.5 for g in v.groups)]
        if len(keep) < len(base.data.vertices):
            M.keep_vertices(base, keep)
    for mod in list(base.modifiers):
        if mod.type == "MASK" and mod.vertex_group == "body" and not mod.invert_vertex_group:
            base.modifiers.remove(mod)
    co = world_coords(base)
    eyes = _objects().find_object_of_type_amongst_nearest_relatives(base, "Eyes")
    top = float(co[:, 2].max())
    eye_z = float(world_coords(eyes)[:, 2].mean()) if eyes else top - 0.065 * (top - co[:, 2].min())
    base[CHIN_KEY] = estimate_chin(co, eye_z)
    base[TOP_KEY] = top


def _require_baked(base):
    if base.data.shape_keys is not None or CHIN_KEY not in base:
        raise RuntimeError("press 烘焙素体 (bake the body) first")


class MPFBDET_OT_anime_eyes(_Op):
    """Open the eyelid holes and rebuild anime eyes on them: concave white, iris disc, two
    highlights, solid upper lash band with wing, lower lash, double-eyelid crease"""
    bl_idname = "mpfb_detective.anime_eyes"
    bl_label = "二次元眼睛"
    iris_color: FloatVectorProperty(name="虹膜色", subtype="COLOR_GAMMA", size=3, min=0.0, max=1.0,
                                    default=(0.35, 0.31, 0.30))

    def run(self, context):
        base, rig = self.human(context)
        _require_baked(base)
        if rig is None:
            raise RuntimeError("add an MPFB rig first (the eyes follow its head bone)")
        eyes = _objects().find_object_of_type_amongst_nearest_relatives(base, "Eyes")
        if eyes is None:
            raise RuntimeError("add MPFB eyes first (they locate the eyelid opening)")
        split = H.split_eyes(eyes)
        poles = {side: H.iris_frame(obj)["pole"] for side, obj in split.items()}
        removed = E.open_sockets(base, split.values())
        for obj in split.values():
            bpy.data.objects.remove(obj, do_unlink=True)
        prefix = base.name.split(".")[0]
        built, lashes, frames = E.build(base, rig, poles, base[CHIN_KEY], E.DEFAULT_SPEC, prefix=prefix,
                                        head_bone=head_bone(rig))
        rgb = tuple(int(round(c * 255)) for c in self.iris_color)
        tex = _paint_eye_textures(_texture_folder() / prefix, rgb)
        image = {k: bpy.data.images.load(str(p), check_existing=False) for k, p in tex.items()}
        eye_mats = [_material(f"{prefix}_Sclera_Eye", _srgb((246, 244, 240)), 0.3, image.get("sclera")),
                    _material(f"{prefix}_Iris_Eye", _srgb(rgb), 0.15, image.get("iris")),
                    _material(f"{prefix}_Highlight_Eye", (1.0, 1.0, 1.0), 0.1)]
        for obj in built.values():
            _fill_slots(obj, eye_mats)
        _fill_slots(lashes, [_material(f"{prefix}_Lash", _srgb((14, 14, 18)), 0.8, double_sided=True),
                             _material(f"{prefix}_Crease", _srgb((140, 96, 90)), 0.8)])
        size = ", ".join(f"{s} {f['width'] * 1000:.0f}x{f['height'] * 1000:.0f} mm" for s, f in frames.items())
        return f"eyes rebuilt ({removed} socket faces opened; opening {size})"


class MPFBDET_OT_toon_normals(_Op):
    """Layered toon normals: a head ellipsoid sets the cel terminator, the face's own relief
    (nose side, lips, brow ridge) is layered back; selected hair meshes are smoothed toward it"""
    bl_idname = "mpfb_detective.toon_normals"
    bl_label = "卡通法线（脸＋选中头发）"
    face_mix: FloatProperty(name="脸部混合", min=0.0, max=1.0, default=E.TOON_DEFAULT["face_mix"])
    face_detail: FloatProperty(name="细节保留", min=0.0, max=2.0, default=E.TOON_DEFAULT["face_detail"])
    hair_mix: FloatProperty(name="头发混合", min=0.0, max=1.0, default=E.TOON_DEFAULT["hair_mix"])

    def run(self, context):
        base, _ = self.human(context)
        _require_baked(base)
        hair = [o for o in context.selected_objects if o.type == "MESH" and o is not base]
        E.apply_head_toon_normals(base, hair, base[CHIN_KEY], base[TOP_KEY],
                                  {"face_mix": self.face_mix, "face_detail": self.face_detail,
                                   "hair_mix": self.hair_mix})
        return f"toon normals on {base.name} + {len(hair)} hair mesh(es)"


class MPFBDET_OT_tailor_coat(_Op):
    """MPFB male_elegantsuit01 (active) → long open coat with modelled lapels, collar, turned
    cuffs, flap pockets and buttons (detective SPEC from build_detective_mpfb.py)"""
    bl_idname = "mpfb_detective.tailor_coat"
    bl_label = "西装→长大衣（实体翻领/领子/袖口/袋盖）"
    thicken: BoolProperty(name="加厚", default=True)

    def run(self, context):
        suit = context.active_object
        if suit.type != "MESH" or "elegantsuit" not in suit.name.lower():
            raise RuntimeError("make the MPFB male_elegantsuit01 clothes object active")
        _, rig = self.human(context)
        if rig is None or "mixamorig:Hips" not in rig.data.bones:
            raise RuntimeError("the coat cut needs the MPFB 'mixamo' rig")
        base, _ = find_human(suit)
        spec = scaled_spec(_build_module(), base)
        for mod in list(suit.modifiers):
            if mod.type == "MASK":
                suit.modifiers.remove(mod)
        coat = W.build_coat(suit, rig, spec, front_cut=lambda c: T.cut_lapel_v(c, spec, W._is_suit_front_panel))
        trims = [*T.build_lapels(coat, rig, spec), T.build_collar(coat, rig, spec), *T.build_cuffs(coat, rig, spec),
                 *T.build_flaps(coat, rig, spec),
                 T.build_buttons(coat, rig, spec["coat_buttons"], spec["coat_button_radius"], "CoatButtons",
                                 material_index=2)]
        trims = [t for t in trims if t is not None]
        if self.thicken:
            mod = coat.modifiers.new("Thickness", "SOLIDIFY")
            mod.thickness, mod.offset, mod.use_rim, mod.use_even_offset = spec["coat_thickness"], -1.0, True, False
        suit.hide_set(True)
        suit.hide_render = True
        return f"{coat.name} + {len(trims)} trim parts"


def body_extent(base):
    """(sole z, top z) of the body without helper geometry (baked or live MPFB basemesh)."""
    if TOP_KEY in base and base.data.shape_keys is None:
        co = world_coords(base)
    else:
        ev = base.evaluated_get(bpy.context.evaluated_depsgraph_get())
        co = np.array([tuple(ev.matrix_world @ v.co) for v in ev.data.vertices])
    return float(co[:, 2].min()), float(co[:, 2].max())


def scaled_spec(build, base):
    """The detective SPEC with every height (`*_z`, button z) rescaled sole-to-top to this human."""
    recipe = build.ASSET_DIR / f"{build.HERO_ID}.recipe.json"
    ref = json.loads(recipe.read_text(encoding="utf-8"))["measurements"] if recipe.exists() else         {"sole": build.BOOT_SOLE_M, "top": build.BOOT_SOLE_M + build.TARGET_HEIGHT_M}
    sole, top = body_extent(base)
    k = (top - sole) / (ref["top"] - ref["sole"])

    def z(v):
        return sole + (v - ref["sole"]) * k

    spec = {key: z(v) if key.endswith("_z") else v for key, v in build.SPEC.items()}
    spec["coat_buttons"] = [(x, z(h)) for x, h in build.SPEC["coat_buttons"]]
    return spec


class MPFBDET_OT_push_layers(_Op):
    """Active = outer garment, other selected = inner layers (body included). Pushes the outer
    garment out of each inner layer, innermost first, then out of multi-shell parts (cuffs)"""
    bl_idname = "mpfb_detective.push_layers"
    bl_label = "分层避穿（活动=外层）"
    clearance: FloatProperty(name="间隙 (m)", min=0.0, max=0.03, default=0.008, precision=4)

    def run(self, context):
        outer = context.active_object
        inner = [o for o in context.selected_objects if o.type == "MESH" and o is not outer]
        if not inner:
            raise RuntimeError("select the inner layers too (active = outer garment)")
        base, _ = find_human(outer)
        ref = base if base in inner else inner[0]
        bvh = M.world_bvh([ref])

        def depth(obj):  # mean distance of a layer from the innermost reference
            co = world_coords(obj)[:: max(1, len(obj.data.vertices) // 500)]
            return float(np.mean([(bvh.find_nearest(Vector(p))[0] - Vector(p)).length for p in co]))

        ordered = sorted(inner, key=lambda o: 0.0 if o is ref else depth(o), reverse=True)  # outer → inner
        M.push_outside(outer, ordered, self.clearance)
        shells = [o for o in ordered if o is not base]
        moved = M.push_out_of_shells(outer, shells, self.clearance * 0.75) if shells else 0
        return f"{outer.name} pushed over {len(ordered)} layer(s); {moved} verts lifted off inner shells"


class MPFBDET_OT_build_detective(bpy.types.Operator):
    """Clear the scene and run the full detective build (MPFB human, rig, wardrobe, anime eyes,
    glasses, textures; the head stays bald); optionally export the GLB + recipe to assets/characters/heroes"""
    bl_idname = "mpfb_detective.build_detective"
    bl_label = "一键构建侦探（清空场景）"
    bl_options = {"REGISTER"}
    export: BoolProperty(name="导出 GLB 与配方", default=False)
    renders: BoolProperty(name="渲染审查图", default=False)

    def invoke(self, context, event):
        return context.window_manager.invoke_props_dialog(self)

    def execute(self, context):
        try:
            build = _build_module()
            build.RUNTIME.mkdir(parents=True, exist_ok=True)
            build.clear_scene()
            build.build_full(export=self.export, renders=self.renders, save_blend=False)
        except Exception as ex:  # noqa: BLE001
            self.report({"ERROR"}, str(ex))
            return {"CANCELLED"}
        self.report({"INFO"}, "detective built" + (" and exported" if self.export else ""))
        return {"FINISHED"}


# ---------------------------------------------------------------------------------------------
# Panel
# ---------------------------------------------------------------------------------------------
class MPFBDET_PT_toolkit(bpy.types.Panel):
    bl_label = "角色工具包（项目）"
    bl_idname = "MPFBDET_PT_toolkit"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "MPFB"

    def draw(self, context):
        layout = self.layout
        try:
            base, rig = find_human(context.active_object)
        except Exception:  # noqa: BLE001 - MPFB missing: show the hint, keep the panel drawable
            base, rig = None, None
            layout.label(text="未找到 MPFB 2 扩展", icon="ERROR")
        if base is not None:
            state = "已烘焙" if CHIN_KEY in base and base.data.shape_keys is None else "未烘焙"
            layout.label(text=f"{base.name}（{state}，骨架：{rig.name if rig else '无'}）", icon="ARMATURE_DATA")
        else:
            layout.label(text="选中一个 MPFB 人物的任一部件", icon="INFO")
        col = layout.column(align=True)
        col.label(text="素体")
        col.operator(MPFBDET_OT_anime_face.bl_idname, icon="USER")
        col.operator(MPFBDET_OT_facet_sculpt.bl_idname, icon="SCULPTMODE_HLT")
        col.operator(MPFBDET_OT_prepare_body.bl_idname, icon="SHAPEKEY_DATA")
        col.separator()
        col.label(text="头部")
        col.operator(MPFBDET_OT_anime_eyes.bl_idname, icon="HIDE_OFF")
        col.operator(MPFBDET_OT_toon_normals.bl_idname, icon="NORMALS_VERTEX_FACE")
        col.separator()
        col.label(text="服装")
        col.operator(MPFBDET_OT_tailor_coat.bl_idname, icon="MOD_CLOTH")
        col.operator(MPFBDET_OT_push_layers.bl_idname, icon="MOD_SHRINKWRAP")
        layout.separator()
        layout.operator(MPFBDET_OT_build_detective.bl_idname, icon="PLAY")


CLASSES = (MPFBDET_OT_anime_face, MPFBDET_OT_facet_sculpt, MPFBDET_OT_prepare_body, MPFBDET_OT_anime_eyes, MPFBDET_OT_toon_normals, MPFBDET_OT_tailor_coat,
           MPFBDET_OT_push_layers, MPFBDET_OT_build_detective, MPFBDET_PT_toolkit)


def _apply_mpfb_patches():
    """Timer: patch MPFB's TargetService once MPFB is loaded (it may register after this extension)."""
    try:
        P.apply_all(L.service("targetservice", "TargetService"))
    except Exception:  # noqa: BLE001 - MPFB not there (yet): try again later, give up after a while
        _apply_mpfb_patches.tries = getattr(_apply_mpfb_patches, "tries", 0) + 1
        return 2.0 if _apply_mpfb_patches.tries < 30 else None
    return None


def register():
    MPFBDET_PT_toolkit.bl_category = L.ui_category()
    for cls in CLASSES:
        bpy.utils.register_class(cls)
    bpy.app.timers.register(_apply_mpfb_patches, first_interval=1.0, persistent=True)


def unregister():
    for cls in reversed(CLASSES):
        bpy.utils.unregister_class(cls)
