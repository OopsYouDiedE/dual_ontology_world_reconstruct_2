@tool
class_name ChessboardEndgame
extends InteractablePropBase

signal play_started
signal play_ended
signal piece_moved(piece_info: Dictionary, from_cell: Vector2i, to_cell: Vector2i, captured_info: Dictionary)
signal pawn_promoted(side: String, cell: Vector2i, new_type: String)
signal promotion_requested(side: String, from_cell: Vector2i, to_cell: Vector2i)
signal promotion_cancelled(side: String, from_cell: Vector2i, to_cell: Vector2i)
signal board_reconfigured(piece_count: int, fen: String)
signal turn_changed(active_side: String, player_moves_used: int, max_player_moves: int)
signal check_state_changed(checked_side: String, in_check: bool)
signal game_won(details: Dictionary)
signal game_lost(details: Dictionary)
signal game_draw(reason: String, details: Dictionary)
signal endgame_failed(reason: String, details: Dictionary)
signal game_ended(outcome: String, details: Dictionary)
signal game_reset
signal reset_denied(reason: String)

const BOARD_SIZE: int = 8
const DEFAULT_ENDGAME_FEN: String = "4k2r/2bp1p2/5np1/8/5B2/2NQ4/4P1P1/R3K3 w - - 0 1"
const STANDARD_OPENING_FEN: String = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

const CASTLE_WK: int = 1
const CASTLE_WQ: int = 2
const CASTLE_BK: int = 4
const CASTLE_BQ: int = 8

const PIECE_EMPTY: int = 0
const PIECE_P: int = 1
const PIECE_N: int = 2
const PIECE_B: int = 3
const PIECE_R: int = 4
const PIECE_Q: int = 5
const PIECE_K: int = 6

const PIECE_VALUES := {
	PIECE_P: 100,
	PIECE_N: 320,
	PIECE_B: 330,
	PIECE_R: 500,
	PIECE_Q: 900,
	PIECE_K: 20000,
}

const PROMOTION_TYPES: Array[String] = ["Q", "R", "B", "N"]

@export_group("棋局配置 (Endgame Setup)")
## 标准 FEN 字符串（支持完整 6 段 FEN 或纯棋盘段 FEN）；无效时自动回退默认残局。
@export_multiline var initial_fen: String = DEFAULT_ENDGAME_FEN:
	set(value):
		var trimmed: String = value.strip_edges()
		if trimmed.is_empty():
			trimmed = DEFAULT_ENDGAME_FEN
		initial_fen = trimmed
		if is_inside_tree() and not _suppress_rebuild:
			_apply_initial_configuration(true)

## 先手方（白先 / 黑先）。规则：始终覆盖 FEN 第二段行棋方字段，并作为玩家方（开启 AI 时对手为另一方）。
@export_enum("white", "black") var first_move_side: String = "white":
	set(value):
		first_move_side = "black" if value.to_lower() == "black" else "white"
		if is_inside_tree() and not _suppress_rebuild:
			_apply_initial_configuration(true)

## 开启时 AI 自动应手（执对手方）；关闭时可双人/自由落子。
@export var use_ai_opponent: bool = true:
	set(value):
		use_ai_opponent = value
		if not use_ai_opponent:
			_cancel_ai_turn()
		elif is_inside_tree() and not _suppress_rebuild and is_playing and not is_game_over and not is_awaiting_promotion():
			if active_turn == ai_side:
				_schedule_ai_move()

## 是否允许玩家重置棋局（控制重置按钮与 R 键）。
@export var allow_retry: bool = true

## 残局限定步数（仅计玩家方步数；0 表示不限步数，>0 时若走满步数仍未将杀则触发 endgame_failed）。
@export_range(0, 100, 1) var max_player_moves: int = 0:
	set(value):
		max_player_moves = maxi(value, 0)
		if is_inside_tree() and not _suppress_rebuild:
			turn_changed.emit(active_turn, player_moves_used, max_player_moves)

## AI 自动落子延迟（秒）。
@export_range(0.05, 2.0, 0.05) var ai_move_delay: float = 0.45

@export_group("棋盘外观与机位 (Board Visuals)")
@export_range(0.04, 0.12, 0.005) var square_size: float = 0.07:
	set(value):
		square_size = clampf(value, 0.04, 0.12)
		if is_inside_tree() and not _suppress_rebuild:
			_rebuild_board()

@export var board_height: float = 0.045
@export var light_square_color: Color = Color(0.89, 0.83, 0.71, 1.0)
@export var dark_square_color: Color = Color(0.29, 0.21, 0.14, 1.0)
@export var frame_color: Color = Color(0.18, 0.11, 0.07, 1.0)
@export var play_camera_fov: float = 46.0

var active_turn: String = "white"
var player_side: String = "white"
var ai_side: String = "black"
var is_playing: bool = false
var is_game_over: bool = false
var game_outcome: String = ""
var game_outcome_reason: String = ""
var player_moves_used: int = 0
var last_fen_error: String = ""
var used_fallback_fen: bool = false

var _visual_root: Node3D
var _board_root: Node3D
var _pieces_root: Node3D
var _highlights_root: Node3D
var _camera_anchor: Marker3D
var _pieces: Array[Dictionary] = []
var _board: PackedInt32Array = PackedInt32Array()
var _selected_cell: Vector2i = Vector2i(-1, -1)
var _legal_moves: Array[Vector2i] = []

var _castling_rights: int = 0
var _en_passant_target: Vector2i = Vector2i(-1, -1)
var _halfmove_clock: int = 0
var _fullmove_number: int = 1
var _position_counts: Dictionary = {}
var _last_checked_side: String = ""

var _pending_promotion: Dictionary = {}
var _promotion_layer: CanvasLayer
var _promotion_panel: PanelContainer
var _promotion_title_label: Label

var _ai_pending: bool = false
var _ai_countdown: float = 0.0

var _active_camera: Camera3D
var _saved_cam_transform: Transform3D = Transform3D.IDENTITY
var _saved_cam_fov: float = 60.0
var _cam_tween: Tween
var _suppress_rebuild: bool = false


func _ready() -> void:
	if title_key == DEFAULT_TITLE_KEY or title_key.is_empty():
		title_key = "[ID:chessboard_endgame]"
	if verb_key == DEFAULT_VERB_KEY or verb_key.is_empty():
		verb_key = "[ID:chessboard_play]"
	_board.resize(64)
	super._ready()
	if not Engine.is_editor_hint():
		_build_promotion_ui()
		set_process(true)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _ai_pending:
		if not use_ai_opponent or not is_playing or is_game_over or is_awaiting_promotion() or active_turn != ai_side:
			_cancel_ai_turn()
			return
		_ai_countdown -= delta
		if _ai_countdown <= 0.0:
			_ai_pending = false
			_execute_ai_turn()


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_board_root = Node3D.new()
	_board_root.name = "BoardRoot"
	_visual_root.add_child(_board_root)

	_pieces_root = Node3D.new()
	_pieces_root.name = "PiecesRoot"
	_visual_root.add_child(_pieces_root)

	_highlights_root = Node3D.new()
	_highlights_root.name = "HighlightsRoot"
	_visual_root.add_child(_highlights_root)

	_camera_anchor = Marker3D.new()
	_camera_anchor.name = "CameraAnchor"
	_visual_root.add_child(_camera_anchor)

	_apply_initial_configuration(false)


static func cell_to_algebraic(cell: Vector2i) -> String:
	if cell.x < 0 or cell.x >= BOARD_SIZE or cell.y < 0 or cell.y >= BOARD_SIZE:
		return "-"
	return "%s%d" % [char(97 + cell.x), BOARD_SIZE - cell.y]


static func algebraic_to_cell(sq: String) -> Vector2i:
	var s: String = sq.strip_edges().to_lower()
	if s.length() != 2:
		return Vector2i(-1, -1)
	var col: int = s.unicode_at(0) - 97
	var rank_char: int = s.unicode_at(1) - 48
	var row: int = BOARD_SIZE - rank_char
	if col < 0 or col >= BOARD_SIZE or row < 0 or row >= BOARD_SIZE:
		return Vector2i(-1, -1)
	return Vector2i(col, row)


