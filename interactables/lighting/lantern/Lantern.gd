@tool
class_name Lantern
extends InteractablePropBase

signal lamp_toggled(enabled: bool)
signal belt_mount_changed(mounted: bool)
signal lit_targets_changed(lit_nodes: Array)

const SpringMath := preload("res://framework/math/SecondOrderDynamics.gd")
const LIT_GROUP: StringName = &"lit_objects"
const META_LIT: StringName = &"lit_by_lamp"
const META_INTENSITY: StringName = &"lit_intensity"
const META_SOURCE: StringName = &"lit_source"

@export var is_on: bool = true:
	set(value):
		is_on = value
		var target_state := "on" if is_on else "off"
		if visual_state != target_state:
			visual_state = target_state
		_apply_lamp_visuals()
		if not Engine.is_editor_hint() and is_inside_tree():
			force_rescan()

@export_range(0.5, 8.0, 0.1) var light_radius: float = 2.2:
	set(value):
		light_radius = maxf(value, 0.25)
		_apply_lamp_visuals()
		if not Engine.is_editor_hint() and is_inside_tree():
			force_rescan()

@export var belt_light_radius_mult: float = 0.78:
	set(value):
		if is_nan(value) or is_inf(value):
			return
		belt_light_radius_mult = clampf(value, 0.1, 2.0)
		_target_radius_mult = belt_light_radius_mult if _belt_mounted else 1.0
		if Engine.is_editor_hint() or not is_inside_tree():
			_current_radius_mult = _target_radius_mult
		_apply_lamp_visuals()
		if not Engine.is_editor_hint() and is_inside_tree():
			request_rescan()

@export_range(0.2, 4.0, 0.05) var omni_attenuation: float = 2.0:
	set(value):
		omni_attenuation = value
		_apply_lamp_visuals()

@export var light_energy: float = 2.8:
	set(value):
		light_energy = value
		_apply_lamp_visuals()

@export var light_color: Color = Color(1.0, 0.80, 0.50, 1.0):
	set(value):
		light_color = value
		_apply_lamp_visuals()

@export_group("Detection")
@export var target_group: StringName = &"lightable"
@export var occlusion_mask: int = 1
@export_range(0.016, 0.5, 0.005, "suffix:s") var scan_interval: float = 0.065

## Synced alias for ShoulderPlayer3D.set_lantern_lit (`held_lantern.lit = ...`).
var lit: bool:
	get:
		return is_on
	set(value):
		set_lamp_on(value)

var _visual_root: Node3D
var _base_body: StaticBody3D
var _omni_light: OmniLight3D
var _glass_mat: StandardMaterial3D
var _flame_mat: StandardMaterial3D
var _own_rids: Array[RID] = []
var _carrier_rid: RID = RID()
var _lit_targets: Dictionary = {}
var _scratch_new_lit: Dictionary = {}
var _scratch_exclude_rids: Array[RID] = []
var _ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _ray_result: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var _scan_accum: float = 0.0
var _pending_rescans: int = 0
var _belt_mounted: bool = false
var _table_placed: bool = false
var _current_radius_mult: float = 1.0
var _target_radius_mult: float = 1.0
var _belt_sway_phase: float = 0.0
var _flame_breath_phase: float = 0.0
var _flame_ramp_spring: SpringMath = SpringMath.new(5.0, 0.88, 0.12, 1.0)
var _flame_level: float = 1.0
var _smoothed_planar_speed: float = 0.0
var _prev_world_pos: Vector3 = Vector3.ZERO
var _has_prev_world_pos: bool = false
var _prev_vel_y: float = 0.0
var _jolt_energy: float = 0.0
var _jolt_tilt: Vector2 = Vector2.ZERO
var _clink_impulse: float = 0.0
var _haptic_impulse: float = 0.0
var _interaction_telemetry: Dictionary = {
	"kind": &"lantern",
	"active": false,
	"intensity": 0.0,
	"speed": 0.0,
	"audio": &"",
	"haptic_impulse": 0.0,
}

