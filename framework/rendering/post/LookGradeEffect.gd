@tool
extends CompositorEffect
class_name LookGradeEffect
## AcademyLook screen grade as one compute pass after the transparent pass (so the floor mist
## quads and the lantern glass are graded with everything else). Mounted only by AcademyStage
## on the WorldEnvironment's Compositor; AcademyLookBlender feeds it through `set_look()`.
## Forward+ only (no RenderingDevice in Compatibility / headless: the pass simply stays idle).

const SHADER := "res://framework/rendering/post/LookGrade.glsl"

var _rd: RenderingDevice
var _shader: RID
var _pipeline: RID
var _push := PackedFloat32Array()

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	_rd = RenderingServer.get_rendering_device()
	_push.resize(16)
	if _rd != null:
		RenderingServer.call_on_render_thread(_init_compute)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd != null and _shader.is_valid():
		RenderingServer.free_rid(_shader)

func _init_compute() -> void:
	var file := load(SHADER) as RDShaderFile
	if file == null:
		push_error("LookGradeEffect: %s did not import as an RDShaderFile" % SHADER)
		return
	_shader = _rd.shader_create_from_spirv(file.get_spirv())
	if _shader.is_valid():
		_pipeline = _rd.compute_pipeline_create(_shader)

func is_ready() -> bool:
	return _pipeline.is_valid()

## Copy the grade part of a look into the push constants (main thread; read on the render thread).
func set_look(look: Resource) -> void:
	var cold: Color = look.wpa_cold.srgb_to_linear()
	var warm: Color = look.wpa_warm.srgb_to_linear()
	var v := PackedFloat32Array([0.0, 0.0, look.wpa_band_weight, look.deco_radial_vignette,
		cold.r, cold.g, cold.b, look.deco_gold_boost,
		warm.r, warm.g, warm.b, minf(look.riso_duotone_mix, 0.62),
		look.riso_misregister_px, look.riso_halftone_alpha, 0.0, 0.0])
	_push = v

func _render_callback(callback_type: int, render_data: RenderData) -> void:
	if _rd == null or not _pipeline.is_valid() or callback_type != EFFECT_CALLBACK_TYPE_POST_TRANSPARENT:
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	var size := buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	var push := _push.duplicate()
	push[0] = size.x
	push[1] = size.y
	var bytes := push.to_byte_array()
	var gx := int(floor(float(size.x - 1) / 8.0)) + 1
	var gy := int(floor(float(size.y - 1) / 8.0)) + 1
	for view in buffers.get_view_count():
		var image := buffers.get_color_layer(view)
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u.binding = 0
		u.add_id(image)
		var uniform_set := UniformSetCacheRD.get_cache(_shader, 0, [u])
		var list := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(list, _pipeline)
		_rd.compute_list_bind_uniform_set(list, uniform_set, 0)
		_rd.compute_list_set_push_constant(list, bytes, bytes.size())
		_rd.compute_list_dispatch(list, gx, gy, 1)
		_rd.compute_list_end()
