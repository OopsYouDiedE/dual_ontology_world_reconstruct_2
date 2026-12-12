extends AcademyLevelBase
## Playable Godot F6 test scene for BrassMirrorProp ("table_40" & "standing_tall").
## Features a live Lantern -> Mirror1 -> Mirror2 -> Optical Target cascade,
## a GridTable with a pre-placed table_40 mirror (in-place E/R/F rotation) plus a
## floor table_40 mirror (E carry / Q drop), and wheeled standing_tall mirrors (WASD push).

const BrassMirrorScript := preload("res://interactables/props/brass_mirror/BrassMirror.gd")
const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")

@onready var _player: ShoulderPlayer3D = $Player
@onready var _lantern: Node3D = $Lantern
@onready var _standing_mirror_1: BrassMirrorScript = $StandingMirror1
@onready var _standing_mirror_2: BrassMirrorScript = $StandingMirror2
@onready var _table_mirror_floor: BrassMirrorScript = $TableMirrorFloor
@onready var _table_mirror_placed: BrassMirrorScript = $TableMirrorOnTable
@onready var _grid_table: Node3D = $GridTable
@onready var _target_pedestal: StaticBody3D = $OpticalTargetPedestal
@onready var _target_crystal: MeshInstance3D = $OpticalTargetPedestal/TargetCrystal

var _inventory: Node = null
var _inventory_hud: CanvasLayer = null
var _status_label: Label = null
var _carried_mirror: BrassMirrorScript = null
var _target_mat: StandardMaterial3D = null
var _hud_accum: float = 0.0
var _last_feedback: String = "Live 2-bounce beam active. [E] Carry/Rotate | [R] +45° Yaw | [F] Pitch Tilt | [WASD] Push Standing Mirror"


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_brass_mirror",
		"title": "Brass Mirror Optical Whitebox Test",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": true,
			"allow_lamp": true,
			"allow_stomp": false,
			"allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [],
		"dialogues": [],
	}


func _configure_level_options() -> void:
	set_meta("disable_whitebox_studio_lights", true)


func get_level_camera() -> Camera3D:
	return _player.camera if is_instance_valid(_player) and is_instance_valid(_player.camera) else super.get_level_camera()


func get_player_position() -> Vector3:
	return _player.global_position if is_instance_valid(_player) else Vector3.ZERO


func get_level_player() -> Node3D:
	return _player


func _on_level_ready() -> void:
	_mount_inventory_hud()
	_build_status_overlay()
	_setup_optical_target()

	if is_instance_valid(_table_mirror_placed):
		_table_mirror_placed.set_table_placed_state(true)

	if is_instance_valid(_lantern):
		if _lantern.has_method(&"set_on"):
			_lantern.call(&"set_on", true)
		elif "is_on" in _lantern:
			_lantern.set("is_on", true)
		if is_instance_valid(_standing_mirror_1):
			_standing_mirror_1.call_deferred(&"accept_external_light_source", _lantern)

	if is_instance_valid(_player):
		_player.yaw = 0.0
		_player.body_yaw = 0.0
		_player.pitch = deg_to_rad(-14.0)

	_update_hud()


func _setup_optical_target() -> void:
	if not is_instance_valid(_target_pedestal):
		return
	if not _target_pedestal.is_in_group(BrassMirrorScript.LIGHTABLE_GROUP):
		_target_pedestal.add_to_group(BrassMirrorScript.LIGHTABLE_GROUP)
	_target_pedestal.set_meta(BrassMirrorScript.META_LIGHT_SAMPLE_OFFSET, Vector3(0.0, 0.95, 0.0))
	if is_instance_valid(_target_crystal):
		_target_mat = StandardMaterial3D.new()
		_target_mat.albedo_color = Color(0.24, 0.30, 0.36, 1.0)
		_target_mat.roughness = 0.25
		_target_mat.metallic = 0.35
		_target_mat.emission_enabled = true
		_target_mat.emission = Color(1.0, 0.84, 0.48, 1.0)
		_target_mat.emission_energy_multiplier = 0.08
		_target_crystal.material_override = _target_mat


