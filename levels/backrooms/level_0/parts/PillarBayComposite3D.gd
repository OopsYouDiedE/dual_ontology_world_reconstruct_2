@tool
class_name Level0PillarBay3D
extends Node3D
## Configurable @tool composite entity that generates a yellow-wallpaper structural
## pillar bay grid with baseboards, crown trims, full enclosed shells, and collision bodies.
## Optionally mounts an atomic sub-part `.tscn` (such as `electrical_panel.tscn`) onto a pillar.

const GENERATED_CONTAINER_NAME := "_GeneratedPillarBay"
const Level0MatLib := preload("res://levels/backrooms/level_0/parts/level0_materials.gd")

@export_range(1, 12, 1) var cols: int = 3:
	set(v):
		var clamped := maxi(1, v)
		if cols == clamped:
			return
		cols = clamped
		_schedule_rebuild()

@export_range(1, 12, 1) var rows: int = 3:
	set(v):
		var clamped := maxi(1, v)
		if rows == clamped:
			return
		rows = clamped
		_schedule_rebuild()

@export var spacing: Vector2 = Vector2(3.2, 3.4):
	set(v):
		var clamped := Vector2(maxf(0.8, v.x), maxf(0.8, v.y))
		if spacing.is_equal_approx(clamped):
			return
		spacing = clamped
		_schedule_rebuild()

@export_range(0.24, 1.6, 0.02) var pillar_width: float = 0.62:
	set(v):
		var clamped := clampf(v, 0.24, 1.6)
		if is_equal_approx(pillar_width, clamped):
			return
		pillar_width = clamped
		_schedule_rebuild()

@export_range(2.0, 6.0, 0.05) var pillar_height: float = 3.0:
	set(v):
		var clamped := clampf(v, 2.0, 6.0)
		if is_equal_approx(pillar_height, clamped):
			return
		pillar_height = clamped
		_schedule_rebuild()

@export var skip_center_pillar: bool = true:
	set(v):
		if skip_center_pillar == v:
			return
		skip_center_pillar = v
		_schedule_rebuild()

@export_group("Trim & Shell")
@export_range(0.04, 0.30, 0.01) var baseboard_height: float = 0.14:
	set(v):
		var clamped := clampf(v, 0.04, 0.30)
		if is_equal_approx(baseboard_height, clamped):
			return
		baseboard_height = clamped
		_schedule_rebuild()

@export_range(0.02, 0.20, 0.01) var crown_height: float = 0.08:
	set(v):
		var clamped := clampf(v, 0.02, 0.20)
		if is_equal_approx(crown_height, clamped):
			return
		crown_height = clamped
		_schedule_rebuild()

@export var wall_material: Material:
	set(v):
		wall_material = v
		_schedule_rebuild()

@export var trim_material: Material:
	set(v):
		trim_material = v
		_schedule_rebuild()

@export_group("Optional Atomic Part")
@export var part_scene: PackedScene:
	set(v):
		part_scene = v
		_schedule_rebuild()

@export_range(-1, 63, 1) var mount_pillar_index: int = -1:
	set(v):
		if mount_pillar_index == v:
			return
		mount_pillar_index = v
		_schedule_rebuild()

@export_range(0.5, 2.4, 0.05) var mount_height: float = 1.42:
	set(v):
		var clamped := clampf(v, 0.5, 2.4)
		if is_equal_approx(mount_height, clamped):
			return
		mount_height = clamped
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_btn := rebuild

var _rebuild_queued: bool = false
var _fallback_wall_mat: Material
var _fallback_trim_mat: Material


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


func clear_bay() -> void:
	var existing := get_node_or_null(GENERATED_CONTAINER_NAME)
	if existing != null:
		remove_child(existing)
		existing.queue_free()


func _resolve_wall_material() -> Material:
	if wall_material != null:
		return wall_material
	if _fallback_wall_mat == null:
		_fallback_wall_mat = Level0MatLib.wallpaper_yellow()
	return _fallback_wall_mat


func _resolve_trim_material() -> Material:
	if trim_material != null:
		return trim_material
	if _fallback_trim_mat == null:
		_fallback_trim_mat = Level0MatLib.wood_trim_dark()
	return _fallback_trim_mat


func rebuild() -> void:
	clear_bay()

	var container := Node3D.new()
	container.name = GENERATED_CONTAINER_NAME
	container.set_meta(&"_structure_generated", true)
	add_child(container)

	var w_mat := _resolve_wall_material()
	var t_mat := _resolve_trim_material()

	var shaft_mesh := BoxMesh.new()
	shaft_mesh.size = Vector3(pillar_width, pillar_height, pillar_width)

	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(pillar_width + 0.05, baseboard_height, pillar_width + 0.05)

	var crown_mesh := BoxMesh.new()
	crown_mesh.size = Vector3(pillar_width + 0.04, crown_height, pillar_width + 0.04)

	var col_shape_res := BoxShape3D.new()
	col_shape_res.size = Vector3(pillar_width, pillar_height, pillar_width)

	var half_x := float(cols - 1) * 0.5
	var half_z := float(rows - 1) * 0.5
	var center_c := cols / 2
	var center_r := rows / 2
	var has_odd_center := (cols % 2 == 1) and (rows % 2 == 1)

	var idx := 0
	for r in rows:
		for c in cols:
			if skip_center_pillar and has_odd_center and c == center_c and r == center_r:
				continue

			var pillar := Node3D.new()
			pillar.name = "Pillar_r%d_c%d" % [r, c]
			pillar.position = Vector3(
				(float(c) - half_x) * spacing.x,
				0.0,
				(float(r) - half_z) * spacing.y
			)
			pillar.set_meta(&"_structure_generated", true)
			container.add_child(pillar)

			var shaft := MeshInstance3D.new()
			shaft.name = "ShaftMesh"
			shaft.position = Vector3(0.0, pillar_height * 0.5, 0.0)
			shaft.mesh = shaft_mesh
			shaft.material_override = w_mat
			pillar.add_child(shaft)

			var baseboard := MeshInstance3D.new()
			baseboard.name = "BaseboardMesh"
			baseboard.position = Vector3(0.0, baseboard_height * 0.5, 0.0)
			baseboard.mesh = base_mesh
			baseboard.material_override = t_mat
			pillar.add_child(baseboard)

			var crown := MeshInstance3D.new()
			crown.name = "CrownTrimMesh"
			crown.position = Vector3(0.0, pillar_height - crown_height * 0.5, 0.0)
			crown.mesh = crown_mesh
			crown.material_override = t_mat
			pillar.add_child(crown)

			var body := StaticBody3D.new()
			body.name = "PillarCollision"
			body.collision_layer = 1
			body.collision_mask = 0
			pillar.add_child(body)

			var cs := CollisionShape3D.new()
			cs.name = "CollisionShape3D"
			cs.position = Vector3(0.0, pillar_height * 0.5, 0.0)
			cs.shape = col_shape_res
			body.add_child(cs)

			if part_scene != null and idx == mount_pillar_index:
				var prop := part_scene.instantiate() as Node3D
				if prop != null:
					prop.name = "MountedPart"
					prop.position = Vector3(0.0, mount_height, pillar_width * 0.5 + 0.02)
					prop.set_meta(&"_structure_generated", true)
					pillar.add_child(prop)

			idx += 1
