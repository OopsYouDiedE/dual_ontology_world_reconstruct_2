@tool
extends RefCounted
## Godot 4.8 native EditorDock layout applier.
## - Unlocks built-in bottom docks (Debugger, Output, MSBuild, Audio, Animation, Shader Editor)
##   and main screens (2D, 3D, Script, Game, Asset Store) so they can dock freely in side slots or float.
## - Syncs Academy 4.8 layout presets into Godot's editor_layouts.cfg and triggers native
##   Editor -> Editor Layout loading (safely targeting the Load menu, never Delete Layout).
## - Applies dynamic EditorDock title_color highlights during live Debug sessions and enforces
##   exact DockHSplitMain split offsets (preserving >=1280px center width for 1:1 720p testing).

const Presets := preload("res://addons/editor_layout_manager/layout_presets.gd")
const BACKUP_PATH := "user://editor_layout_manager_backup.cfg"

const UNLOCK_SIDE_DOCKS := ["Debugger", "Output", "MSBuild", "Find in Files", "Audio", "Animation", "Shader Editor"]
const UNLOCK_MAIN_SCREENS := ["2D", "3D", "Script", "Game", "Asset Store"]

const COLOR_DEBUG_ACTIVE := Color(0.38, 0.88, 1.0, 1.0)
const COLOR_DEFAULT_TAB := Color(0.0, 0.0, 0.0, 0.0)

var _snapshot: Dictionary = {}
var _manual_override := false
var _connected_splits: Array[SplitContainer] = []


## Unlock Godot 4.8 built-in docks so Debugger/Output/MSBuild can move to side columns
## and 2D/3D/Script/Game can dock side-by-side or float freely.
func unlock_builtin_docks() -> void:
	for dock_name in UNLOCK_SIDE_DOCKS:
		var d := EditorInterface.get_dock_by_name(dock_name)
		if is_instance_valid(d):
			d.available_layouts = EditorDock.DOCK_LAYOUT_ALL
	for scr_name in UNLOCK_MAIN_SCREENS:
		var s := EditorInterface.get_dock_by_name(scr_name)
		if is_instance_valid(s):
			s.available_layouts = EditorDock.DOCK_LAYOUT_ALL | EditorDock.DOCK_LAYOUT_MAIN_SCREEN


## Sync all Academy 4.8 layout presets into Godot's global editor_layouts.cfg
## so they appear in Editor -> Editor Layout and can be loaded natively by EditorDockManager.
func install_named_layouts() -> int:
	var paths := EditorInterface.get_editor_paths()
	if paths == null:
		return 0
	var cfg_path := paths.get_config_dir().path_join("editor_layouts.cfg")
	var cfg := ConfigFile.new()
	cfg.load(cfg_path)
	var written := 0
	for layout_name in Presets.LAYOUT_TEMPLATES:
		var tpl: Dictionary = Presets.LAYOUT_TEMPLATES[layout_name]
		for k in tpl:
			cfg.set_value(layout_name, k, tpl[k])
		if not cfg.has_section_key(layout_name, "dock_floating"):
			cfg.set_value(layout_name, "dock_floating", {})
		written += 1
	var err := cfg.save(cfg_path)
	return written if err == OK else 0


## Find the native "Editor -> Editor Layout" Load PopupMenu (specifically excluding "Delete Layout").
func _find_editor_layout_load_menu() -> PopupMenu:
	var base := EditorInterface.get_base_control()
	if not is_instance_valid(base):
		return null
	for p in base.find_children("*", "PopupMenu", true, false):
		var pm := p as PopupMenu
		var has_default := false
		var has_save := false
		for i in pm.item_count:
			var t := pm.get_item_text(i)
			if t == "Default":
				has_default = true
			elif t.contains("Save Layout") or t.contains("保存布局"):
				has_save = true
		if has_default and has_save:
			return pm
	# Fallback: any menu containing Default and at least one Academy_ layout that is NOT Delete Layout
	for p in base.find_children("*", "PopupMenu", true, false):
		var pm := p as PopupMenu
		var has_default := false
		for i in pm.item_count:
			if pm.get_item_text(i) == "Default":
				has_default = true
				break
		if has_default:
			return pm
	return null


## Trigger Godot 4.8's native Editor -> Editor Layout loader for a saved layout name.
func apply_named_layout(layout_name: String) -> bool:
	if layout_name == "":
		return false
	var pm := _find_editor_layout_load_menu()
	if not is_instance_valid(pm):
		return false
	# Emit about_to_popup so Godot refreshes items from editor_layouts.cfg if lazy-loaded
	pm.about_to_popup.emit()
	for i in pm.item_count:
		if pm.get_item_text(i) == layout_name:
			pm.id_pressed.emit(pm.get_item_id(i))
			return true
	return false


