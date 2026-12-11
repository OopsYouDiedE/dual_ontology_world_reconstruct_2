extends AcademyLevelBase
class_name RoomPuzzleHubLevel
## Level 2 Runtime Controller — Procedural Roguelike Room Foundation Template (9×9 Center-Hub).
## Core Gameplay Invariants:
##   1. Anti-Softlock: The player can ONLY move terrain pieces while standing inside Center Survey Hall (HB)
##      with movement locked in place during Board Shift Mode.
##   2. Pure Chinese UI: Every HUD label, interaction prompt, and board tile displays `piece.get_display_name()`.
##   3. Live Causal Feedback & Preview: Displays `last_eval` (walk/power/light-bridge/exit status) and calls
##      `board.preview_piece_placement(...)` while hovering or rotating a held room piece.
##   4. Dual Mode: `@export var roguelike_seed: int = 0` runs `level2_fixed` when 0, or a deterministic
##      procedural `roguelike` run when non-zero.
##   5. Read-Only Inventory & Anti-Item-Loss: Uses `has_method("add_item")` defensively (never mutating
##      `framework/inventory/*`) and recovers uncollected items to `HubRecoveryTray` when a room is withdrawn.

const LocalEnvVol := preload("res://framework/rendering/LocalEnvironmentVolume3D.gd")
const RoomPuzzleBoard := preload("res://world/structure/RoomPuzzleBoard3D.gd")
const RoomPuzzlePiece := preload("res://world/structure/RoomPuzzlePiece3D.gd")
const RoomSpecScript := preload("res://world/structure/rogue/RoomSpec.gd")
const RogueGenScript := preload("res://world/structure/rogue/RogueRoomGenerator.gd")
const RoomBuilderScript := preload("res://world/structure/rogue/ProceduralRoomBuilder3D.gd")
const SolverScript := preload("res://world/structure/rogue/BoardNetworkSolver.gd")
const TarExclusionVolumeScript := preload("res://gameplay/tar_cycle/TarExclusionVolume.gd")
const Level2NarratorScript := preload("res://levels/whitebox/1-2/Level2NarratorController.gd")
const TarAudioDirectorScript := preload("res://framework/audio/TarAudioDirector.gd")

const LEVEL2_FIXED_SEED := 202602
const SLOT_INVENTORY_SCRIPT_PATH := "res://framework/inventory/SlotInventory.gd"
const INVENTORY_HUD_SCRIPT_PATH := "res://framework/inventory/InventoryHud.gd"
const CARRYOVER_INV_PATH := "user://whitebox_campaign_carryover_inv.json"
const TAR_DAMP_WARNING_DELAY_S := 60.0

const LANDMARK_ACTION_TO_ROOM := {
	"discover_east": {"room": "EastArchive", "node": "FixedRooms/BlueprintPickup_East"},
	"discover_south": {"room": "SouthVault", "node": "FixedRooms/BlueprintPickup_South"},
	"discover_west": {"room": "WestWorkshop", "node": "FixedRooms/BlueprintPickup_West"},
}

const ROOM_ZH := {
	"HB": "中心测绘厅",
	"EXIT": "终局测绘塔",
	"EastArchive": "东档案室",
	"SouthVault": "南库房",
	"WestWorkshop": "西工坊",
}

const PICKUP_ITEM_DEFS := {
	"pickup_copper_fuse": {
		"id": "copper_fuse",
		"name": "铜质保险丝",
		"grid_size": Vector2i(1, 1),
		"category": "key_item",
		"node": "FixedRooms/ItemPickup_CopperFuse",
	},
	"pickup_brass_handwheel": {
		"id": "brass_handwheel",
		"name": "黄铜手轮",
		"grid_size": Vector2i(1, 1),
		"category": "key_item",
		"node": "FixedRooms/ItemPickup_BrassHandwheel",
	},
}

const SPEC_ITEM_NAMES := {
	"copper_fuse": "铜质保险丝",
	"brass_handwheel": "黄铜手轮",
	"aqueduct_blueprint": "蓄水廊测绘蓝图",
}

