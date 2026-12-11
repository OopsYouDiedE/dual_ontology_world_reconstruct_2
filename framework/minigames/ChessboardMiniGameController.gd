class_name ChessboardMiniGameController
extends Node
## 3D Board-Bound Chess Endgame Mini-Game & Camera Rig Controller.
## Anchors a dedicated tabletop Camera3D directly to `board_node.global_transform`,
## spawns crisp procedural 3D chess pieces synced with ChessEndgameEngine,
## provides diegetic square highlights, mouse raycast + keyboard fallback controls,
## and a restrained dark-glass edge UI matching UiTheme.gd.

signal endgame_won()
signal endgame_exited(won: bool)

const UiTheme := preload("res://framework/ui/UiTheme.gd")
const ENGINE_SCRIPT_PATH := "res://framework/minigames/ChessEndgameEngine.gd"
const MODAL_ID := &"chessboard_minigame"

const ENTER_DURATION := 0.55
const EXIT_DURATION := 0.40
const AI_THINK_DELAY := 0.36
const PIECE_SLIDE_DURATION := 0.26
const KNIGHT_JUMP_DURATION := 0.34
const CAPTURE_FADE_DURATION := 0.28

const BASE_FOV := 40.0
const BASE_PITCH_DEG := 49.0
const BASE_YAW_DEG := 8.0
const MIN_PITCH_OFFSET_RAD := -0.26
const MAX_PITCH_OFFSET_RAD := 0.34
const MAX_YAW_OFFSET_RAD := 0.65

enum RigState { IDLE, ENTERING, ACTIVE, EXITING }

var _board_node: Node3D = null
var _player_camera: Camera3D = null
var _ui_parent: Node = null
var _engine: RefCounted = null

var _board_camera: Camera3D = null
var _runtime_root: Node3D = null
var _pieces_root: Node3D = null
var _highlights_root: Node3D = null

var _rig_state: int = RigState.IDLE
var _active: bool = false
var _won: bool = false
var _busy: bool = false
var _session_token: int = 0
var _prev_mouse_mode: int = Input.MOUSE_MODE_CAPTURED

# Board geometry derived from Sq_0_0..Sq_7_7 (with plinth fallback)
var _square_pos: Dictionary = {} # Vector2i -> Vector3 (local to _board_node, on top surface)
var _board_center_local: Vector3 = Vector3(0.0, 0.02, 0.0)
var _board_top_y: float = 0.02
var _square_pitch: float = 0.048
var _square_size: float = 0.046
var _black_side_z_sign: float = -1.0 # +1 if Black is on +Z, -1 if Black is on -Z

# Saved visibility of pre-existing decorative nodes under _board_node
var _hidden_static_nodes: Array[Dictionary] = []

# Camera rig transition & interactive orbit/parallax
var _trans_elapsed: float = 0.0
var _trans_duration: float = ENTER_DURATION
var _trans_from_xform: Transform3D = Transform3D.IDENTITY
var _orbit_yaw: float = 0.0
var _orbit_pitch: float = 0.0
var _rmb_dragging: bool = false
var _parallax_target: Vector2 = Vector2.ZERO
var _parallax_current: Vector2 = Vector2.ZERO
var _dramatic_zoom_target: float = 0.0
var _dramatic_zoom_current: float = 0.0
var _focus_offset_target: Vector3 = Vector3.ZERO
var _focus_offset_current: Vector3 = Vector3.ZERO

# Piece nodes & board state cache
var _piece_nodes: Dictionary = {} # Vector2i -> Node3D
var _board_cache: Dictionary = {} # Vector2i -> Dictionary{color, type}
var _selected_sq: Vector2i = Vector2i(-1, -1)
var _legal_targets: Array[Vector2i] = []
var _hover_sq: Vector2i = Vector2i(-1, -1)
var _cursor_sq: Vector2i = Vector2i(3, 3)
var _keyboard_cursor_visible: bool = false
var _last_move_from: Vector2i = Vector2i(-1, -1)
var _last_move_to: Vector2i = Vector2i(-1, -1)
var _check_king_sq: Vector2i = Vector2i(-1, -1)

# Shared procedural materials
var _mat_white: StandardMaterial3D = null
var _mat_black: StandardMaterial3D = null
var _mat_brass: StandardMaterial3D = null
var _mat_hl_select: StandardMaterial3D = null
var _mat_hl_move: StandardMaterial3D = null
var _mat_hl_capture: StandardMaterial3D = null
var _mat_hl_hover: StandardMaterial3D = null
var _mat_hl_last: StandardMaterial3D = null

# Minimalist edge UI
var _ui_layer: CanvasLayer = null
var _ui_root: Control = null
var _top_panel: PanelContainer = null
var _status_label: Label = null
var _bottom_panel: HBoxContainer = null
var _reset_btn: Button = null
var _exit_btn: Button = null
var _font: Font = null


func setup(board_node: Node3D, player_camera: Camera3D, ui_parent: Node = null) -> void:
	_board_node = board_node
	_player_camera = player_camera
	_ui_parent = ui_parent
	_ensure_materials()
	_ensure_engine()
	_scan_board_geometry()
	_ensure_camera()
	_ensure_runtime_nodes()
	_ensure_ui()
	if _ui_layer != null:
		_ui_layer.visible = false
	if _runtime_root != null:
		_runtime_root.visible = false


func enter_game() -> void:
	if _active or _rig_state == RigState.ENTERING or _board_node == null or not is_instance_valid(_board_node):
		return
	_ensure_materials()
	_ensure_engine()
	_scan_board_geometry()
	_ensure_camera()
	_ensure_runtime_nodes()
	_ensure_ui()

	_session_token += 1
	_active = true
	_busy = false
	_rmb_dragging = false
	_orbit_yaw = 0.0
	_orbit_pitch = 0.0
	_parallax_target = Vector2.ZERO
	_parallax_current = Vector2.ZERO
	_dramatic_zoom_target = 0.0
	_dramatic_zoom_current = 0.0
	_focus_offset_target = Vector3.ZERO
	_focus_offset_current = Vector3.ZERO
	_selected_sq = Vector2i(-1, -1)
	_legal_targets.clear()
	_hover_sq = Vector2i(-1, -1)
	_keyboard_cursor_visible = false
	_last_move_from = Vector2i(-1, -1)
	_last_move_to = Vector2i(-1, -1)

	if _engine != null and not _won:
		if _engine.has_method("reset_puzzle"):
			_engine.call("reset_puzzle")

	_hide_static_board_pieces()
	_runtime_root.visible = true
	_sync_all_pieces_immediate()
	_detect_black_side_orientation()
	_pick_initial_cursor()
	_refresh_check_and_focus()
	_rebuild_highlights()
	_refresh_status_ui()

	_prev_mouse_mode = Input.mouse_mode
	var guard := _modal_guard()
	if guard != null:
		guard.call("push_modal", MODAL_ID, Callable(self, "exit_game"), {"restore_mouse_mode": _prev_mouse_mode})
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if _player_camera != null and is_instance_valid(_player_camera):
		_trans_from_xform = _player_camera.global_transform
		_board_camera.cull_mask = _player_camera.cull_mask
		_board_camera.fov = _player_camera.fov
	else:
		_trans_from_xform = _compute_target_camera_xform().translated_local(Vector3(0.0, 0.18, 0.22))
		_board_camera.fov = BASE_FOV

	_board_camera.global_transform = _trans_from_xform
	_board_camera.current = true
	_trans_elapsed = 0.0
	_trans_duration = ENTER_DURATION
	_rig_state = RigState.ENTERING

	if _ui_layer != null:
		_ui_layer.visible = true


