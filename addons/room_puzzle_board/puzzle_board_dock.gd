@tool
extends VBoxContainer
## Interactive N×N Polyomino & Composite Terrain Puzzle Board Dock ("房间拼图").
## Supports:
## - Live N×N terrain grid canvas with Center HB open-doorway markers, green/red polyomino
##   hover ghost, click-to-place/move, right-click 90° rotation, and drag-and-drop.
## - Arbitrary Tetris & composite multi-shape pieces (RoomPuzzlePiece3D) with discovery badges.
## - Unplaced pieces stay hidden in 3D, with a 1-click "临时编辑" toggle to inspect & edit in place.
## - Stays latched to RoomPuzzleBoard3D even while editing child walls/props inside Pieces/ directly.

const ToolTheme := preload("res://world/building/ToolTheme.gd")
const BoardScript := preload("res://world/structure/RoomPuzzleBoard3D.gd")
const PieceScript := preload("res://world/structure/RoomPuzzlePiece3D.gd")

const STRUCT_ZH := {
	"corridor": "长廊",
	"gallery": "画廊",
	"junction": "三岔厅",
	"bridge": "天桥",
	"compound": "复合结构",
}

const ROOM_ZH := {
	"EastArchive": "东档案",
	"SouthVault": "南库房",
	"WestWorkshop": "西工坊",
}


class PieceThumb extends Control:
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
		var min_x := 999; var max_x := -999; var min_y := 999; var max_y := -999
		for c in cells:
			min_x = mini(min_x, c.x); max_x = maxi(max_x, c.x)
			min_y = mini(min_y, c.y); max_y = maxi(max_y, c.y)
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


