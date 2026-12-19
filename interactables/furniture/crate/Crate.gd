@tool
class_name Crate
extends RigidBody3D

const PropPhysicsProfile := preload("res://interactables/PropPhysicsProfile.gd")
@export var physics_profile: PropPhysicsProfile = preload("res://interactables/PropPhysicsProfile.tres")

const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
## 1900s wooden crate interactable supporting two physical presets:
## - "40x40": 0.40m cube (8kg), carryable two-handed and placeable on GridTable (4x4 cells, zero offset).
## - "80x80": heavy two-handed cargo and a stable climbing step.

const ACADEMY_INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")
const PlacementSurface := preload("res://framework/interaction/PlacementSurface.gd")
const CRATE_SCENE_PATH := "res://interactables/furniture/crate/Crate.tscn"
const FeelFeedback := preload("res://framework/player/GameFeelFeedback.gd")

signal thrown_impacted(speed: float, collider: Node)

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
var _throw_exception_gen: int = 0
var _active_throw_exception_rid: RID = RID()
var _thrower_node: Node = null
var _thrown_in_flight: bool = false
var _tracked_flight_velocity: Vector3 = Vector3.ZERO
var _tracked_flight_speed: float = 0.0
var _last_impact_speed: float = 0.0
var _saved_contact_monitor: bool = false
var _saved_max_contacts: int = 0
var _squash_spring: FeelFeedback.SquashSpring3D = FeelFeedback.SquashSpring3D.new(Vector3.ONE, 5.2, 0.42, 1.2)
var _squash_active: bool = false
var _prev_lin_vel: Vector3 = Vector3.ZERO
var _telemetry: Dictionary = {
	"prop_kind": &"crate",
	"size_preset": "40x40",
	"impact_speed": 0.0,
	"rolling_speed": 0.0,
	"angular_speed": 0.0,
	"in_flight": false,
	"carried": false,
	"table_placed": false,
	"audio_surface_hint": &"wood_crate",
}


func _enter_tree() -> void:
	if not is_in_group(&"pushable"):
		add_to_group(&"pushable")


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not Engine.is_editor_hint() and not freeze:
		_surface_impact.observe(self, state)


const SurfaceImpact := preload("res://framework/interaction/SurfaceImpact.gd")
var _surface_impact := SurfaceImpact.new()


func _ready() -> void:
	max_contacts_reported = maxi(8, max_contacts_reported)
	set_physics_process(not Engine.is_editor_hint())
	_rebuild_crate()


func get_prop_kind() -> StringName:
	return &"crate"


func get_crate_dimension() -> float:
	return 0.80 if size_preset == "80x80" else 0.40


func get_half_height() -> float:
	return get_crate_dimension() * 0.5


func is_carryable() -> bool:
	return true


func can_mantle(push_velocity := Vector3.ZERO) -> bool:
	return size_preset == "80x80" and is_stable_base(push_velocity)


func is_stable_base(push_velocity := Vector3.ZERO) -> bool:
	# Only the player's own controlled slide may be stopped to start a climb.
	var drift := linear_velocity
	if not push_velocity.is_zero_approx():
		var axis := push_velocity.normalized()
		drift -= axis * clampf(drift.dot(axis), 0.0, push_velocity.length())
	return not freeze and not _carried and not _table_placed \
		and global_basis.y.y > 0.98 and drift.length_squared() < 0.09 and angular_velocity.length_squared() < 0.09


func configure_placement(surface: PlacementSurface, actor: Node) -> void:
	var width := get_crate_dimension()
	surface.grid(global_transform.translated_local(Vector3.UP * width), Vector2.ONE * width, Vector2.ONE * 0.10)
	surface.enabled = actor.held_two_handed is Crate and surface.size.x <= width + 0.001 and is_stable_base()
	if not surface.enabled:
		return
	# Loose stacks have no persistent slots. Trace the live supports so moving
	# or knocking a box away immediately changes the tier.
	var supports: Array[RigidBody3D] = [self]
	var base := self
	var space := get_world_3d().direct_space_state
	var probe := PhysicsRayQueryParameters3D.new()
	probe.collision_mask = 5
	while supports.size() < PlacementSurface.STACK_LIMIT:
		probe.from = base.global_position + Vector3.UP * 0.05
		probe.to = base.global_position - Vector3.UP * 0.035
		probe.exclude = [base.get_rid()]
		var below := space.intersect_ray(probe).get("collider") as Crate
		if not below or below in supports:
			break
		if not below.is_stable_base():
			surface.enabled = false
			return
		supports.append(below)
		base = below
	surface.ignore_for_reach(supports)
	var level := PlacementSurface.above({"tier": supports.size() - 1, "rise": 0.0, "height": width, "stackable": true})
	for i in surface.count():
		surface.set_level(i, Vector2(level.x, 0.0))