func _modal_guard() -> Node:
	return get_tree().root.get_node_or_null("WindowFocusMouseGuard") if is_inside_tree() else null


func _exit_tree() -> void:
	var guard := _modal_guard()
	if guard != null:
		guard.call("pop_modal", MODAL_ID)


func exit_game() -> void:
	var guard := _modal_guard()
	if not _active or _rig_state == RigState.EXITING or _rig_state == RigState.IDLE:
		if guard != null:
			guard.call("pop_modal", MODAL_ID)
		return
	_session_token += 1
	_busy = false
	_rmb_dragging = false
	_selected_sq = Vector2i(-1, -1)
	_legal_targets.clear()
	_hover_sq = Vector2i(-1, -1)
	_keyboard_cursor_visible = false
	_clear_highlights()
	if guard != null:
		guard.call("pop_modal", MODAL_ID)

	if _ui_layer != null:
		_ui_layer.visible = false

	if _board_camera != null and is_instance_valid(_board_camera) and _player_camera != null and is_instance_valid(_player_camera):
		_trans_from_xform = _board_camera.global_transform
		_trans_elapsed = 0.0
		_trans_duration = EXIT_DURATION
		_rig_state = RigState.EXITING
	else:
		_finish_exit()


func is_active() -> bool:
	return _active


func is_won() -> bool:
	return _won


func reset_game() -> void:
	if _engine == null:
		_ensure_engine()
	_session_token += 1
	_won = false
	_busy = false
	_selected_sq = Vector2i(-1, -1)
	_legal_targets.clear()
	_last_move_from = Vector2i(-1, -1)
	_last_move_to = Vector2i(-1, -1)
	_check_king_sq = Vector2i(-1, -1)
	_dramatic_zoom_target = 0.0
	_focus_offset_target = Vector3.ZERO
	if _engine != null and _engine.has_method("reset_puzzle"):
		_engine.call("reset_puzzle")
	if _active:
		_sync_all_pieces_immediate()
		_detect_black_side_orientation()
		_pick_initial_cursor()
		_refresh_check_and_focus()
		_rebuild_highlights()
		_refresh_status_ui()


func get_engine() -> RefCounted:
	_ensure_engine()
	return _engine


func _process(delta: float) -> void:
	if _rig_state == RigState.IDLE:
		return
	if _board_node == null or not is_instance_valid(_board_node) or _board_camera == null or not is_instance_valid(_board_camera):
		_finish_exit()
		return

	var smooth_k := clampf(delta * 9.0, 0.0, 1.0)
	_parallax_current = _parallax_current.lerp(_parallax_target, smooth_k)
	_dramatic_zoom_current = lerpf(_dramatic_zoom_current, _dramatic_zoom_target, clampf(delta * 5.0, 0.0, 1.0))
	_focus_offset_current = _focus_offset_current.lerp(_focus_offset_target, clampf(delta * 5.0, 0.0, 1.0))

	match _rig_state:
		RigState.ENTERING:
			_trans_elapsed += delta
			var t := clampf(_trans_elapsed / maxf(_trans_duration, 0.001), 0.0, 1.0)
			var ease_t := 1.0 - pow(1.0 - t, 3.0)
			var target_xform := _compute_target_camera_xform()
			_board_camera.global_transform = _interpolate_transform(_trans_from_xform, target_xform, ease_t)
			var start_fov := _player_camera.fov if (_player_camera != null and is_instance_valid(_player_camera)) else BASE_FOV
			_board_camera.fov = lerpf(start_fov, BASE_FOV, ease_t)
			if t >= 1.0:
				_rig_state = RigState.ACTIVE
		RigState.ACTIVE:
			_board_camera.global_transform = _compute_target_camera_xform()
			_board_camera.fov = lerpf(_board_camera.fov, BASE_FOV, smooth_k)
		RigState.EXITING:
			_trans_elapsed += delta
			var t := clampf(_trans_elapsed / maxf(_trans_duration, 0.001), 0.0, 1.0)
			var ease_t := 1.0 - pow(1.0 - t, 3.0)
			if _player_camera != null and is_instance_valid(_player_camera):
				_board_camera.global_transform = _interpolate_transform(_trans_from_xform, _player_camera.global_transform, ease_t)
				_board_camera.fov = lerpf(BASE_FOV, _player_camera.fov, ease_t)
			if t >= 1.0:
				_finish_exit()


func _unhandled_input(event: InputEvent) -> void:
	if not _active or _rig_state == RigState.EXITING:
		return

	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		match ke.physical_keycode:
			KEY_R:
				reset_game()
				get_viewport().set_input_as_handled()
				return
			KEY_UP, KEY_W:
				_move_keyboard_cursor(0, -1)
				get_viewport().set_input_as_handled()
				return
			KEY_DOWN, KEY_S:
				_move_keyboard_cursor(0, 1)
				get_viewport().set_input_as_handled()
				return
			KEY_LEFT, KEY_A:
				_move_keyboard_cursor(-1, 0)
				get_viewport().set_input_as_handled()
				return
			KEY_RIGHT, KEY_D:
				_move_keyboard_cursor(1, 0)
				get_viewport().set_input_as_handled()
				return
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_keyboard_cursor_visible = true
				_handle_square_click(_cursor_sq)
				get_viewport().set_input_as_handled()
				return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var vp := get_viewport()
		if vp != null:
			var sz := vp.get_visible_rect().size
			if sz.x > 1.0 and sz.y > 1.0:
				var norm := (mm.position / sz) * 2.0 - Vector2.ONE
				_parallax_target = norm.clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
		if _rmb_dragging:
			_orbit_yaw = clampf(_orbit_yaw - mm.relative.x * 0.0055, -MAX_YAW_OFFSET_RAD, MAX_YAW_OFFSET_RAD)
			_orbit_pitch = clampf(_orbit_pitch + mm.relative.y * 0.0045, MIN_PITCH_OFFSET_RAD, MAX_PITCH_OFFSET_RAD)
			get_viewport().set_input_as_handled()
			return
		if _rig_state == RigState.ACTIVE:
			var sq := _raycast_board_square(mm.position)
			if sq != _hover_sq:
				_hover_sq = sq
				if sq.x >= 0:
					_cursor_sq = sq
					_keyboard_cursor_visible = false
				_rebuild_highlights()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_dragging = mb.pressed
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if _rig_state == RigState.ACTIVE:
				var sq := _raycast_board_square(mb.position)
				_keyboard_cursor_visible = false
				_handle_square_click(sq)
				get_viewport().set_input_as_handled()
			return


func _finish_exit() -> void:
	_rig_state = RigState.IDLE
	_active = false
	_busy = false
	if _board_camera != null and is_instance_valid(_board_camera):
		_board_camera.current = false
	if _player_camera != null and is_instance_valid(_player_camera):
		_player_camera.current = true
	if _runtime_root != null and is_instance_valid(_runtime_root):
		_runtime_root.visible = false
	_restore_static_board_pieces()
	var guard := _modal_guard()
	if guard != null:
		guard.call("pop_modal", MODAL_ID)
	endgame_exited.emit(_won)


# ------------------------------------------------------------------------------
# Board-Bound Camera Rig Math (Relative to _board_node.global_transform)
# ------------------------------------------------------------------------------

