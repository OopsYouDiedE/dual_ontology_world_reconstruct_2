class_name ChessEndgameEngine
extends RefCounted
## Deterministic Chess Endgame rules engine for Level 1 bedroom chessboard puzzle.
##
## Narrative & Gameplay:
## - The player plays BLACK and must solve a classic, verified forced Mate-in-2
##   (Philidor's Legacy / Smothered Mate) where the Black Knight delivers checkmate.
## - Starting FEN: 6k1/3Q1ppp/1q6/8/8/7n/PP4PP/5R1K b - - 0 1
## - Unique forced solution:
##     1... Qg1+!  (b6 -> g1, Queen sacrifice guarded by Nh3)
##     2.   Rxg1   (f1 -> g1, White's ONLY legal move; smothers Kh1 and vacates f1)
##     2... Nf2#   (h3 -> f2, Black Knight delivers Smothered Checkmate!)

const PIECE_VALUES: Dictionary = {
	"P": 100,
	"N": 320,
	"B": 330,
	"R": 500,
	"Q": 900,
	"K": 20000,
}

const KNIGHT_OFFSETS: Array[Vector2i] = [
	Vector2i(-2, -1), Vector2i(-2, 1),
	Vector2i(-1, -2), Vector2i(-1, 2),
	Vector2i(1, -2), Vector2i(1, 2),
	Vector2i(2, -1), Vector2i(2, 1),
]

const KING_OFFSETS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(-1, 1),
	Vector2i(0, -1),                   Vector2i(0, 1),
	Vector2i(1, -1),  Vector2i(1, 0),  Vector2i(1, 1),
]

const ROOK_DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
]

const BISHOP_DIRS: Array[Vector2i] = [
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

const QUEEN_DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

const PUZZLE_FEN: String = "6k1/3Q1ppp/1q6/8/8/7n/PP4PP/5R1K b - - 0 1"
const CHECKMATE_SCORE: int = 100000
const INF_SCORE: int = 10000000

var _board: Dictionary = {}
var _turn: String = "black"
var _status: String = "playing"
var _move_count: int = 0


func _init() -> void:
	reset_puzzle()


func reset_puzzle() -> void:
	_board.clear()
	# White pieces (material: Q + R + 4P)
	_board[Vector2i(7, 0)] = {"color": "white", "type": "K"} # h1
	_board[Vector2i(5, 0)] = {"color": "white", "type": "R"} # f1
	_board[Vector2i(3, 6)] = {"color": "white", "type": "Q"} # d7
	_board[Vector2i(0, 1)] = {"color": "white", "type": "P"} # a2
	_board[Vector2i(1, 1)] = {"color": "white", "type": "P"} # b2
	_board[Vector2i(6, 1)] = {"color": "white", "type": "P"} # g2
	_board[Vector2i(7, 1)] = {"color": "white", "type": "P"} # h2

	# Black pieces (material: Q + N + 3P — Black to move and force Smothered Mate-in-2)
	_board[Vector2i(6, 7)] = {"color": "black", "type": "K"} # g8
	_board[Vector2i(1, 5)] = {"color": "black", "type": "Q"} # b6
	_board[Vector2i(7, 2)] = {"color": "black", "type": "N"} # h3
	_board[Vector2i(5, 6)] = {"color": "black", "type": "P"} # f7
	_board[Vector2i(6, 6)] = {"color": "black", "type": "P"} # g7
	_board[Vector2i(7, 6)] = {"color": "black", "type": "P"} # h7

	_turn = "black"
	_move_count = 0
	_update_status()


func load_position(board_dict: Dictionary, turn: String = "black") -> void:
	_board.clear()
	for sq in board_dict.keys():
		var piece: Dictionary = board_dict[sq]
		if sq is Vector2i and _in_bounds(sq) and piece.has("color") and piece.has("type"):
			_board[sq] = {"color": String(piece["color"]), "type": String(piece["type"])}
	_turn = "white" if turn == "white" else "black"
	_move_count = 0
	_update_status()


func get_board_state() -> Dictionary:
	var copy: Dictionary = {}
	for sq in _board.keys():
		copy[sq] = (_board[sq] as Dictionary).duplicate()
	return copy


func get_piece_at(sq: Vector2i) -> Dictionary:
	if _board.has(sq):
		return (_board[sq] as Dictionary).duplicate()
	return {}


func get_turn() -> String:
	return _turn


func get_status() -> String:
	return _status


func get_move_count() -> int:
	return _move_count


func is_player_victory() -> bool:
	return _status == "player_win"


func is_player_defeat() -> bool:
	return _status == "player_loss"


func get_puzzle_title() -> String:
	return "菲利多尔遗局 · 黑马闷杀 (Philidor's Legacy)"


func get_puzzle_hint() -> String:
	return "弃后封王：先以黑后突入 g1 将军，迫使白车吃后并堵死白王退路，再以黑马跃入 f2 完成闷杀。"


func get_puzzle_fen() -> String:
	return PUZZLE_FEN


func get_solution_moves() -> Array[Dictionary]:
	return [
		{
			"color": "black",
			"from": Vector2i(1, 5), # b6
			"to": Vector2i(6, 0),   # g1
			"notation": "1... Qg1+",
		},
		{
			"color": "white",
			"from": Vector2i(5, 0), # f1
			"to": Vector2i(6, 0),   # g1
			"notation": "2. Rxg1",
		},
		{
			"color": "black",
			"from": Vector2i(7, 2), # h3
			"to": Vector2i(5, 1),   # f2
			"notation": "2... Nf2#",
		},
	]


func is_in_check(color: String) -> bool:
	return _is_king_in_check_on(_board, color)


func get_legal_moves(from_sq: Vector2i) -> Array[Vector2i]:
	if not _board.has(from_sq):
		return []
	var piece: Dictionary = _board[from_sq]
	var color: String = piece["color"]
	var pseudo: Array[Vector2i] = _generate_pseudo_legal_targets(_board, from_sq, piece)
	var legal: Array[Vector2i] = []
	for to_sq in pseudo:
		var sim_board: Dictionary = _apply_move_on(_board, from_sq, to_sq)
		if not _is_king_in_check_on(sim_board, color):
			legal.append(to_sq)
	legal.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a.x * 8 + a.y) < (b.x * 8 + b.y)
	)
	return legal


