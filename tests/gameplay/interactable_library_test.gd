extends SceneTree
## Run with --no-rule-save. Add --capture on a real renderer to save F6 reference frames.
const ROOT := "res://interactables"
const HARNESS := preload("res://interactables/InteractableTest.gd")
const OUT := "res://.runtime/interactable_review"
var failures := 0
var count := 0
var overview: Image

# Screenshots run in the background. Only this test subclass accepts simulated movement
# without OS focus. The real mouse guard stays disabled for the entire run.
class CapturePlayer extends ShoulderPlayer3D:
	func _is_window_focused() -> bool:
		return true


func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _check_pointer_policy() -> void:
	# Evaluate manual play on a detached guard. Never apply a capture to the desktop.
	var policy := preload("res://framework/input/WindowFocusMouseGuard.gd")
	check(not policy.is_automated_launch(PackedStringArray(["res://interactables/props/ball/test_ball.tscn"])), "F6 allows mouse look")
	for arg in ["-s", "--script", "--headless", "--quit-after", "--capture", "--no-mouse-capture", "--rogue-mcp-dir=tmp"]:
		check(policy.is_automated_launch(PackedStringArray([arg])), "automation flag " + arg)
	var probe := policy.new()
	probe.set_mouse_look(true)
	check(probe.desired_mouse_mode(true, true) == Input.MOUSE_MODE_CAPTURED, "manual exploration")
	check(probe.desired_mouse_mode(true, false) == Input.MOUSE_MODE_VISIBLE, "bag opens")
	check(probe.desired_mouse_mode(false, true) == Input.MOUSE_MODE_VISIBLE, "table focus")
	check(probe.desired_mouse_mode(true, true) == Input.MOUSE_MODE_CAPTURED, "return to exploration")
	probe._on_focus_lost()
	probe._on_focus_gained()
	check(probe.desired_mouse_mode(true, true) == Input.MOUSE_MODE_VISIBLE, "no recapture after Alt+Tab")
	probe.set_mouse_look(true)
	probe.set_mouse_look(false)
	check(probe.desired_mouse_mode(true, true) == Input.MOUSE_MODE_VISIBLE, "manual release")
	probe.disable_mouse_capture()
	probe.set_mouse_look(true)
	check(probe.desired_mouse_mode(true, true) == Input.MOUSE_MODE_VISIBLE, "automation cannot opt back in")
	probe.free()