func is_throwable() -> bool:
	return size_preset == "40x40"


func get_throw_profile() -> Dictionary:
	if not is_throwable():
		return {}
	return {
		"min_speed": 3.8,
		"max_speed": 7.0,
		"pitch_boost_deg": 9.0,
		"spin_rate": 2.5,
	}


func is_table_placeable() -> bool:
	return get_table_footprint() != Vector2i.ZERO


func get_table_footprint() -> Vector2i:
	return Vector2i.ONE * roundi(get_crate_dimension() / 0.1)


func is_carried() -> bool:
	return _carried


func is_table_placed() -> bool:
	return _table_placed


func get_push_profile() -> Dictionary:
	if size_preset == "80x80":
		return {
			"max_push_speed": 1.20,
			"sprint_speed_mult": 1.12,
			"push_accel": 6.5 / sqrt(physics_profile.mass_scale),
			"push_mass": mass,
			"rollable": false,
		}
	return {
		"max_push_speed": 2.35,
		"sprint_speed_mult": 1.08,
		"push_accel": 14.0 / sqrt(physics_profile.mass_scale),
		"push_mass": mass,
		"rollable": false,
	}


func resolve_title() -> String:
	if title_key.is_empty():
		return "Wooden Crate"
	var translated := tr(title_key)
	if translated == title_key:
		translated = preload("res://framework/ui/R18n.gd").t(title_key)
	return translated if not translated.is_empty() else title_key


func resolve_verb() -> String:
	if verb_key.is_empty():
		return "Carry"
	var translated := tr(verb_key)
	if translated == verb_key:
		translated = preload("res://framework/ui/R18n.gd").t(verb_key)
	return translated if not translated.is_empty() else verb_key


func get_interactable() -> Node:
	if is_instance_valid(_interactable):
		return _interactable
	return get_node_or_null("Interactable")


func make_inventory_item() -> Dictionary:
	if not is_carryable():
		return {}
	var cells := get_table_footprint()
	var item := ITEM_DATA_SCRIPT.make_item(
		"crate_" + size_preset,
		resolve_title(),
		ITEM_DATA_SCRIPT.SIZE_LARGE,
		cells,
		"",
		0,
		"双手木箱 %s cm" % size_preset,
		"",
		Vector2i.ZERO,
		true
	)
	item["grip_mode"] = "two_handed"
	item["requires_both_hands_empty"] = true
	item["grid_size"] = cells
	item["table_footprint"] = cells
	item["allow_table_place"] = is_table_placeable()
	item["mesh_scene_path"] = CRATE_SCENE_PATH
	item["size_preset"] = size_preset
	item["category"] = "prop"
	item["prop_instance_id"] = get_instance_id()
	item["prop_height"] = get_crate_dimension()
	item["supports_stack"] = true
	return item


func set_carried_state(carried: bool) -> void:
	_carried = carried
	if carried:
		_clear_throw_collision_exception()
		_disarm_throw_impact_monitor()
		_table_placed = false
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		_squash_active = false
		_squash_spring.reset(_visual_root)
		_prev_lin_vel = Vector3.ZERO
		if is_instance_valid(_interactable):
			_interactable.set("enabled", false)
		if not Engine.is_editor_hint() and is_inside_tree():
			FeelFeedback.latch(self, global_position, &"impact_wood", 0.36 if size_preset == "80x80" else 0.24, Vector3.UP, {"mass_kg": mass})
	else:
		collision_layer = 4
		collision_mask = 5
		freeze = false
		sleeping = false
		if not Engine.is_editor_hint():
			set_physics_process(true)
		_sync_interactable()


func set_table_placed_state(placed: bool) -> void:
	_table_placed = placed
	if placed:
		_clear_throw_collision_exception()
		_disarm_throw_impact_monitor()
		_carried = false
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		collision_layer = 4
		collision_mask = 5
		_prev_lin_vel = Vector3.ZERO
		if is_instance_valid(_interactable):
			_interactable.set("enabled", false)
		if not Engine.is_editor_hint() and is_inside_tree():
			_squash_spring.impulse(-0.10 if size_preset == "80x80" else -0.08)
			_squash_active = true
			set_physics_process(true)
			FeelFeedback.latch(self, global_position, &"impact_wood", 0.34, Vector3.DOWN, {"mass_kg": mass})
	else:
		collision_layer = 4
		collision_mask = 5
		freeze = false
		sleeping = false
		if not Engine.is_editor_hint():
			set_physics_process(true)
		_sync_interactable()


