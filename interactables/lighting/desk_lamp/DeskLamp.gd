@tool
class_name DeskLamp
extends InteractablePropBase

signal lamp_toggled(enabled: bool)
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

@export_range(-180.0, 180.0, 1.0) var head_yaw_deg: float = 0.0:
	set(value):
		head_yaw_deg = wrapf(value, -180.0, 180.0)
		if is_instance_valid(_head_pivot):
			_head_pivot.rotation_degrees.y = head_yaw_deg
		if not Engine.is_editor_hint() and is_inside_tree():
			force_rescan()

@export_range(0.5, 10.0, 0.1) var beam_range: float = 4.2:
	set(value):
		beam_range = value
		_apply_lamp_visuals()
		if not Engine.is_editor_hint() and is_inside_tree():
			force_rescan()

@export_range(15.0, 80.0, 1.0) var beam_angle_deg: float = 46.0:
	set(value):
		beam_angle_deg = value
		_apply_lamp_visuals()
		if not Engine.is_editor_hint() and is_inside_tree():
			force_rescan()

@export var light_energy: float = 5.0:
	set(value):
		light_energy = value
		_apply_lamp_visuals()

@export var light_color: Color = Color(1.0, 0.87, 0.64, 1.0):
	set(value):
		light_color = value
		_apply_lamp_visuals()

@export_group("Optics & Spill")
@export_range(0.2, 4.0, 0.05) var spot_attenuation: float = 1.25:
	set(value):
		spot_attenuation = value
		_apply_lamp_visuals()

@export_range(0.2, 4.0, 0.05) var spot_angle_attenuation: float = 1.10:
	set(value):
		spot_angle_attenuation = value
		_apply_lamp_visuals()

@export var enable_bulb_spill: bool = true:
	set(value):
		enable_bulb_spill = value
		_apply_lamp_visuals()

@export_range(0.05, 0.6, 0.01) var bulb_spill_range: float = 0.36:
	set(value):
		bulb_spill_range = value
		_apply_lamp_visuals()

@export_range(0.0, 0.3, 0.01) var bulb_spill_energy_ratio: float = 0.05:
	set(value):
		bulb_spill_energy_ratio = value
		_apply_lamp_visuals()

@export_range(1.0, 6.0, 0.1) var bulb_spill_attenuation: float = 2.8:
	set(value):
		bulb_spill_attenuation = value
		_apply_lamp_visuals()

@export_group("Detection")
@export var target_group: StringName = &"lightable"
@export var occlusion_mask: int = 1
@export_range(0.016, 0.5, 0.005, "suffix:s") var scan_interval: float = 0.065

var _visual_root: Node3D
var _head_pivot: Node3D
var _beam_spot: SpotLight3D
var _warm_fill: OmniLight3D
var _bulb_mat: StandardMaterial3D
var _shade_inner_mat: StandardMaterial3D
var _green_glass_mat: StandardMaterial3D
var _own_rids: Array[RID] = []
var _scan_exclude: Array[RID] = []
var _ray_query := PhysicsRayQueryParameters3D.new()
var _lit_targets: Dictionary = {}
var _scan_accum: float = 0.0
var _pending_rescans: int = 0
var _pull_chain_pivot: Node3D = null
var _filament_spring: SpringMath = SpringMath.new(6.2, 0.90, 0.15, 1.0)
var _chain_spring: SpringMath = SpringMath.new(8.0, 0.42, 0.85, 0.0)
var _filament_level: float = 1.0


func _ready() -> void:
	prop_material = &"brass"
	if title_key.is_empty() or title_key == DEFAULT_TITLE_KEY:
		title_key = "[ID:desk_lamp_title]"
	if verb_key.is_empty() or verb_key == DEFAULT_VERB_KEY:
		verb_key = "[ID:desk_lamp_toggle]"
	visual_state = "on" if is_on else "off"
	_filament_level = 1.0 if is_on else 0.0
	_filament_spring.reset(_filament_level, 0.0)
	_chain_spring.reset(0.0, 0.0)
	super._ready()
	_apply_lamp_visuals()
	if not Engine.is_editor_hint():
		set_physics_process(true)
		call_deferred(&"force_rescan")


