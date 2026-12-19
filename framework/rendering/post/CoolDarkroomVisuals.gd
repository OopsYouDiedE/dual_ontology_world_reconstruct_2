class_name CoolDarkroomVisuals
extends RefCounted
## Reusable non-black cool-toned darkroom visuals + adaptive edge clarity post-pass.
## Designed for Godot 4.8 Forward+ (with clean Compatibility fallback):
##   1. Cool Prussian-blue / indigo ambient & subtle depth fog (avoids pitch-black 0~9/255 dead zones)
##   2. Adaptive full-screen CoolDarkroomEdge pass that highlights architectural corners & props
##      in cool silver-cyan inside unlit shadows while yielding smoothly inside warm lantern pools.

const EDGE_SHADER: Shader = preload("res://framework/rendering/post/CoolDarkroomEdge.gdshader")
const EDGE_NODE_NAME: String = "CoolDarkroomEdgePass"

const STYLE := preload("res://framework/rendering/WhiteboxStyle.tres")
const DEFAULT_AMBIENT_ENERGY := 0.66
const DEFAULT_FOG_ENERGY := 0.45
const DEFAULT_FOG_DENSITY := 0.022


static func is_forward_plus() -> bool:
	return str(RenderingServer.get_current_rendering_method()) == "forward_plus"


static func apply_cool_darkroom_environment(env: Environment, overrides: Dictionary = {}) -> Environment:
	var target: Environment = env if env != null else Environment.new()
	target.background_mode = Environment.BG_COLOR
	target.background_color = overrides.get("background_color", STYLE.night_sky)
	target.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	target.ambient_light_sky_contribution = 0.0
	target.ambient_light_color = overrides.get("ambient_light_color", STYLE.night_fill)
	target.ambient_light_energy = float(overrides.get("ambient_light_energy", DEFAULT_AMBIENT_ENERGY))

	target.fog_enabled = bool(overrides.get("fog_enabled", true))
	target.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	target.fog_light_color = overrides.get("fog_light_color", STYLE.night_fog)
	target.fog_light_energy = float(overrides.get("fog_light_energy", DEFAULT_FOG_ENERGY))
	target.fog_density = float(overrides.get("fog_density", DEFAULT_FOG_DENSITY))
	target.fog_sky_affect = 0.0

	target.tonemap_mode = STYLE.daylight.tonemap_mode as Environment.ToneMapper
	target.tonemap_exposure = float(overrides.get("tonemap_exposure", 1.0))

	target.adjustment_enabled = true
	target.adjustment_contrast = float(overrides.get("adjustment_contrast", 1.04))
	target.adjustment_saturation = float(overrides.get("adjustment_saturation", 0.96))
	target.adjustment_brightness = float(overrides.get("adjustment_brightness", 1.0))

	if is_forward_plus():
		target.ssao_enabled = bool(overrides.get("ssao_enabled", true))
		target.ssao_radius = float(overrides.get("ssao_radius", 0.75))
		target.ssao_intensity = float(overrides.get("ssao_intensity", 1.35))
		target.ssao_power = float(overrides.get("ssao_power", 1.4))
		target.ssao_detail = float(overrides.get("ssao_detail", 0.55))
		target.ssao_light_affect = float(overrides.get("ssao_light_affect", 0.20))

		target.glow_enabled = bool(overrides.get("glow_enabled", true))
		target.glow_hdr_threshold = float(overrides.get("glow_hdr_threshold", 1.15))
		target.glow_intensity = float(overrides.get("glow_intensity", 0.26))
		target.glow_strength = float(overrides.get("glow_strength", 0.85))
		target.glow_bloom = float(overrides.get("glow_bloom", 0.03))
		target.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	else:
		target.ssao_enabled = false
		target.glow_enabled = false

	return target


static func attach_edge_pass(camera: Camera3D, shader_overrides: Dictionary = {}) -> MeshInstance3D:
	if camera == null or not is_instance_valid(camera):
		return null
	var existing := camera.get_node_or_null(EDGE_NODE_NAME) as MeshInstance3D
	if existing != null:
		_apply_shader_overrides(existing.material_override as ShaderMaterial, shader_overrides)
		return existing

	var pass_mesh := MeshInstance3D.new()
	pass_mesh.name = EDGE_NODE_NAME
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	pass_mesh.mesh = quad
	pass_mesh.layers = 1 << 19 # dedicated post-edge layer
	pass_mesh.position = Vector3(0.0, 0.0, -0.5)
	pass_mesh.extra_cull_margin = 200.0
	pass_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pass_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	pass_mesh.set_meta(&"whitebox_preserve", true)

	var mat := ShaderMaterial.new()
	mat.shader = EDGE_SHADER
	mat.render_priority = 100
	_apply_shader_overrides(mat, STYLE.ink_settings())
	_apply_shader_overrides(mat, shader_overrides)
	pass_mesh.material_override = mat

	camera.add_child(pass_mesh)
	return pass_mesh


static func set_edge_enabled(target: Node, enabled: bool) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	var edge_node: MeshInstance3D = null
	if target is MeshInstance3D and target.name == EDGE_NODE_NAME:
		edge_node = target as MeshInstance3D
	else:
		edge_node = target.get_node_or_null(EDGE_NODE_NAME) as MeshInstance3D
	if edge_node == null:
		return false
	edge_node.visible = enabled
	return true


static func is_edge_enabled(target: Node) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	var edge_node: MeshInstance3D = null
	if target is MeshInstance3D and target.name == EDGE_NODE_NAME:
		edge_node = target as MeshInstance3D
	else:
		edge_node = target.get_node_or_null(EDGE_NODE_NAME) as MeshInstance3D
	return edge_node != null and edge_node.visible


static func _apply_shader_overrides(mat: ShaderMaterial, overrides: Dictionary) -> void:
	if mat == null or overrides.is_empty():
		return
	for key in overrides.keys():
		mat.set_shader_parameter(str(key), overrides[key])
