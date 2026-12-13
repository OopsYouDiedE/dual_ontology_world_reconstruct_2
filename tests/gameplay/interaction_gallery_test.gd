extends SceneTree
## Run headless, or add -- --capture --no-rule-save --no-mouse-capture on Forward+.
const SCENE := "res://levels/sandbox/test_综合_交互演示厅/test_综合_交互演示厅.tscn"
const OUT := "res://.runtime/interactable_review"
var failures := 0
var finished := false
var hall: Node
var player: ShoulderPlayer3D
var guard: Node

class TestPlayer extends ShoulderPlayer3D:
	func _is_window_focused() -> bool:
		return true

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func wait_frames(count: int) -> void:
	for i in count:
		await physics_frame

func capture(id: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + "/gallery" + id + ".png")

func _run() -> void:
	guard = root.get_node("WindowFocusMouseGuard")
	guard.disable_mouse_capture()
	hall = load(SCENE).instantiate()
	hall.get_node("Player").set_script(TestPlayer)
	root.add_child(hall)
	current_scene = hall
	player = hall.get_node("Player")
	await wait_frames(25)
	var paths := {}
	for node in hall.get_children():
		if node.scene_file_path.begins_with("res://interactables/"):
			paths[node.scene_file_path] = true
	var assets: Array = preload("res://addons/archbuilder/prefab_browser/asset_registry.gd").build_index()
	for asset in assets:
		if asset.path.begins_with("res://interactables/"):
			check(paths.has(asset.path), "Missing " + asset.path)
	check(paths.size() >= 22, "all exhibits")
	check(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "cursor")
	if "--capture" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
		await capture("")
		hall._directory.open(0)
		await capture("_menu")
		hall._directory.close()
		for station in range(1, 13):
			hall._travel(station)
			await wait_frames(10)
			await capture(str(station))
		hall._travel(0)
	await _exercise()
	check(finished, "tour interrupted")
	print("Interaction gallery: %d prefabs, %d failures" % [paths.size(), failures])
	hall.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)