func _run() -> void:
	# This test also runs on a real desktop. Block capture before creating any player.
	var guard := root.get_node("WindowFocusMouseGuard")
	guard.disable_mouse_capture()
	_check_pointer_policy()
	var assets: Array = preload("res://addons/archbuilder/prefab_browser/asset_registry.gd").build_index()
	var registered: Array[String] = []
	for entry in assets:
		if entry.path.begins_with(ROOT + "/"):
			check(not entry.path.get_file().begins_with("test_"), "test scene in prefab index")
			registered.append(entry.path)
	var capture := "--capture" in OS.get_cmdline_user_args()
	if capture:
		var rows := maxi(1, ceili(registered.size() / 4.0))
		overview = Image.create_empty(1600, 225 * rows, false, Image.FORMAT_RGB8)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for category in DirAccess.get_directories_at(ROOT):
		var folder := ROOT.path_join(category)
		for id in DirAccess.get_directories_at(folder):
			var path := folder.path_join(id)
			var prefabs: Array[String] = []
			for file in DirAccess.get_files_at(path):
				if file.ends_with(".tscn") and not file.begins_with("test_"):
					prefabs.append(path.path_join(file))
			var test := path.path_join("test_" + id + ".tscn")
			if DirAccess.get_files_at(path).is_empty():
				continue
			check(prefabs.size() == 1, path + " requires one prefab")
			check(FileAccess.file_exists(test), "Missing " + test)
			if prefabs.size() != 1 or not FileAccess.file_exists(test):
				continue
			check(prefabs[0] in registered, "Prefab missing in ArchBuilder: " + id)
			var script := prefabs[0].get_basename() + ".gd"
			check(FileAccess.file_exists(script), "Missing " + script)
			var packed := load(test) as PackedScene
			check(packed != null, test)
			if packed == null:
				continue
			var level := packed.instantiate()
			if not level is HARNESS:
				check(false, test + " needs InteractableTest")
				level.free()
				continue
			count += 1
			print("CHECK ", id)
			if capture:
				var actor := level.get_node("Player") as ShoulderPlayer3D
				var settings := {}
				for property in actor.get_property_list():
					if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.usage & PROPERTY_USAGE_STORAGE:
						settings[property.name] = actor.get(property.name)
				actor.set_script(CapturePlayer)
				for key in settings:
					actor.set(key, settings[key])
			current_scene = null
			root.add_child(level)
			current_scene = level
			for i in (28 if capture else 6):
				await physics_frame
			var player := level.get_node_or_null("Player") as ShoulderPlayer3D
			check(player != null and player.hero_id == "whitebox" and player.camera != null, id + " player")
			check(level.runtime != null and level.dual_ui != null and level.get_inventory_hud() != null and player.slot_inventory == level.get_inventory(), id + " UI")
			var structure := level.find_children("*", "LevelStructure3D", true, true)
			check(not structure.is_empty(), id + " missing owned structure")
			if not structure.is_empty():
				for kind in ["SmartFloorZone3D", "SmartWall3D"]:
					var parts := structure[0].find_children("*", kind, true, true)
					check(not parts.is_empty(), id + " missing " + kind)
					if not parts.is_empty():
						check(not parts[0].find_children("*", "CollisionShape3D", true, false).is_empty(), id + " no collision " + kind)
			if id in ["handcart", "ball", "swivel_chair", "rolling_barrel", "pulley_basket"]:
				var ramps := level.find_children("*", "StructureRamp3D", true, true)
				check(ramps.size() == 1, id + " editable ramp")
				if ramps.size() == 1:
					var ramp: Node3D = ramps[0]
					check(structure[0].is_ancestor_of(ramp) and ramp.end_point.y > ramp.start_point.y and ramp.end_point.z < ramp.start_point.z, id + " uphill towards far wall")
					for t in [0.05, 0.95]:
						var top: Vector3 = ramp.to_global(ramp.start_point.lerp(ramp.end_point, t))
						var ray := PhysicsRayQueryParameters3D.create(top + Vector3.UP * 0.15, top + Vector3.DOWN * 0.12, 1)
						var hit := ramp.get_world_3d().direct_space_state.intersect_ray(ray)
						check(not hit.is_empty() and hit.position.distance_to(top) < 0.01 and ramp.is_ancestor_of(hit.collider), id + " ramp surface contact")
			var found := false
			for child in level.find_children("*", "Node3D", true, false):
				if child.scene_file_path == prefabs[0] and child.get_script() != null and child.get_script().resource_path == script:
					found = true
					break
			check(found, id + " missing prefab instance")
			if capture:
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				check(img != null and img.save_png(OUT.path_join(id + ".png")) == OK, id + " screenshot")
				if img != null and count <= registered.size():
					img.convert(Image.FORMAT_RGB8)
					img.resize(400, 225, Image.INTERPOLATE_LANCZOS)
					overview.blit_rect(img, Rect2i(0, 0, 400, 225), Vector2i(((count - 1) % 4) * 400, floori((count - 1) / 4.0) * 225))
			await _exercise(level, id, player)
			current_scene = null
			level.queue_free()
			await process_frame
			await process_frame
	if capture:
		check(overview.save_png(OUT.path_join("overview.png")) == OK, "overview screenshot")
	check(count == registered.size(), "Every ArchBuilder interactable requires a test in its category/object directory")
	check(count > 0, "Empty library")
	print("INTERACTABLES ", count, " scenes, ", failures, " failures")
	quit(1 if failures else 0)

func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)


func _right_click() -> void:
	_click_at(Vector2.ZERO, MOUSE_BUTTON_RIGHT)


func _click_at(pos: Vector2, index := MOUSE_BUTTON_LEFT) -> void:
	var button := InputEventMouseButton.new()
	button.position = pos
	button.global_position = pos
	button.button_index = index
	button.pressed = true
	root.push_input(button, true)
	button.pressed = false
	root.push_input(button, true)