## 0 = 第二关固定精品样板关 (level2_fixed, seed=202602); 非 0 = 按种子运行随机肉鸽模式 (roguelike)
@export var roguelike_seed: int = 0
@export var auto_transition_to_next_level: bool = true
@export var next_level_scene_path: String = "res://levels/whitebox/1-3/1-3.tscn"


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
				level_ref._update_hover_preview(hover_cell)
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
			draw_string(font, _centroid(b.hub_cells, o, cp) + Vector2(-28, 4), "中心测绘厅", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("e2e8f0"))
		if not b.exit_cells.is_empty():
			draw_string(font, _centroid(b.exit_cells, o, cp) + Vector2(-24, 4), "终局塔+2", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("6ee7b7"))
		for lname in b.landmark_rooms:
			var arr: Array[Vector2i] = []
			for c in b.landmark_rooms[lname]:
				arr.append(Vector2i(c))
			if not arr.is_empty():
				draw_string(font, _centroid(arr, o, cp) + Vector2(-18, 4), ROOM_ZH.get(str(lname), str(lname)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("fde68a"))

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
			# Strictly use pure Chinese display name (never piece_id)
			var dname := p.get_display_name()
			draw_string(font, _centroid(wcells, o, cp) + Vector2(-22, 4), dname, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)

		# Draw active or preview light beams on the 2D board
		var active_eval: Dictionary = level_ref._preview_eval if not (level_ref._preview_eval as Dictionary).is_empty() else b.last_eval
		var light_segs: Array = active_eval.get("light_segments", [])
		for seg_raw in light_segs:
			if not (seg_raw is Dictionary):
				continue
			var seg := seg_raw as Dictionary
			var fv: Vector3i = seg.get("from", Vector3i.ZERO)
			var tv: Vector3i = seg.get("to", Vector3i.ZERO)
			var p0 := Vector2(o.x + (float(fv.x) + 0.5) * cp, o.y + (float(fv.z) + 0.5) * cp)
			var p1 := Vector2(o.x + (float(tv.x) + 0.5) * cp, o.y + (float(tv.z) + 0.5) * cp)
			draw_line(p0, p1, Color("fde047", 0.78), 2.5)

		# Draw cyan-blue water pipe lines and watered node indicators from solver evaluation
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
			var wwidth := 3.4 if w_active else 2.2
			draw_line(c0, e0, wcol, wwidth)
			# Water flow direction chevron arrow along seam midpoint
			var mid := (c0 + e0) * 0.5
			var fdir := (e0 - c0).normalized()
			if fdir.length() > 0.1:
				var perp := Vector2(-fdir.y, fdir.x)
				var tip := mid + fdir * 4.0
				draw_line(tip, tip - fdir * 5.0 + perp * 3.5, Color("a5f3fc", 0.95) if w_active else wcol, 1.8)
				draw_line(tip, tip - fdir * 5.0 - perp * 3.5, Color("a5f3fc", 0.95) if w_active else wcol, 1.8)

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
			var wpt := Vector2(o.x + (float(cell2d.x) + 0.5) * cp, o.y + (float(cell2d.y) + 0.5) * cp)
			draw_circle(wpt, 3.8, Color("38bdf8", 0.92))

		# Draw prominent green (open) / red (closed) valve knob icons on fixed water nodes (HB / SouthVault) & placed valve rooms
		for fixed_v in [Vector2i(4, 4), Vector2i(4, 8)]:
			var fvc := Vector2(o.x + (float(fixed_v.x) + 0.78) * cp, o.y + (float(fixed_v.y) + 0.24) * cp)
			var f_open := watered_2d_seen.has(fixed_v)
			var fvcol := Color("22c55e") if f_open else Color("ef4444")
			var fvr := clampf(cp * 0.19, 5.5, 8.5)
			draw_circle(fvc, fvr + 1.8, Color(0.04, 0.06, 0.10, 0.95))
			draw_circle(fvc, fvr, fvcol)
			draw_line(fvc + Vector2(-fvr * 0.75, 0.0), fvc + Vector2(fvr * 0.75, 0.0), Color.WHITE, 1.5)
			draw_line(fvc + Vector2(0.0, -fvr * 0.75), fvc + Vector2(0.0, fvr * 0.75), Color.WHITE, 1.5)

		for p in b.get_pieces():
			if not p.placed or p.room_spec == null:
				continue
			var v_open := bool(p.switches.get("valve_open", false))
			for prop_raw in p.room_spec.props:
				if not (prop_raw is Dictionary):
					continue
				var pd := prop_raw as Dictionary
				var pkind := str(pd.get("kind", "")).strip_edges().to_lower()
				if pkind != "brass_handwheel" and pkind != "cast_iron_valve":
					continue
				var lx := int(pd.get("lx", 0))
				var lz := int(pd.get("lz", 0))
				if pd.has("cell"):
					var cv: Variant = pd["cell"]
					if cv is Vector3i:
						lx = (cv as Vector3i).x; lz = (cv as Vector3i).z
					elif cv is Vector2i:
						lx = (cv as Vector2i).x; lz = (cv as Vector2i).y
					elif cv is Array and (cv as Array).size() >= 3:
						lx = int((cv as Array)[0]); lz = int((cv as Array)[2])
				var wcell := p.grid_pos + RoomPuzzlePiece.rotate_cell(Vector2i(lx, lz), p.grid_rot)
				var vc := Vector2(o.x + (float(wcell.x) + 0.5) * cp, o.y + (float(wcell.y) + 0.5) * cp)
				var vcol := Color("22c55e") if v_open else Color("ef4444")
				var vr := clampf(cp * 0.25, 6.5, 10.0)
				draw_circle(vc, vr + 2.0, Color(0.04, 0.06, 0.10, 0.96))
				draw_circle(vc, vr, vcol)
				draw_arc(vc, vr, 0.0, TAU, 18, Color.WHITE, 1.4)
				draw_line(vc + Vector2(-vr * 0.75, 0.0), vc + Vector2(vr * 0.75, 0.0), Color.WHITE, 1.8)
				draw_line(vc + Vector2(0.0, -vr * 0.75), vc + Vector2(0.0, vr * 0.75), Color.WHITE, 1.8)
				draw_circle(vc, 2.2, Color(0.08, 0.10, 0.14))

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

var _run_data: Dictionary = {}
var _landmark_unlocks: Dictionary = {}
var _inventory: Node = null
var _collected_items: Dictionary = {}
var _recovered_tray_items: Array[Dictionary] = []

var board_mode_active := false
var _locked_player_pos := Vector3.ZERO
var unlocked_pieces: Array[String] = []
var victory := false
var shift_count := 0

var _held_piece_id := ""
var _held_rot := 0
var _preview_eval: Dictionary = {}
var _preview_cell := Vector2i(-1, -1)
var _toast_text := ""
var _toast_timer := 0.0

var _hud_panel: PanelContainer
var _hud_label: Label
var _board_backdrop: ColorRect
var _board_modal: PanelContainer
var _board_canvas: RuntimeBoardCanvas
var _board_piece_list: VBoxContainer
var _board_held_lbl: Label
var _board_status_lbl: Label
var _board_preview_lbl: Label
var _fade_rect: ColorRect
var _modal_guard_pushed := false
var _fixed_pipe_idle_mat: StandardMaterial3D = null
var _fixed_pipe_flow_mat: Material = null

var _narrator: Level2NarratorController = null
var _inventory_hud: CanvasLayer = null
var _tar_audio: Node = null
var _ambient_player: AudioStreamPlayer = null
var _bridge_hum_player: AudioStreamPlayer = null
var _footstep_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null
var _sfx_step_stone: AudioStreamWAV = null
var _sfx_step_bridge: AudioStreamWAV = null
var _sfx_puzzle_click: AudioStreamWAV = null
var _sfx_valve_turn: AudioStreamWAV = null
var _sfx_bridge_activate: AudioStreamWAV = null
var _sfx_exit_chime: AudioStreamWAV = null
var _footstep_count: int = 0
var _victory_banner: PanelContainer = null
var _setup_complete := false
var _level_elapsed_sec := 0.0
var _tar_damp_warning_fired := false
var _light_bridge_narrator_fired := false
var _light_bridge_ready := false
var _was_in_hub := true
var _transitioning_to_next := false


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_room_puzzle_hub",
		"title": "第二关：中心测绘厅立体拼图",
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
	var hall_y := board.grid_to_world(Vector2i(4, 4)).y
	if absf(p.y - hall_y) >= 2.6:
		return false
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
	_sync_landmark_pickups_with_unlocked()
	_update_hud()
	return true


func get_blind_hud_state() -> Dictionary:
	var ev: Dictionary = board.last_eval if is_instance_valid(board) else {}
	var ec: Dictionary = ev.get("exit_conditions", {})
	var unlocked_names: Array[String] = []
	if is_instance_valid(board):
		for pid in unlocked_pieces:
			var p := board.get_piece(pid)
			unlocked_names.append(p.get_display_name() if is_instance_valid(p) else pid)
	return {
		"level_id": "test_room_puzzle_hub",
		"mode": "roguelike" if roguelike_seed != 0 else "level2_fixed",
		"roguelike_seed": roguelike_seed,
		"in_puzzle_room": is_player_in_puzzle_room(),
		"board_mode_active": board_mode_active,
		"unlocked_pieces": unlocked_pieces.duplicate(),
		"unlocked_names": unlocked_names,
		"unlocked_count": unlocked_pieces.size(),
		"exit_reachable": bool(ev.get("exit_reachable", false)),
		"walk_pass": bool(ec.get("walk_pass", false)),
		"power_pass": bool(ec.get("power_pass", false)),
		"light_solid_pass": bool(ec.get("light_solid_pass", false)),
		"placed_count": int(ev.get("placed_count", 0)),
		"shift_count": shift_count,
		"collected_items": _collected_items.keys(),
		"recovered_tray_count": _recovered_tray_items.size(),
		"victory": victory,
	}


func _on_level_ready() -> void:
	set_meta("disable_whitebox_studio_lights", true)
	set_meta("initial_tar_elapsed_sec", 600.0)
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

	_init_readonly_inventory()
	_restore_carryover_inventory()
	_mount_inventory_hud()

	if is_instance_valid(board):
		if not board.board_state_changed.is_connected(_on_board_state_changed):
			board.board_state_changed.connect(_on_board_state_changed)
		if roguelike_seed != 0:
			_apply_roguelike_run(roguelike_seed)
		else:
			_run_data = RogueGenScript.generate_run(LEVEL2_FIXED_SEED, &"level2_fixed")
			_landmark_unlocks = (_run_data.get("landmark_unlocks", {}) as Dictionary).duplicate(true)
			board.use_rogue_solver = true
			if board.fixed_voxels.is_empty():
				board.configure_from_run_data(_run_data)

	unlocked_pieces.clear()
	if is_instance_valid(board):
		for p in board.get_pieces():
			if p.spec_id == &"Comp_VirtualBridgeHall" or p.piece_id == "Comp_VirtualBridgeHall":
				p.display_name = "虚空光桥厅"
			if p.unlocked_at_start and not unlocked_pieces.has(p.piece_id):
				unlocked_pieces.append(p.piece_id)

	_spawn_arrival_doorway()
	_mount_hub_tar_exclusion()
	_init_narrator()
	_start_ambient_soundbed()
	_init_sfx_bank()
	_mount_tar_audio_director()
	if is_instance_valid(player) and player.has_signal("footstep"):
		if not player.is_connected("footstep", _on_player_footstep):
			player.connect("footstep", _on_player_footstep)

	_build_hud()
	_build_board_modal()
	_build_fade_overlay()
	_attach_valve_interactables()
	_sync_landmark_pickups_with_unlocked()
	WhiteboxRender.apply_to_scene(root)
	_soften_skylight_beams(root)
	if is_instance_valid(runtime) and is_instance_valid(runtime.interactions):
		runtime.interactions.add_scan_root(root)
	if is_instance_valid(board):
		board.apply_board_state()
	if is_instance_valid(player) and is_instance_valid(board):
		player.spawn_at(board.grid_to_world(Vector2i(4, 4)) + Vector3(0.0, 0.04, 1.4), 0.0)
	_setup_complete = true
	_trigger_narrator_beat(&"l2_01_arrival", 1.2)
	_update_hud()


func _soften_skylight_beams(node: Node) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.name.contains("SkylightBeam"):
			var soft := StandardMaterial3D.new()
			soft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			soft.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			soft.albedo_color = Color(0.98, 0.86, 0.52, 0.045)
			soft.roughness = 0.30
			soft.cull_mode = BaseMaterial3D.CULL_DISABLED
			soft.emission_enabled = true
			soft.emission = Color(1.0, 0.86, 0.50)
			soft.emission_energy_multiplier = 0.22
			mi.material_override = soft
	for ch in node.get_children():
		_soften_skylight_beams(ch)


## Dynamically configures a deterministic procedural roguelike run when `roguelike_seed != 0`.
func _apply_roguelike_run(seed_val: int) -> void:
	if not is_instance_valid(board):
		return
	_run_data = RogueGenScript.generate_run(seed_val, &"roguelike")
	_landmark_unlocks = (_run_data.get("landmark_unlocks", {}) as Dictionary).duplicate(true)
	board.use_rogue_solver = true
	board.configure_from_run_data(_run_data)

	# Rebuild Pieces group dynamically from run_data["piece_pool"]
	var pieces_grp := board.get_node_or_null("Pieces") as Node3D
	if not is_instance_valid(pieces_grp):
		pieces_grp = Node3D.new()
		pieces_grp.name = "Pieces"
		board.add_child(pieces_grp)
	for ch in pieces_grp.get_children():
		pieces_grp.remove_child(ch)
		ch.queue_free()

	var starting_ids: Dictionary = {}
	for s_spec in _run_data.get("starting_hand", []):
		if s_spec is RoomSpecScript:
			starting_ids[(s_spec as RoomSpecScript).spec_id] = true

	var disc_by_spec: Dictionary = {}
	for lname in _landmark_unlocks.keys():
		for sid in _landmark_unlocks[lname]:
			disc_by_spec[StringName(sid)] = str(lname)

	var piece_by_spec: Dictionary = {}
	for raw_spec in _run_data.get("piece_pool", []):
		if not (raw_spec is RoomSpecScript):
			continue
		var spec := raw_spec as RoomSpecScript
		var p := RoomPuzzlePiece.new()
		var sid_str := str(spec.spec_id)
		p.name = "Piece_%s" % sid_str
		p.piece_id = sid_str
		p.spec_id = spec.spec_id
		p.room_spec = spec
		p.display_name = spec.display_name
		p.structure_type = str(spec.archetype)
		p.piece_color = spec.theme_color
		p.cells = spec.get_footprint_2d()
		p.unlocked_at_start = starting_ids.has(spec.spec_id)
		p.discovery_room = str(disc_by_spec.get(spec.spec_id, ""))
		p.placed = false
		pieces_grp.add_child(p)
		RoomBuilderScript.build_piece_geometry(p, spec)
		piece_by_spec[spec.spec_id] = p

	for sp_entry in _run_data.get("starting_placements", []):
		var sid: StringName = sp_entry["spec_id"]
		if piece_by_spec.has(sid):
			var p: RoomPuzzlePiece = piece_by_spec[sid]
			p.placed = true
			p.grid_pos = Vector2i(sp_entry["anchor"])
			p.grid_rot = posmod(int(sp_entry["rotation_steps"]) * 90, 360)
	_attach_valve_interactables()


func _init_readonly_inventory() -> void:
	if is_instance_valid(_inventory):
		return
	var existing := get_node_or_null("SlotInventory")
	if is_instance_valid(existing):
		_inventory = existing
		return
	if ResourceLoader.exists(SLOT_INVENTORY_SCRIPT_PATH):
		var sc: Variant = load(SLOT_INVENTORY_SCRIPT_PATH)
		if sc is Script:
			var inst: Variant = (sc as Script).new()
			if inst is Node:
				_inventory = inst as Node
				_inventory.name = "SlotInventory"
				add_child(_inventory)


func _mount_inventory_hud() -> void:
	if not is_instance_valid(_inventory):
		return
	var existing_hud := get_node_or_null("InventoryHud")
	if is_instance_valid(existing_hud) and existing_hud is CanvasLayer:
		_inventory_hud = existing_hud as CanvasLayer
	elif ResourceLoader.exists(INVENTORY_HUD_SCRIPT_PATH):
		var hud_res: Variant = load(INVENTORY_HUD_SCRIPT_PATH)
		if hud_res is Script and (hud_res as Script).can_instantiate():
			var hud_inst: Variant = (hud_res as Script).new()
			if hud_inst is CanvasLayer:
				_inventory_hud = hud_inst as CanvasLayer
				_inventory_hud.name = "InventoryHud"
				add_child(_inventory_hud)
	if is_instance_valid(_inventory_hud):
		if _inventory_hud.has_method("bind_inventory"):
			_inventory_hud.call("bind_inventory", _inventory)
		_inventory_hud.visible = true


func _mount_tar_audio_director() -> void:
	var existing := get_node_or_null("TarAudioDirector")
	if is_instance_valid(existing) and existing.get_script() == TarAudioDirectorScript:
		_tar_audio = existing
	else:
		_tar_audio = TarAudioDirectorScript.new()
		_tar_audio.name = "TarAudioDirector"
		add_child(_tar_audio)
	if is_instance_valid(_tar_audio) and is_instance_valid(player):
		_tar_audio.call("set_player", player)


func _safe_add_to_inventory(item: Dictionary) -> bool:
	var item_id := str(item.get("id", ""))
	if item_id != "":
		_collected_items[item_id] = item.duplicate(true)
	if not is_instance_valid(_inventory):
		_init_readonly_inventory()
	if is_instance_valid(_inventory) and _inventory.has_method("add_item"):
		var res: Variant = _inventory.call("add_item", item)
		if res is StringName:
			return res != &""
		if res is String:
			return not (res as String).is_empty()
		if res is bool:
			return bool(res)
	return true


func _parse_carryover_json(raw: String) -> Variant:
	var trimmed := raw.strip_edges()
	if trimmed.is_empty():
		return null
	var json_parser := JSON.new()
	if json_parser.parse(trimmed) == OK:
		return json_parser.data
	# Support InventoryPersistence 2-part header + payload format (line 1: schema_version/sha256).
	var nl := trimmed.find("\n")
	if nl >= 0:
		var body := trimmed.substr(nl + 1).strip_edges()
		if not body.is_empty() and json_parser.parse(body) == OK:
			return json_parser.data
	return null


func _restore_carryover_inventory() -> void:
	if not FileAccess.file_exists(CARRYOVER_INV_PATH):
		return
	if not is_instance_valid(_inventory):
		return
	var raw_text := FileAccess.get_file_as_string(CARRYOVER_INV_PATH)
	if raw_text.strip_edges().is_empty():
		return
	var parsed: Variant = _parse_carryover_json(raw_text)
	if parsed == null:
		return
	if parsed is Dictionary:
		var data := parsed as Dictionary
		if data.has("player_state") and data["player_state"] is Dictionary and _inventory.has_method("deserialize_state"):
			_inventory.call("deserialize_state", data["player_state"] as Dictionary)
		elif data.has("slot_inventory") and data["slot_inventory"] is Dictionary and _inventory.has_method("deserialize_state"):
			_inventory.call("deserialize_state", data["slot_inventory"] as Dictionary)
		elif data.has("inventory_state") and data["inventory_state"] is Dictionary and _inventory.has_method("deserialize_state"):
			_inventory.call("deserialize_state", data["inventory_state"] as Dictionary)
		elif (data.has("left_hand") or data.has("right_hand") or data.has("pocket")) and _inventory.has_method("deserialize_state"):
			_inventory.call("deserialize_state", data)
		elif data.has("items") and data["items"] is Array:
			for raw_item in (data["items"] as Array):
				if raw_item is Dictionary:
					_safe_add_to_inventory(_normalize_carryover_item(raw_item as Dictionary))
		if data.has("items") and data["items"] is Array:
			for raw_item in (data["items"] as Array):
				if raw_item is Dictionary:
					var item_d := _normalize_carryover_item(raw_item as Dictionary)
					var iid := str(item_d.get("id", "")).strip_edges()
					if not iid.is_empty():
						_collected_items[iid] = item_d
	elif parsed is Array:
		for raw_item in (parsed as Array):
			if raw_item is Dictionary:
				_safe_add_to_inventory(_normalize_carryover_item(raw_item as Dictionary))


func _normalize_carryover_item(raw: Dictionary) -> Dictionary:
	var out := raw.duplicate(true)
	var gs: Variant = out.get("grid_size", Vector2i(1, 1))
	if gs is Array and (gs as Array).size() >= 2:
		out["grid_size"] = Vector2i(int((gs as Array)[0]), int((gs as Array)[1]))
	elif gs is Dictionary and (gs as Dictionary).has("x") and (gs as Dictionary).has("y"):
		out["grid_size"] = Vector2i(int((gs as Dictionary)["x"]), int((gs as Dictionary)["y"]))
	elif not (gs is Vector2i):
		out["grid_size"] = Vector2i(1, 1)
	return out


func _to_json_safe_item(item: Dictionary) -> Dictionary:
	var out := item.duplicate(true)
	var gs: Variant = out.get("grid_size", Vector2i(1, 1))
	if gs is Vector2i:
		var v := gs as Vector2i
		out["grid_size"] = [v.x, v.y]
	return out


func _save_carryover_inventory() -> void:
	var payload: Dictionary = {
		"source_level": "1-2",
		"items": [],
	}
	if is_instance_valid(_inventory) and _inventory.has_method("serialize_state"):
		var inv_state: Variant = _inventory.call("serialize_state")
		if inv_state is Dictionary:
			payload["slot_inventory"] = inv_state
			for k in (inv_state as Dictionary).keys():
				if not payload.has(k):
					payload[k] = (inv_state as Dictionary)[k]
	var items_arr: Array = []
	for iid in _collected_items.keys():
		var entry: Variant = _collected_items[iid]
		if entry is Dictionary:
			items_arr.append(_to_json_safe_item(entry as Dictionary))
	payload["items"] = items_arr
	var f := FileAccess.open(CARRYOVER_INV_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()


func _spawn_arrival_doorway() -> void:
	if not is_instance_valid(root) or not is_instance_valid(board):
		return
	if root.get_node_or_null("ArrivalDoorway_From1_1") != null:
		return

	var hb_center := board.grid_to_world(Vector2i(4, 4))
	# Mounted against HB's solid South wall in cell (3,5), behind the player's spawn at (4,4)+(0,0,1.4)
	# while staying completely clear of the openable (4,5)S doorway and the WS corner pilaster.
	var door_root := Node3D.new()
	door_root.name = "ArrivalDoorway_From1_1"
	door_root.set_meta("whitebox_preserve", true)
	root.add_child(door_root)
	door_root.global_position = hb_center + Vector3(-1.95, 0.0, board.cell_size * 1.5 - 0.22)

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.22, 0.24, 0.28)
	frame_mat.roughness = 0.58
	frame_mat.metallic = 0.35

	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.30, 0.26, 0.22)
	leaf_mat.roughness = 0.68

	var handle_mat := StandardMaterial3D.new()
	handle_mat.albedo_color = Color(0.92, 0.82, 0.45)
	handle_mat.roughness = 0.35
	handle_mat.metallic = 0.72
	handle_mat.emission_enabled = true
	handle_mat.emission = Color(0.85, 0.72, 0.30)
	handle_mat.emission_energy_multiplier = 0.45

	var teal_mat := StandardMaterial3D.new()
	teal_mat.albedo_color = Color(0.28, 0.94, 0.82)
	teal_mat.roughness = 0.30
	teal_mat.emission_enabled = true
	teal_mat.emission = Color(0.22, 0.90, 0.78)
	teal_mat.emission_energy_multiplier = 2.0

	var crack_mat := StandardMaterial3D.new()
	crack_mat.albedo_color = Color(0.32, 0.96, 0.86)
	crack_mat.roughness = 0.25
	crack_mat.emission_enabled = true
	crack_mat.emission = Color(0.24, 0.92, 0.82)
	crack_mat.emission_energy_multiplier = 1.65

	_add_preserved_box(door_root, "ArrivalDoor_FrameTop", Vector3(0.0, 2.27, 0.0), Vector3(1.32, 0.10, 0.14), frame_mat)
	_add_preserved_box(door_root, "ArrivalDoor_FrameL", Vector3(-0.61, 1.11, 0.0), Vector3(0.10, 2.22, 0.14), frame_mat)
	_add_preserved_box(door_root, "ArrivalDoor_FrameR", Vector3(0.61, 1.11, 0.0), Vector3(0.10, 2.22, 0.14), frame_mat)
	_add_preserved_box(door_root, "ArrivalDoor_Leaf", Vector3(0.0, 1.11, 0.02), Vector3(1.08, 2.18, 0.08), leaf_mat)
	_add_preserved_box(door_root, "ArrivalDoor_Handle", Vector3(-0.39, 1.07, -0.05), Vector3(0.10, 0.18, 0.10), handle_mat)
	_add_preserved_box(door_root, "ArrivalDoor_Beacon", Vector3(0.0, 2.43, -0.02), Vector3(0.52, 0.14, 0.10), teal_mat)
	_add_preserved_box(door_root, "ArrivalDoor_CrackStrip", Vector3(0.548, 1.11, -0.025), Vector3(0.022, 2.16, 0.016), crack_mat)

	var crack_light := OmniLight3D.new()
	crack_light.name = "ArrivalDoor_CrackLight"
	crack_light.position = Vector3(0.32, 1.32, -0.34)
	crack_light.light_color = Color(0.24, 0.92, 0.82)
	crack_light.light_energy = 0.42
	crack_light.omni_range = 3.8
	crack_light.shadow_enabled = false
	door_root.add_child(crack_light)


