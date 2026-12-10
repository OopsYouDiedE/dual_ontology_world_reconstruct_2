extends AcademyLevelBase
class_name RoomPuzzleHubLevel
## Level 2 Runtime Controller for the 9×9 Center-Hub Polyomino & Composite Terrain Puzzle.
## Core Gameplay Invariants:
##   1. Anti-Softlock: The player can ONLY move terrain pieces while standing inside the fixed
##      Center Puzzle Room (HB) with movement locked in place during Board Shift Mode.
##   2. Progressive Block Discovery: The player starts with 2 basic pieces (T_Hall, I_Corr) and
##      explores EastArchive / SouthVault / WestWorkshop to collect blueprint pickups that unlock
##      4 more pieces (L_Gal, Z_Bridge, Comp_Court, Comp_Cross) to assemble complex structures.

const LocalEnvVol := preload("res://framework/rendering/LocalEnvironmentVolume3D.gd")
const RoomPuzzleBoard := preload("res://world/structure/RoomPuzzleBoard3D.gd")
const RoomPuzzlePiece := preload("res://world/structure/RoomPuzzlePiece3D.gd")

const DISCOVERY_UNLOCKS := {
	"discover_east": {"pieces": ["L_Gal", "Z_Bridge"], "node": "FixedRooms/BlueprintPickup_East"},
	"discover_south": {"pieces": ["Comp_Court"], "node": "FixedRooms/BlueprintPickup_South"},
	"discover_west": {"pieces": ["Comp_Cross"], "node": "FixedRooms/BlueprintPickup_West"},
}

var root: Node3D
var board: RoomPuzzleBoard
var player: ShoulderPlayer3D
var world_env: WorldEnvironment

var board_mode_active := false
var _locked_player_pos := Vector3.ZERO
var unlocked_pieces: Array[String] = []
var victory := false
var shift_count := 0

var _hud_panel: PanelContainer
var _hud_label: Label


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_room_puzzle_hub",
		"title": "Level 2: 9x9 Center-Hub Polyomino Terrain Puzzle",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": true,
			"allow_lamp": false,
			"allow_stomp": false,
			"allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [],
		"dialogues": [],
	}


func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()


func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO


func get_level_player() -> Node3D:
	return player


func is_player_in_puzzle_room() -> bool:
	if not is_instance_valid(player) or not is_instance_valid(board):
		return false
	var p := player.global_position
	var half := board.cell_size * 0.55
	for hc in board.hub_cells:
		var wc := board.grid_to_world(hc)
		if absf(p.x - wc.x) <= half and absf(p.z - wc.z) <= half:
			return true
	return false


func is_piece_unlocked(pid: String) -> bool:
	return unlocked_pieces.has(pid)


func unlock_piece(pid: String) -> bool:
	if unlocked_pieces.has(pid):
		return false
	unlocked_pieces.append(pid)
	_update_hud()
	return true


func get_blind_hud_state() -> Dictionary:
	var ev: Dictionary = board.last_eval if is_instance_valid(board) else {}
	return {
		"level_id": "test_room_puzzle_hub",
		"in_puzzle_room": is_player_in_puzzle_room(),
		"board_mode_active": board_mode_active,
		"unlocked_pieces": unlocked_pieces.duplicate(),
		"unlocked_count": unlocked_pieces.size(),
		"exit_reachable": bool(ev.get("exit_reachable", false)),
		"placed_count": int(ev.get("placed_count", 0)),
		"shift_count": shift_count,
		"victory": victory,
	}


func _on_level_ready() -> void:
	set_meta("disable_whitebox_studio_lights", true)
	_setup.call_deferred()


