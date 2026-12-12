@tool
class_name Lantern
extends InteractablePropBase

signal lamp_toggled(enabled: bool)
signal lit_targets_changed(lit_nodes: Array)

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
@export var scan_interval: float = 0.08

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
var _scan_accum: float = 0.0
var _pending_rescans: int = 0


func _ready() -> void:
	if title_key.is_empty() or title_key == DEFAULT_TITLE_KEY:
		title_key = "[ID:prop_lantern_title]"
	if verb_key.is_empty() or verb_key == DEFAULT_VERB_KEY:
		verb_key = "[ID:prop_lantern_verb]"
	visual_state = "on" if is_on else "off"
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

	var brass_dark := _make_mat(Color(0.36, 0.27, 0.13), 0.0, 0.74, 0.34)
	var brass_bright := _make_mat(Color(0.70, 0.55, 0.25), 0.0, 0.84, 0.24)
	var iron_grip := _make_mat(Color(0.20, 0.18, 0.16), 0.0, 0.65, 0.45)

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
	if is_instance_valid(_omni_light):
		_omni_light.visible = is_on
		_omni_light.light_color = light_color
		_omni_light.light_energy = light_energy if is_on else 0.0
		_omni_light.omni_range = light_radius
		_omni_light.omni_attenuation = omni_attenuation
	if _glass_mat != null:
		if is_on:
			_glass_mat.albedo_color = Color(1.0, 0.88, 0.66, 0.76)
			_glass_mat.emission_enabled = true
			_glass_mat.emission = Color(1.0, 0.78, 0.42)
			_glass_mat.emission_energy_multiplier = 1.65
		else:
			_glass_mat.albedo_color = Color(0.42, 0.44, 0.46, 0.55)
			_glass_mat.emission_enabled = false
			_glass_mat.emission_energy_multiplier = 0.0
	if _flame_mat != null:
		_set_mat_color(_flame_mat, Color(1.0, 0.90, 0.60) if is_on else Color(0.18, 0.16, 0.14), 3.4 if is_on else 0.0)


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
		"preferred_hand": "left",
		"can_rotate": true,
		"mesh_scene_path": "res://interactables/lighting/lantern/Lantern.tscn",
		"tags": PackedStringArray(["lantern", "light_source"]),
	}


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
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
	if Engine.is_editor_hint() or not is_inside_tree() or not is_instance_valid(_omni_light):
		return

	var new_lit: Dictionary = {}
	if is_on and visible:
		var origin: Vector3 = _omni_light.global_position
		var space_state := get_world_3d().direct_space_state
		var candidates := get_tree().get_nodes_in_group(target_group)

		for raw_node in candidates:
			if not (raw_node is Node3D) or not is_instance_valid(raw_node):
				continue
			var target := raw_node as Node3D
			if target == self or is_ancestor_of(target):
				continue
			var sample_offset: Vector3 = target.get_meta(&"light_sample_offset", Vector3.ZERO)
			var target_pos: Vector3 = target.global_position + sample_offset
			var dist: float = origin.distance_to(target_pos)
			if dist < 0.02 or dist > light_radius:
				continue

			# Raycast occlusion check excluding lantern's own RIDs, carrier RID, and target's own RIDs
			var exclude_rids: Array[RID] = _own_rids.duplicate()
			if _carrier_rid.is_valid():
				exclude_rids.append(_carrier_rid)
			_collect_collision_rids(target, exclude_rids)
			var query := PhysicsRayQueryParameters3D.create(origin, target_pos, occlusion_mask)
			query.exclude = exclude_rids
			var hit := space_state.intersect_ray(query)
			if not hit.is_empty():
				continue

			var intensity: float = clampf(1.0 - (dist / light_radius) * 0.85, 0.05, 1.0)
			new_lit[target] = intensity

	var changed := false
	var my_path := get_path()

	# Clear tags on objects no longer lit by this lantern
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