func _compute_target_camera_xform() -> Transform3D:
	var board_span := _square_pitch * 8.0
	var base_dist := maxf(board_span * 1.62, 0.56)
	var dist := base_dist * (1.0 - _dramatic_zoom_current)

	var base_yaw := deg_to_rad(BASE_YAW_DEG) * (-_black_side_z_sign)
	var yaw := base_yaw + _orbit_yaw - _parallax_current.x * deg_to_rad(3.5)
	var pitch := deg_to_rad(BASE_PITCH_DEG) + _orbit_pitch + _parallax_current.y * deg_to_rad(2.2)
	pitch = clampf(pitch, deg_to_rad(28.0), deg_to_rad(74.0))

	var horiz := dist * cos(pitch)
	var height := dist * sin(pitch)
	var local_eye := _board_center_local + Vector3(
		sin(yaw) * horiz,
		height,
		_black_side_z_sign * cos(yaw) * horiz
	)
	var local_look := _board_center_local + Vector3(0.0, _square_pitch * 0.45, 0.0) + _focus_offset_current

	var board_xform := _board_node.global_transform
	var world_eye := board_xform * local_eye
	var world_look := board_xform * local_look
	var world_up := (board_xform.basis * Vector3.UP).normalized()
	if world_up.length_squared() < 0.001:
		world_up = Vector3.UP

	var forward := (world_look - world_eye).normalized()
	if absf(forward.dot(world_up)) > 0.995:
		world_up = (board_xform.basis * Vector3(0.0, 0.0, -_black_side_z_sign)).normalized()

	return Transform3D(Basis.looking_at(forward, world_up), world_eye)


func _interpolate_transform(a: Transform3D, b: Transform3D, weight: float) -> Transform3D:
	var qa := a.basis.orthonormalized().get_rotation_quaternion()
	var qb := b.basis.orthonormalized().get_rotation_quaternion()
	var q := qa.slerp(qb, weight)
	var pos := a.origin.lerp(b.origin, weight)
	return Transform3D(Basis(q), pos)


func _detect_black_side_orientation() -> void:
	var black_z_sum := 0.0
	var black_count := 0
	var white_z_sum := 0.0
	var white_count := 0
	var black_king_z := 0.0
	var has_bk := false
	var white_king_z := 0.0
	var has_wk := false

	for sq_var in _board_cache.keys():
		var sq: Vector2i = sq_var
		var info: Dictionary = _board_cache[sq]
		var lp: Vector3 = _square_pos.get(sq, _board_center_local)
		if info.get("color", "") == "b":
			black_z_sum += lp.z
			black_count += 1
			if info.get("type", "") == "K":
				black_king_z = lp.z
				has_bk = true
		elif info.get("color", "") == "w":
			white_z_sum += lp.z
			white_count += 1
			if info.get("type", "") == "K":
				white_king_z = lp.z
				has_wk = true

	if has_bk and has_wk and absf(black_king_z - white_king_z) > 0.005:
		_black_side_z_sign = 1.0 if black_king_z > white_king_z else -1.0
	elif black_count > 0 and white_count > 0:
		var bz := black_z_sum / float(black_count)
		var wz := white_z_sum / float(white_count)
		_black_side_z_sign = 1.0 if bz >= wz else -1.0
	else:
		_black_side_z_sign = -1.0


# ------------------------------------------------------------------------------
# Board Geometry Discovery (Sq_0_0..Sq_7_7 + Board_Plinth Fallback)
# ------------------------------------------------------------------------------

func _scan_board_geometry() -> void:
	_square_pos.clear()
	if _board_node == null or not is_instance_valid(_board_node):
		return

	var found_any := false
	var top_y_sum := 0.0
	var top_y_count := 0
	var sq_width_sample := 0.0

	for f in range(8):
		for r in range(8):
			var sq_node := _board_node.get_node_or_null("Sq_%d_%d" % [f, r]) as Node3D
			if sq_node != null:
				found_any = true
				var top_y := sq_node.position.y + 0.003
				if sq_node is MeshInstance3D:
					var mi := sq_node as MeshInstance3D
					if mi.mesh != null:
						var aabb := mi.mesh.get_aabb()
						top_y = sq_node.position.y + aabb.end.y * sq_node.scale.y
						if sq_width_sample <= 0.0:
							sq_width_sample = aabb.size.x * sq_node.scale.x
				_square_pos[Vector2i(f, r)] = Vector3(sq_node.position.x, top_y, sq_node.position.z)
				top_y_sum += top_y
				top_y_count += 1

	# Estimate pitch from found squares or Board_Plinth
	var pitch := 0.048
	var fallback_top_y := 0.020
	var fallback_center := Vector3.ZERO

	if found_any and _square_pos.has(Vector2i(0, 0)) and _square_pos.has(Vector2i(7, 0)):
		var p0: Vector3 = _square_pos[Vector2i(0, 0)]
		var p7: Vector3 = _square_pos[Vector2i(7, 0)]
		pitch = p0.distance_to(p7) / 7.0
	elif _board_node.get_node_or_null("Board_Plinth") is MeshInstance3D:
		var plinth := _board_node.get_node("Board_Plinth") as MeshInstance3D
		if plinth.mesh != null:
			var paabb := plinth.mesh.get_aabb()
			var usable := minf(paabb.size.x * plinth.scale.x, paabb.size.z * plinth.scale.z) * 0.80
			pitch = maxf(usable / 8.0, 0.02)
			fallback_top_y = plinth.position.y + paabb.end.y * plinth.scale.y + 0.004
			fallback_center = Vector3(plinth.position.x, 0.0, plinth.position.z)

	if top_y_count > 0:
		fallback_top_y = top_y_sum / float(top_y_count)

	_square_pitch = pitch
	_square_size = sq_width_sample if sq_width_sample > 0.005 else pitch * 0.95
	_board_top_y = fallback_top_y

	# Fill any missing squares gracefully
	for f in range(8):
		for r in range(8):
			var sq := Vector2i(f, r)
			if not _square_pos.has(sq):
				var lx := fallback_center.x + (float(f) - 3.5) * _square_pitch
				var lz := fallback_center.z + (float(r) - 3.5) * _square_pitch
				_square_pos[sq] = Vector3(lx, _board_top_y, lz)

	var center_sum := Vector3.ZERO
	for sq_var in _square_pos.keys():
		center_sum += _square_pos[sq_var] as Vector3
	_board_center_local = center_sum / 64.0
	_board_top_y = _board_center_local.y


func _raycast_board_square(screen_pos: Vector2) -> Vector2i:
	if _board_camera == null or not is_instance_valid(_board_camera) or _board_node == null or not is_instance_valid(_board_node):
		return Vector2i(-1, -1)
	var ray_orig_w := _board_camera.project_ray_origin(screen_pos)
	var ray_dir_w := _board_camera.project_ray_normal(screen_pos)

	var inv_board := _board_node.global_transform.affine_inverse()
	var orig_l := inv_board * ray_orig_w
	var dir_l := (inv_board.basis * ray_dir_w).normalized()

	if absf(dir_l.y) < 0.0001:
		return Vector2i(-1, -1)
	var t := (_board_top_y - orig_l.y) / dir_l.y
	if t <= 0.0:
		return Vector2i(-1, -1)

	var hit := orig_l + dir_l * t
	var best_sq := Vector2i(-1, -1)
	var best_dist_sq := (_square_pitch * 0.58) * (_square_pitch * 0.58)
	for sq_var in _square_pos.keys():
		var sq: Vector2i = sq_var
		var sp: Vector3 = _square_pos[sq]
		var dx := hit.x - sp.x
		var dz := hit.z - sp.z
		var d2 := dx * dx + dz * dz
		if d2 <= best_dist_sq:
			best_dist_sq = d2
			best_sq = sq
	return best_sq