func try_player_move(from_sq: Vector2i, to_sq: Vector2i) -> Dictionary:
	if _is_terminal_status() or _turn != "black":
		return {
			"ok": false,
			"captured": {},
			"status": _status,
			"in_check": _is_king_in_check_on(_board, _turn),
			"is_knight_mate": false,
		}
	if not _board.has(from_sq):
		return {
			"ok": false,
			"captured": {},
			"status": _status,
			"in_check": _is_king_in_check_on(_board, "black"),
			"is_knight_mate": false,
		}
	var moving_piece: Dictionary = (_board[from_sq] as Dictionary).duplicate()
	if moving_piece["color"] != "black":
		return {
			"ok": false,
			"captured": {},
			"status": _status,
			"in_check": _is_king_in_check_on(_board, "black"),
			"is_knight_mate": false,
		}
	var legal: Array[Vector2i] = get_legal_moves(from_sq)
	if not legal.has(to_sq):
		return {
			"ok": false,
			"captured": {},
			"status": _status,
			"in_check": _is_king_in_check_on(_board, "black"),
			"is_knight_mate": false,
		}

	var captured: Dictionary = get_piece_at(to_sq)
	_board = _apply_move_on(_board, from_sq, to_sq)
	_move_count += 1
	_turn = "white"
	_update_status()

	var white_in_check: bool = _is_king_in_check_on(_board, "white")
	var is_knight_mate: bool = (_status == "player_win" and moving_piece["type"] == "N")
	return {
		"ok": true,
		"captured": captured,
		"status": _status,
		"in_check": white_in_check,
		"is_knight_mate": is_knight_mate,
	}