func _mount_inventory_hud() -> void:
	_inventory = SLOT_INVENTORY_SCRIPT.new()
	_inventory.name = "SlotInventory"
	add_child(_inventory)
	_inventory_hud = INVENTORY_HUD_SCRIPT.new() as CanvasLayer
	_inventory_hud.name = "InventoryHud"
	_inventory_hud.visible = true
	add_child(_inventory_hud)
	if _inventory_hud.has_method("bind_inventory"):
		_inventory_hud.call("bind_inventory", _inventory)
	if _inventory.has_signal("items_dropped_to_world"):
		_inventory.connect("items_dropped_to_world", Callable(self, "_on_items_dropped_to_world"))


func _build_status_overlay() -> void:
	var panel := PanelContainer.new()
	panel.name = "WhiteboxStatusPanel"
	panel.position = Vector2(16.0, 16.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.068, 0.095, 0.86)
	style.border_color = Color(0.79, 0.64, 0.36, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	_status_label = Label.new()
	_status_label.add_theme_font_override("font", UiStyle.make_font())
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color("f2efe9"))
	panel.add_child(_status_label)
	ui_layer.add_child(panel)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_ev := event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return
	if key_ev.keycode == KEY_R:
		var nearest := _find_nearest_mirror(3.5)
		if is_instance_valid(nearest):
			var res: Dictionary = nearest.handle_input_action(&"rotate_yaw")
			if bool(res.get("handled", false)):
				_last_feedback = "[R] Rotated %s -> yaw %.0f° (on_table=%s)" % [nearest.name, nearest.mirror_yaw_deg, str(nearest.is_table_placed())]
				_update_hud()
				get_viewport().set_input_as_handled()
	elif key_ev.keycode == KEY_F:
		var nearest := _find_nearest_mirror(3.5)
		if is_instance_valid(nearest):
			var res: Dictionary = nearest.handle_input_action(&"tilt_pitch")
			if bool(res.get("handled", false)):
				_last_feedback = "[F] Tilted %s -> pitch %.0f° (on_table=%s)" % [nearest.name, nearest.mirror_pitch_deg, str(nearest.is_table_placed())]
				_update_hud()
				get_viewport().set_input_as_handled()


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id.begins_with("rotate_brass_mirror::"):
		var id_str := action_id.trim_prefix("rotate_brass_mirror::")
		if id_str.is_valid_int():
			var mirror := instance_from_id(int(id_str)) as BrassMirrorScript
			if is_instance_valid(mirror):
				mirror.handle_input_action(&"rotate_yaw")
				_last_feedback = "[E] Rotated %s -> yaw %.0f°" % [mirror.name, mirror.mirror_yaw_deg]
				_update_hud()
	elif action_id.begins_with("carry_brass_mirror::"):
		var id_str := action_id.trim_prefix("carry_brass_mirror::")
		if id_str.is_valid_int():
			var mirror := instance_from_id(int(id_str)) as BrassMirrorScript
			if is_instance_valid(mirror):
				_try_carry_mirror(mirror)


func _try_carry_mirror(mirror: BrassMirrorScript) -> void:
	if not is_instance_valid(mirror) or not mirror.is_carryable() or not is_instance_valid(_player) or _inventory == null:
		return
	if is_instance_valid(_carried_mirror) or _player.is_carrying_two_handed():
		_last_feedback = "Already carrying a two-handed object. Press [Q] to drop first."
		_update_hud()
		return
	var item: Dictionary = mirror.make_inventory_item()
	var uid := str(_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, item))
	if uid.is_empty():
		_last_feedback = "Both hands must be empty to carry %s." % mirror.name
		_update_hud()
		return
	mirror.set_carried_state(true)
	_player.hold_two_handed(mirror)
	_carried_mirror = mirror
	_last_feedback = "Carrying %s (table_40). Press [Q] to place/drop." % mirror.name
	_update_hud()


func _on_items_dropped_to_world(items: Array[Dictionary]) -> void:
	for item in items:
		if not is_instance_valid(_carried_mirror):
			continue
		var prop_id := int(item.get("prop_instance_id", -1))
		if prop_id == _carried_mirror.get_instance_id() or str(item.get("grip_mode", "")) == "two_handed":
			_release_carried_mirror()
			return


