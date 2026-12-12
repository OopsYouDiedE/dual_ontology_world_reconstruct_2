extends SceneTree
## Verifies the extracted RoomPuzzleBoardController with RoomPuzzleBoard3D + RogueRoomGenerator.

const BoardScript := preload("res://world/structure/RoomPuzzleBoard3D.gd")
const PieceScript := preload("res://world/structure/RoomPuzzlePiece3D.gd")
const ControllerScript := preload("res://gameplay/room_puzzle/RoomPuzzleBoardController.gd")

func _initialize() -> void:
	var root := Node3D.new()
	get_root().add_child(root)

	var board := BoardScript.new()
	board.name = "RoomPuzzleBoard"
	root.add_child(board)

	var ui := CanvasLayer.new()
	root.add_child(ui)

	var ctrl := ControllerScript.new()
	root.add_child(ctrl)
	ctrl.setup(board, ui, null)

	var run_data := ctrl.generate_procedural_run(202602)
	var pieces := board.get_pieces()
	var ok := not run_data.is_empty() and pieces.size() > 0

	ctrl.open_board_mode()
	ok = ok and ctrl.board_mode_active

	var placed_ok := false
	if pieces.size() > 0:
		var p: RoomPuzzlePiece3D = pieces[0]
		for gx in board.grid_width:
			for gz in board.grid_height:
				if board.can_place_piece(p, Vector2i(gx, gz), 0):
					placed_ok = ctrl.try_move_piece_runtime(p.piece_id, Vector2i(gx, gz), 0)
					if placed_ok:
						var removed_ok := ctrl.remove_piece_runtime(p.piece_id)
						ok = ok and removed_ok
					break
			if placed_ok:
				break
	ok = ok and placed_ok

	ctrl.close_board_mode()
	ok = ok and not ctrl.board_mode_active
	print("PASS" if ok else "FAIL", " room_puzzle_board_controller_test pieces=", pieces.size(), " shifts=", ctrl.shift_count)
	quit(0 if ok else 1)
