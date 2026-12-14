extends "res://tests/gameplay/gallery_fixture.gd"
## Player-facing inputs. Direct poses only set up repeatable approaches to the exhibits.
var inv: SlotInventory

func _exercise() -> void:
	inv = hall.get_inventory()
	await _tool_belt()
	await _lantern_handoff()
	await _drawer_transfer()
	await _cargo_interruptions()
	await _tool_focus()
	check(not guard.has_modal() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "no leftover menu or mouse grab")
	finished = true


func _tool_belt() -> void:
	hall._travel(1)
	var belt := hall.get_node("ToolBelt") as MeshInstance3D
	check(inv.get_storage_container(&"strap") == null and belt.mesh != null, "belt starts on desk with slots locked")
	player.global_position = Vector3(-5.85, 0.02, 1.03)
	player.pitch = -0.45
	await wait_frames(16)
	_key(KEY_E)
	await wait_frames(8)
	var slots := inv.get_storage_container(&"strap")
	check(slots != null and slots.max_items == 3 and inv.are_both_hands_empty(), "E wears belt without filling either hand")
	check(player.is_ancestor_of(belt) and belt.get_parent() is BoneAttachment3D and not belt.get_node("Interactable").enabled, "wear the original belt on hips")
	check(player.belt_mounts.size() == 3 and player.belt_mounts[0].position.x < 0 and player.belt_mounts[2].position.x > 0, "three distinct waist mounts")
	check(not hall._surface.display_blockers.has(belt) and not hall._interface.equip_tool_belt(), "clear desk and prevent duplicate equip")
	hall._travel(2)
	await wait_frames(8)
	var at := player.to_local(belt.global_position)
	if slots != null:
		for i in 4:
			var uid := inv.add_item_to_container(&"strap", {"id": "probe_%d" % i, "belt_attachable": true})
			check(uid.is_empty() == (i == 3), "three independent tool slots, no overflow")
		for entry in slots.get_placements():
			inv.remove_item_by_uid(&"strap", entry.uid)
	check(at.y > 0.67 and at.y < 1.1 and at.slide(Vector3.UP).length() < 0.25, "belt follows waist across stations")


func _return_to_desk(desk: GridTable, prop: Node3D, id: String) -> void:
	var grid: Node = hall._interface.placement
	var start := player.global_position
	if prop == hall._lantern:
		player.global_position = desk.to_global(Vector3(-0.7, 0.02, 1.15))
		await wait_frames(3)
		check(grid.target_table == desk and not grid.valid, "desk lamp still blocks the lantern")
		_key(KEY_Q)
		check(inv.has_item(id) and desk.get_placed_count() == 0, "blocked drop retains lantern")
		var blocked: Vector2i = grid.table_cell
		var lit: bool = prop.is_on
		_key(KEY_R)
		await wait_frames(2)
		check(grid.valid and grid.table_cell != blocked, "R skips cells obstructed by the desk lamp")
		check(prop.is_on == lit, "cycling the preview does not toggle the lantern")
	else:
		player.global_position = desk.to_global(Vector3(-0.65, 0.02, 1.05))
		await wait_frames(3)
		check(not grid.valid, "satchel occupies space before it is picked up")
		_key(KEY_R)
		check(grid.valid, "R skips the satchel")
	player.global_position = desk.to_global(Vector3(0.6, 0.02, 1.15))
	await wait_frames(4)
	check(grid.target_table == desk and grid.valid, id + " previews on its display desk")
	var nearest: Vector2i = grid.table_cell
	_key(KEY_R)
	var cell: Vector2i = grid.table_cell
	await wait_frames(3)
	check(grid.valid and grid.table_cell == cell and cell != nearest, id + " R selects a stable alternate slot")
	player.global_position = desk.to_global(Vector3(0.3, 0.02, 1.15))
	await wait_frames(3)
	player.global_position = desk.to_global(Vector3(0.6, 0.02, 1.15))
	await wait_frames(3)
	check(grid.table_cell == nearest, id + " moving the aim resets the slot")
	_key(KEY_R)
	if prop == hall._lantern:
		var was_on: bool = prop.is_on
		_place_item()
		check(prop.is_on != was_on and inv.has_item(id), "primary click uses the main-hand lantern even over a valid desk")
		_key(KEY_Q)
	else:
		_place_item()
	await wait_frames(24)
	check(desk.get_object_at_cell(cell) == prop and not inv.has_item(id), id + " place the original object")
	check(is_equal_approx(prop.position.y, desk.table_height), id + " rests on the desktop")
	_key(KEY_E)
	await wait_frames(3)
	check(desk.get_placed_count() == 0 and inv.has_item(id), id + " E recovers item and frees cell")
	player.global_position = start
	await wait_frames(3)