const _RADIUS_LERP_SPEED: float = 8.0
const _BELT_SWAY_RETURN_SPEED: float = 10.0
const _BELT_SPEED_FILTER_RATE: float = 12.0
const _BELT_TELEPORT_DIST_SQ: float = 2.25
const _BELT_IDLE_SWAY_RAD: float = 0.012
const _BELT_WALK_SWAY_RAD: float = 0.048
const _BELT_SPRINT_SWAY_RAD: float = 0.078
const _BELT_BREATH_AMP: float = 0.018
const _JOLT_DECAY_RATE: float = 7.5
const _CLINK_DECAY_RATE: float = 9.0
const _JOLT_ACCEL_THRESHOLD: float = 2.2


func _enter_tree() -> void:
	_has_prev_world_pos = false
	_smoothed_planar_speed = 0.0
	_prev_vel_y = 0.0
	if not Engine.is_editor_hint() and _belt_mounted:
		set_physics_process(true)
		call_deferred(&"request_rescan")


func _ready() -> void:
	prop_material = &"brass"
	if title_key.is_empty() or title_key == DEFAULT_TITLE_KEY:
		title_key = "[ID:prop_lantern_title]"
	if verb_key.is_empty() or verb_key == DEFAULT_VERB_KEY:
		verb_key = "[ID:prop_lantern_verb]"
	visual_state = "on" if is_on else "off"
	_flame_level = 1.0 if is_on else 0.0
	_flame_ramp_spring.reset(_flame_level, 0.0)
	super._ready()
	_apply_lamp_visuals()
	if not Engine.is_editor_hint():
		_prev_world_pos = global_position
		_has_prev_world_pos = true
		set_physics_process(true)
		call_deferred(&"force_rescan")