func get_last_impact_speed() -> float:
	return _last_impact_speed


func get_interaction_telemetry() -> Dictionary:
	_telemetry["prop_kind"] = &"crate"
	_telemetry["size_preset"] = size_preset
	_telemetry["impact_speed"] = _last_impact_speed
	_telemetry["rolling_speed"] = Vector2(linear_velocity.x, linear_velocity.z).length()
	_telemetry["angular_speed"] = angular_velocity.length()
	_telemetry["in_flight"] = _thrown_in_flight
	_telemetry["carried"] = _carried
	_telemetry["table_placed"] = _table_placed
	_telemetry["audio_surface_hint"] = &"wood_crate" if size_preset == "40x40" else &"heavy_wood_crate"
	return _telemetry


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _thrown_in_flight:
		_tracked_flight_velocity = linear_velocity
		_tracked_flight_speed = linear_velocity.length()
	elif not _carried and not freeze and not sleeping:
		var dv := linear_velocity - _prev_lin_vel
		var impact_dv := dv.length()
		if impact_dv >= 1.35 and (_prev_lin_vel.y < -0.85 or impact_dv >= 2.2):
			_trigger_wood_impact_feedback(impact_dv, global_position + Vector3.UP * get_half_height(), dv.normalized())
	_prev_lin_vel = linear_velocity if (not _carried and not freeze) else Vector3.ZERO
	if _squash_active:
		_squash_active = _squash_spring.step(_visual_root, delta)
	if not _thrown_in_flight and not _squash_active and (sleeping or freeze or _carried):
		set_physics_process(false)


func _trigger_wood_impact_feedback(impact_speed: float, impact_point: Vector3, normal: Vector3 = Vector3.UP) -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	var heavy := size_preset == "80x80"
	FeelFeedback.impact(self, impact_point, impact_speed, null, {
		"material_id": &"wood",
		"mass_kg": mass,
		"squash_spring": _squash_spring,
		"trauma_mult": 1.15 if heavy else 0.72,
		"normal": normal,
		"allow_hitstop": heavy,
	})
	_squash_active = true
	set_physics_process(true)


func _clear_throw_collision_exception() -> void:
	_throw_exception_gen += 1
	if _active_throw_exception_rid.is_valid():
		var my_rid := get_rid()
		if my_rid.is_valid():
			PhysicsServer3D.body_remove_collision_exception(my_rid, _active_throw_exception_rid)
		_active_throw_exception_rid = RID()


func _restore_contacts() -> void:
	if not _thrown_in_flight:
		contact_monitor = _saved_contact_monitor
		max_contacts_reported = _saved_max_contacts


func _disarm_throw_impact_monitor(in_contact := false) -> void:
	if _thrown_in_flight:
		_thrown_in_flight = false
		if in_contact:
			_restore_contacts.call_deferred()
		else:
			_restore_contacts()
	_thrower_node = null
	if not _squash_active and (sleeping or freeze or _carried):
		set_physics_process(false)


func _exit_tree() -> void:
	_clear_throw_collision_exception()
	_disarm_throw_impact_monitor()


func _dispatch_cross_prop_impact(thrower_ref: Node, body: Node, impact_velocity: Vector3, impact_point: Vector3) -> void:
	if not is_instance_valid(body):
		return
	var safe_thrower: Node = thrower_ref if is_instance_valid(thrower_ref) else null
	var cursor: Node = body
	for _depth in range(3):
		if not is_instance_valid(cursor) or not is_instance_valid(self):
			return
		if cursor.has_method("on_thrown_prop_impact"):
			cursor.call("on_thrown_prop_impact", safe_thrower, self, impact_velocity, impact_point, mass)
			return
		cursor = cursor.get_parent()


func finish_throw_on_surface(surface: Node3D) -> void:
	_on_thrown_body_entered(surface)


