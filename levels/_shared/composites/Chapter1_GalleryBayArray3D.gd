@tool
class_name Chapter1GalleryBayArray3D
extends Node3D
## Parameterized @tool composite for Wake Room NightGallery / G02-G03 corridors:
## generates repeating Gothic wall pilasters, iron sconce fixtures, and recessed blind-arch frames.

const GENERATED_NAME := "_GeneratedGalleryBays"

@export var auto_rebuild: bool = true:
	set(v):
		auto_rebuild = v
		if auto_rebuild:
			_schedule_rebuild()

@export_group("Bay Array")
@export_range(1, 16, 1) var bay_count: int = 3:
	set(v):
		bay_count = maxi(1, v)
		_schedule_rebuild()

@export_range(1.5, 5.0, 0.05) var bay_spacing: float = 2.45:
	set(v):
		bay_spacing = maxf(1.5, v)
		_schedule_rebuild()

@export_range(1.6, 8.0, 0.05) var gallery_width: float = 2.75:
	set(v):
		gallery_width = maxf(1.6, v)
		_schedule_rebuild()

@export_range(2.2, 5.6, 0.05) var pier_height: float = 3.2:
	set(v):
		pier_height = maxf(2.2, v)
		_schedule_rebuild()

@export var include_sconce_brackets: bool = true:
	set(v):
		include_sconce_brackets = v
		_schedule_rebuild()

@export_range(1.6, 3.6, 0.05) var sconce_height: float = 2.35:
	set(v):
		sconce_height = maxf(1.6, v)
		_schedule_rebuild()

@export var include_blind_frames: bool = true:
	set(v):
		include_blind_frames = v
		_schedule_rebuild()

@export_group("Materials")
@export var stone_color: Color = Color(0.45, 0.43, 0.39, 1.0):
	set(v):
		stone_color = v
		_schedule_rebuild()

@export var iron_color: Color = Color(0.16, 0.17, 0.19, 1.0):
	set(v):
		iron_color = v
		_schedule_rebuild()

@export var warm_glow: Color = Color(1.0, 0.78, 0.50, 1.0):
	set(v):
		warm_glow = v
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_btn := rebuild

var _rebuild_queued: bool = false


func _ready() -> void:
	if auto_rebuild:
		rebuild()


func _schedule_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	call_deferred("_do_queued_rebuild")


func _do_queued_rebuild() -> void:
	_rebuild_queued = false
	if is_inside_tree():
		rebuild()


func rebuild() -> void:
	var old := get_node_or_null(GENERATED_NAME)
	if old != null:
		remove_child(old)
		old.queue_free()

	var container := Node3D.new()
	container.name = GENERATED_NAME
	add_child(container)

	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = stone_color
	stone_mat.roughness = 0.88

	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = iron_color
	iron_mat.metallic = 0.75
	iron_mat.roughness = 0.42

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = warm_glow
	glow_mat.emission_enabled = true
	glow_mat.emission = warm_glow
	glow_mat.emission_energy_multiplier = 1.5

	var half_w := gallery_width * 0.5

	for i in range(bay_count + 1):
		var x := float(i) * bay_spacing
		for side in [-1, 1]:
			var z := float(side) * half_w
			_add_box(container, "PierPlinth_%d_%d" % [i, side], Vector3(x, 0.14, z), Vector3(0.28, 0.28, 0.20), stone_mat)
			_add_box(container, "PierShaft_%d_%d" % [i, side], Vector3(x, pier_height * 0.5, z), Vector3(0.20, pier_height - 0.4, 0.14), stone_mat)
			_add_box(container, "PierCap_%d_%d" % [i, side], Vector3(x, pier_height - 0.12, z), Vector3(0.30, 0.22, 0.22), stone_mat)

	for b in range(bay_count):
		var mx := (float(b) + 0.5) * bay_spacing
		for side in [-1, 1]:
			var z := float(side) * half_w
			var inward := -float(side)
			if include_sconce_brackets:
				var g := Node3D.new()
				g.name = "SconceFixture_%d_%d" % [b, side]
				g.position = Vector3(mx, sconce_height, z + inward * 0.08)
				container.add_child(g)
				_add_box(g, "Plate", Vector3.ZERO, Vector3(0.12, 0.24, 0.03), iron_mat)
				_add_box(g, "Arm", Vector3(0, 0, inward * 0.12), Vector3(0.035, 0.035, 0.22), iron_mat)
				var bulb := MeshInstance3D.new()
				bulb.name = "LanternGlobe"
				var sm := SphereMesh.new()
				sm.radius = 0.065
				sm.height = 0.14
				bulb.mesh = sm
				bulb.material_override = glow_mat
				bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				bulb.position = Vector3(0, 0.08, inward * 0.20)
				g.add_child(bulb)
			if include_blind_frames:
				var frame_w := bay_spacing * 0.55
				_add_box(container, "BlindSill_%d_%d" % [b, side], Vector3(mx, 1.12, z + inward * 0.04), Vector3(frame_w, 0.07, 0.08), stone_mat)
				_add_box(container, "BlindHead_%d_%d" % [b, side], Vector3(mx, 2.75, z + inward * 0.04), Vector3(frame_w, 0.07, 0.08), stone_mat)


func _add_box(parent: Node3D, label: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = label
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