static func parse_fen(fen: String, fallback_turn: String = "white") -> Dictionary:
	var raw: String = fen.replace("\r", " ").replace("\n", " ").strip_edges()
	if raw.is_empty():
		return {"ok": false, "error": "FEN 字符串为空"}
	var parts: PackedStringArray = raw.split(" ", false)
	if parts.size() != 1 and parts.size() != 2 and parts.size() != 6:
		return {"ok": false, "error": "FEN 字段数量应为 1、2 或 6 段，当前为 %d 段" % parts.size()}

	var ranks: PackedStringArray = parts[0].split("/")
	if ranks.size() != BOARD_SIZE:
		return {"ok": false, "error": "FEN 棋盘段必须包含 8 行，当前为 %d 行" % ranks.size()}

	var pieces_spec: Array[Dictionary] = []
	var white_kings: int = 0
	var black_kings: int = 0

	for row in range(BOARD_SIZE):
		var rank_str: String = ranks[row]
		var col: int = 0
		for i in range(rank_str.length()):
			var ch: String = rank_str.substr(i, 1)
			var code: int = ch.unicode_at(0)
			if code >= 49 and code <= 56:
				col += code - 48
			else:
				var upper: String = ch.to_upper()
				if upper not in ["P", "N", "B", "R", "Q", "K"]:
					return {"ok": false, "error": "FEN 包含非法棋子字符 '%s'" % ch}
				if col >= BOARD_SIZE:
					return {"ok": false, "error": "FEN 第 %d 行超过 8 列" % (BOARD_SIZE - row)}
				if upper == "P" and (row == 0 or row == BOARD_SIZE - 1):
					return {"ok": false, "error": "FEN 不允许兵位于第 1 或第 8 行"}
				var side: String = "white" if ch == upper else "black"
				if upper == "K":
					if side == "white":
						white_kings += 1
					else:
						black_kings += 1
				pieces_spec.append({"type": upper, "side": side, "col": col, "row": row})
				col += 1
		if col != BOARD_SIZE:
			return {"ok": false, "error": "FEN 第 %d 行列数之和为 %d（应为 8）" % [BOARD_SIZE - row, col]}

	if white_kings != 1 or black_kings != 1:
		return {"ok": false, "error": "FEN 必须恰好包含 1 个白王与 1 个黑王（当前白王=%d, 黑王=%d）" % [white_kings, black_kings]}

	var fen_turn: String = fallback_turn
	if parts.size() >= 2:
		var t: String = parts[1].to_lower()
		if t == "w":
			fen_turn = "white"
		elif t == "b":
			fen_turn = "black"
		else:
			return {"ok": false, "error": "FEN 行棋方字段无效: '%s'" % parts[1]}

	var castling: int = 0
	var ep_cell: Vector2i = Vector2i(-1, -1)
	var halfmove: int = 0
	var fullmove: int = 1

	if parts.size() == 6:
		var c_str: String = parts[2]
		if c_str != "-":
			for i in range(c_str.length()):
				var cc: String = c_str.substr(i, 1)
				match cc:
					"K":
						castling |= CASTLE_WK
					"Q":
						castling |= CASTLE_WQ
					"k":
						castling |= CASTLE_BK
					"q":
						castling |= CASTLE_BQ
					_:
						return {"ok": false, "error": "FEN 王车易位字段无效: '%s'" % c_str}

		var ep_str: String = parts[3]
		if ep_str != "-":
			ep_cell = algebraic_to_cell(ep_str)
			if ep_cell.x < 0 or (ep_cell.y != 2 and ep_cell.y != 5):
				return {"ok": false, "error": "FEN 过路兵目标格无效: '%s'" % ep_str}

		if not parts[4].is_valid_int():
			return {"ok": false, "error": "FEN 半回合计数无效: '%s'" % parts[4]}
		halfmove = int(parts[4])
		if halfmove < 0:
			return {"ok": false, "error": "FEN 半回合计数不能为负"}

		if not parts[5].is_valid_int():
			return {"ok": false, "error": "FEN 完整回合数无效: '%s'" % parts[5]}
		fullmove = int(parts[5])
		if fullmove < 1:
			return {"ok": false, "error": "FEN 完整回合数必须 >= 1"}

	return {
		"ok": true,
		"error": "",
		"pieces": pieces_spec,
		"turn": fen_turn,
		"castling": castling,
		"en_passant": ep_cell,
		"halfmove": halfmove,
		"fullmove": fullmove,
	}


func export_current_fen() -> String:
	var ranks: PackedStringArray = []
	for row in range(BOARD_SIZE):
		var line: String = ""
		var empty_run: int = 0
		for col in range(BOARD_SIZE):
			var code: int = _board[row * BOARD_SIZE + col]
			if code == PIECE_EMPTY:
				empty_run += 1
			else:
				if empty_run > 0:
					line += str(empty_run)
					empty_run = 0
				line += _code_to_fen_char(code)
		if empty_run > 0:
			line += str(empty_run)
		ranks.append(line)

	var turn_char: String = "w" if active_turn == "white" else "b"
	var c_str: String = ""
	if (_castling_rights & CASTLE_WK) != 0:
		c_str += "K"
	if (_castling_rights & CASTLE_WQ) != 0:
		c_str += "Q"
	if (_castling_rights & CASTLE_BK) != 0:
		c_str += "k"
	if (_castling_rights & CASTLE_BQ) != 0:
		c_str += "q"
	if c_str.is_empty():
		c_str = "-"
	var ep_str: String = cell_to_algebraic(_en_passant_target)
	return "%s %s %s %s %d %d" % ["/".join(ranks), turn_char, c_str, ep_str, _halfmove_clock, _fullmove_number]


func _position_key() -> String:
	var fen_parts: PackedStringArray = export_current_fen().split(" ")
	if fen_parts.size() >= 4:
		return "%s %s %s %s" % [fen_parts[0], fen_parts[1], fen_parts[2], fen_parts[3]]
	return export_current_fen()


func load_fen_config(
	fen: String,
	first_side: String = "",
	ai_enabled: Variant = null,
	retry_allowed: Variant = null,
	move_limit: int = -1,
	sync_first_move_from_fen: bool = false
) -> Dictionary:
	var parsed: Dictionary = parse_fen(fen, first_move_side)
	var chosen_first: String = first_move_side
	if not first_side.is_empty():
		chosen_first = "black" if first_side.to_lower() == "black" else "white"
	elif sync_first_move_from_fen and bool(parsed.get("ok", false)):
		chosen_first = String(parsed.get("turn", first_move_side))

	_suppress_rebuild = true
	initial_fen = fen.strip_edges() if not fen.strip_edges().is_empty() else DEFAULT_ENDGAME_FEN
	first_move_side = chosen_first
	if ai_enabled != null:
		use_ai_opponent = bool(ai_enabled)
	if retry_allowed != null:
		allow_retry = bool(retry_allowed)
	if move_limit >= 0:
		max_player_moves = move_limit
	_suppress_rebuild = false

	_apply_initial_configuration(true)
	return {
		"ok": not used_fallback_fen,
		"error": last_fen_error,
		"fen": export_current_fen(),
		"piece_count": _pieces.size(),
		"first_move_side": first_move_side,
	}


func reset_current_board(force: bool = false) -> bool:
	if not allow_retry and not force:
		var reason: String = "当前配置禁止重下 (allow_retry = false)"
		reset_denied.emit(reason)
		return false
	_apply_initial_configuration(false)
	game_reset.emit()
	return true


func _apply_initial_configuration(emit_reconfigured: bool) -> void:
	_cancel_ai_turn()
	_clear_pending_promotion_state()
	_selected_cell = Vector2i(-1, -1)
	_legal_moves.clear()
	is_game_over = false
	game_outcome = ""
	game_outcome_reason = ""
	player_moves_used = 0
	_position_counts.clear()
	_last_checked_side = ""

	var parsed: Dictionary = parse_fen(initial_fen, first_move_side)
	if bool(parsed.get("ok", false)):
		last_fen_error = ""
		used_fallback_fen = false
	else:
		last_fen_error = String(parsed.get("error", "FEN 解析失败"))
		used_fallback_fen = true
		parsed = parse_fen(DEFAULT_ENDGAME_FEN, first_move_side)

	# 明确同步/覆盖规则：first_move_side 始终作为先手方与玩家方覆盖 FEN 第二段
	active_turn = first_move_side
	player_side = first_move_side
	ai_side = "black" if player_side == "white" else "white"

	_castling_rights = int(parsed.get("castling", 0))
	_en_passant_target = parsed.get("en_passant", Vector2i(-1, -1))
	_halfmove_clock = int(parsed.get("halfmove", 0))
	_fullmove_number = int(parsed.get("fullmove", 1))

	_rebuild_board_from_specs(parsed.get("pieces", []))
	_sanitize_castling_rights()
	_record_current_position()
	_update_check_state()
	turn_changed.emit(active_turn, player_moves_used, max_player_moves)
	if emit_reconfigured:
		board_reconfigured.emit(_pieces.size(), export_current_fen())
	if is_playing and is_instance_valid(_active_camera):
		_tween_camera_to(_camera_anchor.global_transform, play_camera_fov, 0.45)


func _rebuild_board() -> void:
	var specs: Array[Dictionary] = []
	for p in _pieces:
		specs.append({
			"type": String(p["type"]),
			"side": String(p["side"]),
			"col": int(p["col"]),
			"row": int(p["row"]),
		})
	_rebuild_board_from_specs(specs)


