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

const ROOM_ZH := {
	"EastArchive": "东档案",
	"SouthVault": "南库房",
	"WestWorkshop": "西工坊",
}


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


class RuntimeBoardCanvas extends Control:
	var level_ref: Node
	var hover_cell := Vector2i(-1, -1)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _cell_px() -> float:
		if level_ref == null or not is_instance_valid(level_ref.board):
			return 32.0
		var b: RoomPuzzleBoard = level_ref.board
		return floorf(minf(size.x / float(maxi(b.grid_width, 1)), size.y / float(maxi(b.grid_height, 1))))

	func _grid_origin() -> Vector2:
		if level_ref == null or not is_instance_valid(level_ref.board):
			return Vector2.ZERO
		var b: RoomPuzzleBoard = level_ref.board
		var cp := _cell_px()
		return Vector2((size.x - float(b.grid_width) * cp) * 0.5, (size.y - float(b.grid_height) * cp) * 0.5)

	func _pos_to_cell(local_pos: Vector2) -> Vector2i:
		if level_ref == null or not is_instance_valid(level_ref.board):
			return Vector2i(-1, -1)
		var b: RoomPuzzleBoard = level_ref.board
		var cp := _cell_px()
		var o := _grid_origin()
		var gx := int(floorf((local_pos.x - o.x) / cp))
		var gz := int(floorf((local_pos.y - o.y) / cp))
		if gx >= 0 and gx < b.grid_width and gz >= 0 and gz < b.grid_height:
			return Vector2i(gx, gz)
		return Vector2i(-1, -1)

	func _gui_input(event: InputEvent) -> void:
		if level_ref == null or not is_instance_valid(level_ref.board):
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
				level_ref._on_board_grid_left_click(c)
				accept_event()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				level_ref._on_board_grid_right_click(c)
				accept_event()

	func _centroid(arr: Array[Vector2i], o: Vector2, cp: float) -> Vector2:
		var s := Vector2.ZERO
		for c in arr:
			s += Vector2(o.x + (float(c.x) + 0.5) * cp, o.y + (float(c.y) + 0.5) * cp)
		return s / float(maxi(arr.size(), 1))

	func _draw() -> void:
		if level_ref == null or not is_instance_valid(level_ref.board):
			return
		var b: RoomPuzzleBoard = level_ref.board
		var cp := _cell_px()
		var o := _grid_origin()
		var font := ThemeDB.fallback_font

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
			draw_string(font, _centroid(b.hub_cells, o, cp) + Vector2(-28, 4), "HB 拼图室", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("e2e8f0"))
		if not b.exit_cells.is_empty():
			draw_string(font, _centroid(b.exit_cells, o, cp) + Vector2(-14, 4), "EXIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("6ee7b7"))
		for lname in b.landmark_rooms:
			var arr: Array[Vector2i] = []
			for c in b.landmark_rooms[lname]:
				arr.append(Vector2i(c))
			if not arr.is_empty():
				draw_string(font, _centroid(arr, o, cp) + Vector2(-16, 4), ROOM_ZH.get(str(lname), str(lname)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("fde68a"))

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
			draw_string(font, _centroid(wcells, o, cp) + Vector2(-18, 4), p.piece_id, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)

		var held_id: String = level_ref._held_piece_id
		if held_id != "" and hover_cell.x >= 0:
			var hp: RoomPuzzlePiece = b.get_piece(held_id)
			if is_instance_valid(hp):
				var rot: int = level_ref._held_rot
				var ok := b.can_place_piece(hp, hover_cell, rot)
				var gc := Color("22c55e", 0.50) if ok else Color("ef4444", 0.52)
				var gec := Color("86efac") if ok else Color("fca5a5")
				for wc in hp.get_world_cells(hover_cell, rot):
					if b.is_in_bounds(wc):
						var r := Rect2(o.x + float(wc.x) * cp + 1.5, o.y + float(wc.y) * cp + 1.5, cp - 3.0, cp - 3.0)
						draw_rect(r, gc, true)
						draw_rect(r, gec, false, 2.0)


var root: Node3D
var board: RoomPuzzleBoard
var player: ShoulderPlayer3D
var world_env: WorldEnvironment

var board_mode_active := false
var _locked_player_pos := Vector3.ZERO
var unlocked_pieces: Array[String] = []
var victory := false
var shift_count := 0

var _held_piece_id := ""
var _held_rot := 0

var _hud_panel: PanelContainer
var _hud_label: Label
var _board_modal: PanelContainer
var _board_canvas: RuntimeBoardCanvas
var _board_piece_list: VBoxContainer
var _board_held_lbl: Label
var _board_status_lbl: Label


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
	_build_board_modal()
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


func _make_box_style(bg: Color, border := Color("2b3a4f"), radius := 8, margin_h := 12, margin_v := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	return sb


func _build_board_modal() -> void:
	_board_modal = PanelContainer.new()
	_board_modal.name = "RuntimePuzzleBoardModal"
	_board_modal.visible = false
	_board_modal.set_anchors_preset(Control.PRESET_CENTER)
	_board_modal.custom_minimum_size = Vector2(760, 470)
	_board_modal.offset_left = -380
	_board_modal.offset_top = -235
	_board_modal.offset_right = 380
	_board_modal.offset_bottom = 235
	_board_modal.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.08, 0.12, 0.94), Color("38bdf8", 0.55), 10, 16, 14))

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_board_modal.add_child(outer)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	outer.add_child(head)

	var title := Label.new()
	title.text = "中心地形拼图台 · 9×9 房间拼装"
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
	rot_btn.pressed.connect(func():
		if _held_piece_id != "":
			_held_rot = (_held_rot + 90) % 360
			_refresh_board_modal())
	head.add_child(rot_btn)

	var close_btn := Button.new()
	close_btn.text = "完成退出 (Esc)"
	close_btn.pressed.connect(func(): _set_board_mode(false))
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
	_board_canvas.level_ref = self
	_board_canvas.custom_minimum_size = Vector2(324, 324)
	grid_panel.add_child(_board_canvas)

	var tip := Label.new()
	tip.text = "蓝边=HB东/南入口 · 左键拿起/放置 · 右键或 R 旋转 90°"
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

	if is_instance_valid(ui_layer):
		ui_layer.add_child(_board_modal)


