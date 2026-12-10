@tool
extends EditorPlugin
## Auto-Adjusting Window Layout Manager ("自动窗口布局").
## - Supports 2560x1440 (100% dual right columns) and 1920x1080 (also compatible with 2K 125%/150% scaling).
## - Automatically expands Debugger to 50% right half-screen during Play/Debug and restores on stop.

const Presets := preload("res://addons/editor_layout_manager/layout_presets.gd")
const ApplierScript := preload("res://addons/editor_layout_manager/layout_applier.gd")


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
var _menu_btn: MenuButton
var _profile_override := "auto" # auto | wide_2k | compact_1080
var _active_mode := "normal"
var _auto_debug_half := true
var _in_debug_mode := false


func _enter_tree() -> void:
	_applier = ApplierScript.new()
	_dbg_bridge = DebugLayoutBridge.new()
	_dbg_bridge.owner_plugin = self
	add_debugger_plugin(_dbg_bridge)

	_menu_btn = MenuButton.new()
	_menu_btn.flat = true
	_menu_btn.tooltip_text = "切换编辑器分辨率基线与工作模式（支持调试时自动右半屏）"
	add_control_to_container(CONTAINER_TOOLBAR, _menu_btn)
	_rebuild_menu.call_deferred()
	add_tool_menu_item("自动窗口布局：恢复常规编辑", func(): apply_work_mode("normal", true))
	_apply_initial_profile.call_deferred()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--layout-verify="):
			_run_layout_verify.call_deferred(arg.get_slice("=", 1))


func _exit_tree() -> void:
	if _in_debug_mode and _applier != null and _applier.has_snapshot():
		_applier.restore_snapshot()
	remove_tool_menu_item("自动窗口布局：恢复常规编辑")
	if is_instance_valid(_menu_btn):
		remove_control_from_container(CONTAINER_TOOLBAR, _menu_btn)
		_menu_btn.queue_free()
	_menu_btn = null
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
	_active_mode = mode_key
	if force and _applier != null:
		_applier.reset_manual_override()
	var prof := get_effective_profile()
	var spec := Presets.get_mode_spec(prof, mode_key)
	if _applier != null:
		_applier.apply_mode.call_deferred(spec, force)
	_update_btn_label()


func on_debug_started() -> void:
	if not _auto_debug_half or _applier == null:
		return
	_in_debug_mode = true
	_applier.capture_snapshot()
	# Defer 2 frames so Godot's built-in action_on_play settles first
	_apply_debug_deferred.call_deferred()


func _apply_debug_deferred() -> void:
	if not _in_debug_mode or _applier == null:
		return
	var prof := get_effective_profile()
	var spec := Presets.get_mode_spec(prof, "debug")
	_applier.apply_mode(spec, true)
	_active_mode = "debug"
	_update_btn_label()


func on_debug_stopped() -> void:
	if not _in_debug_mode:
		return
	_in_debug_mode = false
	if _applier != null and _applier.has_snapshot():
		_applier.restore_snapshot.call_deferred()
	_active_mode = "normal"
	_update_btn_label()


func _rebuild_menu() -> void:
	if not is_instance_valid(_menu_btn):
		return
	var pop := _menu_btn.get_popup()
	pop.clear()
	pop.add_separator("工作模式预设")
	pop.add_item("常规编辑", 10)
	pop.add_item("预制体摆盘", 11)
	pop.add_item("调试半屏 (右侧 50%)", 12)
	pop.add_item("剧情/关卡检查", 13)
	pop.add_separator("分辨率基线")
	pop.add_radio_check_item("自动匹配 (按有效宽度)", 20)
	pop.add_radio_check_item("2560×1440 (100% 双右列)", 21)
	pop.add_radio_check_item("1920×1080 / 2K缩放 (单右列)", 22)
	pop.add_separator("自动触发")
	pop.add_check_item("调试时自动右侧半屏", 30)
	pop.add_item("还原上次基线快照", 40)
	pop.add_separator("Dock 结构同步 (写入本地 editor_layout.cfg)")
	pop.add_item("应用 2K 双右列 Dock 预设并重启", 41)
	pop.add_item("应用 1080p 单右列 Dock 预设并重启", 42)

	pop.set_item_checked(pop.get_item_index(20), _profile_override == "auto")
	pop.set_item_checked(pop.get_item_index(21), _profile_override == "wide_2k")
	pop.set_item_checked(pop.get_item_index(22), _profile_override == "compact_1080")
	pop.set_item_checked(pop.get_item_index(30), _auto_debug_half)

	if not pop.id_pressed.is_connected(_on_menu_id):
		pop.id_pressed.connect(_on_menu_id)
	_update_btn_label()