func _exit_tree() -> void:
	_has_prev_world_pos = false
	_smoothed_planar_speed = 0.0
	_prev_vel_y = 0.0
	_jolt_energy = 0.0
	_jolt_tilt = Vector2.ZERO
	_clink_impulse = 0.0
	_haptic_impulse = 0.0
	_scan_accum = 0.0
	_pending_rescans = 0
	if not Engine.is_editor_hint():
		_clear_all_tags()


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)
	_own_rids.clear()

	var brass_dark := Finish.finish(Finish.antique, 0.70, 0.39)
	var brass_bright := Finish.hardware()
	var iron_grip := Finish.finish(Finish.iron, 0.69, 0.46)

	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color(1.0, 0.88, 0.66, 0.72)
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.roughness = 0.14
	_glass_mat.metallic = 0.04
	_glass_mat.emission_enabled = true
	_glass_mat.emission = Color(1.0, 0.78, 0.42)
	_glass_mat.emission_energy_multiplier = 1.65

	_flame_mat = _make_mat(Color(1.0, 0.90, 0.60), 3.4, 0.0, 0.15)

	# Bottom-center pivot collision cylinder (disabled while carried in hand)
	_base_body = StaticBody3D.new()
	_base_body.name = "BaseBody"
	_base_body.set_meta(&"whitebox_preserve", true)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.075
	shape.height = 0.30
	col.shape = shape
	col.position = Vector3(0.0, 0.15, 0.0)
	_base_body.add_child(col)
	_visual_root.add_child(_base_body)
	_own_rids.append(_base_body.get_rid())

	var no_shadow_parts: Array[MeshInstance3D] = []

	# 1. Octagonal brass base & oil reservoir (strictly stacked, zero Z-fighting)
	# y: 0.000 .. 0.022
	no_shadow_parts.append(_add_cyl(_visual_root, "BaseFoot", 0.068, 0.076, 0.022, Vector3(0.0, 0.011, 0.0), brass_dark, 8))
	# y: 0.022 .. 0.066
	no_shadow_parts.append(_add_cyl(_visual_root, "FuelTank", 0.062, 0.070, 0.044, Vector3(0.0, 0.044, 0.0), brass_bright, 8))
	# y: 0.066 .. 0.080
	no_shadow_parts.append(_add_cyl(_visual_root, "TankCollar", 0.056, 0.060, 0.014, Vector3(0.0, 0.073, 0.0), brass_dark, 12))

	# 2. Inner burner wick & warm flame core
	no_shadow_parts.append(_add_cyl(_visual_root, "WickBurner", 0.014, 0.018, 0.022, Vector3(0.0, 0.091, 0.0), brass_dark, 10))
	var flame := MeshInstance3D.new()
	flame.name = "FlameCore"
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.016
	flame_mesh.height = 0.044
	flame.mesh = flame_mesh
	flame.position = Vector3(0.0, 0.138, 0.0)
	flame.material_override = _flame_mat
	flame.set_meta(&"whitebox_preserve", true)
	_visual_root.add_child(flame)
	no_shadow_parts.append(flame)

	# 3. Warm glowing glass chimney cylinder (y: 0.080 .. 0.218)
	no_shadow_parts.append(_add_cyl(_visual_root, "GlassChimney", 0.045, 0.048, 0.138, Vector3(0.0, 0.149, 0.0), _glass_mat, 18))

	# 4. Four thin vertical brass cage guards (r = 0.058, clear of glass r = 0.048)
	for i in range(4):
		var angle := deg_to_rad(45.0 + float(i) * 90.0)
		var gx := cos(angle) * 0.058
		var gz := sin(angle) * 0.058
		no_shadow_parts.append(_add_cyl(_visual_root, "CageGuard_%d" % i, 0.0032, 0.0032, 0.140, Vector3(gx, 0.149, gz), brass_bright, 8))
	no_shadow_parts.append(_add_torus(_visual_root, "CageMidRing", 0.055, 0.060, Vector3(0.0, 0.149, 0.0), brass_dark))

	# 5. Brass top cap & vented chimney hood (y: 0.218 .. 0.282)
	no_shadow_parts.append(_add_cyl(_visual_root, "TopBrim", 0.062, 0.066, 0.012, Vector3(0.0, 0.224, 0.0), brass_dark, 12))
	no_shadow_parts.append(_add_cyl(_visual_root, "VentDome", 0.036, 0.056, 0.034, Vector3(0.0, 0.247, 0.0), brass_bright, 12))
	no_shadow_parts.append(_add_cyl(_visual_root, "CapFinial", 0.018, 0.028, 0.018, Vector3(0.0, 0.273, 0.0), brass_dark, 10))

	# 6. Arched carry handle (bail arms + top grip at y ~ 0.318 matching ShoulderPlayer3D.LANTERN_RING_GRIP)
	no_shadow_parts.append(_add_cyl(_visual_root, "BailArmLeft", 0.0032, 0.0032, 0.092, Vector3(-0.052, 0.268, 0.0), iron_grip, 8, Vector3(0.0, 0.0, -14.0)))
	no_shadow_parts.append(_add_cyl(_visual_root, "BailArmRight", 0.0032, 0.0032, 0.092, Vector3(0.052, 0.268, 0.0), iron_grip, 8, Vector3(0.0, 0.0, 14.0)))
	no_shadow_parts.append(_add_cyl(_visual_root, "BailTopGrip", 0.0042, 0.0042, 0.086, Vector3(0.0, 0.314, 0.0), brass_bright, 10, Vector3(0.0, 0.0, 90.0)))
	no_shadow_parts.append(_add_torus(_visual_root, "TopHangRing", 0.013, 0.018, Vector3(0.0, 0.296, 0.0), brass_bright, Vector3(90.0, 0.0, 0.0)))

	for part in no_shadow_parts:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 7. Short-range local OmniLight3D (strictly illuminates local surroundings only)
	_omni_light = OmniLight3D.new()
	_omni_light.name = "LanternOmni"
	_omni_light.position = Vector3(0.0, 0.148, 0.0)
	_omni_light.omni_range = light_radius
	_omni_light.omni_attenuation = omni_attenuation
	_omni_light.light_energy = light_energy
	_omni_light.light_color = light_color
	_omni_light.shadow_enabled = true
	_omni_light.shadow_bias = 0.03
	_omni_light.shadow_normal_bias = 0.8
	_omni_light.shadow_blur = 1.2
	_visual_root.add_child(_omni_light)


