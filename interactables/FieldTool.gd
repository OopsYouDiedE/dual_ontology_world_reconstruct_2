@tool
extends InteractablePropBase
## The inventory owns the item. Only the active hand drives movement and input.
const Items := preload("res://framework/inventory/InventoryItemData.gd")
var actor: ShoulderPlayer3D
var level: Node
var inventory: Node
var model := Node3D.new()
var grip_height := 0.15
var pocket_sized := false
var wrist_mounted := false
var cuff: Node3D
var held := false
var _off_hand := false
var _belt_index := -1
var _on_belt: bool:
	get:
		return _belt_index >= 0
var _stored := false
var _aim := Label3D.new()
var _right_drag_px := -1.0

func _ready() -> void:
	add_child(model)
	add_child(_aim)
	_aim.text = "◎"
	_aim.font_size = 26
	_aim.outline_size = 5
	_aim.modulate = Finish.focus
	_aim.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_aim.fixed_size = true
	_aim.pixel_size = 0.001
	_aim.no_depth_test = true
	_aim.layers = 1 << 19
	_aim.hide()
	super._ready()
	if wrist_mounted:
		_build_cuff()
	if not Engine.is_editor_hint():
		configure_interactable("field_tool::%d" % get_instance_id(), title_key, "拿起", "", true, Vector3.UP * grip_height)

func pick_up(host: Node, player: ShoulderPlayer3D, bag: Node) -> void:
	if _stored or player.is_mounted_on_prop() or player.is_riding_ball():
		return
	var item := Items.make_item("tool_" + scene_file_path.get_base_dir().get_file(), title_key,
		Items.SIZE_SMALL if pocket_sized else Items.SIZE_MEDIUM, Vector2i.ONE if pocket_sized else Vector2i(2, 2))
	item.prop_instance_id = get_instance_id()
	item.prop_height = grip_height * 2.0
	item.allow_table_place = false
	item.preferred_hand = "left" if wrist_mounted else "right"
	item.belt_attachable = not wrist_mounted
	item.hand_actions = {"main": "tool", "off": "tool" if wrist_mounted else "support"}
	if wrist_mounted:
		item.left_wrist = true
	var target := &"left_hand" if wrist_mounted else &"right_hand"
	var other := &"right_hand" if wrist_mounted else &"left_hand"
	var current: Dictionary = bag.get_item(target)
	if not current.is_empty() and bag.get_item(other).is_empty():
		bag.swap_hands()
	if bag.add_item_to_container(target, item).is_empty():
		host.runtime.toast("请先腾出左腕" if wrist_mounted else "请先腾出右手")
		return
	level = host
	inventory = bag
	actor = player
	_stored = true
	interact_enabled = false
	_sync_interactable_node()
	if not bag.inventory_changed.is_connected(_sync_hand):
		bag.inventory_changed.connect(_sync_hand)
		bag.items_dropped_to_world.connect(_drop)
	_sync_hand()
	host.runtime.refresh_interactions()

func _sync_hand() -> void:
	var active: StringName = inventory.active_hand_id()
	held = _stored and inventory.get_item(active).get("prop_instance_id", -1) == get_instance_id() and inventory.hand_action(active) == &"tool"
	_off_hand = _stored and not held and inventory.get_item(&"left_hand").get("prop_instance_id", -1) == get_instance_id()
	_belt_index = -1
	var belt = inventory.get_storage_container(&"strap")
	if _stored and belt != null:
		for entry in belt.get_placements():
			if entry.item.get("prop_instance_id", -1) == get_instance_id():
				_belt_index = entry.slot_index
				break
	if held:
		if is_instance_valid(actor.field_tool) and actor.field_tool != self:
			actor.field_tool.cancel()
		actor.field_tool = self
		if actor._carry_hands:
			actor._carry_hands.active = true
			actor._carry_hands.tool = self
	elif actor.field_tool == self:
		_right_drag_px = -1.0
		cancel()
		actor.field_tool = null
		if actor._carry_hands:
			actor._carry_hands.tool = null
	model.visible = not _stored or held or _off_hand or _on_belt
	if cuff:
		cuff.visible = held or _off_hand
	_aim.hide()

