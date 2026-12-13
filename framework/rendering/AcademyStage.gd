extends RefCounted
## Shared Forward+ viewport for every level, including prototypes.
const STYLE := preload("res://framework/rendering/WhiteboxStyle.tres")

const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")
const BASE_FOV := 62.0
const SPRINT_FOV_KICK := 2.0
const FOCUS_FOV_PULL := 3.5
const EYE_HEIGHT := 1.57
const LOOK_SENSITIVITY := 0.0022
const PITCH_LIMIT := 1.48
const LOOK_SMOOTHING := 0.0
static var look_smoothing := LOOK_SMOOTHING

static func look_step(pending: Vector2, dt: float) -> Vector2:
	if dt <= 0.0 or look_smoothing <= 0.0:
		return pending
	var step := pending * (1.0 - exp(-look_smoothing * dt))
	return pending if (pending - step).length_squared() < 1e-10 else step

static func environment() -> Environment:
	return WhiteboxRender.create_environment()

static func tune_viewport(vp: Viewport) -> void:
	vp.msaa_3d = Viewport.MSAA_4X
	vp.use_debanding = true
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.positional_shadow_atlas_size = 4096
	vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16
	vp.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16

static func is_compatibility() -> bool:
	return RenderingServer.get_current_rendering_method() == &"gl_compatibility"

static func is_render_lite() -> bool:
	return DisplayServer.get_name() == "headless" or "--render-lite" in OS.get_cmdline_user_args() or OS.get_environment("ACADEMY_RENDER_LITE") == "1"

static func create_compatibility_fill_light() -> DirectionalLight3D:
	var fill := DirectionalLight3D.new()
	fill.name = "CompatibilityFillLight"
	fill.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	fill.light_color = STYLE.fill
	fill.light_energy = 0.45
	fill.shadow_enabled = false
	return fill

static func apply_to_viewport(vp: Viewport, world_env: WorldEnvironment = null, attach_ink := true, _attach_essence := false, attach_parent: Node = null) -> Dictionary:
	var holder: Node = attach_parent if attach_parent != null else vp
	var result := {"environment": null, "ink": null, "essence": null, "compat_fill": null, "look": STYLE, "whitebox": false}
	var use_whitebox := attach_parent != null and WhiteboxRender.is_test_level(attach_parent)
	var env := WhiteboxRender.create_environment()
	if is_render_lite():
		env.sdfgi_enabled = false
		env.ssao_enabled = false
		env.glow_enabled = false
	if world_env != null:
		world_env.environment = env
	result.environment = env
	vp.set_meta(&"stage_ink", attach_ink)
	# Keep authored direction, energy and all local lights. Standard day keys share a hue.
	for child in holder.find_children("*", "DirectionalLight3D", true, false):
		var light := child as DirectionalLight3D
		if light.name in ["KeyLight", "KeySun", "Sun", "WhiteboxKeyLight", "PreviewSun"] and not light.has_meta("preserve_color"):
			light.light_color = STYLE.sun
	if is_render_lite():
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.positional_shadow_atlas_size = 1024
	else:
		tune_viewport(vp)
	if use_whitebox:
		var lights := WhiteboxRender.ensure_studio_lights(holder)
		result.compat_fill = lights.get("fill", null)
		result.whitebox = true
		return result
	if is_compatibility():
		var existing_fill := holder.get_node_or_null("CompatibilityFillLight") as DirectionalLight3D
		if existing_fill == null:
			existing_fill = create_compatibility_fill_light()
			existing_fill.name = "CompatibilityFillLight"
			holder.add_child(existing_fill)
		result.compat_fill = existing_fill
	return result