func _setup() -> void:
	root = content_root() as Node3D
	if not is_instance_valid(root) or root.get_node_or_null("RoomPuzzleBoard") == null:
		if get_parent() is Node3D and get_parent().get_node_or_null("RoomPuzzleBoard") != null:
			root = get_parent() as Node3D
	if not is_instance_valid(root):
		return
	player = root.get_node_or_null("Player") as ShoulderPlayer3D
	board = root.get_node_or_null("RoomPuzzleBoard") as RoomPuzzleBoard
	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment

	unlocked_pieces.clear()
	if is_instance_valid(board):
		for p in board.get_pieces():
			if p.unlocked_at_start and not unlocked_pieces.has(p.piece_id):
				unlocked_pieces.append(p.piece_id)

	_build_hud()
	WhiteboxRender.apply_to_scene(root)
	if is_instance_valid(runtime) and is_instance_valid(runtime.interactions):
		runtime.interactions.add_scan_root(root)
	if is_instance_valid(board):
		board.apply_board_state()
	if is_instance_valid(player) and is_instance_valid(board):
		player.spawn_at(board.grid_to_world(Vector2i(4, 4)) + Vector3(0.0, 0.04, 1.4), 0.0)
	_update_hud()


func _build_hud() -> void:
	_hud_panel = PanelContainer.new()
	_hud_panel.name = "PolyPuzzleHud"
	_hud_panel.position = Vector2(16, 16)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, 0.80)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_hud_panel.add_theme_stylebox_override("panel", sb)
	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 14)
	_hud_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	_hud_panel.add_child(_hud_label)
	if is_instance_valid(ui_layer):
		ui_layer.add_child(_hud_panel)


func _update_hud() -> void:
	if not is_instance_valid(_hud_label):
		return
	var ev: Dictionary = board.last_eval if is_instance_valid(board) else {}
	var mode_txt := "拼图操控中（位置已锁定）" if board_mode_active else ("位于中心拼图室（可操作）" if is_player_in_puzzle_room() else "探索中")
	var exit_txt := "EXIT 已连通" if bool(ev.get("exit_reachable", false)) else "EXIT 未连通"
	_hud_label.text = "%s | 已收集 %d/%d 块 | 已放 %d 块 | %s%s" % [
		mode_txt,
		unlocked_pieces.size(),
		int(ev.get("total_pieces", 6)),
		int(ev.get("placed_count", 0)),
		exit_txt,
		" | 通关!" if victory else "",
	]


## Runtime API: move a terrain piece ONLY if unlocked AND player is locked inside Center HB!
func try_move_piece_runtime(pid: String, target_pos: Vector2i, target_rot: int) -> bool:
	if not is_instance_valid(board) or not is_player_in_puzzle_room() or not board_mode_active:
		return false
	if not is_piece_unlocked(pid):
		return false
	var p: RoomPuzzlePiece = board.get_piece(pid)
	if not is_instance_valid(p) or not board.can_place_piece(p, target_pos, target_rot):
		return false
	p.placed = true
	p.grid_pos = target_pos
	p.grid_rot = posmod(target_rot, 360)
	board.apply_board_state()
	shift_count += 1
	_update_hud()
	return true


func _on_interaction_triggered(action_id: String, _data: Dictionary = {}) -> void:
	if action_id == "toggle_board_mode":
		if not board_mode_active:
			if not is_player_in_puzzle_room():
				return
			board_mode_active = true
			if is_instance_valid(player):
				_locked_player_pos = player.global_position
		else:
			board_mode_active = false
		_update_hud()
		return

	if DISCOVERY_UNLOCKS.has(action_id):
		var spec: Dictionary = DISCOVERY_UNLOCKS[action_id]
		var newly_unlocked: Array[String] = []
		for pid in spec["pieces"]:
			if unlock_piece(str(pid)):
				newly_unlocked.append(str(pid))
		if is_instance_valid(board):
			var pickup := board.get_node_or_null(str(spec["node"])) as Node3D
			if is_instance_valid(pickup):
				var glow := pickup.get_node_or_null("BlueprintGlow") as Node3D
				if is_instance_valid(glow):
					glow.visible = false
		_update_hud()


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(board):
		return
	# Anti-Softlock Runtime Lock: while operating the puzzle board, player is locked in place in HB!
	if board_mode_active:
		player.global_position = _locked_player_pos
		player.velocity = Vector3.ZERO
	# Check victory inside NW EXIT room
	if not victory:
		var p := player.global_position
		var half := board.cell_size * 0.52
		for ec in board.exit_cells:
			var wc := board.grid_to_world(ec)
			if absf(p.x - wc.x) <= half and absf(p.z - wc.z) <= half:
				victory = true
				_update_hud()
				break
	_update_hud()
