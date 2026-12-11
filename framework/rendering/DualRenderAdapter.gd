class_name DualRenderAdapter
extends RefCounted
## Dual-backend rendering adapter for Godot 4.7 (forward_plus vs gl_compatibility).
## Provides:
## - Backend detection (forward_plus / gl_compatibility)
## - Mood-aware Environment configuration (SDFGI/SSAO/Glow/AgX vs adjustment fallback)
## - Automatic 2-tone cel + inverted-hull outline material conversion for character rigs
## - Backend-agnostic 2D CinemaOverlay (Vignette + smooth animated Letterbox)

const CEL_ACTOR_SHADER: Shader = preload("res://framework/rendering/actors/StylizedCelActor.gdshader")
const OUTLINE_SHADER: Shader = preload("res://framework/rendering/actors/StylizedOutline.gdshader")

const VIGNETTE_SHADER_CODE := """shader_type canvas_item;
uniform vec4 vignette_color : source_color = vec4(0.02, 0.02, 0.05, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.38;
uniform float softness : hint_range(0.05, 1.0) = 0.48;

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float dist = length(centered * vec2(1.0, 0.85));
	float vig = smoothstep(1.0 - softness, 1.35, dist);
	COLOR = vec4(vignette_color.rgb, clamp(vig * intensity, 0.0, 1.0));
}
"""

const MOOD_PRESETS := {
	"default": {
		"bg_color": Color(0.11, 0.12, 0.16),
		"ambient_color": Color(0.76, 0.80, 0.88),
		"ambient_energy_fp": 0.48,
		"ambient_energy_gl": 0.62,
		"exposure_fp": 0.95,
		"exposure_gl": 1.02,
		"fog_color": Color(0.78, 0.80, 0.84),
		"fog_density": 0.0025,
		"contrast_fp": 1.06,
		"saturation_fp": 0.96,
		"brightness_fp": 1.0,
		"contrast_gl": 1.14,
		"saturation_gl": 1.08,
		"brightness_gl": 0.98,
		"glow_intensity": 0.32,
		"glow_bloom": 0.04,
	},
	"daylight": {
		"bg_color": Color(0.82, 0.84, 0.86),
		"ambient_color": Color(0.84, 0.87, 0.93),
		"ambient_energy_fp": 0.58,
		"ambient_energy_gl": 0.72,
		"exposure_fp": 0.90,
		"exposure_gl": 0.98,
		"fog_color": Color(0.87, 0.85, 0.80),
		"fog_density": 0.0020,
		"contrast_fp": 1.05,
		"saturation_fp": 0.94,
		"brightness_fp": 1.0,
		"contrast_gl": 1.12,
		"saturation_gl": 1.05,
		"brightness_gl": 1.0,
		"glow_intensity": 0.24,
		"glow_bloom": 0.02,
	},
	"candlelight": {
		"bg_color": Color(0.08, 0.07, 0.09),
		"ambient_color": Color(0.42, 0.46, 0.62),
		"ambient_energy_fp": 0.34,
		"ambient_energy_gl": 0.48,
		"exposure_fp": 1.02,
		"exposure_gl": 1.08,
		"fog_color": Color(0.24, 0.21, 0.22),
		"fog_density": 0.0045,
		"contrast_fp": 1.10,
		"saturation_fp": 1.02,
		"brightness_fp": 0.98,
		"contrast_gl": 1.20,
		"saturation_gl": 1.14,
		"brightness_gl": 0.95,
		"glow_intensity": 0.45,
		"glow_bloom": 0.06,
	},
	"night": {
		"bg_color": Color(0.05, 0.06, 0.11),
		"ambient_color": Color(0.32, 0.40, 0.58),
		"ambient_energy_fp": 0.28,
		"ambient_energy_gl": 0.42,
		"exposure_fp": 0.96,
		"exposure_gl": 1.04,
		"fog_color": Color(0.11, 0.14, 0.22),
		"fog_density": 0.0055,
		"contrast_fp": 1.12,
		"saturation_fp": 0.92,
		"brightness_fp": 0.96,
		"contrast_gl": 1.22,
		"saturation_gl": 1.06,
		"brightness_gl": 0.93,
		"glow_intensity": 0.40,
		"glow_bloom": 0.05,
	},
	"noir": {
		"bg_color": Color(0.04, 0.05, 0.07),
		"ambient_color": Color(0.36, 0.40, 0.50),
		"ambient_energy_fp": 0.24,
		"ambient_energy_gl": 0.38,
		"exposure_fp": 0.92,
		"exposure_gl": 1.00,
		"fog_color": Color(0.10, 0.12, 0.16),
		"fog_density": 0.0062,
		"contrast_fp": 1.16,
		"saturation_fp": 0.78,
		"brightness_fp": 0.95,
		"contrast_gl": 1.26,
		"saturation_gl": 0.84,
		"brightness_gl": 0.92,
		"glow_intensity": 0.36,
		"glow_bloom": 0.04,
	},
}