func _rebuild_board_from_specs(specs: Array) -> void:
	if not is_instance_valid(_board_root):
		return
	for child in _board_root.get_children():
		_board_root.remove_child(child)
		child.queue_free()
	for child in _pieces_root.get_children():
		_pieces_root.remove_child(child)
		child.queue_free()
	for child in _highlights_root.get_children():
		_highlights_root.remove_child(child)
		child.queue_free()
	_pieces.clear()
	_board.fill(PIECE_EMPTY)

	var board_w: float = float(BOARD_SIZE) * square_size
	var board_d: float = float(BOARD_SIZE) * square_size
	var border: float = 0.045
	var frame_mat := _make_mat(frame_color, 0.0, 0.10, 0.58)
	var trim_mat := Finish.hardware()
	var light_mat := _make_mat(light_square_color, 0.0, 0.04, 0.48)
	var dark_mat := _make_mat(dark_square_color, 0.0, 0.06, 0.52)

	_add_box(
		_board_root,
		"BoardBase",
		Vector3(board_w + border * 2.0, board_height, board_d + border * 2.0),
		Vector3(0.0, board_height * 0.5, 0.0),
		frame_mat,
		true
	)

	var trim_y: float = board_height + 0.0015
	_add_box(_board_root, "TrimN", Vector3(board_w + 0.012, 0.003, 0.006), Vector3(0.0, trim_y, -board_d * 0.5 - 0.004), trim_mat)
	_add_box(_board_root, "TrimS", Vector3(board_w + 0.012, 0.003, 0.006), Vector3(0.0, trim_y, board_d * 0.5 + 0.004), trim_mat)
	_add_box(_board_root, "TrimW", Vector3(0.006, 0.003, board_d + 0.012), Vector3(-board_w * 0.5 - 0.004, trim_y, 0.0), trim_mat)
	_add_box(_board_root, "TrimE", Vector3(0.006, 0.003, board_d + 0.012), Vector3(board_w * 0.5 + 0.004, trim_y, 0.0), trim_mat)

	var tile_h: float = 0.004
	var tile_y: float = board_height + tile_h * 0.5
	for row in range(BOARD_SIZE):
		for col in range(BOARD_SIZE):
			var is_light: bool = ((col + row) % 2) == 0
			var pos: Vector3 = cell_to_local(col, row)
			pos.y = tile_y
			_add_box(
				_board_root,
				"Tile_%d_%d" % [col, row],
				Vector3(square_size - 0.0015, tile_h, square_size - 0.0015),
				pos,
				light_mat if is_light else dark_mat
			)

	var span: float = maxf(board_w, board_d)
	var cam_pos := Vector3(0.0, board_height + span * 1.18, span * 0.78)
	var look_target := Vector3(0.0, board_height + 0.02, 0.02)
	_camera_anchor.transform = Transform3D.IDENTITY.looking_at(look_target - cam_pos, Vector3.UP)
	_camera_anchor.position = cam_pos

	for spec in specs:
		var col: int = int(spec.get("col", 0))
		var row: int = int(spec.get("row", 0))
		if col < 0 or col >= BOARD_SIZE or row < 0 or row >= BOARD_SIZE:
			continue
		var p_type: String = String(spec.get("type", "P")).to_upper()
		var p_side: String = String(spec.get("side", "white")).to_lower()
		var node := _create_piece_node(p_type, p_side)
		node.position = cell_to_local(col, row)
		_pieces_root.add_child(node)
		_pieces.append({
			"type": p_type,
			"side": p_side,
			"col": col,
			"row": row,
			"node": node,
		})
		_board[row * BOARD_SIZE + col] = _type_side_to_code(p_type, p_side)


func cell_to_local(col: int, row: int) -> Vector3:
	var x: float = (float(col) - float(BOARD_SIZE - 1) * 0.5) * square_size
	var z: float = (float(row) - float(BOARD_SIZE - 1) * 0.5) * square_size
	return Vector3(x, board_height + 0.004, z)


func local_to_cell(local_pos: Vector3) -> Vector2i:
	var half_w: float = float(BOARD_SIZE) * square_size * 0.5
	var half_d: float = float(BOARD_SIZE) * square_size * 0.5
	var col: int = int(floor((local_pos.x + half_w) / square_size))
	var row: int = int(floor((local_pos.z + half_d) / square_size))
	if col < 0 or col >= BOARD_SIZE or row < 0 or row >= BOARD_SIZE:
		return Vector2i(-1, -1)
	return Vector2i(col, row)


func get_camera_anchor_transform() -> Transform3D:
	return _camera_anchor.global_transform


func begin_play(camera: Camera3D, duration: float = 0.65) -> void:
	if not is_instance_valid(camera):
		return
	if not is_playing:
		_saved_cam_transform = camera.global_transform
		_saved_cam_fov = camera.fov
	_active_camera = camera
	is_playing = true
	_tween_camera_to(_camera_anchor.global_transform, play_camera_fov, duration)
	play_started.emit()
	_maybe_schedule_ai_move()


func end_play(duration: float = 0.55) -> void:
	if not is_playing:
		return
	if is_awaiting_promotion():
		cancel_promotion()
	_cancel_ai_turn()
	is_playing = false
	_clear_selection()
	if is_instance_valid(_active_camera):
		_tween_camera_to(_saved_cam_transform, _saved_cam_fov, duration)
	play_ended.emit()


func set_playing_external(playing: bool) -> void:
	if is_playing == playing:
		return
	is_playing = playing
	if playing:
		play_started.emit()
		_maybe_schedule_ai_move()
	else:
		if is_awaiting_promotion():
			cancel_promotion()
		_cancel_ai_turn()
		_clear_selection()
		play_ended.emit()


func clear_selection() -> void:
	_clear_selection()


func _tween_camera_to(target_xform: Transform3D, target_fov: float, duration: float) -> void:
	if not is_instance_valid(_active_camera):
		return
	if _cam_tween != null and _cam_tween.is_valid():
		_cam_tween.kill()
	_cam_tween = create_tween()
	_cam_tween.set_parallel(true)
	_cam_tween.set_trans(Tween.TRANS_CUBIC)
	_cam_tween.set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_property(_active_camera, "global_transform", target_xform, duration)
	_cam_tween.tween_property(_active_camera, "fov", target_fov, duration)


func is_awaiting_promotion() -> bool:
	return not _pending_promotion.is_empty()


func get_piece_count() -> int:
	return _pieces.size()


func get_piece_at_cell(cell: Vector2i) -> Dictionary:
	var p: Dictionary = _get_piece_at(cell)
	if p.is_empty():
		return {}
	return {"type": String(p["type"]), "side": String(p["side"]), "col": int(p["col"]), "row": int(p["row"])}


func get_legal_moves_for_cell(cell: Vector2i) -> Array[Vector2i]:
	var p: Dictionary = _get_piece_at(cell)
	if p.is_empty():
		return []
	return _compute_legal_moves(p)


func handle_click_ray(ray_origin: Vector3, ray_dir: Vector3) -> Dictionary:
	if not is_playing:
		return {"action": "ignored"}
	if is_game_over:
		return {"action": "game_over", "outcome": game_outcome}
	if is_awaiting_promotion():
		return {"action": "awaiting_promotion"}
	if use_ai_opponent and active_turn == ai_side:
		return {"action": "ai_turn"}

	var plane_origin: Vector3 = to_global(Vector3(0.0, board_height + 0.004, 0.0))
	var plane_normal: Vector3 = (global_transform.basis.y).normalized()
	var board_plane := Plane(plane_normal, plane_origin)
	var hit_variant: Variant = board_plane.intersects_ray(ray_origin, ray_dir)
	if hit_variant == null:
		return {"action": "miss"}
	var local_hit: Vector3 = to_local(hit_variant as Vector3)
	var cell: Vector2i = local_to_cell(local_hit)
	if cell.x < 0:
		_clear_selection()
		return {"action": "outside"}

	if _selected_cell.x >= 0 and _legal_moves.has(cell):
		return _execute_move(_selected_cell, cell, "", false)

	var piece: Dictionary = _get_piece_at(cell)
	if not piece.is_empty() and String(piece["side"]) == active_turn:
		_selected_cell = cell
		_legal_moves = _compute_legal_moves(piece)
		_refresh_highlights()
		return {"action": "selected", "cell": cell, "piece": get_piece_at_cell(cell), "moves": _legal_moves.size()}

	_clear_selection()
	return {"action": "cleared", "cell": cell}


func try_move_cells(from_cell: Vector2i, to_cell: Vector2i, auto_promotion: String = "") -> Dictionary:
	if is_game_over:
		return {"action": "game_over", "outcome": game_outcome}
	if is_awaiting_promotion():
		return {"action": "awaiting_promotion"}
	if use_ai_opponent and active_turn == ai_side:
		return {"action": "ai_turn"}
	var piece: Dictionary = _get_piece_at(from_cell)
	if piece.is_empty() or String(piece["side"]) != active_turn:
		return {"action": "invalid"}
	var legal: Array[Vector2i] = _compute_legal_moves(piece)
	if not legal.has(to_cell):
		return {"action": "illegal"}
	return _execute_move(from_cell, to_cell, auto_promotion, false)


