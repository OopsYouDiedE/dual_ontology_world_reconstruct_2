extends SceneTree
## Run with --no-rule-save. Add --capture on a real renderer to save F6 reference frames.
const ROOT := "res://interactables"
const HARNESS := preload("res://interactables/InteractableTest.gd")
const OUT := "res://.runtime/interactable_review"
var failures := 0
var count := 0
var overview: Image

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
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


func _capture_ui(name: String) -> void:
	if overview == null:
		return
	for i in 32:
		await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OUT.path_join(name + ".png")) == OK, name)


func _exercise(level: HARNESS, id: String, player: ShoulderPlayer3D) -> void:
	var hud := level.get_inventory_hud()
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, id + " starts with free pointer")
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
		_key(KEY_TAB)
		check(hud.is_menu_open(), "Tab opens bag")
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
			level._on_level_action("enter_grid_table", {})
			check(player.state == ShoulderPlayer3D.TABLE_FOCUS, "table focus")
			check(level.rotate_held_item() == 45, "lamp 45 degree rotation")
			var result: Dictionary = level.place_held_item_at_cell(Vector2i(1, 1))
			check(result.get("ok", false), "place lamp on surface")
			var denied: Dictionary = level.place_held_item_at_cell(Vector2i(1, 1))
			check(not denied.get("ok", false) and not level.get_active_hand_placement().is_empty(), "blocked cell keeps item")
			_key(KEY_TAB)
			check(hud.is_menu_open() and hud.anchor_right_side, "surface dock")
			var held: Dictionary = level.get_active_hand_placement()
			hud._handle_item_quick_action(held.container, held.uid)
			check(level.get_table().get_placed_count() == 2, "inventory quick place")
			for tick in 32:
				await physics_frame
			var bag: Variant = inv.get_storage_container(&"bag")
			var sample: Dictionary = bag.get_placements()[0]
			var data := {"source_container": bag, "uid": sample.uid, "item": sample.item, "rotated": false}
			var table: Node3D = level.get_table()
			var point := player.camera.unproject_position(table.to_global(Vector3(0.15, table.table_height, 0.0)))
			check(level._surface._handle_drag_hover(point, data), "bag item placement preview")
			check(level._surface._handle_drag_drop(point, data), "bag item placed with raycast")
			check(bag.get_placement(sample.uid).is_empty() and table.get_placed_count() == 3, "drag transfers only once")
			if overview != null:
				for frame in 50:
					await process_frame
			await _capture_ui("placement")
			_key(KEY_ESCAPE)
			check(not hud.is_menu_open() and player.state == ShoulderPlayer3D.TABLE_FOCUS, "first Esc closes bag")
			if result.has("node"):
				check(level.pickup_object_from_table(result.node).ok, "pick placed lamp back up")
			_key(KEY_ESCAPE)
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
			_key(KEY_ESCAPE)
			_key(KEY_ESCAPE)
			check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "drawer releases pointer")
			check(player.state == ShoulderPlayer3D.EXPLORE, "drawer return")
		"desk_lamp":
			var initial: bool = level._lamp.is_on
			level._on_level_action("toggle_desk_lamp", {})
			check(level._lamp.is_on != initial, "lamp toggle")
		"lantern":
			check(level.pickup_lantern() and player.held_lantern == level._lantern, "lantern pickup")
			inv.drop_hand_item()
			check(level._lantern_state == "world", "lantern drop")
		"satchel":
			level._on_level_action("equip_detective_satchel", {})
			check(inv.has_container(&"bag") and not level._satchel.visible, "satchel storage")
			check(level._satchel.equip_to_inventory(inv) == 0, "satchel duplicate")
		"brass_mirror":
			var mirror: Node = level._standing_mirror_1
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
			if id == "crate":
				level._enter_placing_mode()
				var placed: Dictionary = level.place_held_item_at_cell(Vector2i(0, 0))
				check(placed.get("ok", false) and not player.is_carrying_two_handed(), "crate placed")
				if placed.has("node"):
					check(level.pickup_object_from_table(placed.node).ok and player.is_carrying_two_handed(), "crate pickup")
				level._exit_placing_mode()
			if id == "ball":
				player._execute_two_handed_throw(0.4)
				check(cargo.linear_velocity.length() > 0.0, "throw")
			else:
				inv.drop_hand_item()
			check(not player.is_carrying_two_handed() and not cargo.freeze and not inv.is_two_handed_active(), id + " release")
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