const CATEGORY_PRESETS := {
	"skin": {
		"shadow_threshold": 0.10,
		"shadow_feather": 0.018,
		"shadow_tint": Color(0.48, 0.36, 0.46, 1.0),
		"use_face_sphere_normal": true,
		"face_normal_blend": 0.72,
		"use_sss": true,
		"sss_color": Color(0.94, 0.42, 0.28, 1.0),
		"sss_width": 0.055,
		"sss_strength": 0.48,
		"use_specular": false,
		"use_hair_aniso": false,
		"rim_color": Color(0.96, 0.88, 0.82, 1.0),
		"rim_threshold": 0.76,
		"rim_strength": 0.24,
		"brush_strength": 0.0,
		"brush_scale": 16.0,
		"outline_width": 0.0014,
	},
	"hair": {
		"shadow_threshold": 0.14,
		"shadow_feather": 0.018,
		"shadow_tint": Color(0.28, 0.28, 0.42, 1.0),
		"use_face_sphere_normal": false,
		"use_sss": false,
		"use_specular": false,
		"use_hair_aniso": true,
		"hair_aniso_shift_primary": 0.08,
		"hair_aniso_shift_secondary": -0.14,
		"hair_aniso_width_primary": 0.075,
		"hair_aniso_width_secondary": 0.11,
		"hair_aniso_strength": 0.16,
		"hair_aniso_color": Color(0.42, 0.48, 0.60, 1.0),
		"rim_color": Color(0.86, 0.90, 0.98, 1.0),
		"rim_threshold": 0.80,
		"rim_strength": 0.16,
		"brush_strength": 0.0,
		"brush_scale": 22.0,
		"outline_width": 0.0019,
	},
	"eye": {
		"shadow_threshold": 0.04,
		"shadow_feather": 0.015,
		"shadow_tint": Color(0.56, 0.58, 0.68, 1.0),
		"use_face_sphere_normal": false,
		"use_sss": false,
		"use_specular": true,
		"spec_threshold": 0.94,
		"spec_strength": 0.95,
		"spec_color": Color(1.0, 0.99, 0.96, 1.0),
		"use_hair_aniso": false,
		"rim_strength": 0.0,
		"brush_strength": 0.0,
		"outline_width": 0.0,
	},
	"glasses": {
		"shadow_threshold": 0.12,
		"shadow_feather": 0.016,
		"shadow_tint": Color(0.28, 0.32, 0.44, 1.0),
		"use_face_sphere_normal": false,
		"use_sss": false,
		"use_specular": true,
		"spec_threshold": 0.90,
		"spec_strength": 0.88,
		"spec_color": Color(0.98, 0.99, 1.0, 1.0),
		"use_hair_aniso": false,
		"rim_color": Color(0.90, 0.94, 1.0, 1.0),
		"rim_threshold": 0.68,
		"rim_strength": 0.48,
		"brush_strength": 0.0,
		"outline_width": 0.0018,
	},
	"metal": {
		"shadow_threshold": 0.16,
		"shadow_feather": 0.016,
		"shadow_tint": Color(0.26, 0.28, 0.40, 1.0),
		"use_face_sphere_normal": false,
		"use_sss": false,
		"use_specular": true,
		"spec_threshold": 0.88,
		"spec_strength": 0.85,
		"spec_color": Color(1.0, 0.96, 0.86, 1.0),
		"use_hair_aniso": false,
		"rim_color": Color(0.95, 0.92, 0.84, 1.0),
		"rim_threshold": 0.68,
		"rim_strength": 0.50,
		"brush_strength": 0.0,
		"outline_width": 0.0024,
	},
	"coat": {
		"shadow_threshold": 0.14,
		"shadow_feather": 0.018,
		"shadow_tint": Color(0.26, 0.28, 0.42, 1.0),
		"use_face_sphere_normal": false,
		"use_sss": false,
		"use_specular": false,
		"use_hair_aniso": false,
		"rim_color": Color(0.84, 0.89, 0.98, 1.0),
		"rim_threshold": 0.76,
		"rim_strength": 0.20,
		"brush_strength": 0.0,
		"brush_scale": 18.0,
		"outline_width": 0.0034,
	},
}