class GridCanvas extends Control:
	var dock_ref: Node
	var hover_cell := Vector2i(-1, -1)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _cell_px() -> float:
		if dock_ref == null or not is_instance_valid(dock_ref.board):
			return 24.0
		var b: BoardScript = dock_ref.board
		var gw := maxi(b.grid_width, 1)
		var gh := maxi(b.grid_height, 1)
		return floorf(minf(size.x / float(gw), size.y / float(gh)))

	func _grid_origin() -> Vector2:
		if dock_ref == null or not is_instance_valid(dock_ref.board):
			return Vector2.ZERO
		var b: BoardScript = dock_ref.board
		var cp := _cell_px()
		return Vector2((size.x - float(b.grid_width) * cp) * 0.5, (size.y - float(b.grid_height) * cp) * 0.5)

	func _pos_to_cell(local_pos: Vector2) -> Vector2i:
		if dock_ref == null or not is_instance_valid(dock_ref.board):
			return Vector2i(-1, -1)
		var b: BoardScript = dock_ref.board
		var cp := _cell_px()
		var o := _grid_origin()
		var gx := int(floorf((local_pos.x - o.x) / cp))
		var gz := int(floorf((local_pos.y - o.y) / cp))
		if gx >= 0 and gx < b.grid_width and gz >= 0 and gz < b.grid_height:
			return Vector2i(gx, gz)
		return Vector2i(-1, -1)

	func _gui_input(event: InputEvent) -> void:
		if dock_ref == null or not is_instance_valid(dock_ref.board):
			return
		if event is InputEventMouseMotion:
			var c := _pos_to_cell(event.position)
			if c != hover_cell:
				hover_cell = c
				queue_redraw()
		elif event is InputEventMouseButton and event.pressed:
			var c := _pos_to_cell(event.position)
			if c.x < 0:
				return
			if event.button_index == MOUSE_BUTTON_LEFT:
				dock_ref.on_grid_left_click(c)
				accept_event()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				dock_ref.on_grid_right_click(c)
				accept_event()

	func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
		if not (data is Dictionary and data.get("kind", "") == "poly_piece"):
			return false
		var c := _pos_to_cell(at_position)
		if c != hover_cell:
			hover_cell = c
			queue_redraw()
		if c.x < 0 or dock_ref == null or not is_instance_valid(dock_ref.board):
			return false
		var p: PieceScript = dock_ref.board.get_piece(str(data["piece_id"]))
		var rot := int(data.get("rot", 0))
		return dock_ref.board.can_place_piece(p, c, rot)

	func _drop_data(at_position: Vector2, data: Variant) -> void:
		if not _can_drop_data(at_position, data):
			return
		var c := _pos_to_cell(at_position)
		dock_ref.place_piece_at(str(data["piece_id"]), c, int(data.get("rot", 0)))

	func _draw() -> void:
		if dock_ref == null or not is_instance_valid(dock_ref.board):
			return
		var b: BoardScript = dock_ref.board
		var cp := _cell_px()
		var o := _grid_origin()
		var font := ThemeDB.fallback_font

		# 1. Background cells & fixed terrain
		for gx in b.grid_width:
			for gz in b.grid_height:
				var g := Vector2i(gx, gz)
				var r := Rect2(o.x + float(gx) * cp, o.y + float(gz) * cp, cp, cp)
				var kind := b.get_fixed_cell_kind(g)
				var bg := Color("111822")
				var ec := Color("223044")
				if kind == "HB":
					bg = Color("243247"); ec = Color("64748b")
				elif kind == "EXIT":
					bg = Color("133c2b"); ec = Color("34d399")
				elif kind == "OBSTACLE":
					bg = Color("2b191d"); ec = Color("7f1d1d")
				elif kind != "":
					bg = Color("2e2612"); ec = Color("f59e0b")
				draw_rect(r, bg, true)
				draw_rect(r, ec, false, 1.0)
				if kind == "OBSTACLE":
					draw_line(r.position + Vector2(3, 3), r.end - Vector2(3, 3), Color("ef4444", 0.6), 1.5)
					draw_line(Vector2(r.end.x - 3, r.position.y + 3), Vector2(r.position.x + 3, r.end.y - 3), Color("ef4444", 0.6), 1.5)

		# 1b. Draw HB perimeter border & bright cyan open-doorway indicators
		for edge_key in b.hub_open_edges:
			var ep := str(edge_key).split(",")
			if ep.size() == 3:
				var ex := int(ep[0])
				var ez := int(ep[1])
				var edir := ep[2]
				var r := Rect2(o.x + float(ex) * cp, o.y + float(ez) * cp, cp, cp)
				var door_col := Color("38bdf8")
				match edir:
					"N":
						draw_line(Vector2(r.position.x + 3, r.position.y), Vector2(r.end.x - 3, r.position.y), door_col, 3.5)
					"S":
						draw_line(Vector2(r.position.x + 3, r.end.y), Vector2(r.end.x - 3, r.end.y), door_col, 3.5)
					"W":
						draw_line(Vector2(r.position.x, r.position.y + 3), Vector2(r.position.x, r.end.y - 3), door_col, 3.5)
					"E":
						draw_line(Vector2(r.end.x, r.position.y + 3), Vector2(r.end.x, r.end.y - 3), door_col, 3.5)

		# Fixed room labels
		if not b.hub_cells.is_empty():
			var hc := _centroid(b.hub_cells, o, cp)
			draw_string(font, hc + Vector2(-24, 4), "HB 拼图室", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("e2e8f0"))
		if not b.exit_cells.is_empty():
			var ec2 := _centroid(b.exit_cells, o, cp)
			draw_string(font, ec2 + Vector2(-14, 4), "EXIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("6ee7b7"))
		for lname in b.landmark_rooms:
			var arr: Array[Vector2i] = []
			for c in b.landmark_rooms[lname]:
				arr.append(Vector2i(c))
			if not arr.is_empty():
				var lc := _centroid(arr, o, cp)
				var short_lbl: String = ROOM_ZH.get(str(lname), str(lname).left(4))
				draw_string(font, lc + Vector2(-14, 4), short_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("fde68a"))

		# 2. Placed polyomino / composite pieces
		for p in b.get_pieces():
			if not p.placed:
				continue
			var wcells := p.get_world_cells()
			var cset: Dictionary = {}
			for wc in wcells:
				cset[wc] = true
			var fill := p.piece_color.darkened(0.45)
			var stroke := p.piece_color.lightened(0.2)
			for wc in wcells:
				var r := Rect2(o.x + float(wc.x) * cp + 1.0, o.y + float(wc.y) * cp + 1.0, cp - 2.0, cp - 2.0)
				draw_rect(r, fill, true)
				if not cset.has(wc + Vector2i(0, -1)):
					draw_line(r.position, Vector2(r.end.x, r.position.y), stroke, 2.0)
				if not cset.has(wc + Vector2i(0, 1)):
					draw_line(Vector2(r.position.x, r.end.y), r.end, stroke, 2.0)
				if not cset.has(wc + Vector2i(-1, 0)):
					draw_line(r.position, Vector2(r.position.x, r.end.y), stroke, 2.0)
				if not cset.has(wc + Vector2i(1, 0)):
					draw_line(Vector2(r.end.x, r.position.y), r.end, stroke, 2.0)
			var cen := _centroid(wcells, o, cp)
			draw_string(font, cen + Vector2(-16, 4), p.piece_id, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)

		# 3. Hover ghost preview when holding a piece on cursor
		var held_id: String = dock_ref.held_piece_id
		if held_id != "" and hover_cell.x >= 0:
			var hp: PieceScript = b.get_piece(held_id)
			if is_instance_valid(hp):
				var rot: int = dock_ref.held_rot
				var ok := b.can_place_piece(hp, hover_cell, rot)
				var gc := Color("22c55e", 0.48) if ok else Color("ef4444", 0.52)
				var gec := Color("86efac") if ok else Color("fca5a5")
				for wc in hp.get_world_cells(hover_cell, rot):
					if b.is_in_bounds(wc):
						var r := Rect2(o.x + float(wc.x) * cp + 1.5, o.y + float(wc.y) * cp + 1.5, cp - 3.0, cp - 3.0)
						draw_rect(r, gc, true)
						draw_rect(r, gec, false, 2.0)

	func _centroid(arr: Array[Vector2i], o: Vector2, cp: float) -> Vector2:
		var s := Vector2.ZERO
		for c in arr:
			s += Vector2(o.x + (float(c.x) + 0.5) * cp, o.y + (float(c.y) + 0.5) * cp)
		return s / float(maxi(arr.size(), 1))


class PieceRow extends PanelContainer:
	var piece_id := ""
	var piece_rot := 0
	var dock_ref: Node

	func setup(p: PieceScript, is_held: bool, is_inspecting: bool, d: Node, px_fn: Callable) -> void:
		piece_id = p.piece_id
		piece_rot = p.grid_rot
		dock_ref = d
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP

		var bg := p.piece_color.darkened(0.68) if (is_held or is_inspecting) else (Color("1a2433") if p.placed else Color("141a24"))
		var border := p.piece_color if (is_held or p.placed or is_inspecting) else Color("334155")
		var m := Vector4(px_fn.call(6), px_fn.call(4), px_fn.call(6), px_fn.call(4))
		add_theme_stylebox_override("panel", ToolTheme.box(bg, px_fn.call(5), m, 2 if is_held else 1, border))

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", px_fn.call(6))
		add_child(hb)

		var thumb := PieceThumb.new()
		thumb.setup(p.cells, p.piece_color, px_fn.call(26))
		hb.add_child(thumb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		hb.add_child(info)

		var src_tag := "初始" if p.unlocked_at_start else ("探索:" + str(ROOM_ZH.get(p.discovery_room, p.discovery_room)))
		var title := Label.new()
		title.text = "%s (%d格·%s·%s)" % [p.display_name, p.cells.size(), STRUCT_ZH.get(p.structure_type, p.structure_type), src_tag]
		title.clip_text = true
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.add_theme_font_size_override("font_size", px_fn.call(11))
		title.add_theme_color_override("font_color", Color.WHITE if p.placed or is_held else Color("cbd5e1"))
		info.add_child(title)

		var sub := Label.new()
		if is_held:
			sub.text = "手持中（左键落盘 / 右键旋转）"
			sub.add_theme_color_override("font_color", Color("86efac"))
		elif p.placed:
			sub.text = "已放 (%d,%d) · %d°" % [p.grid_pos.x, p.grid_pos.y, p.grid_rot]
			sub.add_theme_color_override("font_color", Color("93c5fd"))
		elif is_inspecting:
			sub.text = "北侧临时编辑中（未入盘）"
			sub.add_theme_color_override("font_color", Color("fde047"))
		else:
			sub.text = "未放置（场景中已隐藏）"
			sub.add_theme_color_override("font_color", Color("64748b"))
		sub.add_theme_font_size_override("font_size", px_fn.call(10))
		info.add_child(sub)

		var pick_btn := Button.new()
		pick_btn.text = "取消" if is_held else ("移动" if p.placed else "放置")
		pick_btn.pressed.connect(func(): dock_ref.toggle_hold_piece(p.piece_id))
		hb.add_child(pick_btn)

		if p.placed:
			var rot_btn := Button.new()
			rot_btn.text = "↻"
			rot_btn.tooltip_text = "原地旋转 90°"
			rot_btn.pressed.connect(func(): dock_ref.rotate_piece_in_place(p.piece_id))
			hb.add_child(rot_btn)

			var sel_btn := Button.new()
			sel_btn.text = "选"
			sel_btn.tooltip_text = "选中节点直接编辑内部墙体/道具"
			sel_btn.pressed.connect(func(): dock_ref.select_piece(p.piece_id))
			hb.add_child(sel_btn)

			var rem_btn := Button.new()
			rem_btn.text = "×"
			rem_btn.tooltip_text = "卸下并在场景中隐藏"
			rem_btn.pressed.connect(func(): dock_ref.remove_piece(p.piece_id))
			hb.add_child(rem_btn)
		else:
			var eye_btn := Button.new()
			eye_btn.text = "收起" if is_inspecting else "临时编辑"
			eye_btn.tooltip_text = "临时显示未放置拼图以便直接修改内部结构"
			eye_btn.pressed.connect(func(): dock_ref.toggle_inspect_unplaced(p.piece_id))
			hb.add_child(eye_btn)

	func _get_drag_data(_at_position: Vector2) -> Variant:
		var lbl := Label.new()
		lbl.text = "拖放到网格：%s" % piece_id
		set_drag_preview(lbl)
		return {"kind": "poly_piece", "piece_id": piece_id, "rot": piece_rot}


var plugin: EditorPlugin
var board: BoardScript

var held_piece_id := ""
var held_rot := 0

var _empty_box: PanelContainer
var _main_scroll: ScrollContainer
var _title_lbl: Label
var _held_bar: HBoxContainer
var _held_lbl: Label
var _canvas: GridCanvas
var _piece_list: VBoxContainer
var _status_lbl: Label


func _px(v: float) -> int:
	var s := EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	return roundi(v * s)


func setup(p: EditorPlugin) -> void:
	plugin = p
	name = "房间拼图"
	add_theme_constant_override("separation", _px(4))
	_build_ui()


func _build_ui() -> void:
	_empty_box = PanelContainer.new()
	_empty_box.add_theme_stylebox_override("panel", ToolTheme.box(ToolTheme.PANEL, _px(6), Vector4(_px(10), _px(10), _px(10), _px(10)), 1))
	var et := Label.new()
	et.text = "当前场景未找到 RoomPuzzleBoard3D 节点。\n打开含地形拼图盘的场景即可在网格上自由拼接异形房间。"
	et.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_box.add_child(et)
	add_child(_empty_box)

	_main_scroll = ScrollContainer.new()
	_main_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_main_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_main_scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, _px(4))
	_main_scroll.add_child(margin)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", _px(5))
	margin.add_child(root)

	# 1. Header
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", _px(4))
	root.add_child(head)
	_title_lbl = Label.new()
	_title_lbl.text = "地形拼图盘"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", _px(13))
	head.add_child(_title_lbl)

	var sel_b := Button.new()
	sel_b.text = "选中拼图盘"
	sel_b.pressed.connect(func():
		if is_instance_valid(board):
			_select_node(board))
	head.add_child(sel_b)

	# 2. Presets (Progressive Discovery stages)
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", _px(3))
	root.add_child(preset_row)
	for spec in [["开局", "initial"], ["中盘(4块)", "midgame"], ["全收集(6块)", "full_complex"], ["清空", "empty"]]:
		var b := Button.new()
		b.text = spec[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(apply_preset.bind(spec[1]))
		preset_row.add_child(b)

	# 3. Held cursor bar
	_held_bar = HBoxContainer.new()
	_held_bar.visible = false
	_held_bar.add_theme_constant_override("separation", _px(4))
	root.add_child(_held_bar)
	_held_lbl = Label.new()
	_held_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_held_lbl.add_theme_color_override("font_color", Color("86efac"))
	_held_lbl.add_theme_font_size_override("font_size", _px(11))
	_held_bar.add_child(_held_lbl)
	var hrot := Button.new()
	hrot.text = "↻ 旋转"
	hrot.pressed.connect(func():
		held_rot = (held_rot + 90) % 360
		refresh())
	_held_bar.add_child(hrot)
	var hcan := Button.new()
	hcan.text = "取消"
	hcan.pressed.connect(func():
		held_piece_id = ""
		refresh())
	_held_bar.add_child(hcan)

	# 4. Interactive N×N Polyomino Grid Canvas
	var canvas_frame := PanelContainer.new()
	canvas_frame.add_theme_stylebox_override("panel", ToolTheme.box(Color("0c1118"), _px(6), Vector4(_px(4), _px(4), _px(4), _px(4)), 1, Color("29384d")))
	root.add_child(canvas_frame)
	_canvas = GridCanvas.new()
	_canvas.dock_ref = self
	_canvas.custom_minimum_size = Vector2(_px(220), _px(226))
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_frame.add_child(_canvas)

	var tip := Label.new()
	tip.text = "蓝边=HB限定出口(东/南) · 左键落盘/拿起 · 右键旋转 · 3D视口可直接编辑子房间"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_color_override("font_color", Color("94a3b8"))
	tip.add_theme_font_size_override("font_size", _px(10))
	root.add_child(tip)

	# 5. Piece Palette
	_piece_list = VBoxContainer.new()
	_piece_list.add_theme_constant_override("separation", _px(4))
	root.add_child(_piece_list)

	# 6. Connectivity Status
	var stat_p := PanelContainer.new()
	stat_p.add_theme_stylebox_override("panel", ToolTheme.box(Color("141c27"), _px(5), Vector4(_px(8), _px(5), _px(8), _px(5)), 1, Color("29384d")))
	root.add_child(stat_p)
	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", _px(11))
	stat_p.add_child(_status_lbl)


func set_board(b: BoardScript) -> void:
	board = b
	held_piece_id = ""
	refresh()


func refresh() -> void:
	var valid := is_instance_valid(board) and board.is_inside_tree()
	_empty_box.visible = not valid
	_main_scroll.visible = valid
	if not valid:
		return

	_title_lbl.text = "%s (%d×%d 中心枢纽盘)" % [board.name, board.grid_width, board.grid_height]
	_held_bar.visible = held_piece_id != ""
	if held_piece_id != "":
		_held_lbl.text = "手持：%s (%d°)" % [held_piece_id, held_rot]

	for c in _piece_list.get_children():
		c.queue_free()
	for p in board.get_pieces():
		var row := PieceRow.new()
		row.setup(p, held_piece_id == p.piece_id, board.inspect_unplaced_id == p.piece_id, self, _px)
		_piece_list.add_child(row)

	var ev: Dictionary = board.last_eval
	if ev.is_empty():
		ev = board.apply_board_state()
	var exit_ok := bool(ev.get("exit_reachable", false))
	var tags: Array = ev.get("reached_tags", ["HB"])
	_status_lbl.text = "连通状态：EXIT %s | 已放 %d/%d 块\n可达区域：%s" % [
		"已连通 ✓" if exit_ok else "未连通",
		int(ev.get("placed_count", 0)),
		int(ev.get("total_pieces", 0)),
		", ".join(tags),
	]
	_canvas.queue_redraw()


func _commit_layout(action_name: String, new_layout: Dictionary) -> void:
	if not is_instance_valid(board):
		return
	var old_layout: Dictionary = board.capture_layout()
	if plugin != null:
		var ur := plugin.get_undo_redo()
		ur.create_action(action_name, UndoRedo.MERGE_DISABLE, board)
		ur.add_do_method(self, "_apply_undoable", board, new_layout)
		ur.add_undo_method(self, "_apply_undoable", board, old_layout)
		ur.commit_action()
	else:
		_apply_undoable(board, new_layout)


func _apply_undoable(target_board: BoardScript, layout: Dictionary) -> void:
	if not is_instance_valid(target_board):
		return
	target_board.restore_layout(layout)
	refresh()


func toggle_hold_piece(pid: String) -> void:
	if held_piece_id == pid:
		held_piece_id = ""
	else:
		held_piece_id = pid
		var p: PieceScript = board.get_piece(pid) if is_instance_valid(board) else null
		held_rot = p.grid_rot if is_instance_valid(p) else 0
	refresh()


func on_grid_left_click(cell: Vector2i) -> void:
	if not is_instance_valid(board):
		return
	if held_piece_id != "":
		var p := board.get_piece(held_piece_id)
		if is_instance_valid(p) and board.can_place_piece(p, cell, held_rot):
			place_piece_at(held_piece_id, cell, held_rot)
			held_piece_id = ""
			refresh()
	else:
		var hit := board.get_piece_at_cell(cell)
		if is_instance_valid(hit):
			held_piece_id = hit.piece_id
			held_rot = hit.grid_rot
			refresh()


func on_grid_right_click(cell: Vector2i) -> void:
	if not is_instance_valid(board):
		return
	if held_piece_id != "":
		held_rot = (held_rot + 90) % 360
		refresh()
	else:
		var hit := board.get_piece_at_cell(cell)
		if is_instance_valid(hit):
			rotate_piece_in_place(hit.piece_id)


func place_piece_at(pid: String, cell: Vector2i, rot_deg: int) -> bool:
	if not is_instance_valid(board):
		return false
	var p := board.get_piece(pid)
	if not is_instance_valid(p) or not board.can_place_piece(p, cell, rot_deg):
		return false
	var next := board.capture_layout()
	next[pid] = {"placed": true, "grid_pos": cell, "grid_rot": posmod(rot_deg, 360)}
	_commit_layout("放置拼图 %s → (%d,%d) %d°" % [pid, cell.x, cell.y, rot_deg], next)
	return true


func rotate_piece_in_place(pid: String) -> bool:
	if not is_instance_valid(board):
		return false
	var p := board.get_piece(pid)
	if not is_instance_valid(p) or not p.placed:
		return false
	var next_rot := (p.grid_rot + 90) % 360
	if not board.can_place_piece(p, p.grid_pos, next_rot):
		return false
	var next := board.capture_layout()
	next[pid] = {"placed": true, "grid_pos": p.grid_pos, "grid_rot": next_rot}
	_commit_layout("旋转拼图 %s → %d°" % [pid, next_rot], next)
	return true


func remove_piece(pid: String) -> void:
	if not is_instance_valid(board):
		return
	var next := board.capture_layout()
	next[pid] = {"placed": false, "grid_pos": Vector2i.ZERO, "grid_rot": 0}
	if held_piece_id == pid:
		held_piece_id = ""
	_commit_layout("卸下并隐藏拼图 %s" % pid, next)


func apply_preset(preset_key: String) -> void:
	if not is_instance_valid(board):
		return
	var next := board.capture_layout()
	for pid in next:
		next[pid] = {"placed": false, "grid_pos": Vector2i.ZERO, "grid_rot": 0}
	if preset_key == "initial":
		# HB (E) -> T_Hall -> EastArchive
		if next.has("T_Hall"):
			next["T_Hall"] = {"placed": true, "grid_pos": Vector2i(7, 3), "grid_rot": 90}
	elif preset_key == "midgame":
		# Reaches EastArchive, SouthVault, WestWorkshop (4 pieces, 15 cells)
		if next.has("T_Hall"):
			next["T_Hall"] = {"placed": true, "grid_pos": Vector2i(7, 3), "grid_rot": 90}
		if next.has("I_Corr"):
			next["I_Corr"] = {"placed": true, "grid_pos": Vector2i(3, 6), "grid_rot": 0}
		if next.has("L_Gal"):
			next["L_Gal"] = {"placed": true, "grid_pos": Vector2i(1, 7), "grid_rot": 0}
		if next.has("Z_Bridge"):
			next["Z_Bridge"] = {"placed": true, "grid_pos": Vector2i(2, 4), "grid_rot": 90}
	elif preset_key == "full_complex" or preset_key == "solved":
		# All 6 pieces (27 cells): reaches EXIT + EastArchive + SouthVault + WestWorkshop!
		if next.has("T_Hall"):
			next["T_Hall"] = {"placed": true, "grid_pos": Vector2i(7, 3), "grid_rot": 90}
		if next.has("I_Corr"):
			next["I_Corr"] = {"placed": true, "grid_pos": Vector2i(3, 6), "grid_rot": 0}
		if next.has("L_Gal"):
			next["L_Gal"] = {"placed": true, "grid_pos": Vector2i(1, 7), "grid_rot": 0}
		if next.has("Z_Bridge"):
			next["Z_Bridge"] = {"placed": true, "grid_pos": Vector2i(2, 4), "grid_rot": 90}
		if next.has("Comp_Court"):
			next["Comp_Court"] = {"placed": true, "grid_pos": Vector2i(0, 4), "grid_rot": 270}
		if next.has("Comp_Cross"):
			next["Comp_Cross"] = {"placed": true, "grid_pos": Vector2i(2, 0), "grid_rot": 0}
	held_piece_id = ""
	_commit_layout("应用地形拼图预设：%s" % preset_key, next)


func toggle_inspect_unplaced(pid: String) -> void:
	if not is_instance_valid(board):
		return
	board.inspect_unplaced_id = "" if board.inspect_unplaced_id == pid else pid
	board.apply_board_state()
	refresh()
	if board.inspect_unplaced_id != "":
		select_piece(pid)


func select_piece(pid: String) -> void:
	if not is_instance_valid(board):
		return
	var p := board.get_piece(pid)
	if is_instance_valid(p):
		_select_node(p)


func _select_node(n: Node) -> void:
	var sel := EditorInterface.get_selection()
	sel.clear()
	sel.add_node(n)
	EditorInterface.edit_node(n)