func _apply_lamp_visuals() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		_flame_level = 1.0 if is_on else 0.0
		_flame_ramp_spring.reset(_flame_level, 0.0)
	_apply_flame_visuals(_flame_level)


func _apply_flame_visuals(level: float) -> void:
	var lvl := clampf(level, 0.0, 1.12)
	var glowing := lvl > 0.01
	var ember_color := Color(1.0, 0.48, 0.18, 1.0)
	var current_color := ember_color.lerp(light_color, clampf(lvl, 0.0, 1.0))
	if is_instance_valid(_omni_light):
		_omni_light.visible = glowing or is_on
		_omni_light.light_color = current_color
		_omni_light.light_energy = light_energy * maxf(lvl, 0.0)
		_omni_light.omni_range = get_effective_light_radius()
		_omni_light.omni_attenuation = omni_attenuation
	if _glass_mat != null:
		_glass_mat.albedo_color = Color(0.42, 0.44, 0.46, 0.55).lerp(Color(1.0, 0.88, 0.66, 0.76), clampf(lvl, 0.0, 1.0))
		_glass_mat.emission_enabled = glowing
		_glass_mat.emission = Color(1.0, 0.78, 0.42)
		_glass_mat.emission_energy_multiplier = 1.65 * maxf(lvl, 0.0)
	if _flame_mat != null:
		_set_mat_color(_flame_mat, Color(0.18, 0.16, 0.14).lerp(Color(1.0, 0.90, 0.60), clampf(lvl, 0.0, 1.0)), 3.4 * maxf(lvl, 0.0))


func apply_visual_state(state: String) -> void:
	if state == "on" or state == "active":
		set_lamp_on(true)
	elif state == "off" or state == "idle":
		set_lamp_on(false)


func toggle() -> void:
	set_lamp_on(not is_on)


func set_lamp_on(enabled: bool) -> void:
	if is_on == enabled:
		return
	if not Engine.is_editor_hint() and is_inside_tree():
		_flame_ramp_spring.configure(4.8 if enabled else 3.8, 0.84 if enabled else 0.96, 0.18 if enabled else 0.0)
		if enabled and _flame_level < 0.14:
			_flame_level = 0.14
			_flame_ramp_spring.reset(0.14, 1.4)
		notify_motion_impulse(0.26 if enabled else 0.16)
		emit_feel_latch(&"switch_toggle", 0.36, Vector3.UP, {"mass_kg": 1.8})
	is_on = enabled
	lamp_toggled.emit(is_on)


func set_carrier_exclude_rid(rid: RID) -> void:
	_carrier_rid = rid
	if not Engine.is_editor_hint() and is_inside_tree():
		request_rescan()


func set_world_collision_enabled(enabled: bool) -> void:
	if is_instance_valid(_base_body):
		_base_body.collision_layer = 1 if enabled else 0
		_base_body.collision_mask = 1 if enabled else 0


## Enables or disables belt/strap always-lit mounted mode.
## While belt-mounted, keeps is_on unextinguished, disables world static collision,
## smoothly interpolates illumination radius by belt_light_radius_mult, and keeps
## force_rescan() active to illuminate nearby lightable targets.
func set_belt_mounted(mounted: bool) -> void:
	var changed := (_belt_mounted != mounted)
	_belt_mounted = mounted
	_target_radius_mult = belt_light_radius_mult if _belt_mounted else 1.0
	if _belt_mounted:
		_table_placed = false
		_prev_vel_y = 0.0
		set_world_collision_enabled(false)
		if is_inside_tree():
			_prev_world_pos = global_position
			_has_prev_world_pos = true
	elif _table_placed:
		set_world_collision_enabled(true)
		if is_instance_valid(_visual_root):
			_visual_root.rotation = Vector3.ZERO
	if Engine.is_editor_hint() or not is_inside_tree():
		_current_radius_mult = _target_radius_mult
		if not _belt_mounted and is_instance_valid(_visual_root):
			_visual_root.rotation = Vector3.ZERO
	_apply_lamp_visuals()
	if not Engine.is_editor_hint() and is_inside_tree():
		set_physics_process(true)
		request_rescan()
	if changed:
		if not Engine.is_editor_hint() and is_inside_tree():
			notify_motion_impulse(0.35)
			emit_feel_latch(&"impact_metal", 0.34, Vector3.DOWN, {"mass_kg": 1.8})
		belt_mount_changed.emit(_belt_mounted)