func _lantern_handoff() -> void:
	hall._travel(4)
	var lamp: Lantern = hall.get_node("Lantern")
	player.global_position = Vector3(6.1, 0.02, -8.4)
	player.pitch = -0.32
	await wait_frames(12)
	_key(KEY_E)
	check(player.held_lantern == lamp and hall._lantern_slot == &"right_hand", "pick lantern off the desk")
	await _return_to_desk(hall.get_node("LightDesk"), lamp, "brass_lantern")
	_key(KEY_R)
	var lit := lamp.is_on
	_key(KEY_H)
	check(inv.find_item_slot("brass_lantern") == &"pocket" and not lamp.visible, "H stows the main item")
	var pocket := inv.get_storage_container(&"pocket")
	if pocket.is_empty():
		return
	inv.quick_equip_hand(pocket, pocket.get_placements()[0].uid)
	check(player.held_lantern == lamp and lamp.is_on == lit, "restore the switch state")
	_key(KEY_F)
	check(hall._lantern_slot == &"right_hand", "F no longer swaps hands")
	_key(KEY_TAB)
	check(not hall.get_inventory_hud().is_menu_open() and inv.are_both_hands_empty(), "Tab frees the right hand without opening inventory")
	check(inv.is_item_stowed_in_strap("brass_lantern") and player.is_lantern_belt_mounted() and lamp.is_on == lit, "waist preserves light")
	_place_item()
	check(lamp.is_on == lit and inv.has_item("brass_lantern"), "waist lamp ignores primary click")
	_key(KEY_R)
	check(lamp.is_on != lit, "waist light toggles once")
	_key(KEY_TAB)
	check(player._lantern_is_carried() and lamp.get_parent() == player.right_hand, "Tab draws into right hand")
	_key(KEY_TAB, true)
	_place_item()
	check(lamp.is_on != lit and hall._lantern_slot == &"left_hand", "supporting lamp ignores primary click")
	# Exercise two actual items rather than two copies of a hand slot.
	hall._travel(1)
	player.global_position = Vector3(-5.85, 0.02, 0.4)
	player.pitch = -0.30
	await wait_frames(16)
	_key(KEY_E)
	check(inv.get_item(&"right_hand").get("id") == "chess_knight" and inv.active_hand_action() == &"place", "right hand owns the click")
	_key(KEY_TAB, true)
	_place_item()
	check(lamp.is_on == lit and inv.has_item("chess_knight"), "using the lamp leaves the off-hand knight intact")
	_place_item()
	_key(KEY_TAB, true)
	await wait_frames(4)
	check(inv.active_hand_action() == &"place" and inv.hand_action(&"left_hand") == &"support", "swap changes the active function")
	_place_item()
	await wait_frames(18)
	check(hall.get_node("PickupDesk").is_ancestor_of(hall._knight) and player.held_lantern == lamp and lamp.is_on != lit, "ordinary main hand places without dropping the lamp")
	_key(KEY_TAB)
	hall._travel(4)
	player.yaw = 0.0
	player.global_position = Vector3(4.55, 0.02, -9.4)
	await wait_frames(2)
	var expected: Vector3 = hall._interface.placement.global_position
	_key(KEY_Q)
	await wait_frames(20)
	check(lamp.get_parent() == hall and lamp.global_position.distance_to(expected) < 0.02, "old hand animation cannot drag a dropped lantern away")
	check(lamp.is_on != lit and lamp.get_interactable().enabled, "world lantern lit and reusable")


