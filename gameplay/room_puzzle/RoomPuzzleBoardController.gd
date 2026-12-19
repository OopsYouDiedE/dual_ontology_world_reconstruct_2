extends Node
class_name RoomPuzzleBoardController
## Reusable runtime 9x9 polyomino room-puzzle board controller and modal UI.
## Bind to any RoomPuzzleBoard3D via `setup(target_board, target_ui_layer, target_player)`.

signal board_mode_changed(active: bool)
signal piece_moved(piece_id: String, grid_pos: Vector2i, grid_rot: int)
signal piece_removed(piece_id: String)
signal board_evaluated(eval_result: Dictionary)

const RoomPuzzleBoard := preload("res://world/structure/RoomPuzzleBoard3D.gd")
const RoomPuzzlePiece := preload("res://world/structure/RoomPuzzlePiece3D.gd")
const RogueGenScript := preload("res://world/structure/rogue/RogueRoomGenerator.gd")
const RoomBuilderScript := preload("res://world/structure/rogue/ProceduralRoomBuilder3D.gd")

@export var modal_title: String = "9×9 立体房间拼装棋盘"
@export var hub_label: String = "中心枢纽"
@export var exit_label: String = "终点"
@export var unlock_all_by_default: bool = true

var board: RoomPuzzleBoard = null
var ui_layer: CanvasLayer = null
var player: Node = null
var region_labels: Dictionary = {}
var fixed_valve_cells: Array[Vector2i] = []

var board_mode_active: bool = false
var unlocked_pieces: Array[String] = []
var shift_count: int = 0
var _held_piece_id: String = ""
var _held_rot: int = 0
var _preview_eval: Dictionary = {}
var _preview_cell: Vector2i = Vector2i(-1, -1)
var _modal_guard_pushed: bool = false

var _board_backdrop: ColorRect = null
var _board_modal: PanelContainer = null
var _board_canvas: RuntimeBoardCanvas = null
var _board_piece_list: VBoxContainer = null
var _board_held_lbl: Label = null
var _board_status_lbl: Label = null
var _board_preview_lbl: Label = null


class RuntimePieceThumb extends Control:
	var cells: Array[Vector2i] = []
	var col: Color = Color("38bdf8")

	func setup(c_arr: Array[Vector2i], c: Color, sz: int) -> void:
		cells = c_arr
		col = c
		custom_minimum_size = Vector2(sz, sz)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		if cells.is_empty():
			return
		var min_x := 999
		var max_x := -999
		var min_y := 999
		var max_y := -999
		for c in cells:
			min_x = mini(min_x, c.x)
			max_x = maxi(max_x, c.x)
			min_y = mini(min_y, c.y)
			max_y = maxi(max_y, c.y)
		var w := max_x - min_x + 1
		var h := max_y - min_y + 1
		var pad := 2.0
		var cell_px := minf((size.x - pad * 2.0) / float(maxi(w, 1)), (size.y - pad * 2.0) / float(maxi(h, 1)))
		var ox := (size.x - float(w) * cell_px) * 0.5
		var oy := (size.y - float(h) * cell_px) * 0.5
		for c in cells:
			var r := Rect2(ox + float(c.x - min_x) * cell_px + 0.5, oy + float(c.y - min_y) * cell_px + 0.5, cell_px - 1.0, cell_px - 1.0)
			draw_rect(r, col, true)
			draw_rect(r, col.lightened(0.35), false, 1.0)


