extends SceneTree
## Comprehensive headless unit test for ChessEndgameEngine.gd.
## Run with:
##   /home/spark/tools/godot4 --headless --path . --script tests/framework/test_chess_endgame.gd

const ChessEngineScript := preload("res://framework/minigames/ChessEndgameEngine.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: %s" % label)
		print("FAIL: %s" % label)


func _sq(name: String) -> Vector2i:
	return ChessEngineScript.algebraic_to_sq(name)


func _run_all() -> void:
	_test_initial_state_and_api_contract()
	_test_mathematical_unique_mate_in_2()
	_test_solution_playthrough_and_knight_mate()
	_test_ai_minimax_blunder_punishment_and_determinism()
	_test_illegal_moves_and_turn_guards()
	_test_all_piece_rules_pins_double_check_promotion_stalemate()

	print("CHESS_ENDGAME_TEST_SUMMARY passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_initial_state_and_api_contract() -> void:
	var eng = ChessEngineScript.new()
	_assert(eng.get_turn() == "black", "Start turn is black")
	_assert(eng.get_status() == "playing", "Start status is playing")
	_assert(eng.get_move_count() == 0, "Start move_count is 0")
	_assert(not eng.is_player_victory(), "Not victory at start")
	_assert(not eng.is_player_defeat(), "Not defeat at start")
	_assert(not eng.is_in_check("white"), "White King is NOT in check at start")
	_assert(not eng.is_in_check("black"), "Black King is NOT in check at start")
	_assert(not eng.get_puzzle_title().is_empty(), "Puzzle title is non-empty")
	_assert(not eng.get_puzzle_hint().is_empty(), "Puzzle hint is non-empty")
	_assert(eng.get_solution_moves().size() == 3, "Solution has 3 plies (Black -> White -> Black)")

	# Defensive copy check on get_board_state() and get_piece_at()
	var board_copy: Dictionary = eng.get_board_state()
	_assert(board_copy.size() == 13, "Starting position has exactly 13 pieces")
	board_copy[_sq("a1")] = {"color": "black", "type": "Q"}
	board_copy[_sq("h3")]["type"] = "P"
	_assert(eng.get_piece_at(_sq("a1")).is_empty(), "Mutating get_board_state() does not mutate engine")
	_assert(eng.get_piece_at(_sq("h3")).get("type", "") == "N", "Mutating nested piece dict in get_board_state() does not mutate engine")

	var knight_copy: Dictionary = eng.get_piece_at(_sq("h3"))
	knight_copy["color"] = "white"
	_assert(eng.get_piece_at(_sq("h3")).get("color", "") == "black", "Mutating get_piece_at() does not mutate engine")
	_assert(eng.get_piece_at(_sq("e4")).is_empty(), "Empty square returns {}")


func _test_mathematical_unique_mate_in_2() -> void:
	var eng = ChessEngineScript.new()
	var start_board: Dictionary = eng.get_board_state()

	var mate_in_1_moves: Array[String] = []
	var mate_in_2_lines: Array[Dictionary] = []

	for from_sq in start_board.keys():
		if start_board[from_sq]["color"] != "black":
			continue
		var legal_targets: Array[Vector2i] = eng.get_legal_moves(from_sq)
		for to_sq in legal_targets:
			var sim1 = ChessEngineScript.new()
			var r1: Dictionary = sim1.try_player_move(from_sq, to_sq)
			if not r1["ok"]:
				continue
			if r1["status"] == "player_win":
				mate_in_1_moves.append("%s->%s" % [ChessEngineScript.sq_to_algebraic(from_sq), ChessEngineScript.sq_to_algebraic(to_sq)])
				continue
			if r1["status"] == "draw":
				continue

			# Enumerate ALL legal White replies
			var b1: Dictionary = sim1.get_board_state()
			var white_replies: Array[Dictionary] = []
			for w_from in b1.keys():
				if b1[w_from]["color"] != "white":
					continue
				for w_to in sim1.get_legal_moves(w_from):
					white_replies.append({"from": w_from, "to": w_to})

			if white_replies.is_empty():
				continue

			var all_replies_mated: bool = true
			var winning_continuations: Array[Dictionary] = []
			for wr in white_replies:
				var sim2 = ChessEngineScript.new()
				var b_after_w: Dictionary = b1.duplicate(true)
				var moving_w: Dictionary = b_after_w[wr["from"]].duplicate()
				b_after_w.erase(wr["from"])
				if moving_w["type"] == "P" and wr["to"].y == 7:
					moving_w["type"] = "Q"
				b_after_w[wr["to"]] = moving_w
				sim2.load_position(b_after_w, "black")

				var found_m2: Array[Dictionary] = []
				var b2: Dictionary = sim2.get_board_state()
				for bf2 in b2.keys():
					if b2[bf2]["color"] != "black":
						continue
					for bt2 in sim2.get_legal_moves(bf2):
						var sim3 = ChessEngineScript.new()
						sim3.load_position(b2, "black")
						var r3: Dictionary = sim3.try_player_move(bf2, bt2)
						if r3["ok"] and r3["status"] == "player_win":
							found_m2.append({"from": bf2, "to": bt2, "is_knight_mate": r3["is_knight_mate"]})

				if found_m2.is_empty():
					all_replies_mated = false
					break
				winning_continuations.append({"white": wr, "black_mates": found_m2})

			if all_replies_mated:
				mate_in_2_lines.append({"first": {"from": from_sq, "to": to_sq}, "lines": winning_continuations})

	_assert(mate_in_1_moves.is_empty(), "No Mate-in-1 shortcut exists at start (found: %s)" % [mate_in_1_moves])
	_assert(mate_in_2_lines.size() == 1, "Exactly 1 unique forced Mate-in-2 exists (found: %d)" % mate_in_2_lines.size())
	if mate_in_2_lines.size() == 1:
		var line: Dictionary = mate_in_2_lines[0]
		_assert(line["first"]["from"] == _sq("b6") and line["first"]["to"] == _sq("g1"), "Unique move 1 is Qb6->g1+")
		var replies: Array = line["lines"]
		_assert(replies.size() == 1, "White has strictly 1 legal reply to Qg1+")
		_assert(replies[0]["white"]["from"] == _sq("f1") and replies[0]["white"]["to"] == _sq("g1"), "White's unique forced reply is Rf1xg1")
		var m2s: Array = replies[0]["black_mates"]
		_assert(m2s.size() == 1, "Black has strictly 1 mating move after Rxg1")
		_assert(m2s[0]["from"] == _sq("h3") and m2s[0]["to"] == _sq("f2"), "Unique checkmate is Nh3->f2#")
		_assert(m2s[0]["is_knight_mate"] == true, "Final checkmate is delivered by the Black Knight")


func _test_solution_playthrough_and_knight_mate() -> void:
	var eng = ChessEngineScript.new()
	var sol: Array[Dictionary] = eng.get_solution_moves()

	# Ply 1: 1... Qg1+
	var r1: Dictionary = eng.try_player_move(sol[0]["from"], sol[0]["to"])
	_assert(r1["ok"] == true, "1... Qg1+ succeeds")
	_assert(r1["captured"].is_empty(), "1... Qg1+ captures nothing")
	_assert(r1["status"] == "check", "Status after 1... Qg1+ is check")
	_assert(r1["in_check"] == true, "White King is in check after 1... Qg1+")
	_assert(r1["is_knight_mate"] == false, "Not mate yet on ply 1")
	_assert(eng.get_turn() == "white", "Turn switches to white")
	_assert(eng.get_move_count() == 1, "Move count is 1")

	# Verify White King on h1 cannot capture Qg1 (defended by Nh3)
	_assert(eng.get_legal_moves(_sq("h1")).is_empty(), "White King h1 has 0 legal moves (g1 guarded by Nh3)")
	var rf1_moves: Array[Vector2i] = eng.get_legal_moves(_sq("f1"))
	_assert(rf1_moves.size() == 1 and rf1_moves[0] == _sq("g1"), "White Rook f1 has only 1 legal move: g1")

	# Ply 2: 2. Rxg1 (AI reply)
	var ai: Dictionary = eng.compute_ai_reply()
	_assert(ai["ok"] == true, "AI reply succeeds")
	_assert(ai["from"] == sol[1]["from"] and ai["to"] == sol[1]["to"], "AI plays forced 2. Rf1xg1")
	_assert(ai["captured"].get("color", "") == "black" and ai["captured"].get("type", "") == "Q", "AI captures Black Queen on g1")
	_assert(ai["status"] == "playing", "Status after 2. Rxg1 is playing")
	_assert(ai["in_check"] == false, "Black King is not in check after 2. Rxg1")
	_assert(eng.get_turn() == "black", "Turn returns to black")
	_assert(eng.get_move_count() == 2, "Move count is 2")

	# Ply 3: 2... Nf2#
	var r2: Dictionary = eng.try_player_move(sol[2]["from"], sol[2]["to"])
	_assert(r2["ok"] == true, "2... Nf2# succeeds")
	_assert(r2["captured"].is_empty(), "2... Nf2# captures nothing")
	_assert(r2["status"] == "player_win", "Status after 2... Nf2# is player_win")
	_assert(r2["in_check"] == true, "White King is in checkmate")
	_assert(r2["is_knight_mate"] == true, "is_knight_mate is true for Black Knight checkmate")
	_assert(eng.is_player_victory(), "is_player_victory() is true")
	_assert(not eng.is_player_defeat(), "is_player_defeat() is false")
	_assert(eng.get_move_count() == 3, "Move count is 3")

	# Post-game guards
	var after_ai: Dictionary = eng.compute_ai_reply()
	_assert(after_ai["ok"] == false, "AI cannot move after checkmate")

	# Reset check
	eng.reset_puzzle()
	_assert(eng.get_status() == "playing" and eng.get_move_count() == 0 and eng.get_turn() == "black", "reset_puzzle() cleanly restores puzzle")


func _test_ai_minimax_blunder_punishment_and_determinism() -> void:
	# Tactical defense 1: Premature 1... Nf2+ (f2 is guarded by Qb6, so depth-2 minimax avoids Rxf2 Qxf2 and plays Kg1!)
	var eng1 = ChessEngineScript.new()
	var trap: Dictionary = eng1.try_player_move(_sq("h3"), _sq("f2"))
	_assert(trap["ok"] == true and trap["status"] == "check", "Premature 1... Nf2+ is legal check")
	var ai1: Dictionary = eng1.compute_ai_reply()
	_assert(ai1["ok"] == true, "AI responds to 1... Nf2+")
	_assert(ai1["from"] == _sq("h1") and ai1["to"] == _sq("g1"), "Depth-2 minimax avoids losing exchange (Rxf2 Qxf2) and plays Kg1")

	# Blunder 2: Passive 1... Kh8 allows White's forced mate-in-1 (2. Qe8#)
	var eng2 = ChessEngineScript.new()
	var blunder: Dictionary = eng2.try_player_move(_sq("g8"), _sq("h8"))
	_assert(blunder["ok"] == true, "Passive blunder 1... Kh8 is legal")
	var ai2: Dictionary = eng2.compute_ai_reply()
	_assert(ai2["ok"] == true, "AI responds to passive blunder")
	_assert(ai2["from"] == _sq("d7") and ai2["to"] == _sq("e8"), "AI finds forced mate-in-1 Qe8# after 1... Kh8")
	_assert(ai2["status"] == "player_loss" and eng2.is_player_defeat(), "White Qe8# sets status to player_loss")

	# Blunder 3: Hanging Black Rook captured by White AI in neutral position
	var eng3 = ChessEngineScript.new()
	eng3.load_position({
		_sq("e1"): {"color": "white", "type": "K"},
		_sq("d1"): {"color": "white", "type": "R"},
		_sq("e8"): {"color": "black", "type": "K"},
		_sq("d5"): {"color": "black", "type": "R"},
	}, "white")
	var ai3: Dictionary = eng3.compute_ai_reply()
	_assert(ai3["ok"] and ai3["from"] == _sq("d1") and ai3["to"] == _sq("d5"), "AI captures hanging Black Rook on d5")
	_assert(ai3["captured"].get("type", "") == "R", "AI captured dict records Black Rook")

	# Determinism check: two identical engines choose identical move
	var eng4 = ChessEngineScript.new()
	eng4.load_position({
		_sq("e1"): {"color": "white", "type": "K"},
		_sq("d1"): {"color": "white", "type": "R"},
		_sq("e8"): {"color": "black", "type": "K"},
		_sq("d5"): {"color": "black", "type": "R"},
	}, "white")
	var ai4: Dictionary = eng4.compute_ai_reply()
	_assert(ai3["from"] == ai4["from"] and ai3["to"] == ai4["to"], "AI minimax is 100% deterministic")


func _test_illegal_moves_and_turn_guards() -> void:
	var eng = ChessEngineScript.new()
	# Empty square
	_assert(eng.try_player_move(_sq("e4"), _sq("e5"))["ok"] == false, "Rejects moving from empty square")
	# Moving opponent's piece
	_assert(eng.try_player_move(_sq("f1"), _sq("e1"))["ok"] == false, "Rejects Black moving White piece")
	# Calling AI on Black's turn
	_assert(eng.compute_ai_reply()["ok"] == false, "Rejects AI reply on Black's turn")
	# Illegal knight jump
	_assert(eng.try_player_move(_sq("h3"), _sq("h5"))["ok"] == false, "Rejects illegal Knight move")
	# Valid Queen slide
	_assert(eng.try_player_move(_sq("b6"), _sq("h6"))["ok"] == true, "Queen can slide along clear rank 6")
	# Calling player move on White's turn
	_assert(eng.try_player_move(_sq("h6"), _sq("b6"))["ok"] == false, "Rejects player move on White's turn")


func _test_all_piece_rules_pins_double_check_promotion_stalemate() -> void:
	var eng = ChessEngineScript.new()

	# 1. Bishop rays & blocking
	eng.load_position({
		_sq("a1"): {"color": "white", "type": "K"},
		_sq("h8"): {"color": "black", "type": "K"},
		_sq("d4"): {"color": "black", "type": "B"},
		_sq("f6"): {"color": "black", "type": "P"}, # blocks NE ray
		_sq("b6"): {"color": "white", "type": "P"}, # capturable on NW ray
	}, "black")
	var b_moves: Array[Vector2i] = eng.get_legal_moves(_sq("d4"))
	_assert(b_moves.has(_sq("e5")) and not b_moves.has(_sq("f6")) and not b_moves.has(_sq("g7")), "Bishop stops before friendly piece")
	_assert(b_moves.has(_sq("b6")) and not b_moves.has(_sq("a7")), "Bishop can capture enemy piece and stops")

	# 2. Absolute Pin: Black Rook on e7 pinned to Black King on e8 by White Rook on e1
	eng.load_position({
		_sq("a1"): {"color": "white", "type": "K"},
		_sq("e1"): {"color": "white", "type": "R"},
		_sq("e8"): {"color": "black", "type": "K"},
		_sq("e7"): {"color": "black", "type": "R"},
	}, "black")
	var pinned_r_moves: Array[Vector2i] = eng.get_legal_moves(_sq("e7"))
	_assert(not pinned_r_moves.has(_sq("d7")) and not pinned_r_moves.has(_sq("f7")), "Pinned Rook cannot move off pin file")
	_assert(pinned_r_moves.has(_sq("e1")) and pinned_r_moves.has(_sq("e4")), "Pinned Rook can still move along pin file and capture pinner")

	# 3. Double Check: Black King on e8 checked by White Rook on e2 and White Knight on f6
	eng.load_position({
		_sq("a1"): {"color": "white", "type": "K"},
		_sq("e2"): {"color": "white", "type": "R"},
		_sq("f6"): {"color": "white", "type": "N"},
		_sq("e8"): {"color": "black", "type": "K"},
		_sq("a6"): {"color": "black", "type": "R"}, # Could capture Nf6 if not double check
	}, "black")
	_assert(eng.get_status() == "check", "Double check sets status to check")
	_assert(eng.get_legal_moves(_sq("a6")).is_empty(), "In double check, non-King piece cannot capture one checker")
	var k_evasions: Array[Vector2i] = eng.get_legal_moves(_sq("e8"))
	_assert(k_evasions.has(_sq("f8")) and k_evasions.has(_sq("d8")) and k_evasions.has(_sq("f7")), "King escapes double check to d8/f8/f7")
	_assert(not k_evasions.has(_sq("e7")) and not k_evasions.has(_sq("d7")), "King cannot step into attacked squares e7 (Re2) or d7 (Nf6)")

	# 4. Pawn double step, capture, and promotion to Queen
	eng.load_position({
		_sq("h1"): {"color": "white", "type": "K"},
		_sq("a8"): {"color": "black", "type": "K"},
		_sq("c7"): {"color": "black", "type": "P"},
		_sq("d6"): {"color": "white", "type": "P"},
		_sq("b2"): {"color": "black", "type": "P"},
	}, "black")
	var p_moves: Array[Vector2i] = eng.get_legal_moves(_sq("c7"))
	_assert(p_moves.has(_sq("c6")) and p_moves.has(_sq("c5")) and p_moves.has(_sq("d6")), "Black pawn supports 1-step, 2-step from rank 7, and diagonal capture")
	var promo: Dictionary = eng.try_player_move(_sq("b2"), _sq("b1"))
	_assert(promo["ok"] and eng.get_piece_at(_sq("b1")).get("type", "") == "Q", "Black pawn promotes to Queen on rank 1")

	# 5. Stalemate detection: White King on h1, Black Queen on g3, Black King on f2 -> White to move has 0 legal moves and not in check
	eng.load_position({
		_sq("h1"): {"color": "white", "type": "K"},
		_sq("f2"): {"color": "black", "type": "K"},
		_sq("g3"): {"color": "black", "type": "Q"},
	}, "white")
	_assert(eng.get_status() == "draw", "Stalemate sets status to draw")
	_assert(not eng.is_player_victory() and not eng.is_player_defeat(), "Stalemate is neither victory nor defeat")