# ------------------------------------------------------------------------------
# Static Decorative Pieces Management
# ------------------------------------------------------------------------------

func _hide_static_board_pieces() -> void:
	_restore_static_board_pieces()
	if _board_node == null or not is_instance_valid(_board_node):
		return
	for child in _board_node.get_children():
		if not (child is Node3D):
			continue
		var cname: String = child.name
		if cname == "Board_Plinth" or cname.begins_with("Board_Frame_") or cname.begins_with("Sq_"):
			continue
		if cname == "Interactable" or cname == "ChessMiniGameRuntime":
			continue
		var n3d := child as Node3D
		_hidden_static_nodes.append({"node": n3d, "visible": n3d.visible})
		n3d.visible = false


func _restore_static_board_pieces() -> void:
	for entry in _hidden_static_nodes:
		var n3d: Node3D = entry.get("node", null) as Node3D
		if n3d != null and is_instance_valid(n3d):
			n3d.visible = bool(entry.get("visible", true))
	_hidden_static_nodes.clear()


# ------------------------------------------------------------------------------
# Interaction & Move Flow
# ------------------------------------------------------------------------------

func _move_keyboard_cursor(screen_dx: int, screen_dy: int) -> void:
	# Orient screen-space arrow/WASD directions relative to which side the camera overlooks
	var df := screen_dx if _black_side_z_sign > 0.0 else -screen_dx
	var dr := screen_dy if _black_side_z_sign > 0.0 else -screen_dy
	_cursor_sq = Vector2i(
		clampi(_cursor_sq.x + df, 0, 7),
		clampi(_cursor_sq.y + dr, 0, 7)
	)
	_keyboard_cursor_visible = true
	_hover_sq = _cursor_sq
	_rebuild_highlights()


func _pick_initial_cursor() -> void:
	# Default keyboard cursor to Black Knight if present, else any Black piece
	for sq_var in _board_cache.keys():
		var sq: Vector2i = sq_var
		var info: Dictionary = _board_cache[sq]
		if info.get("color", "") == "b" and info.get("type", "") == "N":
			_cursor_sq = sq
			return
	for sq_var in _board_cache.keys():
		var sq: Vector2i = sq_var
		var info: Dictionary = _board_cache[sq]
		if info.get("color", "") == "b":
			_cursor_sq = sq
			return
	_cursor_sq = Vector2i(3, 3)


func _handle_square_click(sq: Vector2i) -> void:
	if _busy or _won or _engine == null:
		return
	if _engine_is_defeat():
		return
	if sq.x < 0 or sq.y < 0:
		_selected_sq = Vector2i(-1, -1)
		_legal_targets.clear()
		_rebuild_highlights()
		return

	# If a legal destination is clicked, execute player move
	if _selected_sq.x >= 0 and _legal_targets.has(sq):
		_execute_player_move(_selected_sq, sq)
		return

	# Otherwise try selecting a Black piece
	var piece_info: Dictionary = _board_cache.get(sq, {})
	if piece_info.get("valid", false) and piece_info.get("color", "") == "b" and _is_black_turn():
		if _selected_sq == sq:
			_selected_sq = Vector2i(-1, -1)
			_legal_targets.clear()
		else:
			_selected_sq = sq
			_legal_targets = _query_legal_moves(sq)
		_rebuild_highlights()
	else:
		_selected_sq = Vector2i(-1, -1)
		_legal_targets.clear()
		_rebuild_highlights()


func _execute_player_move(from_sq: Vector2i, to_sq: Vector2i) -> void:
	if _engine == null or not _engine.has_method("try_player_move"):
		return
	var moving_info: Dictionary = _board_cache.get(from_sq, {})
	var res: Variant = _engine.call("try_player_move", from_sq, to_sq)
	if not _is_move_accepted(res):
		_selected_sq = Vector2i(-1, -1)
		_legal_targets.clear()
		_rebuild_highlights()
		return

	_busy = true
	_selected_sq = Vector2i(-1, -1)
	_legal_targets.clear()
	_last_move_from = from_sq
	_last_move_to = to_sq

	var token := _session_token
	var is_knight: bool = moving_info.get("type", "") == "N"
	_animate_piece_move(from_sq, to_sq, is_knight)
	_refresh_check_and_focus()
	_rebuild_highlights()
	_refresh_status_ui()

	var move_wait := KNIGHT_JUMP_DURATION if is_knight else PIECE_SLIDE_DURATION
	await get_tree().create_timer(move_wait + 0.04).timeout
	if token != _session_token or not is_inside_tree() or not _active:
		return

	_sync_all_pieces_immediate()

	if _engine_is_victory():
		_on_player_victory()
		return
	if _engine_is_defeat():
		_busy = false
		_refresh_check_and_focus()
		_rebuild_highlights()
		_refresh_status_ui()
		return

	# Trigger AI reply if it is now White's turn
	if not _is_black_turn():
		_refresh_status_ui()
		await get_tree().create_timer(AI_THINK_DELAY).timeout
		if token != _session_token or not is_inside_tree() or not _active:
			return
		_execute_ai_reply(token)
	else:
		_busy = false
		_refresh_check_and_focus()
		_rebuild_highlights()
		_refresh_status_ui()


func _execute_ai_reply(token: int) -> void:
	if _engine == null or not _engine.has_method("compute_ai_reply"):
		_busy = false
		return

	var prev_state := _board_cache.duplicate(true)
	var reply: Variant = _engine.call("compute_ai_reply")
	var new_state := _read_engine_board()

	var ai_from := Vector2i(-1, -1)
	var ai_to := Vector2i(-1, -1)
	if reply is Dictionary:
		var d: Dictionary = reply
		if d.has("from") and d["from"] is Vector2i:
			ai_from = d["from"]
		if d.has("to") and d["to"] is Vector2i:
			ai_to = d["to"]
	elif reply is Array and (reply as Array).size() >= 2:
		var arr: Array = reply
		if arr[0] is Vector2i and arr[1] is Vector2i:
			ai_from = arr[0]
			ai_to = arr[1]

	# Fallback diff detection if engine didn't return explicit from/to
	if ai_from.x < 0 or ai_to.x < 0:
		var diff := _diff_single_move(prev_state, new_state, "w")
		ai_from = diff.get("from", Vector2i(-1, -1))
		ai_to = diff.get("to", Vector2i(-1, -1))

	if ai_from.x >= 0 and ai_to.x >= 0 and ai_from != ai_to:
		var moving_info: Dictionary = prev_state.get(ai_from, {})
		var is_knight: bool = moving_info.get("type", "") == "N"
		_last_move_from = ai_from
		_last_move_to = ai_to
		_animate_piece_move(ai_from, ai_to, is_knight)
		_rebuild_highlights()

		var move_wait := KNIGHT_JUMP_DURATION if is_knight else PIECE_SLIDE_DURATION
		await get_tree().create_timer(move_wait + 0.04).timeout
		if token != _session_token or not is_inside_tree() or not _active:
			return

	_sync_all_pieces_immediate()

	if _engine_is_victory():
		_on_player_victory()
		return

	_busy = false
	_refresh_check_and_focus()
	_rebuild_highlights()
	_refresh_status_ui()


