@tool
class_name BallProp
extends RigidBody3D

const PropPhysicsProfile := preload("res://interactables/PropPhysicsProfile.gd")
@export var physics_profile: PropPhysicsProfile = preload("res://interactables/PropPhysicsProfile.tres")

const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
## Rollable 1900s brass-banded sphere prop in three physical size presets:
##   - "40x40": 0.40m diameter, carryable two-handed when both hands are empty.
##   - "80x80": 0.80m diameter, push-only rollable sphere.
##   - "120x120": 1.20m diameter, heavy push-only rollable sphere.

const ACADEMY_INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")

signal thrown_impacted(speed: float, collider: Node)

const DEFAULT_COLLISION_LAYER: int = 4
const DEFAULT_COLLISION_MASK: int = 5
const DROP_ROLL_SPEED: float = 1.2

const PRESETS: Dictionary = {
	"40x40": {
		"diameter": 0.40,
		"radius": 0.20,
		"mass": 4.0,
		"linear_damp": 0.35,
		"angular_damp": 0.45,
		"friction": 0.55,
		"bounce": 0.18,
		"continuous_cd": true,
		"carryable": true,
		"color": Color(0.56, 0.26, 0.16, 1.0),
		"roughness": 0.52,
		"metallic": 0.06,
	},
	"80x80": {
		"diameter": 0.80,
		"radius": 0.40,
		"mass": 22.0,
		"linear_damp": 0.45,
		"angular_damp": 0.55,
		"friction": 0.60,
		"bounce": 0.10,
		"continuous_cd": true,
		"carryable": false,
		"color": Color(0.28, 0.36, 0.46, 1.0),
		"roughness": 0.68,
		"metallic": 0.08,
	},
	"120x120": {
		"diameter": 1.20,
		"radius": 0.60,
		"mass": 60.0,
		"linear_damp": 0.55,
		"angular_damp": 0.65,
		"friction": 0.65,
		"bounce": 0.05,
		"continuous_cd": false,
		"carryable": false,
		"color": Color(0.22, 0.21, 0.20, 1.0),
		"roughness": 0.58,
		"metallic": 0.22,
	},
}

@export_enum("40x40", "80x80", "120x120") var size_preset: String = "40x40":
	set(value):
		var normalized := value if PRESETS.has(value) else "40x40"
		if size_preset == normalized and _built:
			return
		size_preset = normalized
		if is_node_ready():
			_rebuild_ball()

@export var title_key: String = "[ID:prop_ball_title]":
	set(value):
		title_key = value
		if is_node_ready():
			_sync_interactable()

@export var verb_key: String = "[ID:prop_ball_carry]":
	set(value):
		verb_key = value
		if is_node_ready():
			_sync_interactable()

var _built: bool = false
var _carried: bool = false
var _visual_root: Node3D = null
var _sphere_mesh_inst: MeshInstance3D = null
var _equator_band_inst: MeshInstance3D = null
var _meridian_band_inst: MeshInstance3D = null
var _collision_shape: CollisionShape3D = null
var _interactable: Node = null
var _ride_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _ride_ray_result: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var _throw_exception_gen: int = 0
var _active_throw_exception_rid: RID = RID()
var _thrower_node: Node = null
var _thrown_in_flight: bool = false
var _tracked_flight_velocity: Vector3 = Vector3.ZERO
var _tracked_flight_speed: float = 0.0
var _last_impact_speed: float = 0.0
var _saved_contact_monitor: bool = false
var _saved_max_contacts: int = 0
var _telemetry: Dictionary = {
	"prop_kind": &"ball",
	"size_preset": "40x40",
	"impact_speed": 0.0,
	"rolling_speed": 0.0,
	"angular_speed": 0.0,
	"in_flight": false,
	"carried": false,
	"audio_surface_hint": &"brass_wood_sphere",
}


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not Engine.is_editor_hint() and not freeze:
		_surface_impact.observe(self, state)


const SurfaceImpact := preload("res://framework/interaction/SurfaceImpact.gd")
var _surface_impact := SurfaceImpact.new()


func _ready() -> void:
	max_contacts_reported = maxi(8, max_contacts_reported)
	set_physics_process(false)
	if not is_in_group(&"pushable"):
		add_to_group(&"pushable")
	set_meta(&"whitebox_preserve", true)
	can_sleep = true
	if not _carried:
		collision_layer = DEFAULT_COLLISION_LAYER
		collision_mask = DEFAULT_COLLISION_MASK
	_rebuild_ball()


func get_preset_config() -> Dictionary:
	return PRESETS.get(size_preset, PRESETS["40x40"]) as Dictionary


func get_radius() -> float:
	return float(get_preset_config().get("radius", 0.20))


