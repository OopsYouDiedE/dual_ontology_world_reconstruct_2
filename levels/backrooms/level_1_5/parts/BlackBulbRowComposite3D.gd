@tool
class_name Level1_5BlackBulbRow3D
extends Node3D
## Editor-live & runtime parametric composite entity for Backrooms Level 1.5 ("Inverted").
## Instantiates an array of darkness-radiating `black_bulb_fixture.tscn` atomic parts along a
## corridor axis in either single-row or symmetric double-row formation.

const DEFAULT_BULB_SCENE_PATH := "res://levels/backrooms/level_1_5/parts/black_bulb_fixture.tscn"
const GENERATED_META: StringName = &"_l15_black_bulb_row_generated"

@export var preview_in_editor := true:
	set(value):
		if preview_in_editor == value:
			return
		preview_in_editor = value
		_schedule_rebuild()

@export_range(1, 24) var bulb_count := 3:
	set(value):
		var clamped := clampi(value, 1, 24)
		if bulb_count == clamped:
			return
		bulb_count = clamped
		_schedule_rebuild()

@export_range(0.5, 16.0, 0.05) var spacing := 2.8:
	set(value):
		var clamped := maxf(0.5, value)
		if is_equal_approx(spacing, clamped):
			return
		spacing = clamped
		_schedule_rebuild()

@export var double_row := false:
	set(value):
		if double_row == value:
			return
		double_row = value
		_schedule_rebuild()

@export_range(0.0, 8.0, 0.05) var row_half_width := 1.55:
	set(value):
		var clamped := maxf(0.0, value)
		if is_equal_approx(row_half_width, clamped):
			return
		row_half_width = clamped
		_schedule_rebuild()

@export_range(1.5, 12.0, 0.05) var ceiling_y := 4.4:
	set(value):
		var clamped := maxf(1.5, value)
		if is_equal_approx(ceiling_y, clamped):
			return
		ceiling_y = clamped
		_schedule_rebuild()

@export var axis_z := true:
	set(value):
		if axis_z == value:
			return
		axis_z = value
		_schedule_rebuild()

@export var bulb_scene: PackedScene:
	set(value):
		if bulb_scene == value:
			return
		bulb_scene = value
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_action := rebuild

var _rebuild_queued := false


func _ready() -> void:
	if preview_in_editor or not Engine.is_editor_hint():
		rebuild()
	else:
		clear_generated()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		clear_generated()
		return
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_run_queued_rebuild.call_deferred()


func _run_queued_rebuild() -> void:
	_rebuild_queued = false
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		clear_generated()
		return
	rebuild()


func clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META):
			remove_child(child)
			if is_inside_tree() and not Engine.is_editor_hint():
				child.queue_free()
			else:
				child.free()


func get_generated_bulbs() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for child in get_children():
		if child is Node3D and child.has_meta(GENERATED_META):
			out.append(child as Node3D)
	return out


func _resolve_bulb_scene() -> PackedScene:
	if bulb_scene != null:
		return bulb_scene
	if ResourceLoader.exists(DEFAULT_BULB_SCENE_PATH):
		return ResourceLoader.load(DEFAULT_BULB_SCENE_PATH) as PackedScene
	return null


func rebuild() -> void:
	clear_generated()
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	var packed := _resolve_bulb_scene()
	if packed == null:
		push_warning("Level1_5BlackBulbRow3D: Unable to load bulb_scene (%s)." % DEFAULT_BULB_SCENE_PATH)
		return

	var count := clampi(bulb_count, 1, 24)
	var half_span := float(count - 1) * 0.5 * spacing

	for i in count:
		var along := float(i) * spacing - half_span
		if double_row:
			_spawn_bulb(packed, "BlackBulb_L_%02d" % (i + 1), -row_half_width, along)
			_spawn_bulb(packed, "BlackBulb_R_%02d" % (i + 1), row_half_width, along)
		else:
			_spawn_bulb(packed, "BlackBulb_%02d" % (i + 1), 0.0, along)


func _spawn_bulb(packed: PackedScene, node_name: String, lateral: float, along: float) -> void:
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return
	inst.name = node_name
	if axis_z:
		inst.position = Vector3(lateral, ceiling_y, along)
	else:
		inst.position = Vector3(along, ceiling_y, lateral)
	inst.set_meta(GENERATED_META, true)
	add_child(inst)