func _add_preserved_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.set_meta("whitebox_preserve", true)
	parent.add_child(mi)
	return mi


func _mount_hub_tar_exclusion() -> void:
	if not is_instance_valid(root) or not is_instance_valid(board):
		return
	if root.get_node_or_null("HubTarExclusionVolume") != null:
		return
	var hb_center := board.grid_to_world(Vector2i(4, 4))
	var exclusion := TarExclusionVolumeScript.new()
	exclusion.name = "HubTarExclusionVolume"
	exclusion.is_primary_shelter = true
	exclusion.box_size = Vector3(board.cell_size * 3.0, 3.6, board.cell_size * 3.0)
	root.add_child(exclusion)
	exclusion.global_position = hb_center + Vector3(0.0, 1.8, 0.0)


func _init_narrator() -> void:
	if not is_instance_valid(_narrator):
		var existing := get_node_or_null("Level2NarratorController")
		if existing is Level2NarratorController:
			_narrator = existing as Level2NarratorController
		else:
			_narrator = Level2NarratorScript.new()
			_narrator.name = "Level2NarratorController"
			add_child(_narrator)
	if is_instance_valid(_narrator):
		_narrator.setup(self, dialogue_presenter, null)


func _trigger_narrator_beat(beat_id: StringName, delay_s: float = 0.0) -> void:
	if is_instance_valid(_narrator):
		_narrator.trigger_beat(beat_id, delay_s)