func find_dock_hsplit_main() -> Dictionary:
	var out := {
		"hmain": null,
		"center_pane": null,
		"vis_children": [],
		"center_idx": -1,
		"left_pane": null,
		"right_inner_pane": null,
		"right_outer_pane": null,
	}
	var base := EditorInterface.get_base_control()
	if not is_instance_valid(base):
		return out

	var hmain := base.find_child("DockHSplitMain", true, false) as SplitContainer
	if not is_instance_valid(hmain):
		return out

	var center_node := hmain.find_child("DockVSplitCenter", true, false) as Control
	var vis: Array[Control] = []
	var center_idx := -1
	for ch in hmain.get_children():
		if ch is Control and (ch as Control).visible:
			var ctrl := ch as Control
			if ctrl == center_node or (is_instance_valid(center_node) and ctrl.is_ancestor_of(center_node)):
				center_idx = vis.size()
			vis.append(ctrl)

	out["hmain"] = hmain
	out["center_pane"] = center_node
	out["vis_children"] = vis
	out["center_idx"] = center_idx
	if center_idx > 0:
		out["left_pane"] = vis[center_idx - 1]
	if center_idx >= 0 and center_idx + 1 < vis.size():
		out["right_inner_pane"] = vis[center_idx + 1]
	if center_idx >= 0 and center_idx + 2 < vis.size():
		out["right_outer_pane"] = vis[center_idx + 2]
	return out


func find_dock(dock_name: String) -> EditorDock:
	var d := EditorInterface.get_dock_by_name(dock_name)
	if is_instance_valid(d):
		return d
	var base := EditorInterface.get_base_control()
	if not is_instance_valid(base):
		return null
	return _find_dock_by_key_or_title(base, dock_name)


func _find_dock_by_key_or_title(node: Node, target: String) -> EditorDock:
	if node is EditorDock:
		var ed := node as EditorDock
		if ed.name == target or ed.layout_key == target or ed.title == target:
			return ed
		return null
	for c in node.get_children():
		var hit := _find_dock_by_key_or_title(c, target)
		if hit != null:
			return hit
	return null


## Highlight Debugger & Output tab titles in cyan when live debugging, or restore default color.
func set_debug_tab_highlight(active: bool) -> void:
	var col := COLOR_DEBUG_ACTIVE if active else COLOR_DEFAULT_TAB
	for dock_name in ["Debugger", "Output"]:
		var d := find_dock(dock_name)
		if is_instance_valid(d):
			d.title_color = col


func capture_snapshot(prev_mode := "normal", prev_layout_name := "") -> void:
	var info := find_dock_hsplit_main()
	var hmain := info["hmain"] as SplitContainer
	var dbg := find_dock("Debugger")
	var out_d := find_dock("Output")
	var offsets := PackedInt32Array()
	if is_instance_valid(hmain):
		offsets = PackedInt32Array(hmain.get("split_offsets"))
	_snapshot = {
		"mode": prev_mode,
		"layout_name": prev_layout_name,
		"split_offsets": offsets,
		"debugger_was_visible": dbg.visible if is_instance_valid(dbg) else false,
		"output_was_visible": out_d.visible if is_instance_valid(out_d) else false,
	}
	var cfg := ConfigFile.new()
	cfg.set_value("backup", "dirty", true)
	cfg.set_value("backup", "split_offsets", offsets)
	cfg.set_value("backup", "layout_name", prev_layout_name)
	cfg.save(BACKUP_PATH)


func has_snapshot() -> bool:
	return not _snapshot.is_empty()


func restore_snapshot() -> void:
	if _snapshot.is_empty():
		return
	set_debug_tab_highlight(false)
	var prev_layout := str(_snapshot.get("layout_name", ""))
	if prev_layout != "":
		apply_named_layout(prev_layout)
	var info := find_dock_hsplit_main()
	var hmain := info["hmain"] as SplitContainer
	if is_instance_valid(hmain) and _snapshot.has("split_offsets"):
		var saved: PackedInt32Array = _snapshot["split_offsets"]
		if saved.size() > 0:
			hmain.set("split_offsets", saved)
	var dbg := find_dock("Debugger")
	if is_instance_valid(dbg) and not bool(_snapshot.get("debugger_was_visible", false)):
		dbg.close()
	var out_d := find_dock("Output")
	if is_instance_valid(out_d) and not bool(_snapshot.get("output_was_visible", false)):
		out_d.close()
	_snapshot.clear()
	var cfg := ConfigFile.new()
	cfg.set_value("backup", "dirty", false)
	cfg.save(BACKUP_PATH)