func _exit_tree() -> void:
	if not Engine.is_editor_hint():
		_clear_all_tags()


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)
	_own_rids.clear()
	var brass_dark := Finish.finish(Finish.antique, 0.70, 0.39)
	var brass_bright := Finish.hardware()
	_green_glass_mat = _make_mat(Color(0.08, 0.34, 0.19), 0.0, 0.08, 0.20)
	_shade_inner_mat = _make_mat(Color(0.95, 0.90, 0.74), 0.6, 0.0, 0.35)
	_bulb_mat = _make_mat(Color(1.0, 0.94, 0.78), 2.4, 0.0, 0.15)

	# Weighted 1900 stepped brass base (with StaticBody3D for collision)
	var base_body := StaticBody3D.new()
	base_body.name = "BaseBody"
	base_body.set_meta(&"whitebox_preserve", true)
	var base_col := CollisionShape3D.new()
	var base_shape := CylinderShape3D.new()
	base_shape.radius = 0.09
	base_shape.height = 0.36
	base_col.shape = base_shape
	base_col.position = Vector3(0.0, 0.18, 0.0)
	base_body.add_child(base_col)
	_visual_root.add_child(base_body)
	_own_rids.append(base_body.get_rid())

	_add_cyl(_visual_root, "BaseFoot", 0.085, 0.095, 0.022, Vector3(0.0, 0.011, 0.0), brass_dark, 20)
	_add_cyl(_visual_root, "BaseStep", 0.062, 0.078, 0.020, Vector3(0.0, 0.032, 0.0), brass_bright, 20)
	_add_cyl(_visual_root, "StemLower", 0.014, 0.018, 0.24, Vector3(0.0, 0.16, 0.0), brass_bright, 14)
	_add_cyl(_visual_root, "StemCollar", 0.022, 0.022, 0.026, Vector3(0.0, 0.285, 0.0), brass_dark, 14)

	# Rotating lamp head pivot
	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.31, 0.0)
	_head_pivot.rotation_degrees.y = head_yaw_deg
	_visual_root.add_child(_head_pivot)

	# Swan-neck arm curving forward (-Z)
	_add_cyl(_head_pivot, "ArmRise", 0.010, 0.012, 0.08, Vector3(0.0, 0.035, -0.015), brass_bright, 12, Vector3(-24.0, 0.0, 0.0))
	_add_cyl(_head_pivot, "ArmReach", 0.009, 0.010, 0.10, Vector3(0.0, 0.068, -0.062), brass_bright, 12, Vector3(-72.0, 0.0, 0.0))
	_add_cyl(_head_pivot, "SocketCup", 0.018, 0.022, 0.04, Vector3(0.0, 0.065, -0.108), brass_dark, 14, Vector3(32.0, 0.0, 0.0))

	# Banker emerald glass shade (hood + side caps + glowing inner reflector)
	var shade_holder := Node3D.new()
	shade_holder.name = "ShadeHolder"
	shade_holder.position = Vector3(0.0, 0.052, -0.125)
	shade_holder.rotation_degrees = Vector3(30.0, 0.0, 0.0)
	_head_pivot.add_child(shade_holder)

	for shade_part in [
		_add_box(shade_holder, "ShadeTop", Vector3(0.19, 0.018, 0.115), Vector3(0.0, 0.036, 0.0), _green_glass_mat),
		_add_box(shade_holder, "ShadeBack", Vector3(0.19, 0.068, 0.014), Vector3(0.0, 0.006, 0.054), _green_glass_mat, false, Vector3(-12.0, 0.0, 0.0)),
		_add_box(shade_holder, "ShadeLeft", Vector3(0.014, 0.062, 0.115), Vector3(-0.092, 0.006, 0.0), _green_glass_mat),
		_add_box(shade_holder, "ShadeRight", Vector3(0.014, 0.062, 0.115), Vector3(0.092, 0.006, 0.0), _green_glass_mat),
		_add_box(shade_holder, "ShadeInner", Vector3(0.172, 0.010, 0.098), Vector3(0.0, 0.024, 0.0), _shade_inner_mat),
	]:
		shade_part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Edison bulb
	var bulb := MeshInstance3D.new()
	bulb.name = "Bulb"
	var sphere := SphereMesh.new()
	sphere.radius = 0.020
	sphere.height = 0.044
	bulb.mesh = sphere
	bulb.position = Vector3(0.0, -0.006, 0.0)
	bulb.material_override = _bulb_mat
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bulb.set_meta(&"whitebox_preserve", true)
	shade_holder.add_child(bulb)

	# Pull chain (pivoted so switch click gives a crisp downward tug & settle)
	_pull_chain_pivot = Node3D.new()
	_pull_chain_pivot.name = "PullChainPivot"
	_pull_chain_pivot.position = Vector3(0.022, 0.050, -0.085)
	_head_pivot.add_child(_pull_chain_pivot)
	_add_cyl(_pull_chain_pivot, "PullChain", 0.002, 0.002, 0.085, Vector3(0.0, -0.042, 0.0), brass_bright, 8)
	_add_cyl(_pull_chain_pivot, "PullAcorn", 0.006, 0.004, 0.014, Vector3(0.0, -0.088, 0.0), brass_dark, 10)

	# Main directional beam spotlight aimed forward-downward (-Z)
	_beam_spot = SpotLight3D.new()
	_beam_spot.name = "BeamSpot"
	_beam_spot.position = Vector3(0.0, 0.032, -0.135)
	_beam_spot.rotation_degrees = Vector3(-28.0, 0.0, 0.0)
	_beam_spot.shadow_enabled = true
	_beam_spot.shadow_bias = 0.02
	_beam_spot.shadow_normal_bias = 0.8
	_beam_spot.shadow_blur = 1.2
	_beam_spot.spot_attenuation = spot_attenuation
	_beam_spot.spot_angle_attenuation = spot_angle_attenuation
	_head_pivot.add_child(_beam_spot)

	# Tight local bulb/shade micro-spill strictly confined to the lamp fixture itself
	_warm_fill = OmniLight3D.new()
	_warm_fill.name = "WarmFill"
	_warm_fill.position = Vector3(0.0, 0.044, -0.128)
	_warm_fill.omni_range = bulb_spill_range
	_warm_fill.omni_attenuation = bulb_spill_attenuation
	_warm_fill.shadow_enabled = false
	_head_pivot.add_child(_warm_fill)


