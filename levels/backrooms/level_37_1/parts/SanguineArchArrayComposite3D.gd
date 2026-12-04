@tool
class_name Level37_1SanguineArchArray3D
extends Node3D

## Parametric @tool composite entity for Backrooms Level 37.1 ("The Sanguine Reservoir").
## Instantiates `sanguine_archway.tscn` in linear or 4-way cross-colonnade arrays with
## continuous colonnade entablature/fascia outer frames and optional `rumor_note_pedestal.tscn`
## flanking markers.

const MATS := preload("res://levels/backrooms/level_37_1/parts/level37_1_materials.gd")
const DEFAULT_ARCH_SCENE_PATH := "res://levels/backrooms/level_37_1/parts/sanguine_archway.tscn"
const DEFAULT_PEDESTAL_SCENE_PATH := "res://levels/backrooms/level_37_1/parts/rumor_note_pedestal.tscn"
const GENERATED_META: StringName = &"_l371_arch_array_item"

enum ArrayMode {
	LINEAR_Z = 0,
	LINEAR_X = 1,
	CROSS_QUAD = 2,
}

@export var preview_in_editor := true:
	set(value):
		if preview_in_editor == value:
			return
		preview_in_editor = value
		_schedule_rebuild()

@export_range(1, 16) var bay_count := 3:
	set(value):
		var clamped := clampi(value, 1, 16)
		if bay_count == clamped:
			return
		bay_count = clamped
		_schedule_rebuild()

@export_range(1.5, 16.0, 0.05) var bay_spacing := 4.6:
	set(value):
		var clamped := clampf(value, 1.5, 16.0)
		if is_equal_approx(bay_spacing, clamped):
			return
		bay_spacing = clamped
		_schedule_rebuild()

@export var arch_scene: PackedScene:
	set(value):
		if arch_scene == value:
			return
		arch_scene = value
		_schedule_rebuild()

@export var pedestal_scene: PackedScene:
	set(value):
		if pedestal_scene == value:
			return
		pedestal_scene = value
		_schedule_rebuild()

@export_enum("LinearZ:0", "LinearX:1", "CrossQuad:2") var array_mode := 0:
	set(value):
		var clamped := clampi(value, 0, 2)
		if array_mode == clamped:
			return
		array_mode = clamped
		_schedule_rebuild()

@export var include_colonnade_frame := true:
	set(value):
		if include_colonnade_frame == value:
			return
		include_colonnade_frame = value
		_schedule_rebuild()

@export var place_end_pedestals := false:
	set(value):
		if place_end_pedestals == value:
			return
		place_end_pedestals = value
		_schedule_rebuild()

@export var arch_scale := Vector3.ONE:
	set(value):
		var safe := Vector3(maxf(0.25, value.x), maxf(0.25, value.y), maxf(0.25, value.z))
		if arch_scale.is_equal_approx(safe):
			return
		arch_scale = safe
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_button := rebuild

var _rebuild_queued := false
var _generated_arch_count := 0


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
	_generated_arch_count = 0


func get_generated_arch_count() -> int:
	return _generated_arch_count


func _resolve_arch_scene() -> PackedScene:
	if arch_scene != null:
		return arch_scene
	if ResourceLoader.exists(DEFAULT_ARCH_SCENE_PATH):
		return ResourceLoader.load(DEFAULT_ARCH_SCENE_PATH) as PackedScene
	return null


func _resolve_pedestal_scene() -> PackedScene:
	if pedestal_scene != null:
		return pedestal_scene
	if ResourceLoader.exists(DEFAULT_PEDESTAL_SCENE_PATH):
		return ResourceLoader.load(DEFAULT_PEDESTAL_SCENE_PATH) as PackedScene
	return null


func rebuild() -> void:
	clear_generated()
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	var packed_arch := _resolve_arch_scene()
	if packed_arch == null:
		push_warning("Level37_1SanguineArchArray3D: arch_scene could not be loaded.")
		return

	var count := clampi(bay_count, 1, 16)
	match array_mode:
		ArrayMode.CROSS_QUAD:
			_build_cross_quad(packed_arch, count)
		ArrayMode.LINEAR_X:
			_build_linear(packed_arch, count, true)
		_:
			_build_linear(packed_arch, count, false)

	if place_end_pedestals:
		_spawn_end_pedestals()


func _build_linear(packed_arch: PackedScene, count: int, along_x: bool) -> void:
	var half_span := float(count - 1) * bay_spacing * 0.5
	for i in count:
		var offset := -half_span + float(i) * bay_spacing
		var pos := Vector3(offset, 0.0, 0.0) if along_x else Vector3(0.0, 0.0, offset)
		var yaw := (PI * 0.5) if along_x else 0.0
		_spawn_arch(packed_arch, "ArchBay_%02d" % i, pos, yaw, arch_scale)

	if include_colonnade_frame and count >= 2:
		var frame_root := Node3D.new()
		frame_root.name = "ColonnadeOuterFrame"
		frame_root.set_meta(GENERATED_META, true)
		add_child(frame_root)

		var tile_mat: StandardMaterial3D = MATS.tile_dark_wet()
		var trim_mat: StandardMaterial3D = MATS.arch_rusted_trim()
		var total_len := float(count - 1) * bay_spacing + 0.88 * arch_scale.z
		var top_y := 3.76 * arch_scale.y
		var side_offset := 1.56 * arch_scale.x

		for side in [-1.0, 1.0]:
			var beam_size := Vector3(total_len, 0.24 * arch_scale.y, 0.34 * arch_scale.x) if along_x else Vector3(0.34 * arch_scale.x, 0.24 * arch_scale.y, total_len)
			var beam_pos := Vector3(0.0, top_y, side * side_offset) if along_x else Vector3(side * side_offset, top_y, 0.0)
			_add_frame_box(frame_root, "ColonnadeBeam_%s" % ("Pos" if side > 0.0 else "Neg"), beam_size, beam_pos, tile_mat)

			var rail_size := Vector3(total_len + 0.08, 0.09 * arch_scale.y, 0.40 * arch_scale.x) if along_x else Vector3(0.40 * arch_scale.x, 0.09 * arch_scale.y, total_len + 0.08)
			var rail_pos := Vector3(0.0, top_y - 0.15 * arch_scale.y, side * side_offset) if along_x else Vector3(side * side_offset, top_y - 0.15 * arch_scale.y, 0.0)
			_add_frame_box(frame_root, "ColonnadeTrim_%s" % ("Pos" if side > 0.0 else "Neg"), rail_size, rail_pos, trim_mat)