## Synthesizes a subtle continuous looped architectural/hydraulic ambient bed so
## the second half of exploration never drops into dead silence between VO beats.
func _start_ambient_soundbed() -> void:
	if is_instance_valid(_ambient_player):
		return
	var sample_rate := 22050
	var duration_s := 4.0
	var num_samples := int(float(sample_rate) * duration_s)
	var pcm := PackedByteArray()
	pcm.resize(num_samples * 2)
	var lcg: int = 202602
	var lp_noise := 0.0
	for i in range(num_samples):
		var t := float(i) / float(sample_rate)
		# Integer cycles over 4.0s guarantee a click-free loop boundary
		var drone := (
			0.36 * sin(TAU * 55.0 * t)
			+ 0.22 * sin(TAU * 82.5 * t + 0.4)
			+ 0.14 * sin(TAU * 110.0 * t + 1.1)
			+ 0.08 * sin(TAU * 165.0 * t + 2.0)
		)
		var swell := 0.82 + 0.18 * sin(TAU * 0.25 * t)
		lcg = (lcg * 1664525 + 1013904223) & 0x7fffffff
		var white := (float(lcg) / 1073741823.5) - 1.0
		lp_noise = lp_noise * 0.96 + white * 0.04
		var sample_f := clampf((drone * 0.14 * swell) + (lp_noise * 0.09), -0.95, 0.95)
		var s16 := int(round(sample_f * 32767.0))
		pcm[i * 2] = s16 & 0xFF
		pcm[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = num_samples
	wav.data = pcm
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "Level2AmbientSoundbed"
	_ambient_player.stream = wav
	_ambient_player.volume_db = -14.5
	add_child(_ambient_player)
	_ambient_player.play()


func _make_mono_wav(samples: PackedFloat32Array, sample_rate: int = 22050, looped: bool = false) -> AudioStreamWAV:
	var n := samples.size()
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var s16 := int(round(clampf(samples[i], -0.98, 0.98) * 32767.0))
		pcm[i * 2] = s16 & 0xFF
		pcm[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if looped else AudioStreamWAV.LOOP_DISABLED
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = pcm
	return wav


func _init_sfx_bank() -> void:
	if is_instance_valid(_footstep_player):
		return
	var sr := 22050
	# 1. Crisp stone heel-tap footstep (0.12s)
	var n_step := int(sr * 0.12)
	var s_stone := PackedFloat32Array()
	s_stone.resize(n_step)
	var lcg: int = 190012
	var lp := 0.0
	var thud_phase := 0.0
	for i in range(n_step):
		var t := float(i) / float(sr)
		var env := exp(-t * 36.0)
		lcg = (lcg * 1664525 + 1013904223) & 0x7fffffff
		var noise := (float(lcg) / 1073741823.5) - 1.0
		lp = lp * 0.62 + noise * 0.38
		var thud_f := maxf(40.0, 135.0 - 50.0 * t)
		thud_phase += TAU * thud_f / float(sr)
		var thud := sin(thud_phase) * exp(-t * 42.0)
		s_stone[i] = (thud * 0.62 + lp * 0.45) * env * 0.85
	_sfx_step_stone = _make_mono_wav(s_stone, sr, false)

	# 2. Crystalline light-bridge footstep (0.18s)
	var n_bstep := int(sr * 0.18)
	var s_bridge := PackedFloat32Array()
	s_bridge.resize(n_bstep)
	for i in range(n_bstep):
		var t := float(i) / float(sr)
		var env := exp(-t * 22.0)
		var chime := 0.45 * sin(TAU * 660.0 * t) + 0.32 * sin(TAU * 990.0 * t) + 0.20 * sin(TAU * 1320.0 * t)
		var tap := sin(TAU * 220.0 * t) * exp(-t * 50.0)
		s_bridge[i] = (chime * 0.55 + tap * 0.45) * env * 0.78
	_sfx_step_bridge = _make_mono_wav(s_bridge, sr, false)

	# 3. Crisp mechanical brass puzzle placement click (0.15s)
	var n_click := int(sr * 0.15)
	var s_click := PackedFloat32Array()
	s_click.resize(n_click)
	for i in range(n_click):
		var t := float(i) / float(sr)
		var e1 := exp(-t * 45.0)
		var e2 := exp(-maxf(t - 0.032, 0.0) * 34.0) if t >= 0.032 else 0.0
		var click1 := (sin(TAU * 420.0 * t) * 0.5 + sin(TAU * 1180.0 * t) * 0.35) * e1
		var latch2 := (sin(TAU * 780.0 * t) * 0.45 + sin(TAU * 1560.0 * t) * 0.25) * e2
		s_click[i] = (click1 + latch2) * 0.85
	_sfx_puzzle_click = _make_mono_wav(s_click, sr, false)

	# 4. Heavy brass valve turn ratchet + hydraulic hiss (0.55s)
	var n_valve := int(sr * 0.55)
	var s_valve := PackedFloat32Array()
	s_valve.resize(n_valve)
	var lp_v := 0.0
	var valve_phase := 0.0
	for i in range(n_valve):
		var t := float(i) / float(sr)
		var env := sin(clampf(t / 0.55, 0.0, 1.0) * PI)
		var ratchet := 0.5 + 0.5 * sin(TAU * 14.0 * t)
		lcg = (lcg * 1664525 + 1013904223) & 0x7fffffff
		var wn := (float(lcg) / 1073741823.5) - 1.0
		lp_v = lp_v * 0.75 + wn * 0.25
		var metal_f := 190.0 + 40.0 * sin(TAU * 6.0 * t)
		valve_phase += TAU * metal_f / float(sr)
		var metal := sin(valve_phase) * ratchet
		s_valve[i] = (metal * 0.48 + lp_v * 0.42) * env * 0.82
	_sfx_valve_turn = _make_mono_wav(s_valve, sr, false)

	# 5. Light bridge solidification activation harmonic swell (1.05s)
	var n_act := int(sr * 1.05)
	var s_act := PackedFloat32Array()
	s_act.resize(n_act)
	var sweep_phase := 0.0
	for i in range(n_act):
		var t := float(i) / float(sr)
		var env := clampf(t / 0.08, 0.0, 1.0) * exp(-maxf(t - 0.12, 0.0) * 2.6)
		var sweep := 220.0 + 220.0 * clampf(t / 0.45, 0.0, 1.0)
		sweep_phase += TAU * sweep / float(sr)
		var sig := (
			0.38 * sin(sweep_phase)
			+ 0.28 * sin(TAU * 330.0 * t)
			+ 0.22 * sin(TAU * 495.0 * t)
			+ 0.16 * sin(TAU * 660.0 * t)
		)
		s_act[i] = sig * env * 0.85
	_sfx_bridge_activate = _make_mono_wav(s_act, sr, false)

	# 6. Exit Survey Tower arrival luminous chord chime (2.2s)
	var n_exit := int(sr * 2.2)
	var s_exit := PackedFloat32Array()
	s_exit.resize(n_exit)
	var freqs := [523.25, 659.25, 783.99, 987.77, 1174.66]
	for i in range(n_exit):
		var t := float(i) / float(sr)
		var acc := 0.0
		for fi in range(freqs.size()):
			var onset := float(fi) * 0.085
			if t >= onset:
				var dt := t - onset
				var e := clampf(dt / 0.015, 0.0, 1.0) * exp(-dt * 1.55)
				acc += (sin(TAU * freqs[fi] * dt) * 0.72 + sin(TAU * freqs[fi] * 2.0 * dt) * 0.20) * e
		s_exit[i] = acc * 0.28
	_sfx_exit_chime = _make_mono_wav(s_exit, sr, false)

	# 7. Continuous solidified light bridge crystalline hum loop (3.0s)
	var n_hum := int(sr * 3.0)
	var s_hum := PackedFloat32Array()
	s_hum.resize(n_hum)
	for i in range(n_hum):
		var t := float(i) / float(sr)
		var shimmer := 0.80 + 0.20 * sin(TAU * (1.0 / 3.0) * t)
		var h := (
			0.40 * sin(TAU * 110.0 * t)
			+ 0.26 * sin(TAU * 165.0 * t + 0.5)
			+ 0.18 * sin(TAU * 220.0 * t + 1.2)
			+ 0.10 * sin(TAU * 330.0 * t + 2.1)
			+ 0.06 * sin(TAU * 440.0 * t)
		)
		s_hum[i] = h * shimmer * 0.55
	var wav_hum := _make_mono_wav(s_hum, sr, true)

	_footstep_player = AudioStreamPlayer.new()
	_footstep_player.name = "Level2FootstepPlayer"
	_footstep_player.volume_db = -8.0
	add_child(_footstep_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "Level2SfxPlayer"
	_sfx_player.volume_db = -4.0
	add_child(_sfx_player)

	_bridge_hum_player = AudioStreamPlayer.new()
	_bridge_hum_player.name = "Level2LightBridgeHumPlayer"
	_bridge_hum_player.stream = wav_hum
	_bridge_hum_player.volume_db = -44.0
	add_child(_bridge_hum_player)
	_bridge_hum_player.play()


func _on_player_footstep(_side: int = 0, speed: float = 0.0) -> void:
	if not is_instance_valid(_footstep_player):
		return
	_footstep_count += 1
	var on_bridge := false
	var world_pos := Vector3.ZERO
	var eff_speed := speed
	if is_instance_valid(player):
		world_pos = player.global_position
		if eff_speed <= 0.01:
			eff_speed = Vector2(player.velocity.x, player.velocity.z).length()
		if _light_bridge_ready and world_pos.x <= -5.2 and world_pos.y >= 2.1:
			on_bridge = true
	var speed_norm := clampf(eff_speed / 3.8, 0.0, 1.0)
	_footstep_player.stream = _sfx_step_bridge if on_bridge else _sfx_step_stone
	_footstep_player.pitch_scale = lerpf(0.88, 1.10, speed_norm) * randf_range(0.96, 1.04)
	_footstep_player.volume_db = (-6.5 if on_bridge else -8.0) + lerpf(-4.5, 1.5, speed_norm)
	_footstep_player.play()
	if is_instance_valid(_tar_audio):
		_tar_audio.play_wet_footstep(eff_speed, world_pos)


func _play_sfx(wav: AudioStreamWAV, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	if wav == null or not is_instance_valid(_sfx_player):
		return
	_sfx_player.stream = wav
	_sfx_player.volume_db = vol_db
	_sfx_player.pitch_scale = pitch
	_sfx_player.play()


func _play_puzzle_click_sfx() -> void:
	_play_sfx(_sfx_puzzle_click, -3.5, randf_range(0.96, 1.04))


func _play_valve_turn_sfx() -> void:
	_play_sfx(_sfx_valve_turn, -3.5, 1.0)


func _play_light_bridge_activate_sfx() -> void:
	_play_sfx(_sfx_bridge_activate, -3.0, 1.0)


func _play_exit_chime_sfx() -> void:
	_play_sfx(_sfx_exit_chime, -2.5, 1.0)


func _build_victory_banner() -> void:
	if is_instance_valid(_victory_banner) or not is_instance_valid(ui_layer):
		return
	_victory_banner = PanelContainer.new()
	_victory_banner.name = "Level2VictoryBanner"
	_victory_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_victory_banner.anchor_left = 0.5
	_victory_banner.anchor_right = 0.5
	_victory_banner.anchor_top = 0.14
	_victory_banner.anchor_bottom = 0.14
	_victory_banner.offset_left = -280.0
	_victory_banner.offset_right = 280.0
	_victory_banner.offset_top = 0.0
	_victory_banner.offset_bottom = 86.0
	_victory_banner.z_index = 90
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.11, 0.14, 0.88)
	sb.border_color = Color(0.32, 0.92, 0.68, 0.92)
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	_victory_banner.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	_victory_banner.add_child(vb)

	var title := Label.new()
	title.text = "已抵达终点测绘塔 · 测绘链路贯通"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.86, 1.0, 0.94))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "水路 · 电力 · 固化光桥全链路校准完成"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.62, 0.86, 0.82))
	vb.add_child(sub)

	_victory_banner.modulate.a = 0.0
	ui_layer.add_child(_victory_banner)
	var tw := create_tween()
	tw.tween_property(_victory_banner, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _build_fade_overlay() -> void:
	if is_instance_valid(_fade_rect) or not is_instance_valid(ui_layer):
		return
	_fade_rect = ColorRect.new()
	_fade_rect.name = "LevelTransitionFadeRect"
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.z_index = 100
	ui_layer.add_child(_fade_rect)


func _trigger_exit_victory() -> void:
	if victory:
		return
	victory = true
	_play_exit_chime_sfx()
	_build_victory_banner()
	_show_toast("已通电并固化光桥，成功登上终局测绘塔！", 8.0)
	_trigger_narrator_beat(&"l2_06_exit_descent", 0.0)
	_save_carryover_inventory()
	_update_hud()
	if auto_transition_to_next_level and DisplayServer.get_name().to_lower() != "headless":
		_begin_transition_to_next_level()


func _begin_transition_to_next_level() -> void:
	if _transitioning_to_next:
		return
	if next_level_scene_path.strip_edges().is_empty() or not ResourceLoader.exists(next_level_scene_path):
		return
	_transitioning_to_next = true
	if board_mode_active:
		_set_board_mode(false)
	if is_instance_valid(player):
		player.controls = false
	_build_fade_overlay()
	_wait_vo_then_fade_to_next()


func _wait_vo_then_fade_to_next() -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	var waited := 0.0
	var min_hold := 5.0
	var max_hold := 10.5
	while waited < max_hold:
		await get_tree().create_timer(0.25).timeout
		if not is_inside_tree():
			return
		waited += 0.25
		var vo_busy := is_instance_valid(_narrator) and _narrator.has_method("is_vo_playing") and bool(_narrator.call("is_vo_playing"))
		if waited >= min_hold and not vo_busy:
			break
	var tw := create_tween()
	if is_instance_valid(_fade_rect):
		tw.tween_property(_fade_rect, "color:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		tw.tween_interval(1.4)
	tw.tween_callback(func():
		if is_inside_tree() and get_tree() != null:
			get_tree().change_scene_to_file(next_level_scene_path))


func _show_toast(msg: String, duration := 3.6) -> void:
	_toast_text = msg
	_toast_timer = duration
	_update_hud()


func _region_to_zh(tag: String) -> String:
	if ROOM_ZH.has(tag):
		return str(ROOM_ZH[tag])
	if tag.begins_with("PIECE:") and is_instance_valid(board):
		var p := board.get_piece(tag.substr(6))
		if is_instance_valid(p):
			return p.get_display_name()
	if is_instance_valid(board):
		var p2 := board.get_piece(tag)
		if is_instance_valid(p2):
			return p2.get_display_name()
	return tag


func _format_eval_causal_line(ev: Dictionary) -> String:
	var ec: Dictionary = ev.get("exit_conditions", {})
	var walk_ok := bool(ec.get("walk_pass", false))
	var power_ok := bool(ec.get("power_pass", false))
	var light_ok := bool(ec.get("light_solid_pass", false))
	var exit_ok := bool(ev.get("exit_reachable", false))
	var powered_cnt := (ev.get("powered_voxels", {}) as Dictionary).size()
	var watered_cnt := (ev.get("watered_voxels", {}) as Dictionary).size()
	var solid_cnt := (ev.get("solidified_anchors", {}) as Dictionary).size()

	var parts: Array[String] = [
		"步行连通：%s" % ("已通 ✓" if walk_ok else "未通"),
		"电力接通：%s(%d)" % ["已通 ✓" if power_ok else "未通", powered_cnt],
		"光桥固化：%s(%d)" % ["已固化 ✓" if light_ok else "未固化", solid_cnt],
		"水路顺畅: %s (%d)" % ["已通 ✓" if watered_cnt > 0 else "未通", watered_cnt],
		"出口：%s" % ("已解锁 ✓" if exit_ok else "锁定中"),
	]
	return " | ".join(parts)


func _on_board_state_changed(ev: Dictionary) -> void:
	_sync_elevated_fixed_edges(ev)
	_sync_exit_tower_indicators(ev)
	_sync_fixed_water_pipes(ev)
	var ec: Dictionary = ev.get("exit_conditions", {})
	var solid_cnt := (ev.get("solidified_anchors", {}) as Dictionary).size()
	var was_ready := _light_bridge_ready
	_light_bridge_ready = solid_cnt > 0 or bool(ec.get("light_solid_pass", false))
	if _light_bridge_ready and not was_ready and _setup_complete:
		_play_light_bridge_activate_sfx()
	_update_hud()


func _sync_fixed_water_pipes(ev: Dictionary) -> void:
	if not is_instance_valid(board):
		return
	var fixed_rooms := board.get_node_or_null("FixedRooms")
	if not is_instance_valid(fixed_rooms):
		return
	var watered_voxels: Dictionary = ev.get("watered_voxels", {})
	var hb_active := watered_voxels.has(SolverScript.vkey(4, 0, 4)) or watered_voxels.has(SolverScript.vkey(4, 0, 5))
	var sv_active := watered_voxels.has(SolverScript.vkey(4, 0, 8))
	if _fixed_pipe_idle_mat == null:
		_fixed_pipe_idle_mat = StandardMaterial3D.new()
		_fixed_pipe_idle_mat.albedo_color = Color(0.56, 0.36, 0.24)
		_fixed_pipe_idle_mat.roughness = 0.42
		_fixed_pipe_idle_mat.metallic = 0.58
	if _fixed_pipe_flow_mat == null:
		_fixed_pipe_flow_mat = RoomBuilderScript._get_pipe_flow_shader_mat()
	_apply_fixed_pipe_mats_recursive(fixed_rooms, hb_active, sv_active)


func _apply_fixed_pipe_mats_recursive(node: Node, hb_active: bool, sv_active: bool) -> void:
	if node.has_meta("fixed_water_pipe"):
		var tag := str(node.get_meta("fixed_water_pipe", ""))
		var is_active := (tag == "HB" and hb_active) or (tag == "SouthVault" and sv_active)
		var mat: Material = _fixed_pipe_flow_mat if is_active else _fixed_pipe_idle_mat
		if node is MeshInstance3D:
			(node as MeshInstance3D).material_override = mat
		else:
			var mi := node.get_node_or_null("Mesh") as MeshInstance3D
			if is_instance_valid(mi):
				mi.material_override = mat
	for ch in node.get_children():
		_apply_fixed_pipe_mats_recursive(ch, hb_active, sv_active)


## Synchronizes elevated FixedEdge walls (level != 0) against solver seam_states at their true voxel elevation.
func _sync_elevated_fixed_edges(ev: Dictionary) -> void:
	if not is_instance_valid(board):
		return
	var seam_states: Dictionary = ev.get("seam_states", {})
	if seam_states.is_empty():
		return
	var fixed_ew_grp := board.get_node_or_null("FixedRooms/EdgeWalls")
	if not is_instance_valid(fixed_ew_grp):
		return
	for child in fixed_ew_grp.get_children():
		if not (child is Node3D):
			continue
		var lv := int(child.get_meta("voxel_level", 0))
		if lv == 0:
			continue
		var parts := child.name.split("_")
		if parts.size() != 4 or parts[0] != "FixedEdge":
			continue
		var gx := int(parts[1])
		var gz := int(parts[2])
		var wd := parts[3]
		var sk := SolverScript.skey(gx, lv, gz, wd)
		var connected := false
		if seam_states.has(sk) and seam_states[sk] is Dictionary:
			connected = bool((seam_states[sk] as Dictionary).get("walk_open", false))
		(child as Node3D).visible = not connected
		_set_node_collision(child, not connected)


func _set_node_collision(node: Node, enabled: bool) -> void:
	if node is CollisionObject3D:
		var co := node as CollisionObject3D
		if not co.has_meta("_orig_collision_layer"):
			co.set_meta("_orig_collision_layer", co.collision_layer)
		if not co.has_meta("_orig_collision_mask"):
			co.set_meta("_orig_collision_mask", co.collision_mask)
		co.collision_layer = int(co.get_meta("_orig_collision_layer", 1)) if enabled else 0
		co.collision_mask = int(co.get_meta("_orig_collision_mask", 1)) if enabled else 0
	if node is CollisionShape3D:
		(node as CollisionShape3D).disabled = not enabled
	for ch in node.get_children():
		_set_node_collision(ch, enabled)


func _sync_exit_tower_indicators(ev: Dictionary) -> void:
	if not is_instance_valid(board):
		return
	var ec: Dictionary = ev.get("exit_conditions", {})
	var power_ok := bool(ec.get("power_reached", false))
	var exit_ok := bool(ev.get("exit_reachable", false))
	var p_ind := board.get_node_or_null("FixedRooms/ExitTower_Details/ExitPowerIndicator") as MeshInstance3D
	if is_instance_valid(p_ind):
		var m := StandardMaterial3D.new()
		m.emission_enabled = true
		if exit_ok:
			m.albedo_color = Color(0.22, 0.94, 0.58)
			m.emission = Color(0.18, 0.94, 0.56)
			m.emission_energy_multiplier = 2.0
		elif power_ok:
			m.albedo_color = Color(0.26, 0.84, 0.96)
			m.emission = Color(0.22, 0.86, 1.0)
			m.emission_energy_multiplier = 1.6
		else:
			m.albedo_color = Color(0.72, 0.22, 0.18)
			m.emission = Color(0.85, 0.22, 0.16)
			m.emission_energy_multiplier = 0.95
		p_ind.material_override = m


func _build_hud() -> void:
	_hud_panel = PanelContainer.new()
	_hud_panel.name = "PolyPuzzleHud"
	_hud_panel.position = Vector2(16, 16)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, 0.82)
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
	var mode_txt := "拼图操控中（位置已锁定）" if board_mode_active else ("位于中心测绘厅（可操作）" if is_player_in_puzzle_room() else "探索中")
	var seed_tag := (" [肉鸽种子 %d]" % roguelike_seed) if roguelike_seed != 0 else ""
	var line1 := "%s%s | 已收集 %d/%d 块 | 已放 %d 块%s" % [
		mode_txt,
		seed_tag,
		unlocked_pieces.size(),
		int(ev.get("total_pieces", 6)),
		int(ev.get("placed_count", 0)),
		" | 已抵达终局测绘塔!" if victory else "",
	]
	var line2 := _format_eval_causal_line(ev)
	var exit_ok := bool(ev.get("exit_reachable", false))
	var obj_line := ""
	if exit_ok and not victory:
		obj_line = "当前目标：沿光桥前往终局测绘塔撤离"
	var lines: Array[String] = [line1, line2]
	if not obj_line.is_empty():
		lines.append(obj_line)
	if not _toast_text.is_empty():
		lines.append(_toast_text)
	_hud_label.text = "\n".join(lines)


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
	_board_backdrop = ColorRect.new()
	_board_backdrop.name = "RuntimePuzzleBoardBackdrop"
	_board_backdrop.visible = false
	_board_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board_backdrop.color = Color(0.02, 0.03, 0.06, 0.58)
	_board_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP

	_board_modal = PanelContainer.new()
	_board_modal.name = "RuntimePuzzleBoardModal"
	_board_modal.visible = true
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
	title.text = "中心地形测绘拼图台 · 9×9 立体房间拼装"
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

	# Compact high-contrast Legend Bar (Walk / Power / Water / Valve Open · Closed)
	var legend_panel := PanelContainer.new()
	legend_panel.name = "BoardLegendBar"
	legend_panel.add_theme_stylebox_override("panel", _make_box_style(Color("0f172a"), Color("334155"), 5, 8, 4))
	left_col.add_child(legend_panel)
	var legend_hb := HBoxContainer.new()
	legend_hb.add_theme_constant_override("separation", 10)
	legend_panel.add_child(legend_hb)
	var legend_items: Array = [
		{"color": Color("60a5fa"), "text": "步行"},
		{"color": Color("facc15"), "text": "电力"},
		{"color": Color("22d3ee"), "text": "水路→"},
		{"color": Color("22c55e"), "text": "● 阀门开"},
		{"color": Color("ef4444"), "text": "● 阀门关"},
	]
	for item in legend_items:
		var item_hb := HBoxContainer.new()
		item_hb.add_theme_constant_override("separation", 4)
		legend_hb.add_child(item_hb)
		var sw := ColorRect.new()
		sw.color = item["color"]
		sw.custom_minimum_size = Vector2(10, 10)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item_hb.add_child(sw)
		var lb := Label.new()
		lb.text = str(item["text"])
		lb.add_theme_font_size_override("font_size", 11)
		lb.add_theme_color_override("font_color", Color("e2e8f0"))
		item_hb.add_child(lb)

	var tip := Label.new()
	tip.text = "蓝边=测绘厅东/南入口 · 左键拿起/放置 · 右键或 R 旋转 · 悬停实时预览因果"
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
		_board_preview_lbl.text = "实时预览：选中拼图并悬停左侧网格可预览通电、光桥与出口变化"
		_board_preview_lbl.add_theme_color_override("font_color", Color("94a3b8"))
		return
	var hp := board.get_piece(_held_piece_id)
	var dname := hp.get_display_name() if is_instance_valid(hp) else "未知房间"
	if _preview_eval.is_empty():
		_board_preview_lbl.text = "【预览】「%s」在 (%d,%d) %d° 无法放置（越界或与建筑重叠）" % [dname, _preview_cell.x, _preview_cell.y, _held_rot]
		_board_preview_lbl.add_theme_color_override("font_color", Color("fca5a5"))
	else:
		_board_preview_lbl.text = "【实时因果预览】放置「%s」于 (%d,%d) %d°：\n%s" % [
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
		var held_name := hp.get_display_name() if is_instance_valid(hp) else "未知房间"
		_board_held_lbl.text = "手持：%s (%d°)" % [held_name, _held_rot]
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
		t_lbl.text = "%s (%d格)" % [p.get_display_name(), p.get_footprint_cells().size()] if unlocked else "未解锁蓝图 (%d格)" % p.get_footprint_cells().size()
		t_lbl.add_theme_font_size_override("font_size", 12)
		t_lbl.add_theme_color_override("font_color", Color.WHITE if unlocked else Color("64748b"))
		vb.add_child(t_lbl)

		var s_lbl := Label.new()
		if not unlocked:
			s_lbl.text = "探索 %s 拾取蓝图后解锁" % _region_to_zh(p.discovery_room)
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
	var raw_tags: Array = ev.get("reached_tags", ["HB"])
	var zh_tags: Array[String] = []
	for t in raw_tags:
		var z := _region_to_zh(str(t))
		if not zh_tags.has(z):
			zh_tags.append(z)
	_board_status_lbl.text = "%s\n已放 %d/%d 块 | 可达区域：%s" % [
		_format_eval_causal_line(ev),
		int(ev.get("placed_count", 0)),
		int(ev.get("total_pieces", 6)),
		"、".join(zh_tags),
	]
	_refresh_preview_label()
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


func _set_board_mode(active: bool) -> void:
	if active and not is_player_in_puzzle_room():
		return
	var guard: Node = get_tree().root.get_node_or_null("WindowFocusMouseGuard") if (is_inside_tree() and get_tree() != null) else null
	board_mode_active = active
	if active:
		if is_instance_valid(player):
			_locked_player_pos = player.global_position
			player.controls = false
		if is_instance_valid(guard) and guard.has_method("push_modal"):
			if not _modal_guard_pushed:
				guard.call("push_modal", &"level2_puzzle_board")
				_modal_guard_pushed = true
		elif DisplayServer.get_name().to_lower() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_trigger_narrator_beat(&"l2_02_board_open", 0.15)
	else:
		_held_piece_id = ""
		_preview_eval = {}
		if is_instance_valid(player):
			player.controls = true
		if _modal_guard_pushed:
			if is_instance_valid(guard) and guard.has_method("pop_modal"):
				guard.call("pop_modal", &"level2_puzzle_board")
			_modal_guard_pushed = false
		elif DisplayServer.get_name().to_lower() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_hud()
	_refresh_board_modal()


func _exit_tree() -> void:
	if _modal_guard_pushed and get_tree() != null:
		var guard := get_tree().root.get_node_or_null("WindowFocusMouseGuard")
		if is_instance_valid(guard) and guard.has_method("pop_modal"):
			guard.call("pop_modal", &"level2_puzzle_board")
		_modal_guard_pushed = false


func _input(event: InputEvent) -> void:
	if not board_mode_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		var k := kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
		if k == KEY_ESCAPE:
			_set_board_mode(false)
			get_viewport().set_input_as_handled()
		elif k == KEY_R and _held_piece_id != "":
			_held_rot = (_held_rot + 90) % 360
			_update_hover_preview(_board_canvas.hover_cell if is_instance_valid(_board_canvas) else Vector2i(-1, -1))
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
	_play_puzzle_click_sfx()
	_sync_landmark_pickups_with_unlocked()
	if not _tar_damp_warning_fired:
		_tar_damp_warning_fired = true
		_trigger_narrator_beat(&"l2_04_tar_damp_warning", 0.6)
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
	_recover_uncollected_piece_items(p)
	p.placed = false
	p.grid_pos = Vector2i.ZERO
	p.grid_rot = 0
	board.apply_board_state()
	shift_count += 1
	_play_puzzle_click_sfx()
	_update_hud()
	_refresh_board_modal()
	return true


## Anti-item-loss: when a placed room is withdrawn, any uncollected key items in its props
## are safely deposited into `HubRecoveryTray` inside Center Survey Hall (HB).
func _recover_uncollected_piece_items(p: RoomPuzzlePiece) -> void:
	if not is_instance_valid(p) or p.room_spec == null:
		return
	var recovered_names: Array[String] = []
	for prop in p.room_spec.props:
		if not (prop is Dictionary):
			continue
		var item_id := str((prop as Dictionary).get("item_id", "")).strip_edges()
		if item_id.is_empty() or _collected_items.has(item_id):
			continue
		var already_in_tray := false
		for existing in _recovered_tray_items:
			if str(existing.get("id", "")) == item_id:
				already_in_tray = true
				break
		if already_in_tray:
			continue
		var item_name := str(SPEC_ITEM_NAMES.get(item_id, str((prop as Dictionary).get("label", item_id))))
		_recovered_tray_items.append({
			"id": item_id,
			"name": item_name,
			"grid_size": Vector2i(1, 1),
			"category": "key_item",
		})
		recovered_names.append(item_name)
	if not recovered_names.is_empty():
		_sync_recovery_tray_visuals()
		_show_toast("撤回「%s」时已防丢件回收：%s（请至中心测绘厅回收托盘领取）" % [p.get_display_name(), "、".join(recovered_names)])


func _sync_recovery_tray_visuals() -> void:
	if not is_instance_valid(board):
		return
	var tray := board.get_node_or_null("FixedRooms/HubRecoveryTray") as Node3D
	if not is_instance_valid(tray):
		return
	var has_items := not _recovered_tray_items.is_empty()
	var vis := tray.get_node_or_null("RecoveredVisual") as Node3D
	if is_instance_valid(vis):
		vis.visible = has_items
	var it := tray.get_node_or_null("Interactable")
	if is_instance_valid(it):
		it.set("enabled", has_items)
	if is_instance_valid(runtime):
		runtime.refresh_interactions()


func _hide_pickup_visuals(pickup_root: Node3D) -> void:
	if not is_instance_valid(pickup_root):
		return
	for node_name in ["BlueprintGlow", "ItemVisual", "BlueprintScroll", "SurveyInstrument"]:
		var vis := pickup_root.get_node_or_null(node_name) as Node3D
		if is_instance_valid(vis):
			vis.visible = false
	var it := pickup_root.get_node_or_null("Interactable")
	if is_instance_valid(it):
		it.set("enabled", false)


## Automatically hides landmark blueprint pickups once all pieces they grant (or all 6/6) are already unlocked.
func _sync_landmark_pickups_with_unlocked() -> void:
	if not is_instance_valid(board):
		return
	var total_pieces := board.get_pieces().size()
	var all_collected := total_pieces > 0 and unlocked_pieces.size() >= total_pieces
	for action_id in LANDMARK_ACTION_TO_ROOM.keys():
		var info: Dictionary = LANDMARK_ACTION_TO_ROOM[action_id]
		var room_name := str(info["room"])
		var unlock_list: Array = _landmark_unlocks.get(room_name, [])
		var room_done := all_collected
		if not room_done and not unlock_list.is_empty():
			room_done = true
			for sid in unlock_list:
				if not unlocked_pieces.has(str(sid)):
					room_done = false
					break
		if room_done:
			var pickup := board.get_node_or_null(str(info["node"])) as Node3D
			_hide_pickup_visuals(pickup)
	if is_instance_valid(runtime):
		runtime.refresh_interactions()


func _attach_valve_interactables() -> void:
	if not is_instance_valid(board):
		return
	var template_it := board.get_node_or_null("FixedRooms/PuzzleConsole/Interactable")
	if not is_instance_valid(template_it):
		return
	for p in board.get_pieces():
		var props_grp := p.get_node_or_null("Props")
		if not is_instance_valid(props_grp):
			continue
		for prop in props_grp.get_children():
			if not (prop is Node3D) or not bool(prop.get_meta("valve_prop", false)):
				continue
			var it := prop.get_node_or_null("Interactable")
			if not is_instance_valid(it):
				it = template_it.duplicate()
				it.name = "Interactable"
				prop.add_child(it)
				if it is Node3D:
					(it as Node3D).position = Vector3.ZERO
			var valve_action := "interact_valve:%s:%s" % [p.piece_id, prop.name]
			var req_hw := bool(prop.get_meta("requires_handwheel", false))
			var valve_title := "黄铜止水手轮" if req_hw else "铸铁止水阀"
			it.set("interactable_id", "valve_%s_%s" % [p.piece_id, prop.name])
			it.set("title_zh", valve_title)
			it.set("title_en", valve_title)
			it.set("anchor_offset", Vector3(0.0, 1.0, 0.25))
			it.set("action_id", valve_action)
			it.set("enabled", true)
	_sync_valve_props_visuals()


func _sync_valve_props_visuals() -> void:
	if not is_instance_valid(board):
		return
	var has_hw := _collected_items.has("brass_handwheel")
	for p in board.get_pieces():
		var props_grp := p.get_node_or_null("Props")
		if not is_instance_valid(props_grp):
			continue
		var hw_installed := bool(p.switches.get("handwheel_installed", false))
		var v_open := bool(p.switches.get("valve_open", false))
		for prop in props_grp.get_children():
			if not (prop is Node3D) or not bool(prop.get_meta("valve_prop", false)):
				continue
			var req_hw := bool(prop.get_meta("requires_handwheel", false))
			var shaft := prop.get_node_or_null("ExposedShaft") as Node3D
			var wheel := prop.get_node_or_null("InstalledWheel") as Node3D
			if req_hw:
				# Always keep the large red/brass handwheel visible at chest-to-eye height along the main route
				if is_instance_valid(shaft):
					shaft.visible = false
				if is_instance_valid(wheel):
					wheel.visible = true
			var it := prop.get_node_or_null("Interactable")
			if is_instance_valid(it):
				var prompt := "关闭主水阀" if v_open else "转动黄铜止水手轮 (+1层扬程)"
				if req_hw and not hw_installed and has_hw:
					prompt = "加固黄铜手轮并开阀 (+1层扬程)"
				it.set("verb_zh", prompt)
				it.set("verb_en", prompt)
				it.set("prompt_text", prompt)
				it.set("prompt", prompt)
				it.set("label", prompt)


func _handle_valve_interaction(action_id: String) -> void:
	if not is_instance_valid(board):
		return
	var parts := action_id.split(":")
	if parts.size() < 3:
		return
	var piece := board.get_piece(parts[1])
	if not is_instance_valid(piece):
		return
	var prop := piece.get_node_or_null("Props/" + parts[2]) as Node3D
	if not is_instance_valid(prop):
		return
	var req_hw := bool(prop.get_meta("requires_handwheel", false))
	var hw_installed := bool(piece.switches.get("handwheel_installed", false))
	var wheel := prop.get_node_or_null("InstalledWheel") as Node3D

	if req_hw and not hw_installed:
		piece.switches["handwheel_installed"] = true
		piece.switches["valve_open"] = true
		piece.switches["water_lift"] = 1
		_play_valve_turn_sfx()
		_sync_valve_props_visuals()
		if is_instance_valid(wheel):
			var tw := create_tween()
			tw.tween_property(wheel, "rotation:z", wheel.rotation.z + TAU, 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		board.apply_board_state()
		if is_instance_valid(runtime):
			runtime.refresh_interactions()
		_refresh_board_modal()
		_show_toast("已转动黄铜止水手轮并开启主水阀：水压扬程 +1 层！", 4.5)
		return

	var now_open := not bool(piece.switches.get("valve_open", false))
	piece.switches["valve_open"] = now_open
	piece.switches["water_lift"] = 1 if now_open else 0
	_play_valve_turn_sfx()
	_sync_valve_props_visuals()
	if is_instance_valid(wheel):
		var delta_rot := TAU * 0.75 if now_open else -TAU * 0.75
		var tw2 := create_tween()
		tw2.tween_property(wheel, "rotation:z", wheel.rotation.z + delta_rot, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	board.apply_board_state()
	if is_instance_valid(runtime):
		runtime.refresh_interactions()
	_refresh_board_modal()
	_show_toast("已开启水阀：水压扬程 +1 层" if now_open else "已关闭水阀：水压回落至本层", 3.6)


func _on_level_action(action_id: String, _ctx: Dictionary = {}) -> void:
	if action_id.begins_with("interact_valve:"):
		_handle_valve_interaction(action_id)
		return

	if action_id == "toggle_board_mode":
		_set_board_mode(not board_mode_active)
		return

	if action_id == "activate_exit" or action_id == "exit_tower":
		if is_instance_valid(board) and bool(board.last_eval.get("exit_reachable", false)):
			_trigger_exit_victory()
		return

	if action_id == "recover_tray_items":
		if _recovered_tray_items.is_empty():
			return
		var claimed: Array[String] = []
		var remaining: Array[Dictionary] = []
		for item in _recovered_tray_items:
			if _safe_add_to_inventory(item):
				claimed.append(str(item.get("name", "道具")))
			else:
				remaining.append(item)
		_recovered_tray_items = remaining
		_sync_recovery_tray_visuals()
		if not claimed.is_empty():
			_show_toast("已从回收托盘取回：%s" % "、".join(claimed))
		return

	if PICKUP_ITEM_DEFS.has(action_id):
		var def: Dictionary = PICKUP_ITEM_DEFS[action_id]
		var item_dict := {
			"id": str(def["id"]),
			"name": str(def["name"]),
			"grid_size": def["grid_size"],
			"category": str(def["category"]),
		}
		if _safe_add_to_inventory(item_dict):
			if is_instance_valid(board):
				var pnode := board.get_node_or_null(str(def["node"])) as Node3D
				_hide_pickup_visuals(pnode)
			_sync_valve_props_visuals()
			if is_instance_valid(runtime):
				runtime.refresh_interactions()
			_show_toast("已拾取：%s" % str(def["name"]))
		return

	if LANDMARK_ACTION_TO_ROOM.has(action_id):
		var info: Dictionary = LANDMARK_ACTION_TO_ROOM[action_id]
		var room_name := str(info["room"])
		var unlock_list: Array = _landmark_unlocks.get(room_name, [])
		var newly_names: Array[String] = []
		for sid in unlock_list:
			var pid := str(sid)
			if unlock_piece(pid):
				var p := board.get_piece(pid) if is_instance_valid(board) else null
				newly_names.append(p.get_display_name() if is_instance_valid(p) else pid)
		if is_instance_valid(board):
			var pickup := board.get_node_or_null(str(info["node"])) as Node3D
			_hide_pickup_visuals(pickup)
		if is_instance_valid(runtime):
			runtime.refresh_interactions()
		if not newly_names.is_empty():
			_show_toast("已解锁房间蓝图：%s" % "、".join(newly_names))
			_trigger_narrator_beat(&"l2_03_landmark_unlock", 0.25)
		_update_hud()


func _on_interaction_triggered(action_id: String, data: Dictionary = {}) -> void:
	_on_level_action(action_id, data)


func _physics_process(delta: float) -> void:
	_level_elapsed_sec += delta
	if _setup_complete and not _tar_damp_warning_fired and _level_elapsed_sec >= TAR_DAMP_WARNING_DELAY_S:
		_tar_damp_warning_fired = true
		_trigger_narrator_beat(&"l2_04_tar_damp_warning", 0.0)
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_text = ""
	if not is_instance_valid(player) or not is_instance_valid(board):
		return
	# Anti-Softlock Runtime Lock: while operating the puzzle board, player is locked in place in HB!
	if board_mode_active:
		player.global_position = _locked_player_pos
		player.velocity = Vector3.ZERO
	var p := player.global_position
	var in_hub := is_player_in_puzzle_room()
	# Scene-state narrator preemption: leaving Center Survey Hall drops only unstarted hub lines (never cuts active VO!)
	if _setup_complete and _was_in_hub and not in_hub:
		_was_in_hub = false
		if is_instance_valid(_narrator) and _narrator.has_method("cancel_or_skip_beats"):
			_narrator.call("cancel_or_skip_beats", [&"l2_01_arrival", &"l2_02_board_open"] as Array[StringName], false, 0.12)
	elif in_hub:
		_was_in_hub = true
	# Modulate solidified light bridge crystalline hum smoothly with player proximity
	if is_instance_valid(_bridge_hum_player):
		var target_hum_db := -44.0
		if _light_bridge_ready:
			var bridge_center := Vector3(-7.2, 3.2, -1.6)
			var dist := p.distance_to(bridge_center)
			var prox := clampf(1.0 - (dist / 10.5), 0.0, 1.0)
			target_hum_db = lerpf(-38.0, -10.5, prox * prox)
		_bridge_hum_player.volume_db = lerpf(_bridge_hum_player.volume_db, target_hum_db, clampf(delta * 4.5, 0.0, 1.0))
	# Proximity-gated Light Bridge narration: trigger ONLY when player approaches the solidified Light Bridge & Exit Tower
	if _setup_complete and _light_bridge_ready and not _light_bridge_narrator_fired and not board_mode_active and not in_hub:
		if p.x <= -5.2 and p.z <= 1.2 and p.y >= 1.2:
			_light_bridge_narrator_fired = true
			_trigger_narrator_beat(&"l2_05_light_bridge", 0.15)
	# Check victory inside NW EXIT tower (+3.2m elevation & solver exit_reachable == true)
	if not victory and bool(board.last_eval.get("exit_reachable", false)):
		if p.y >= 2.4:
			var half := board.cell_size * 0.52
			for ec in board.exit_cells:
				var wc := board.grid_to_world(ec)
				if absf(p.x - wc.x) <= half and absf(p.z - wc.z) <= half:
					_trigger_exit_victory()
					break
	_update_hud()


func get_astg_definition() -> Dictionary:
	var Astg := preload("res://framework/level/LevelAstgNode.gd")
	return {
		"level_id": "1-2",
		"title": "中心测绘厅（上层水管·地面墙面黑色扁平电线·9x9轴心旋转魔方盘）",
		"start_region": "R_HB_CENTER",
		"goal_region": "R_EXIT_TOWER",
		"initial_flags": {
			"east_bp": false,
			"has_fuse": false,
			"south_bp": false,
			"has_handwheel": false,
			"west_bp": false,
			"water_routed": false,
			"power_routed": false,
			"light_bridge_solid": false,
			"exit_reached": false,
		},
		"goal_flags": {"exit_reached": true},
		"max_sprint_speed_mps": 3.20,
		"mandatory_scripted_duration_s": 8.0,
		"pacing_scale_time_s": 420.0,
		"regions": [
			Astg.make_region("R_HB_CENTER", "中心测绘厅(HB +0m)", Vector3(0.0, 0.0, 0.0), 0.0, "rotating_hub", 5.0),
			Astg.make_region("R_EAST_ARCHIVE", "东档案室(+1.6m)", Vector3(9.6, 1.6, 0.0), 1.6, "persistent_medium", 3.8),
			Astg.make_region("R_SOUTH_VAULT", "南库房(+0m)", Vector3(0.0, 0.0, 9.6), 0.0, "vertical_shaft", 3.8),
			Astg.make_region("R_WEST_WORKSHOP", "西工坊(+1.6m)", Vector3(-9.6, 1.6, 0.0), 1.6, "morphing_arch", 3.6),
			Astg.make_region("R_EXIT_TOWER", "终局测绘塔(+3.2m)", Vector3(-9.6, 3.2, -9.6), 3.2, "exit", 4.0),
		],
		"interactables": [
			Astg.make_interactable("board_route_east", "测绘盘拼接东向折步电驿", "R_HB_CENTER", {}, {"route_east": true}, 7.0, {"causal_target_region": "R_EAST_ARCHIVE", "has_visual_conduit": true}),
			Astg.make_interactable("discover_east", "东档案室获取蓝图与铜质保险丝", "R_EAST_ARCHIVE", {"route_east": true}, {"east_bp": true, "has_fuse": true}, 5.5, {"causal_target_region": "R_HB_CENTER", "has_visual_conduit": true}),
			Astg.make_interactable("board_route_south", "测绘盘拼接南向下沉泵房与上层水管", "R_HB_CENTER", {"east_bp": true}, {"route_south": true}, 7.5, {"causal_target_region": "R_SOUTH_VAULT", "has_visual_conduit": true}),
			Astg.make_interactable("discover_south", "南库房开启手轮阀门与获取蓝图", "R_SOUTH_VAULT", {"route_south": true}, {"south_bp": true, "has_handwheel": true, "water_routed": true}, 6.0, {"causal_target_region": "R_HB_CENTER", "has_visual_conduit": true}),
			Astg.make_interactable("board_route_west", "测绘盘连通西工坊与地面黑色扁平电线", "R_HB_CENTER", {"south_bp": true, "has_fuse": true}, {"route_west": true, "power_routed": true}, 8.0, {"causal_target_region": "R_WEST_WORKSHOP", "has_visual_conduit": true}),
			Astg.make_interactable("discover_west", "西工坊解锁虚空光桥厅蓝图", "R_WEST_WORKSHOP", {"route_west": true}, {"west_bp": true}, 5.5, {"causal_target_region": "R_EXIT_TOWER", "has_visual_conduit": true}),
			Astg.make_interactable("board_route_exit", "拼接采光中庭+虚空光桥厅固化通往终局塔光桥", "R_HB_CENTER", {"west_bp": true, "water_routed": true, "power_routed": true}, {"light_bridge_solid": true}, 9.0, {"causal_target_region": "R_EXIT_TOWER", "has_visual_conduit": true}),
			Astg.make_interactable("activate_exit_tower", "登顶终局测绘塔启动降梯", "R_EXIT_TOWER", {"light_bridge_solid": true}, {"exit_reached": true}, 4.5, {"causal_target_region": "R_EXIT_TOWER", "has_visual_conduit": true}),
		],
		"edges": [
			Astg.make_edge("R_HB_CENTER", "R_EAST_ARCHIVE", 11.2, {"route_east": true}, {"vertical_delta_m": 1.6, "forced_traversal_s": 2.5}),
			Astg.make_edge("R_HB_CENTER", "R_SOUTH_VAULT", 10.4, {"route_south": true}, {"vertical_delta_m": 0.0, "forced_traversal_s": 2.0}),
			Astg.make_edge("R_HB_CENTER", "R_WEST_WORKSHOP", 11.2, {"route_west": true}, {"vertical_delta_m": 1.6, "forced_traversal_s": 2.5}),
			Astg.make_edge("R_WEST_WORKSHOP", "R_EXIT_TOWER", 12.0, {"light_bridge_solid": true}, {"vertical_delta_m": 1.6, "gap_m": 4.8, "forced_traversal_s": 3.0}),
		],
	}