func is_belt_mounted() -> bool:
	return _belt_mounted


func get_prop_kind() -> StringName:
	return &"lantern"


func get_light_world_origin() -> Vector3:
	if is_inside_tree():
		if is_instance_valid(_omni_light) and _omni_light.is_inside_tree():
			return _omni_light.global_position
		return global_position + Vector3(0.0, 0.148, 0.0)
	if is_instance_valid(_omni_light):
		return position + _omni_light.position
	return position + Vector3(0.0, 0.148, 0.0)


func is_light_emitting() -> bool:
	return is_on and visible and is_inside_tree()


func get_light_intensity() -> float:
	if not is_light_emitting():
		return 0.0
	if is_instance_valid(_omni_light):
		return maxf(_omni_light.light_energy, 0.0)
	return maxf(light_energy, 0.0)


## Duck-typed GridTable placement hook; updates table state without clobbering belt-mount state.
func set_table_placed_state(placed: bool) -> void:
	_table_placed = placed
	if _belt_mounted:
		return
	if _table_placed:
		set_world_collision_enabled(true)
		if is_instance_valid(_visual_root):
			_visual_root.rotation = Vector3.ZERO
	if not Engine.is_editor_hint() and is_inside_tree():
		request_rescan()


func is_table_placed() -> bool:
	return _table_placed


## Injects a tactile motion impulse (e.g., landing, swing pump, or riding a ball) for warm
## light flicker, brass-clink telemetry, and subtle tilt response.
func notify_motion_impulse(strength: float, tilt_dir: Vector2 = Vector2.ZERO) -> void:
	if is_nan(strength) or is_inf(strength):
		return
	var s := clampf(strength, 0.0, 1.0)
	if s <= 0.01:
		return
	_jolt_energy = maxf(_jolt_energy, s)
	_clink_impulse = maxf(_clink_impulse, s)
	_haptic_impulse = maxf(_haptic_impulse, s * 0.65)
	var safe_tilt := tilt_dir
	if is_nan(safe_tilt.x) or is_inf(safe_tilt.x) or is_nan(safe_tilt.y) or is_inf(safe_tilt.y):
		safe_tilt = Vector2.ZERO
	if safe_tilt.length_squared() > 0.0001:
		var dir_n := safe_tilt.normalized()
		_jolt_tilt = Vector2(
			clampf(_jolt_tilt.x + dir_n.x * s * 0.09, -0.11, 0.11),
			clampf(_jolt_tilt.y + dir_n.y * s * 0.09, -0.11, 0.11)
		)
	else:
		_jolt_tilt.x = clampf(_jolt_tilt.x + s * 0.06, -0.11, 0.11)


## Zero-allocation interaction telemetry snapshot reused in place.
func get_interaction_telemetry() -> Dictionary:
	var emitting := is_light_emitting()
	var audio_cue: StringName = &""
	if _clink_impulse > 0.18:
		audio_cue = &"brass_clink"
	elif _belt_mounted and _smoothed_planar_speed > 0.35:
		audio_cue = &"belt_sway"
	elif emitting:
		audio_cue = &"flame_hum"
	_interaction_telemetry["kind"] = &"lantern"
	_interaction_telemetry["active"] = emitting or _belt_mounted
	_interaction_telemetry["intensity"] = get_light_intensity()
	_interaction_telemetry["speed"] = _smoothed_planar_speed
	_interaction_telemetry["audio"] = audio_cue
	_interaction_telemetry["haptic_impulse"] = clampf(_haptic_impulse, 0.0, 1.0)
	return _interaction_telemetry


func get_effective_light_radius() -> float:
	return maxf(light_radius * _current_radius_mult, 0.25)


func get_lit_targets() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for node in _lit_targets.keys():
		if is_instance_valid(node):
			result.append(node as Node3D)
	return result


func get_lit_intensity(target: Node3D) -> float:
	if _lit_targets.has(target):
		return float(_lit_targets[target])
	return 0.0