func _on_menu_id(id: int) -> void:
	match id:
		10: apply_work_mode("normal", true)
		11: apply_work_mode("prefab", true)
		12:
			if _applier != null and not _applier.has_snapshot():
				_applier.capture_snapshot()
			apply_work_mode("debug", true)
		13: apply_work_mode("story", true)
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
			_auto_debug_half = not _auto_debug_half
			_rebuild_menu()
		40:
			if _applier != null and _applier.has_snapshot():
				_applier.restore_snapshot()
			_active_mode = "normal"
			_update_btn_label()
		41:
			apply_preset_cfg("wide_2k", true)
		42:
			apply_preset_cfg("compact_1080", true)


func apply_preset_cfg(profile_key: String, restart_editor := false) -> bool:
	var src_rel := "res://addons/editor_layout_manager/presets/layout_2560x1440_100.cfg" if profile_key == "wide_2k" else "res://addons/editor_layout_manager/presets/layout_1920x1080_100.cfg"
	var cfg := ConfigFile.new()
	if cfg.load(src_rel) != OK:
		push_warning("editor_layout_manager: failed to load preset cfg: %s" % src_rel)
		return false
	var dst_path := ProjectSettings.globalize_path("res://.godot/editor/editor_layout.cfg")
	DirAccess.make_dir_recursive_absolute(dst_path.get_base_dir())
	# Preserve currently open scenes if any, otherwise keep preset's scene
	var open_scenes := EditorInterface.get_open_scenes()
	if open_scenes.size() > 0:
		cfg.set_value("EditorNode", "open_scenes", open_scenes)
		var cur_root := EditorInterface.get_edited_scene_root()
		if is_instance_valid(cur_root) and cur_root.scene_file_path != "":
			cfg.set_value("EditorNode", "current_scene", cur_root.scene_file_path)
	if cfg.save(dst_path) != OK:
		push_warning("editor_layout_manager: failed to write local editor_layout.cfg")
		return false
	if restart_editor:
		EditorInterface.restart_editor(true)
	return true


func _update_btn_label() -> void:
	if not is_instance_valid(_menu_btn):
		return
	var prof := get_effective_profile()
	var prof_short := "2K" if prof == "wide_2k" else "1080p"
	var spec := Presets.get_mode_spec(prof, _active_mode)
	var suffix := ""
	if prof == "wide_2k" and _applier != null and _active_mode != "debug":
		var info := _applier.find_dock_hsplit_main()
		if not is_instance_valid(info.get("right_outer_pane")):
			suffix = "(单列)"
	_menu_btn.text = "布局: %s·%s%s" % [prof_short, str(spec.get("label", "常规")), suffix]


func _apply_initial_profile() -> void:
	for _i in 20:
		if not is_inside_tree():
			return
		await get_tree().process_frame
	if get_effective_profile() == "wide_2k":
		apply_work_mode("normal", false)


func _run_layout_verify(out_path: String) -> void:
	var ei := EditorInterface
	for _i in 10:
		await get_tree().process_frame
	var scene_path := "res://levels/sandbox/test_room_puzzle_hub/test_room_puzzle_hub.tscn"
	if not is_instance_valid(ei.get_edited_scene_root()) or ei.get_edited_scene_root().name != "RoomPuzzleHubTestbed":
		ei.open_scene_from_path(scene_path)
	for _i in 20:
		await get_tree().process_frame
		if is_instance_valid(ei.get_edited_scene_root()) and ei.get_edited_scene_root().name == "RoomPuzzleHubTestbed":
			break
	for _i in 8:
		await get_tree().process_frame
	var root := ei.get_edited_scene_root()
	if is_instance_valid(root):
		var board := root.find_child("RoomPuzzleBoard", true, false)
		if is_instance_valid(board):
			ei.get_selection().clear()
			ei.get_selection().add_node(board)
			ei.edit_node(board)
	apply_work_mode("normal", true)
	for _i in 12:
		await get_tree().process_frame
	var info := _applier.find_dock_hsplit_main()
	var lw: float = (info["left_pane"] as Control).size.x if is_instance_valid(info.get("left_pane")) else 0.0
	var riw: float = (info["right_inner_pane"] as Control).size.x if is_instance_valid(info.get("right_inner_pane")) else 0.0
	var row: float = (info["right_outer_pane"] as Control).size.x if is_instance_valid(info.get("right_outer_pane")) else 0.0
	var main_w: float = ei.get_editor_main_screen().size.x
	var hmain := info["hmain"] as SplitContainer
	var offs: PackedInt32Array = PackedInt32Array(hmain.get("split_offsets")) if is_instance_valid(hmain) else PackedInt32Array()
	print("LAYOUT_VERIFY profile=%s left=%.0f main=%.0f right_inner=%.0f inspector_outer=%.0f offsets=%s" % [
		get_effective_profile(), lw, main_w, riw, row, str(offs)
	])
	var img := ei.get_base_control().get_viewport().get_texture().get_image()
	img.save_png(out_path)
	get_tree().quit()
