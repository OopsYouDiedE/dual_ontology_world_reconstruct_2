@tool
class_name NorthGateMist3D
extends Node3D
## Cold sea-salt mist seeping under the North Wing door, lying on the flagstones below shoe
## height. `level` 1..3 follows the story variable north_gate.mist (03:50 spreads it): each step
## lets it reach a little further into the nave. Local origin = the door sill centre; the mist
## spreads toward +Z (the room side).

const MistShader := preload("res://world/hall/atmosphere/GroundMist.gdshader")

@export var width := 1.8:
	set(v): width = v; _rebuild()
## Reach (m) at level 1; each further level adds `reach_step`.
@export var base_reach := 0.9:
	set(v): base_reach = v; _rebuild()
@export var reach_step := 0.7
@export_range(1.0, 3.0) var level := 1.0:
	set(v): level = v; _apply()

var _layers: Array[MeshInstance3D] = []
var _shown_reach := -1.0

func _ready() -> void:
	_rebuild()

func set_level(value: float) -> void:
	level = clampf(value, 1.0, 3.0)

func reach() -> float:
	return base_reach + reach_step * (level - 1.0)

func _rebuild() -> void:
	if not is_inside_tree():
		return
	for l in _layers:
		if is_instance_valid(l):
			l.queue_free()
	_layers.clear()
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.width = 128
	noise.height = 128
	var fn := FastNoiseLite.new()
	fn.frequency = 0.035
	noise.noise = fn
	var max_reach := base_reach + reach_step * 2.0
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.name = "MistLayer%d" % i
		var plane := PlaneMesh.new()
		plane.size = Vector2(width + i * 0.5, max_reach)
		mi.mesh = plane
		mi.position = Vector3(0, 0.04 + i * 0.035, max_reach * 0.5)  # PlaneMesh UV.y = 0 at the door edge
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = MistShader
		m.set_shader_parameter("noise", noise)
		m.set_shader_parameter("density", 0.42 if i == 0 else 0.28)
		m.set_shader_parameter("drift", Vector2(0.015, 0.05) if i == 0 else Vector2(-0.02, 0.035))
		m.render_priority = 95  # after EssenceShift (90), before HallInk (100)
		mi.material_override = m
		add_child(mi, false, Node.INTERNAL_MODE_FRONT)
		_layers.append(mi)
	_shown_reach = -1.0
	_apply()

func _apply() -> void:
	var r := reach()
	if is_equal_approx(r, _shown_reach):
		return
	_shown_reach = r
	var max_reach := base_reach + reach_step * 2.0
	for mi in _layers:
		if is_instance_valid(mi):
			(mi.material_override as ShaderMaterial).set_shader_parameter("reach", clampf(r / max_reach, 0.05, 1.0))
