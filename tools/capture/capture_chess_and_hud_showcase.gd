extends SceneTree
## Captures 4 real-renderer verification screenshots:
##   1. 01_pre_wake_no_chessboard_new_hud.png: Pre-wake evening (empty wooden side table, NO chessboard, NO bag/strap, new 50% watchmaker HUD)
##   2. 02_post_wake_chessboard_and_strap_hud.png: Post-wake morning (chessboard appeared + redesigned 50% watchmaker HUD with 3-slot strap ring)
##   3. 03_chess_endgame_board_camera.png: Board-bound 3D Chess Endgame camera framing Philidor's Legacy with Queen b6 selected
##   4. 04_chess_endgame_knight_mate.png: After forced Smothered Mate (1... Qg1+ 2. Rxg1 Nf2#) dramatic push-in & Black Knight awarded

const LEVEL_SCENE := "res://levels/sandbox/test_wake_light_anchor/test_wake_light_anchor.tscn"
const OUT_DIR := "res://.runtime/chess_hud_showcase/"

var _scene_root: Node3D = null
var _level: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _save_shot(filename: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	if img == null:
		push_error("No rendered frame for %s" % filename)
		return
	var out_abs := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(out_abs)
	var full_path := out_abs.path_join(filename)
	img.save_png(full_path)
	print("SAVED_SHOT %s %dx%d" % [full_path, img.get_width(), img.get_height()])


func _run() -> void:
	var packed := load(LEVEL_SCENE) as PackedScene
	if packed == null:
		push_error("Failed to load scene: " + LEVEL_SCENE)
		quit(1)
		return

	_scene_root = packed.instantiate() as Node3D
	root.add_child(_scene_root)
	current_scene = _scene_root
	_level = _scene_root.get_node_or_null("Level")
	if _level == null:
		push_error("Missing Level node")
		quit(1)
		return

	await _wait(0.8)

	var inv = _level.get("_inventory")
	var hud: CanvasLayer = _level.get("_inventory_hud")
	var player = _level.get("player")
	var chessboard_node: Node3D = _level.get("chessboard_node") as Node3D

	# --- SHOT 1: Pre-wake evening (empty table, NO chessboard, NO bag/strap, new 50% watchmaker HUD) ---
	_level.set("_phase", 1) # Phase.PRE_SLEEP_EXPLORE
	_level.call("_apply_world_state", false)
	if _level.has_method("_set_main_light"):
		_level.call("_set_main_light", true, false)
	if hud != null:
		hud.visible = true
		if hud.has_method("set_menu_open"):
			hud.call("set_menu_open", false)
	if is_instance_valid(player):
		player.global_position = Vector3(-0.35, 0.0, 0.95)
		if player.has_method("set_look_angles"):
			player.call("set_look_angles", deg_to_rad(-34.0), deg_to_rad(-10.0))
	if inv != null:
		inv.clear_all()
		inv.add_item_to_container(&"right_hand", {"id": "brass_lantern", "name": "黄铜提灯", "size_tag": "medium", "grid_size": Vector2i(1, 2), "category": "light"})
		inv.add_item_to_container(&"left_hand", {"id": "room_key", "name": "黄铜钥匙", "size_tag": "small", "grid_size": Vector2i(1, 1), "category": "key"})
	await _wait(0.35)
	var pre_wake_board_visible := chessboard_node.visible if is_instance_valid(chessboard_node) else false
	var has_bag_start: bool = inv.has_container(&"bag") if inv != null else false
	var has_strap_start: bool = inv.has_container(&"strap") if inv != null else false
	print("CHECK_PRE_WAKE board_visible=%s has_bag=%s has_strap=%s" % [str(pre_wake_board_visible), str(has_bag_start), str(has_strap_start)])
	await _save_shot("01_pre_wake_no_chessboard_new_hud.png")

	# --- SHOT 2: Post-wake morning (chessboard appeared + redesigned 50% HUD with 3-slot strap ring) ---
	_level.call("reset_testbed")
	await _wait(0.5)
	if _level.has_method("_set_main_light"):
		_level.call("_set_main_light", true, false)
	var post_wake_board_visible := chessboard_node.visible if is_instance_valid(chessboard_node) else false
	var has_bag_post: bool = inv.has_container(&"bag") if inv != null else false
	var has_strap_post: bool = inv.has_container(&"strap") if inv != null else false
	print("CHECK_POST_WAKE board_visible=%s has_bag_default=%s has_strap_default=%s" % [str(post_wake_board_visible), str(has_bag_post), str(has_strap_post)])
	# Equip strap temporarily purely to inspect the full astrolabe ring HUD
	if inv != null:
		inv.add_item_to_container(&"right_hand", {"id": "brass_lantern", "name": "黄铜提灯", "size_tag": "medium", "grid_size": Vector2i(1, 2), "category": "light"})
		inv.add_item_to_container(&"left_hand", {"id": "room_key", "name": "黄铜钥匙", "size_tag": "small", "grid_size": Vector2i(1, 1), "category": "key"})
		inv.equip_container(&"strap", {"id": "detective_strap", "name": "侦探挂带", "container_kind": "strap", "container_model": "belt_pouch"})
		inv.add_item_to_container(&"strap", {"id": "crowbar", "name": "撬棍", "size_tag": "large", "grid_size": Vector2i(1, 3), "category": "tool"})
		inv.add_item_to_container(&"strap", {"id": "flashlight", "name": "手电筒", "size_tag": "medium", "grid_size": Vector2i(1, 2), "category": "light"})
	await _wait(0.35)
	await _save_shot("02_post_wake_chessboard_and_strap_hud.png")

	# --- SHOT 3: Enter board-bound 3D Chess Endgame camera ---
	if inv != null:
		inv.clear_all()
	_level.call("open_chess_endgame")
	await _wait(0.95)
	var chess_ctrl = _level.call("get_chess_controller")
	if chess_ctrl != null and chess_ctrl.has_method("_handle_square_click"):
		chess_ctrl.call("_handle_square_click", Vector2i(1, 5)) # Black Queen on b6
	await _wait(0.2)
	await _save_shot("03_chess_endgame_board_camera.png")

	# --- SHOT 4: Execute forced Smothered Mate-in-2 (1... Qg1+ 2. Rxg1 Nf2#) ---
	if chess_ctrl != null and chess_ctrl.has_method("_execute_player_move"):
		chess_ctrl.call("_execute_player_move", Vector2i(1, 5), Vector2i(6, 0))
		await _wait(1.1)
		chess_ctrl.call("_execute_player_move", Vector2i(7, 2), Vector2i(5, 1))
		await _wait(0.9)
	var won: bool = bool(_level.get("_chess_endgame_won"))
	var has_knight: bool = inv.has_item("chess_knight") if inv != null else false
	print("CHECK_CHESS_WIN won=%s has_knight=%s" % [str(won), str(has_knight)])
	await _save_shot("04_chess_endgame_knight_mate.png")

	quit(0)