class RuntimeBoardCanvas extends Control:
	var controller_ref: RoomPuzzleBoardController = null
	var hover_cell: Vector2i = Vector2i(-1, -1)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _cell_px() -> float:
		if controller_ref == null or not is_instance_valid(controller_ref.board):
			return 32.0
		var b: RoomPuzzleBoard = controller_ref.board
		return floorf(minf(size.x / float(maxi(b.grid_width, 1)), size.y / float(maxi(b.grid_height, 1))))

	func _grid_origin() -> Vector2:
		if controller_ref == null or not is_instance_valid(controller_ref.board):
			return Vector2.ZERO
		var b: RoomPuzzleBoard = controller_ref.board
		var cp := _cell_px()
		return Vector2((size.x - float(b.grid_width) * cp) * 0.5, (size.y - float(b.grid_height) * cp) * 0.5)

	func _pos_to_cell(local_pos: Vector2) -> Vector2i:
		if controller_ref == null or not is_instance_valid(controller_ref.board):
			return Vector2i(-1, -1)
		var b: RoomPuzzleBoard = controller_ref.board
		var cp := _cell_px()
		var o := _grid_origin()
		var gx := int(floorf((local_pos.x - o.x) / cp))
		var gz := int(floorf((local_pos.y - o.y) / cp))
		if gx >= 0 and gx < b.grid_width and gz >= 0 and gz < b.grid_height:
			return Vector2i(gx, gz)
		return Vector2i(-1, -1)

	func _gui_input(event: InputEvent) -> void:
		if controller_ref == null or not is_instance_valid(controller_ref.board):
			return
		if event is InputEventMouseMotion:
			var c := _pos_to_cell(event.position)
			if c != hover_cell:
				hover_cell = c
				controller_ref._update_hover_preview(hover_cell)
				queue_redraw()
		elif event is InputEventMouseButton and event.pressed:
			var c := _pos_to_cell(event.position)
			if c.x < 0:
				return
			if event.button_index == MOUSE_BUTTON_LEFT:
				controller_ref._on_board_grid_left_click(c)
				accept_event()
			elif event.button_index == MOUSE_BUTTON_MIDDLE:
				controller_ref._on_board_grid_right_click(c)
				accept_event()

	func _centroid(arr: Array[Vector2i], o: Vector2, cp: float) -> Vector2:
		var s := Vector2.ZERO
		for c in arr:
			s += Vector2(o.x + (float(c.x) + 0.5) * cp, o.y + (float(c.y) + 0.5) * cp)
		return s / float(maxi(arr.size(), 1))

	func _draw() -> void:
		if controller_ref == null or not is_instance_valid(controller_ref.board):
			return
		var b: RoomPuzzleBoard = controller_ref.board
		var cp := _cell_px()
		var o := _grid_origin()
		var font: Font = preload("res://framework/rendering/WhiteboxStyle.tres").interface_face

		for gx in b.grid_width:
			for gz in b.grid_height:
				var g := Vector2i(gx, gz)
				var r := Rect2(o.x + float(gx) * cp, o.y + float(gz) * cp, cp, cp)
				var kind := b.get_fixed_cell_kind(g)
				var bg := Color("111822")
				var ec := Color("223044")
				if kind == "HB":
					bg = Color("243247")
					ec = Color("64748b")
				elif kind == "EXIT":
					bg = Color("133c2b")
					ec = Color("34d399")
				elif kind == "OBSTACLE":
					bg = Color("2b191d")
					ec = Color("7f1d1d")
				elif kind != "":
					bg = Color("2e2612")
					ec = Color("f59e0b")
				draw_rect(r, bg, true)
				draw_rect(r, ec, false, 1.0)
				if kind == "OBSTACLE":
					draw_line(r.position + Vector2(4, 4), r.end - Vector2(4, 4), Color("ef4444", 0.65), 1.8)
					draw_line(Vector2(r.end.x - 4, r.position.y + 4), Vector2(r.position.x + 4, r.end.y - 4), Color("ef4444", 0.65), 1.8)

		for edge_key in b.hub_open_edges:
			var ep := str(edge_key).split(",")
			if ep.size() == 3:
				var r := Rect2(o.x + float(int(ep[0])) * cp, o.y + float(int(ep[1])) * cp, cp, cp)
				var door_col := Color("38bdf8")
				match ep[2]:
					"N": draw_line(Vector2(r.position.x + 3, r.position.y), Vector2(r.end.x - 3, r.position.y), door_col, 3.5)
					"S": draw_line(Vector2(r.position.x + 3, r.end.y), Vector2(r.end.x - 3, r.end.y), door_col, 3.5)
					"W": draw_line(Vector2(r.position.x, r.position.y + 3), Vector2(r.position.x, r.end.y - 3), door_col, 3.5)
					"E": draw_line(Vector2(r.end.x, r.position.y + 3), Vector2(r.end.x, r.end.y - 3), door_col, 3.5)

		if not b.hub_cells.is_empty():
			draw_string(font, _centroid(b.hub_cells, o, cp) + Vector2(-24, 4), controller_ref.hub_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("e2e8f0"))
		if not b.exit_cells.is_empty():
			draw_string(font, _centroid(b.exit_cells, o, cp) + Vector2(-14, 4), controller_ref.exit_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("6ee7b7"))
		for lname in b.landmark_rooms:
			var arr: Array[Vector2i] = []
			for c in b.landmark_rooms[lname]:
				arr.append(Vector2i(c))
			if not arr.is_empty():
				draw_string(font, _centroid(arr, o, cp) + Vector2(-18, 4), controller_ref.get_region_label(str(lname)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("fde68a"))

		for p in b.get_pieces():
			if not p.placed:
				continue
			var wcells := p.get_world_cells()
			var cset: Dictionary = {}
			for wc in wcells:
				cset[wc] = true
			var fill := p.piece_color.darkened(0.42)
			var stroke := p.piece_color.lightened(0.22)
			for wc in wcells:
				var r := Rect2(o.x + float(wc.x) * cp + 1.0, o.y + float(wc.y) * cp + 1.0, cp - 2.0, cp - 2.0)
				draw_rect(r, fill, true)
				if not cset.has(wc + Vector2i(0, -1)): draw_line(r.position, Vector2(r.end.x, r.position.y), stroke, 2.0)
				if not cset.has(wc + Vector2i(0, 1)): draw_line(Vector2(r.position.x, r.end.y), r.end, stroke, 2.0)
				if not cset.has(wc + Vector2i(-1, 0)): draw_line(r.position, Vector2(r.position.x, r.end.y), stroke, 2.0)
				if not cset.has(wc + Vector2i(1, 0)): draw_line(Vector2(r.end.x, r.position.y), r.end, stroke, 2.0)
			draw_string(font, _centroid(wcells, o, cp) + Vector2(-22, 4), p.get_display_name(), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)

		var active_eval: Dictionary = controller_ref._preview_eval if not controller_ref._preview_eval.is_empty() else b.last_eval
		for seg_raw in active_eval.get("light_segments", []):
			if not (seg_raw is Dictionary):
				continue
			var seg := seg_raw as Dictionary
			var fv: Vector3i = seg.get("from", Vector3i.ZERO)
			var tv: Vector3i = seg.get("to", Vector3i.ZERO)
			var p0 := Vector2(o.x + (float(fv.x) + 0.5) * cp, o.y + (float(fv.z) + 0.5) * cp)
			var p1 := Vector2(o.x + (float(tv.x) + 0.5) * cp, o.y + (float(tv.z) + 0.5) * cp)
			draw_line(p0, p1, Color("fde047", 0.78), 2.5)

		var seam_states: Dictionary = active_eval.get("seam_states", {})
		for sk_raw in seam_states.keys():
			var sd_raw: Variant = seam_states[sk_raw]
			if not (sd_raw is Dictionary):
				continue
			var sd := sd_raw as Dictionary
			var w_active := bool(sd.get("water_active", false))
			var w_linked := bool(sd.get("water_linked", false))
			if not w_active and not w_linked:
				continue
			var sp := str(sk_raw).split(",")
			if sp.size() != 4:
				continue
			var gx := int(sp[0])
			var gz := int(sp[2])
			var wdir := sp[3]
			var c0 := Vector2(o.x + (float(gx) + 0.5) * cp, o.y + (float(gz) + 0.5) * cp)
			var e0 := c0
			match wdir:
				"N": e0 = Vector2(c0.x, o.y + float(gz) * cp)
				"S": e0 = Vector2(c0.x, o.y + float(gz + 1) * cp)
				"W": e0 = Vector2(o.x + float(gx) * cp, c0.y)
				"E": e0 = Vector2(o.x + float(gx + 1) * cp, c0.y)
			var wcol := Color("22d3ee", 0.94) if w_active else Color("0e7490", 0.72)
			draw_line(c0, e0, wcol, 3.4 if w_active else 2.2)

		var watered_voxels: Dictionary = active_eval.get("watered_voxels", {})
		var watered_2d_seen: Dictionary = {}
		for vk_raw in watered_voxels.keys():
			var vp := str(vk_raw).split(",")
			if vp.size() != 3:
				continue
			var cell2d := Vector2i(int(vp[0]), int(vp[2]))
			if watered_2d_seen.has(cell2d):
				continue
			watered_2d_seen[cell2d] = true
			draw_circle(Vector2(o.x + (float(cell2d.x) + 0.5) * cp, o.y + (float(cell2d.y) + 0.5) * cp), 3.8, Color("38bdf8", 0.92))

		for fixed_v in controller_ref.fixed_valve_cells:
			var fvc := Vector2(o.x + (float(fixed_v.x) + 0.78) * cp, o.y + (float(fixed_v.y) + 0.24) * cp)
			var fvcol := Color("22c55e") if watered_2d_seen.has(fixed_v) else Color("ef4444")
			var fvr := clampf(cp * 0.19, 5.5, 8.5)
			draw_circle(fvc, fvr + 1.8, Color(0.04, 0.06, 0.10, 0.95))
			draw_circle(fvc, fvr, fvcol)

		var held_id: String = controller_ref._held_piece_id
		if held_id != "" and hover_cell.x >= 0:
			var hp: RoomPuzzlePiece = b.get_piece(held_id)
			if is_instance_valid(hp):
				var rot: int = controller_ref._held_rot
				var ok := b.can_place_piece(hp, hover_cell, rot)
				var gc := Color("22c55e", 0.50) if ok else Color("ef4444", 0.52)
				var gec := Color("86efac") if ok else Color("fca5a5")
				for wc in hp.get_world_cells(hover_cell, rot):
					if b.is_in_bounds(wc):
						var r := Rect2(o.x + float(wc.x) * cp + 1.5, o.y + float(wc.y) * cp + 1.5, cp - 3.0, cp - 3.0)
						draw_rect(r, gc, true)
						draw_rect(r, gec, false, 2.0)


func setup(target_board: RoomPuzzleBoard, target_ui_layer: CanvasLayer = null, target_player: Node = null) -> void:
	if is_instance_valid(board) and board != target_board and board.board_state_changed.is_connected(_on_board_evaluated):
		board.board_state_changed.disconnect(_on_board_evaluated)
	board = target_board
	ui_layer = target_ui_layer
	player = target_player
	if is_instance_valid(board):
		if not board.board_state_changed.is_connected(_on_board_evaluated):
			board.board_state_changed.connect(_on_board_evaluated)
		if unlock_all_by_default:
			for p in board.get_pieces():
				unlock_piece(p.piece_id)
	if ui_layer != null and _board_backdrop == null:
		_build_board_modal()


func generate_procedural_run(seed_val: int) -> Dictionary:
	if not is_instance_valid(board):
		return {}
	var run_data: Dictionary = RogueGenScript.generate_run(seed_val)
	var pool: Array = run_data.get("piece_pool", [])
	for c in board.get_children():
		if c is RoomPuzzlePiece:
			c.queue_free()
	for idx in pool.size():
		var spec = pool[idx]
		var piece := RoomPuzzlePiece.new()
		piece.name = "Piece_%02d" % idx
		piece.piece_id = str(spec.piece_id) if "piece_id" in spec else ("piece_%02d" % idx)
		piece.display_name = str(spec.display_name) if "display_name" in spec else piece.piece_id
		piece.room_spec = spec
		piece.placed = false
		board.add_child(piece)
		RoomBuilderScript.build_piece_geometry(piece, spec)
		if unlock_all_by_default:
			unlock_piece(piece.piece_id)
	board.apply_board_state()
	return run_data


func get_region_label(tag: String) -> String:
	return str(region_labels.get(tag, tag))


func is_piece_unlocked(pid: String) -> bool:
	return unlock_all_by_default or unlocked_pieces.has(pid)


func unlock_piece(pid: String) -> bool:
	if pid == "" or unlocked_pieces.has(pid):
		return false
	unlocked_pieces.append(pid)
	return true


func open_board_mode() -> void:
	set_board_mode(true)


func close_board_mode() -> void:
	set_board_mode(false)


func set_board_mode(active: bool) -> void:
	var guard: Node = get_tree().root.get_node_or_null("WindowFocusMouseGuard") if (is_inside_tree() and get_tree() != null) else null
	board_mode_active = active
	if active:
		if is_instance_valid(player) and "controls" in player:
			player.set("controls", false)
		if is_instance_valid(guard) and guard.has_method("push_modal"):
			if not _modal_guard_pushed:
				guard.call("push_modal", &"room_puzzle_board", set_board_mode.bind(false))
				_modal_guard_pushed = true
		elif DisplayServer.get_name().to_lower() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_held_piece_id = ""
		_preview_eval = {}
		if is_instance_valid(player) and "controls" in player:
			player.set("controls", true)
		if _modal_guard_pushed:
			if is_instance_valid(guard) and guard.has_method("pop_modal"):
				guard.call("pop_modal", &"room_puzzle_board")
			_modal_guard_pushed = false
		elif DisplayServer.get_name().to_lower() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_board_modal()
	board_mode_changed.emit(active)


func try_move_piece_runtime(pid: String, target_pos: Vector2i, target_rot: int) -> bool:
	if not is_instance_valid(board) or not board_mode_active:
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
	piece_moved.emit(pid, p.grid_pos, p.grid_rot)
	_refresh_board_modal()
	return true


func rotate_piece_in_place_runtime(pid: String) -> bool:
	if not is_instance_valid(board):
		return false
	var p: RoomPuzzlePiece = board.get_piece(pid)
	if not is_instance_valid(p) or not p.placed:
		return false
	return try_move_piece_runtime(pid, p.grid_pos, (p.grid_rot + 90) % 360)


func remove_piece_runtime(pid: String) -> bool:
	if not is_instance_valid(board) or not board_mode_active:
		return false
	if not is_piece_unlocked(pid):
		return false
	var p: RoomPuzzlePiece = board.get_piece(pid)
	if not is_instance_valid(p) or not p.placed:
		return false
	p.placed = false
	p.grid_pos = Vector2i.ZERO
	p.grid_rot = 0
	board.apply_board_state()
	shift_count += 1
	piece_removed.emit(pid)
	_refresh_board_modal()
	return true


func _exit_tree() -> void:
	if is_instance_valid(board) and board.board_state_changed.is_connected(_on_board_evaluated):
		board.board_state_changed.disconnect(_on_board_evaluated)
	if board_mode_active and is_instance_valid(player) and "controls" in player:
		player.set("controls", true)
	board_mode_active = false
	if _modal_guard_pushed and get_tree() != null:
		var guard := get_tree().root.get_node_or_null("WindowFocusMouseGuard")
		if is_instance_valid(guard) and guard.has_method("pop_modal"):
			guard.call("pop_modal", &"room_puzzle_board")
		_modal_guard_pushed = false


func _input(event: InputEvent) -> void:
	if not board_mode_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		var k := kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
		if event.is_action_pressed(&"ui_cancel"):
			set_board_mode(false)
			if get_viewport() != null:
				get_viewport().set_input_as_handled()
		elif k == KEY_R and _held_piece_id != "":
			_held_rot = (_held_rot + 90) % 360
			_update_hover_preview(_board_canvas.hover_cell if is_instance_valid(_board_canvas) else Vector2i(-1, -1))
			_refresh_board_modal()
			if get_viewport() != null:
				get_viewport().set_input_as_handled()


func _on_board_evaluated(ev: Dictionary) -> void:
	board_evaluated.emit(ev)
	_refresh_board_modal()


func _make_box_style(bg: Color, border: Color, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _format_eval_causal_line(ev: Dictionary) -> String:
	var powered := (ev.get("powered_voxels", {}) as Dictionary).size()
	var watered := (ev.get("watered_voxels", {}) as Dictionary).size()
	var lights := (ev.get("light_segments", []) as Array).size()
	var exit_ok := bool(ev.get("exit_reachable", false))
	return "通电格 %d | 通水格 %d | 光束 %d | 终点可达：%s" % [powered, watered, lights, "是" if exit_ok else "否"]


func _build_board_modal() -> void:
	_board_backdrop = ColorRect.new()
	_board_backdrop.name = "RuntimePuzzleBoardBackdrop"
	_board_backdrop.visible = false
	_board_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board_backdrop.color = Color(0.02, 0.03, 0.06, 0.58)
	_board_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP

	_board_modal = PanelContainer.new()
	_board_modal.name = "RuntimePuzzleBoardModal"
	_board_modal.set_anchors_preset(Control.PRESET_CENTER)
	_board_modal.custom_minimum_size = Vector2(780, 500)
	_board_modal.offset_left = -390
	_board_modal.offset_top = -250
	_board_modal.offset_right = 390
	_board_modal.offset_bottom = 250
	_board_modal.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.08, 0.12, 0.94), Color("38bdf8", 0.55), 10, 16, 14))
	_board_backdrop.add_child(_board_modal)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_board_modal.add_child(outer)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	outer.add_child(head)

	var title := Label.new()
	title.text = modal_title
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("f1f5f9"))
	head.add_child(title)

	_board_held_lbl = Label.new()
	_board_held_lbl.add_theme_font_size_override("font_size", 13)
	_board_held_lbl.add_theme_color_override("font_color", Color("86efac"))
	head.add_child(_board_held_lbl)

	var rot_btn := Button.new()
	rot_btn.text = "↻ 旋转 (R)"
	rot_btn.focus_mode = Control.FOCUS_NONE
	rot_btn.pressed.connect(func():
		if _held_piece_id != "":
			_held_rot = (_held_rot + 90) % 360
			_update_hover_preview(_board_canvas.hover_cell if is_instance_valid(_board_canvas) else Vector2i(-1, -1))
			_refresh_board_modal())
	head.add_child(rot_btn)

	var close_btn := Button.new()
	close_btn.text = "完成退出 (Esc)"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(func(): set_board_mode(false))
	head.add_child(close_btn)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	outer.add_child(body)

	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 6)
	body.add_child(left_col)

	var grid_panel := PanelContainer.new()
	grid_panel.add_theme_stylebox_override("panel", _make_box_style(Color("0b1017"), Color("2a3a52"), 6, 6, 6))
	left_col.add_child(grid_panel)

	_board_canvas = RuntimeBoardCanvas.new()
	_board_canvas.controller_ref = self
	_board_canvas.custom_minimum_size = Vector2(324, 324)
	grid_panel.add_child(_board_canvas)

	var tip := Label.new()
	tip.text = "左键拿起/放置 · R 或中键旋转 · 右键退出 · 悬停实时预览"
	tip.add_theme_font_size_override("font_size", 11)
	tip.add_theme_color_override("font_color", Color("94a3b8"))
	left_col.add_child(tip)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	body.add_child(right_col)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(scroll)

	_board_piece_list = VBoxContainer.new()
	_board_piece_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_piece_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_board_piece_list)

	_board_status_lbl = Label.new()
	_board_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_board_status_lbl.add_theme_font_size_override("font_size", 12)
	_board_status_lbl.add_theme_color_override("font_color", Color("cbd5e1"))
	right_col.add_child(_board_status_lbl)

	_board_preview_lbl = Label.new()
	_board_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_board_preview_lbl.add_theme_font_size_override("font_size", 11)
	_board_preview_lbl.add_theme_color_override("font_color", Color("fde68a"))
	right_col.add_child(_board_preview_lbl)

	if is_instance_valid(ui_layer):
		ui_layer.add_child(_board_backdrop)