func make_inventory_item() -> Dictionary:
	return {
		"id": "brass_lantern",
		"display_name": resolve_title(),
		"category": "lighting",
		"size_tag": "medium",
		"grid_size": Vector2i(1, 2),
		"table_footprint": Vector2i(2, 2),
		"grip_mode": "one_handed",
		"preferred_hand": "right",
		"belt_attachable": true,
		"hand_actions": {"main": "toggle_lantern", "off": "support"},
		"can_rotate": true,
		"mesh_scene_path": "res://interactables/lighting/lantern/Lantern.tscn",
		"tags": PackedStringArray(["lantern", "light_source"]),
	}


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var safe_delta := maxf(delta, 0.0)
	var radius_dirty := false
	if not is_equal_approx(_current_radius_mult, _target_radius_mult):
		var step := 1.0 - exp(-_RADIUS_LERP_SPEED * safe_delta)
		_current_radius_mult = lerpf(_current_radius_mult, _target_radius_mult, step)
		if absf(_current_radius_mult - _target_radius_mult) < 0.002:
			_current_radius_mult = _target_radius_mult
		radius_dirty = true
	_update_belt_sway(safe_delta)
	_update_belt_light_breathing(safe_delta, radius_dirty)
	if _pending_rescans > 0:
		_pending_rescans -= 1
		_scan_accum = 0.0
		force_rescan()
		return
	_scan_accum += safe_delta
	if _scan_accum >= scan_interval:
		_scan_accum = 0.0
		force_rescan()


func _update_belt_sway(safe_delta: float) -> void:
	if not is_instance_valid(_visual_root):
		return
	var jolt_decay := exp(-_JOLT_DECAY_RATE * safe_delta)
	_jolt_energy *= jolt_decay
	_jolt_tilt *= jolt_decay
	if _jolt_energy < 0.004:
		_jolt_energy = 0.0
	if _jolt_tilt.length_squared() < 0.000004:
		_jolt_tilt = Vector2.ZERO
	var clink_decay := exp(-_CLINK_DECAY_RATE * safe_delta)
	_clink_impulse *= clink_decay
	_haptic_impulse *= clink_decay
	if _clink_impulse < 0.005:
		_clink_impulse = 0.0
	if _haptic_impulse < 0.005:
		_haptic_impulse = 0.0

	var blend := 1.0 - exp(-_BELT_SWAY_RETURN_SPEED * safe_delta)
	if _belt_mounted:
		var world_pos := global_position
		var inst_speed := 0.0
		if _has_prev_world_pos and safe_delta > 0.0001:
			var disp := world_pos - _prev_world_pos
			var disp_planar := Vector3(disp.x, 0.0, disp.z)
			if disp.length_squared() <= _BELT_TELEPORT_DIST_SQ:
				inst_speed = clampf(disp_planar.length() / safe_delta, 0.0, 5.5)
				var vel_y := clampf(disp.y / safe_delta, -12.0, 12.0)
				var delta_vy := vel_y - _prev_vel_y
				if absf(delta_vy) > _JOLT_ACCEL_THRESHOLD:
					var impulse := clampf((absf(delta_vy) - _JOLT_ACCEL_THRESHOLD) / 6.0, 0.15, 1.0)
					notify_motion_impulse(impulse, Vector2(clampf(disp.x * 4.0, -1.0, 1.0), clampf(-delta_vy * 0.25, -1.0, 1.0)))
				_prev_vel_y = vel_y
			else:
				_prev_vel_y = 0.0
		_prev_world_pos = world_pos
		_has_prev_world_pos = true

		var speed_blend := 1.0 - exp(-_BELT_SPEED_FILTER_RATE * safe_delta)
		_smoothed_planar_speed = lerpf(_smoothed_planar_speed, inst_speed, speed_blend)

		var freq: float
		var amp: float
		if _smoothed_planar_speed < 0.25:
			var t_idle := _smoothed_planar_speed / 0.25
			freq = lerpf(1.6, 3.0, t_idle)
			amp = lerpf(_BELT_IDLE_SWAY_RAD, _BELT_IDLE_SWAY_RAD * 1.6, t_idle)
		elif _smoothed_planar_speed <= 2.8:
			var t_walk := (_smoothed_planar_speed - 0.25) / 2.55
			freq = lerpf(3.0, 5.2, t_walk)
			amp = lerpf(_BELT_IDLE_SWAY_RAD * 1.6, _BELT_WALK_SWAY_RAD, t_walk)
		else:
			var t_sprint := clampf((_smoothed_planar_speed - 2.8) / 2.4, 0.0, 1.0)
			freq = lerpf(5.2, 7.8, t_sprint)
			amp = lerpf(_BELT_WALK_SWAY_RAD, _BELT_SPRINT_SWAY_RAD, t_sprint)

		_belt_sway_phase = fmod(_belt_sway_phase + safe_delta * freq, TAU)
		var target_rot := Vector3(
			sin(_belt_sway_phase * 2.0) * amp * 0.42 + _jolt_tilt.y,
			0.0,
			sin(_belt_sway_phase) * amp + _jolt_tilt.x
		)
		_visual_root.rotation = _visual_root.rotation.lerp(target_rot, blend)
	elif not _visual_root.rotation.is_zero_approx():
		_smoothed_planar_speed = 0.0
		_prev_vel_y = 0.0
		_visual_root.rotation = _visual_root.rotation.lerp(Vector3.ZERO, blend)
		if _visual_root.rotation.length_squared() < 0.000004:
			_visual_root.rotation = Vector3.ZERO