func compute_ai_reply() -> Dictionary:
	if _is_terminal_status() or _turn != "white":
		return {
			"ok": false,
			"from": Vector2i(-1, -1),
			"to": Vector2i(-1, -1),
			"captured": {},
			"status": _status,
			"in_check": _is_king_in_check_on(_board, _turn),
		}

	var white_moves: Array[Dictionary] = _generate_all_legal_moves_on(_board, "white")
	if white_moves.is_empty():
		_update_status()
		return {
			"ok": false,
			"from": Vector2i(-1, -1),
			"to": Vector2i(-1, -1),
			"captured": {},
			"status": _status,
			"in_check": _is_king_in_check_on(_board, "white"),
		}

	# Deterministic minimax (depth 2) with alpha-beta pruning for White (maximizing).
	var best_move: Dictionary = white_moves[0]
	var best_score: int = -INF_SCORE
	var alpha: int = -INF_SCORE
	var beta: int = INF_SCORE

	for move in white_moves:
		var from_sq: Vector2i = move["from"]
		var to_sq: Vector2i = move["to"]
		var next_board: Dictionary = _apply_move_on(_board, from_sq, to_sq)
		var score: int = _minimax(next_board, 1, false, alpha, beta)
		if score > best_score:
			best_score = score
			best_move = move
		if score > alpha:
			alpha = score

	var chosen_from: Vector2i = best_move["from"]
	var chosen_to: Vector2i = best_move["to"]
	var captured: Dictionary = get_piece_at(chosen_to)
	_board = _apply_move_on(_board, chosen_from, chosen_to)
	_move_count += 1
	_turn = "black"
	_update_status()

	var black_in_check: bool = _is_king_in_check_on(_board, "black")
	return {
		"ok": true,
		"from": chosen_from,
		"to": chosen_to,
		"captured": captured,
		"status": _status,
		"in_check": black_in_check,
	}


static func sq_to_algebraic(sq: Vector2i) -> String:
	if sq.x < 0 or sq.x > 7 or sq.y < 0 or sq.y > 7:
		return "??"
	return char(97 + sq.x) + str(sq.y + 1)


static func algebraic_to_sq(name: String) -> Vector2i:
	if name.length() != 2:
		return Vector2i(-1, -1)
	var file_idx: int = name.unicode_at(0) - 97
	var rank_idx: int = name.unicode_at(1) - 49
	if file_idx < 0 or file_idx > 7 or rank_idx < 0 or rank_idx > 7:
		return Vector2i(-1, -1)
	return Vector2i(file_idx, rank_idx)


# ============================================================================
# Internal Chess Rules & Minimax Helpers
# ============================================================================

func _is_terminal_status() -> bool:
	return _status == "player_win" or _status == "player_loss" or _status == "draw"


func _in_bounds(sq: Vector2i) -> bool:
	return sq.x >= 0 and sq.x <= 7 and sq.y >= 0 and sq.y <= 7


func _opponent(color: String) -> String:
	return "black" if color == "white" else "white"


func _update_status() -> void:
	var side_in_check: bool = _is_king_in_check_on(_board, _turn)
	var has_moves: bool = _has_any_legal_move_on(_board, _turn)
	if not has_moves:
		if side_in_check:
			# Side to move is checkmated.
			_status = "player_win" if _turn == "white" else "player_loss"
		else:
			_status = "draw"
		return
	if _is_insufficient_material(_board):
		_status = "draw"
		return
	_status = "check" if side_in_check else "playing"


func _is_insufficient_material(board: Dictionary) -> bool:
	var minor_count: int = 0
	for sq in board.keys():
		var p: Dictionary = board[sq]
		var t: String = p["type"]
		if t == "K":
			continue
		if t == "N" or t == "B":
			minor_count += 1
			if minor_count > 1:
				return false
		else:
			return false
	return true


func _find_king_on(board: Dictionary, color: String) -> Vector2i:
	for sq in board.keys():
		var p: Dictionary = board[sq]
		if p["color"] == color and p["type"] == "K":
			return sq
	return Vector2i(-1, -1)


func _is_king_in_check_on(board: Dictionary, color: String) -> bool:
	var king_sq: Vector2i = _find_king_on(board, color)
	if king_sq.x < 0:
		return false
	return _is_square_attacked_on(board, king_sq, _opponent(color))