func _update_hover_preview(cell: Vector2i) -> void:
	_preview_cell = cell
	_preview_eval = {}
	if not board_mode_active or not is_instance_valid(board) or _held_piece_id == "" or cell.x < 0:
		_refresh_preview_label()
		return
	var hp := board.get_piece(_held_piece_id)
	if not is_instance_valid(hp):
		_refresh_preview_label()
		return
	if board.can_place_piece(hp, cell, _held_rot):
		var rot_steps := RoomPuzzlePiece.deg_to_rot_steps(_held_rot)
		_preview_eval = board.preview_piece_placement(hp, cell, rot_steps)
	_refresh_preview_label()


func _refresh_preview_label() -> void:
	if not is_instance_valid(_board_preview_lbl):
		return
	if _held_piece_id == "" or _preview_cell.x < 0 or not is_instance_valid(board):
		_board_preview_lbl.text = "实时预览：选中拼图并悬停左侧网格可预览通电、水路与可达性变化"
		_board_preview_lbl.add_theme_color_override("font_color", Color("94a3b8"))
		return
	var hp := board.get_piece(_held_piece_id)
	var dname := hp.get_display_name() if is_instance_valid(hp) else "房间"
	if _preview_eval.is_empty():
		_board_preview_lbl.text = "【预览】「%s」在 (%d,%d) %d° 无法放置" % [dname, _preview_cell.x, _preview_cell.y, _held_rot]
		_board_preview_lbl.add_theme_color_override("font_color", Color("fca5a5"))
	else:
		_board_preview_lbl.text = "【预览】「%s」于 (%d,%d) %d°：\n%s" % [
			dname, _preview_cell.x, _preview_cell.y, _held_rot, _format_eval_causal_line(_preview_eval)
		]
		var exit_ok := bool(_preview_eval.get("exit_reachable", false))
		_board_preview_lbl.add_theme_color_override("font_color", Color("86efac") if exit_ok else Color("fde68a"))


