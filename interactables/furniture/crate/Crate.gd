@tool
class_name Crate
extends RigidBody3D
## 1900s wooden crate interactable supporting two physical presets:
## - "40x40": 0.40m cube (8kg), carryable two-handed and placeable on GridTable (4x4 cells, zero offset).
## - "80x80": 0.80m cube (35kg), push-only heavy crate with upright angular locks.

const ACADEMY_INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")
const CRATE_SCENE_PATH := "res://interactables/furniture/crate/Crate.tscn"

@export_enum("40x40", "80x80") var size_preset: String = "40x40":
	set(v):
		var normalized := "80x80" if v == "80x80" else "40x40"
		if size_preset == normalized:
			return
		size_preset = normalized
		if is_node_ready():
			_rebuild_crate()

@export var title_key: String = "[ID:prop_crate_title]":
	set(v):
		title_key = v
		if is_node_ready():
			_sync_interactable()

@export var verb_key: String = "[ID:prop_crate_carry]":
	set(v):
		verb_key = v
		if is_node_ready():
			_sync_interactable()

var _visual_root: Node3D = null
var _collision_shape: CollisionShape3D = null
var _interactable: Node = null
var _carried: bool = false
var _table_placed: bool = false


func _enter_tree() -> void:
	if not is_in_group(&"pushable"):
		add_to_group(&"pushable")


func _ready() -> void:
	_rebuild_crate()


func get_crate_dimension() -> float:
	return 0.80 if size_preset == "80x80" else 0.40


func get_half_height() -> float:
	return get_crate_dimension() * 0.5


func is_carryable() -> bool:
	return size_preset == "40x40"


func is_table_placeable() -> bool:
	return size_preset == "40x40"


func get_table_footprint() -> Vector2i:
	return Vector2i(4, 4) if size_preset == "40x40" else Vector2i.ZERO


func is_carried() -> bool:
	return _carried


func is_table_placed() -> bool:
	return _table_placed


func get_push_profile() -> Dictionary:
	if size_preset == "80x80":
		return {
			"max_push_speed": 1.20,
			"sprint_speed_mult": 1.12,
			"push_accel": 6.5,
			"push_mass": 35.0,
			"rollable": false,
		}
	return {
		"max_push_speed": 2.35,
		"sprint_speed_mult": 1.08,
		"push_accel": 14.0,
		"push_mass": 8.0,
		"rollable": false,
	}


func resolve_title() -> String:
	if title_key.is_empty():
		return "Wooden Crate"
	var translated := tr(title_key)
	return translated if not translated.is_empty() else title_key


func resolve_verb() -> String:
	if verb_key.is_empty():
		return "Carry"
	var translated := tr(verb_key)
	return translated if not translated.is_empty() else verb_key


func get_interactable() -> Node:
	if is_instance_valid(_interactable):
		return _interactable
	return get_node_or_null("Interactable")


func make_inventory_item() -> Dictionary:
	if not is_carryable():
		return {}
	var item := ITEM_DATA_SCRIPT.make_item(
		"crate_40x40",
		resolve_title(),
		ITEM_DATA_SCRIPT.SIZE_LARGE,
		Vector2i(4, 4),
		"",
		0,
		"Carryable 40x40cm wooden crate (4x4 table footprint)",
		"",
		Vector2i.ZERO,
		true
	)
	item["grip_mode"] = "two_handed"
	item["requires_both_hands_empty"] = true
	item["grid_size"] = Vector2i(4, 4)
	item["table_footprint"] = Vector2i(4, 4)
	item["allow_table_place"] = true
	item["mesh_scene_path"] = CRATE_SCENE_PATH
	item["size_preset"] = size_preset
	item["category"] = "prop"
	item["prop_height"] = get_crate_dimension()
	return item


func set_carried_state(carried: bool) -> void:
	_carried = carried
	if carried:
		_table_placed = false
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		if is_instance_valid(_interactable):
			_interactable.set("enabled", false)
	else:
		collision_layer = 4
		collision_mask = 5
		freeze = false
		sleeping = false
		_sync_interactable()


