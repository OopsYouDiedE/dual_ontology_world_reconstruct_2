extends SceneTree
## Headless verification for SA-08 Wabi-Sabi Dream-City rendering presets & shader.
## Verifies zero SHADER ERROR compilation, all 3 .tres presets, Daylight.tres immutability,
## DreamCityAtmosphere.apply_preset() switching, and AcademyStage.is_render_lite() fallback.

const STYLE := preload("res://framework/rendering/WhiteboxStyle.tres")
const Stage := preload("res://framework/rendering/AcademyStage.gd")
const Preset := preload("res://framework/rendering/wabi_sabi/WabiSabiPreset.gd")
const Atmosphere := preload("res://framework/rendering/wabi_sabi/DreamCityAtmosphere.gd")
const MATERIAL_SHADER: Shader = preload("res://framework/rendering/wabi_sabi/WabiSabiMaterial.gdshader")

var _checks := 0
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		push_error("wabi_sabi_rendering_test FAILED: %s" % label)


func _run() -> void:
	var guard := root.get_node_or_null("WindowFocusMouseGuard")
	if guard != null and guard.has_method("disable_mouse_capture"):
		guard.disable_mouse_capture()

	# 1. Verify WabiSabiMaterial.gdshader loads and includes SoftToonLight.gdshaderinc.
	_check(MATERIAL_SHADER != null, "WabiSabiMaterial.gdshader loaded")
	_check(not MATERIAL_SHADER.code.is_empty(), "WabiSabiMaterial shader code non-empty")
	_check(MATERIAL_SHADER.code.contains("SoftToonLight.gdshaderinc"), "SoftToonLight include present")

	# 2. Verify all 3 authored presets load via DreamCityAtmosphere.load_preset().
	var expected_ids := [
		Atmosphere.PRESET_DUSK_RAIN_MIST,
		Atmosphere.PRESET_MORNING_STEAM_HAZE,
		Atmosphere.PRESET_LANTERN_NIGHT_INK,
	]
	_check(Atmosphere.list_preset_ids().size() == 3, "three preset ids registered")
	var presets: Array[Preset] = []
	for pid in expected_ids:
		var p: Preset = Atmosphere.load_preset(pid)
		_check(p != null, "loaded preset %s" % String(pid))
		if p != null:
			_check(p.preset_id == pid, "preset_id matches %s" % String(pid))
			_check(not p.display_name.is_empty(), "display_name non-empty for %s" % String(pid))
			_check(p.fog_density > 0.0 and is_finite(p.fog_density), "finite fog_density for %s" % String(pid))
			_check(p.to_ink_overrides().size() == 6, "ink overrides populated for %s" % String(pid))
			_check(p.to_material_params().size() >= 8, "material params populated for %s" % String(pid))
			presets.append(p)

	# Record Daylight.tres baseline before applying any presets.
	var day_bg_mode := STYLE.daylight.background_mode
	var day_fog_enabled := STYLE.daylight.fog_enabled
	var day_tonemap := STYLE.daylight.tonemap_mode
	var day_sky_ref := STYLE.daylight.sky

	# 3. Build a minimal 3D stage with WorldEnvironment, KeySun, Camera3D, and WabiSabiMaterial mesh.
	var holder := Node3D.new()
	holder.name = "WabiSabiTestStage"
	root.add_child(holder)

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	holder.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "KeySun"
	holder.add_child(sun)

	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.position = Vector3(0.0, 1.6, 4.0)
	holder.add_child(cam)
	cam.make_current()

	var wall := MeshInstance3D.new()
	wall.name = "WabiSabiWallSample"
	var box := BoxMesh.new()
	box.size = Vector3(3.0, 3.0, 0.3)
	wall.mesh = box
	var wall_mat := Atmosphere.make_surface_material(presets[0] if not presets.is_empty() else null)
	_check(wall_mat != null and wall_mat.shader == MATERIAL_SHADER, "make_surface_material binds WabiSabiMaterial")
	wall.material_override = wall_mat
	holder.add_child(wall)

	var is_lite := Stage.is_render_lite()
	_check(is_lite, "headless run activates AcademyStage.is_render_lite()")

	# 4. Cycle all 3 presets through DreamCityAtmosphere.apply_preset() and tick frames.
	for p in presets:
		var info := Atmosphere.apply_preset(root, world_env, p, holder)
		Atmosphere.apply_material_preset(wall_mat, p)
		await process_frame
		await process_frame

		var env := world_env.environment
		_check(env != null and env != STYLE.daylight, "isolated env for %s" % String(p.preset_id))
		_check(env.tonemap_mode == Environment.TONE_MAPPER_AGX, "AgX tonemap for %s" % String(p.preset_id))
		_check(env.fog_enabled == p.fog_enabled, "fog_enabled applied for %s" % String(p.preset_id))
		_check(is_equal_approx(env.fog_density, p.fog_density), "fog_density applied for %s" % String(p.preset_id))
		_check(is_equal_approx(sun.light_energy, p.sun_energy), "sun energy applied for %s" % String(p.preset_id))
		_check(info.get("preset_id") == p.preset_id, "result preset_id matches %s" % String(p.preset_id))
		_check(info.get("render_lite") == is_lite, "result reports render_lite for %s" % String(p.preset_id))
		if is_lite:
			_check(not env.volumetric_fog_enabled, "volumetric fog off in render_lite (%s)" % String(p.preset_id))
			_check(not env.ssao_enabled, "ssao off in render_lite (%s)" % String(p.preset_id))
			_check(not env.glow_enabled, "glow off in render_lite (%s)" % String(p.preset_id))
		if p.use_sky_background:
			_check(env.background_mode == Environment.BG_SKY, "BG_SKY active for %s" % String(p.preset_id))
			_check(env.sky != day_sky_ref, "sky resource duplicated for %s" % String(p.preset_id))
		else:
			_check(env.background_mode == Environment.BG_COLOR, "BG_COLOR active for %s" % String(p.preset_id))

	# 5. Verify Daylight.tres was never mutated.
	_check(STYLE.daylight.background_mode == day_bg_mode, "Daylight.tres background_mode preserved")
	_check(STYLE.daylight.fog_enabled == day_fog_enabled, "Daylight.tres fog_enabled preserved")
	_check(STYLE.daylight.tonemap_mode == day_tonemap, "Daylight.tres tonemap_mode preserved")
	_check(STYLE.daylight.sky == day_sky_ref, "Daylight.tres sky reference preserved")

	# Clean up cleanly to avoid leaks.
	holder.queue_free()
	await process_frame
	await process_frame

	print("WabiSabi rendering test: %d checks, %d failures" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)