class CinemaOverlay extends Control:
	var vignette_rect: ColorRect
	var top_bar: ColorRect
	var bottom_bar: ColorRect
	var _vignette_material: ShaderMaterial
	var _letterbox_tween: Tween
	var _current_ratio: float = 0.0

	func _init() -> void:
		name = "CinemaOverlay"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		var vig_shader := Shader.new()
		vig_shader.code = VIGNETTE_SHADER_CODE
		_vignette_material = ShaderMaterial.new()
		_vignette_material.shader = vig_shader

		vignette_rect = ColorRect.new()
		vignette_rect.name = "Vignette"
		vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vignette_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vignette_rect.material = _vignette_material
		add_child(vignette_rect)

		top_bar = ColorRect.new()
		top_bar.name = "LetterboxTop"
		top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_bar.color = Color(0.02, 0.02, 0.03, 1.0)
		top_bar.anchor_left = 0.0
		top_bar.anchor_right = 1.0
		top_bar.anchor_top = 0.0
		top_bar.anchor_bottom = 0.0
		top_bar.offset_left = 0.0
		top_bar.offset_right = 0.0
		top_bar.offset_top = 0.0
		top_bar.offset_bottom = 0.0
		add_child(top_bar)

		bottom_bar = ColorRect.new()
		bottom_bar.name = "LetterboxBottom"
		bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bottom_bar.color = Color(0.02, 0.02, 0.03, 1.0)
		bottom_bar.anchor_left = 0.0
		bottom_bar.anchor_right = 1.0
		bottom_bar.anchor_top = 1.0
		bottom_bar.anchor_bottom = 1.0
		bottom_bar.offset_left = 0.0
		bottom_bar.offset_right = 0.0
		bottom_bar.offset_top = 0.0
		bottom_bar.offset_bottom = 0.0
		add_child(bottom_bar)

	func set_vignette(intensity: float, softness: float = 0.48, tint: Color = Color(0.02, 0.02, 0.05, 1.0)) -> void:
		if _vignette_material == null:
			return
		_vignette_material.set_shader_parameter("intensity", clampf(intensity, 0.0, 1.0))
		_vignette_material.set_shader_parameter("softness", clampf(softness, 0.05, 1.0))
		_vignette_material.set_shader_parameter("vignette_color", tint)

	func set_letterbox(bar_ratio: float, duration: float = 0.35) -> void:
		var target := clampf(bar_ratio, 0.0, 0.35)
		_current_ratio = target
		if _letterbox_tween != null and _letterbox_tween.is_valid():
			_letterbox_tween.kill()
		if duration <= 0.0 or not is_inside_tree():
			top_bar.anchor_bottom = target
			bottom_bar.anchor_top = 1.0 - target
			return
		_letterbox_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_letterbox_tween.tween_property(top_bar, "anchor_bottom", target, duration)
		_letterbox_tween.tween_property(bottom_bar, "anchor_top", 1.0 - target, duration)

	func show_letterbox(duration: float = 0.35, bar_ratio: float = 0.115) -> void:
		set_letterbox(bar_ratio, duration)

	func hide_letterbox(duration: float = 0.35) -> void:
		set_letterbox(0.0, duration)

	func get_letterbox_ratio() -> float:
		return _current_ratio


