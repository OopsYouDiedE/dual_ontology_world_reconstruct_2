@tool
extends RefCounted
## Safe runtime layout applier for Godot 4.7.2.
## Uses anchor-based UI tree traversal on DockHSplitMain (multi-split SplitContainer)
## without reparenting built-in docks or touching editor_layout.cfg.
## Supports snapshot/restore and crash-safe dirty-state backup in user://.

const BACKUP_PATH := "user://editor_layout_manager_backup.cfg"

var _snapshot: Dictionary = {}
var _manual_override := false
var _connected_splits: Array[SplitContainer] = []


func find_dock_hsplit_main() -> Dictionary:
	var out := {
		"hmain": null,
		"vis_children": [],
		"center_idx": -1,
		"left_pane": null,
		"right_inner_pane": null,
		"right_outer_pane": null,
	}
	var main_screen := EditorInterface.get_editor_main_screen()
	if not is_instance_valid(main_screen):
		return out

	var cur: Node = main_screen.get_parent()
	var hmain: SplitContainer = null
	while is_instance_valid(cur):
		if cur is SplitContainer and not (cur as SplitContainer).vertical:
			hmain = cur as SplitContainer
			if cur.name == "DockHSplitMain":
				break
		cur = cur.get_parent()
	if not is_instance_valid(hmain):
		return out

	var vis: Array[Control] = []
	var center_idx := -1
	for ch in hmain.get_children():
		if ch is Control and (ch as Control).visible:
			var ctrl := ch as Control
			if ctrl == main_screen or ctrl.is_ancestor_of(main_screen):
				center_idx = vis.size()
			vis.append(ctrl)

	out["hmain"] = hmain
	out["vis_children"] = vis
	out["center_idx"] = center_idx
	if center_idx > 0:
		out["left_pane"] = vis[center_idx - 1]
	if center_idx >= 0 and center_idx + 1 < vis.size():
		out["right_inner_pane"] = vis[center_idx + 1]
	if center_idx >= 0 and center_idx + 2 < vis.size():
		out["right_outer_pane"] = vis[center_idx + 2]
	return out


func find_debugger_dock() -> Control:
	var base := EditorInterface.get_base_control()
	if not is_instance_valid(base):
		return null
	var dbg := _find_by_class(base, "EditorDebuggerNode")
	if not is_instance_valid(dbg):
		return null
	var cur: Node = dbg
	while is_instance_valid(cur):
		if cur.is_class("EditorDock"):
			return cur as Control
		cur = cur.get_parent()
	return dbg as Control


func _find_by_class(node: Node, target_cls: String) -> Node:
	if node.get_class() == target_cls:
		return node
	for c in node.get_children():
		var hit := _find_by_class(c, target_cls)
		if hit != null:
			return hit
	return null


func capture_snapshot() -> void:
	var info := find_dock_hsplit_main()
	var hmain := info["hmain"] as SplitContainer
	var dbg := find_debugger_dock()
	var offsets := PackedInt32Array()
	if is_instance_valid(hmain):
		offsets = PackedInt32Array(hmain.get("split_offsets"))
	_snapshot = {
		"split_offsets": offsets,
		"debugger_was_visible": dbg.visible if is_instance_valid(dbg) else false,
	}
	var cfg := ConfigFile.new()
	cfg.set_value("backup", "dirty", true)
	cfg.set_value("backup", "split_offsets", offsets)
	cfg.save(BACKUP_PATH)


func has_snapshot() -> bool:
	return not _snapshot.is_empty()


func restore_snapshot() -> void:
	if _snapshot.is_empty():
		return
	var info := find_dock_hsplit_main()
	var hmain := info["hmain"] as SplitContainer
	if is_instance_valid(hmain) and _snapshot.has("split_offsets"):
		var saved: PackedInt32Array = _snapshot["split_offsets"]
		if saved.size() > 0:
			hmain.set("split_offsets", saved)
	var dbg := find_debugger_dock()
	if is_instance_valid(dbg) and not bool(_snapshot.get("debugger_was_visible", false)):
		if dbg.has_method("close"):
			dbg.call("close")
	_snapshot.clear()
	var cfg := ConfigFile.new()
	cfg.set_value("backup", "dirty", false)
	cfg.save(BACKUP_PATH)


func apply_mode(spec: Dictionary, force := false) -> void:
	if _manual_override and not force:
		return
	var base := EditorInterface.get_base_control()
	if not is_instance_valid(base):
		return
	var base_w := base.size.x
	if base_w < 400.0:
		return

	# 1. Handle Debugger visibility first so right pane layout updates
	var want_dbg := bool(spec.get("debugger_open", false))
	var dbg := find_debugger_dock()
	if is_instance_valid(dbg):
		if want_dbg:
			if dbg.has_method("make_visible"):
				dbg.call("make_visible")
			elif dbg.has_method("open"):
				dbg.call("open")
		elif not _snapshot.is_empty():
			if dbg.has_method("close"):
				dbg.call("close")

	# 2. Adjust DockHSplitMain.split_offsets directly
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
	var target_insp_w := float(spec.get("inspector_w", 0.0)) * scale
	var has_dual_right := (center_idx + 1) < offsets.size()

	# Guard: if local editor_layout.cfg only has a single right column, never stretch it to dual-column width (~870px)
	if not has_dual_right and target_insp_w > 100.0 and not want_dbg:
		target_right_w = clampf(target_right_w - target_insp_w, 320.0 * scale, 480.0 * scale)

	# Left column split (immediately left of center)
	if center_idx > 0 and (center_idx - 1) < offsets.size() and target_left_w > 10.0:
		offsets[center_idx - 1] = int(round(target_left_w))

	# Total right column split (immediately right of center -> negative offset from right)
	if center_idx < offsets.size():
		offsets[center_idx] = -int(round(target_right_w))

	# Outer-right Inspector split when dual right columns are visible (2K wide profile)
	if has_dual_right and target_insp_w > 100.0:
		var clamped_insp := clampf(target_insp_w, 260.0 * scale, target_right_w - 280.0 * scale)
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