func _drawer_transfer() -> void:
	hall._travel(1)
	player.global_position = Vector3(-5.65, 0.02, 0.1)
	player.pitch = -0.30
	await wait_frames(15)
	_key(KEY_E)
	var hand := inv.get_storage_container(&"right_hand")
	check(hand.has_item("chess_knight"), "E retrieves the placed knight into the free main hand")
	await _return_to_desk(hall.get_node("PickupDesk"), hall._knight, "chess_knight")
	check(hand.has_item("chess_knight"), "knight ready for drawer transfer")
	if hand.is_empty():
		return
	var uid: String = hand.get_placement_in_slot(0).uid
	hand.set_pinned(uid, true)
	_key(KEY_TAB)
	_key(KEY_TAB)
	check(hand.is_pinned(uid), "swapping keeps the pin")
	inv.toggle_lock(hand, uid)
	_key(KEY_TAB)
	_key(KEY_H)
	_place_item()
	check(hand.is_locked(uid), "Tab H and left click respect the lock")
	player.global_position = Vector3(-5.65, 0.02, -1.6)
	await wait_frames(16)
	_key(KEY_E)
	await wait_frames(28)
	var ui: Node = hall._drawer_ui
	var drawer: Node = hall.get_node("DresserDrawer")
	check(ui._gazing_drawer and drawer.is_open, "E focuses the drawer")
	var source: Vector2 = ui.get_inventory_item_screen_center(&"right_hand", uid)
	var cell: Vector2 = ui.get_drawer_cell_screen_center(0, 0)
	_left(true, source)
	_move_mouse(cell)
	_left(false, cell)
	check(hand.is_locked(uid) and drawer.get_item_count() == 0, "drag respects the lock")
	inv.toggle_lock(hand, uid)
	_left(true, source)
	_move_mouse(cell)
	check(ui.is_dragging_item() and ui._hover_drawer_valid, "drag over a free cell")
	_cancel()
	_left(false, cell)
	check(ui._gazing_drawer and not ui.is_dragging_item() and hand.has_item("chess_knight"), "secondary click cancels only the drag")
	_left(true, source)
	_move_mouse(cell)
	inv.toggle_lock(hand, uid)
	_left(false, cell)
	check(not ui.is_dragging_item() and hand.is_locked(uid) and drawer.get_item_count() == 0, "locking during drag invalidates the drop")
	inv.toggle_lock(hand, uid)
	_left(true, source)
	_move_mouse(cell)
	_left(false, cell)
	check(hand.is_empty() and drawer.get_item_count() == 1, "drag deposits one item")
	if drawer.get_item_count() == 1:
		var at: Vector2 = ui.get_drawer_item_screen_center(drawer.get_placed_items()[0].id)
		_left(true, at)
		_left(false, at)
		check(drawer.get_item_count() == 0 and inv.has_item("chess_knight"), "click returns the same item")
	_cancel()
	check(not guard.has_modal(), "drawer releases focus")


func _cargo_interruptions() -> void:
	hall._travel(2)
	player.global_position = Vector3(5.05, 0.02, 1.28)
	player.pitch = -0.45
	await wait_frames(16)
	_key(KEY_E)
	await wait_frames(18)
	var crate: Node3D = player.held_two_handed
	check(crate == hall._cargo and is_instance_valid(crate), "E lifts cargo")
	if not crate:
		return
	var hand := inv.get_storage_container(&"right_hand")
	var uid: String = hand.get_placement_in_slot(0).uid
	inv.toggle_lock(hand, uid)
	await wait_frames(3)
	_throw_button(true)
	await wait_frames(25)
	check(not hall._interface.placement.visible and not player._throw_arc_visible, "no misleading locked preview")
	_throw_button(false)
	_place_item()
	check(player.held_two_handed == crate and hand.is_locked(uid), "locked crate cannot be thrown or put down")
	inv.toggle_lock(hand, uid)
	_throw_button(true)
	await wait_frames(25)
	check(player._throw_arc_visible, "throw enabled after unlock")
	_key(KEY_M)
	_key(KEY_6)
	_throw_button(false)
	await wait_frames(6)
	check(hall._station == 6 and player.held_two_handed == crate and not player._throw_held, "travel consumes pending release")
	var throws: Array[Node3D] = []
	player.two_handed_throw_requested.connect(func(prop: Node3D, _velocity: Vector3, _spin: Vector3) -> void:
		throws.append(prop)
	, CONNECT_ONE_SHOT)
	_throw_button(true)
	_throw_button(false)
	await wait_frames(3)
	check(throws == [crate] and not player.held_two_handed and not inv.is_two_handed_active(), "quick right tap throws instead of placing")