func _refresh_board_modal() -> void:
	if is_instance_valid(_board_backdrop):
		_board_backdrop.visible = board_mode_active
	if not is_instance_valid(_board_modal):
		return
	_board_modal.visible = board_mode_active
	if not board_mode_active or not is_instance_valid(board):
		return

	if _held_piece_id != "":
		var hp := board.get_piece(_held_piece_id)
		_board_held_lbl.text = "手持：%s (%d°)" % [hp.get_display_name() if is_instance_valid(hp) else "", _held_rot]
	else:
		_board_held_lbl.text = "未手持拼图"

	for c in _board_piece_list.get_children():
		c.queue_free()

	for p in board.get_pieces():
		var unlocked := is_piece_unlocked(p.piece_id)
		var is_held := _held_piece_id == p.piece_id
		var row := PanelContainer.new()
		var bg := p.piece_color.darkened(0.68) if is_held else (Color("182334") if p.placed else Color("111722"))
		var bd := p.piece_color if (is_held or p.placed) else Color("2b394d")
		row.add_theme_stylebox_override("panel", _make_box_style(bg, bd, 6, 8, 6))
		_board_piece_list.add_child(row)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		row.add_child(hb)

		var thumb := RuntimePieceThumb.new()
		thumb.setup(p.get_footprint_cells(), p.piece_color if unlocked else Color("475569"), 26)
		hb.add_child(thumb)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 1)
		hb.add_child(vb)

		var t_lbl := Label.new()
		t_lbl.text = "%s (%d格)" % [p.get_display_name(), p.get_footprint_cells().size()] if unlocked else "未解锁 (%d格)" % p.get_footprint_cells().size()
		t_lbl.add_theme_font_size_override("font_size", 12)
		t_lbl.add_theme_color_override("font_color", Color.WHITE if unlocked else Color("64748b"))
		vb.add_child(t_lbl)

		var s_lbl := Label.new()
		if not unlocked:
			s_lbl.text = "未解锁"
			s_lbl.add_theme_color_override("font_color", Color("f59e0b", 0.85))
		elif is_held:
			s_lbl.text = "手持中（点击左侧网格放置）"
			s_lbl.add_theme_color_override("font_color", Color("86efac"))
		elif p.placed:
			s_lbl.text = "已放置 (%d,%d) · %d°" % [p.grid_pos.x, p.grid_pos.y, p.grid_rot]
			s_lbl.add_theme_color_override("font_color", Color("93c5fd"))
		else:
			s_lbl.text = "待放置"
			s_lbl.add_theme_color_override("font_color", Color("94a3b8"))
		s_lbl.add_theme_font_size_override("font_size", 10)
		vb.add_child(s_lbl)

		if unlocked:
			var pick_btn := Button.new()
			pick_btn.text = "取消" if is_held else ("移动" if p.placed else "放置")
			pick_btn.focus_mode = Control.FOCUS_NONE
			var pid := p.piece_id
			var prot := p.grid_rot
			pick_btn.pressed.connect(func():
				if _held_piece_id == pid:
					_held_piece_id = ""
				else:
					_held_piece_id = pid
					_held_rot = prot
				_update_hover_preview(_board_canvas.hover_cell if is_instance_valid(_board_canvas) else Vector2i(-1, -1))
				_refresh_board_modal())
			hb.add_child(pick_btn)

			if p.placed:
				var rbtn := Button.new()
				rbtn.text = "↻"
				rbtn.focus_mode = Control.FOCUS_NONE
				rbtn.pressed.connect(func():
					rotate_piece_in_place_runtime(pid)
					_refresh_board_modal())
				hb.add_child(rbtn)

				var rem_btn := Button.new()
				rem_btn.text = "×"
				rem_btn.focus_mode = Control.FOCUS_NONE
				rem_btn.pressed.connect(func():
					if _held_piece_id == pid:
						_held_piece_id = ""
					remove_piece_runtime(pid)
					_refresh_board_modal())
				hb.add_child(rem_btn)

	var ev: Dictionary = board.last_eval
	_board_status_lbl.text = "%s\n已放 %d/%d 块" % [
		_format_eval_causal_line(ev),
		int(ev.get("placed_count", 0)),
		int(ev.get("total_pieces", board.get_pieces().size())),
	]
	_refresh_preview_label()
	if is_instance_valid(_board_canvas):
		_board_canvas.queue_redraw()


func _on_board_grid_left_click(cell: Vector2i) -> void:
	if not board_mode_active or not is_instance_valid(board):
		return
	if _held_piece_id != "":
		if try_move_piece_runtime(_held_piece_id, cell, _held_rot):
			_held_piece_id = ""
			_preview_eval = {}
			_refresh_board_modal()
	else:
		var hit := board.get_piece_at_cell(cell)
		if is_instance_valid(hit) and is_piece_unlocked(hit.piece_id):
			_held_piece_id = hit.piece_id
			_held_rot = hit.grid_rot
			_update_hover_preview(cell)
			_refresh_board_modal()


func _on_board_grid_right_click(cell: Vector2i) -> void:
	if not board_mode_active or not is_instance_valid(board):
		return
	if _held_piece_id != "":
		_held_rot = (_held_rot + 90) % 360
		_update_hover_preview(cell)
		_refresh_board_modal()
	else:
		var hit := board.get_piece_at_cell(cell)
		if is_instance_valid(hit) and is_piece_unlocked(hit.piece_id):
			rotate_piece_in_place_runtime(hit.piece_id)
			_refresh_board_modal()