func _execute_move(from_cell: Vector2i, to_cell: Vector2i, forced_promotion: String, is_ai_move: bool) -> Dictionary:
	var mover: Dictionary = _get_piece_at(from_cell)
	if mover.is_empty():
		return {"action": "invalid"}

	var mover_type: String = String(mover["type"])
	var mover_side: String = String(mover["side"])
	var is_ep_capture: bool = (
		mover_type == "P"
		and _en_passant_target.x >= 0
		and to_cell == _en_passant_target
		and _get_piece_at(to_cell).is_empty()
		and abs(to_cell.x - from_cell.x) == 1
	)
	var is_castle: bool = (mover_type == "K" and abs(to_cell.x - from_cell.x) == 2 and from_cell.y == to_cell.y)

	var cap_cell: Vector2i = Vector2i(to_cell.x, from_cell.y) if is_ep_capture else to_cell
	var captured: Dictionary = _get_piece_at(cap_cell)
	var captured_copy: Dictionary = {}
	if not captured.is_empty():
		captured_copy = {
			"type": String(captured["type"]),
			"side": String(captured["side"]),
			"col": cap_cell.x,
			"row": cap_cell.y,
		}

	var is_promotion: bool = (
		mover_type == "P"
		and ((mover_side == "white" and to_cell.y == 0) or (mover_side == "black" and to_cell.y == BOARD_SIZE - 1))
	)

	# 玩家走子触发升变且未指定升变子力时：暂存现场并弹出中文升变选择 UI
	if is_promotion and not is_ai_move and forced_promotion.is_empty():
		var saved_captured_node: Node3D = null
		if not captured.is_empty():
			saved_captured_node = captured["node"]
			if is_instance_valid(saved_captured_node):
				saved_captured_node.visible = false
			_pieces.erase(captured)
			_board[cap_cell.y * BOARD_SIZE + cap_cell.x] = PIECE_EMPTY

		_board[from_cell.y * BOARD_SIZE + from_cell.x] = PIECE_EMPTY
		mover["col"] = to_cell.x
		mover["row"] = to_cell.y
		_board[to_cell.y * BOARD_SIZE + to_cell.x] = _type_side_to_code(mover_type, mover_side)
		_animate_piece_node(mover["node"], cell_to_local(to_cell.x, to_cell.y))

		_pending_promotion = {
			"mover": mover,
			"side": mover_side,
			"from_cell": from_cell,
			"to_cell": to_cell,
			"captured_dict": captured,
			"captured_copy": captured_copy,
			"captured_cell": cap_cell,
			"captured_node": saved_captured_node,
			"prev_castling": _castling_rights,
			"prev_en_passant": _en_passant_target,
			"prev_halfmove": _halfmove_clock,
			"prev_fullmove": _fullmove_number,
		}
		_clear_selection()
		_show_promotion_ui(mover_side)
		promotion_requested.emit(mover_side, from_cell, to_cell)
		return {
			"action": "awaiting_promotion",
			"side": mover_side,
			"from": from_cell,
			"to": to_cell,
			"captured": captured_copy,
		}

	# 正常执行吃子、移动、易位与自动升变
	if not captured.is_empty():
		var cap_node: Node3D = captured["node"]
		if is_instance_valid(cap_node):
			cap_node.queue_free()
		_pieces.erase(captured)
		_board[cap_cell.y * BOARD_SIZE + cap_cell.x] = PIECE_EMPTY

	_board[from_cell.y * BOARD_SIZE + from_cell.x] = PIECE_EMPTY
	mover["col"] = to_cell.x
	mover["row"] = to_cell.y

	var final_type: String = mover_type
	if is_promotion:
		var promo_choice: String = forced_promotion.to_upper()
		if promo_choice not in PROMOTION_TYPES:
			promo_choice = "Q"
		final_type = promo_choice
		_replace_piece_type_and_model(mover, final_type)
		pawn_promoted.emit(mover_side, to_cell, final_type)

	_board[to_cell.y * BOARD_SIZE + to_cell.x] = _type_side_to_code(final_type, mover_side)
	_animate_piece_node(mover["node"], cell_to_local(to_cell.x, to_cell.y))

	if is_castle:
		_move_castling_rook(mover_side, to_cell.x > from_cell.x)

	return _finalize_move_state(mover_side, mover_type, final_type, from_cell, to_cell, captured_copy, is_ai_move)


func select_promotion(piece_type: String) -> bool:
	if not is_awaiting_promotion():
		return false
	var chosen: String = piece_type.strip_edges().to_upper()
	if chosen not in PROMOTION_TYPES:
		return false

	var pending: Dictionary = _pending_promotion
	_pending_promotion = {}
	_hide_promotion_ui()

	var mover: Dictionary = pending["mover"]
	var side: String = String(pending["side"])
	var from_cell: Vector2i = pending["from_cell"]
	var to_cell: Vector2i = pending["to_cell"]
	var captured_copy: Dictionary = pending["captured_copy"]
	var saved_cap_node: Node3D = pending["captured_node"]
	if is_instance_valid(saved_cap_node):
		saved_cap_node.queue_free()

	_replace_piece_type_and_model(mover, chosen)
	_board[to_cell.y * BOARD_SIZE + to_cell.x] = _type_side_to_code(chosen, side)
	pawn_promoted.emit(side, to_cell, chosen)

	_finalize_move_state(side, "P", chosen, from_cell, to_cell, captured_copy, false)
	return true


func cancel_promotion() -> bool:
	if not is_awaiting_promotion():
		return false
	var pending: Dictionary = _pending_promotion
	_pending_promotion = {}
	_hide_promotion_ui()

	var mover: Dictionary = pending["mover"]
	var side: String = String(pending["side"])
	var from_cell: Vector2i = pending["from_cell"]
	var to_cell: Vector2i = pending["to_cell"]
	var cap_dict: Dictionary = pending["captured_dict"]
	var cap_cell: Vector2i = pending["captured_cell"]
	var cap_node: Node3D = pending["captured_node"]

	_board[to_cell.y * BOARD_SIZE + to_cell.x] = PIECE_EMPTY
	mover["col"] = from_cell.x
	mover["row"] = from_cell.y
	_board[from_cell.y * BOARD_SIZE + from_cell.x] = _type_side_to_code("P", side)
	var mover_node: Node3D = mover["node"]
	if is_instance_valid(mover_node):
		mover_node.position = cell_to_local(from_cell.x, from_cell.y)

	if not cap_dict.is_empty():
		_pieces.append(cap_dict)
		_board[cap_cell.y * BOARD_SIZE + cap_cell.x] = _type_side_to_code(String(cap_dict["type"]), String(cap_dict["side"]))
		if is_instance_valid(cap_node):
			cap_node.visible = true

	_castling_rights = int(pending["prev_castling"])
	_en_passant_target = pending["prev_en_passant"]
	_halfmove_clock = int(pending["prev_halfmove"])
	_fullmove_number = int(pending["prev_fullmove"])

	promotion_cancelled.emit(side, from_cell, to_cell)
	return true


func _replace_piece_type_and_model(piece: Dictionary, new_type: String) -> void:
	piece["type"] = new_type
	var old_node: Node3D = piece["node"]
	var pos: Vector3 = cell_to_local(int(piece["col"]), int(piece["row"]))
	if is_instance_valid(old_node):
		_pieces_root.remove_child(old_node)
		old_node.queue_free()
	var new_node := _create_piece_node(new_type, String(piece["side"]))
	new_node.position = pos
	_pieces_root.add_child(new_node)
	piece["node"] = new_node


func _animate_piece_node(node: Node3D, target_pos: Vector3) -> void:
	if not is_instance_valid(node):
		return
	if Engine.is_editor_hint() or not is_inside_tree():
		node.position = target_pos
		return
	var start_pos := node.position
	var peak_y := maxf(start_pos.y, target_pos.y) + 0.026
	var tw := node.create_tween()
	tw.set_parallel(true)
	tw.tween_property(node, "position:x", target_pos.x, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "position:z", target_pos.z, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "position:y", peak_y, 0.095).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(node, "position:y", target_pos.y, 0.105).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(self) and is_inside_tree():
			emit_feel_latch(&"impact_stone", 0.28, Vector3.DOWN, {"mass_kg": 0.6})
	)
	tw.chain().tween_property(node, "position:y", target_pos.y + 0.0025, 0.028).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(node, "position:y", target_pos.y, 0.028).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _move_castling_rook(side: String, kingside: bool) -> void:
	var row: int = (BOARD_SIZE - 1) if side == "white" else 0
	var rook_from := Vector2i(7 if kingside else 0, row)
	var rook_to := Vector2i(5 if kingside else 3, row)
	var rook: Dictionary = _get_piece_at(rook_from)
	if rook.is_empty():
		return
	_board[rook_from.y * BOARD_SIZE + rook_from.x] = PIECE_EMPTY
	rook["col"] = rook_to.x
	rook["row"] = rook_to.y
	_board[rook_to.y * BOARD_SIZE + rook_to.x] = _type_side_to_code("R", side)
	_animate_piece_node(rook["node"], cell_to_local(rook_to.x, rook_to.y))