func set_table_placed_state(placed: bool) -> void:
	_table_placed = placed
	if placed:
		_carried = false
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		collision_layer = 4
		collision_mask = 5
		if is_instance_valid(_interactable):
			_interactable.set("enabled", false)
	else:
		collision_layer = 4
		collision_mask = 5
		freeze = false
		sleeping = false
		_sync_interactable()


func _rebuild_crate() -> void:
	var dim := get_crate_dimension()
	_apply_physics_preset(dim)
	_ensure_collision_shape(dim)
	_rebuild_visuals(dim)
	_sync_interactable()


func _apply_physics_preset(dim: float) -> void:
	var half := dim * 0.5
	can_sleep = true
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, half, 0.0)

	var phys_mat := PhysicsMaterial.new()
	phys_mat.bounce = 0.0
	if size_preset == "80x80":
		mass = 35.0
		linear_damp = 3.5
		angular_damp = 8.0
		continuous_cd = false
		axis_lock_angular_x = true
		axis_lock_angular_z = true
		phys_mat.friction = 0.75
	else:
		mass = 8.0
		linear_damp = 2.5
		angular_damp = 4.0
		continuous_cd = true
		axis_lock_angular_x = false
		axis_lock_angular_z = false
		phys_mat.friction = 0.65
	physics_material_override = phys_mat

	if _carried:
		collision_layer = 0
		collision_mask = 0
	else:
		collision_layer = 4
		collision_mask = 5


func _ensure_collision_shape(dim: float) -> void:
	if not is_instance_valid(_collision_shape):
		_collision_shape = get_node_or_null("CrateCollision") as CollisionShape3D
	if not is_instance_valid(_collision_shape):
		_collision_shape = CollisionShape3D.new()
		_collision_shape.name = "CrateCollision"
		add_child(_collision_shape)
	var box := BoxShape3D.new()
	box.size = Vector3(dim, dim, dim)
	_collision_shape.shape = box
	_collision_shape.position = Vector3(0.0, dim * 0.5, 0.0)


