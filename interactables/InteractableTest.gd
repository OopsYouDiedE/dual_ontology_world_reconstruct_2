extends AcademyLevelBase
## F6 harness. Scene-specific setup runs after the shared player, inventory and HUD exist.
const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")
const FieldTool := preload("res://interactables/FieldTool.gd")
const TestHud := preload("res://interactables/TestHud.gd")
@onready var _player: ShoulderPlayer3D = $Player
var _inventory: Node
var _inventory_hud: CanvasLayer
var _status_label: Label
var _status_panel: PanelContainer
@onready var _interface := preload("res://framework/ui/player/PlayerInterface.gd").new()
@onready var _test_hud := _interface.hud
var _cargo: RigidBody3D
var _focus_trim: Array[StandardMaterial3D] = []

func _enter_tree() -> void:
	if not "--lang=en" in OS.get_cmdline_user_args():
		R18n.set_locale("zh")

func _configure_level_options() -> void:
	set_meta("disable_whitebox_studio_lights", true)

func _ready() -> void:
	_player.pitch = deg_to_rad(-16.0)
	_player.allow_crouch = true
	_player.allow_controller_actions = true
	var id := scene_file_path.get_base_dir().get_file()
	_interface.bind(self, _player, TestHud.HINTS.get(id, [id, "E  交互"]), TestHud.MOUNT.get(id, "E  离开"))
	_inventory = _interface.inventory
	_inventory_hud = _interface.bag
	_inventory.items_dropped_to_world.connect(_drop_cargo)
	_player.two_handed_throw_requested.connect(_thrown_cargo)
	_status_panel = _test_hud.panel
	_status_label = _test_hud.details
	super._ready()
	_interface.attach(ui_layer)
	dual_ui.focus_changed.connect(_highlight_trim)
	_highlight_trim(dual_ui._last_focus_target_id)
	_player.interactive_prop_mounted.connect(_on_activity_changed.unbind(1))
	_player.interactive_prop_dismounted.connect(_on_activity_changed.unbind(2))
	_on_activity_changed()

func _on_activity_changed() -> void:
	_inventory_hud.enable_hotkeys = not _player.is_mounted_on_prop()
	if is_instance_valid(runtime):
		runtime.refresh_interactions()

func get_level_camera() -> Camera3D:
	return _player.camera if is_instance_valid(_player) and is_instance_valid(_player.camera) else super.get_level_camera()