func _is_square_attacked_on(board: Dictionary, target: Vector2i, by_color: String) -> bool:
	# Pawn attacks: a white pawn on (x +/- 1, y - 1) attacks (x, y);
	# a black pawn on (x +/- 1, y + 1) attacks (x, y).
	var pawn_src_rank: int = target.y - 1 if by_color == "white" else target.y + 1
	for df in [-1, 1]:
		var psq := Vector2i(target.x + df, pawn_src_rank)
		if board.has(psq):
			var p: Dictionary = board[psq]
			if p["color"] == by_color and p["type"] == "P":
				return true

	# Knight attacks
	for off in KNIGHT_OFFSETS:
		var nsq: Vector2i = target + off
		if board.has(nsq):
			var p: Dictionary = board[nsq]
			if p["color"] == by_color and p["type"] == "N":
				return true

	# King attacks
	for off in KING_OFFSETS:
		var ksq: Vector2i = target + off
		if board.has(ksq):
			var p: Dictionary = board[ksq]
			if p["color"] == by_color and p["type"] == "K":
				return true

	# Orthogonal rays (Rook / Queen)
	for dir in ROOK_DIRS:
		var cur: Vector2i = target + dir
		while _in_bounds(cur):
			if board.has(cur):
				var p: Dictionary = board[cur]
				if p["color"] == by_color and (p["type"] == "R" or p["type"] == "Q"):
					return true
				break
			cur += dir

	# Diagonal rays (Bishop / Queen)
	for dir in BISHOP_DIRS:
		var cur: Vector2i = target + dir
		while _in_bounds(cur):
			if board.has(cur):
				var p: Dictionary = board[cur]
				if p["color"] == by_color and (p["type"] == "B" or p["type"] == "Q"):
					return true
				break
			cur += dir

	return false


func _generate_pseudo_legal_targets(board: Dictionary, from_sq: Vector2i, piece: Dictionary) -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
	var color: String = piece["color"]
	var ptype: String = piece["type"]
	var opp: String = _opponent(color)

	match ptype:
		"P":
			var dir: int = 1 if color == "white" else -1
			var start_rank: int = 1 if color == "white" else 6
			var one_step := Vector2i(from_sq.x, from_sq.y + dir)
			if _in_bounds(one_step) and not board.has(one_step):
				targets.append(one_step)
				var two_step := Vector2i(from_sq.x, from_sq.y + 2 * dir)
				if from_sq.y == start_rank and _in_bounds(two_step) and not board.has(two_step):
					targets.append(two_step)
			for df in [-1, 1]:
				var cap_sq := Vector2i(from_sq.x + df, from_sq.y + dir)
				if _in_bounds(cap_sq) and board.has(cap_sq) and board[cap_sq]["color"] == opp:
					targets.append(cap_sq)
		"N":
			for off in KNIGHT_OFFSETS:
				var nsq: Vector2i = from_sq + off
				if _in_bounds(nsq) and (not board.has(nsq) or board[nsq]["color"] == opp):
					targets.append(nsq)
		"K":
			for off in KING_OFFSETS:
				var ksq: Vector2i = from_sq + off
				if _in_bounds(ksq) and (not board.has(ksq) or board[ksq]["color"] == opp):
					targets.append(ksq)
		"R":
			_append_sliding_targets(board, from_sq, opp, ROOK_DIRS, targets)
		"B":
			_append_sliding_targets(board, from_sq, opp, BISHOP_DIRS, targets)
		"Q":
			_append_sliding_targets(board, from_sq, opp, QUEEN_DIRS, targets)

	return targets


func _append_sliding_targets(
	board: Dictionary,
	from_sq: Vector2i,
	opp: String,
	dirs: Array[Vector2i],
	out_targets: Array[Vector2i]
) -> void:
	for dir in dirs:
		var cur: Vector2i = from_sq + dir
		while _in_bounds(cur):
			if not board.has(cur):
				out_targets.append(cur)
			else:
				if board[cur]["color"] == opp:
					out_targets.append(cur)
				break
			cur += dir