func _exercise() -> void:
	hall._travel(10)
	await wait_frames(15)
	_act("Umbrella")
	var umbrella: Node = hall.get_node("Umbrella")
	check(player.field_tool == umbrella,"gallery gear")
	umbrella.primary()
	Input.action_press("move_up")
	for i in 205:
		await physics_frame
		if player.global_position.z > 28.0:
			break
	Input.action_release("move_up")
	await wait_frames(28)
	check(player.is_on_floor() and player.global_position.y >= 1.54 and player.global_position.z > 27.6, "mattress to canopy to landing")
	check(not player._carry_hands.gliding and player._carry_hands._suspension < 0.01, "landing restores grounded legs")
	_cancel()
	_key(KEY_Q)
	await wait_frames(3)
	check(player.field_tool == null,"return to free hands")
	hall._travel(12)
	await wait_frames(16)
	_key(KEY_E)
	await wait_frames(5)
	var camera: Node = hall.get_node("PassageCamera")
	check(player.field_tool == camera, "gallery camera pickup")
	if camera.held:
		camera.primary()
		check(camera.negative != null and camera.negative.objects.size() == 3, "gallery shutter")
		player.yaw = PI / 2.0
		player.pitch = -0.12
		await wait_frames(25)
		check(camera.preview.visible, "gallery photo wall")
		camera.primary()
		await wait_frames(12)
		check(camera.room != null and camera.room.has_node("PhotoBall"), "gallery physical duplicate")
		_key(KEY_Q)
		await wait_frames(6)
	var pool_ball: RigidBody3D = hall.get_node("LiftBall1")
	hall._travel(11)
	await wait_frames(13)
	_key(KEY_E)
	await wait_frames(18)
	check(player.held_two_handed == pool_ball, "water court starts with ball in reach")
	_key(KEY_SPACE)
	await wait_frames(74)
	check(player.water_release_ready(), "gallery jump into pool")
	_key(KEY_Q)
	await wait_frames(28)
	check(pool_ball.global_position.y > 9 and hall._cargo == null, "gallery jet clears roof")
	for i in range(1, 13):
		hall._directory.open(0)
		hall._directory._buttons[i-1].pressed.emit()
		await wait_frames(3)
		check(hall._station == i and player.is_on_floor(), "station %d" % i)
	_key(KEY_M)
	check(hall._directory.visible, "directory opens")
	_cancel()
	check(not guard.has_modal(), "directory closes")
	_key(KEY_M)
	_key(KEY_1)
	check(hall._station == 1 and not guard.has_modal(), "travel by keyboard")
	var inv: Node = hall.get_inventory()
	_act("Satchel")
	_act("ChessKnightPickup")
	_act("DresserDrawer")
	await wait_frames(24)
	var hand: Variant = inv.get_storage_container(&"right_hand")
	var p: Dictionary = hand.get_placement_in_slot(0)
	check(not p.is_empty() and hall._drawer_ui.quick_deposit_from_inventory(hand, p.uid), "store knight")
	check(hall.get_node("DresserDrawer").get_item_count() == 1, "drawer contents")
	var entries: Array = hall.get_node("DresserDrawer").get_placed_items()
	check(not entries.is_empty() and hall._drawer_ui.quick_take_to_inventory(entries[0].id), "recover knight")
	_cancel()
	check(not guard.has_modal() and player.state == ShoulderPlayer3D.EXPLORE, "exit drawer with one click")
	_act("DresserDrawer")
	await wait_frames(6)
	_key(KEY_W)
	check(not guard.has_modal() and player.state == ShoulderPlayer3D.EXPLORE and not hall.get_node("DresserDrawer").is_open, "movement releases drawer camera")
	hall._travel(2)
	_act("GridTable")
	for slot in [&"pocket", &"bag", &"right_hand", &"left_hand"]:
		var storage: Variant = inv.get_storage_container(slot)
		if not storage:
			continue
		for rec in storage.get_placements():
			if rec.item.id == "chess_knight":
				hall.quick_place_from_inventory(storage, rec.uid)
	check(hall.get_table().is_ancestor_of(hall._knight), "drawer knight on table")
	check(hall.pickup_object_from_table(hall._knight).ok, "take original knight")
	_cancel()
	hall._travel(2)
	_key(KEY_Q)
	check(hall._knight.visible and hall._knight.get_interactable().action_id == "collect_knight", "return knight to world")
	_act("CrateLarge")
	player.global_position = hall.get_table().to_global(Vector3(0, 0.02, 1.18))
	await wait_frames(20)
	var large := player.held_two_handed
	_key(KEY_Q)
	check(large.is_table_placed(), "80 cm crate fits full table depth")
	check(hall.pickup_object_from_table(large).ok, "retrieve large box")
	hall._travel(5)
	var cart := hall.get_node("Handcart") as RigidBody3D
	player.global_position = cart.to_global(Vector3(0, 0.02, 1.46))
	await wait_frames(8)
	_key(KEY_Q)
	await wait_frames(6)
	check(large in cart.get_cargo_bodies() and large.freeze, "large crate occupies deck")
	_act("Freight1")
	await wait_frames(4)
	var grid: Node = hall._interface.placement
	check(grid.occupied_cells == 63 and not grid.valid, "large load blocks every slot")
	player.yaw += PI
	await wait_frames(8)
	_key(KEY_Q)
	_act("CrateLarge")
	await wait_frames(8)
	player.yaw = 0
	await wait_frames(8)
	_key(KEY_Q)
	hall._travel(2)
	_act("CrateSmall")
	player.global_position = hall.get_table().to_global(Vector3(0, 0.02, 1.18))
	await wait_frames(26)
	var preview: Node = hall._interface.placement
	check(preview.on_table and preview.valid, "walk-up tabletop preview")
	var quick_box := player.held_two_handed
	_left(true)
	await wait_frames(21)
	check(player._throw_lmb_held, "intentional long press begins aim")
	_cancel()
	_left(false)
	await wait_frames(3)
	check(player.held_two_handed == quick_box and not player._throw_lmb_held, "right click cancels charge through release")
	_left(true)
	_left(false)
	check(quick_box.is_table_placed() and not player.is_carrying_two_handed(), "short click commits grid placement")
	check(hall.pickup_object_from_table(quick_box).ok, "lift from quick placement")
	await wait_frames(8)
	hall.runtime.refresh_interactions()
	_key(KEY_E)
	check(hall._surface._placing_mode, "E opens rotated table")
	var crate: Node3D = player.held_two_handed
	var result: Dictionary = hall.place_held_item_at_cell(Vector2i(1, 1))
	check(result.get("node") == crate and crate.is_table_placed(), "physical table")
	check(hall.pickup_object_from_table(crate).ok and player.held_two_handed == crate, "take original crate")
	_cancel()
	hall._travel(5)
	player.global_position = cart.to_global(Vector3(-0.24, 0.02, 1.46))
	await wait_frames(5)
	check(grid.valid and grid.cart == cart, "crate targets cart")
	_key(KEY_Q)
	await wait_frames(14)
	check(cart.get_cargo_count() == 1 and crate in cart.get_cargo_bodies(), "load same crate on cart")
	for cargo in ["Freight1", "Freight2", "Freight3", "Weight", "SwingCrate"]:
		_act(cargo)
		await wait_frames(3)
		_key(KEY_R)
		await wait_frames(2)
		check(grid.valid and grid.on_cart, "R selects empty deck position for " + cargo)
		_key(KEY_Q)
		await wait_frames(4)
	check(cart.get_cargo_count() == 6, "load all six slots")
	if "--capture" in OS.get_cmdline_user_args():
		await capture("_loaded")
	hall.runtime.refresh_interactions()
	_key(KEY_E)
	check(player.mounted_prop == cart, "push loaded cart")
	var start := cart.global_position
	var local := cart.to_local(crate.global_position)
	Input.action_press("move_up")
	Input.action_press("move_right", 0.2)
	await wait_frames(60)
	Input.action_release("move_up")
	Input.action_release("move_right")
	check(cart.global_position.distance_to(start) > 0.25, "cart moves under load")
	check(cart.to_local(crate.global_position).distance_to(local) < 0.001 and cart.get_cargo_count() == 6, "slots retained while moving")
	_key(KEY_E)
	await wait_frames(20)
	hall._on_level_action(crate.get_interactable().action_id, {})
	check(player.held_two_handed == crate and cart.get_cargo_count() == 5, "unload secured crate")
	player.global_position = Vector3(-9.4, 0.4, -22)
	player.yaw = PI / 2
	await wait_frames(5)
	var ramp_target: Transform3D = grid.global_transform
	check(grid.valid and ramp_target.basis.y.x > 0.1, "ramp preview follows slope")
	_key(KEY_Q)
	await wait_frames(28)
	check(not crate.freeze and crate.global_position.distance_to(ramp_target.origin) < 0.05 and crate.global_basis.y.dot(ramp_target.basis.y) > 0.999, "crate rests on ramp")
	await wait_frames(20)
	hall._travel(3)
	_act("ChessboardEndgame")
	check(hall._board.is_playing and player.state == ShoulderPlayer3D.TABLE_FOCUS, "chess mode")
	_cancel()
	check(not hall._board.is_playing and not guard.has_modal(), "exit chess")
	await wait_frames(25)
	player.global_position = hall._chair.global_position + Vector3.RIGHT
	player.yaw = PI - 0.12
	_act("SwivelChair")
	check(player.mounted_prop == hall._chair, "chair")
	await wait_frames(4)
	check(absf(angle_difference(player.body_yaw, player.yaw)) < 0.03, "chair matches view on entry")
	player._apply_look_delta(Vector2(1.2, 0))
	await wait_frames(36)
	var seat := hall._chair.get_seat_world_transform() as Transform3D
	check(Vector3.FORWARD.rotated(Vector3.UP, player.yaw).dot(-seat.basis.z) > 0.995, "chair tracks across PI")
	check(absf(angle_difference(player.body_yaw, player.yaw)) < 0.05, "chair and rider agree")
	if "--capture" in OS.get_cmdline_user_args():
		await capture("_chair")
	_key(KEY_E)
	await wait_frames(20)
	hall._travel(4)
	var glass: Node = hall.get_node("Mirror1")
	check(glass.is_reflecting() and glass.get_active_reflected_dir().y < 0, "lamp lights mirror and floor")
	await wait_frames(8)
	check(hall.get_node("Sun").light_energy < 0.06, "optics dark room")
	_key(KEY_T)
	await wait_frames(8)
	check(glass.trace_visible and glass._trace_mesh.mesh.get_surface_count() == 1, "ray trace overlay")
	if "--capture" in OS.get_cmdline_user_args():
		await capture("_optics")
	_key(KEY_T)
	var on: bool = hall.get_node("DeskLamp").is_on
	_act("DeskLamp")
	check(on != hall.get_node("DeskLamp").is_on, "lamp switch")
	await wait_frames(10)
	check(not glass.is_reflecting(), "no reflected light after switch off")
	_act("Lantern")
	await wait_frames(18)
	check(player.held_lantern == hall._lantern and not hall._lantern.get_interactable().enabled, "hand lantern")
	var mirror: Node = hall.get_node("Mirror1")
	var yaw: float = mirror.mirror_yaw_deg
	_act("Mirror1")
	await wait_frames(20)
	check(yaw != mirror.mirror_yaw_deg, "mirror yaw")
	hall._travel(2)
	_act("GridTable")
	check(hall.place_held_item_at_cell(Vector2i(3, 3)).get("node") == hall._lantern, "same lantern on table")
	check(hall.pickup_object_from_table(hall._lantern).ok and hall._lantern == player.held_lantern, "retrieve lantern")
	_cancel()
	hall._travel(4)
	_key(KEY_Q)
	check(hall._lantern.visible and hall._lantern.get_parent() == hall and hall._lantern.get_interactable().enabled, "drop lantern")
	hall._travel(6)
	_act("RollingBarrel")
	check(hall.get_node("RollingBarrel").is_horizontal(), "tip barrel")
	_act("Ball40")
	check(player.is_carrying_two_handed(), "carry ball")
	hall._travel(7)
	player.global_position = hall.get_node("Swing").to_global(Vector3(0, 0.02, 1.0))
	player.yaw = -PI / 2 + 0.18
	_act("Swing")
	await wait_frames(22)
	check(absf(player.yaw + PI / 2) < 0.02 and absf(player.body_yaw - player.yaw) < 0.01, "opposite swing facing and rear camera")
	var rig := player._char_anim.rig()
	var pelvis: Vector3 = rig.skeleton.global_transform * rig.skeleton.get_bone_global_pose(rig.bone("Hips")).origin
	check(pelvis.distance_to(hall.get_node("Swing")._seat_root.global_position) < 0.23, "sit on seat even after pickup")
	if "--capture" in OS.get_cmdline_user_args():
		await capture("_rider")
	check(player.is_mounted_on_prop() and player.is_carrying_two_handed(), "swing with ball")
	_key(KEY_E)
	await wait_frames(24)
	hall._travel(8)
	var basket: Node = hall.get_node("PulleyBasket")
	var ball := player.held_two_handed as RigidBody3D
	_key(KEY_Q)
	if is_instance_valid(ball):
		ball.global_position = basket.get_basket_drop_target_global_position() + Vector3.UP * 0.5
	await wait_frames(48)
	check(basket.get_total_mass() > 0, "weigh ball")
	await wait_frames(48)
	check(basket.is_ratchet_locked(), "load locks the pulley")
	_act("RatchetReleaseLever")
	check(not basket.is_ratchet_locked(), "release lever")
	hall._travel(9)
	player.global_position = Vector3(-0.5, 0.02, -42.2)
	_act("Climb")
	check(player.mounted_prop == hall.get_node("Climb"), "mounted ladder")
	Input.action_press("move_up")
	await wait_frames(26)
	Input.action_release("move_up")
	check(player.mounted_prop.get_climb_progress() > 0.16, "ascend by input")
	player.yaw = -0.92
	await wait_frames(20)
	check(player._ladder_pose.active and not player._char_anim.is_feature_enabled(&"foot_ik"), "rung IK replaces floor IK")
	if "--capture" in OS.get_cmdline_user_args():
		await capture("_climb")
	_key(KEY_E)
	check(not player._ladder_pose.active and player._char_anim.is_feature_enabled(&"foot_ik"), "floor IK restored")
	await wait_frames(20)
	var ladder: Node3D = hall.get_node("Folded")
	_act("Folded")
	player.global_position = Vector3(2.1, 0.02, -43.5)
	player.yaw = -PI/2
	await wait_frames(3)
	_key(KEY_F)
	await wait_frames(40)
	check(ladder.is_passable_bridge(), "ladder spans gap")
	player.global_position = Vector3(5.5, 0.02, -43.5)
	_key(KEY_R)
	check(player.held_two_handed == ladder, "recover bridge on far bank")
	_key(KEY_Q)
	check(ladder.get_parent() == hall, "put folded ladder down")
	check(not guard.has_modal() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "cursor after tour")

	# Return to a station after a visitor has parked a box at the usual destination.
	hall._travel(2)
	var arrival := player.global_position
	hall._travel(0)
	var obstacle := hall.get_node("CrateLarge") as RigidBody3D
	obstacle.global_position = arrival
	await wait_frames(4)
	hall._travel(2)
	check(hall._station == 2 and player.global_position.distance_to(arrival) >= 0.95, "occupied arrival sidestep")
	await _check_stack()
	await _check_steps()
	hall._travel(5)
	_act("Stack_3_0")
	await wait_frames(22)
	_left(true)
	await wait_frames(27)
	check(player._throw_arc_visible, "long press draws aim arc")
	_left(false)
	check(not player.is_carrying_two_handed() and hall.get_node("StackCart").get_cargo_count() == 16, "deliberate long release throws")
	await wait_frames(20)
	finished = true