static func get_rendering_method() -> String:
	return str(RenderingServer.get_current_rendering_method())


static func is_forward_plus() -> bool:
	return get_rendering_method() == "forward_plus"


static func is_compatibility() -> bool:
	return get_rendering_method() == "gl_compatibility"


## Godot 4.8 Screen-Space Contact Shadows helper for key Directional/Spot/Omni lights.
static func configure_light_contact_shadows(light: Light3D, allow: bool = true, blur: float = 0.22) -> void:
	if light == null or not is_forward_plus():
		return
	light.shadow_contact_shadows_allow = allow
	light.shadow_contact_shadows_blur = clampf(blur, 0.0, 1.0)


## Godot 4.8 Texture Mip-Level Streaming flush (safe no-op on gl_compatibility).
## Call right after level transitions or camera teleports to pull high-res mips immediately.
static func flush_texture_streaming_if_supported() -> void:
	if not is_forward_plus():
		return
	if Engine.has_singleton("TextureStreaming"):
		var ts := Engine.get_singleton("TextureStreaming")
		if ts != null and ts.has_method("flush_texture_streaming"):
			ts.call("flush_texture_streaming")


static func configure_environment(env: Environment, mood: String = "default") -> Environment:
	var target: Environment = env if env != null else Environment.new()
	var key := mood.strip_edges().to_lower()
	var p: Dictionary = MOOD_PRESETS.get(key, MOOD_PRESETS["default"])

	target.background_mode = Environment.BG_COLOR
	target.background_color = p["bg_color"]
	target.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	target.ambient_light_color = p["ambient_color"]
	target.fog_enabled = true
	target.fog_light_color = p["fog_color"]
	target.fog_density = float(p["fog_density"])
	target.fog_sky_affect = 0.0

	if is_forward_plus():
		target.ambient_light_energy = float(p["ambient_energy_fp"])
		target.tonemap_mode = Environment.TONE_MAPPER_AGX
		target.tonemap_exposure = float(p["exposure_fp"])

		target.sdfgi_enabled = true
		target.sdfgi_cascades = 3
		target.sdfgi_min_cell_size = 0.3
		target.sdfgi_use_occlusion = true
		target.sdfgi_bounce_feedback = 0.45
		target.sdfgi_energy = 0.9

		target.ssao_enabled = true
		target.ssao_radius = 1.25
		target.ssao_intensity = 2.0
		target.ssao_power = 1.5
		target.ssao_detail = 0.6
		target.ssao_light_affect = 0.25

		target.glow_enabled = true
		target.glow_intensity = float(p["glow_intensity"])
		target.glow_strength = 0.85
		target.glow_bloom = float(p["glow_bloom"])
		target.glow_hdr_threshold = 1.25
		target.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

		target.adjustment_enabled = true
		target.adjustment_contrast = float(p["contrast_fp"])
		target.adjustment_saturation = float(p["saturation_fp"])
		target.adjustment_brightness = float(p["brightness_fp"])
	else:
		# gl_compatibility (OpenGL3 / llvmpipe) safe path
		target.ambient_light_energy = float(p["ambient_energy_gl"])
		target.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		target.tonemap_exposure = float(p["exposure_gl"])

		target.sdfgi_enabled = false
		target.ssao_enabled = false
		target.ssil_enabled = false
		target.ssr_enabled = false
		target.volumetric_fog_enabled = false
		target.glow_enabled = false

		target.adjustment_enabled = true
		target.adjustment_contrast = float(p["contrast_gl"])
		target.adjustment_saturation = float(p["saturation_gl"])
		target.adjustment_brightness = float(p["brightness_gl"])

	return target