func _update_belt_light_breathing(safe_delta: float, radius_dirty: bool) -> void:
	if not is_instance_valid(_omni_light):
		return
	var target_lvl := 1.0 if is_on else 0.0
	var ramp_dirty := false
	if not _flame_ramp_spring.is_settled(target_lvl, 0.001, 0.004) or absf(_flame_level - target_lvl) > 0.001:
		_flame_level = clampf(_flame_ramp_spring.step(minf(safe_delta, 0.05), target_lvl), 0.0, 1.08)
		if _flame_ramp_spring.is_settled(target_lvl, 0.001, 0.004):
			_flame_level = target_lvl
			_flame_ramp_spring.reset(target_lvl, 0.0)
		_apply_flame_visuals(_flame_level)
		ramp_dirty = true
	var base_radius := get_effective_light_radius()
	if (_belt_mounted or _jolt_energy > 0.0) and is_on:
		_flame_breath_phase = fmod(_flame_breath_phase + safe_delta * 2.4, TAU)
		var breath := 1.0 + sin(_flame_breath_phase) * _BELT_BREATH_AMP + sin(_flame_breath_phase * 2.13) * (_BELT_BREATH_AMP * 0.32)
		var jolt_flicker := 1.0 + sin(_flame_breath_phase * 7.5) * (_jolt_energy * 0.055)
		_omni_light.omni_range = base_radius * breath * (1.0 + _jolt_energy * 0.025)
		_omni_light.light_energy = light_energy * _flame_level * (0.985 + 0.015 * breath) * jolt_flicker
	elif radius_dirty or ramp_dirty:
		_omni_light.omni_range = base_radius
		_omni_light.light_energy = light_energy * _flame_level


