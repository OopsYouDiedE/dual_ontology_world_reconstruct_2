class_name DreamCityAtmosphere
extends RefCounted
## Applies WabiSabiPreset atmospheres cleanly to a Viewport and WorldEnvironment.
## Preserves WhiteboxStyle.tres / Daylight.tres immutability and respects AcademyStage.is_render_lite().

const Stage := preload("res://framework/rendering/AcademyStage.gd")
const Edges := preload("res://framework/rendering/post/CoolDarkroomVisuals.gd")
const Preset := preload("res://framework/rendering/wabi_sabi/WabiSabiPreset.gd")
const MATERIAL_SHADER: Shader = preload("res://framework/rendering/wabi_sabi/WabiSabiMaterial.gdshader")

const PRESET_DUSK_RAIN_MIST := &"dusk_rain_mist"
const PRESET_MORNING_STEAM_HAZE := &"morning_steam_haze"
const PRESET_LANTERN_NIGHT_INK := &"lantern_night_ink"

const PRESET_PATHS := {
	PRESET_DUSK_RAIN_MIST: "res://framework/rendering/wabi_sabi/presets/DuskRainMist.tres",
	PRESET_MORNING_STEAM_HAZE: "res://framework/rendering/wabi_sabi/presets/MorningSteamHaze.tres",
	PRESET_LANTERN_NIGHT_INK: "res://framework/rendering/wabi_sabi/presets/LanternNightInk.tres",
}

const _KEY_LIGHT_NAMES := ["KeyLight", "KeySun", "Sun", "WhiteboxKeyLight", "PreviewSun"]


static func list_preset_ids() -> PackedStringArray:
	return PackedStringArray([
		String(PRESET_DUSK_RAIN_MIST),
		String(PRESET_MORNING_STEAM_HAZE),
		String(PRESET_LANTERN_NIGHT_INK),
	])


static func load_preset(preset_id: StringName) -> Preset:
	var key := StringName(String(preset_id).strip_edges().to_lower())
	if not PRESET_PATHS.has(key):
		return null
	var res := load(String(PRESET_PATHS[key]))
	return res as Preset