func _finalize_move_state(
	mover_side: String,
	orig_type: String,
	final_type: String,
	from_cell: Vector2i,
	to_cell: Vector2i,
	captured_copy: Dictionary,
	is_ai_move: bool
) -> Dictionary:
	# 更新王车易位权
	if orig_type == "K":
		if mover_side == "white":
			_castling_rights &= ~(CASTLE_WK | CASTLE_WQ)
		else:
			_castling_rights &= ~(CASTLE_BK | CASTLE_BQ)
	elif orig_type == "R":
		_clear_rook_castling_at(from_cell)
	if not captured_copy.is_empty():
		if not Engine.is_editor_hint() and is_inside_tree():
			emit_feel_latch(&"impact_wood", 0.42, Vector3.DOWN, {"mass_kg": 1.4})
		if String(captured_copy.get("type", "")) == "R":
			_clear_rook_castling_at(Vector2i(int(captured_copy["col"]), int(captured_copy["row"])))

	# 更新过路兵目标格
	if orig_type == "P" and abs(to_cell.y - from_cell.y) == 2:
		_en_passant_target = Vector2i(from_cell.x, (from_cell.y + to_cell.y) / 2)
	else:
		_en_passant_target = Vector2i(-1, -1)

	# 更新 50 回合计数与总回合数
	if orig_type == "P" or not captured_copy.is_empty():
		_halfmove_clock = 0
	else:
		_halfmove_clock += 1
	if mover_side == "black":
		_fullmove_number += 1

	if mover_side == player_side:
		player_moves_used += 1

	active_turn = "black" if mover_side == "white" else "white"
	_clear_selection()
	_record_current_position()

	var info := {
		"type": final_type,
		"original_type": orig_type,
		"side": mover_side,
		"promoted": final_type != orig_type,
		"by_ai": is_ai_move,
	}
	piece_moved.emit(info, from_cell, to_cell, captured_copy)
	turn_changed.emit(active_turn, player_moves_used, max_player_moves)

	_evaluate_game_state(mover_side)

	if not is_game_over:
		_maybe_schedule_ai_move()

	return {
		"action": "moved",
		"piece": info,
		"from": from_cell,
		"to": to_cell,
		"captured": captured_copy,
		"game_over": is_game_over,
		"outcome": game_outcome,
	}


func _clear_rook_castling_at(cell: Vector2i) -> void:
	if cell == Vector2i(7, 7):
		_castling_rights &= ~CASTLE_WK
	elif cell == Vector2i(0, 7):
		_castling_rights &= ~CASTLE_WQ
	elif cell == Vector2i(7, 0):
		_castling_rights &= ~CASTLE_BK
	elif cell == Vector2i(0, 0):
		_castling_rights &= ~CASTLE_BQ


func _sanitize_castling_rights() -> void:
	if _board[7 * 8 + 4] != PIECE_K:
		_castling_rights &= ~(CASTLE_WK | CASTLE_WQ)
	if _board[7 * 8 + 7] != PIECE_R:
		_castling_rights &= ~CASTLE_WK
	if _board[7 * 8 + 0] != PIECE_R:
		_castling_rights &= ~CASTLE_WQ
	if _board[0 * 8 + 4] != -PIECE_K:
		_castling_rights &= ~(CASTLE_BK | CASTLE_BQ)
	if _board[0 * 8 + 7] != -PIECE_R:
		_castling_rights &= ~CASTLE_BK
	if _board[0 * 8 + 0] != -PIECE_R:
		_castling_rights &= ~CASTLE_BQ


func _record_current_position() -> void:
	var key: String = _position_key()
	_position_counts[key] = int(_position_counts.get(key, 0)) + 1


func _update_check_state() -> bool:
	var white_in_check: bool = _is_king_in_check_on_board(_board, true)
	var black_in_check: bool = _is_king_in_check_on_board(_board, false)
	var checked_side: String = ""
	if active_turn == "white" and white_in_check:
		checked_side = "white"
	elif active_turn == "black" and black_in_check:
		checked_side = "black"
	elif white_in_check:
		checked_side = "white"
	elif black_in_check:
		checked_side = "black"

	if checked_side != _last_checked_side:
		if not _last_checked_side.is_empty():
			check_state_changed.emit(_last_checked_side, false)
		_last_checked_side = checked_side
		if not checked_side.is_empty():
			check_state_changed.emit(checked_side, true)
	return not checked_side.is_empty()


func _evaluate_game_state(last_mover_side: String) -> void:
	_update_check_state()

	var side_to_move_is_white: bool = (active_turn == "white")
	var in_check: bool = _is_king_in_check_on_board(_board, side_to_move_is_white)
	var legal_all: Array[Dictionary] = _generate_all_legal_moves_on_board(_board, side_to_move_is_white, _castling_rights, _en_passant_target)

	# 1. 将杀 / 逼和
	if legal_all.is_empty():
		if in_check:
			var winner: String = last_mover_side
			var loser: String = active_turn
			if winner == player_side:
				_finish_game("win", "checkmate", winner, loser)
			else:
				_finish_game("loss", "checkmate", winner, loser)
			return
		else:
			_finish_game("draw", "stalemate", "", "")
			return

	# 2. 残局步数上限判定（在玩家方刚走完一步但未将杀对手时立即判定失败）
	if max_player_moves > 0 and last_mover_side == player_side and player_moves_used >= max_player_moves:
		_finish_game("endgame_failed", "move_limit_exceeded", "", player_side)
		return

	# 3. 残局目标不可达成（限步残局中玩家方仅剩光王，无法将杀）
	if max_player_moves > 0 and _side_has_only_king(_board, player_side == "white"):
		_finish_game("endgame_failed", "insufficient_winning_material", "", player_side)
		return

	# 4. 子力不足和棋
	if _is_insufficient_material(_board):
		_finish_game("draw", "insufficient_material", "", "")
		return

	# 5. 50 回合规则与三次重复局面
	if _halfmove_clock >= 100:
		_finish_game("draw", "fifty_move_rule", "", "")
		return
	if int(_position_counts.get(_position_key(), 0)) >= 3:
		_finish_game("draw", "threefold_repetition", "", "")
		return


func _finish_game(outcome: String, reason: String, winner: String, loser: String) -> void:
	_cancel_ai_turn()
	is_game_over = true
	game_outcome = outcome
	game_outcome_reason = reason
	var details := {
		"outcome": outcome,
		"reason": reason,
		"winner": winner,
		"loser": loser,
		"player_side": player_side,
		"moves_used": player_moves_used,
		"max_moves": max_player_moves,
		"allow_retry": allow_retry,
		"fen": export_current_fen(),
	}
	match outcome:
		"win":
			game_won.emit(details)
		"loss":
			game_lost.emit(details)
		"draw":
			game_draw.emit(reason, details)
		"endgame_failed":
			endgame_failed.emit(reason, details)
	game_ended.emit(outcome, details)


func _side_has_only_king(board: PackedInt32Array, is_white: bool) -> bool:
	for idx in range(64):
		var code: int = board[idx]
		if code == PIECE_EMPTY:
			continue
		if (code > 0) == is_white and abs(code) != PIECE_K:
			return false
	return true


func _is_insufficient_material(board: PackedInt32Array) -> bool:
	var white_minors: Array[int] = []
	var black_minors: Array[int] = []
	var white_bishop_colors: Array[int] = []
	var black_bishop_colors: Array[int] = []

	for idx in range(64):
		var code: int = board[idx]
		if code == PIECE_EMPTY:
			continue
		var abs_c: int = abs(code)
		if abs_c == PIECE_K:
			continue
		if abs_c == PIECE_P or abs_c == PIECE_R or abs_c == PIECE_Q:
			return false
		var sq_color: int = ((idx / 8) + (idx % 8)) % 2
		if code > 0:
			white_minors.append(abs_c)
			if abs_c == PIECE_B:
				white_bishop_colors.append(sq_color)
		else:
			black_minors.append(abs_c)
			if abs_c == PIECE_B:
				black_bishop_colors.append(sq_color)

	if white_minors.is_empty() and black_minors.is_empty():
		return true
	if white_minors.size() <= 1 and black_minors.is_empty():
		return true
	if black_minors.size() <= 1 and white_minors.is_empty():
		return true
	if white_minors.size() == 1 and black_minors.size() == 1:
		if white_minors[0] == PIECE_B and black_minors[0] == PIECE_B:
			if white_bishop_colors[0] == black_bishop_colors[0]:
				return true
	return false


func _maybe_schedule_ai_move() -> void:
	if Engine.is_editor_hint():
		return
	if not use_ai_opponent or not is_playing or is_game_over or is_awaiting_promotion():
		return
	if active_turn == ai_side:
		_schedule_ai_move()


func _schedule_ai_move() -> void:
	_ai_pending = true
	_ai_countdown = maxf(ai_move_delay, 0.05)


func _cancel_ai_turn() -> void:
	_ai_pending = false
	_ai_countdown = 0.0


func force_ai_move_now() -> Dictionary:
	if not use_ai_opponent or is_game_over or is_awaiting_promotion() or active_turn != ai_side:
		return {"action": "skipped"}
	_cancel_ai_turn()
	return _execute_ai_turn()


func _execute_ai_turn() -> Dictionary:
	if not use_ai_opponent or is_game_over or is_awaiting_promotion() or active_turn != ai_side:
		return {"action": "skipped"}
	var ai_is_white: bool = (ai_side == "white")
	var best: Dictionary = _choose_best_ai_move(_board, ai_is_white, _castling_rights, _en_passant_target)
	if best.is_empty():
		_evaluate_game_state(player_side)
		return {"action": "no_moves"}
	var from_cell: Vector2i = best["from"]
	var to_cell: Vector2i = best["to"]
	var promo: String = String(best.get("promotion", ""))
	return _execute_move(from_cell, to_cell, promo, true)