static func apply_cel_actor(visual_root: Node3D, style_overrides: Dictionary = {}) -> Dictionary:
	var summary := {
		"meshes": 0,
		"surfaces": 0,
		"materials": [] as Array[ShaderMaterial],
		"categories": {},
	}
	if visual_root == null:
		return summary

	var mesh_nodes: Array[MeshInstance3D] = []
	_collect_mesh_instances(visual_root, mesh_nodes)

	for mesh_inst in mesh_nodes:
		var mesh: Mesh = mesh_inst.mesh
		if mesh == null:
			continue
		summary["meshes"] = int(summary["meshes"]) + 1
		var aabb_center: Vector3 = mesh.get_aabb().get_center()

		for surf_idx in range(mesh.get_surface_count()):
			var src_mat: Material = mesh_inst.get_surface_override_material(surf_idx)
			if src_mat == null:
				src_mat = mesh.surface_get_material(surf_idx)

			var mat_name: String = src_mat.resource_name if src_mat != null else ""
			var surf_name: String = (mesh as ArrayMesh).surface_get_name(surf_idx) if mesh is ArrayMesh else ""
			var category := _classify_actor_surface(mesh_inst.name, mat_name, surf_name)

			var extracted := _extract_surface_textures(src_mat)
			var cel_mat := ShaderMaterial.new()
			cel_mat.shader = CEL_ACTOR_SHADER
			cel_mat.resource_name = "Cel_%s_%s" % [category, mat_name if not mat_name.is_empty() else mesh_inst.name]

			cel_mat.set_shader_parameter("base_color", extracted["base_color"])
			if extracted["albedo_texture"] != null:
				cel_mat.set_shader_parameter("albedo_texture", extracted["albedo_texture"])
			if extracted["normal_texture"] != null:
				cel_mat.set_shader_parameter("normal_texture", extracted["normal_texture"])
				cel_mat.set_shader_parameter("use_normal_map", true)
				cel_mat.set_shader_parameter("normal_strength", float(extracted["normal_strength"]))

			var preset: Dictionary = CATEGORY_PRESETS.get(category, CATEGORY_PRESETS["coat"])
			var outline_width: float = float(preset.get("outline_width", 0.0032))
			for param_key in preset.keys():
				if param_key == "outline_width":
					continue
				cel_mat.set_shader_parameter(param_key, preset[param_key])

			if category == "skin":
				cel_mat.set_shader_parameter("face_center_local", aabb_center)

			# Apply global overrides (skipping nested category/outline dictionaries)
			for ov_key in style_overrides.keys():
				var ov_val: Variant = style_overrides[ov_key]
				if ov_val is Dictionary:
					continue
				if ov_key == "outline_width":
					outline_width = float(ov_val)
				else:
					cel_mat.set_shader_parameter(ov_key, ov_val)

			# Apply per-category overrides
			if style_overrides.has(category) and style_overrides[category] is Dictionary:
				var cat_ov: Dictionary = style_overrides[category]
				for k in cat_ov.keys():
					if k == "outline_width":
						outline_width = float(cat_ov[k])
					else:
						cel_mat.set_shader_parameter(k, cat_ov[k])

			# Attach inverted-hull outline next_pass
			var outline_ov: Dictionary = style_overrides.get("outline", {}) if style_overrides.get("outline") is Dictionary else {}
			if outline_ov.has("outline_width"):
				outline_width = float(outline_ov["outline_width"])

			if outline_width > 0.0:
				var outline_mat := ShaderMaterial.new()
				outline_mat.shader = OUTLINE_SHADER
				outline_mat.set_shader_parameter("base_color", extracted["base_color"])
				outline_mat.set_shader_parameter("outline_color_scale", 0.28)
				outline_mat.set_shader_parameter("outline_width", outline_width)
				if extracted["albedo_texture"] != null:
					outline_mat.set_shader_parameter("albedo_texture", extracted["albedo_texture"])
					outline_mat.set_shader_parameter("use_albedo_texture", true)
				for ok in outline_ov.keys():
					outline_mat.set_shader_parameter(ok, outline_ov[ok])
				cel_mat.next_pass = outline_mat

			mesh_inst.set_surface_override_material(surf_idx, cel_mat)
			summary["surfaces"] = int(summary["surfaces"]) + 1
			(summary["materials"] as Array[ShaderMaterial]).append(cel_mat)
			var cats: Dictionary = summary["categories"]
			cats[category] = int(cats.get(category, 0)) + 1

	return summary