static func apply_preset(vp: Viewport, world_env: WorldEnvironment, preset: Preset, parent: Node = null) -> Dictionary:
	var active_preset: Preset = preset if preset != null else load_preset(PRESET_DUSK_RAIN_MIST)
	var render_lite := Stage.is_render_lite()
	var forward_plus := Edges.is_forward_plus()

	# Always start from a duplicated Environment so WhiteboxStyle.tres / Daylight.tres stays immutable.
	var env := Stage.environment()
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = active_preset.tonemap_exposure
	env.tonemap_white = 4.0

	if active_preset.use_sky_background and env.sky != null:
		env.background_mode = Environment.BG_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = active_preset.ambient_light_sky_contribution
		_apply_sky_palette(env, active_preset)
	else:
		env.background_mode = Environment.BG_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_sky_contribution = 0.0

	env.background_color = active_preset.background_color
	env.ambient_light_color = active_preset.ambient_light_color
	env.ambient_light_energy = active_preset.ambient_light_energy

	# Exponential + height fog works in both Forward+ and Compatibility.
	env.fog_enabled = active_preset.fog_enabled
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = active_preset.fog_light_color
	env.fog_light_energy = active_preset.fog_light_energy
	env.fog_density = active_preset.fog_density
	env.fog_sun_scatter = active_preset.fog_sun_scatter
	env.fog_height = active_preset.fog_height
	env.fog_height_density = active_preset.fog_height_density
	env.fog_sky_affect = active_preset.fog_sky_affect if active_preset.use_sky_background else 0.0

	# Grading
	env.adjustment_enabled = true
	env.adjustment_contrast = active_preset.adjustment_contrast
	env.adjustment_saturation = active_preset.adjustment_saturation
	env.adjustment_brightness = active_preset.adjustment_brightness

	# GPU-heavy Forward+ features cleanly disabled in --render-lite / headless or GL Compatibility.
	var use_gpu_post := (not render_lite) and forward_plus
	env.volumetric_fog_enabled = use_gpu_post and active_preset.volumetric_fog_enabled
	if env.volumetric_fog_enabled:
		env.volumetric_fog_density = active_preset.volumetric_fog_density
		env.volumetric_fog_albedo = active_preset.volumetric_fog_albedo
		env.volumetric_fog_emission = active_preset.volumetric_fog_emission
		env.volumetric_fog_emission_energy = active_preset.volumetric_fog_emission_energy
		env.volumetric_fog_anisotropy = active_preset.volumetric_fog_anisotropy
		env.volumetric_fog_length = active_preset.volumetric_fog_length

	env.ssao_enabled = use_gpu_post and active_preset.ssao_enabled
	if env.ssao_enabled:
		env.ssao_radius = active_preset.ssao_radius
		env.ssao_intensity = active_preset.ssao_intensity

	env.glow_enabled = use_gpu_post and active_preset.glow_enabled
	if env.glow_enabled:
		env.glow_intensity = active_preset.glow_intensity
		env.glow_strength = active_preset.glow_strength
		env.glow_bloom = active_preset.glow_bloom
		env.glow_hdr_threshold = active_preset.glow_hdr_threshold
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	if world_env != null and is_instance_valid(world_env):
		world_env.environment = env

	# Update global shader parameters for SoftToon / WabiSabi shadow floors.
	if not render_lite:
		RenderingServer.global_shader_parameter_set(&"look_shadow_tint", active_preset.look_shadow_tint)
		RenderingServer.global_shader_parameter_set(&"look_ambient_floor", active_preset.look_ambient_floor)

	# Tune standard key DirectionalLight3D under parent (or viewport) if not marked preserve_color.
	var key_light: DirectionalLight3D = null
	var search_root: Node = parent if parent != null else vp
	if search_root != null and is_instance_valid(search_root):
		for child in search_root.find_children("*", "DirectionalLight3D", true, false):
			var dl := child as DirectionalLight3D
			if dl != null and dl.name in _KEY_LIGHT_NAMES and not dl.has_meta(&"preserve_color"):
				dl.light_color = active_preset.sun_color
				dl.light_energy = active_preset.sun_energy
				if not dl.has_meta(&"preserve_rotation"):
					dl.rotation_degrees = active_preset.sun_rotation_degrees
				key_light = dl
				break

	# Sync active camera's CoolDarkroomEdgePass if present (skipped in render-lite).
	var edge_updated := false
	if not render_lite and vp != null and is_instance_valid(vp):
		var cam := vp.get_camera_3d()
		if cam != null:
			var edge_node := cam.get_node_or_null(Edges.EDGE_NODE_NAME) as MeshInstance3D
			if edge_node != null and edge_node.material_override is ShaderMaterial:
				var edge_mat := edge_node.material_override as ShaderMaterial
				var ink := active_preset.to_ink_overrides()
				for k in ink.keys():
					edge_mat.set_shader_parameter(String(k), ink[k])
				edge_updated = true

	return {
		"preset_id": active_preset.preset_id,
		"environment": env,
		"key_light": key_light,
		"render_lite": render_lite,
		"volumetric_fog": env.volumetric_fog_enabled,
		"edge_updated": edge_updated,
	}


static func make_surface_material(preset: Preset, base_color: Color = Color(-1.0, -1.0, -1.0, 1.0), overrides: Dictionary = {}) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = MATERIAL_SHADER
	if preset != null:
		apply_material_preset(mat, preset)
	if base_color.r >= 0.0:
		mat.set_shader_parameter("albedo_color", base_color)
	for key in overrides.keys():
		mat.set_shader_parameter(String(key), overrides[key])
	return mat


static func apply_material_preset(mat: ShaderMaterial, preset: Preset) -> void:
	if mat == null or preset == null:
		return
	var params := preset.to_material_params()
	for key in params.keys():
		mat.set_shader_parameter(String(key), params[key])


static func _apply_sky_palette(env: Environment, preset: Preset) -> void:
	if env.sky == null or not (env.sky.sky_material is ShaderMaterial):
		return
	# Duplicate Sky and ShaderMaterial so Daylight.tres's shared sky stays untouched.
	var sky_copy := env.sky.duplicate(false) as Sky
	var mat_copy := env.sky.sky_material.duplicate(false) as ShaderMaterial
	mat_copy.set_shader_parameter("zenith", preset.sky_zenith)
	mat_copy.set_shader_parameter("horizon", preset.sky_horizon)
	mat_copy.set_shader_parameter("cloud", preset.sky_cloud)
	mat_copy.set_shader_parameter("ground", preset.sky_ground)
	mat_copy.set_shader_parameter("coverage", preset.sky_coverage)
	sky_copy.sky_material = mat_copy
	env.sky = sky_copy
