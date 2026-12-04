@tool
class_name Level37ArchwayRow3D
extends Node3D
## Editor-live & runtime parametric archway canal row composite for Backrooms Level 37.
## Instantiates `pool_archway_frame.tscn` (or a custom part_scene) in a linear, double-sided,
## or cross-axis arcade pattern with real-time rebuild support.

const GENERATED_META: StringName = &"_l37_archway_row_generated"
const DEFAULT_PART_PATH := "res://levels/backrooms/level_37/parts/pool_archway_frame.tscn"

@export_range(1, 24) var bay_count: int = 3:
	set(value):
		var v := clampi(value, 1, 24)
		if bay_count == v:
			return
		bay_count = v
		_schedule_rebuild()

@export_range(1.5, 24.0, 0.05) var bay_spacing: float = 4.6:
	set(value):
		var v := maxf(1.0, value)
		if is_equal_approx(bay_spacing, v):
			return
		bay_spacing = v
		_schedule_rebuild()

@export var double_sided: bool = true:
	set(value):
		if double_sided == value:
			return
		double_sided = value
		_schedule_rebuild()

@export_range(0.5, 12.0, 0.05) var row_offset: float = 2.8:
	set(value):
		var v := maxf(0.25, value)
		if is_equal_approx(row_offset, v):
			return
		row_offset = v
		_schedule_rebuild()

@export var cross_axis: bool = false:
	set(value):
		if cross_axis == value:
			return
		cross_axis = value
		_schedule_rebuild()

@export_range(0.5, 1.5, 0.01) var center_scale_y: float = 1.0:
	set(value):
		var v := clampf(value, 0.5, 1.5)
		if is_equal_approx(center_scale_y, v):
			return
		center_scale_y = v
		_schedule_rebuild()

@export_range(0.5, 1.5, 0.01) var outer_scale_y: float = 1.0:
	set(value):
		var v := clampf(value, 0.5, 1.5)
		if is_equal_approx(outer_scale_y, v):
			return
		outer_scale_y = v
		_schedule_rebuild()

@export var bay_yaw_deg: float = 0.0:
	set(value):
		if is_equal_approx(bay_yaw_deg, value):
			return
		bay_yaw_deg = value
		_schedule_rebuild()

@export var part_scene: PackedScene:
	set(value):
		if part_scene == value:
			return
		part_scene = value
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_action := rebuild

var _rebuild_queued := false


func _ready() -> void:
	rebuild()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_run_queued_rebuild.call_deferred()


func _run_queued_rebuild() -> void:
	_rebuild_queued = false
	if not is_inside_tree():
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


func rebuild() -> void:
	clear_generated()

	var packed := part_scene
	if packed == null:
		packed = ResourceLoader.load(DEFAULT_PART_PATH) as PackedScene
	if packed == null:
		push_warning("Level37ArchwayRow3D: Unable to load part_scene (%s)." % DEFAULT_PART_PATH)
		return

	var holder := Node3D.new()
	holder.name = "GeneratedArchwayRow"
	holder.set_meta(GENERATED_META, true)
	add_child(holder)

	var base_yaw := deg_to_rad(bay_yaw_deg)
	var half_span := float(bay_count - 1) * bay_spacing * 0.5
	var center_idx := int(bay_count / 2)
	var has_center := (bay_count % 2 == 1)

	var z_offsets: Array[float] = []
	if double_sided:
		z_offsets.append_array([-row_offset, row_offset])
	else:
		z_offsets.append(0.0)

	# Primary axis: bays stepped along local X
	for side_i in z_offsets.size():
		var z_off: float = z_offsets[side_i]
		var side_tag := ("N" if z_off < 0.0 else "S") if double_sided else "C"
		for i in bay_count:
			var x_pos := float(i) * bay_spacing - half_span
			var sy := center_scale_y if (has_center and i == center_idx) else outer_scale_y
			_spawn_bay(holder, packed, "Arch_%s_%02d" % [side_tag, i], Vector3(x_pos, 0.0, z_off), base_yaw, sy)

	# Optional perpendicular cross-axis rows (bays stepped along local Z)
	if cross_axis:
		var x_offsets: Array[float] = []
		if double_sided:
			x_offsets.append_array([-row_offset, row_offset])
		else:
			x_offsets.append(0.0)
		for side_i in x_offsets.size():
			var x_off: float = x_offsets[side_i]
			var side_tag := ("W" if x_off < 0.0 else "E") if double_sided else "X"
			for i in bay_count:
				var z_pos := float(i) * bay_spacing - half_span
				var sy := center_scale_y if (has_center and i == center_idx) else outer_scale_y
				_spawn_bay(holder, packed, "Arch_%s_%02d" % [side_tag, i], Vector3(x_off, 0.0, z_pos), base_yaw + PI * 0.5, sy)


func _spawn_bay(parent: Node3D, packed: PackedScene, node_name: String, pos: Vector3, yaw: float, scale_y: float) -> void:
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return
	inst.name = node_name
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3(1.0, scale_y, 1.0)
	parent.add_child(inst)
