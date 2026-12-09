extends RefCounted
## One Forward+ stage for every first-person space: the Public Hall, the night-watch rooms and
## Expedition-01 share the same grading, contact shading, GI, bloom, aerial fog, ink and eye.

## Vertical FOV (Camera3D keeps height): 62° is ~93° horizontal at 16:9 — wide enough to read a
## room, narrow enough that bedside props keep their size and the edges do not fish-eye.
const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")
const BASE_FOV := 62.0
## Extra FOV while sprinting (kept small: a big kick reads as lens warp indoors).
const SPRINT_FOV_KICK := 2.0
## Gazing at a small prop draws the eye in by this much once the gaze has started to charge.
const FOCUS_FOV_PULL := 3.5
const EYE_HEIGHT := 1.57
## Radians per viewport pixel of mouse travel; pitch stops just short of straight up/down.
const LOOK_SENSITIVITY := 0.0022
const PITCH_LIMIT := 1.48
## First-person look is 1:1 raw input by default (any lag after the hand stops reads as the view
## "floating"). A settings page may opt into smoothing (rate per second; 0 = raw).
const LOOK_SMOOTHING := 0.0
static var look_smoothing := LOOK_SMOOTHING

## Share of the pending look delta to apply this frame.
static func look_step(pending: Vector2, dt: float) -> Vector2:
	if dt <= 0.0 or look_smoothing <= 0.0:
		return pending
	var step := pending * (1.0 - exp(-look_smoothing * dt))
	return pending if (pending - step).length_squared() < 1e-10 else step

## A fresh Environment per call: rooms may grade fog and GI at runtime without touching each other.
static func environment() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("e3e2d9")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c9d0d8")
	e.ambient_light_energy = 0.55
	# Filmic keeps contrast; exposure .78 lets vaults read without washing the walls out.
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.78
	e.tonemap_white = 3.5
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.08
	e.adjustment_saturation = 0.80
	# Contact shading + one-bounce GI.
	e.ssao_enabled = true
	e.ssao_radius = 1.3
	e.ssao_intensity = 2.2
	e.ssao_power = 1.6
	e.ssao_detail = 0.6
	e.ssao_light_affect = 0.25
	e.sdfgi_enabled = true
	e.sdfgi_cascades = 3
	e.sdfgi_min_cell_size = 0.3
	e.sdfgi_use_occlusion = true
	e.sdfgi_bounce_feedback = 0.45
	e.sdfgi_energy = 0.9
	e.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	# Soft bloom for lamps and emissive boards; thin aerial fog for depth.
	e.glow_enabled = true
	e.glow_intensity = 0.3
	e.glow_strength = 0.85
	e.glow_bloom = 0.02
	e.glow_hdr_threshold = 1.3
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.fog_enabled = true
	e.fog_light_color = Color("e7e0d0")
	e.fog_density = 0.0028
	e.fog_aerial_perspective = 0.2
	e.fog_sky_affect = 0.0
	return e

## Render parameters that belong to the viewport rather than the Environment.
static func tune_viewport(vp: Viewport) -> void:
	vp.msaa_3d = Viewport.MSAA_4X
	vp.use_debanding = true
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.positional_shadow_atlas_size = 4096
	vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16
	vp.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16

## Native-resolution HallInk outline at the shared strength.
static func ink() -> MeshInstance3D:
	return preload("res://framework/rendering/post/InkPass.gd").create()

static func is_compatibility() -> bool:
	return RenderingServer.get_current_rendering_method() == &"gl_compatibility"

static func is_render_lite() -> bool:
	return DisplayServer.get_name() == "headless" or "--render-lite" in OS.get_cmdline_user_args() or OS.get_environment("ACADEMY_RENDER_LITE") == "1"

static func create_compatibility_fill_light() -> DirectionalLight3D:
	var fill := DirectionalLight3D.new()
	fill.name = "CompatibilityFillLight"
	fill.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	fill.light_color = Color("dde6f2")
	fill.light_energy = 0.45
	fill.shadow_enabled = false
	return fill

## Single-call rendering contract for ALL current and future first-person levels.
## Applies shared Environment, MSAA/shadow tuning, CompatibilityFillLight, HallInk, and optional EssenceShiftPass.
## `look_path`: the level's own AcademyLook (.tres) on top of the shared stage — graded
## Environment, global material uniforms, outline tuning and the LookGradeEffect compute pass,
## run by an AcademyLookBlender (0.4 s blends between looks). Empty = the shared look only.
static func apply_to_viewport(vp: Viewport, world_env: WorldEnvironment = null, attach_ink := true, attach_essence := false, attach_parent: Node = null, look_path := "") -> Dictionary:
	var holder: Node = attach_parent if attach_parent != null else vp
	var result := {"environment": null, "ink": null, "essence": null, "compat_fill": null, "look": null, "whitebox": false}
	var use_whitebox := attach_parent != null and WhiteboxRender.is_test_level(attach_parent)
	var env := WhiteboxRender.create_environment() if use_whitebox else environment()
	if is_render_lite():
		env.sdfgi_enabled = false
		env.ssao_enabled = false
		env.glow_enabled = false
	if world_env != null:
		world_env.environment = env
	result.environment = env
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
	if RenderingServer.get_current_rendering_method() == &"forward_plus":
		if attach_ink:
			var ink_node := holder.get_node_or_null("ExpeditionInk") as MeshInstance3D
			if ink_node == null:
				ink_node = ink()
				ink_node.name = "ExpeditionInk"
				holder.add_child(ink_node)
			result.ink = ink_node
		if attach_essence:
			var shift_node := holder.get_node_or_null("EssenceShift") as MeshInstance3D
			if shift_node == null:
				shift_node = preload("res://framework/rendering/post/EssenceShiftPass.gd").create()
				shift_node.name = "EssenceShift"
				holder.add_child(shift_node)
			result.essence = shift_node
	if not look_path.is_empty():
		result.look = _mount_look(holder, world_env, env, result.ink, look_path)
	return result

static func _mount_look(holder: Node, world_env: WorldEnvironment, env: Environment, ink_node: MeshInstance3D, look_path: String) -> AcademyLookBlender:
	var look := load(look_path) as AcademyLook
	if look == null:
		push_error("AcademyStage: render_look '%s' is not an AcademyLook resource" % look_path)
		return null
	var grade: LookGradeEffect = null
	if world_env != null and RenderingServer.get_current_rendering_method() == &"forward_plus" and not is_render_lite():
		grade = LookGradeEffect.new()
		var comp := Compositor.new()
		comp.compositor_effects = [grade]
		world_env.compositor = comp
	var blender := holder.get_node_or_null("AcademyLookBlender") as AcademyLookBlender
	if blender == null:
		blender = AcademyLookBlender.new()
		blender.name = "AcademyLookBlender"
		holder.add_child(blender)
	var ink_mat: ShaderMaterial = ink_node.material_override as ShaderMaterial if ink_node != null else null
	blender.setup(env, ink_mat, grade, look)
	return blender