func _tool_focus() -> void:
	hall._travel(12)
	await wait_frames(15)
	_key(KEY_E)
	var camera: Node = hall.get_node("PassageCamera")
	check(player.field_tool == camera, "E equips the camera")
	_key(KEY_TAB)
	await wait_frames(2)
	_place_item()
	check(camera.model.visible and player.field_tool == null and camera._on_belt and inv.are_both_hands_empty() and camera.negative == null, "waist camera cannot fire or fall through to placement")
	_key(KEY_TAB)
	check(player.field_tool == camera and inv.active_hand_action() == &"tool", "Tab restores camera controls")
	_key(KEY_2)
	await wait_frames(3)
	check(camera.model.global_position.distance_to((player.belt_mounts[1].global_transform * camera.belt_offset()).origin) < 0.01, "camera follows the selected mount")
	check(inv.find_item_slot("tool_passage_camera") == &"strap_1", "number key targets a specific waist slot")
	hall._free_hand_action("pickup_lantern", hall._lantern)
	var hand := inv.get_storage_container(&"right_hand")
	var uid: String = hand.get_placement_in_slot(0).uid
	hand.set_pinned(uid, true)
	_key(KEY_TAB)
	check(player.field_tool == camera and player.is_lantern_belt_mounted(), "Tab draws camera and hooks lantern")
	check(player.belt_lantern_socket.get_parent() == player.belt_mounts[1], "swapped lantern takes the camera mount")
	check(inv.get_storage_container(&"strap").is_pinned(uid), "waist swap preserves pin")
	_key(KEY_TAB)
	check(camera._on_belt and player.field_tool == null and hand.is_pinned(uid) and inv.active_hand_action() == &"toggle_lantern", "next Tab returns the original lamp")
	_key(KEY_TAB)
	check(player.field_tool == camera and player.is_lantern_belt_mounted(), "camera works with waist light")
	_key(KEY_3)
	await wait_frames(18)
	check(camera._belt_index == 2 and player.belt_lantern_socket.get_parent() == player.belt_mounts[1] and inv.are_both_hands_empty(), "two tools hang independently")
	_key(KEY_3)
	var menu: Button = hall._test_hud._actions.get_child(-1)
	var at := menu.get_global_rect().get_center()
	_move_mouse(at)
	_left(true, at)
	_left(false, at)
	check(paused and camera.negative == null, "clicking pause never fires the shutter")
	if paused:
		_key(KEY_ESCAPE)
	if paused:
		hall._interface.close_pause()
	_move_mouse(Vector2(640, 360))
	_left(true, Vector2(640, 360))
	_left(false, Vector2(640, 360))
	check(camera.negative != null, "world click operates the shutter")
	_key(KEY_M)
	_cancel()
	check(camera.negative != null and not guard.has_modal(), "directory cancel preserves the picture")
	_cancel()
	check(camera.negative == null, "second cancel discards only the picture")
	_key(KEY_Q)
	check(player.field_tool == null, "put camera down")
	var belt := inv.get_storage_container(&"strap")
	inv.toggle_lock(belt, uid)
	_key(KEY_TAB)
	check(inv.are_both_hands_empty() and belt.is_locked(uid), "Tab skips a locked belt item")
	inv.toggle_lock(belt, uid)
	inv.add_item_to_container(&"right_hand", {"id": "note", "grid_size": Vector2i.ONE})
	_key(KEY_TAB)
	check(hand.is_pinned(uid) and inv.get_item(&"left_hand").get("id") == "note", "pass ordinary item to free left hand to draw a tool")
	_key(KEY_TAB)
	check(player.is_lantern_belt_mounted() and inv.get_item(&"left_hand").get("id") == "note", "holstering leaves the supporting hand alone")