func force_rescan() -> void:
	if Engine.is_editor_hint() or not is_inside_tree() or not is_instance_valid(_omni_light):
		return
	var world := get_world_3d()
	if world == null:
		return
	var space_state := world.direct_space_state
	if space_state == null:
		return

	_scratch_new_lit.clear()
	var effective_radius := get_effective_light_radius()
	if is_on and visible:
		var origin: Vector3 = _omni_light.global_position
		var candidates := get_tree().get_nodes_in_group(target_group)

		for raw_node in candidates:
			if not (raw_node is Node3D) or not is_instance_valid(raw_node):
				continue
			var target := raw_node as Node3D
			if target == self or is_ancestor_of(target):
				continue
			if target.has_method("sample_incident_light"):
				_scratch_exclude_rids.clear()
				for own_rid in _own_rids:
					_scratch_exclude_rids.append(own_rid)
				if _carrier_rid.is_valid():
					_scratch_exclude_rids.append(_carrier_rid)
				var value: float = target.sample_incident_light(self, origin, effective_radius, _scratch_exclude_rids)
				if value > 0.0:
					_scratch_new_lit[target] = value
				continue
			var sample_offset: Vector3 = target.get_meta(&"light_sample_offset", Vector3.ZERO)
			var target_pos: Vector3 = target.global_position + sample_offset
			var dist: float = origin.distance_to(target_pos)
			if dist < 0.02 or dist > effective_radius:
				continue

			# Zero-allocation raycast occlusion check reusing _ray_query, _ray_result, and _scratch_exclude_rids
			_scratch_exclude_rids.clear()
			for own_rid in _own_rids:
				_scratch_exclude_rids.append(own_rid)
			if _carrier_rid.is_valid():
				_scratch_exclude_rids.append(_carrier_rid)
			_collect_collision_rids(target, _scratch_exclude_rids)
			_ray_query.from = origin
			_ray_query.to = target_pos
			_ray_query.collision_mask = occlusion_mask
			_ray_query.exclude = _scratch_exclude_rids
			if space_state.intersect_ray_into(_ray_query, _ray_result):
				continue

			var intensity: float = clampf(1.0 - (dist / effective_radius) * 0.85, 0.05, 1.0)
			_scratch_new_lit[target] = intensity

	var changed := false
	var my_path := get_path()

	# Clear tags on objects no longer lit by this lantern
	for old_node in _lit_targets.keys():
		if not is_instance_valid(old_node):
			changed = true
			continue
		if not _scratch_new_lit.has(old_node):
			_untag_target(old_node as Node3D, my_path)
			changed = true

	# Apply/update tags on newly or continuously lit objects
	for node in _scratch_new_lit.keys():
		var target := node as Node3D
		var intensity := float(_scratch_new_lit[node])
		var was_lit := _lit_targets.has(node)
		var prev_intensity := float(_lit_targets.get(node, -1.0))
		var target_changed := (not was_lit) or (absf(prev_intensity - intensity) > 0.03)
		_tag_target(target, intensity, my_path, target_changed)
		if target_changed:
			changed = true

	var recycled_dict := _lit_targets
	_lit_targets = _scratch_new_lit
	_scratch_new_lit = recycled_dict
	_scratch_new_lit.clear()
	if changed:
		lit_targets_changed.emit(get_lit_targets())


func request_rescan() -> void:
	_pending_rescans = maxi(_pending_rescans, 2)
	_scan_accum = scan_interval


func _tag_target(target: Node3D, intensity: float, my_path: NodePath, notify: bool = true) -> void:
	target.set_meta(META_LIT, true)
	target.set_meta(META_INTENSITY, snappedf(intensity, 0.01))
	target.set_meta(META_SOURCE, my_path)
	if not target.is_in_group(LIT_GROUP):
		target.add_to_group(LIT_GROUP)
	if notify and target.has_method(&"on_lamp_light_changed"):
		target.call(&"on_lamp_light_changed", true, intensity, self)


func _untag_target(target: Node3D, my_path: NodePath) -> void:
	if target.has_meta(META_SOURCE) and target.get_meta(META_SOURCE) != my_path:
		return
	target.set_meta(META_LIT, false)
	target.set_meta(META_INTENSITY, 0.0)
	if target.has_meta(META_SOURCE):
		target.remove_meta(META_SOURCE)
	if target.is_in_group(LIT_GROUP):
		target.remove_from_group(LIT_GROUP)
	if target.has_method(&"on_lamp_light_changed"):
		target.call(&"on_lamp_light_changed", false, 0.0, self)


func _clear_all_tags() -> void:
	var my_path := get_path()
	for node in _lit_targets.keys():
		if is_instance_valid(node):
			_untag_target(node as Node3D, my_path)
	_lit_targets.clear()


func _collect_collision_rids(root: Node, out_rids: Array[RID]) -> void:
	if root is CollisionObject3D:
		out_rids.append((root as CollisionObject3D).get_rid())
	for child in root.get_children():
		_collect_collision_rids(child, out_rids)
