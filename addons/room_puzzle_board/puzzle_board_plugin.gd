@tool
extends EditorPlugin
## EditorPlugin for RoomPuzzleBoard3D ("房间拼图" Dock in DOCK_SLOT_RIGHT_UL).

const DockScript := preload("res://addons/room_puzzle_board/puzzle_board_dock.gd")
const BoardScript := preload("res://world/structure/RoomPuzzleBoard3D.gd")
const PieceScript := preload("res://world/structure/RoomPuzzlePiece3D.gd")

var dock: DockScript
var _standalone_dock: EditorDock
var _mounted_in_context := false


func _enter_tree() -> void:
	dock = DockScript.new()
	dock.setup(self)
	var host := _get_context_host()
	if is_instance_valid(host) and host.has_method("register_provider"):
		host.register_provider({
			"id": "room_puzzle",
			"title": "拼图",
			"control": dock,
			"priority": 100,
			"matcher": func(n: Node) -> bool: return _matches_puzzle_node(n),
			"scene_matcher": func(_root: Node) -> bool: return _find_board() != null,
			"on_activate": func(): _sync_board(),
		})
		_mounted_in_context = true
	else:
		_standalone_dock = EditorDock.new()
		_standalone_dock.name = "RoomPuzzleBoardDock"
		_standalone_dock.title = "房间拼图"
		_standalone_dock.layout_key = "RoomPuzzleBoard"
		_standalone_dock.icon_name = &"Grid"
		_standalone_dock.default_slot = EditorDock.DOCK_SLOT_RIGHT_UL
		_standalone_dock.available_layouts = EditorDock.DOCK_LAYOUT_ALL
		_standalone_dock.add_child(dock)
		add_dock(_standalone_dock)
		_mounted_in_context = false
	scene_changed.connect(_on_scene_changed)
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)
	_sync_board.call_deferred()

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--puzzle-board-capture="):
			_run_capture.call_deferred(arg.get_slice("=", 1))


func _exit_tree() -> void:
	if scene_changed.is_connected(_on_scene_changed):
		scene_changed.disconnect(_on_scene_changed)
	var sel := EditorInterface.get_selection()
	if sel.selection_changed.is_connected(_on_selection_changed):
		sel.selection_changed.disconnect(_on_selection_changed)
	if _mounted_in_context:
		var host := _get_context_host()
		if is_instance_valid(host) and host.has_method("unregister_provider"):
			host.unregister_provider("room_puzzle")
		if is_instance_valid(dock):
			dock.queue_free()
	elif is_instance_valid(_standalone_dock):
		remove_dock(_standalone_dock)
		_standalone_dock.queue_free()
	_standalone_dock = null
	dock = null


func _on_scene_changed(_root: Node) -> void:
	_sync_board.call_deferred()


func _on_selection_changed() -> void:
	var found := _find_board()
	if is_instance_valid(dock) and found != dock.board:
		dock.set_board(found)


func _sync_board() -> void:
	if not is_instance_valid(dock):
		return
	dock.set_board(_find_board())


func _find_board() -> BoardScript:
	var root := EditorInterface.get_edited_scene_root()
	if not is_instance_valid(root):
		return null
	for n in EditorInterface.get_selection().get_selected_nodes():
		var cur: Node = n
		while cur != null:
			if cur is BoardScript:
				return cur as BoardScript
			cur = cur.get_parent()
	if root is BoardScript:
		return root as BoardScript
	var matches := root.find_children("*", "Node3D", true, false).filter(func(x): return x is BoardScript)
	if not matches.is_empty():
		return matches[0] as BoardScript
	return null


