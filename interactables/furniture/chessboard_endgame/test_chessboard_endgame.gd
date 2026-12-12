extends AcademyLevelBase

const ChessboardScript := preload("res://interactables/furniture/chessboard_endgame/ChessboardEndgame.gd")
const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")

const FEN_PRESETS: Array[Dictionary] = [
	{
		"name": "标准开局",
		"fen": "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
		"first_side": "white",
		"max_moves": 0,
	},
	{
		"name": "一步升变",
		"fen": "6k1/4P3/8/8/8/8/8/4K3 w - - 0 1",
		"first_side": "white",
		"max_moves": 0,
	},
	{
		"name": "一步将杀",
		"fen": "6k1/5ppp/8/8/8/8/8/4R1K1 w - - 0 1",
		"first_side": "white",
		"max_moves": 2,
	},
	{
		"name": "限步残局失败",
		"fen": "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1",
		"first_side": "white",
		"max_moves": 1,
	},
	{
		"name": "经典残局(默认)",
		"fen": ChessboardScript.DEFAULT_ENDGAME_FEN,
		"first_side": "white",
		"max_moves": 0,
	},
]

@onready var _chess: ChessboardScript = $ChessboardEndgame
@onready var _player: ShoulderPlayer3D = $Player

var _inventory: Node
var _inventory_hud: CanvasLayer
var _status_label: Label
var _preset_name: String = "经典残局(默认)"
var _last_event: String = "走近棋盘按 [E] 进入对局并自动迁移机位"
var _signal_log: PackedStringArray = []

var _right_panel: PanelContainer
var _fen_edit: LineEdit
var _fen_feedback_label: Label
var _first_side_opt: OptionButton
var _ai_toggle: CheckButton
var _retry_toggle: CheckButton
var _max_moves_spin: SpinBox
var _reset_btn: Button
var _signal_log_label: Label
var _syncing_ui: bool = false


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_chessboard_endgame",
		"title": "象棋残局白模测试",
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


func _configure_level_options() -> void:
	R18n.set_locale("zh")
	set_meta("disable_whitebox_studio_lights", true)


func get_level_camera() -> Camera3D:
	return _player.camera if is_instance_valid(_player) and is_instance_valid(_player.camera) else super.get_level_camera()


func get_player_position() -> Vector3:
	return _player.global_position if is_instance_valid(_player) else Vector3.ZERO


func get_level_player() -> Node3D:
	return _player


func _on_level_ready() -> void:
	_mount_inventory_hud()
	_build_status_overlay()
	_build_right_config_panel()

	_chess.configure_interactable("play_chess", "[ID:chessboard_endgame]", "[ID:chessboard_play]", "chessboard_endgame", true, Vector3(0.0, 0.16, 0.0))
	_connect_chess_signals()
	if is_instance_valid(_player):
		_player.yaw = 0.0
		_player.body_yaw = 0.0
		_player.pitch = deg_to_rad(-14.0)
	_sync_right_panel_from_chess()
	_update_hud()


func _connect_chess_signals() -> void:
	_chess.piece_moved.connect(_on_piece_moved)
	_chess.pawn_promoted.connect(_on_pawn_promoted)
	_chess.promotion_requested.connect(_on_promotion_requested)
	_chess.promotion_cancelled.connect(_on_promotion_cancelled)
	_chess.check_state_changed.connect(_on_check_state_changed)
	_chess.game_won.connect(_on_game_won)
	_chess.game_lost.connect(_on_game_lost)
	_chess.game_draw.connect(_on_game_draw)
	_chess.endgame_failed.connect(_on_endgame_failed)
	_chess.game_ended.connect(_on_game_ended)
	_chess.game_reset.connect(_on_game_reset)
	_chess.reset_denied.connect(_on_reset_denied)
	_chess.board_reconfigured.connect(_on_board_reconfigured)


func _mount_inventory_hud() -> void:
	_inventory = SLOT_INVENTORY_SCRIPT.new()
	_inventory.name = "SlotInventory"
	add_child(_inventory)
	_inventory_hud = INVENTORY_HUD_SCRIPT.new() as CanvasLayer
	_inventory_hud.name = "InventoryHud"
	_inventory_hud.visible = true
	add_child(_inventory_hud)
	if _inventory_hud.has_method("bind_inventory"):
		_inventory_hud.call("bind_inventory", _inventory)


