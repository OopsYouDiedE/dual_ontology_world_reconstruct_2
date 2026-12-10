@tool
extends RefCounted
## Safe runtime layout applier for Godot 4.7.2.
## Uses anchor-based UI tree traversal (never reparents built-in docks, never writes editor_layout.cfg).
## Supports snapshot/restore and crash-safe dirty-state backup in user://.

const BACKUP_PATH := "user://editor_layout_manager_backup.cfg"

var _snapshot: Dictionary = {}
var _manual_override := false
var _connected_splits: Array[SplitContainer] = []


func find_main_hsplits() -> Dictionary:
	var out := {"left": null, "right": null, "right_pane": null, "left_pane": null}
	var main_screen := EditorInterface.get_editor_main_screen()
	if not is_instance_valid(main_screen):
		return out
	var main_rect := main_screen.get_global_rect()
	var main_cx := main_rect.position.x + main_rect.size.x * 0.5

	var cur: Node = main_screen.get_parent()
	while is_instance_valid(cur):
		if cur is HSplitContainer and cur.get_child_count() >= 2:
			var hs := cur as HSplitContainer
			var c0 := hs.get_child(0) as Control
			var c1 := hs.get_child(1) as Control
			if is_instance_valid(c0) and is_instance_valid(c1):
				var c0_has_main := (c0 == main_screen or c0.is_ancestor_of(main_screen))
				var c1_has_main := (c1 == main_screen or c1.is_ancestor_of(main_screen))
				if c0_has_main and not c1_has_main and c1.visible and out["right"] == null:
					out["right"] = hs
					out["right_pane"] = c1
				elif c1_has_main and not c0_has_main and c0.visible and out["left"] == null:
					out["left"] = hs
					out["left_pane"] = c0
		cur = cur.get_parent()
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
	var splits := find_main_hsplits()
	var dbg := find_debugger_dock()
	_snapshot = {
		"left_offset": (splits["left"] as SplitContainer).split_offset if is_instance_valid(splits["left"]) else 0,
		"right_offset": (splits["right"] as SplitContainer).split_offset if is_instance_valid(splits["right"]) else 0,
		"debugger_was_visible": dbg.visible if is_instance_valid(dbg) else false,
	}
	var cfg := ConfigFile.new()
	cfg.set_value("backup", "dirty", true)
	cfg.set_value("backup", "left_offset", _snapshot["left_offset"])
	cfg.set_value("backup", "right_offset", _snapshot["right_offset"])
	cfg.save(BACKUP_PATH)


func has_snapshot() -> bool:
	return not _snapshot.is_empty()


func restore_snapshot() -> void:
	if _snapshot.is_empty():
		return
	var splits := find_main_hsplits()
	if is_instance_valid(splits["left"]):
		(splits["left"] as SplitContainer).split_offset = int(_snapshot.get("left_offset", 0))
	if is_instance_valid(splits["right"]):
		(splits["right"] as SplitContainer).split_offset = int(_snapshot.get("right_offset", 0))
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

	# 2. Adjust HSplitContainers incrementally based on actual rendered pane widths
	var splits := find_main_hsplits()
	var scale := EditorInterface.get_editor_scale()
	var target_right_w := clampf(base_w * float(spec.get("right_ratio", 0.2)), 280.0 * scale, base_w * 0.56)
	var target_left_w := clampf(float(spec.get("left_w", 264.0)) * scale, 0.0, base_w * 0.25)

	if is_instance_valid(splits["right"]) and is_instance_valid(splits["right_pane"]):
		var rhs := splits["right"] as HSplitContainer
		var rpane := splits["right_pane"] as Control
		var cur_rw := rpane.size.x
		if cur_rw > 10.0:
			rhs.split_offset -= int(target_right_w - cur_rw)
		_watch_manual_drag(rhs)

	if is_instance_valid(splits["left"]) and is_instance_valid(splits["left_pane"]):
		var lhs := splits["left"] as HSplitContainer
		var lpane := splits["left_pane"] as Control
		var cur_lw := lpane.size.x
		if cur_lw > 10.0 and target_left_w > 10.0:
			lhs.split_offset += int(target_left_w - cur_lw)
		_watch_manual_drag(lhs)


func reset_manual_override() -> void:
	_manual_override = false


func _watch_manual_drag(sc: SplitContainer) -> void:
	if _connected_splits.has(sc):
		return
	if sc.has_signal("drag_ended"):
		sc.connect("drag_ended", func(): _manual_override = true)
		_connected_splits.append(sc)