func _capture_ui(name: String) -> void:
	if overview == null:
		return
	for i in 32:
		await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OUT.path_join(name + ".png")) == OK, name)


func _ladder_flow(level: HARNESS, player: ShoulderPlayer3D) -> void:
	var ladder: Node3D = level.get_node("FoldingLadderFolded")
	player.global_position = Vector3(-1.5, 0.02, 0.3)
	player.yaw = 0
	level._on_level_action(ladder.get_carry_action_id(), {})
	_key(KEY_F)
	check(player.held_two_handed == ladder, "invalid ladder plan leaves hands intact")
	player.global_position = Vector3(-1.5, 0.02, -1.85)
	for frame in 3:
		await physics_frame
	var plan: Dictionary = level._interface.placement.deployment
	check(plan.get("ok", false), "wall deployment preview " + str(plan))
	await _capture_ui("ladder_guide")
	_key(KEY_F)
	check(not player.is_carrying_two_handed() and ladder.is_transitioning(), "unfold tween survives reparent")
	for frame in 26:
		await physics_frame
	check(ladder.freeze and not ladder.is_transitioning(), "ladder ready")
	level.runtime.refresh_interactions()
	_key(KEY_E)
	check(player.is_mounted_on_prop(), "deployed ladder mounts")
	Input.action_press("move_up")
	for frame in 105:
		await physics_frame
	Input.action_release("move_up")
	check(player.global_position.y >= 2.45 and not player.is_mounted_on_prop(), "walk off ladder onto SmartFloor")
	for frame in 20:
		await physics_frame
	player.global_position = Vector3(-1.5, 0.02, -1.85)
	_key(KEY_R)
	check(player.held_two_handed == ladder, "recover ladder into hands")
	player.global_position = Vector3(2.1, 0.02, 1.6)
	player.yaw = -PI * 0.5
	for frame in 4:
		await physics_frame
	_key(KEY_F)
	for frame in 26:
		await physics_frame
	var ends: Dictionary = ladder.get_bridge_endpoints()
	check(ladder.is_passable_bridge() and ends.start.x < 3 and ends.end.x > 5, "bridge bears on both banks")
	player.global_position = Vector3(4.0, 0.10, 1.6)
	_key(KEY_R)
	check(ladder.is_passable_bridge(), "cannot fold under player")
	player.global_position = Vector3(5.6, 0.02, 1.6)
	_key(KEY_R)
	check(player.held_two_handed == ladder, "recover bridge from far bank")
	level.get_inventory().drop_hand_item()
	player.yaw = 0
	player.global_position = Vector3(0, 0.02, -1.9)