static func attach_cinema_overlay(ui_layer: CanvasLayer) -> CinemaOverlay:
	if ui_layer == null:
		return CinemaOverlay.new()
	var existing := ui_layer.get_node_or_null("CinemaOverlay")
	if existing is CinemaOverlay:
		return existing as CinemaOverlay
	var overlay := CinemaOverlay.new()
	ui_layer.add_child(overlay)
	return overlay


static func _collect_mesh_instances(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_mesh_instances(child, out)


static func _classify_actor_surface(node_name: String, mat_name: String, surf_name: String) -> String:
	var combined := ("%s %s %s" % [node_name, mat_name, surf_name]).to_lower()
	if _has_any(combined, ["eye", "iris", "pupil", "cornea", "sclera"]):
		return "eye"
	if _has_any(combined, ["glass", "glasses", "lens", "spectacle", "monocle", "goggle"]):
		return "glasses"
	if _has_any(combined, ["hair", "bang", "ponytail", "braid", "brow", "lash", "beard", "mustache"]):
		return "hair"
	if _has_any(combined, ["metal", "brass", "gold", "silver", "iron", "steel", "buckle", "button", "watch", "chain", "hardware"]):
		return "metal"
	if _has_any(combined, ["coat", "cloth", "fabric", "wool", "tweed", "suit", "vest", "waistcoat", "shirt", "pants", "trouser", "skirt", "dress", "cape", "cloak", "scarf", "hat", "shoe", "boot", "glove", "sleeve", "collar", "tie", "cravat", "wardrobe", "outfit", "jacket"]):
		return "coat"
	if _has_any(combined, ["skin", "face", "head", "hand", "neck", "ear", "flesh", "body"]):
		return "skin"
	return "coat"


static func _has_any(text: String, keywords: Array[String]) -> bool:
	for kw in keywords:
		if text.contains(kw):
			return true
	return false


static func _extract_surface_textures(src_mat: Material) -> Dictionary:
	var result := {
		"base_color": Color(1.0, 1.0, 1.0, 1.0),
		"albedo_texture": null,
		"normal_texture": null,
		"normal_strength": 0.7,
	}
	if src_mat is BaseMaterial3D:
		var bm := src_mat as BaseMaterial3D
		result["base_color"] = bm.albedo_color
		result["albedo_texture"] = bm.albedo_texture
		if bm.normal_enabled and bm.normal_texture != null:
			result["normal_texture"] = bm.normal_texture
			result["normal_strength"] = bm.normal_scale
	elif src_mat is ShaderMaterial:
		var sm := src_mat as ShaderMaterial
		for col_key in ["base_color", "albedo_color", "pigment"]:
			var col_val: Variant = sm.get_shader_parameter(col_key)
			if col_val is Color:
				result["base_color"] = col_val
				break
		for tex_key in ["albedo_texture", "base_texture", "textile"]:
			var tex_val: Variant = sm.get_shader_parameter(tex_key)
			if tex_val is Texture2D:
				result["albedo_texture"] = tex_val
				break
		for norm_key in ["normal_texture", "normal_map"]:
			var norm_val: Variant = sm.get_shader_parameter(norm_key)
			if norm_val is Texture2D:
				result["normal_texture"] = norm_val
				break
	return result
