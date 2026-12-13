extends "res://tests/gameplay/gallery_fixture.gd"
## Player-facing inputs. Direct poses only set up repeatable approaches to the exhibits.
var inv: SlotInventory

func _exercise() -> void:
	inv = hall.get_inventory()
	await _lantern_handoff()
	await _drawer_transfer()
	await _cargo_interruptions()
	await _tool_focus()
	check(not guard.has_modal() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "no leftover menu or mouse grab")
	finished = true


func _lantern_handoff() -> void:
	hall._travel(4)
	var lamp: Lantern = hall.get_node("Lantern")
	player.global_position = Vector3(6.1, 0.02, -8.4)
	player.pitch = -0.32
	await wait_frames(12)
	_key(KEY_E)
	check(player.held_lantern == lamp and hall._lantern_slot == &"left_hand", "pick lantern off the desk")
	_key(KEY_R)
	var lit := lamp.is_on
	_key(KEY_H)
	check(inv.find_item_slot("brass_lantern") == &"pocket" and not lamp.visible, "H stows a lone off-hand item")
	var pocket := inv.get_storage_container(&"pocket")
	if pocket.is_empty():
		return
	inv.quick_equip_hand(pocket, pocket.get_placements()[0].uid)
	check(player.held_lantern == lamp and lamp.is_on == lit, "restore the switch state")
	_key(KEY_F)
	check(player._lantern_is_carried() and lamp.get_parent() == player.right_hand, "right hand can inspect the lantern")
	_key(KEY_R)
	check(lamp.is_on != lit, "right hand toggles once")
	_key(KEY_F)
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
	check(hand.has_item("chess_knight"), "pick the knight with E")
	if hand.is_empty():
		return
	var uid: String = hand.get_placement_in_slot(0).uid
	hand.set_pinned(uid, true)
	_key(KEY_F)
	_key(KEY_F)
	check(hand.is_pinned(uid), "swapping keeps the pin")
	inv.toggle_lock(hand, uid)
	_key(KEY_F)
	_key(KEY_H)
	_key(KEY_Q)
	check(hand.is_locked(uid), "F H Q respect the lock")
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
	_left(true)
	await wait_frames(25)
	check(not hall._interface.placement.visible and not player._throw_arc_visible, "no misleading locked preview")
	_left(false)
	_key(KEY_Q)
	check(player.held_two_handed == crate and hand.is_locked(uid), "locked crate cannot be thrown or put down")
	inv.toggle_lock(hand, uid)
	_left(true)
	await wait_frames(25)
	check(player._throw_arc_visible, "throw enabled after unlock")
	_key(KEY_M)
	_key(KEY_6)
	_left(false)
	await wait_frames(6)
	check(hall._station == 6 and player.held_two_handed == crate and not player._throw_lmb_held, "travel consumes pending release")
	_key(KEY_Q)
	await wait_frames(3)
	check(not player.held_two_handed and not inv.is_two_handed_active(), "free hands after travel")


func _tool_focus() -> void:
	hall._travel(12)
	await wait_frames(15)
	_key(KEY_E)
	var camera: Node = hall.get_node("PassageCamera")
	check(player.field_tool == camera, "E equips the camera")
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