## Automated real-editor usability verification & screenshot capture.
func _run_capture(spec: String) -> void:
	var parts := spec.split(",")
	if parts.size() < 2:
		get_tree().quit()
		return
	var scene_path := parts[0]
	var out_dir := ProjectSettings.globalize_path(parts[1])
	DirAccess.make_dir_recursive_absolute(out_dir)

	var ei := EditorInterface
	while ei.get_resource_filesystem().is_scanning():
		await get_tree().process_frame
	for i in 12:
		await get_tree().process_frame

	ei.open_scene_from_path(scene_path)
	for i in 18:
		await get_tree().process_frame

	ei.set_main_screen_editor("3D")
	_sync_board()

	# Raise "房间拼图" (inside unified ContextDockHost or standalone dock)
	var host := _get_context_host()
	var raise_target: Node = dock
	if _mounted_in_context and is_instance_valid(host):
		host.select_provider("room_puzzle", "截图")
		raise_target = host
	var page: Node = raise_target
	while page != null and page.get_parent() != null and not (page.get_parent() is TabContainer):
		page = page.get_parent()
	if page != null and page.get_parent() is TabContainer:
		(page.get_parent() as TabContainer).current_tab = page.get_index()
	for i in 8:
		await get_tree().process_frame

	var b := _find_board()
	if not is_instance_valid(b):
		print("POLY_BOARD_VERIFY FAIL: RoomPuzzleBoard3D not found")
		get_tree().quit()
		return

	# Check 1: Initial state — T_Hall placed & reaches EastArchive, Comp_Cross hidden, EXIT not reachable
	var t_p: PieceScript = b.get_piece("T_Hall")
	var cross_p: PieceScript = b.get_piece("Comp_Cross")
	var init_tags: Array = b.last_eval.get("reached_tags", [])
	var init_ok: bool = is_instance_valid(t_p) and t_p.visible and is_instance_valid(cross_p) and (not cross_p.visible) and init_tags.has("EastArchive") and (not bool(b.last_eval.get("exit_reachable", false)))
	print("POLY_CHECK_1_INITIAL T_vis=%s Cross_vis=%s reached=%s" % [str(t_p.visible), str(cross_p.visible), str(init_tags)])

	# Check 2: Collision rejection — Obstacle (2,2) and Center HB (3,4) MUST reject placement
	var i_p: PieceScript = b.get_piece("I_Corr")
	var reject_obs: bool = (not b.can_place_piece(i_p, Vector2i(1, 2), 0)) and (not b.can_place_piece(i_p, Vector2i(3, 4), 0))
	print("POLY_CHECK_2_COLLISION_REJECT obstacle_and_hb_rejected=%s" % str(reject_obs))

	# Check 3: Midgame 4-piece progression — reaches all 3 discovery rooms, EXIT still locked
	dock.apply_preset("midgame")
	for i in 6:
		await get_tree().process_frame
	var mid_tags: Array = b.last_eval.get("reached_tags", [])
	var mid_ok: bool = mid_tags.has("EastArchive") and mid_tags.has("SouthVault") and mid_tags.has("WestWorkshop") and (not bool(b.last_eval.get("exit_reachable", false)))
	print("POLY_CHECK_3_MIDGAME ok=%s placed=%d reached=%s" % [
		str(mid_ok), int(b.last_eval.get("placed_count", 0)), str(mid_tags)
	])

	# Check 4: Full 6-piece complex structure — reaches EXIT + all 3 discovery rooms, HB sealed walls stay closed!
	dock.apply_preset("full_complex")
	for i in 6:
		await get_tree().process_frame
	var full_tags: Array = b.last_eval.get("reached_tags", [])
	var hb_n_wall := b.get_node_or_null("FixedRooms/EdgeWalls/FixedEdge_4_3_N") as Node3D
	var hb_e_door := b.get_node_or_null("FixedRooms/EdgeWalls/FixedEdge_5_4_E") as Node3D
	var hb_doors_ok: bool = is_instance_valid(hb_n_wall) and hb_n_wall.visible and is_instance_valid(hb_e_door) and (not hb_e_door.visible)
	var full_ok: bool = bool(b.last_eval.get("exit_reachable", false)) and int(b.last_eval.get("placed_count", 0)) == 6 and cross_p.visible and hb_doors_ok
	print("POLY_CHECK_4_FULL_COMPLEX ok=%s hb_doors_ok=%s reached=%s" % [
		str(full_ok), str(hb_doors_ok), str(full_tags)
	])

	# Check 5: Direct child editing inside Comp_Cross while Dock stays latched
	var child_node: Node = cross_p.get_child(0) if cross_p.get_child_count() > 0 else cross_p
	var root := ei.get_edited_scene_root()
	ei.get_selection().clear()
	ei.get_selection().add_node(child_node)
	ei.edit_node(child_node)
	for i in 4:
		await get_tree().process_frame
	var direct_ok: bool = (child_node.owner == root) and (dock.board == b)
	print("POLY_CHECK_5_DIRECT_CHILD child=%s owner_is_scene=%s dock_latched=%s" % [
		child_node.name, str(child_node.owner == root), str(dock.board == b)
	])

	ei.get_base_control().queue_redraw()
	for i in 3:
		await get_tree().process_frame
	var shot := ei.get_base_control().get_viewport().get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	shot.save_jpg(out_dir.path_join("center_hub_editor.jpg"), 0.88)

	# Check 6: Remove Comp_Cross -> hidden; toggle inspect_unplaced -> visible; undo restores!
	dock.remove_piece("Comp_Cross")
	for i in 3:
		await get_tree().process_frame
	var hid_ok: bool = not cross_p.visible
	dock.toggle_inspect_unplaced("Comp_Cross")
	for i in 3:
		await get_tree().process_frame
	var insp_ok: bool = cross_p.visible
	dock.toggle_inspect_unplaced("Comp_Cross")
	for i in 3:
		await get_tree().process_frame
	var rehid_ok: bool = not cross_p.visible

	var ur := get_undo_redo()
	var hist := ur.get_history_undo_redo(ur.get_object_history_id(b))
	hist.undo() # restores Comp_Cross
	for i in 4:
		await get_tree().process_frame
	var undo_ok: bool = cross_p.visible and bool(b.last_eval.get("exit_reachable", false))
	print("POLY_CHECK_6_HIDE_INSPECT_UNDO hid=%s insp=%s rehid=%s undo=%s" % [
		str(hid_ok), str(insp_ok), str(rehid_ok), str(undo_ok)
	])

	var all_pass: bool = init_ok and reject_obs and mid_ok and full_ok and direct_ok and hid_ok and insp_ok and rehid_ok and undo_ok
	print("POLY_BOARD_VERIFY %s" % ("PASS" if all_pass else "FAIL"))
	get_tree().quit()


func _get_context_host() -> Control:
	var base := EditorInterface.get_base_control()
	if is_instance_valid(base) and base.has_meta(&"academy_context_dock"):
		var h = base.get_meta(&"academy_context_dock")
		if is_instance_valid(h):
			return h as Control
	return null


func _matches_puzzle_node(n: Node) -> bool:
	var cur: Node = n
	for _depth in 4:
		if cur == null:
			break
		if cur is BoardScript or cur is PieceScript:
			return true
		cur = cur.get_parent()
	return false
