@tool
extends EditorPlugin
## Auto-Adjusting Window Layout Manager ("自动窗口布局") for Godot 4.8.
## - Unlocks built-in Debugger/Output/MSBuild/2D/3D/Script/Game EditorDocks for side-slot & floating docking.
## - Syncs 4.8 presets into editor_layouts.cfg (normal, 720p debug side-dock, 3D+Game split, 2D/3D dual, script split, story).
## - Provides one-click toolbar preset pills + automatic Debugger/Output side-docking during Play/Debug.

const Presets := preload("res://addons/editor_layout_manager/layout_presets.gd")
const ApplierScript := preload("res://addons/editor_layout_manager/layout_applier.gd")
const QUICK_MODES := ["normal", "debug", "game_3d_split", "dual_2d3d", "script_split"]


class DebugLayoutBridge extends EditorDebuggerPlugin:
	var owner_plugin: Node
	var active_sessions := 0

	func _setup_session(session_id: int) -> void:
		var session := get_session(session_id)
		if session == null:
			return
		session.started.connect(func():
			active_sessions += 1
			if active_sessions == 1 and is_instance_valid(owner_plugin):
				owner_plugin.on_debug_started())
		session.stopped.connect(func():
			active_sessions = maxi(active_sessions - 1, 0)
			if active_sessions == 0 and is_instance_valid(owner_plugin):
				owner_plugin.on_debug_stopped())


var _applier: ApplierScript
var _dbg_bridge: DebugLayoutBridge
var _toolbar_box: HBoxContainer
var _menu_btn: MenuButton
var _pill_buttons: Dictionary = {} # mode_key -> Button
var _pill_group := ButtonGroup.new()
var _profile_override := "auto" # auto | wide_2k | compact_1080
var _active_mode := "normal"
var _auto_debug_mode := "debug" # debug | game_3d_split | off
var _in_debug_mode := false
var _explicit_mode_applied := false


func _enter_tree() -> void:
	_applier = ApplierScript.new()
	_applier.unlock_builtin_docks()
	_applier.install_named_layouts()

	_dbg_bridge = DebugLayoutBridge.new()
	_dbg_bridge.owner_plugin = self
	add_debugger_plugin(_dbg_bridge)

	_toolbar_box = HBoxContainer.new()
	_toolbar_box.name = "AcademyLayoutBar"
	_toolbar_box.add_theme_constant_override("separation", 2)

	for mk in QUICK_MODES:
		var b := Button.new()
		b.flat = true
		b.toggle_mode = true
		b.button_group = _pill_group
		b.focus_mode = Control.FOCUS_NONE
		var spec := Presets.get_mode_spec("wide_2k", mk)
		b.text = str(spec.get("short", mk))
		b.tooltip_text = "切换至 4.8 布局：%s" % str(spec.get("label", mk))
		b.pressed.connect(func(): _on_quick_pill_pressed(mk))
		_toolbar_box.add_child(b)
		_pill_buttons[mk] = b

	_menu_btn = MenuButton.new()
	_menu_btn.flat = true
	_menu_btn.tooltip_text = "Godot 4.8 窗口布局管理：支持调试侧栏(1280×720)、3D+Game同屏、2D/3D双视口、脚本对照"
	_toolbar_box.add_child(_menu_btn)

	add_control_to_container(CONTAINER_TOOLBAR, _toolbar_box)
	_rebuild_menu.call_deferred()
	add_tool_menu_item("自动窗口布局：恢复常规编辑", func(): apply_work_mode("normal", true))
	add_tool_menu_item("自动窗口布局：同步 4.8 预设到编辑器布局菜单", func():
		if _applier != null:
			_applier.install_named_layouts()
			_applier.unlock_builtin_docks())

	var verify_arg := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--layout-verify="):
			verify_arg = arg.get_slice("=", 1)
			break

	if verify_arg != "":
		_explicit_mode_applied = true
		_run_layout_verify.call_deferred(verify_arg)
	else:
		_apply_initial_profile.call_deferred()


func _exit_tree() -> void:
	if _in_debug_mode and _applier != null and _applier.has_snapshot():
		_applier.restore_snapshot()
	remove_tool_menu_item("自动窗口布局：恢复常规编辑")
	remove_tool_menu_item("自动窗口布局：同步 4.8 预设到编辑器布局菜单")
	if is_instance_valid(_toolbar_box):
		remove_control_from_container(CONTAINER_TOOLBAR, _toolbar_box)
		_toolbar_box.queue_free()
	_toolbar_box = null
	_menu_btn = null
	_pill_buttons.clear()
	if _dbg_bridge != null:
		_dbg_bridge.owner_plugin = null
		remove_debugger_plugin(_dbg_bridge)
		_dbg_bridge = null
	_applier = null


func get_effective_profile() -> String:
	if _profile_override != "auto":
		return _profile_override
	var base := EditorInterface.get_base_control()
	var sz := base.size if is_instance_valid(base) else Vector2(1920, 1080)
	return Presets.detect_profile_key(sz, EditorInterface.get_editor_scale())