func _rebuild_visuals(dim: float) -> void:
	if is_instance_valid(_visual_root):
		if _visual_root.get_parent() == self:
			remove_child(_visual_root)
		_visual_root.queue_free()
		_visual_root = null
	for child in get_children():
		if child.name == "CrateVisuals" or String(child.name).begins_with("CrateVisuals"):
			remove_child(child)
			child.queue_free()

	_visual_root = Node3D.new()
	_visual_root.name = "CrateVisuals"
	_visual_root.position = Vector3(0.0, dim * 0.5, 0.0)
	_visual_root.set_meta(&"whitebox_preserve", true)
	add_child(_visual_root)

	var walnut_mat := _make_mat(Color(0.24, 0.15, 0.09), 0.04, 0.68)
	var pine_mat := _make_mat(Color(0.62, 0.44, 0.25), 0.02, 0.78)
	var slat_mat := _make_mat(Color(0.53, 0.36, 0.19), 0.02, 0.74)
	var iron_mat := _make_mat(Color(0.18, 0.19, 0.21), 0.82, 0.40)

	var half := dim * 0.5
	var rail_w := dim * 0.12
	var recess := dim * 0.026
	var inner := dim - recess * 2.0
	var edge_off := half - rail_w * 0.5
	var span := dim - rail_w * 2.0

	# 1. Recessed pine inner core (all 6 faces strictly inside outer walnut frame -> zero Z-fighting)
	_add_mesh_box(_visual_root, "PineCore", Vector3(inner, inner, inner), Vector3.ZERO, pine_mat)

	# 2. 12 non-overlapping dark walnut frame strips (4 vertical posts + 4 X-rails + 4 Z-rails)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var tag := "%s%s" % ["E" if sx > 0.0 else "W", "S" if sz > 0.0 else "N"]
			_add_mesh_box(
				_visual_root,
				"Post_%s" % tag,
				Vector3(rail_w, dim, rail_w),
				Vector3(sx * edge_off, 0.0, sz * edge_off),
				walnut_mat
			)

	for sy in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var tag := "%s%s" % ["T" if sy > 0.0 else "B", "S" if sz > 0.0 else "N"]
			_add_mesh_box(
				_visual_root,
				"RailX_%s" % tag,
				Vector3(span, rail_w, rail_w),
				Vector3(0.0, sy * edge_off, sz * edge_off),
				walnut_mat
			)

	for sy in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			var tag := "%s%s" % ["T" if sy > 0.0 else "B", "E" if sx > 0.0 else "W"]
			_add_mesh_box(
				_visual_root,
				"RailZ_%s" % tag,
				Vector3(rail_w, rail_w, span),
				Vector3(sx * edge_off, sy * edge_off, 0.0),
				walnut_mat
			)

	# 3. Recessed horizontal side slats (strictly between inner core and outer frame face)
	var slat_t := recess * 0.55
	var slat_w := span - 0.004
	var slat_h := rail_w * 0.62
	var slat_out := inner * 0.5 + slat_t * 0.5
	var slat_ys: Array[float] = []
	if size_preset == "80x80":
		slat_ys.append(-dim * 0.14)
		slat_ys.append(dim * 0.14)
	else:
		slat_ys.append(0.0)
	for idx in range(slat_ys.size()):
		var sy_pos := slat_ys[idx]
		_add_mesh_box(_visual_root, "Slat_N_%d" % idx, Vector3(slat_w, slat_h, slat_t), Vector3(0.0, sy_pos, -slat_out), slat_mat)
		_add_mesh_box(_visual_root, "Slat_S_%d" % idx, Vector3(slat_w, slat_h, slat_t), Vector3(0.0, sy_pos, slat_out), slat_mat)
		_add_mesh_box(_visual_root, "Slat_W_%d" % idx, Vector3(slat_t, slat_h, slat_w), Vector3(-slat_out, sy_pos, 0.0), slat_mat)
		_add_mesh_box(_visual_root, "Slat_E_%d" % idx, Vector3(slat_t, slat_h, slat_w), Vector3(slat_out, sy_pos, 0.0), slat_mat)

	# 4. Corner iron rivets (proud of outer frame by 0.003m -> crisp highlight, zero Z-fighting)
	var rivet_size := maxf(0.012, dim * 0.032)
	var rivet_thick := 0.006
	var rivet_inset := half - rail_w * 0.5
	var rivet_face := half + rivet_thick * 0.5
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var ctag := "%s%s%s" % ["E" if sx > 0.0 else "W", "T" if sy > 0.0 else "B", "S" if sz > 0.0 else "N"]
				_add_mesh_box(
					_visual_root,
					"RivetZ_%s" % ctag,
					Vector3(rivet_size, rivet_size, rivet_thick),
					Vector3(sx * rivet_inset, sy * rivet_inset, sz * rivet_face),
					iron_mat
				)
				_add_mesh_box(
					_visual_root,
					"RivetX_%s" % ctag,
					Vector3(rivet_thick, rivet_size, rivet_size),
					Vector3(sx * rivet_face, sy * rivet_inset, sz * rivet_inset),
					iron_mat
				)
				if sy > 0.0:
					_add_mesh_box(
						_visual_root,
						"RivetY_%s" % ctag,
						Vector3(rivet_size, rivet_thick, rivet_size),
						Vector3(sx * rivet_inset, rivet_face, sz * rivet_inset),
						iron_mat
					)


func _sync_interactable() -> void:
	if not is_instance_valid(_interactable):
		_interactable = get_node_or_null("Interactable")
	if not is_instance_valid(_interactable):
		_interactable = ACADEMY_INTERACTABLE_SCRIPT.new()
		_interactable.name = "Interactable"
		add_child(_interactable)

	var resolved_title := resolve_title()
	var resolved_verb := resolve_verb()
	_interactable.set("title_zh", resolved_title)
	_interactable.set("title_en", resolved_title)
	_interactable.set("verb_zh", resolved_verb)
	_interactable.set("verb_en", resolved_verb)
	_interactable.set("anchor_offset", Vector3(0.0, get_crate_dimension() + 0.08, 0.0))

	if is_carryable():
		_interactable.set("interactable_id", "crate_%d" % get_instance_id())
		_interactable.set("action_id", "carry_crate::%d" % get_instance_id())
		_interactable.set("enabled", not _carried and not _table_placed)
	else:
		_interactable.set("interactable_id", "crate_heavy_%d" % get_instance_id())
		_interactable.set("action_id", "")
		_interactable.set("enabled", false)


static func _make_mat(albedo: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


static func _add_mesh_box(
	parent: Node,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi
