extends RefCounted
class_name WhiteboxRenderSystem
## Test geometry uses the project's daylight, palette and ink, plus measuring grids.
const STYLE := preload("res://framework/rendering/WhiteboxStyle.tres")
const CLAY_SHADER := preload("res://framework/rendering/surfaces/WhiteboxClay.gdshader")

## Semantic whitebox clay roles tuned for high architectural & gameplay readability
## with 1m ruler grid markings (0.5m sub-grid on floors/walls).
const PALETTE := {
	"floor": {
		"roughness": 0.90,
		"specular": 0.18,
		"grid_strength": 0.28,
		"subgrid_strength": 0.10,
		"grid_scale": 1.0,
		"baseboard_ao_strength": 0.0,
		"fresnel_strength": 0.04,
	},
	"wall": {
		"roughness": 0.88,
		"specular": 0.20,
		"grid_strength": 0.22,
		"subgrid_strength": 0.08,
		"grid_scale": 1.0,
		"baseboard_ao_strength": 0.17,
		"fresnel_strength": 0.06,
	},
	"ceiling": {
		"roughness": 0.92,
		"specular": 0.15,
		"grid_strength": 0.14,
		"subgrid_strength": 0.04,
		"grid_scale": 1.0,
		"baseboard_ao_strength": 0.0,
		"fresnel_strength": 0.03,
	},
	"door": {
		"roughness": 0.84,
		"specular": 0.24,
		"grid_strength": 0.12,
		"subgrid_strength": 0.0,
		"grid_scale": 1.0,
		"baseboard_ao_strength": 0.10,
		"fresnel_strength": 0.07,
	},
	"interactable": {
		"roughness": 0.76,
		"specular": 0.30,
		"grid_strength": 0.08,
		"subgrid_strength": 0.0,
		"grid_scale": 1.0,
		"baseboard_ao_strength": 0.0,
		"fresnel_strength": 0.10,
	},
	"prop": {
		"roughness": 0.86,
		"specular": 0.22,
		"grid_strength": 0.10,
		"subgrid_strength": 0.0,
		"grid_scale": 1.0,
		"baseboard_ao_strength": 0.08,
		"fresnel_strength": 0.06,
	},
	"character": {
		"roughness": 0.62,
		"specular": 0.34,
		"grid_strength": 0.0,
		"subgrid_strength": 0.0,
		"grid_scale": 1.0,
		"baseboard_ao_strength": 0.0,
		"fresnel_strength": 0.11,
	},
	"character_joint": {
		"roughness": 0.46,
		"specular": 0.42,
		"grid_strength": 0.0,
		"subgrid_strength": 0.0,
		"grid_scale": 1.0,
		"baseboard_ao_strength": 0.0,
		"fresnel_strength": 0.08,
	},
}

const _PRESERVE_SHADER_TOKENS := [
	"mirror", "portal", "ink", "essence", "water", "glass",
	"beam", "hologram", "gizmo", "sky", "whiteboxclay",
	"tar", "chiral", "strand", "ooze",
]
const _SKIP_SUBTREE_NAMES := ["ManifestDebugGizmos", "ExpeditionInk", "EssenceShift"]

static var _material_cache: Dictionary = {}


## Level folders under `levels/` that always use the unified whitebox system.
## Any formal chapter directory under `levels/` outside these whitebox/sandbox/shared/test
## prefixes retains full production art & `AcademyStage` rendering.
const WHITEBOX_LEVEL_FOLDERS := ["whitebox", "sandbox", "_shared"]
const FORMAL_LEVEL_FOLDERS := ["chapter_1", "chapter_2", "chapter_3", "act_1", "act_2", "act_3", "expedition", "production"]


static func _is_explicit_test_path(path: String) -> bool:
	if path.is_empty():
		return false
	if path.find("/test_") != -1:
		return true
	var parts := path.trim_prefix("res://").split("/")
	if parts.size() >= 2 and parts[0] == "levels":
		var folder := parts[1]
		if folder in WHITEBOX_LEVEL_FOLDERS or folder.begins_with("sandbox") or folder.begins_with("whitebox") or folder.begins_with("test_") or folder.begins_with("_"):
			return true
	return false


static func _is_formal_path(path: String) -> bool:
	if path.is_empty() or _is_explicit_test_path(path):
		return false
	var parts := path.trim_prefix("res://").split("/")
	if parts.is_empty():
		return false
	if parts[0] == "app":
		return true
	return parts.size() >= 2 and parts[0] == "levels"


## Returns true for all non-formal scenes (all `test_*` / `sandbox*` levels and any
## prototype/preview scene outside FORMAL_LEVEL_FOLDERS).
static func is_test_level(node: Node) -> bool:
	var cur: Node = node
	var saw_formal := false
	while cur != null:
		if cur.has_meta("whitebox_mode"):
			return bool(cur.get_meta("whitebox_mode"))
		var sp := cur.scene_file_path
		if not sp.is_empty():
			if _is_explicit_test_path(sp):
				return true
			if _is_formal_path(sp):
				saw_formal = true
		var scr := cur.get_script() as Script
		if scr != null:
			var rp := scr.resource_path
			if _is_explicit_test_path(rp):
				return true
			if _is_formal_path(rp):
				saw_formal = true
		cur = cur.get_parent()
	return not saw_formal


## Returns an already-cached ShaderMaterial for `role` without allocating a new one.
static func get_cached_material(role: String) -> ShaderMaterial:
	var key := role if PALETTE.has(role) else "prop"
	if _material_cache.has(key):
		var cached: Variant = _material_cache[key]
		if cached is ShaderMaterial:
			return cached as ShaderMaterial
	return null


## Cached ShaderMaterial per semantic role (`floor`, `wall`, `ceiling`, `door`, `interactable`, `prop`, `character`).
static func get_material(role: String) -> ShaderMaterial:
	var key := role if PALETTE.has(role) else "prop"
	if _material_cache.has(key):
		var cached: Variant = _material_cache[key]
		if cached is ShaderMaterial:
			return cached as ShaderMaterial
	var cfg: Dictionary = PALETTE[key]
	var mat := ShaderMaterial.new()
	mat.resource_name = "WhiteboxClay_%s" % key
	mat.shader = CLAY_SHADER
	mat.set_shader_parameter("albedo_color", STYLE.surface_color(key))
	mat.set_shader_parameter("sky_tint", STYLE.fill)
	mat.set_shader_parameter("ground_tint", STYLE.stone)
	mat.set_shader_parameter("grid_color", STYLE.iron)
	mat.set_shader_parameter("clay_roughness", float(cfg["roughness"]))
	mat.set_shader_parameter("clay_specular", float(cfg["specular"]))
	mat.set_shader_parameter("grid_strength", float(cfg["grid_strength"]))
	mat.set_shader_parameter("subgrid_strength", float(cfg["subgrid_strength"]))
	mat.set_shader_parameter("grid_scale", float(cfg["grid_scale"]))
	mat.set_shader_parameter("baseboard_ao_strength", float(cfg["baseboard_ao_strength"]))
	mat.set_shader_parameter("fresnel_strength", float(cfg["fresnel_strength"]))
	_material_cache[key] = mat
	return mat


## Own the environment per scene. The sky is immutable and shared.
static func create_environment() -> Environment:
	var env := STYLE.daylight.duplicate() as Environment
	if RenderingServer.get_current_rendering_method() != &"forward_plus":
		env.ssao_enabled = false
		env.sdfgi_enabled = false
		env.volumetric_fog_enabled = false
	return env


## Ensures a balanced Eevee studio key/fill lighting setup without duplicating existing lights.
static func ensure_studio_lights(holder: Node) -> Dictionary:
	var result := {"key": null, "fill": null}
	if holder == null or holder.get_meta("disable_whitebox_studio_lights", false):
		return result
	var has_dir_light := false
	for n in holder.find_children("*", "DirectionalLight3D", true, false):
		var dl := n as DirectionalLight3D
		if dl != null and dl.name != "WhiteboxFillLight" and dl.name != "CompatibilityFillLight":
			has_dir_light = true
			result["key"] = dl
			break
	if not has_dir_light:
		var key_light := DirectionalLight3D.new()
		key_light.name = "WhiteboxKeyLight"
		key_light.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
		key_light.light_color = STYLE.sun
		key_light.light_energy = 0.92
		key_light.shadow_enabled = true
		key_light.shadow_bias = 0.03
		key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		holder.add_child(key_light)
		result["key"] = key_light

	var fill := holder.get_node_or_null("WhiteboxFillLight") as DirectionalLight3D
	if fill == null:
		fill = DirectionalLight3D.new()
		fill.name = "WhiteboxFillLight"
		fill.rotation_degrees = Vector3(-34.0, -142.0, 0.0)
		fill.light_color = STYLE.fill
		fill.light_energy = 0.34
		fill.shadow_enabled = false
		holder.add_child(fill)
	result["fill"] = fill
	return result


## Applies semantic whitebox clay materials to all eligible meshes under `root`,
## preserving transparent, mirror/portal, debug gizmo, and glowing rule indicators.
static func apply_to_scene(root: Node) -> int:
	if root == null:
		return 0
	var applied := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node == null:
			continue
		if node.name in _SKIP_SUBTREE_NAMES or node.get_meta("whitebox_preserve", false):
			continue
		if node is MeshInstance3D:
			applied += _apply_to_mesh(node as MeshInstance3D)
		elif node is CSGShape3D:
			var csg := node as CSGShape3D
			if not _should_preserve_material(csg.material):
				csg.material = get_material(_classify_node(csg))
				applied += 1
		for child in node.get_children():
			stack.append(child)
	return applied


static func _apply_to_mesh(mi: MeshInstance3D) -> int:
	if mi.mesh == null:
		return 0
	var role := _classify_node(mi)
	var clay := get_material(role)
	var changed := 0
	if mi.material_override != null:
		if not _should_preserve_material(mi.material_override):
			mi.material_override = clay
			changed += 1
		return changed
	var surf_count := mi.mesh.get_surface_count()
	for i in range(surf_count):
		var active := mi.get_active_material(i)
		if _should_preserve_material(active):
			continue
		mi.set_surface_override_material(i, clay)
		changed += 1
	return changed


static func _should_preserve_material(mat: Material) -> bool:
	if mat == null:
		return false
	if mat is BaseMaterial3D:
		var bm := mat as BaseMaterial3D
		if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return true
		if bm.emission_enabled and bm.emission_energy_multiplier >= 0.8:
			return true
		if bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			return true
	elif mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		if sm.shader != null:
			var sp := sm.shader.resource_path.to_lower()
			for tok in _PRESERVE_SHADER_TOKENS:
				if sp.contains(tok):
					return true
	return false


static func _classify_node(node: Node) -> String:
	var cur: Node = node
	var depth := 0
	var combined := ""
	while cur != null and depth < 6:
		if cur is CharacterBody3D or cur.is_in_group(&"player") or cur.name == "WhiteboxMannequin":
			return "character"
		if cur.is_in_group(&"interactable") or cur.get_class() == "AcademyInteractable":
			return "interactable"
		if cur.get_script() != null and str((cur.get_script() as Script).resource_path).ends_with("AcademyInteractable.gd"):
			return "interactable"
		combined += " " + cur.name.to_lower()
		cur = cur.get_parent()
		depth += 1

	if combined.contains("ceiling") or combined.contains("roof"):
		return "ceiling"
	if combined.contains("floor") or combined.contains("slab") or combined.contains("ground"):
		return "floor"
	if combined.contains("door") or combined.contains("gate") or combined.contains("sill") or combined.contains("frame"):
		return "door"
	if combined.contains("button") or combined.contains("lever") or combined.contains("switch") or combined.contains("bell") or combined.contains("lamp") or combined.contains("plaque") or combined.contains("key") or combined.contains("coin") or combined.contains("wedge") or combined.contains("dial") or combined.contains("console"):
		return "interactable"
	if combined.contains("wall") or combined.contains("partition") or combined.contains("pillar") or combined.contains("column") or combined.contains("arch") or combined.contains("beam") or combined.contains("room") or combined.contains("corridor") or combined.contains("hall") or combined.contains("zone"):
		return "wall"
	return "prop"