func _build_status_overlay() -> void:
	var panel := PanelContainer.new()
	panel.name = "WhiteboxStatusPanel"
	panel.position = Vector2(16.0, 16.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.068, 0.095, 0.84)
	style.border_color = Color(0.79, 0.64, 0.36, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	_status_label = Label.new()
	_status_label.add_theme_font_override("font", UiStyle.make_font())
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", Color("f2efe9"))
	panel.add_child(_status_label)
	ui_layer.add_child(panel)


func _build_right_config_panel() -> void:
	_right_panel = PanelContainer.new()
	_right_panel.name = "RightConfigPanel"
	_right_panel.anchor_left = 1.0
	_right_panel.anchor_right = 1.0
	_right_panel.anchor_top = 0.0
	_right_panel.anchor_bottom = 0.0
	_right_panel.offset_left = -356.0
	_right_panel.offset_right = -16.0
	_right_panel.offset_top = 16.0
	_right_panel.offset_bottom = 520.0
	_right_panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.068, 0.095, 0.88)
	style.border_color = Color(0.79, 0.64, 0.36, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(12)
	_right_panel.add_theme_stylebox_override("panel", style)

	var font: Font = UiStyle.make_font()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_right_panel.add_child(vbox)

	var header := Label.new()
	header.text = "右侧残局配置 (固定标准 8x8)"
	header.add_theme_font_override("font", font)
	header.add_theme_font_size_override("font_size", 15)
	header.add_theme_color_override("font_color", Color("f4d99b"))
	vbox.add_child(header)

	# 预设 FEN 快捷按钮
	var preset_label := Label.new()
	preset_label.text = "标准 FEN 预设 (快捷键 1-5):"
	preset_label.add_theme_font_override("font", font)
	preset_label.add_theme_font_size_override("font_size", 12)
	preset_label.add_theme_color_override("font_color", Color("c9d1dc"))
	vbox.add_child(preset_label)

	var preset_grid := GridContainer.new()
	preset_grid.columns = 2
	preset_grid.add_theme_constant_override("h_separation", 6)
	preset_grid.add_theme_constant_override("v_separation", 4)
	vbox.add_child(preset_grid)

	for i in range(FEN_PRESETS.size()):
		var preset: Dictionary = FEN_PRESETS[i]
		var btn := Button.new()
		btn.name = "PresetBtn_%d" % i
		btn.text = "[%d] %s" % [i + 1, String(preset["name"])]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_override("font", font)
		btn.add_theme_font_size_override("font_size", 12)
		var idx: int = i
		btn.pressed.connect(func() -> void:
			_apply_preset(idx)
		)
		preset_grid.add_child(btn)

	# 初始棋局 FEN 输入框
	var fen_title := Label.new()
	fen_title.text = "初始棋局 (标准 FEN):"
	fen_title.add_theme_font_override("font", font)
	fen_title.add_theme_font_size_override("font_size", 12)
	fen_title.add_theme_color_override("font_color", Color("c9d1dc"))
	vbox.add_child(fen_title)

	var fen_row := HBoxContainer.new()
	fen_row.add_theme_constant_override("separation", 6)
	vbox.add_child(fen_row)

	_fen_edit = LineEdit.new()
	_fen_edit.name = "FenLineEdit"
	_fen_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fen_edit.placeholder_text = "输入完整 6 段或纯棋盘段 FEN"
	_fen_edit.add_theme_font_override("font", font)
	_fen_edit.add_theme_font_size_override("font_size", 12)
	_fen_edit.text_submitted.connect(func(_new_text: String) -> void:
		_on_apply_fen_pressed()
	)
	fen_row.add_child(_fen_edit)

	var apply_btn := Button.new()
	apply_btn.name = "ApplyFenBtn"
	apply_btn.text = "应用"
	apply_btn.add_theme_font_override("font", font)
	apply_btn.add_theme_font_size_override("font_size", 12)
	apply_btn.pressed.connect(_on_apply_fen_pressed)
	fen_row.add_child(apply_btn)

	_fen_feedback_label = Label.new()
	_fen_feedback_label.name = "FenFeedbackLabel"
	_fen_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fen_feedback_label.add_theme_font_override("font", font)
	_fen_feedback_label.add_theme_font_size_override("font_size", 11)
	_fen_feedback_label.add_theme_color_override("font_color", Color("9cd6a3"))
	vbox.add_child(_fen_feedback_label)

	# 谁先走
	var side_row := HBoxContainer.new()
	side_row.add_theme_constant_override("separation", 8)
	vbox.add_child(side_row)

	var side_lbl := Label.new()
	side_lbl.text = "谁先走 (覆盖 FEN 行棋方):"
	side_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_lbl.add_theme_font_override("font", font)
	side_lbl.add_theme_font_size_override("font_size", 12)
	side_lbl.add_theme_color_override("font_color", Color("f2efe9"))
	side_row.add_child(side_lbl)

	_first_side_opt = OptionButton.new()
	_first_side_opt.name = "FirstMoveOption"
	_first_side_opt.add_item("白先 (White)", 0)
	_first_side_opt.add_item("黑先 (Black)", 1)
	_first_side_opt.add_theme_font_override("font", font)
	_first_side_opt.add_theme_font_size_override("font_size", 12)
	_first_side_opt.item_selected.connect(_on_first_side_selected)
	side_row.add_child(_first_side_opt)

	# AI 自动下棋开关
	_ai_toggle = CheckButton.new()
	_ai_toggle.name = "UseAiToggle"
	_ai_toggle.text = "使用 AI 自动下棋 (对手方)"
	_ai_toggle.add_theme_font_override("font", font)
	_ai_toggle.add_theme_font_size_override("font_size", 12)
	_ai_toggle.toggled.connect(_on_ai_toggled)
	vbox.add_child(_ai_toggle)

	# 是否允许重下开关
	_retry_toggle = CheckButton.new()
	_retry_toggle.name = "AllowRetryToggle"
	_retry_toggle.text = "允许重下 (控制重置与 R 键)"
	_retry_toggle.add_theme_font_override("font", font)
	_retry_toggle.add_theme_font_size_override("font_size", 12)
	_retry_toggle.toggled.connect(_on_retry_toggled)
	vbox.add_child(_retry_toggle)

	# 限定步数
	var limit_row := HBoxContainer.new()
	limit_row.add_theme_constant_override("separation", 8)
	vbox.add_child(limit_row)

	var limit_lbl := Label.new()
	limit_lbl.text = "残局限步 (0=不限):"
	limit_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	limit_lbl.add_theme_font_override("font", font)
	limit_lbl.add_theme_font_size_override("font_size", 12)
	limit_lbl.add_theme_color_override("font_color", Color("f2efe9"))
	limit_row.add_child(limit_lbl)

	_max_moves_spin = SpinBox.new()
	_max_moves_spin.name = "MaxMovesSpin"
	_max_moves_spin.min_value = 0
	_max_moves_spin.max_value = 100
	_max_moves_spin.step = 1
	_max_moves_spin.value_changed.connect(_on_max_moves_changed)
	limit_row.add_child(_max_moves_spin)

	# 重置按钮
	_reset_btn = Button.new()
	_reset_btn.name = "ResetBoardBtn"
	_reset_btn.text = "重置当前棋局 (R)"
	_reset_btn.add_theme_font_override("font", font)
	_reset_btn.add_theme_font_size_override("font_size", 13)
	_reset_btn.pressed.connect(_on_reset_button_pressed)
	vbox.add_child(_reset_btn)

	# 信号日志
	var log_title := Label.new()
	log_title.text = "实时信号与终局日志:"
	log_title.add_theme_font_override("font", font)
	log_title.add_theme_font_size_override("font_size", 12)
	log_title.add_theme_color_override("font_color", Color("f4d99b"))
	vbox.add_child(log_title)

	_signal_log_label = Label.new()
	_signal_log_label.name = "SignalLogLabel"
	_signal_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_signal_log_label.custom_minimum_size = Vector2(310.0, 90.0)
	_signal_log_label.add_theme_font_override("font", font)
	_signal_log_label.add_theme_font_size_override("font_size", 11)
	_signal_log_label.add_theme_color_override("font_color", Color("d7e0ea"))
	vbox.add_child(_signal_log_label)

	ui_layer.add_child(_right_panel)


func _sync_right_panel_from_chess() -> void:
	if not is_instance_valid(_chess) or not is_instance_valid(_right_panel):
		return
	_syncing_ui = true
	_fen_edit.text = _chess.initial_fen
	_first_side_opt.select(1 if _chess.first_move_side == "black" else 0)
	_ai_toggle.button_pressed = _chess.use_ai_opponent
	_retry_toggle.button_pressed = _chess.allow_retry
	_max_moves_spin.value = _chess.max_player_moves
	_reset_btn.disabled = not _chess.allow_retry
	_reset_btn.text = "重置当前棋局 (R)" if _chess.allow_retry else "已禁止重下 (allow_retry=false)"
	if _chess.used_fallback_fen and not _chess.last_fen_error.is_empty():
		_fen_feedback_label.text = "FEN 无效已回退: %s" % _chess.last_fen_error
		_fen_feedback_label.add_theme_color_override("font_color", Color("f28b82"))
	else:
		_fen_feedback_label.text = "FEN 有效 (%d 枚棋子)" % _chess.get_piece_count()
		_fen_feedback_label.add_theme_color_override("font_color", Color("9cd6a3"))
	_syncing_ui = false


func _append_signal_log(entry: String) -> void:
	_signal_log.append(entry)
	while _signal_log.size() > 6:
		_signal_log.remove_at(0)
	if is_instance_valid(_signal_log_label):
		_signal_log_label.text = "\n".join(_signal_log)


func _runtime_view() -> Dictionary:
	var view := super._runtime_view()
	if is_instance_valid(_chess) and _chess.is_playing:
		view["can_show"] = false
	return view


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id == "play_chess":
		_enter_chess_mode()


func _enter_chess_mode() -> void:
	if _chess.is_playing:
		return
	_chess.set_playing_external(true)
	var stand_feet := Vector3(0.0, 0.02, 0.92)
	_player.enter_table_focus(_chess.get_camera_anchor_transform(), stand_feet, 0.0, false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if is_instance_valid(runtime):
		runtime.refresh_interactions()
	_last_event = "已锁定对局机位 — 左键选子/落子，右键或 [Esc] 退出"
	_update_hud()


func _exit_chess_mode() -> void:
	if not _chess.is_playing:
		return
	_chess.set_playing_external(false)
	_player.leave_focus()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if is_instance_valid(runtime):
		runtime.refresh_interactions()
	_last_event = "已返回角色第三人称视角"
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if _has_active_modal():
		return
	if is_instance_valid(_fen_edit) and _fen_edit.has_focus():
		if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
			_fen_edit.release_focus()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		var code: Key = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
		match code:
			KEY_ESCAPE:
				if _chess.is_awaiting_promotion():
					_chess.cancel_promotion()
					get_viewport().set_input_as_handled()
				elif _chess.is_playing:
					_exit_chess_mode()
					get_viewport().set_input_as_handled()
			KEY_1:
				_apply_preset(0)
				get_viewport().set_input_as_handled()
			KEY_2:
				_apply_preset(1)
				get_viewport().set_input_as_handled()
			KEY_3:
				_apply_preset(2)
				get_viewport().set_input_as_handled()
			KEY_4:
				_apply_preset(3)
				get_viewport().set_input_as_handled()
			KEY_5:
				_apply_preset(4)
				get_viewport().set_input_as_handled()
			KEY_R:
				if _chess.is_playing:
					_on_reset_button_pressed()
					get_viewport().set_input_as_handled()
			KEY_F4:
				if not _chess.is_playing and is_instance_valid(_player):
					_player.toggle_view()
					get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if _chess.is_playing:
			if event.button_index == MOUSE_BUTTON_RIGHT:
				if _chess.is_awaiting_promotion():
					_chess.cancel_promotion()
				else:
					_exit_chess_mode()
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_LEFT and is_instance_valid(_player.camera):
				var mouse_pos: Vector2 = event.position
				var origin: Vector3 = _player.camera.project_ray_origin(mouse_pos)
				var dir: Vector3 = _player.camera.project_ray_normal(mouse_pos)
				var res: Dictionary = _chess.handle_click_ray(origin, dir)
				var act: String = String(res.get("action", ""))
				if act == "selected":
					var p: Dictionary = res["piece"]
					_last_event = "选中 %s %s (%d 个合法落点)" % [String(p["side"]), String(p["type"]), int(res["moves"])]
					_update_hud()
				elif act == "ai_turn":
					_last_event = "AI 正在思考应手，请稍候"
					_update_hud()
				elif act == "game_over":
					_last_event = "对局已结束 (%s)%s" % [
						_chess.game_outcome,
						"，可按 [R] 重置" if _chess.allow_retry else "（已禁止重下）",
					]
					_update_hud()
				get_viewport().set_input_as_handled()


func _apply_preset(index: int) -> void:
	if index < 0 or index >= FEN_PRESETS.size():
		return
	var preset: Dictionary = FEN_PRESETS[index]
	_preset_name = String(preset["name"])
	_chess.load_fen_config(
		String(preset["fen"]),
		String(preset["first_side"]),
		null,
		null,
		int(preset["max_moves"])
	)
	_sync_right_panel_from_chess()
	_last_event = "已加载 FEN 预设: %s" % _preset_name
	_update_hud()


func _on_apply_fen_pressed() -> void:
	if _syncing_ui:
		return
	var fen_text: String = _fen_edit.text.strip_edges()
	_preset_name = "自定义 FEN"
	var res: Dictionary = _chess.load_fen_config(fen_text, _chess.first_move_side)
	_sync_right_panel_from_chess()
	if bool(res.get("ok", false)):
		_last_event = "已应用自定义 FEN (%d 枚棋子)" % int(res.get("piece_count", 0))
	else:
		_last_event = "FEN 无效已回退默认残局: %s" % String(res.get("error", ""))
	_update_hud()


func _on_first_side_selected(index: int) -> void:
	if _syncing_ui:
		return
	_chess.first_move_side = "black" if index == 1 else "white"
	_sync_right_panel_from_chess()
	_last_event = "已切换先手方: %s (覆盖 FEN 行棋方)" % ("黑先" if index == 1 else "白先")
	_update_hud()


func _on_ai_toggled(pressed: bool) -> void:
	if _syncing_ui:
		return
	_chess.use_ai_opponent = pressed
	_last_event = "AI 自动下棋: %s" % ("开启" if pressed else "关闭 (自由双人)")
	_update_hud()


func _on_retry_toggled(pressed: bool) -> void:
	if _syncing_ui:
		return
	_chess.allow_retry = pressed
	_sync_right_panel_from_chess()
	_last_event = "允许重下: %s" % ("开启" if pressed else "关闭")
	_update_hud()


func _on_max_moves_changed(val: float) -> void:
	if _syncing_ui:
		return
	_chess.max_player_moves = int(val)
	_last_event = "残局限步已设为: %s" % ("不限" if int(val) == 0 else "%d 步" % int(val))
	_update_hud()


func _on_reset_button_pressed() -> void:
	var ok: bool = _chess.reset_current_board()
	if not ok:
		_last_event = "无法重置：当前已关闭允许重下 (allow_retry = false)"
		_update_hud()


func _on_piece_moved(piece_info: Dictionary, from_cell: Vector2i, to_cell: Vector2i, captured_info: Dictionary) -> void:
	var cap_text := ""
	if not captured_info.is_empty():
		cap_text = " (吃 %s %s)" % [String(captured_info["side"]), String(captured_info["type"])]
	var ai_tag := "[AI] " if bool(piece_info.get("by_ai", false)) else ""
	_last_event = "%s%s %s: %s -> %s%s" % [
		ai_tag,
		String(piece_info["side"]),
		String(piece_info["type"]),
		ChessboardScript.cell_to_algebraic(from_cell),
		ChessboardScript.cell_to_algebraic(to_cell),
		cap_text,
	]
	_update_hud()


func _on_pawn_promoted(side: String, cell: Vector2i, new_type: String) -> void:
	_append_signal_log("[pawn_promoted] %s @ %s -> %s" % [side, ChessboardScript.cell_to_algebraic(cell), new_type])
	_update_hud()


func _on_promotion_requested(side: String, _from_cell: Vector2i, to_cell: Vector2i) -> void:
	_last_event = "%s 兵抵达 %s，等待选择升变棋子" % [side, ChessboardScript.cell_to_algebraic(to_cell)]
	_update_hud()


func _on_promotion_cancelled(side: String, from_cell: Vector2i, _to_cell: Vector2i) -> void:
	_last_event = "已取消 %s 升变，兵已退回 %s" % [side, ChessboardScript.cell_to_algebraic(from_cell)]
	_update_hud()


func _on_check_state_changed(checked_side: String, in_check: bool) -> void:
	if in_check:
		_append_signal_log("[check] %s 被将军!" % checked_side)


func _on_game_won(details: Dictionary) -> void:
	_append_signal_log("[game_won] 胜方=%s (%s)" % [String(details.get("winner", "")), String(details.get("reason", ""))])
	_last_event = "胜利！(%s)%s" % [String(details.get("reason", "")), " 按 [R] 可重下" if _chess.allow_retry else ""]
	_update_hud()


func _on_game_lost(details: Dictionary) -> void:
	_append_signal_log("[game_lost] 败方=%s (%s)" % [String(details.get("loser", "")), String(details.get("reason", ""))])
	_last_event = "失败！(%s)%s" % [String(details.get("reason", "")), " 按 [R] 可重下" if _chess.allow_retry else ""]
	_update_hud()


func _on_game_draw(reason: String, _details: Dictionary) -> void:
	_append_signal_log("[game_draw] reason=%s" % reason)
	_last_event = "和棋 (%s)%s" % [reason, " 按 [R] 可重下" if _chess.allow_retry else ""]
	_update_hud()


func _on_endgame_failed(reason: String, _details: Dictionary) -> void:
	_append_signal_log("[endgame_failed] reason=%s" % reason)
	_last_event = "残局失败 (%s)%s" % [reason, " 按 [R] 可重下" if _chess.allow_retry else ""]
	_update_hud()


func _on_game_ended(outcome: String, _details: Dictionary) -> void:
	_append_signal_log("[game_ended] outcome=%s" % outcome)
	_update_hud()


func _on_game_reset() -> void:
	_append_signal_log("[game_reset] 棋盘已重置")
	_last_event = "已重置当前棋局"
	_sync_right_panel_from_chess()
	_update_hud()


func _on_reset_denied(reason: String) -> void:
	_append_signal_log("[reset_denied] %s" % reason)
	_update_hud()


func _on_board_reconfigured(_piece_count: int, _fen: String) -> void:
	_sync_right_panel_from_chess()
	_update_hud()


func _update_hud() -> void:
	if is_instance_valid(_reset_btn) and is_instance_valid(_chess):
		_reset_btn.disabled = not _chess.allow_retry
		_reset_btn.text = "重置当前棋局 (R)" if _chess.allow_retry else "已禁止重下 (allow_retry=false)"
	if not is_instance_valid(_status_label):
		return
	var limit_text: String = "不限" if _chess.max_player_moves == 0 else "%d/%d" % [_chess.player_moves_used, _chess.max_player_moves]
	var state_text: String = "进行中"
	if _chess.is_game_over:
		state_text = "终局: %s (%s)" % [_chess.game_outcome, _chess.game_outcome_reason]
	elif _chess.is_awaiting_promotion():
		state_text = "等待升变选择"
	var lines: PackedStringArray = []
	lines.append("象棋残局白模测试 (标准 8x8 | 主角 & 正式 HUD)")
	lines.append("操作: [WASD] 移动 | 靠近按 [E] 进入对局 | [右键/Esc] 退出 | [左键] 走子 | [R] 重置 | [1-5] FEN预设")
	lines.append("模式: %s | 预设: %s | 先手: %s | AI: %s | 重下: %s" % [
		"对局机位" if _chess.is_playing else "角色探索",
		_preset_name,
		"白" if _chess.first_move_side == "white" else "黑",
		"开" if _chess.use_ai_opponent else "关",
		"允许" if _chess.allow_retry else "禁止",
	])
	lines.append("回合: %s | 玩家步数: %s | 状态: %s" % [
		_chess.active_turn.to_upper(),
		limit_text,
		state_text,
	])
	lines.append("动态: %s" % _last_event)
	_status_label.text = "\n".join(lines)