func _left(pressed: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	root.push_input(click, true)

func _check_stack() -> void:
	hall._travel(5)
	var cart: RigidBody3D = hall.get_node("StackCart")
	player.global_position = cart.to_global(Vector3(0, 0.02, 1.36))
	player.yaw = PI / 2
	await wait_frames(15)
	check(cart.get_cargo_count() == 17 and cart.loading_tiers(true)[3] == -1, "preloaded cart")
	check(hall.get_node("Sun").light_energy > 1.0, "leave dark room")
	hall.runtime.refresh_interactions()
	_key(KEY_E)
	check(player.mounted_prop == cart, "grab tall load by handle")
	var origin := cart.global_position
	var top: RigidBody3D = hall.get_node("Stack_3_4")
	var anchor := cart.to_local(top.global_position)
	Input.action_press("move_up")
	await wait_frames(36)
	Input.action_press("move_left")
	await wait_frames(20)
	check(cart.angular_velocity.y > 0.6 and origin.distance_to(cart.global_position) > 1.0, "heavy load steering")
	check(cart._sway.length() > 0.005, "turn flexes the load")
	check(player._carry_hands.push_cart == cart and player._carry_hands.influence > 0.95, "hands track the loaded handle")
	if "--capture" in OS.get_cmdline_user_args():
		await capture("_turn")
	Input.action_release("move_left")
	Input.action_release("move_up")
	await wait_frames(26)
	check(cart.linear_velocity.length() < 0.25 and absf(cart.angular_velocity.y) < 0.1, "release brakes and centres steering")
	check(cart.to_local(top.global_position).distance_to(anchor) < 0.001 and cart.get_cargo_count() == 17, "top tier retained through turn and braking")
	_key(KEY_E)
	await wait_frames(8)
	_act("Stack_3_0")
	check(player.held_two_handed == top and cart.get_cargo_count() == 16, "retrieve highest box first")
	player.global_position = cart.to_global(Vector3(1.14, 0.02, 0))
	player.yaw = cart.rotation.y + PI / 2
	await wait_frames(14)
	var grid := hall._interface.placement as Node
	check(grid.valid and grid.cart_tier == 4, "fifth tier preview")
	_key(KEY_Q)
	await wait_frames(4)
	check(cart.get_cargo_count() == 17 and cart.to_local(top.global_position).distance_to(anchor) < 0.002, "restack fifth tier")

func _check_steps() -> void:
	var steps := SmartStair3D.new()
	steps.position = Vector3(0, 0, -17)
	steps.end_point = Vector3(0, 1.8, -3.6)
	hall.add_child(steps)
	steps.rebuild()
	await wait_frames(6)
	player.global_position = steps.position + Vector3(0, 0.02, 0.75)
	player.yaw = 0
	player.body_yaw = 0
	await wait_frames(12)
	var plan := player._char_anim.rig().skeleton.get_node("FootPlan")
	var contacts := 0
	Input.action_press("move_up")
	for tick in 150:
		await physics_frame
		for foot in plan.feet:
			if foot.ray_collider == steps.get_node("CollisionRoot"):
				check(absf(foot.ray_pos.y - snappedf(foot.ray_pos.y, 0.18)) < 0.001 and foot.ray_normal.y > 0.999, "foot on horizontal tread")
				contacts += 1
		if player.global_position.y > 1.05:
			break
	Input.action_release("move_up")
	check(contacts > 8 and player.global_position.y > 1.0, "walk up SmartStair")
	Input.action_press("move_down")
	for tick in 180:
		await physics_frame
		if player.global_position.z > steps.position.z + 0.6:
			break
	Input.action_release("move_down")
	await wait_frames(10)
	check(player.is_on_floor() and player.global_position.y < 0.05, "walk down SmartStair")
	steps.queue_free()


func _act(target: String) -> void:
	for node in get_nodes_in_group(hall.Interactable.GROUP):
		if node is AcademyInteractable and node.get_parent().name == target and node.enabled:
			hall._route_level_action(node.action_id, {})
			return
	check(false, "Missing action " + target)

func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)

func _cancel() -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_RIGHT
	button.pressed = true
	root.push_input(button, true)
	button.pressed = false
	root.push_input(button, true)