func _release_carried_mirror() -> void:
	if not is_instance_valid(_carried_mirror) or not is_instance_valid(_player):
		_carried_mirror = null
		return
	var mirror := _carried_mirror
	_carried_mirror = null
	_player.release_two_handed()
	if mirror.get_parent() != self:
		mirror.reparent(self, true)
	var drop_xf := _player.compute_drop_transform(0.85, 0.02)
	mirror.global_transform = drop_xf
	mirror.set_carried_state(false)
	if is_instance_valid(_grid_table) and mirror.global_position.distance_to(_grid_table.global_position) < 1.35:
		mirror.global_position = _grid_table.global_position + Vector3(-0.35, 0.78, 0.0)
		mirror.set_table_placed_state(true)
		_last_feedback = "Placed %s onto GridTable! [E]/[R] rotate in-place, [F] pitch tilt." % mirror.name
	else:
		_last_feedback = "Dropped %s onto floor." % mirror.name
	_update_hud()


func _find_nearest_mirror(max_dist: float) -> BrassMirrorScript:
	if not is_instance_valid(_player):
		return null
	var best: BrassMirrorScript = null
	var best_d: float = max_dist
	for m in [_standing_mirror_1, _standing_mirror_2, _table_mirror_floor, _table_mirror_placed]:
		if not is_instance_valid(m) or m.is_carried():
			continue
		var d: float = _player.global_position.distance_to(m.global_position)
		if d < best_d:
			best_d = d
			best = m
	return best


func _process(delta: float) -> void:
	_hud_accum += delta
	if _hud_accum >= 0.1:
		_hud_accum = 0.0
		if is_instance_valid(_lantern) and is_instance_valid(_standing_mirror_1):
			_standing_mirror_1.accept_external_light_source(_lantern)
		_update_target_visual()
		_update_hud()


func _update_target_visual() -> void:
	if not is_instance_valid(_target_pedestal) or _target_mat == null:
		return
	var is_lit: bool = bool(_target_pedestal.get_meta(BrassMirrorScript.META_LIT, false))
	var lit_int: float = float(_target_pedestal.get_meta(BrassMirrorScript.META_INTENSITY, 0.0))
	if is_lit:
		_target_mat.albedo_color = Color(0.98, 0.86, 0.55, 1.0)
		_target_mat.emission_energy_multiplier = 1.6 + lit_int * 2.2
	else:
		_target_mat.albedo_color = Color(0.24, 0.30, 0.36, 1.0)
		_target_mat.emission_energy_multiplier = 0.08


func _update_hud() -> void:
	if not is_instance_valid(_status_label):
		return
	var m1_str := "OFF"
	if is_instance_valid(_standing_mirror_1):
		m1_str = "LIT(d=%d, %.0f°)" % [_standing_mirror_1.get_active_bounce_depth(), _standing_mirror_1.mirror_yaw_deg] if _standing_mirror_1.is_reflecting() else "OFF(%.0f°)" % _standing_mirror_1.mirror_yaw_deg
	var m2_str := "OFF"
	if is_instance_valid(_standing_mirror_2):
		m2_str = "LIT(d=%d, %.0f°)" % [_standing_mirror_2.get_active_bounce_depth(), _standing_mirror_2.mirror_yaw_deg] if _standing_mirror_2.is_reflecting() else "OFF(%.0f°)" % _standing_mirror_2.mirror_yaw_deg
	var target_lit := is_instance_valid(_target_pedestal) and bool(_target_pedestal.get_meta(BrassMirrorScript.META_LIT, false))
	_status_label.text = (
		"BRASS MIRROR OPTICAL PLAYTEST (F6)\n"
		+ "[E] Carry Floor table_40 / Rotate Placed & Standing  |  [R] +45° Yaw  |  [F] Pitch Tilt  |  [Q] Drop  |  [WASD] Push\n"
		+ "Chain: Lantern -> M1 %s -> M2 %s -> Pedestal: %s\n" % [m1_str, m2_str, "LIT" if target_lit else "DARK"]
		+ _last_feedback
	)