func _refresh_board_modal() -> void:
	if not is_instance_valid(_board_modal):
		return
	_board_modal.visible = board_mode_active
	if not board_mode_active or not is_instance_valid(board):
		return

	_board_held_lbl.text = ("手持: %s (%d°)" % [_held_piece_id, _held_rot]) if _held_piece_id != "" else "未手持拼图"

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
		thumb.setup(p.cells, p.piece_color if unlocked else Color("475569"), 26)
		hb.add_child(thumb)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 1)
		hb.add_child(vb)

		var t_lbl := Label.new()
		t_lbl.text = "%s (%d格)" % [p.display_name, p.cells.size()] if unlocked else "未解锁蓝图 (%d格)" % p.cells.size()
		t_lbl.add_theme_font_size_override("font_size", 12)
		t_lbl.add_theme_color_override("font_color", Color.WHITE if unlocked else Color("64748b"))
		vb.add_child(t_lbl)

		var s_lbl := Label.new()
		if not unlocked:
			s_lbl.text = "探索 %s 拾取蓝图后解锁" % str(ROOM_ZH.get(p.discovery_room, p.discovery_room))
			s_lbl.add_theme_color_override("font_color", Color("f59e0b", 0.85))
		elif is_held:
			s_lbl.text = "手持中（点击左侧网格放置）"
			s_lbl.add_theme_color_override("font_color", Color("86efac"))
		elif p.placed:
			s_lbl.text = "已放置 (%d,%d) · %d°" % [p.grid_pos.x, p.grid_pos.y, p.grid_rot]
			s_lbl.add_theme_color_override("font_color", Color("93c5fd"))
		else:
			s_lbl.text = "已收集 · 待放置"
			s_lbl.add_theme_color_override("font_color", Color("94a3b8"))
		s_lbl.add_theme_font_size_override("font_size", 10)
		vb.add_child(s_lbl)

		if unlocked:
			var pick_btn := Button.new()
			pick_btn.text = "取消" if is_held else ("移动" if p.placed else "放置")
			var pid := p.piece_id
			var prot := p.grid_rot
			pick_btn.pressed.connect(func():
				if _held_piece_id == pid:
					_held_piece_id = ""
				else:
					_held_piece_id = pid
					_held_rot = prot
				_refresh_board_modal())
			hb.add_child(pick_btn)

			if p.placed:
				var rbtn := Button.new()
				rbtn.text = "↻"
				rbtn.pressed.connect(func():
					rotate_piece_in_place_runtime(pid)
					_refresh_board_modal())
				hb.add_child(rbtn)

				var rem_btn := Button.new()
				rem_btn.text = "×"
				rem_btn.pressed.connect(func():
					if _held_piece_id == pid:
						_held_piece_id = ""
					remove_piece_runtime(pid)
					_refresh_board_modal())
				hb.add_child(rem_btn)

	var ev: Dictionary = board.last_eval
	var exit_ok := bool(ev.get("exit_reachable", false))
	var tags: Array = ev.get("reached_tags", ["HB"])
	_board_status_lbl.text = "连通状态：EXIT %s | 已放 %d/%d 块\n可达：%s" % [
		"已连通 ✓" if exit_ok else "未连通",
		int(ev.get("placed_count", 0)),
		int(ev.get("total_pieces", 6)),
		", ".join(tags),
	]
	_board_canvas.queue_redraw()


