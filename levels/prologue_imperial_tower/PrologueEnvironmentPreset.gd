class_name PrologueEnvironmentPreset
extends RefCounted

## 1900s Chongqing Golden-Hour (16:30) Ligne Claire + Retro Gouache Environment Preset.
## Configures WorldEnvironment, ProceduralSkyMaterial, depth-cueing river-valley mist,
## AgX tonemapping, subtle lantern glow, and altitude-responsive T0->T4 mood shifts.

# Altitude band bounds (Godot world Y): T0 misty alley -> T4 Imperial Tower forecourt
const ALTITUDE_MIN_Y: float = 0.0
const ALTITUDE_MAX_Y: float = 21.2
const MOOD_LERP_SPEED: float = 2.4

# 16:30 Golden-Hour Sun (matches Imperial Tower clock faces)
const SUN_COLOR: Color = Color(1.0, 0.845, 0.615)          # #FFD79D warm late-afternoon gold
const SUN_ENERGY: float = 2.65
const SUN_ROTATION_DEG: Vector3 = Vector3(-28.0, -34.0, 0.0)
const SUN_SHADOW_MAX_DIST: float = 280.0

# Sky palette: peacock-blue zenith -> warm parchment-gold horizon
const SKY_TOP_COLOR: Color = Color(0.095, 0.375, 0.490)    # #18607D peacock blue
const SKY_HORIZON_T0: Color = Color(0.925, 0.835, 0.675)   # #ECD5AC soft parchment horizon (T0 alley)
const SKY_HORIZON_T4: Color = Color(0.975, 0.820, 0.560)   # #F9D18F golden-hour forecourt horizon (T4)
const SKY_GROUND_HORIZON: Color = Color(0.845, 0.795, 0.715)
const SKY_GROUND_BOTTOM: Color = Color(0.615, 0.585, 0.535)

# Ambient shadow fill (cool slate-teal gouache shadows; prevents S1 alley from plunging into black)
const AMBIENT_COLOR: Color = Color(0.460, 0.680, 0.800)
const AMBIENT_SKY_CONTRIBUTION: float = 0.58
const AMBIENT_ENERGY_T0: float = 0.56
const AMBIENT_ENERGY_T4: float = 0.78

# Depth-cueing Chongqing river-valley cream/parchment mist
const FOG_COLOR_T0: Color = Color(0.955, 0.895, 0.780)     # #F4E4C7 warm cream/parchment mist
const FOG_COLOR_T4: Color = Color(0.985, 0.890, 0.720)     # #FBE3B8 sunlit golden haze
const FOG_LIGHT_ENERGY: float = 1.08
const FOG_DENSITY_T0: float = 0.0015
const FOG_DENSITY_T4: float = 0.00075
const FOG_AERIAL_PERSPECTIVE: float = 0.30
const FOG_SUN_SCATTER: float = 0.45
const FOG_HEIGHT: float = -1.5
const FOG_HEIGHT_DENSITY_T0: float = 0.052
const FOG_HEIGHT_DENSITY_T4: float = 0.036
const FOG_SKY_AFFECT: float = 0.24