func _on_player_victory() -> void:
	_won = true
	_busy = false
	_selected_sq = Vector2i(-1, -1)
	_legal_targets.clear()
	_refresh_check_and_focus()
	_dramatic_zoom_target = 0.18
	_rebuild_highlights()
	_refresh_status_ui()
	endgame_won.emit()


# ------------------------------------------------------------------------------
# 3D Piece Spawning & Animations
# ------------------------------------------------------------------------------

func _sync_all_pieces_immediate() -> void:
	if _pieces_root == null or not is_instance_valid(_pieces_root):
		return
	for child in _pieces_root.get_children():
		child.queue_free()
	_piece_nodes.clear()
	_board_cache = _read_engine_board()

	for sq_var in _board_cache.keys():
		var sq: Vector2i = sq_var
		var info: Dictionary = _board_cache[sq]
		if not info.get("valid", false):
			continue
		var piece := _build_piece_node(str(info["color"]), str(info["type"]))
		piece.position = _square_pos.get(sq, _board_center_local)
		_pieces_root.add_child(piece)
		_piece_nodes[sq] = piece


func _animate_piece_move(from_sq: Vector2i, to_sq: Vector2i, is_knight: bool) -> void:
	# Lift-and-fade any captured piece at destination
	if _piece_nodes.has(to_sq):
		var captured: Node3D = _piece_nodes[to_sq] as Node3D
		_piece_nodes.erase(to_sq)
		if captured != null and is_instance_valid(captured):
			_animate_capture_fade(captured)

	var mover: Node3D = _piece_nodes.get(from_sq, null) as Node3D
	if mover == null or not is_instance_valid(mover):
		_sync_all_pieces_immediate()
		return

	_piece_nodes.erase(from_sq)
	_piece_nodes[to_sq] = mover

	var start_pos: Vector3 = _square_pos.get(from_sq, mover.position)
	var end_pos: Vector3 = _square_pos.get(to_sq, mover.position)
	var dur := KNIGHT_JUMP_DURATION if is_knight else PIECE_SLIDE_DURATION
	var arc_h := _square_pitch * (1.45 if is_knight else 0.18)

	var tw := mover.create_tween()
	tw.tween_method(
		func(t: float) -> void:
			if not is_instance_valid(mover):
				return
			var ease_xz := 1.0 - pow(1.0 - t, 3.0) if not is_knight else (t * t * (3.0 - 2.0 * t))
			var p := start_pos.lerp(end_pos, ease_xz)
			p.y += sin(t * PI) * arc_h
			mover.position = p
			if is_knight:
				mover.rotation.x = sin(t * PI) * 0.14
	, 0.0, 1.0, dur)
	tw.tween_callback(func() -> void:
		if is_instance_valid(mover):
			mover.position = end_pos
			mover.rotation.x = 0.0
	)


func _animate_capture_fade(node: Node3D) -> void:
	var start_pos := node.position
	var lift := _square_pitch * 0.95
	var mats: Array[StandardMaterial3D] = []
	for child in node.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			var src_mat := mi.material_override as StandardMaterial3D
			if src_mat != null:
				var dup := src_mat.duplicate() as StandardMaterial3D
				dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mi.material_override = dup
				mats.append(dup)

	var tw := node.create_tween()
	tw.tween_method(
		func(t: float) -> void:
			if not is_instance_valid(node):
				return
			var ease_t := 1.0 - pow(1.0 - t, 2.0)
			node.position = start_pos + Vector3(0.0, lift * ease_t, 0.0)
			node.rotation.y = ease_t * 0.85
			var s := lerpf(1.0, 0.72, ease_t)
			node.scale = Vector3(s, s, s)
			var alpha := clampf(1.0 - t, 0.0, 1.0)
			for m in mats:
				var c := m.albedo_color
				c.a = alpha
				m.albedo_color = c
	, 0.0, 1.0, CAPTURE_FADE_DURATION)
	tw.tween_callback(func() -> void:
		if is_instance_valid(node):
			node.queue_free()
	)


func _build_piece_node(color_code: String, piece_type: String) -> Node3D:
	var root := Node3D.new()
	root.name = "%s_%s" % [color_code, piece_type]
	var mat := _mat_black if color_code == "b" else _mat_white
	var u := _square_pitch / 0.048 # 1.0 at standard scene scale

	match piece_type:
		"K":
			_add_cyl(root, 0.0155 * u, 0.0165 * u, 0.008 * u, Vector3(0, 0.004 * u, 0), mat)
			_add_cyl(root, 0.0120 * u, 0.0145 * u, 0.006 * u, Vector3(0, 0.011 * u, 0), mat)
			_add_cyl(root, 0.0075 * u, 0.0115 * u, 0.044 * u, Vector3(0, 0.036 * u, 0), mat)
			_add_cyl(root, 0.0125 * u, 0.0090 * u, 0.008 * u, Vector3(0, 0.062 * u, 0), mat)
			_add_cyl(root, 0.0110 * u, 0.0130 * u, 0.010 * u, Vector3(0, 0.071 * u, 0), mat)
			_add_sphere(root, 0.0085 * u, Vector3(0, 0.078 * u, 0), mat)
			_add_box(root, Vector3(0.0042, 0.015, 0.0042) * u, Vector3(0, 0.091 * u, 0), mat)
			_add_box(root, Vector3(0.013, 0.0042, 0.0042) * u, Vector3(0, 0.093 * u, 0), mat)
		"Q":
			_add_cyl(root, 0.0150 * u, 0.0160 * u, 0.008 * u, Vector3(0, 0.004 * u, 0), mat)
			_add_cyl(root, 0.0115 * u, 0.0140 * u, 0.006 * u, Vector3(0, 0.011 * u, 0), mat)
			_add_cyl(root, 0.0072 * u, 0.0112 * u, 0.040 * u, Vector3(0, 0.034 * u, 0), mat)
			_add_cyl(root, 0.0130 * u, 0.0082 * u, 0.010 * u, Vector3(0, 0.059 * u, 0), mat)
			_add_torus(root, 0.0095 * u, 0.0135 * u, Vector3(0, 0.066 * u, 0), mat)
			_add_sphere(root, 0.0072 * u, Vector3(0, 0.071 * u, 0), mat)
			_add_sphere(root, 0.0036 * u, Vector3(0, 0.080 * u, 0), mat)
		"R":
			_add_cyl(root, 0.0145 * u, 0.0155 * u, 0.008 * u, Vector3(0, 0.004 * u, 0), mat)
			_add_cyl(root, 0.0105 * u, 0.0128 * u, 0.038 * u, Vector3(0, 0.027 * u, 0), mat)
			_add_cyl(root, 0.0135 * u, 0.0110 * u, 0.010 * u, Vector3(0, 0.051 * u, 0), mat)
			var m_off := 0.0082 * u
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_add_box(root, Vector3(0.0055, 0.009, 0.0055) * u, Vector3(sx * m_off, 0.060 * u, sz * m_off), mat)
		"B":
			_add_cyl(root, 0.0140 * u, 0.0150 * u, 0.008 * u, Vector3(0, 0.004 * u, 0), mat)
			_add_cyl(root, 0.0070 * u, 0.0115 * u, 0.036 * u, Vector3(0, 0.026 * u, 0), mat)
			_add_cyl(root, 0.0105 * u, 0.0085 * u, 0.006 * u, Vector3(0, 0.047 * u, 0), mat)
			var mitre := _add_sphere(root, 0.0095 * u, Vector3(0, 0.060 * u, 0), mat)
			mitre.scale = Vector3(0.92, 1.38, 0.92)
			_add_sphere(root, 0.0034 * u, Vector3(0, 0.075 * u, 0), mat)
		"N":
			var is_prize_black_knight := (color_code == "b")
			_add_cyl(root, 0.0145 * u, 0.0158 * u, 0.008 * u, Vector3(0, 0.004 * u, 0), mat)
			if is_prize_black_knight:
				# Antique-brass accent rim around base & collar so Black Knight stands out as the prize
				_add_torus(root, 0.0132 * u, 0.0168 * u, Vector3(0, 0.0085 * u, 0), _mat_brass)
				_add_cyl(root, 0.0124 * u, 0.0132 * u, 0.0045 * u, Vector3(0, 0.0125 * u, 0), _mat_brass)
			else:
				_add_cyl(root, 0.0118 * u, 0.0130 * u, 0.005 * u, Vector3(0, 0.011 * u, 0), mat)
			# Sculpted arched neck
			var neck := _add_box(root, Vector3(0.013, 0.034, 0.017) * u, Vector3(0, 0.031 * u, 0.002 * u), mat)
			neck.rotation_degrees.x = -12.0
			# Horse head & tapered snout
			var head := _add_box(root, Vector3(0.0125, 0.014, 0.025) * u, Vector3(0, 0.052 * u, -0.005 * u), mat)
			head.rotation_degrees.x = 18.0
			var snout := _add_box(root, Vector3(0.0092, 0.0095, 0.012) * u, Vector3(0, 0.048 * u, -0.016 * u), mat)
			snout.rotation_degrees.x = 24.0
			# Horse-head crest / mane ridge along the back of neck
			var crest_mat := _mat_brass if is_prize_black_knight else mat
			var crest := _add_box(root, Vector3(0.0042, 0.032, 0.0085) * u, Vector3(0, 0.041 * u, 0.0095 * u), crest_mat)
			crest.rotation_degrees.x = -14.0
			var crown_crest := _add_box(root, Vector3(0.0045, 0.010, 0.013) * u, Vector3(0, 0.060 * u, 0.002 * u), crest_mat)
			crown_crest.rotation_degrees.x = 8.0
			# Pointed ears
			var ear_l := _add_box(root, Vector3(0.0036, 0.010, 0.0042) * u, Vector3(-0.0045 * u, 0.063 * u, 0.003 * u), mat)
			ear_l.rotation_degrees = Vector3(-10.0, 0.0, 10.0)
			var ear_r := _add_box(root, Vector3(0.0036, 0.010, 0.0042) * u, Vector3(0.0045 * u, 0.063 * u, 0.003 * u), mat)
			ear_r.rotation_degrees = Vector3(-10.0, 0.0, -10.0)
			# Orient knight to face opponent side
			if color_code == "b" and _black_side_z_sign < 0.0:
				root.rotation.y = PI
			elif color_code == "w" and _black_side_z_sign > 0.0:
				root.rotation.y = PI
		_: # "P" Pawn
			_add_cyl(root, 0.0122 * u, 0.0134 * u, 0.007 * u, Vector3(0, 0.0035 * u, 0), mat)
			_add_cyl(root, 0.0062 * u, 0.0102 * u, 0.025 * u, Vector3(0, 0.0195 * u, 0), mat)
			_add_cyl(root, 0.0084 * u, 0.0074 * u, 0.004 * u, Vector3(0, 0.034 * u, 0), mat)
			_add_sphere(root, 0.0082 * u, Vector3(0, 0.043 * u, 0), mat)

	return root