func get_diameter() -> float:
	return float(get_preset_config().get("diameter", 0.40))


func get_prop_kind() -> StringName:
	return &"ball"


func is_carryable() -> bool:
	return bool(get_preset_config().get("carryable", false))


func is_throwable() -> bool:
	return size_preset == "40x40"


func get_throw_profile() -> Dictionary:
	if not is_throwable():
		return {}
	return {
		"min_speed": 5.5,
		"max_speed": 10.5,
		"pitch_boost_deg": 12.0,
		"spin_rate": 8.5,
	}


func is_rideable() -> bool:
	return size_preset == "80x80" or size_preset == "120x120"


func get_push_profile() -> Dictionary:
	match size_preset:
		"80x80":
			return {
				"max_push_speed": 1.55,
				"sprint_speed_mult": 1.10,
				"push_accel": 8.5 / sqrt(physics_profile.mass_scale),
				"push_mass": mass,
				"rollable": true,
			}
		"120x120":
			return {
				"max_push_speed": 0.95,
				"sprint_speed_mult": 1.05,
				"push_accel": 4.5 / sqrt(physics_profile.mass_scale),
				"push_mass": mass,
				"rollable": true,
			}
		_:
			return {
				"max_push_speed": 2.55,
				"sprint_speed_mult": 1.15,
				"push_accel": 16.0 / sqrt(physics_profile.mass_scale),
				"push_mass": mass,
				"rollable": true,
			}


func get_ride_profile() -> Dictionary:
	match size_preset:
		"80x80":
			return {
				"max_speed": 4.6,
				"sprint_speed": 5.8,
				"accel": 9.5,
				"brake": 12.0,
				"turn_accel": 14.0,
				"coast_damp": 0.85,
				"mount_time": 0.28,
				"cam_height_bonus": 0.15,
				"cam_arm_bonus": 0.25,
				"pedal_anim_scale": 1.15,
			}
		"120x120":
			return {
				"max_speed": 5.6,
				"sprint_speed": 7.0,
				"accel": 6.2,
				"brake": 8.5,
				"turn_accel": 8.0,
				"coast_damp": 0.48,
				"mount_time": 0.36,
				"cam_height_bonus": 0.30,
				"cam_arm_bonus": 0.45,
				"pedal_anim_scale": 0.90,
			}
		_:
			return {}


func is_grounded_for_ride() -> bool:
	if not is_inside_tree():
		return false
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var r := get_radius()
	_ride_ray_query.from = global_position
	_ride_ray_query.to = global_position + Vector3.DOWN * (r + 0.08)
	_ride_ray_query.collision_mask = DEFAULT_COLLISION_MASK
	_ride_ray_query.exclude = [get_rid()]
	return world.direct_space_state.intersect_ray_into(_ride_ray_query, _ride_ray_result)


func apply_pedal_drive(wish_dir: Vector3, sprinting: bool, delta: float) -> void:
	if not is_rideable() or _carried or freeze or delta <= 0.0:
		return
	var prof := get_ride_profile()
	if prof.is_empty():
		return
	sleeping = false
	var r := maxf(get_radius(), 0.05)
	var grounded := is_grounded_for_ride()
	var v_horiz := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var wish_horiz := Vector3(wish_dir.x, 0.0, wish_dir.z)
	if wish_horiz.length_squared() > 0.0001:
		var w := wish_horiz.normalized()
		var target_max := float(prof["sprint_speed"]) if sprinting else float(prof["max_speed"])
		var v_along := v_horiz.dot(w)
		var v_lat := v_horiz - w * v_along
		var along_rate := (float(prof["brake"]) if v_along < 0.0 else float(prof["accel"])) * (1.0 if grounded else 0.35)
		var next_along := move_toward(v_along, target_max, along_rate * delta)
		var lat_rate := float(prof["turn_accel"]) * (1.0 if grounded else 0.30)
		var next_lat := v_lat.move_toward(Vector3.ZERO, lat_rate * delta)
		v_horiz = w * next_along + next_lat
	else:
		var coast_damp := float(prof["coast_damp"]) * (1.0 if grounded else 0.15)
		v_horiz *= exp(-coast_damp * delta)
		if v_horiz.length_squared() < 0.0009:
			v_horiz = Vector3.ZERO
	linear_velocity = Vector3(v_horiz.x, linear_velocity.y, v_horiz.z)
	if grounded:
		var omega_target := Vector3(v_horiz.z / r, 0.0, -v_horiz.x / r)
		var k := 1.0 - exp(-18.0 * delta)
		angular_velocity = angular_velocity.lerp(omega_target, k)


func is_carried() -> bool:
	return _carried


func get_interactable() -> Node:
	return _interactable