## Applies the 16:30 Chongqing Golden-Hour Ligne Claire + Retro Gouache preset to WorldEnvironment and DirectionalLight3D.
static func apply_chongqing_environment(world_env: WorldEnvironment, sun: DirectionalLight3D) -> void:
	if world_env != null:
		var env: Environment = world_env.environment
		if env == null:
			env = Environment.new()
			world_env.environment = env

		env.background_mode = Environment.BG_SKY

		# AgX tonemapping preserves warm highlights without crushing gouache shadows
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_exposure = 1.06
		env.tonemap_white = 4.8

		# Configure ProceduralSkyMaterial (or update existing sky cleanly)
		var sky := env.sky
		if sky == null:
			sky = Sky.new()
			env.sky = sky
		if not (sky.sky_material is ShaderMaterial):
			var proc_sky := sky.sky_material as ProceduralSkyMaterial
			if proc_sky == null:
				proc_sky = ProceduralSkyMaterial.new()
				sky.sky_material = proc_sky
			proc_sky.sky_top_color = SKY_TOP_COLOR
			proc_sky.sky_horizon_color = SKY_HORIZON_T0
			proc_sky.sky_curve = 0.14
			proc_sky.ground_horizon_color = SKY_GROUND_HORIZON
			proc_sky.ground_bottom_color = SKY_GROUND_BOTTOM
			proc_sky.ground_curve = 0.08
			proc_sky.sun_angle_max = 18.0
			proc_sky.sun_curve = 0.18

		# Lifted cool-sky ambient fill so S1 alley stays luminous gouache, never pure black
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = AMBIENT_SKY_CONTRIBUTION
		env.ambient_light_color = AMBIENT_COLOR
		env.ambient_light_energy = AMBIENT_ENERGY_T0

		# Depth-cueing warm cream/parchment mist: dissolves deep chasm below Y=0 / S9 piers
		# while keeping the 100m Imperial Tower & orbiting airship razor-clear from S1..S10
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_light_color = FOG_COLOR_T0
		env.fog_light_energy = FOG_LIGHT_ENERGY
		env.fog_density = FOG_DENSITY_T0
		env.fog_aerial_perspective = FOG_AERIAL_PERSPECTIVE
		env.fog_sun_scatter = FOG_SUN_SCATTER
		env.fog_height = FOG_HEIGHT
		env.fog_height_density = FOG_HEIGHT_DENSITY_T0
		env.fog_sky_affect = FOG_SKY_AFFECT

		# Subtle volumetric mist on Forward+ desktop only (auto-guarded in headless / Compatibility)
		var can_use_volumetrics := (
			DisplayServer.get_name() != "headless"
			and RenderingServer.get_current_rendering_method() == "forward_plus"
		)
		env.volumetric_fog_enabled = can_use_volumetrics
		env.volumetric_fog_density = 0.0015
		env.volumetric_fog_albedo = Color(0.972, 0.908, 0.785)
		env.volumetric_fog_emission = Color(0.960, 0.835, 0.605)
		env.volumetric_fog_emission_energy = 0.06
		env.volumetric_fog_anisotropy = 0.56
		env.volumetric_fog_length = 220.0

		# Restrained softlight glow catching #FFDA93 gas lanterns without washing out Ligne Claire outlines
		env.glow_enabled = true
		env.glow_hdr_threshold = 1.18
		env.glow_intensity = 0.36
		env.glow_strength = 0.62
		env.glow_bloom = 0.12
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

		# Subtle retro-gouache color calibration
		env.adjustment_enabled = true
		env.adjustment_saturation = 0.97
		env.adjustment_contrast = 1.05
		env.adjustment_brightness = 1.01

	if sun != null:
		sun.light_color = SUN_COLOR
		sun.light_energy = SUN_ENERGY
		sun.rotation_degrees = SUN_ROTATION_DEG
		sun.shadow_enabled = true
		sun.shadow_bias = 0.035
		sun.shadow_normal_bias = 1.25
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_max_distance = SUN_SHADOW_MAX_DIST
		sun.directional_shadow_blend_splits = true