func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	m.radial_segments = 16
	m.rings = 1
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 16
	m.rings = 8
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = sz
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_torus(parent: Node3D, inner_r: float, outer_r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := TorusMesh.new()
	m.inner_radius = inner_r
	m.outer_radius = outer_r
	m.rings = 18
	m.ring_segments = 10
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


# ------------------------------------------------------------------------------
# Diegetic 3D Board Highlights
# ------------------------------------------------------------------------------

func _clear_highlights() -> void:
	if _highlights_root == null or not is_instance_valid(_highlights_root):
		return
	for child in _highlights_root.get_children():
		child.queue_free()


func _rebuild_highlights() -> void:
	_clear_highlights()
	if _highlights_root == null or not is_instance_valid(_highlights_root) or not _active:
		return

	var y_lift := 0.0014

	# Subtle last-move markers
	if _last_move_from.x >= 0:
		_spawn_square_plate(_last_move_from, _square_size * 0.92, y_lift * 0.6, _mat_hl_last)
	if _last_move_to.x >= 0:
		_spawn_square_plate(_last_move_to, _square_size * 0.92, y_lift * 0.6, _mat_hl_last)

	# Crimson ring on checked / mated king
	if _check_king_sq.x >= 0:
		_spawn_square_ring(_check_king_sq, _square_size * 0.44, _square_size * 0.34, y_lift * 1.1, _mat_hl_capture)

	# Selected piece: antique-gold frame
	if _selected_sq.x >= 0:
		_spawn_square_frame(_selected_sq, _square_size * 0.96, _square_size * 0.09, y_lift * 1.3, _mat_hl_select)

	# Legal move targets: soft emerald dot for empty, crimson ring for capture
	for target_sq in _legal_targets:
		var occ: Dictionary = _board_cache.get(target_sq, {})
		if occ.get("valid", false) and occ.get("color", "") == "w":
			_spawn_square_ring(target_sq, _square_size * 0.43, _square_size * 0.33, y_lift * 1.25, _mat_hl_capture)
		else:
			_spawn_move_disc(target_sq, _square_size * 0.19, y_lift * 1.2, _mat_hl_move)

	# Hover / keyboard cursor frame
	var active_hover := _cursor_sq if _keyboard_cursor_visible else _hover_sq
	if active_hover.x >= 0 and active_hover != _selected_sq:
		_spawn_square_frame(active_hover, _square_size * 0.94, _square_size * 0.06, y_lift * 1.4, _mat_hl_hover)


func _spawn_square_frame(sq: Vector2i, outer: float, thickness: float, y_offset: float, mat: Material) -> void:
	if not _square_pos.has(sq):
		return
	var base_p: Vector3 = (_square_pos[sq] as Vector3) + Vector3(0.0, y_offset, 0.0)
	var half := (outer - thickness) * 0.5
	var h := 0.0014
	_add_box(_highlights_root, Vector3(outer, h, thickness), base_p + Vector3(0.0, 0.0, -half), mat)
	_add_box(_highlights_root, Vector3(outer, h, thickness), base_p + Vector3(0.0, 0.0, half), mat)
	_add_box(_highlights_root, Vector3(thickness, h, outer - thickness * 2.0), base_p + Vector3(-half, 0.0, 0.0), mat)
	_add_box(_highlights_root, Vector3(thickness, h, outer - thickness * 2.0), base_p + Vector3(half, 0.0, 0.0), mat)


func _spawn_square_ring(sq: Vector2i, outer_r: float, inner_r: float, y_offset: float, mat: Material) -> void:
	if not _square_pos.has(sq):
		return
	var base_p: Vector3 = (_square_pos[sq] as Vector3) + Vector3(0.0, y_offset, 0.0)
	var ring := _add_torus(_highlights_root, inner_r, outer_r, base_p, mat)
	ring.scale = Vector3(1.0, 0.25, 1.0)


func _spawn_move_disc(sq: Vector2i, radius: float, y_offset: float, mat: Material) -> void:
	if not _square_pos.has(sq):
		return
	var base_p: Vector3 = (_square_pos[sq] as Vector3) + Vector3(0.0, y_offset, 0.0)
	_add_cyl(_highlights_root, radius, radius, 0.0014, base_p, mat)


func _spawn_square_plate(sq: Vector2i, sz: float, y_offset: float, mat: Material) -> void:
	if not _square_pos.has(sq):
		return
	var base_p: Vector3 = (_square_pos[sq] as Vector3) + Vector3(0.0, y_offset, 0.0)
	_add_box(_highlights_root, Vector3(sz, 0.0008, sz), base_p, mat)


# ------------------------------------------------------------------------------
# Minimalist Edge UI (Dark-Glass Micro-Bars matching UiTheme.gd)
# ------------------------------------------------------------------------------

func _ensure_ui() -> void:
	if _ui_layer != null and is_instance_valid(_ui_layer):
		return
	_font = UiTheme.make_font()
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "ChessMiniGameHud"
	_ui_layer.layer = 20

	var target_parent: Node = _ui_parent if (_ui_parent != null and is_instance_valid(_ui_parent)) else self
	target_parent.add_child(_ui_layer)

	_ui_root = Control.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_ui_root)

	# Top center micro-bar (status only — zero text walls)
	var top_center := CenterContainer.new()
	top_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_center.offset_top = 18.0
	top_center.offset_bottom = 64.0
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(top_center)

	_top_panel = PanelContainer.new()
	_top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_panel.add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.PANEL_BG_DEEP, 3, Vector2(20, 8), 3, 0, UiTheme.ACCENT))
	top_center.add_child(_top_panel)

	_status_label = Label.new()
	_status_label.text = "轮到黑方 · 两步将死"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_status_label, _font, 16, UiTheme.TEXT_MAIN, 3)
	_top_panel.add_child(_status_label)

	# Bottom center compact action buttons
	var bot_center := CenterContainer.new()
	bot_center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_center.offset_top = -62.0
	bot_center.offset_bottom = -18.0
	bot_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(bot_center)

	_bottom_panel = HBoxContainer.new()
	_bottom_panel.add_theme_constant_override("separation", 12)
	_bottom_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_center.add_child(_bottom_panel)

	_reset_btn = Button.new()
	_reset_btn.text = "重置 [R]"
	_reset_btn.focus_mode = Control.FOCUS_NONE
	UiTheme.style_button(_reset_btn, _font, 14)
	_reset_btn.pressed.connect(reset_game)
	_bottom_panel.add_child(_reset_btn)

	_exit_btn = Button.new()
	_exit_btn.text = "离开 [ESC]"
	_exit_btn.focus_mode = Control.FOCUS_NONE
	UiTheme.style_button(_exit_btn, _font, 14)
	_exit_btn.pressed.connect(exit_game)
	_bottom_panel.add_child(_exit_btn)