func _exercise(level: HARNESS, id: String, player: ShoulderPlayer3D) -> void:
	var hud := level.get_inventory_hud()
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, id + " automation starts with free pointer")
	if id == "grid_table":
		_key(KEY_F1)
		level._interface._process(0.0)
		check(not root.get_node("WindowFocusMouseGuard").can_capture_mouse() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "automation rejects F1")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	player._unhandled_input(click)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, id + " click keeps free pointer")
	if id == "grid_table":
		check(level.find_child("InteractionPromptContrastOverlay", true, false) == null, "single prompt presenter")
		_key(KEY_ESCAPE)
		check(paused and level._interface._pause.visible, "Esc opens pause")
		await _capture_ui("pause")
		if "--exit-check" in OS.get_cmdline_user_args() and failures == 0:
			var leave := level.find_child("ExitTest", true, false) as Button
			check(leave != null and leave.is_visible_in_tree(), "exit button reachable")
			if leave != null:
				print("EXIT TEST BUTTON")
				leave.pressed.emit()
				await process_frame
				await process_frame
				check(false, "ExitTest did not quit")
		_key(KEY_ESCAPE)
		check(not paused and not player._has_active_modal(), "Esc resumes")
		if paused:
			level._interface.close_pause()
		_key(KEY_QUOTELEFT)
		check(paused, "backquote opens pause")
		_right_click()
		check(not paused, "right button closes pause")
		_key(KEY_I)
		check(hud.is_menu_open(), "I opens bag")
		await _capture_ui("inventory")
		_key(KEY_ESCAPE)
		check(not hud.is_menu_open() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Esc closes bag")
	hud.set_menu_open(true)
	check(player._has_active_modal(), id + " modal focus")
	hud.set_menu_open(false)
	check(not player._has_active_modal(), id + " release focus")
	level._test_hud.toggle_details()
	check(level._status_panel.visible, id + " diagnostics")
	level._test_hud.toggle_details()
	if id == "chess_knight":
		level.runtime.refresh_interactions()
		var interact := InputEventAction.new()
		interact.action = &"interact"
		interact.pressed = true
		level._input(interact)
		check(level.get_inventory().has_item(id) and not level.knight.visible, id + " pickup")
		var origin := player.global_position
		player.global_position = level.get_node("GridTable").to_global(Vector3(0, 0.02, 0.95))
		await physics_frame
		await physics_frame
		_click_at(Vector2.ZERO)
		check(level.get_node("GridTable").get_placed_count() == 1, "return knight to display table")
		level._on_level_action("collect_knight", {})
		check(level.get_node("GridTable").get_placed_count() == 0 and level.get_inventory().has_item(id), "collect knight again")
		player.global_position = origin
		level.get_inventory().drop_hand_item()
		check(level.knight.visible and not level.get_inventory().has_item(id), id + " drop")
	await physics_frame

	var inv := level.get_inventory()
	if id == "chess_knight":
		player.toggle_view()
		check(player.is_first_person(), "first person")
		player.toggle_view()
		check(not player.is_first_person(), "third person")
		Input.action_press("move_right")
		for tick in 12:
			await physics_frame
		Input.action_release("move_right")
		check(player.velocity.x > 1.0, "walk response")
		for tick in 12:
			await physics_frame
		check(absf(player.velocity.x) < 0.05, "stop response")
		var y0 := player.global_position.y
		player.request_jump()
		for tick in 8:
			await physics_frame
		check(player.global_position.y > y0 + 0.15, "jump response")
	if id == "swivel_chair":
		var report: Dictionary = level.run_automated_verification()
		print("Chair ", report.passed, "/", report.total)
		for key in report.checks:
			check(report.checks[key], "chair " + key)
	for inter in get_nodes_in_group(&"academy_interactable"):
		if level.is_ancestor_of(inter) and inter.enabled:
			check(not inter.display_title().contains("[ID:"), id + " unresolved label: " + inter.display_title())
			check(not inter.verb_zh.contains("[ID:"), id + " unresolved verb: " + inter.verb_zh)

	match id:
		"grid_table":
			check(level.get_active_hand_placement().is_empty(), "table starts empty handed")
			var left := level.get_node("CrateLeft") as RigidBody3D
			var right := level.get_node("CrateRight") as RigidBody3D
			level._on_level_action(left.get_interactable().action_id, {})
			level._on_level_action("enter_grid_table", {})
			check(player.state == ShoulderPlayer3D.TABLE_FOCUS, "table focus")
			check(level.rotate_held_item() == 90, "crate rotation")
			var result: Dictionary = level.place_held_item_at_cell(Vector2i(1, 1))
			check(result.get("node") == left and left.is_table_placed(), "place original crate")
			_right_click()
			check(player.state == ShoulderPlayer3D.EXPLORE, "right click exits table")
			level._on_level_action(right.get_interactable().action_id, {})
			level._on_level_action("enter_grid_table", {})
			var denied: Dictionary = level.place_held_item_at_cell(Vector2i(2, 1))
			check(not denied.get("ok", false) and player.held_two_handed == right, "partial support keeps physical item")
			_key(KEY_I)
			check(hud.is_menu_open() and hud.anchor_right_side, "surface dock")
			for tick in 32:
				await physics_frame
			var held: Dictionary = level.get_active_hand_placement()
			var table: Node3D = level.get_table()
			var point := player.camera.unproject_position(table.to_global(Vector3(0.32, table.table_height, 0.0)))
			check(not held.is_empty(), "rejected stack keeps its drag source")
			if not held.is_empty():
				var data := {"source_container": held.container, "uid": held.uid, "item": held.item, "rotated": false}
				check(level._surface._handle_drag_hover(point, data), "hand drop preview")
				check(level._surface._handle_drag_drop(point, data), "physical hand drop")
			check(table.get_placed_count() == 2 and table.is_ancestor_of(right), "drag transfers only once")
			await _capture_ui("placement")
			_right_click()
			check(not hud.is_menu_open() and player.state == ShoulderPlayer3D.TABLE_FOCUS, "right click closes only bag")
			check(level.pickup_object_from_table(left).ok and player.held_two_handed == left, "recover original crate")
			_key(KEY_QUOTELEFT)
			check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and not hud.anchor_right_side, "surface exit free pointer")
			check(player.state == ShoulderPlayer3D.EXPLORE, "table return")
		"chessboard_endgame":
			level._on_level_action("play_chess", {})
			check(level._chess.is_playing and player.state == ShoulderPlayer3D.TABLE_FOCUS, "chess focus")
			_key(KEY_ESCAPE)
			check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "chess releases pointer")
			check(not level._chess.is_playing and player.state == ShoulderPlayer3D.EXPLORE, "chess return")
		"dresser_drawer":
			level._on_level_action("toggle_drawer", {})
			check(level._drawer.is_open, "drawer open")
			for frame in 4:
				await process_frame
			var pocket: Variant = inv.get_storage_container(&"pocket")
			if pocket != null and pocket.get_item_count() > 0:
				var uid: String = pocket.get_placements()[0].uid
				var pos: Vector2 = hud.get_inventory_item_screen_center(&"pocket", uid)
				check(hud.hit_test_inventory_at(pos).get("placement", {}).get("uid", "") == uid, "drawer hit test")
			await _capture_ui("drawer")
			var start_count: int = level._drawer.get_item_count()
			var source: Variant = inv.get_storage_container(&"bag")
			var record: Dictionary = source.get_placements()[0]
			check(level.quick_deposit_from_inventory(source, record.uid), "drawer deposit")
			check(level._drawer.get_item_count() == start_count + 1, "drawer count")
			_right_click()
			_right_click()
			check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "drawer releases pointer")
			check(player.state == ShoulderPlayer3D.EXPLORE, "drawer return")
		"desk_lamp":
			var initial: bool = level._lamp.is_on
			level._on_level_action("toggle_desk_lamp", {})
			check(level._lamp.is_on != initial, "lamp toggle")
		"lantern":
			check(level.pickup_lantern() and player.held_lantern == level._lantern, "lantern pickup")
			var origin := player.global_position
			player.global_position = level._table.to_global(Vector3(0, 0.02, 1.0))
			await physics_frame
			await physics_frame
			var was_on: bool = level._lantern.is_on
			_click_at(Vector2.ZERO)
			check(level._lantern.is_on != was_on and player.held_lantern == level._lantern, "click toggles carried lantern")
			_key(KEY_Q)
			check(level._lantern.is_table_placed() and level._table.get_placed_count() == 1, "return lantern to study table")
			check(level.pickup_lantern() and level._table.get_placed_count() == 0, "recover lantern from study table")
			player.global_position = origin
			inv.drop_hand_item()
			check(level._lantern_state == "world", "lantern drop")
		"satchel":
			level._on_level_action("equip_detective_satchel", {})
			check(inv.has_container(&"bag") and not level._satchel.visible, "satchel storage")
			var worn: Node3D = level._satchel._visual_root
			check(player.is_ancestor_of(worn) and worn.is_visible_in_tree(), "original satchel follows the wearer")
			check(level._satchel.equip_to_inventory(inv, player) == 0, "satchel duplicate")
		"brass_mirror":
			var mirror: Node = level._standing_mirror_1
			var plane: Transform3D = mirror._glass_mesh.global_transform
			var eye := plane * Vector3(0.3, 0.2, -1.7)
			var reflected := preload("res://framework/rendering/PlanarMirrorPass.gd").reflected_camera(plane, eye)
			check(reflected.origin.is_equal_approx(plane * Vector3(0.3, 0.2, 1.7)), "eye reflected across mirror")
			if overview != null:
				var renderer := root.get_node_or_null("PlanarMirrorPass")
				check(renderer != null and renderer._slots.size() in [1, 2], "bounded mirror views")
				if renderer != null:
					for slot in renderer._slots:
						check(not slot.camera.get_cull_mask_value(20), "reflection cannot see mirror glass")
			if overview != null:
				mirror.set_mirror_yaw_deg(180.0)
				player.global_position = Vector3(-3.18, 0.01, -2.24)
				player.pitch = -0.10
				player.yaw = 0.0
				await _capture_ui("silver")
			var angle: float = mirror.mirror_yaw_deg
			level._on_level_action("rotate_brass_mirror::%d" % mirror.get_instance_id(), {})
			check(not is_equal_approx(angle, mirror.mirror_yaw_deg), "mirror rotation")
		"rolling_barrel":
			var barrel: Node = level._barrel_empty
			level._on_level_action("tip_barrel::%d" % barrel.get_instance_id(), {})
			check(barrel.is_horizontal(), "barrel tip")
		"ball", "crate", "pulley_basket", "handcart", "folding_ladder", "swivel_chair":
			var targets := {"ball": "Ball40", "crate": "CrateSmall", "pulley_basket": "Ball40_A", "handcart": "LoadingBayCrates/CrateBay1", "folding_ladder": "Ball40", "swivel_chair": "Ball40"}
			var cargo := level.get_node(targets[id]) as RigidBody3D
			level._on_level_action(cargo.get_interactable().action_id, {})
			check(player.is_carrying_two_handed() and cargo.freeze and inv.is_two_handed_active(), id + " carry")
			if id == "handcart":
				await physics_frame
				var grid := level._interface.placement
				var cart: RigidBody3D = level.get_node("Handcart")
				check(grid.visible and grid.valid and grid.cart == cart, "cart selects deck from handle")
				await _capture_ui("cart_guide")
				var predicted := grid.global_position
				_click_at(Vector2.ZERO)
				check(cargo.global_position.distance_to(predicted) < 0.015, "left click uses predicted deck slot")
				for frame in 12:
					await physics_frame
				check(cart.get_cargo_count() == 3 and cart.to_local(cargo.global_position).distance_to(Vector3(-0.205, 0.25, 0.405)) < 0.035, "cart retains two initial crates and added cargo")
				var second := level.get_node("LoadingBayCrates/CrateBay2") as RigidBody3D
				level._on_level_action(second.get_interactable().action_id, {})
				await physics_frame
				check(grid.valid and grid.cart_tier == 1 and player.held_two_handed == second, "occupied crate supports stacking")
				_key(KEY_R)
				await physics_frame
				await physics_frame
				check(grid.valid and grid.cart_tier == 0 and grid.on_cart and not inv.drop_hand_item().is_empty(), "R prefers a free deck cell")
			if id == "crate":
				player.global_position = Vector3(0, 0.02, -0.42)
				for frame in 24:
					await physics_frame
				level.runtime.refresh_interactions()
				_key(KEY_E)
				check(player.state == ShoulderPlayer3D.TABLE_FOCUS, "E opens table while carrying")
				for frame in 36:
					await physics_frame
				var table: Node3D = level.get_table()
				var cursor := player.camera.unproject_position(table.to_global(Vector3(0.14, table.table_height, 0)))
				_click_at(cursor)
				check(cargo.is_table_placed() and not player.is_carrying_two_handed(), "click places 40 cm crate")
				_click_at(cursor)
				check(player.held_two_handed == cargo, "click takes same crate back")
				_right_click()
				check(inv.drop_hand_item().is_empty() and cargo == player.held_two_handed, "drop cannot bypass table occupancy")
				player.yaw = PI
			if id == "ball":
				player.pitch = 0.06
				player._throw_held = true
				player._throw_charge_time = 0.4
				player._update_throw_arc_visual()
				check(player._throw_arc_visible and player._throw_arc_mesh.get_surface_count() > 0, "aim path drawn")
				await _capture_ui("throw_guide")
				check(player._throw_arc_visible, "arc stays visible while aiming")
				player._execute_two_handed_throw(0.4)
				check(cargo.linear_velocity.length() > 0.0, "throw")
			elif id != "handcart":
				inv.drop_hand_item()
			check(not player.is_carrying_two_handed() and not inv.is_two_handed_active(), id + " hand release")
			if id == "handcart":
				check(cargo.freeze and cargo in level.get_handcart().get_cargo_bodies(), "secured to deck")
			else:
				check(not cargo.freeze, id + " physics release")
	if id == "handcart":
		level._reset_test_bay()
		check(level.has_node("LoadingBayCrates/CrateBay1"), "cart reset restores dropped crate")
		var other := level.get_node("LoadingBayCrates/CrateBay2") as RigidBody3D
		level._on_level_action(other.get_interactable().action_id, {})
		check(player.is_carrying_two_handed(), "cargo second pickup")
		other.queue_free()
		for frame in 3:
			await physics_frame
		check(not player.is_carrying_two_handed() and not inv.is_two_handed_active(), "removed cargo")
	if id == "crate":
		var large: RigidBody3D = level.get_node("CrateLarge")
		player.global_position = large.global_position + Vector3(0, 0.015, 0.92)
		player.yaw = 0
		for tick in 6:
			await physics_frame
		check(player._try_start_ledge_climb(), "80 cm box climb initiates")
		for tick in 48:
			await physics_frame
		check(player.global_position.y > 0.75, "player lands on 80 cm box")
		player.global_position = Vector3(2, 0.02, 2)
		level._on_level_action(large.get_interactable().action_id, {})
		check(player.held_two_handed == large and not player._is_prop_throwable(large), "large crate carries without throwing")
		check(not inv.drop_hand_item().is_empty(), "heavy box drops")
	if id == "folding_ladder":
		await _ladder_flow(level, player)
	if id == "swing":
		var box: RigidBody3D = level.get_node("Crate40")
		level._on_level_action(box.get_interactable().action_id, {})
		level._on_level_action(level.get_swing().get_mount_action_id(), {})
		check(player.is_mounted_on_prop() and player.held_two_handed == box, "swing accepts cargo")
		player.dismount_interactive_prop()
		check(player.held_two_handed == box and inv.is_two_handed_active(), "cargo retained after swing")
		player.global_position = Vector3(2, 0.02, 3)
		inv.drop_hand_item()
		for tick in 25:
			await physics_frame
	var names := {"swing": "Swing", "handcart": "Handcart", "folding_ladder": "FoldingLadderClimb", "swivel_chair": "SwivelChair"}
	if id in names:
		var device := level.get_node_or_null(names[id]) as Node3D
		check(is_instance_valid(device), id + " device")
		if not is_instance_valid(device):
			return
		check(player.mount_interactive_prop(device), id + " mount")
		for frame in 4:
			await physics_frame
		if id == "folding_ladder":
			var progress: float = device.get_climb_progress()
			Input.action_press("move_up")
			for frame in 8:
				await physics_frame
			Input.action_release("move_up")
			check(device.get_climb_progress() > progress, "ladder forward")

		check(player.is_mounted_on_prop() and not hud.enable_hotkeys, id + " input ownership")
		var before := player.global_position
		if id == "handcart":
			player.request_jump()
			await physics_frame
			await physics_frame
			check(player.velocity.y > 0.1, "cart hop impulse")
		else:
			player.dismount_interactive_prop()
		check(not player.is_mounted_on_prop() and hud.enable_hotkeys and player.is_physics_processing() and not inv.is_hand_activity_active(), id + " dismount")
		check(player.global_position.is_finite() and player.global_position.distance_to(before) < 3.0, id + " landing")
		for frame in 25:
			await physics_frame
		if id == "handcart":
			check(device.begin_push(player) and player.mount_interactive_prop(device), id + " push")
			await physics_frame
			check(device.is_being_pushed() and not device.is_being_ridden(), id + " push mode")
			device.queue_free()
			for frame in 3:
				await physics_frame
			check(not player.is_mounted_on_prop() and hud.enable_hotkeys, id + " cleanup")