func get_player_position() -> Vector3:
	return _player.global_position if is_instance_valid(_player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return _player

func get_inventory() -> Node:
	return _inventory

func get_inventory_hud() -> CanvasLayer:
	return _inventory_hud

func _runtime_view() -> Dictionary:
	var view := super._runtime_view()
	view.can_show = view.can_show and not _player.is_mounted_on_prop() and not _player.is_riding_ball()
	return view

func _input(event: InputEvent) -> void:
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if not _has_active_modal() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T:
		var toggled := false
		for mirror in get_tree().get_nodes_in_group(&"optical_mirrors"):
			if is_ancestor_of(mirror):
				mirror.toggle_trace()
				toggled = true
		if toggled:
			runtime.toast("切换光路显示    暖色入射 · 青色反射")
			get_viewport().set_input_as_handled()
			return
	if not _has_active_modal() and _player.is_mounted_on_prop() and event.is_action_pressed("interact"):
		_player.dismount_interactive_prop()
		get_viewport().set_input_as_handled()
		return
	if not _has_active_modal() and _player.state == ShoulderPlayer3D.EXPLORE and is_instance_valid(_player.field_tool):
		if _player.field_tool.handle_event(event):
			get_viewport().set_input_as_handled()
			return
	super._input(event)

func _route_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id.begins_with("photo_lamp::"):
		var lamp := instance_from_id(int(action_id.get_slice("::", 1))) as DeskLamp
		if is_instance_valid(lamp) and is_ancestor_of(lamp):
			lamp.toggle()
		return
	if action_id.begins_with("field_tool::"):
		var tool := instance_from_id(int(action_id.get_slice("::", 1))) as FieldTool
		if is_instance_valid(tool) and is_ancestor_of(tool):
			tool.pick_up(self, _player, _inventory)
		return
	super._route_level_action(action_id, ctx)
	if _player.state == ShoulderPlayer3D.EXPLORE and not _player.is_mounted_on_prop() and not _player.is_carrying_two_handed():
		_player.trigger_controller_action(&"interact")


func _highlight_trim(target: StringName) -> void:
	for mat in _focus_trim:
		mat.emission_enabled = false
	_focus_trim.clear()
	if target == &"" or not is_inside_tree():
		return
	for inter in get_tree().get_nodes_in_group(Interactable.GROUP):
		if not is_ancestor_of(inter) or not inter is AcademyInteractable:
			continue
		var id: String = inter.resolved_id()
		var selected := id == String(target)
		for child in inter.get_children():
			if child is AcademyHotspot and child.resolved_id(id) == String(target):
				selected = true
		if not selected or inter.get_parent() == self:
			continue
		for mesh in inter.get_parent().find_children("*", "MeshInstance3D", true, false):
			var mat := mesh.material_override as StandardMaterial3D
			if mat != null and mat.has_meta("focus_trim") and not mat in _focus_trim:
				mat.emission = preload("res://framework/rendering/WhiteboxStyle.tres").focus
				mat.emission_energy_multiplier = 0.19
				mat.emission_enabled = true
				_focus_trim.append(mat)
		break


func _prepare_hands_for_two_handed() -> void:
	if not is_instance_valid(_inventory) or not _inventory.has_method("prepare_hands_for_two_handed"):
		return
	var prep_res: Variant = _inventory.call("prepare_hands_for_two_handed")
	if not (prep_res is Dictionary):
		return
	var stowed: Variant = (prep_res as Dictionary).get("stowed", [])
	if not (stowed is Array):
		return
	for rec_var in stowed:
		if not (rec_var is Dictionary):
			continue
		var rec: Dictionary = rec_var
		var target_cid := StringName(str(rec.get("target_container", "")))
		if target_cid == SLOT_INVENTORY_SCRIPT.CONTAINER_STRAP and _is_lantern_item(rec.get("item", {}) as Dictionary):
			if is_instance_valid(_player) and _player.has_method("mount_lantern_to_belt"):
				_player.call("mount_lantern_to_belt")
			break


func _is_lantern_item(item: Dictionary) -> bool:
	if item.is_empty():
		return false
	var item_id := preload("res://framework/inventory/InventoryItemData.gd").get_item_id(item).to_lower()
	if item_id.contains("lantern"):
		return true
	var cat := str(item.get("category", "")).to_lower()
	if cat == "lantern" or cat == "light_source":
		return true
	var tags: Variant = item.get("tags", [])
	if tags is Array:
		for t in tags:
			var ts := str(t).to_lower()
			if ts == "lantern" or ts == "light_source":
				return true
	return false


func _restore_stowed_hands() -> void:
	if not is_instance_valid(_inventory) or not _inventory.has_method("restore_stowed_hands"):
		return
	var restored: Variant = _inventory.call("restore_stowed_hands")
	if not (restored is Array):
		return
	for rec_var in restored:
		if not (rec_var is Dictionary):
			continue
		var rec: Dictionary = rec_var
		if _is_lantern_item(rec.get("item", {}) as Dictionary):
			if is_instance_valid(_player) and _player.has_method("restore_lantern_from_belt"):
				_player.call("restore_lantern_from_belt")
			break

## Auxiliary balls and crates use the same real hand slots as the primary exhibit.
func _carry_cargo(action: String) -> void:
	if not (action.begins_with("carry_ball::") or action.begins_with("carry_crate::")):
		return
	var prop := instance_from_id(int(action.get_slice("::", 1))) as RigidBody3D
	if not is_instance_valid(prop) or not is_ancestor_of(prop) or not prop.is_carryable():
		return
	if _player.is_carrying_two_handed() or _player.is_mounted_on_prop() or _player.is_riding_ball():
		runtime.toast("请先放下物品或离开座位")
		return
	# Access the top of a stack from the side, even if it is above eye level.
	for cart in get_tree().get_nodes_in_group(&"handcart"):
		if is_ancestor_of(cart):
			prop = cart.get_top_cargo(prop)
	_prepare_hands_for_two_handed()
	var uid: String = _inventory.add_item_to_container(SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, prop.make_inventory_item())
	if uid.is_empty():
		_restore_stowed_hands()
		runtime.toast("请先腾出双手")
		return
	_cargo = prop
	prop.set_carried_state(true)
	_player.hold_two_handed(prop)


func _drop_cargo(items: Array[Dictionary]) -> void:
	if not is_instance_valid(_cargo):
		return
	for item in items:
		if item.get("prop_instance_id", -1) != _cargo.get_instance_id():
			continue
		var prop := _cargo
		_cargo = null
		_player.release_two_handed()
		if prop.get_parent() != self:
			prop.reparent(self, true)
		var box := prop.has_method("get_crate_dimension")
		var half: float = prop.get_half_height() if box else prop.get_radius()
		var drop := _player.compute_drop_transform(0.85, half)
		if box:
			drop = drop.translated_local(Vector3.DOWN * half)
		prop.global_transform = drop
		prop.set_carried_state(false)
		var cart: RigidBody3D = _interface.placement.cart
		if is_instance_valid(cart) and _inventory.pending_world_drop != null:
			cart.secure_cargo(prop, _interface.placement.cart_cell)
		_restore_stowed_hands()
		return


func _thrown_cargo(prop: Node3D, _speed: Vector3, _spin: Vector3) -> void:
	if prop != _cargo:
		return
	_cargo = null
	_inventory.remove_item(SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND)
	_restore_stowed_hands()