func _refresh_status_ui() -> void:
	if _status_label == null or _top_panel == null:
		return

	var text := "轮到黑方 · 两步将死"
	var accent := UiTheme.ACCENT
	var text_col := UiTheme.TEXT_MAIN

	if _won or _engine_is_victory():
		text = "将死！黑马已松动"
		accent = Color(0.95, 0.78, 0.36)
		text_col = UiTheme.ACCENT
	elif _engine_is_defeat():
		text = "未能将死 · 按 R 重置"
		accent = UiTheme.DANGER
		text_col = UiTheme.WARN
	elif _is_status_check():
		text = "将军"
		accent = UiTheme.DANGER
		text_col = UiTheme.WARN
	elif not _is_black_turn():
		text = "白方应对中…"
		accent = UiTheme.ACCENT_SOFT
		text_col = UiTheme.TEXT_MUTED
	else:
		if _engine != null and _engine.has_method("get_puzzle_title"):
			var title := str(_engine.call("get_puzzle_title")).strip_edges()
			if not title.is_empty() and title.length() <= 14:
				text = "轮到黑方 · %s" % title

	_status_label.text = text
	_status_label.add_theme_color_override("font_color", text_col)
	_top_panel.add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.PANEL_BG_DEEP, 3, Vector2(20, 8), 3, 0, accent))


func _refresh_check_and_focus() -> void:
	_check_king_sq = Vector2i(-1, -1)
	if _won or _engine_is_victory():
		_check_king_sq = _find_piece_square("w", "K")
		_dramatic_zoom_target = 0.18
		var prize_sq := _find_piece_square("b", "N")
		if prize_sq.x >= 0 and _square_pos.has(prize_sq):
			_focus_offset_target = ((_square_pos[prize_sq] as Vector3) - _board_center_local) * 0.25
		return

	if _is_status_check():
		var target_color := "w" if not _is_black_turn() else "b"
		_check_king_sq = _find_piece_square(target_color, "K")
		_dramatic_zoom_target = 0.10
		if _check_king_sq.x >= 0 and _square_pos.has(_check_king_sq):
			_focus_offset_target = ((_square_pos[_check_king_sq] as Vector3) - _board_center_local) * 0.18
	else:
		_dramatic_zoom_target = 0.0
		_focus_offset_target = Vector3.ZERO


func _find_piece_square(color_code: String, piece_type: String) -> Vector2i:
	for sq_var in _board_cache.keys():
		var sq: Vector2i = sq_var
		var info: Dictionary = _board_cache[sq]
		if info.get("color", "") == color_code and info.get("type", "") == piece_type:
			return sq
	return Vector2i(-1, -1)


# ------------------------------------------------------------------------------
# Materials, Camera & Runtime Containers
# ------------------------------------------------------------------------------

func _ensure_materials() -> void:
	if _mat_white != null:
		return

	_mat_white = StandardMaterial3D.new()
	_mat_white.albedo_color = Color(0.92, 0.88, 0.79, 1.0)
	_mat_white.roughness = 0.24
	_mat_white.metallic = 0.04
	_mat_white.clearcoat_enabled = true
	_mat_white.clearcoat = 0.35
	_mat_white.clearcoat_roughness = 0.18

	_mat_black = StandardMaterial3D.new()
	_mat_black.albedo_color = Color(0.11, 0.105, 0.125, 1.0)
	_mat_black.roughness = 0.22
	_mat_black.metallic = 0.14
	_mat_black.clearcoat_enabled = true
	_mat_black.clearcoat = 0.45
	_mat_black.clearcoat_roughness = 0.16

	_mat_brass = StandardMaterial3D.new()
	_mat_brass.albedo_color = Color(0.84, 0.65, 0.30, 1.0)
	_mat_brass.metallic = 0.85
	_mat_brass.roughness = 0.28
	_mat_brass.emission_enabled = true
	_mat_brass.emission = Color(0.32, 0.21, 0.06, 1.0)
	_mat_brass.emission_energy_multiplier = 0.45

	_mat_hl_select = _make_highlight_mat(Color(0.96, 0.76, 0.32, 0.90), 0.75)
	_mat_hl_move = _make_highlight_mat(Color(0.28, 0.86, 0.56, 0.78), 0.55)
	_mat_hl_capture = _make_highlight_mat(Color(0.95, 0.24, 0.22, 0.88), 0.80)
	_mat_hl_hover = _make_highlight_mat(Color(0.96, 0.90, 0.74, 0.52), 0.35)
	_mat_hl_last = _make_highlight_mat(Color(0.88, 0.68, 0.30, 0.22), 0.18)