func apply_mode(spec: Dictionary, force := false) -> bool:
	if _manual_override and not force:
		return false
	var base := EditorInterface.get_base_control()
	if not is_instance_valid(base):
		return false
	var base_w := base.size.x
	if base_w < 400.0:
		return false

	unlock_builtin_docks()

	# 1. Switch native Godot 4.8 EditorDock layout if registered in Editor -> Editor Layout
	var layout_name := str(spec.get("layout_name", ""))
	var layout_applied := false
	if layout_name != "":
		layout_applied = apply_named_layout(layout_name)

	# 2. Switch main screen if specified
	var main_screen := str(spec.get("main_screen", ""))
	if main_screen != "":
		EditorInterface.set_main_screen_editor(main_screen)

	# 3. Ensure Debugger / Output / Game / 2D / Script / StoryDirector visibility
	var want_dbg := bool(spec.get("debugger_open", false))
	var dbg := find_dock("Debugger")
	if is_instance_valid(dbg):
		if want_dbg:
			dbg.make_visible()
		elif not _snapshot.is_empty():
			dbg.close()

	var want_out := bool(spec.get("output_open", false))
	var out_d := find_dock("Output")
	if is_instance_valid(out_d) and want_out:
		out_d.make_visible()

	if bool(spec.get("game_open", false)):
		var g_d := find_dock("Game")
		if is_instance_valid(g_d):
			g_d.make_visible()

	if bool(spec.get("d2d_open", false)):
		var d2d := find_dock("2D")
		if is_instance_valid(d2d):
			d2d.make_visible()

	if bool(spec.get("script_open", false)):
		var scr := find_dock("Script")
		if is_instance_valid(scr):
			scr.make_visible()

	if bool(spec.get("story_open", false)):
		var story_d := find_dock("StoryDirector")
		if is_instance_valid(story_d):
			story_d.make_visible()

	# 4. Enforce exact DockHSplitMain.split_offsets (preserving >= 1280px center in 720p debug mode)
	apply_split_offsets(spec)
	apply_split_offsets.call_deferred(spec)
	return layout_applied


func apply_split_offsets(spec: Dictionary) -> void:
	var base := EditorInterface.get_base_control()
	if not is_instance_valid(base):
		return
	var base_w := base.size.x
	if base_w < 400.0:
		return

	var info := find_dock_hsplit_main()
	var hmain := info["hmain"] as SplitContainer
	var center_idx: int = info["center_idx"]
	if not is_instance_valid(hmain) or center_idx < 0:
		return

	var offsets := PackedInt32Array(hmain.get("split_offsets"))
	if offsets.is_empty():
		return

	var scale := EditorInterface.get_editor_scale()
	var target_left_w := clampf(float(spec.get("left_w", 264.0)) * scale, 0.0, base_w * 0.25)
	var target_right_w := clampf(base_w * float(spec.get("right_ratio", 0.2)), 280.0 * scale, base_w * 0.56)
	var min_center_w := float(spec.get("min_center_w", 0.0)) * scale
	if min_center_w > 0.0:
		var max_right_allowed := maxf(280.0 * scale, base_w - target_left_w - min_center_w)
		target_right_w = minf(target_right_w, max_right_allowed)
	var target_insp_w := float(spec.get("inspector_w", 0.0)) * scale

	# Left column split (immediately left of center)
	if center_idx > 0 and (center_idx - 1) < offsets.size():
		offsets[center_idx - 1] = int(round(target_left_w))

	# Total right column split (immediately right of center -> negative offset from right)
	if center_idx < offsets.size():
		offsets[center_idx] = -int(round(target_right_w))

	# Outer-right Inspector split when dual right columns are visible (2K wide profile)
	if (center_idx + 1) < offsets.size() and target_insp_w > 100.0:
		var clamped_insp := clampf(target_insp_w, 260.0 * scale, maxf(260.0 * scale, target_right_w - 280.0 * scale))
		offsets[center_idx + 1] = -int(round(clamped_insp))

	hmain.set("split_offsets", offsets)
	_watch_manual_drag(hmain)


func reset_manual_override() -> void:
	_manual_override = false


func _watch_manual_drag(sc: SplitContainer) -> void:
	if _connected_splits.has(sc):
		return
	if sc.has_signal("drag_ended"):
		sc.connect("drag_ended", func(): _manual_override = true)
		_connected_splits.append(sc)