func _apply_move_on(board: Dictionary, from_sq: Vector2i, to_sq: Vector2i) -> Dictionary:
	var next_board: Dictionary = {}
	for sq in board.keys():
		if sq != from_sq:
			next_board[sq] = board[sq]
	var piece: Dictionary = (board[from_sq] as Dictionary).duplicate()
	# Auto-promote pawn to Queen on the back rank.
	if piece["type"] == "P":
		if (piece["color"] == "white" and to_sq.y == 7) or (piece["color"] == "black" and to_sq.y == 0):
			piece["type"] = "Q"
	next_board[to_sq] = piece
	return next_board


func _generate_all_legal_moves_on(board: Dictionary, color: String) -> Array[Dictionary]:
	var squares: Array[Vector2i] = []
	for sq in board.keys():
		if board[sq]["color"] == color:
			squares.append(sq)
	# Deterministic ordering by square index
	squares.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a.x * 8 + a.y) < (b.x * 8 + b.y)
	)

	var moves: Array[Dictionary] = []
	for from_sq in squares:
		var piece: Dictionary = board[from_sq]
		var pseudo: Array[Vector2i] = _generate_pseudo_legal_targets(board, from_sq, piece)
		pseudo.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return (a.x * 8 + a.y) < (b.x * 8 + b.y)
		)
		for to_sq in pseudo:
			var sim_board: Dictionary = _apply_move_on(board, from_sq, to_sq)
			if not _is_king_in_check_on(sim_board, color):
				moves.append({"from": from_sq, "to": to_sq})
	return moves


func _has_any_legal_move_on(board: Dictionary, color: String) -> bool:
	for sq in board.keys():
		if board[sq]["color"] != color:
			continue
		var piece: Dictionary = board[sq]
		var pseudo: Array[Vector2i] = _generate_pseudo_legal_targets(board, sq, piece)
		for to_sq in pseudo:
			var sim_board: Dictionary = _apply_move_on(board, sq, to_sq)
			if not _is_king_in_check_on(sim_board, color):
				return true
	return false


func _minimax(board: Dictionary, depth: int, maximizing_white: bool, alpha: int, beta: int) -> int:
	var color: String = "white" if maximizing_white else "black"
	var moves: Array[Dictionary] = _generate_all_legal_moves_on(board, color)
	if moves.is_empty():
		if _is_king_in_check_on(board, color):
			# Prefer faster mates / slower losses
			return (-CHECKMATE_SCORE - depth * 100) if maximizing_white else (CHECKMATE_SCORE + depth * 100)
		return 0 # Stalemate

	if depth <= 0:
		return _evaluate_board_for_white(board)

	if maximizing_white:
		var value: int = -INF_SCORE
		for move in moves:
			var next_board: Dictionary = _apply_move_on(board, move["from"], move["to"])
			var child_score: int = _minimax(next_board, depth - 1, false, alpha, beta)
			if child_score > value:
				value = child_score
			if value > alpha:
				alpha = value
			if alpha >= beta:
				break
		return value
	else:
		var value: int = INF_SCORE
		for move in moves:
			var next_board: Dictionary = _apply_move_on(board, move["from"], move["to"])
			var child_score: int = _minimax(next_board, depth - 1, true, alpha, beta)
			if child_score < value:
				value = child_score
			if value < beta:
				beta = value
			if alpha >= beta:
				break
		return value


func _evaluate_board_for_white(board: Dictionary) -> int:
	var score: int = 0
	for sq in board.keys():
		var p: Dictionary = board[sq]
		var val: int = PIECE_VALUES.get(p["type"], 0)
		# Small deterministic positional bonus for central presence and pawn advancement
		var center_bonus: int = 0
		if p["type"] == "P":
			center_bonus = (sq.y * 4) if p["color"] == "white" else ((7 - sq.y) * 4)
		elif p["type"] != "K":
			var dist_center: int = abs(sq.x - 3) + abs(sq.y - 3)
			center_bonus = maxi(0, 12 - dist_center * 2)
		if p["color"] == "white":
			score += val + center_bonus
		else:
			score -= val + center_bonus

	if _is_king_in_check_on(board, "black"):
		score += 25
	elif _is_king_in_check_on(board, "white"):
		score -= 25
	return score