func _make_highlight_mat(col: Color, emit_strength: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = Color(col.r, col.g, col.b, 1.0)
	m.emission_energy_multiplier = emit_strength
	m.no_depth_test = false
	return m


func _ensure_camera() -> void:
	if _board_camera != null and is_instance_valid(_board_camera):
		return
	_board_camera = Camera3D.new()
	_board_camera.name = "ChessboardRigCamera"
	_board_camera.fov = BASE_FOV
	_board_camera.near = 0.03
	_board_camera.far = 120.0
	_board_camera.current = false
	add_child(_board_camera)


func _ensure_runtime_nodes() -> void:
	if _board_node == null or not is_instance_valid(_board_node):
		return
	if _runtime_root != null and is_instance_valid(_runtime_root):
		return
	_runtime_root = Node3D.new()
	_runtime_root.name = "ChessMiniGameRuntime"
	_board_node.add_child(_runtime_root)

	_highlights_root = Node3D.new()
	_highlights_root.name = "Highlights"
	_runtime_root.add_child(_highlights_root)

	_pieces_root = Node3D.new()
	_pieces_root.name = "Pieces"
	_runtime_root.add_child(_pieces_root)


# ------------------------------------------------------------------------------
# ChessEndgameEngine Dynamic Contract Adapters
# ------------------------------------------------------------------------------

func _ensure_engine() -> void:
	if _engine != null:
		return
	var script_res: Resource = load(ENGINE_SCRIPT_PATH)
	if script_res is Script:
		var inst: Variant = (script_res as Script).new()
		if inst is RefCounted:
			_engine = inst as RefCounted


func _read_engine_board() -> Dictionary:
	var out: Dictionary = {}
	if _engine == null:
		return out

	if _engine.has_method("get_board_state"):
		var raw_state: Variant = _engine.call("get_board_state")
		if raw_state is Dictionary:
			var d: Dictionary = raw_state
			for k in d.keys():
				var sq := _parse_square_key(k)
				if sq.x >= 0:
					var parsed := _parse_piece(d[k])
					if parsed.get("valid", false):
						out[sq] = parsed
			if not out.is_empty():
				return out

	if _engine.has_method("get_piece_at"):
		for f in range(8):
			for r in range(8):
				var sq := Vector2i(f, r)
				var parsed := _parse_piece(_engine.call("get_piece_at", sq))
				if parsed.get("valid", false):
					out[sq] = parsed
	return out


func _parse_square_key(k: Variant) -> Vector2i:
	if k is Vector2i:
		var v: Vector2i = k
		if v.x >= 0 and v.x < 8 and v.y >= 0 and v.y < 8:
			return v
		return Vector2i(-1, -1)
	if k is String:
		var s := (k as String).strip_edges().to_lower()
		if s.length() == 2 and s[0] >= "a" and s[0] <= "h" and s[1] >= "1" and s[1] <= "8":
			return Vector2i(s.unicode_at(0) - "a".unicode_at(0), int(s[1]) - 1)
	return Vector2i(-1, -1)


func _parse_piece(raw: Variant) -> Dictionary:
	if raw == null:
		return {"valid": false}
	if raw is String:
		var s := (raw as String).strip_edges()
		if s.is_empty() or s == ".":
			return {"valid": false}
		if s.length() == 2:
			var c := s[0].to_lower()
			var t := s[1].to_upper()
			if (c == "b" or c == "w") and t in ["K", "Q", "R", "B", "N", "P"]:
				return {"valid": true, "color": c, "type": t}
		if s.length() == 1:
			var t1 := s.to_upper()
			if t1 in ["K", "Q", "R", "B", "N", "P"]:
				var c1 := "w" if s == t1 else "b"
				return {"valid": true, "color": c1, "type": t1}
		var sl := s.to_lower()
		var col := "b" if sl.contains("black") else ("w" if sl.contains("white") else "")
		var typ := _normalize_piece_type(sl)
		if not col.is_empty() and not typ.is_empty():
			return {"valid": true, "color": col, "type": typ}
	elif raw is Dictionary:
		var d: Dictionary = raw
		var col_raw := str(d.get("color", d.get("side", d.get("team", "")))).to_lower()
		var col := "b" if (col_raw == "b" or col_raw == "black") else ("w" if (col_raw == "w" or col_raw == "white") else "")
		var typ := _normalize_piece_type(str(d.get("type", d.get("kind", d.get("piece", "")))))
		if not col.is_empty() and not typ.is_empty():
			return {"valid": true, "color": col, "type": typ}
	return {"valid": false}


func _normalize_piece_type(s: String) -> String:
	var u := s.strip_edges().to_upper()
	if u in ["K", "Q", "R", "B", "N", "P"]:
		return u
	if u.contains("KING"):
		return "K"
	if u.contains("QUEEN"):
		return "Q"
	if u.contains("ROOK"):
		return "R"
	if u.contains("BISHOP"):
		return "B"
	if u.contains("KNIGHT"):
		return "N"
	if u.contains("PAWN"):
		return "P"
	return ""


func _query_legal_moves(sq: Vector2i) -> Array[Vector2i]:
	var moves: Array[Vector2i] = []
	if _engine == null or not _engine.has_method("get_legal_moves"):
		return moves
	var raw: Variant = _engine.call("get_legal_moves", sq)
	if raw is Array:
		for item in (raw as Array):
			if item is Vector2i:
				moves.append(item as Vector2i)
			elif item is Dictionary:
				var d: Dictionary = item
				var dst: Variant = d.get("to", d.get("target", Vector2i(-1, -1)))
				if dst is Vector2i and (dst as Vector2i).x >= 0:
					moves.append(dst as Vector2i)
	return moves


func _is_move_accepted(res: Variant) -> bool:
	if res is bool:
		return res
	if res is Dictionary:
		var d: Dictionary = res
		return bool(d.get("ok", d.get("valid", d.get("success", d.get("moved", false)))))
	return false


func _is_black_turn() -> bool:
	if _engine == null or not _engine.has_method("get_turn"):
		return true
	var t := str(_engine.call("get_turn")).strip_edges().to_lower()
	return t == "b" or t == "black"


func _engine_is_victory() -> bool:
	if _engine != null and _engine.has_method("is_player_victory"):
		return bool(_engine.call("is_player_victory"))
	return false


func _engine_is_defeat() -> bool:
	if _engine != null and _engine.has_method("is_player_defeat"):
		return bool(_engine.call("is_player_defeat"))
	return false


func _is_status_check() -> bool:
	if _engine == null or not _engine.has_method("get_status"):
		return false
	var st := str(_engine.call("get_status")).to_lower()
	return st.contains("check")


func _diff_single_move(before: Dictionary, after: Dictionary, color_code: String) -> Dictionary:
	var vacated: Array[Vector2i] = []
	var appeared: Array[Vector2i] = []
	for sq_var in before.keys():
		var sq: Vector2i = sq_var
		var b_info: Dictionary = before[sq]
		if b_info.get("color", "") == color_code:
			var a_info: Dictionary = after.get(sq, {})
			if a_info.get("color", "") != color_code or a_info.get("type", "") != b_info.get("type", ""):
				vacated.append(sq)
	for sq_var in after.keys():
		var sq: Vector2i = sq_var
		var a_info: Dictionary = after[sq]
		if a_info.get("color", "") == color_code:
			var b_info: Dictionary = before.get(sq, {})
			if b_info.get("color", "") != color_code or b_info.get("type", "") != a_info.get("type", ""):
				appeared.append(sq)
	if vacated.size() == 1 and appeared.size() == 1:
		return {"from": vacated[0], "to": appeared[0]}
	return {}