func get_carry_action_id() -> String:
	return "carry_ball::" + str(get_instance_id())


func resolve_title() -> String:
	return _resolve_localized_text(title_key)


func resolve_verb() -> String:
	return _resolve_localized_text(verb_key)


func make_inventory_item() -> Dictionary:
	var item := ITEM_DATA_SCRIPT.make_item(
		"ball_" + size_preset,
		resolve_title(),
		ITEM_DATA_SCRIPT.SIZE_LARGE,
		Vector2i(4, 4),
		"",
		0,
		"Two-handed rollable sphere (%s)" % size_preset,
		"",
		Vector2i.ZERO,
		false
	)
	item["category"] = "prop"
	item["grip_mode"] = "two_handed"
	item["requires_both_hands_empty"] = true
	item["grid_size"] = Vector2i(4, 4)
	item["allow_table_place"] = false
	item["size_preset"] = size_preset
	item["prop_instance_id"] = get_instance_id()
	return item


func set_carried_state(carried: bool) -> void:
	_carried = carried
	if carried:
		_clear_throw_collision_exception()
		_disarm_throw_impact_monitor()
		freeze = true
		collision_layer = 0
		collision_mask = 0
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
	else:
		collision_layer = DEFAULT_COLLISION_LAYER
		collision_mask = DEFAULT_COLLISION_MASK
		freeze = false
		sleeping = false
	_sync_interactable()


func get_last_impact_speed() -> float:
	return _last_impact_speed


func get_interaction_telemetry() -> Dictionary:
	_telemetry["prop_kind"] = &"ball"
	_telemetry["size_preset"] = size_preset
	_telemetry["impact_speed"] = _last_impact_speed
	_telemetry["rolling_speed"] = Vector2(linear_velocity.x, linear_velocity.z).length()
	_telemetry["angular_speed"] = angular_velocity.length()
	_telemetry["in_flight"] = _thrown_in_flight
	_telemetry["carried"] = _carried
	_telemetry["audio_surface_hint"] = &"brass_wood_sphere" if size_preset == "40x40" else &"heavy_stone_sphere"
	return _telemetry


func _physics_process(_delta: float) -> void:
	if not _thrown_in_flight:
		set_physics_process(false)
		return
	_tracked_flight_velocity = linear_velocity
	_tracked_flight_speed = linear_velocity.length()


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
	var impact_point := global_position
	if impact_vel.length_squared() > 0.0001:
		impact_point += impact_vel.normalized() * get_radius()
	var thrower_ref: Node = _thrower_node if is_instance_valid(_thrower_node) else null
	_last_impact_speed = impact_speed
	_disarm_throw_impact_monitor(true)
	_dispatch_cross_prop_impact(thrower_ref, body, impact_vel, impact_point)
	if not is_instance_valid(self):
		return
	thrown_impacted.emit(impact_speed, body if is_instance_valid(body) else null)


