extends "res://tests/gameplay/gallery_fixture.gd"

func _exercise() -> void:
	hall._travel(10)
	await wait_frames(18)
	await _exercise_wrist(hall.get_node("Umbrella"))
	player.global_position = Vector3(-9.72, 0.02, 17.42)
	player.yaw = PI
	player.pitch = -0.42
	await wait_frames(18)
	await _exercise_wrist(hall.get_node("GrappleRope"))
	finished = true


func _exercise_wrist(tool: Node) -> void:
	_key(KEY_E)
	await wait_frames(18)
	var inv: Node = hall.get_inventory()
	var left = inv.get_storage_container(&"left_hand")
	var right = inv.get_storage_container(&"right_hand")
	var placement: Dictionary = left.get_placement_in_slot(0)
	check(player.field_tool == tool and tool.held and tool.wrist_mounted and not placement.is_empty(), "equip " + tool.name)
	if placement.is_empty() or not tool.held:
		return
	var uid: String = placement.uid
	check(placement.item.get("left_wrist",false) and not right.can_accept_item(placement.item), "wrist required")
	check(inv.can_drop_or_swap(left, uid, right, Vector2i.ZERO) == 0, "no drop onto right hand")
	check(inv.transfer_item(left, uid, right, Vector2i.ZERO).is_empty(), "cannot bypass with direct transfer")
	check(left.get_placement_in_slot(0).uid == uid and right.is_empty(), "failed moves are atomic")
	_key(KEY_TAB)
	check(not inv.swap_hands() and player.field_tool == tool, "cannot swap wrist away")
	var hands := player._carry_hands
	var skel := hands.get_skeleton()
	var hand := hands._grips[0]
	var measured: Array[float] = []
	var sample := func():
		var wrist := skel.global_transform * skel.get_bone_global_pose(hand.wrist).origin
		measured.append(wrist.distance_to(tool.cuff.global_position))
	hands.modification_processed.connect(sample)
	Input.action_press("move_down")
	await wait_frames(20)
	Input.action_release("move_down")
	hands.modification_processed.disconnect(sample)
	check(measured.size() > 3 and measured.max() < 0.06, "cuff stays on the moving left wrist")
	var note := {"id":"test_note", "display_name":"纸片", "grid_size":Vector2i.ONE}
	inv.add_item_to_container(&"right_hand", note)
	check(not inv.swap_hands() and right.has_item("test_note"), "keep the second item")
	inv.toggle_lock(left, uid)
	_key(KEY_Q)
	check(not tool.held and right.has_item("test_note") and not player.is_hand_item_locked() and left.is_locked(uid), "right hand takes priority over the locked wrist")
	inv.remove_item(&"right_hand")
	check(tool.held and player.is_hand_item_locked(), "free right hand restores wrist controls")
	inv.toggle_lock(left, uid)
	await wait_frames(9)
	_key(KEY_Q)
	await wait_frames(12)
	check(not tool.held and left.is_empty() and right.is_empty() and not tool.cuff.visible, "Q removes the active wearable")