func _apply_lamp_visuals() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		_filament_level = 1.0 if is_on else 0.0
		_filament_spring.reset(_filament_level, 0.0)
	_apply_filament_visuals(_filament_level)


func _apply_filament_visuals(level: float) -> void:
	var lvl := clampf(level, 0.0, 1.15)
	var active_glow := lvl > 0.008
	var warm_amber := Color(1.0, 0.56, 0.24, 1.0)
	var current_color := warm_amber.lerp(light_color, clampf(lvl, 0.0, 1.0))
	if is_instance_valid(_beam_spot):
		_beam_spot.visible = active_glow or is_on
		_beam_spot.light_color = current_color
		_beam_spot.light_energy = light_energy * maxf(lvl, 0.0)
		_beam_spot.spot_range = beam_range
		_beam_spot.spot_angle = beam_angle_deg
		_beam_spot.spot_attenuation = spot_attenuation
		_beam_spot.spot_angle_attenuation = spot_angle_attenuation
	if is_instance_valid(_warm_fill):
		var spill_on := (active_glow or is_on) and enable_bulb_spill and bulb_spill_energy_ratio > 0.0
		_warm_fill.visible = spill_on
		_warm_fill.light_color = current_color
		_warm_fill.light_energy = (light_energy * bulb_spill_energy_ratio * maxf(lvl, 0.0)) if spill_on else 0.0
		_warm_fill.omni_range = bulb_spill_range
		_warm_fill.omni_attenuation = bulb_spill_attenuation
	if _bulb_mat != null:
		_set_mat_color(_bulb_mat, Color(0.45, 0.43, 0.39).lerp(Color(1.0, 0.94, 0.78), clampf(lvl, 0.0, 1.0)), 2.8 * maxf(lvl, 0.0))
	if _shade_inner_mat != null:
		_set_mat_color(_shade_inner_mat, Color(0.28, 0.32, 0.28).lerp(Color(0.98, 0.92, 0.74), clampf(lvl, 0.0, 1.0)), 0.95 * maxf(lvl, 0.0))
	if _green_glass_mat != null:
		_green_glass_mat.albedo_color = Color(0.08, 0.34, 0.19)
		_green_glass_mat.emission_enabled = active_glow
		_green_glass_mat.emission = Color(0.06, 0.26, 0.13)
		_green_glass_mat.emission_energy_multiplier = 0.22 * maxf(lvl, 0.0)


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
		_filament_spring.configure(5.8 if enabled else 4.6, 0.88 if enabled else 0.96, 0.25 if enabled else 0.0)
		if enabled and _filament_level < 0.12:
			_filament_level = 0.12
			_filament_spring.reset(0.12, 1.8)
		_chain_spring.impulse(-0.18 if enabled else -0.14)
		emit_feel_latch(&"switch_toggle", 0.38, Vector3.DOWN, {"mass_kg": 1.2})
	is_on = enabled
	lamp_toggled.emit(is_on)