func _build_cross_quad(packed_arch: PackedScene, count: int) -> void:
	var cardinal_specs: Array[Dictionary] = [
		{"name": "ArchQuad_North", "pos": Vector3(0.0, 0.0, -bay_spacing), "yaw": 0.0},
		{"name": "ArchQuad_South", "pos": Vector3(0.0, 0.0, bay_spacing), "yaw": PI},
		{"name": "ArchQuad_West", "pos": Vector3(-bay_spacing, 0.0, 0.0), "yaw": PI * 0.5},
		{"name": "ArchQuad_East", "pos": Vector3(bay_spacing, 0.0, 0.0), "yaw": -PI * 0.5},
	]
	var primary_n := mini(count, 4)
	for i in primary_n:
		var spec: Dictionary = cardinal_specs[i]
		_spawn_arch(packed_arch, String(spec["name"]), spec["pos"], float(spec["yaw"]), arch_scale)

	# Optional outer channel bays when bay_count > 4 (e.g., 8 bays in Sanguine Channels)
	if count > 4:
		var outer_offset := bay_spacing + 1.8
		var outer_scale := Vector3(arch_scale.x, arch_scale.y * 0.96, arch_scale.z)
		var outer_specs: Array[Dictionary] = [
			{"name": "ArchOuter_NW", "pos": Vector3(-outer_offset, 0.0, -bay_spacing), "yaw": 0.0},
			{"name": "ArchOuter_SE", "pos": Vector3(outer_offset, 0.0, bay_spacing), "yaw": 0.0},
			{"name": "ArchOuter_SW", "pos": Vector3(-bay_spacing, 0.0, outer_offset), "yaw": PI * 0.5},
			{"name": "ArchOuter_NE", "pos": Vector3(bay_spacing, 0.0, -outer_offset), "yaw": PI * 0.5},
		]
		var extra_n := mini(count - 4, outer_specs.size())
		for j in extra_n:
			var ospec: Dictionary = outer_specs[j]
			_spawn_arch(packed_arch, String(ospec["name"]), ospec["pos"], float(ospec["yaw"]), outer_scale)

	if include_colonnade_frame:
		var frame_root := Node3D.new()
		frame_root.name = "ColonnadeQuadBeamFrame"
		frame_root.set_meta(GENERATED_META, true)
		add_child(frame_root)

		var trim_mat: StandardMaterial3D = MATS.arch_rusted_trim()
		var span := bay_spacing * 2.0 + 0.72
		var top_y := 3.74 * arch_scale.y
		_add_frame_box(frame_root, "QuadBeam_North", Vector3(span, 0.16, 0.42), Vector3(0.0, top_y, -bay_spacing), trim_mat)
		_add_frame_box(frame_root, "QuadBeam_South", Vector3(span, 0.16, 0.42), Vector3(0.0, top_y, bay_spacing), trim_mat)
		_add_frame_box(frame_root, "QuadBeam_West", Vector3(0.42, 0.16, span), Vector3(-bay_spacing, top_y, 0.0), trim_mat)
		_add_frame_box(frame_root, "QuadBeam_East", Vector3(0.42, 0.16, span), Vector3(bay_spacing, top_y, 0.0), trim_mat)


func _spawn_end_pedestals() -> void:
	var packed_ped := _resolve_pedestal_scene()
	if packed_ped == null:
		return
	var offset_side := 2.35 * arch_scale.x
	var z_edge := (float(maxi(1, bay_count) - 1) * bay_spacing * 0.5) if array_mode == ArrayMode.LINEAR_Z else bay_spacing
	var specs := [
		{"name": "FlankPedestal_Left", "pos": Vector3(-offset_side, 0.0, z_edge), "yaw": 0.35},
		{"name": "FlankPedestal_Right", "pos": Vector3(offset_side, 0.0, -z_edge), "yaw": -2.75},
	]
	for spec in specs:
		var ped := packed_ped.instantiate() as Node3D
		if ped == null:
			continue
		ped.name = String(spec["name"])
		ped.position = spec["pos"]
		ped.rotation = Vector3(0.0, float(spec["yaw"]), 0.0)
		ped.set_meta(GENERATED_META, true)
		add_child(ped)


func _spawn_arch(
	packed_arch: PackedScene,
	node_name: String,
	pos: Vector3,
	yaw: float,
	scale_vec: Vector3
) -> void:
	var inst := packed_arch.instantiate() as Node3D
	if inst == null:
		return
	inst.name = node_name
	inst.position = pos
	inst.rotation = Vector3(0.0, yaw, 0.0)
	inst.scale = scale_vec
	inst.set_meta(GENERATED_META, true)
	add_child(inst)
	_generated_arch_count += 1


func _add_frame_box(
	parent_node: Node3D,
	box_name: String,
	size_vec: Vector3,
	pos: Vector3,
	mat: Material
) -> void:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var bm := BoxMesh.new()
	bm.size = size_vec
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent_node.add_child(mi)