func apply_drop_roll_impulse(facing_forward: Vector3) -> void:
	if not facing_forward.is_finite():
		return
	var roll_dir := Vector3(facing_forward.x, 0.0, facing_forward.z)
	if roll_dir.length_squared() < 0.0001:
		return
	roll_dir = roll_dir.normalized()
	sleeping = false
	apply_central_impulse(roll_dir * DROP_ROLL_SPEED * mass)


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
	_thrower_node = thrower if is_instance_valid(thrower) else null
	collision_layer = DEFAULT_COLLISION_LAYER
	collision_mask = DEFAULT_COLLISION_MASK
	freeze = false
	sleeping = false
	if thrower_rid.is_valid() and is_inside_tree():
		var my_rid := get_rid()
		if my_rid.is_valid():
			PhysicsServer3D.body_add_collision_exception(my_rid, thrower_rid)
			_active_throw_exception_rid = thrower_rid
			var gen := _throw_exception_gen
			var clear_timer := get_tree().create_timer(0.15)
			clear_timer.timeout.connect(func() -> void:
				if is_instance_valid(self) and _throw_exception_gen == gen and my_rid.is_valid() and thrower_rid.is_valid():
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


func _rebuild_ball() -> void:
	_built = true
	var cfg := get_preset_config()
	var r := float(cfg["radius"])

	if is_rideable():
		if not is_in_group(&"rideable_ball"):
			add_to_group(&"rideable_ball")
	elif is_in_group(&"rideable_ball"):
		remove_from_group(&"rideable_ball")

	# Physics properties
	mass = float(cfg["mass"])
	linear_damp = float(cfg["linear_damp"])
	angular_damp = float(cfg["angular_damp"])
	continuous_cd = bool(cfg["continuous_cd"])
	can_sleep = true
	if not _carried:
		collision_layer = DEFAULT_COLLISION_LAYER
		collision_mask = DEFAULT_COLLISION_MASK

	var phys_mat := PhysicsMaterial.new()
	phys_mat.friction = float(cfg["friction"])
	phys_mat.bounce = float(cfg["bounce"])
	physics_profile.apply(self, phys_mat)
	physics_material_override = phys_mat

	# Centered sphere collision shape
	_collision_shape = get_node_or_null("CollisionShape") as CollisionShape3D
	if _collision_shape == null:
		_collision_shape = CollisionShape3D.new()
		_collision_shape.name = "CollisionShape"
		add_child(_collision_shape)
	var sphere_col := SphereShape3D.new()
	sphere_col.radius = r
	_collision_shape.shape = sphere_col
	_collision_shape.position = Vector3.ZERO

	# Visuals (Sphere + 2 perpendicular brass torus bands with radial offset to eliminate Z-fighting)
	_visual_root = get_node_or_null("VisualRoot") as Node3D
	if _visual_root == null:
		_visual_root = Node3D.new()
		_visual_root.name = "VisualRoot"
		add_child(_visual_root)
	_visual_root.set_meta(&"whitebox_preserve", true)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = (cfg["color"] as Color).lerp(Finish.porcelain, 0.17)
	body_mat.roughness = float(cfg["roughness"])
	body_mat.metallic = float(cfg["metallic"])

	var brass_mat := Finish.hardware()

	_sphere_mesh_inst = _ensure_mesh_child(_visual_root, "SphereBody")
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = r
	sphere_mesh.height = r * 2.0
	sphere_mesh.radial_segments = 32
	sphere_mesh.rings = 16
	_sphere_mesh_inst.mesh = sphere_mesh
	_sphere_mesh_inst.material_override = body_mat
	_sphere_mesh_inst.position = Vector3.ZERO

	var band_half_thickness := clampf(r * 0.032, 0.006, 0.016)
	var equator_center_r := r + band_half_thickness * 0.35
	var meridian_center_r := r + band_half_thickness * 0.72

	_equator_band_inst = _ensure_mesh_child(_visual_root, "BrassEquatorBand")
	var eq_torus := TorusMesh.new()
	eq_torus.inner_radius = equator_center_r - band_half_thickness
	eq_torus.outer_radius = equator_center_r + band_half_thickness
	eq_torus.rings = 36
	eq_torus.ring_segments = 14
	_equator_band_inst.mesh = eq_torus
	_equator_band_inst.material_override = brass_mat
	_equator_band_inst.position = Vector3.ZERO
	_equator_band_inst.rotation = Vector3.ZERO

	_meridian_band_inst = _ensure_mesh_child(_visual_root, "BrassMeridianBand")
	var mer_torus := TorusMesh.new()
	mer_torus.inner_radius = meridian_center_r - band_half_thickness
	mer_torus.outer_radius = meridian_center_r + band_half_thickness
	mer_torus.rings = 36
	mer_torus.ring_segments = 14
	_meridian_band_inst.mesh = mer_torus
	_meridian_band_inst.material_override = brass_mat
	_meridian_band_inst.position = Vector3.ZERO
	_meridian_band_inst.rotation = Vector3(PI * 0.5, 0.0, 0.0)

	_sync_interactable()


func _ensure_mesh_child(parent_node: Node3D, node_name: String) -> MeshInstance3D:
	var existing := parent_node.get_node_or_null(node_name) as MeshInstance3D
	if existing != null:
		existing.set_meta(&"whitebox_preserve", true)
		return existing
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.set_meta(&"whitebox_preserve", true)
	parent_node.add_child(mi)
	return mi


func _sync_interactable() -> void:
	_interactable = get_node_or_null("Interactable")
	if _interactable == null:
		_interactable = ACADEMY_INTERACTABLE_SCRIPT.new()
		_interactable.name = "Interactable"
		add_child(_interactable)

	var resolved_title := resolve_title()
	var resolved_verb := resolve_verb()
	_interactable.set("interactable_id", "ball_%s_%d" % [size_preset, get_instance_id()])
	_interactable.set("action_id", get_carry_action_id())
	_interactable.set("title_zh", resolved_title)
	_interactable.set("title_en", resolved_title)
	_interactable.set("verb_zh", resolved_verb)
	_interactable.set("verb_en", resolved_verb)
	_interactable.set("anchor_offset", Vector3(0.0, get_radius() + 0.14, 0.0))
	_interactable.set("enabled", is_carryable() and not _carried)


func _resolve_localized_text(key: String) -> String:
	if key.is_empty():
		return ""
	var translated: String = tr(key)
	if translated == key:
		translated = preload("res://framework/ui/R18n.gd").t(key)
	return translated if not translated.is_empty() else key