func _on_board_grid_left_click(cell: Vector2i) -> void:
	if not board_mode_active or not is_instance_valid(board):
		return
	if _held_piece_id != "":
		if try_move_piece_runtime(_held_piece_id, cell, _held_rot):
			_held_piece_id = ""
			_refresh_board_modal()
	else:
		var hit := board.get_piece_at_cell(cell)
		if is_instance_valid(hit) and is_piece_unlocked(hit.piece_id):
			_held_piece_id = hit.piece_id
			_held_rot = hit.grid_rot
			_refresh_board_modal()


func _on_board_grid_right_click(cell: Vector2i) -> void:
	if not board_mode_active or not is_instance_valid(board):
		return
	if _held_piece_id != "":
		_held_rot = (_held_rot + 90) % 360
		_refresh_board_modal()
	else:
		var hit := board.get_piece_at_cell(cell)
		if is_instance_valid(hit) and is_piece_unlocked(hit.piece_id):
			rotate_piece_in_place_runtime(hit.piece_id)
			_refresh_board_modal()


func _set_board_mode(active: bool) -> void:
	if active and not is_player_in_puzzle_room():
		return
	board_mode_active = active
	if active:
		if is_instance_valid(player):
			_locked_player_pos = player.global_position
			player.controls = false
		if DisplayServer.get_name().to_lower() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_held_piece_id = ""
		if is_instance_valid(player):
			player.controls = true
		if DisplayServer.get_name().to_lower() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_hud()
	_refresh_board_modal()


func _unhandled_input(event: InputEvent) -> void:
	if not board_mode_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_ESCAPE:
			_set_board_mode(false)
			get_viewport().set_input_as_handled()
		elif k == KEY_R and _held_piece_id != "":
			_held_rot = (_held_rot + 90) % 360
			_refresh_board_modal()
			get_viewport().set_input_as_handled()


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
	if not is_instance_valid(board) or not is_player_in_puzzle_room() or not board_mode_active:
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
	_update_hud()
	_refresh_board_modal()
	return true


func _on_level_action(action_id: String, _ctx: Dictionary = {}) -> void:
	if action_id == "toggle_board_mode":
		_set_board_mode(not board_mode_active)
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
				var it := pickup.get_node_or_null("Interactable")
				if is_instance_valid(it):
					it.set("enabled", false)
		if is_instance_valid(runtime):
			runtime.refresh_interactions()
		_update_hud()


func _on_interaction_triggered(action_id: String, data: Dictionary = {}) -> void:
	_on_level_action(action_id, data)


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