func apply_work_mode(mode_key: String, force := true) -> void:
	_explicit_mode_applied = true
	_active_mode = mode_key
	if force and _applier != null:
		_applier.reset_manual_override()
	var prof := get_effective_profile()
	var spec := Presets.get_mode_spec(prof, mode_key)
	if _applier != null:
		_applier.apply_mode.call_deferred(spec, force)
	_update_btn_label()


func _on_quick_pill_pressed(mode_key: String) -> void:
	if mode_key == "debug" and _applier != null and not _applier.has_snapshot():
		var prof := get_effective_profile()
		var prev_spec := Presets.get_mode_spec(prof, _active_mode)
		_applier.capture_snapshot(_active_mode, str(prev_spec.get("layout_name", "")))
	apply_work_mode(mode_key, true)


func on_debug_started() -> void:
	if _auto_debug_mode == "off" or _applier == null:
		return
	_in_debug_mode = true
	var prof := get_effective_profile()
	var prev_spec := Presets.get_mode_spec(prof, _active_mode)
	_applier.capture_snapshot(_active_mode, str(prev_spec.get("layout_name", "")))
	_applier.set_debug_tab_highlight(true)
	# Defer so Godot's built-in action_on_play settles before applying debug side-dock layout
	_apply_debug_deferred.call_deferred()


func _apply_debug_deferred() -> void:
	if not _in_debug_mode or _applier == null:
		return
	var target_mode := _auto_debug_mode if _auto_debug_mode != "off" else "debug"
	var prof := get_effective_profile()
	var spec := Presets.get_mode_spec(prof, target_mode)
	_applier.apply_mode(spec, true)
	_active_mode = target_mode
	_update_btn_label()


func on_debug_stopped() -> void:
	if not _in_debug_mode:
		return
	_in_debug_mode = false
	if _applier != null and _applier.has_snapshot():
		_applier.restore_snapshot.call_deferred()
	elif _applier != null:
		_applier.set_debug_tab_highlight(false)
	_active_mode = "normal"
	_update_btn_label()


func _rebuild_menu() -> void:
	if not is_instance_valid(_menu_btn):
		return
	var pop := _menu_btn.get_popup()
	pop.clear()
	pop.add_separator("Godot 4.8 工作模式预设")
	pop.add_item("常规编辑 (3D + 双右列)", 10)
	pop.add_item("预制体摆盘 (资产库优先)", 11)
	pop.add_item("调试侧栏 (1280×720 + 右侧 Debugger/Output)", 12)
	pop.add_item("3D + Game 同屏对照 (实时边改边看)", 16)
	pop.add_item("2D/3D 双视口并排", 14)
	pop.add_item("脚本 + 3D 视口对照", 15)
	pop.add_item("剧情/关卡检查 (剧情侧栏)", 13)
	pop.add_separator("分辨率基线")
	pop.add_radio_check_item("自动匹配 (按有效宽度)", 20)
	pop.add_radio_check_item("2560×1440 (100% 双右列)", 21)
	pop.add_radio_check_item("1920×1080 / 2K缩放 (单右列)", 22)
	pop.add_separator("测试游戏自动联动")
	pop.add_radio_check_item("启动测试时：调试侧栏 (720p 1:1)", 30)
	pop.add_radio_check_item("启动测试时：3D + Game 同屏对照", 32)
	pop.add_radio_check_item("启动测试时：保持当前布局不变", 33)
	pop.add_separator("4.8 维护")
	pop.add_item("解锁全部内置 Dock 侧栏停靠权限", 31)
	pop.add_item("还原上次基线快照", 40)

	pop.set_item_checked(pop.get_item_index(20), _profile_override == "auto")
	pop.set_item_checked(pop.get_item_index(21), _profile_override == "wide_2k")
	pop.set_item_checked(pop.get_item_index(22), _profile_override == "compact_1080")
	pop.set_item_checked(pop.get_item_index(30), _auto_debug_mode == "debug")
	pop.set_item_checked(pop.get_item_index(32), _auto_debug_mode == "game_3d_split")
	pop.set_item_checked(pop.get_item_index(33), _auto_debug_mode == "off")

	if not pop.id_pressed.is_connected(_on_menu_id):
		pop.id_pressed.connect(_on_menu_id)
	_update_btn_label()


func _on_menu_id(id: int) -> void:
	match id:
		10: apply_work_mode("normal", true)
		11: apply_work_mode("prefab", true)
		12: _on_quick_pill_pressed("debug")
		13: apply_work_mode("story", true)
		14: apply_work_mode("dual_2d3d", true)
		15: apply_work_mode("script_split", true)
		16: apply_work_mode("game_3d_split", true)
		20:
			_profile_override = "auto"
			_rebuild_menu()
			apply_work_mode(_active_mode, true)
		21:
			_profile_override = "wide_2k"
			_rebuild_menu()
			apply_work_mode(_active_mode, true)
		22:
			_profile_override = "compact_1080"
			_rebuild_menu()
			apply_work_mode(_active_mode, true)
		30:
			_auto_debug_mode = "debug"
			_rebuild_menu()
		32:
			_auto_debug_mode = "game_3d_split"
			_rebuild_menu()
		33:
			_auto_debug_mode = "off"
			_rebuild_menu()
		31:
			if _applier != null:
				_applier.unlock_builtin_docks()
				_applier.install_named_layouts()
		40:
			if _applier != null and _applier.has_snapshot():
				_applier.restore_snapshot()
			_active_mode = "normal"
			_update_btn_label()