func _choose_best_ai_move(board: PackedInt32Array, is_white: bool, castling: int, ep: Vector2i) -> Dictionary:
	var moves: Array[Dictionary] = _generate_all_legal_moves_on_board(board, is_white, castling, ep)
	if moves.is_empty():
		return {}

	_sort_moves_for_search(board, moves)
	var best_move: Dictionary = moves[0]
	var best_score: int = -999999
	var alpha: int = -999999
	var beta: int = 999999

	for mv in moves:
		var sim: Dictionary = _apply_move_on_sim_board(board, mv, castling, ep)
		var score: int = -_negamax(sim["board"], 1, -beta, -alpha, not is_white, int(sim["castling"]), sim["ep"])
		if score > best_score:
			best_score = score
			best_move = mv
		if score > alpha:
			alpha = score
	return best_move


func _negamax(board: PackedInt32Array, depth: int, alpha: int, beta: int, is_white: bool, castling: int, ep: Vector2i) -> int:
	var moves: Array[Dictionary] = _generate_all_legal_moves_on_board(board, is_white, castling, ep)
	if moves.is_empty():
		if _is_king_in_check_on_board(board, is_white):
			return -100000 - depth * 100
		return 0
	if depth <= 0:
		return _evaluate_board_for_side(board, is_white)

	_sort_moves_for_search(board, moves)
	var best: int = -999999
	var cur_alpha: int = alpha
	for mv in moves:
		var sim: Dictionary = _apply_move_on_sim_board(board, mv, castling, ep)
		var val: int = -_negamax(sim["board"], depth - 1, -beta, -cur_alpha, not is_white, int(sim["castling"]), sim["ep"])
		if val > best:
			best = val
		if val > cur_alpha:
			cur_alpha = val
		if cur_alpha >= beta:
			break
	return best


func _sort_moves_for_search(board: PackedInt32Array, moves: Array[Dictionary]) -> void:
	moves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _move_heuristic_priority(board, a) > _move_heuristic_priority(board, b)
	)


func _move_heuristic_priority(board: PackedInt32Array, mv: Dictionary) -> int:
	var score: int = 0
	var to_cell: Vector2i = mv["to"]
	var cap: int = abs(board[to_cell.y * BOARD_SIZE + to_cell.x])
	if cap != PIECE_EMPTY:
		score += int(PIECE_VALUES.get(cap, 0)) * 10
	var promo: String = String(mv.get("promotion", ""))
	if not promo.is_empty():
		score += int(PIECE_VALUES.get(_type_to_abs_code(promo), 0)) * 8
	return score


func _evaluate_board_for_side(board: PackedInt32Array, is_white: bool) -> int:
	var score: int = 0
	for idx in range(64):
		var code: int = board[idx]
		if code == PIECE_EMPTY:
			continue
		var abs_c: int = abs(code)
		var row: int = idx / 8
		var col: int = idx % 8
		var val: int = int(PIECE_VALUES.get(abs_c, 0))
		# 中心与推进位置微调
		var center_bonus: int = (3 - mini(abs(col - 3), abs(col - 4))) * 6 + (3 - mini(abs(row - 3), abs(row - 4))) * 4
		if abs_c == PIECE_P:
			var advance: int = (6 - row) if code > 0 else (row - 1)
			val += advance * 14 + center_bonus / 2
		elif abs_c == PIECE_N or abs_c == PIECE_B:
			val += center_bonus
		elif abs_c == PIECE_Q:
			val += center_bonus / 2

		if code > 0:
			score += val
		else:
			score -= val
	return score if is_white else -score


func _clear_selection() -> void:
	_selected_cell = Vector2i(-1, -1)
	_legal_moves.clear()
	_refresh_highlights()


func _refresh_highlights() -> void:
	if not is_instance_valid(_highlights_root):
		return
	for child in _highlights_root.get_children():
		_highlights_root.remove_child(child)
		child.queue_free()

	if _selected_cell.x >= 0:
		var sel_mat := Finish.finish(Finish.focus, 0.1, 0.35)
		var pos := cell_to_local(_selected_cell.x, _selected_cell.y)
		pos.y += 0.0025
		_add_box(_highlights_root, "SelTile", Vector3(square_size * 0.92, 0.003, square_size * 0.92), pos, sel_mat)

	var move_mat := Finish.finish(Finish.valid, 0.1, 0.4)
	var cap_mat := Finish.finish(Finish.blocked, 0.08, 0.35)
	for cell in _legal_moves:
		var pos := cell_to_local(cell.x, cell.y)
		pos.y += 0.004
		var occ := _get_piece_at(cell)
		var is_ep: bool = (_en_passant_target.x >= 0 and cell == _en_passant_target and _selected_cell.x >= 0 and String(_get_piece_at(_selected_cell).get("type", "")) == "P")
		if occ.is_empty() and not is_ep:
			_add_cyl(_highlights_root, "Move_%d_%d" % [cell.x, cell.y], square_size * 0.16, square_size * 0.16, 0.004, pos, move_mat, 14)
		else:
			_add_torus(_highlights_root, "Cap_%d_%d" % [cell.x, cell.y], square_size * 0.32, square_size * 0.42, pos, cap_mat)


func _get_piece_at(cell: Vector2i) -> Dictionary:
	for p in _pieces:
		if int(p["col"]) == cell.x and int(p["row"]) == cell.y:
			return p
	return {}


func _is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < BOARD_SIZE and cell.y >= 0 and cell.y < BOARD_SIZE


func _compute_legal_moves(piece: Dictionary) -> Array[Vector2i]:
	var c: int = int(piece["col"])
	var r: int = int(piece["row"])
	var is_white: bool = (String(piece["side"]) == "white")
	var all_moves: Array[Dictionary] = _generate_legal_moves_for_square_on_board(_board, Vector2i(c, r), is_white, _castling_rights, _en_passant_target)
	var dests: Array[Vector2i] = []
	for mv in all_moves:
		var dst: Vector2i = mv["to"]
		if not dests.has(dst):
			dests.append(dst)
	return dests


func _generate_all_legal_moves_on_board(board: PackedInt32Array, is_white: bool, castling: int, ep: Vector2i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for idx in range(64):
		var code: int = board[idx]
		if code == PIECE_EMPTY or (code > 0) != is_white:
			continue
		var sq := Vector2i(idx % 8, idx / 8)
		var sq_moves: Array[Dictionary] = _generate_legal_moves_for_square_on_board(board, sq, is_white, castling, ep)
		for mv in sq_moves:
			result.append(mv)
	return result


func _generate_legal_moves_for_square_on_board(board: PackedInt32Array, from_cell: Vector2i, is_white: bool, castling: int, ep: Vector2i) -> Array[Dictionary]:
	var pseudo: Array[Dictionary] = _generate_pseudo_moves_for_square(board, from_cell, is_white, castling, ep)
	var legal: Array[Dictionary] = []
	for mv in pseudo:
		var sim: Dictionary = _apply_move_on_sim_board(board, mv, castling, ep)
		if not _is_king_in_check_on_board(sim["board"], is_white):
			legal.append(mv)
	return legal


func _generate_pseudo_moves_for_square(board: PackedInt32Array, from_cell: Vector2i, is_white: bool, castling: int, ep: Vector2i) -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	var c: int = from_cell.x
	var r: int = from_cell.y
	var code: int = board[r * 8 + c]
	if code == PIECE_EMPTY or (code > 0) != is_white:
		return moves
	var abs_c: int = abs(code)

	match abs_c:
		PIECE_P:
			var dir: int = -1 if is_white else 1
			var promo_row: int = 0 if is_white else 7
			var start_row: int = 6 if is_white else 1
			var r1: int = r + dir
			if r1 >= 0 and r1 < 8 and board[r1 * 8 + c] == PIECE_EMPTY:
				if r1 == promo_row:
					for pt in PROMOTION_TYPES:
						moves.append({"from": from_cell, "to": Vector2i(c, r1), "promotion": pt})
				else:
					moves.append({"from": from_cell, "to": Vector2i(c, r1), "promotion": ""})
					var r2: int = r + dir * 2
					if r == start_row and board[r2 * 8 + c] == PIECE_EMPTY:
						moves.append({"from": from_cell, "to": Vector2i(c, r2), "promotion": ""})
			for dx in [-1, 1]:
				var nc: int = c + dx
				if nc < 0 or nc >= 8 or r1 < 0 or r1 >= 8:
					continue
				var target_code: int = board[r1 * 8 + nc]
				var is_enemy: bool = target_code != PIECE_EMPTY and (target_code > 0) != is_white
				var is_ep_sq: bool = (ep.x == nc and ep.y == r1)
				if is_enemy or is_ep_sq:
					if r1 == promo_row:
						for pt in PROMOTION_TYPES:
							moves.append({"from": from_cell, "to": Vector2i(nc, r1), "promotion": pt, "ep": is_ep_sq})
					else:
						moves.append({"from": from_cell, "to": Vector2i(nc, r1), "promotion": "", "ep": is_ep_sq})
		PIECE_N:
			var offsets: Array[Vector2i] = [
				Vector2i(1, 2), Vector2i(2, 1), Vector2i(-1, 2), Vector2i(-2, 1),
				Vector2i(1, -2), Vector2i(2, -1), Vector2i(-1, -2), Vector2i(-2, -1),
			]
			for off in offsets:
				var nc: int = c + off.x
				var nr: int = r + off.y
				if nc >= 0 and nc < 8 and nr >= 0 and nr < 8:
					var tc: int = board[nr * 8 + nc]
					if tc == PIECE_EMPTY or (tc > 0) != is_white:
						moves.append({"from": from_cell, "to": Vector2i(nc, nr), "promotion": ""})
		PIECE_B:
			_add_sim_ray_moves(board, moves, from_cell, is_white, [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)])
		PIECE_R:
			_add_sim_ray_moves(board, moves, from_cell, is_white, [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)])
		PIECE_Q:
			_add_sim_ray_moves(board, moves, from_cell, is_white, [
				Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
				Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
			])
		PIECE_K:
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					if dx == 0 and dy == 0:
						continue
					var nc: int = c + dx
					var nr: int = r + dy
					if nc >= 0 and nc < 8 and nr >= 0 and nr < 8:
						var tc: int = board[nr * 8 + nc]
						if tc == PIECE_EMPTY or (tc > 0) != is_white:
							moves.append({"from": from_cell, "to": Vector2i(nc, nr), "promotion": ""})
			# 王车易位
			var home_row: int = 7 if is_white else 0
			var rook_code: int = PIECE_R if is_white else -PIECE_R
			var enemy_is_white: bool = not is_white
			if r == home_row and c == 4 and not _is_square_attacked_on_board(board, home_row * 8 + 4, enemy_is_white):
				var ks_bit: int = CASTLE_WK if is_white else CASTLE_BK
				if (castling & ks_bit) != 0 and board[home_row * 8 + 7] == rook_code:
					if board[home_row * 8 + 5] == PIECE_EMPTY and board[home_row * 8 + 6] == PIECE_EMPTY:
						if not _is_square_attacked_on_board(board, home_row * 8 + 5, enemy_is_white) and not _is_square_attacked_on_board(board, home_row * 8 + 6, enemy_is_white):
							moves.append({"from": from_cell, "to": Vector2i(6, home_row), "promotion": "", "castle": "K"})
				var qs_bit: int = CASTLE_WQ if is_white else CASTLE_BQ
				if (castling & qs_bit) != 0 and board[home_row * 8 + 0] == rook_code:
					if board[home_row * 8 + 1] == PIECE_EMPTY and board[home_row * 8 + 2] == PIECE_EMPTY and board[home_row * 8 + 3] == PIECE_EMPTY:
						if not _is_square_attacked_on_board(board, home_row * 8 + 3, enemy_is_white) and not _is_square_attacked_on_board(board, home_row * 8 + 2, enemy_is_white):
							moves.append({"from": from_cell, "to": Vector2i(2, home_row), "promotion": "", "castle": "Q"})
	return moves