## Smoothly adapts ambient light energy, fog density, and sky horizon warmth as player climbs T0 (Y=0m) -> T4 (Y=21.2m).
## Pass delta <= 0.0 to snap immediately to the target altitude mood.
static func update_altitude_mood(env: Environment, player_y: float, delta: float, night := false) -> void:
	if env == null or not is_finite(player_y):
		return

	var t: float = clampf((player_y - ALTITUDE_MIN_Y) / (ALTITUDE_MAX_Y - ALTITUDE_MIN_Y), 0.0, 1.0)
	var weight: float = 1.0 if (not is_finite(delta) or delta <= 0.0) else (1.0 - exp(-MOOD_LERP_SPEED * delta))

	var target_ambient: float = lerpf(AMBIENT_ENERGY_T0, AMBIENT_ENERGY_T4, t)
	var target_fog_density: float = lerpf(FOG_DENSITY_T0, FOG_DENSITY_T4, t)
	var target_height_density: float = lerpf(FOG_HEIGHT_DENSITY_T0, FOG_HEIGHT_DENSITY_T4, t)
	var target_fog_color: Color = FOG_COLOR_T0.lerp(FOG_COLOR_T4, t)
	var target_horizon: Color = SKY_HORIZON_T0.lerp(SKY_HORIZON_T4, t)

	if night:
		target_ambient = lerpf(0.46, 0.56, t)
		target_fog_density = lerpf(0.0032, 0.0020, t)
		target_height_density = lerpf(0.036, 0.016, t)
		target_fog_color = Color("3c5080").lerp(Color("4a6398"), t)
		target_horizon = Color("6a6b99").lerp(Color("59679e"), t)

	const MOOD_EPS := 0.0002
	const COLOR_EPS := 0.001
	var next_ambient := lerpf(env.ambient_light_energy, target_ambient, weight)
	if absf(next_ambient - env.ambient_light_energy) > MOOD_EPS:
		env.ambient_light_energy = next_ambient
	var next_fog := lerpf(env.fog_density, target_fog_density, weight)
	if absf(next_fog - env.fog_density) > MOOD_EPS * 0.1:
		env.fog_density = next_fog
	var next_hfog := lerpf(env.fog_height_density, target_height_density, weight)
	if absf(next_hfog - env.fog_height_density) > MOOD_EPS:
		env.fog_height_density = next_hfog
	var next_fog_col := env.fog_light_color.lerp(target_fog_color, weight)
	if absf(next_fog_col.r - env.fog_light_color.r) + absf(next_fog_col.g - env.fog_light_color.g) + absf(next_fog_col.b - env.fog_light_color.b) > COLOR_EPS:
		env.fog_light_color = next_fog_col

	if env.sky != null and env.sky.sky_material != null:
		if env.sky.sky_material is ProceduralSkyMaterial:
			var proc_sky := env.sky.sky_material as ProceduralSkyMaterial
			var next_hor := proc_sky.sky_horizon_color.lerp(target_horizon, weight)
			if absf(next_hor.r - proc_sky.sky_horizon_color.r) + absf(next_hor.g - proc_sky.sky_horizon_color.g) + absf(next_hor.b - proc_sky.sky_horizon_color.b) > COLOR_EPS:
				proc_sky.sky_horizon_color = next_hor
		elif env.sky.sky_material is ShaderMaterial:
			var sh_mat := env.sky.sky_material as ShaderMaterial
			var cur_val: Variant = sh_mat.get_shader_parameter(&"horizon")
			if cur_val is Color:
				var cur_col := cur_val as Color
				var next_hor := cur_col.lerp(target_horizon, weight)
				if absf(next_hor.r - cur_col.r) + absf(next_hor.g - cur_col.g) + absf(next_hor.b - cur_col.b) > COLOR_EPS:
					sh_mat.set_shader_parameter(&"horizon", next_hor)
			else:
				sh_mat.set_shader_parameter(&"horizon", target_horizon)


## Self-contained unit smoke test (safe in Godot 4.8 headless mode).
static func run_smoke_test() -> Dictionary:
	var world_env := WorldEnvironment.new()
	var sun := DirectionalLight3D.new()

	apply_chongqing_environment(world_env, sun)
	var env := world_env.environment
	assert(env != null, "Environment must be created")
	assert(env.fog_enabled, "Fog must be enabled")
	assert(env.tonemap_mode == Environment.TONE_MAPPER_AGX, "Tonemapper must be AgX")
	assert(env.glow_enabled, "Glow must be enabled for #FFDA93 gas lanterns")
	assert(sun.shadow_enabled, "Sun shadows must be enabled")

	var t0_ambient: float = env.ambient_light_energy
	var t0_fog: float = env.fog_density
	var proc_sky := env.sky.sky_material as ProceduralSkyMaterial
	assert(proc_sky != null, "ProceduralSkyMaterial must be created")
	var t0_horizon: Color = proc_sky.sky_horizon_color

	# Simulate climbing from T0 (0m) to T4 (21.2m) over 2.0 seconds
	for _i in range(20):
		update_altitude_mood(env, ALTITUDE_MAX_Y, 0.1)

	assert(env.ambient_light_energy > t0_ambient, "Ambient energy must rise at T4")
	assert(env.fog_density < t0_fog, "Fog density must clear at T4")
	assert(proc_sky.sky_horizon_color.r > t0_horizon.r, "Horizon must warm at T4")

	var result := {
		"ok": true,
		"t0_ambient": t0_ambient,
		"t4_ambient": env.ambient_light_energy,
		"t0_fog_density": t0_fog,
		"t4_fog_density": env.fog_density,
		"fog_height": env.fog_height,
		"fog_height_density_t4": env.fog_height_density,
		"fog_aerial_perspective": env.fog_aerial_perspective,
		"t0_horizon": t0_horizon.to_html(false),
		"t4_horizon": proc_sky.sky_horizon_color.to_html(false),
		"sun_rot_deg": sun.rotation_degrees,
	}

	world_env.free()
	sun.free()
	return result