func _update_btn_label() -> void:
	if not is_instance_valid(_menu_btn):
		return
	var prof := get_effective_profile()
	var prof_short := "2K" if prof == "wide_2k" else "1080p"
	var spec := Presets.get_mode_spec(prof, _active_mode)
	_menu_btn.text = "▾ %s·%s" % [prof_short, str(spec.get("short", "常规"))]
	for mk in _pill_buttons:
		var b := _pill_buttons[mk] as Button
		if is_instance_valid(b):
			b.set_pressed_no_signal(mk == _active_mode)


func _apply_initial_profile() -> void:
	var fs := EditorInterface.get_resource_filesystem()
	for _i in 300:
		if not is_inside_tree() or _explicit_mode_applied or EditorInterface.is_playing_scene():
			return
		if _i >= 30 and (fs == null or not fs.is_scanning()):
			if _applier != null and is_instance_valid(_applier.find_dock_hsplit_main().get("hmain")):
				break
		await get_tree().process_frame
	if not is_inside_tree() or _explicit_mode_applied or EditorInterface.is_playing_scene():
		return
	if _applier != null:
		_applier.unlock_builtin_docks()
	if get_effective_profile() == "wide_2k":
		apply_work_mode("normal", false)


## Supports:
##   --layout-verify=res://.runtime/out.png               (defaults to "normal")
##   --layout-verify=debug,res://.runtime/out_debug.png   (explicit mode)
func _run_layout_verify(spec_str: String) -> void:
	var mode_key := "normal"
	var out_path := spec_str
	if spec_str.contains(","):
		mode_key = spec_str.get_slice(",", 0)
		out_path = spec_str.get_slice(",", 1)

	var ei := EditorInterface
	var fs := ei.get_resource_filesystem()
	for _i in 300:
		await get_tree().process_frame
		if _i >= 30 and (fs == null or not fs.is_scanning()):
			break
	for _i in 20:
		await get_tree().process_frame
	_applier.unlock_builtin_docks()
	if mode_key == "debug" or mode_key == "game_3d_split":
		_applier.set_debug_tab_highlight(true)
	var prof := get_effective_profile()
	var spec := Presets.get_mode_spec(prof, mode_key)
	var applied := _applier.apply_mode(spec, true)
	_active_mode = mode_key
	_update_btn_label()
	for _i in 25:
		await get_tree().process_frame
	var info := _applier.find_dock_hsplit_main()
	var lw: float = (info["left_pane"] as Control).size.x if is_instance_valid(info.get("left_pane")) else 0.0
	var cw: float = (info["center_pane"] as Control).size.x if is_instance_valid(info.get("center_pane")) else 0.0
	var riw: float = (info["right_inner_pane"] as Control).size.x if is_instance_valid(info.get("right_inner_pane")) else 0.0
	var row: float = (info["right_outer_pane"] as Control).size.x if is_instance_valid(info.get("right_outer_pane")) else 0.0
	var hmain := info["hmain"] as SplitContainer
	var offs: PackedInt32Array = PackedInt32Array(hmain.get("split_offsets")) if is_instance_valid(hmain) else PackedInt32Array()
	var dbg := _applier.find_dock("Debugger")
	var out_d := _applier.find_dock("Output")
	var d2d := _applier.find_dock("2D")
	var gm := _applier.find_dock("Game")
	var scr := _applier.find_dock("Script")
	var dbg_parent := dbg.get_parent().name if is_instance_valid(dbg) and is_instance_valid(dbg.get_parent()) else "null"
	var out_parent := out_d.get_parent().name if is_instance_valid(out_d) and is_instance_valid(out_d.get_parent()) else "null"
	var d2d_parent := d2d.get_parent().name if is_instance_valid(d2d) and is_instance_valid(d2d.get_parent()) else "null"
	var gm_parent := gm.get_parent().name if is_instance_valid(gm) and is_instance_valid(gm.get_parent()) else "null"
	var scr_parent := scr.get_parent().name if is_instance_valid(scr) and is_instance_valid(scr.get_parent()) else "null"
	print("LAYOUT_VERIFY applied=%s mode=%s profile=%s left=%.0f center=%.0f right_inner=%.0f inspector_outer=%.0f dbg=%s out=%s 2d=%s game=%s scr=%s offsets=%s" % [
		str(applied), mode_key, prof, lw, cw, riw, row, dbg_parent, out_parent, d2d_parent, gm_parent, scr_parent, str(offs)
	])
	var img := ei.get_base_control().get_viewport().get_texture().get_image()
	img.save_png(out_path)
	get_tree().quit()