func _on_thrown_body_entered(body: Node) -> void:
	if not _thrown_in_flight or not is_instance_valid(body):
		return
	if _active_throw_exception_rid.is_valid() and body is CollisionObject3D:
		if (body as CollisionObject3D).get_rid() == _active_throw_exception_rid:
			return
	var safe_lin: Vector3 = linear_velocity if linear_velocity.is_finite() else Vector3.ZERO
	var safe_tracked: Vector3 = _tracked_flight_velocity if _tracked_flight_velocity.is_finite() else Vector3.ZERO
	var impact_vel := safe_tracked if safe_tracked.length_squared() >= safe_lin.length_squared() else safe_lin
	var impact_speed := maxf(_tracked_flight_speed if is_finite(_tracked_flight_speed) else 0.0, impact_vel.length())
	var impact_point := global_position + Vector3.UP * get_half_height()
	var thrower_ref: Node = _thrower_node if is_instance_valid(_thrower_node) else null
	_last_impact_speed = impact_speed
	_trigger_wood_impact_feedback(impact_speed, impact_point, (-impact_vel.normalized()) if impact_vel.length_squared() > 0.001 else Vector3.UP)
	_disarm_throw_impact_monitor(true)
	_dispatch_cross_prop_impact(thrower_ref, body, impact_vel, impact_point)
	if not is_instance_valid(self):
		return
	thrown_impacted.emit(impact_speed, body if is_instance_valid(body) else null)


func apply_throw_impulse(
	launch_velocity: Vector3,
	angular_vel: Vector3 = Vector3.ZERO,
	thrower_rid: RID = RID(),
	thrower: Node = null
) -> void:
	if not is_throwable() or not launch_velocity.is_finite():
		return
	var safe_ang: Vector3 = angular_vel if angular_vel.is_finite() else Vector3.ZERO
	_clear_throw_collision_exception()
	_disarm_throw_impact_monitor()
	_carried = false
	_table_placed = false
	_thrower_node = thrower if is_instance_valid(thrower) else null
	collision_layer = 4
	collision_mask = 5
	freeze = false
	sleeping = false
	if thrower_rid.is_valid() and is_inside_tree():
		var my_rid := get_rid()
		if my_rid.is_valid():
			PhysicsServer3D.body_add_collision_exception(my_rid, thrower_rid)
			_active_throw_exception_rid = thrower_rid
			var gen := _throw_exception_gen
			var thrower_ref := _thrower_node
			var clear_timer := get_tree().create_timer(0.15)
			clear_timer.timeout.connect(func() -> void:
				if is_instance_valid(self) and _throw_exception_gen == gen and my_rid.is_valid() and thrower_rid.is_valid():
					if thrower_ref == null or is_instance_valid(thrower_ref):
						PhysicsServer3D.body_remove_collision_exception(my_rid, thrower_rid)
					if _active_throw_exception_rid == thrower_rid:
						_active_throw_exception_rid = RID()
			)
	_saved_contact_monitor = contact_monitor
	_saved_max_contacts = max_contacts_reported
	contact_monitor = true
	max_contacts_reported = maxi(max_contacts_reported, 4)
	if not body_entered.is_connected(_on_thrown_body_entered):
		body_entered.connect(_on_thrown_body_entered)
	_last_impact_speed = 0.0
	_tracked_flight_velocity = launch_velocity
	_tracked_flight_speed = launch_velocity.length()
	_thrown_in_flight = true
	set_physics_process(true)
	linear_velocity = launch_velocity
	angular_velocity = safe_ang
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
		_squash_spring.configure(4.2, 0.48, 1.05)
		mass = 35.0
		linear_damp = 3.2
		angular_damp = 8.0
		continuous_cd = false
		axis_lock_angular_x = true
		axis_lock_angular_z = true
		phys_mat.friction = 0.75
	else:
		_squash_spring.configure(5.6, 0.38, 1.25)
		mass = 8.0
		linear_damp = 2.35
		angular_damp = 4.0
		continuous_cd = true
		axis_lock_angular_x = false
		axis_lock_angular_z = false
		phys_mat.friction = 0.65
	physics_profile.apply(self, phys_mat)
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


func set_stack_pose(offset: Vector3, lean: Vector3, twist: float) -> void:
	if not is_instance_valid(_visual_root):
		return
	_squash_active = false
	_squash_spring.reset(_visual_root)
	var tilt := Basis.from_euler(Vector3(lean.z, twist, -lean.x))
	_visual_root.transform = Transform3D(tilt, offset + tilt.y * get_half_height())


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

	var walnut_mat := Finish.wood(Finish.frame)
	var pine_mat := Finish.wood(Finish.board)
	var slat_mat := Finish.wood(Finish.timber)
	var iron_mat := Finish.finish(Finish.iron, 0.69, 0.46)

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

	_interactable.set("interactable_id", "crate_%d" % get_instance_id())
	_interactable.set("action_id", "carry_crate::%d" % get_instance_id())
	_interactable.set("enabled", not _carried and not _table_placed)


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