func rotate_head(delta_deg: float) -> void:
	head_yaw_deg = wrapf(head_yaw_deg + delta_deg, -180.0, 180.0)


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


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var dt := minf(maxf(delta, 0.0), 0.05)
	var target_lvl := 1.0 if is_on else 0.0
	if not _filament_spring.is_settled(target_lvl, 0.001, 0.004) or absf(_filament_level - target_lvl) > 0.001:
		_filament_level = clampf(_filament_spring.step(dt, target_lvl), 0.0, 1.08)
		if _filament_spring.is_settled(target_lvl, 0.001, 0.004):
			_filament_level = target_lvl
			_filament_spring.reset(target_lvl, 0.0)
		_apply_filament_visuals(_filament_level)
	if is_instance_valid(_pull_chain_pivot) and not _chain_spring.is_settled(0.0, 0.0004, 0.002):
		var pull_y := clampf(_chain_spring.step(dt, 0.0), -0.016, 0.008)
		_pull_chain_pivot.position.y = 0.050 + pull_y
		_pull_chain_pivot.rotation.z = clampf(_chain_spring.yd * 0.45, -0.22, 0.22)
		if _chain_spring.is_settled(0.0, 0.0004, 0.002):
			_pull_chain_pivot.position.y = 0.050
			_pull_chain_pivot.rotation.z = 0.0
	if _pending_rescans > 0:
		_pending_rescans -= 1
		_scan_accum = 0.0
		force_rescan()
		return
	_scan_accum += delta
	if _scan_accum >= scan_interval:
		_scan_accum = 0.0
		force_rescan()


func force_rescan() -> void:
	if Engine.is_editor_hint() or not is_inside_tree() or not is_instance_valid(_beam_spot):
		return

	var new_lit: Dictionary = {}
	if is_on:
		var origin: Vector3 = _beam_spot.global_position
		var forward: Vector3 = -_beam_spot.global_transform.basis.z.normalized()
		var cos_limit: float = cos(deg_to_rad(beam_angle_deg))
		var space_state := get_world_3d().direct_space_state
		var candidates := get_tree().get_nodes_in_group(target_group)

		for raw_node in candidates:
			if not (raw_node is Node3D) or not is_instance_valid(raw_node):
				continue
			var target := raw_node as Node3D
			if target == self or is_ancestor_of(target):
				continue
			if target.has_method("sample_incident_light"):
				var value: float = target.sample_incident_light(self, origin, beam_range, _own_rids, forward, cos_limit)
				if value > 0.0:
					new_lit[target] = value
				continue
			var sample_offset: Vector3 = target.get_meta(&"light_sample_offset", Vector3.ZERO)
			var target_pos: Vector3 = target.global_position + sample_offset
			var to_target: Vector3 = target_pos - origin
			var dist: float = to_target.length()
			if dist < 0.02 or dist > beam_range:
				continue
			var dir: Vector3 = to_target / dist
			var cos_angle: float = forward.dot(dir)
			if cos_angle < cos_limit:
				continue

			# Raycast occlusion check
			_scan_exclude.assign(_own_rids)
			_collect_collision_rids(target, _scan_exclude)
			_ray_query.from = origin
			_ray_query.to = target_pos
			_ray_query.collision_mask = occlusion_mask
			_ray_query.exclude = _scan_exclude
			var hit := space_state.intersect_ray(_ray_query)
			if not hit.is_empty():
				continue

			var dist_factor: float = clampf(1.0 - (dist / beam_range) * 0.72, 0.15, 1.0)
			var cone_factor: float = clampf((cos_angle - cos_limit) / maxf(1.0 - cos_limit, 0.05), 0.2, 1.0)
			var intensity: float = clampf(dist_factor * cone_factor, 0.05, 1.0)
			new_lit[target] = intensity

	var changed := false
	var my_path := get_path()

	# Clear tags on objects no longer lit by this lamp
	for old_node in _lit_targets.keys():
		if not is_instance_valid(old_node):
			changed = true
			continue
		if not new_lit.has(old_node):
			_untag_target(old_node as Node3D, my_path)
			changed = true

	# Apply/update tags on newly or continuously lit objects
	for node in new_lit.keys():
		var target := node as Node3D
		var intensity := float(new_lit[node])
		var was_lit := _lit_targets.has(node)
		var prev_intensity := float(_lit_targets.get(node, -1.0))
		var target_changed := (not was_lit) or (absf(prev_intensity - intensity) > 0.03)
		_tag_target(target, intensity, my_path, target_changed)
		if target_changed:
			changed = true

	_lit_targets = new_lit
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