func _drop(items: Array[Dictionary]) -> void:
	for item in items:
		if item.get("prop_instance_id", -1) != get_instance_id():
			continue
		_stored = false
		_sync_hand()
		global_transform = inventory.pending_world_drop if inventory.pending_world_drop is Transform3D else actor.compute_drop_transform(0.9, 0.0)
		model.transform = Transform3D.IDENTITY
		interact_enabled = true
		_sync_interactable_node()
		level.runtime.refresh_interactions()

func belt_offset() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3.DOWN * grip_height)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not (held or _off_hand or _on_belt):
		return
	var active := actor.state == ShoulderPlayer3D.EXPLORE and not actor.is_mounted_on_prop() and not actor.is_riding_ball()
	model.visible = active
	if _on_belt:
		if _belt_index < actor.belt_mounts.size():
			model.global_transform = actor.belt_mounts[_belt_index].global_transform * belt_offset()
		else:
			model.global_transform = actor.facing.global_transform.translated_local(Vector3(0.24, 0.91 - grip_height, 0.06))
		return
	if _off_hand:
		if active:
			model.global_transform = actor.hand.global_transform.translated_local(Vector3.DOWN * grip_height)
		return
	_aim.visible = active and not level._has_active_modal()
	if not _aim.visible:
		_right_drag_px = -1.0
	if not active:
		cancel()
		return
	var facing := Basis(Vector3.UP, actor.body_yaw)
	model.global_transform = Transform3D(facing, actor.global_position + facing * Vector3(-0.29 if wrist_mounted else 0.29, 1.14 - grip_height - actor._crouch_t*0.33, -0.39))
	_aim.global_position = actor.camera.global_position - actor.camera.global_basis.z * 2.0
	update_tool(delta)

func hand_target() -> Vector3:
	return model.to_global(Vector3.UP * grip_height)

func _build_cuff() -> void:
	cuff = Node3D.new()
	cuff.name = "LeftWristCuff"
	model.add_child(cuff)
	cuff.hide()
	_add_cyl(cuff, "Leather", 0.068, 0.063, 0.143, Vector3.ZERO, Finish.wood(Finish.hide_color), 24)
	var brass := Finish.hardware()
	for side in [-1, 1]:
		_add_cyl(cuff, "Rim", 0.071, 0.071, 0.014, Vector3.UP * side * 0.053, brass, 24)
	_add_box(cuff, "Catch", Vector3(0.038, 0.089, 0.026), Vector3(0, 0, 0.066), brass)

func fit_wrist(wrist: Vector3, elbow: Vector3) -> void:
	if not cuff or wrist.distance_squared_to(elbow) < 0.001:
		return
	var axis := wrist.direction_to(elbow)
	var side := model.global_basis.x.slide(axis).normalized()
	if side.is_zero_approx():
		side = model.global_basis.y.slide(axis).normalized()
	cuff.global_transform = Transform3D(Basis(side, axis, side.cross(axis)), wrist + axis * 0.047)

var _ray_query := PhysicsRayQueryParameters3D.new()
var _ray_exclude: Array[RID] = []

func ray(a: Vector3, b: Vector3, mask := 5) -> Dictionary:
	_ray_query.from = a
	_ray_query.to = b
	_ray_query.collision_mask = mask
	_ray_exclude.clear()
	_ray_exclude.append(actor.get_rid())
	_ray_query.exclude = _ray_exclude
	return get_world_3d().direct_space_state.intersect_ray(_ray_query)

func handle_event(event: InputEvent) -> bool:
	if actor.is_mounted_on_prop() or actor.is_riding_ball():
		return false
	# With a free cursor, holding the secondary button is also camera look.
	# Count travel, not displacement, so dragging back to the start is safe.
	if event is InputEventMouseMotion and _right_drag_px >= 0.0:
		_right_drag_px += event.relative.length()
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					_right_drag_px = 0.0
				else:
					_right_drag_px = -1.0
					secondary()
			elif _right_drag_px >= 0.0:
				if _right_drag_px < 5.0:
					secondary()
				_right_drag_px = -1.0
			return true
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_right_drag_px = -1.0
			primary()
			return true
	return false

func on_fast_travel() -> void:
	cancel()

func primary() -> void:
	pass

func secondary() -> void:
	cancel()

func cancel() -> void:
	pass

func update_tool(_dt: float) -> void:
	pass

func assist_motion(_wish: Vector3, _dt: float) -> void:
	pass

func hint() -> String:
	return "左键  使用     右键  取消"