func _add_sim_ray_moves(board: PackedInt32Array, moves: Array[Dictionary], from_cell: Vector2i, is_white: bool, dirs: Array[Vector2i]) -> void:
	for dir in dirs:
		var nc: int = from_cell.x + dir.x
		var nr: int = from_cell.y + dir.y
		while nc >= 0 and nc < 8 and nr >= 0 and nr < 8:
			var tc: int = board[nr * 8 + nc]
			if tc == PIECE_EMPTY:
				moves.append({"from": from_cell, "to": Vector2i(nc, nr), "promotion": ""})
			else:
				if (tc > 0) != is_white:
					moves.append({"from": from_cell, "to": Vector2i(nc, nr), "promotion": ""})
				break
			nc += dir.x
			nr += dir.y


func _apply_move_on_sim_board(board: PackedInt32Array, mv: Dictionary, castling: int, ep: Vector2i) -> Dictionary:
	var nb: PackedInt32Array = board.duplicate()
	var f: Vector2i = mv["from"]
	var t: Vector2i = mv["to"]
	var from_idx: int = f.y * 8 + f.x
	var to_idx: int = t.y * 8 + t.x
	var piece_code: int = nb[from_idx]
	var is_white: bool = piece_code > 0
	var abs_c: int = abs(piece_code)

	nb[from_idx] = PIECE_EMPTY
	# 吃过路兵
	if abs_c == PIECE_P and ep.x >= 0 and t == ep and board[to_idx] == PIECE_EMPTY and abs(t.x - f.x) == 1:
		nb[f.y * 8 + t.x] = PIECE_EMPTY

	var promo: String = String(mv.get("promotion", ""))
	if not promo.is_empty():
		var promo_abs: int = _type_to_abs_code(promo)
		nb[to_idx] = promo_abs if is_white else -promo_abs
	else:
		nb[to_idx] = piece_code

	# 易位移动车
	if abs_c == PIECE_K and abs(t.x - f.x) == 2:
		var home_row: int = 7 if is_white else 0
		if t.x == 6:
			nb[home_row * 8 + 5] = nb[home_row * 8 + 7]
			nb[home_row * 8 + 7] = PIECE_EMPTY
		elif t.x == 2:
			nb[home_row * 8 + 3] = nb[home_row * 8 + 0]
			nb[home_row * 8 + 0] = PIECE_EMPTY

	var next_castling: int = castling
	if abs_c == PIECE_K:
		next_castling &= ~(CASTLE_WK | CASTLE_WQ) if is_white else ~(CASTLE_BK | CASTLE_BQ)
	if f == Vector2i(7, 7) or t == Vector2i(7, 7):
		next_castling &= ~CASTLE_WK
	if f == Vector2i(0, 7) or t == Vector2i(0, 7):
		next_castling &= ~CASTLE_WQ
	if f == Vector2i(7, 0) or t == Vector2i(7, 0):
		next_castling &= ~CASTLE_BK
	if f == Vector2i(0, 0) or t == Vector2i(0, 0):
		next_castling &= ~CASTLE_BQ

	var next_ep: Vector2i = Vector2i(-1, -1)
	if abs_c == PIECE_P and abs(t.y - f.y) == 2:
		next_ep = Vector2i(f.x, (f.y + t.y) / 2)

	return {"board": nb, "castling": next_castling, "ep": next_ep}


func _is_king_in_check_on_board(board: PackedInt32Array, king_is_white: bool) -> bool:
	var king_code: int = PIECE_K if king_is_white else -PIECE_K
	var king_idx: int = -1
	for idx in range(64):
		if board[idx] == king_code:
			king_idx = idx
			break
	if king_idx < 0:
		return false
	return _is_square_attacked_on_board(board, king_idx, not king_is_white)


func _is_square_attacked_on_board(board: PackedInt32Array, target_idx: int, by_white: bool) -> bool:
	var tc: int = target_idx % 8
	var tr: int = target_idx / 8
	var sign_mult: int = 1 if by_white else -1

	# 兵攻击
	var pawn_src_row: int = tr + (1 if by_white else -1)
	if pawn_src_row >= 0 and pawn_src_row < 8:
		for dx in [-1, 1]:
			var pc: int = tc + dx
			if pc >= 0 and pc < 8 and board[pawn_src_row * 8 + pc] == PIECE_P * sign_mult:
				return true

	# 马攻击
	var knight_offsets: Array[Vector2i] = [
		Vector2i(1, 2), Vector2i(2, 1), Vector2i(-1, 2), Vector2i(-2, 1),
		Vector2i(1, -2), Vector2i(2, -1), Vector2i(-1, -2), Vector2i(-2, -1),
	]
	for off in knight_offsets:
		var nc: int = tc + off.x
		var nr: int = tr + off.y
		if nc >= 0 and nc < 8 and nr >= 0 and nr < 8 and board[nr * 8 + nc] == PIECE_N * sign_mult:
			return true

	# 王攻击
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var kc: int = tc + dx
			var kr: int = tr + dy
			if kc >= 0 and kc < 8 and kr >= 0 and kr < 8 and board[kr * 8 + kc] == PIECE_K * sign_mult:
				return true

	# 直线（车/后）
	var ortho_dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for d in ortho_dirs:
		var x: int = tc + d.x
		var y: int = tr + d.y
		while x >= 0 and x < 8 and y >= 0 and y < 8:
			var c_val: int = board[y * 8 + x]
			if c_val != PIECE_EMPTY:
				if c_val == PIECE_R * sign_mult or c_val == PIECE_Q * sign_mult:
					return true
				break
			x += d.x
			y += d.y

	# 斜线（象/后）
	var diag_dirs: Array[Vector2i] = [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
	for d in diag_dirs:
		var x: int = tc + d.x
		var y: int = tr + d.y
		while x >= 0 and x < 8 and y >= 0 and y < 8:
			var c_val: int = board[y * 8 + x]
			if c_val != PIECE_EMPTY:
				if c_val == PIECE_B * sign_mult or c_val == PIECE_Q * sign_mult:
					return true
				break
			x += d.x
			y += d.y

	return false


static func _type_to_abs_code(p_type: String) -> int:
	match p_type.to_upper():
		"P":
			return PIECE_P
		"N":
			return PIECE_N
		"B":
			return PIECE_B
		"R":
			return PIECE_R
		"Q":
			return PIECE_Q
		"K":
			return PIECE_K
		_:
			return PIECE_EMPTY


static func _type_side_to_code(p_type: String, side: String) -> int:
	var abs_c: int = _type_to_abs_code(p_type)
	return abs_c if side == "white" else -abs_c


static func _code_to_fen_char(code: int) -> String:
	var ch: String = ""
	match abs(code):
		PIECE_P:
			ch = "P"
		PIECE_N:
			ch = "N"
		PIECE_B:
			ch = "B"
		PIECE_R:
			ch = "R"
		PIECE_Q:
			ch = "Q"
		PIECE_K:
			ch = "K"
	return ch if code > 0 else ch.to_lower()


func _build_promotion_ui() -> void:
	if is_instance_valid(_promotion_layer):
		return
	_promotion_layer = CanvasLayer.new()
	_promotion_layer.name = "PromotionPopupLayer"
	_promotion_layer.layer = 65
	_promotion_layer.visible = false
	add_child(_promotion_layer)

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.02, 0.025, 0.04, 0.55)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			cancel_promotion()
			backdrop.accept_event()
	)
	_promotion_layer.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_promotion_layer.add_child(center)

	_promotion_panel = PanelContainer.new()
	_promotion_panel.name = "PromotionPanel"
	_promotion_panel.custom_minimum_size = Vector2(360.0, 175.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.07, 0.085, 0.115, 0.96)
	panel_style.border_color = Color(0.84, 0.68, 0.36, 0.92)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	panel_style.set_content_margin_all(18)
	_promotion_panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(_promotion_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_promotion_panel.add_child(vbox)

	var ui_font: Font = null
	var ui_style_node: Node = get_node_or_null("/root/UiStyle")
	if is_instance_valid(ui_style_node) and ui_style_node.has_method("make_font"):
		ui_font = ui_style_node.call("make_font")

	_promotion_title_label = Label.new()
	_promotion_title_label.text = "兵已抵达底线 — 请选择升变棋子"
	_promotion_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ui_font != null:
		_promotion_title_label.add_theme_font_override("font", ui_font)
	_promotion_title_label.add_theme_font_size_override("font_size", 18)
	_promotion_title_label.add_theme_color_override("font_color", Color("f4e6c4"))
	vbox.add_child(_promotion_title_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	var choices: Array[Dictionary] = [
		{"type": "Q", "label": "后 (Q)"},
		{"type": "R", "label": "车 (R)"},
		{"type": "B", "label": "象 (B)"},
		{"type": "N", "label": "马 (N)"},
	]
	for item in choices:
		var btn := Button.new()
		btn.name = "PromoteBtn_%s" % String(item["type"])
		btn.text = String(item["label"])
		btn.custom_minimum_size = Vector2(76.0, 44.0)
		if ui_font != null:
			btn.add_theme_font_override("font", ui_font)
		btn.add_theme_font_size_override("font_size", 16)
		var p_code: String = String(item["type"])
		btn.pressed.connect(func() -> void:
			select_promotion(p_code)
		)
		btn_row.add_child(btn)

	var cancel_btn := Button.new()
	cancel_btn.name = "CancelPromotionBtn"
	cancel_btn.text = "取消此次升变走子 (Esc / 右键)"
	cancel_btn.custom_minimum_size = Vector2(220.0, 32.0)
	if ui_font != null:
		cancel_btn.add_theme_font_override("font", ui_font)
	cancel_btn.add_theme_font_size_override("font_size", 13)
	cancel_btn.pressed.connect(func() -> void:
		cancel_promotion()
	)
	vbox.add_child(cancel_btn)


func _show_promotion_ui(side: String) -> void:
	if Engine.is_editor_hint():
		return
	if not is_instance_valid(_promotion_layer):
		_build_promotion_ui()
	if is_instance_valid(_promotion_title_label):
		var side_zh: String = "白方" if side == "white" else "黑方"
		_promotion_title_label.text = "%s兵已抵达底线 — 请选择升变棋子" % side_zh
	if is_instance_valid(_promotion_layer):
		_promotion_layer.visible = true


func _hide_promotion_ui() -> void:
	if is_instance_valid(_promotion_layer):
		_promotion_layer.visible = false


func _clear_pending_promotion_state() -> void:
	if not _pending_promotion.is_empty():
		var cap_node: Node3D = _pending_promotion.get("captured_node", null)
		if is_instance_valid(cap_node):
			cap_node.queue_free()
	_pending_promotion = {}
	_hide_promotion_ui()


func _create_piece_node(p_type: String, side: String) -> Node3D:
	var root := Node3D.new()
	root.name = "%s_%s" % [side.capitalize(), p_type]
	var scale_k: float = square_size / 0.07
	var main_mat := _make_mat(
		Color(0.93, 0.89, 0.80) if side == "white" else Color(0.16, 0.14, 0.13),
		0.0,
		0.08 if side == "white" else 0.18,
		0.36 if side == "white" else 0.30
	)
	var accent_mat := _make_mat(
		Color(0.76, 0.62, 0.30) if side == "white" else Color(0.56, 0.44, 0.24),
		0.0,
		0.72,
		0.28
	)

	_add_cyl(root, "Base", 0.020 * scale_k, 0.024 * scale_k, 0.012 * scale_k, Vector3(0.0, 0.006 * scale_k, 0.0), main_mat, 14)
	_add_cyl(root, "Ring", 0.017 * scale_k, 0.017 * scale_k, 0.004 * scale_k, Vector3(0.0, 0.014 * scale_k, 0.0), accent_mat, 14)

	match p_type:
		"K":
			_add_cyl(root, "Body", 0.011 * scale_k, 0.017 * scale_k, 0.056 * scale_k, Vector3(0.0, 0.044 * scale_k, 0.0), main_mat, 14)
			_add_cyl(root, "Crown", 0.016 * scale_k, 0.012 * scale_k, 0.014 * scale_k, Vector3(0.0, 0.078 * scale_k, 0.0), accent_mat, 14)
			_add_box(root, "CrossV", Vector3(0.005, 0.020, 0.005) * scale_k, Vector3(0.0, 0.094 * scale_k, 0.0), accent_mat)
			_add_box(root, "CrossH", Vector3(0.015, 0.005, 0.005) * scale_k, Vector3(0.0, 0.096 * scale_k, 0.0), accent_mat)
		"Q":
			_add_cyl(root, "Body", 0.010 * scale_k, 0.017 * scale_k, 0.050 * scale_k, Vector3(0.0, 0.041 * scale_k, 0.0), main_mat, 14)
			_add_torus(root, "Coronet", 0.010 * scale_k, 0.015 * scale_k, Vector3(0.0, 0.070 * scale_k, 0.0), accent_mat)
			_add_cyl(root, "Orb", 0.008 * scale_k, 0.008 * scale_k, 0.012 * scale_k, Vector3(0.0, 0.079 * scale_k, 0.0), main_mat, 12)
		"R":
			_add_cyl(root, "Tower", 0.014 * scale_k, 0.017 * scale_k, 0.042 * scale_k, Vector3(0.0, 0.037 * scale_k, 0.0), main_mat, 14)
			_add_cyl(root, "Cap", 0.018 * scale_k, 0.016 * scale_k, 0.010 * scale_k, Vector3(0.0, 0.062 * scale_k, 0.0), main_mat, 14)
			for i in range(4):
				var ang: float = float(i) * PI * 0.5
				_add_box(root, "Merlon_%d" % i, Vector3(0.007, 0.008, 0.007) * scale_k, Vector3(cos(ang) * 0.012 * scale_k, 0.071 * scale_k, sin(ang) * 0.012 * scale_k), accent_mat)
		"B":
			_add_cyl(root, "Body", 0.009 * scale_k, 0.016 * scale_k, 0.044 * scale_k, Vector3(0.0, 0.038 * scale_k, 0.0), main_mat, 14)
			_add_cyl(root, "Miter", 0.004 * scale_k, 0.013 * scale_k, 0.020 * scale_k, Vector3(0.0, 0.068 * scale_k, 0.0), main_mat, 14)
			_add_cyl(root, "Finial", 0.005 * scale_k, 0.005 * scale_k, 0.008 * scale_k, Vector3(0.0, 0.081 * scale_k, 0.0), accent_mat, 10)
		"N":
			_add_cyl(root, "Neck", 0.011 * scale_k, 0.016 * scale_k, 0.036 * scale_k, Vector3(0.0, 0.034 * scale_k, 0.0), main_mat, 12, Vector3(-12.0, 0.0, 0.0))
			_add_box(root, "Head", Vector3(0.018, 0.022, 0.030) * scale_k, Vector3(0.0, 0.056 * scale_k, -0.007 * scale_k), main_mat, false, Vector3(24.0, 0.0, 0.0))
			_add_box(root, "Mane", Vector3(0.006, 0.028, 0.008) * scale_k, Vector3(0.0, 0.052 * scale_k, 0.009 * scale_k), accent_mat)
		_:
			_add_cyl(root, "Body", 0.008 * scale_k, 0.014 * scale_k, 0.028 * scale_k, Vector3(0.0, 0.030 * scale_k, 0.0), main_mat, 12)
			var head := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.011 * scale_k
			sm.height = 0.022 * scale_k
			head.mesh = sm
			head.position = Vector3(0.0, 0.050 * scale_k, 0.0)
			head.material_override = main_mat
			head.set_meta(&"whitebox_preserve", true)
			root.add_child(head)

	return root
