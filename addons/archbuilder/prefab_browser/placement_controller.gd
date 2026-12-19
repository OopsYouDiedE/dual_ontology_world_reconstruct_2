@tool
extends Node
## Manages 3D viewport drag-and-drop placement from the right-side Prefab Browser ("资产库").
## - Attaches transparent ViewportDropProxy overlays to Editor 3D viewports (MOUSE_FILTER_IGNORE when idle).
## - When dragging a "prefab_room" payload over 3D:
##     1. If ray hits a RoomPuzzleBoard3D grid plane -> Board Snap mode (grid snap, doorway check, green/yellow/red ghost,
##        registers as RoomPuzzlePiece3D on drop with full EditorUndoRedoManager support).
##     2. Otherwise -> World Fallback mode (surface/ground raycast + grid snap, spawns regular Node3D/PackedScene).
## - Supports R key and Right-click during drag to rotate 90°.

const Components := preload("res://world/building/recipes/Shared/ComponentFactory.gd")
const BoardScript := preload("res://world/structure/RoomPuzzleBoard3D.gd")
const PieceScript := preload("res://world/structure/RoomPuzzlePiece3D.gd")
const Adopt := preload("res://addons/archbuilder/structure_adopt.gd")


class ViewportDropProxy extends Control:
	var controller: Node
	var vp3d: SubViewport

	func _init(ctrl: Node, vp: SubViewport) -> void:
		controller = ctrl
		vp3d = vp
		name = "ArchBuilderDropProxy"
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
		if not is_instance_valid(controller) or not (data is Dictionary):
			return false
		if str(data.get("kind", "")) != "prefab_room":
			return false
		return controller.on_viewport_drag_over(vp3d, at_position, data)

	func _drop_data(at_position: Vector2, data: Variant) -> void:
		if is_instance_valid(controller) and data is Dictionary:
			controller.on_viewport_drop(vp3d, at_position, data)


var plugin: EditorPlugin
var _proxies: Array[ViewportDropProxy] = []
var _active_drag: Dictionary = {}
var _drag_rot := 0
var _ghost: Node3D
var _ghost_mesh: MeshInstance3D
var _ghost_mat: StandardMaterial3D
var _drag_boards: Array = []
var _drag_boards_cached := false


func setup(p: EditorPlugin) -> void:
	plugin = p
	_install_proxies.call_deferred()


func _exit_tree() -> void:
	cancel_drag()
	for px in _proxies:
		if is_instance_valid(px):
			px.queue_free()
	_proxies.clear()


func _install_proxies() -> void:
	for i in 4:
		var vp := EditorInterface.get_editor_viewport_3d(i)
		if not is_instance_valid(vp):
			continue
		var holder := vp.get_parent() as Control
		if not is_instance_valid(holder):
			continue
		var px := ViewportDropProxy.new(self, vp)
		holder.add_child(px)
		_proxies.append(px)


func begin_drag(payload: Dictionary) -> void:
	_active_drag = payload.duplicate(true)
	_drag_rot = int(payload.get("rot", 0))
	_drag_boards.clear()
	_drag_boards_cached = false
	var root := EditorInterface.get_edited_scene_root()
	if is_instance_valid(root):
		_cache_drag_boards(root)
	for px in _proxies:
		if is_instance_valid(px):
			px.mouse_filter = Control.MOUSE_FILTER_PASS
			px.move_to_front()
	_ensure_ghost()


func _cache_drag_boards(root: Node) -> void:
	_drag_boards = root.find_children("*", "Node3D", true, false).filter(func(n): return n is BoardScript)
	if root is BoardScript:
		_drag_boards.push_front(root)
	_drag_boards_cached = true


func cancel_drag() -> void:
	_active_drag.clear()
	_drag_boards.clear()
	_drag_boards_cached = false
	for px in _proxies:
		if is_instance_valid(px):
			px.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(_ghost):
		if _ghost.get_parent() != null:
			_ghost.get_parent().remove_child(_ghost)
		_ghost.queue_free()
	_ghost = null
	_ghost_mesh = null


func _input(event: InputEvent) -> void:
	if _active_drag.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R and not event.ctrl_pressed and not event.alt_pressed:
		_drag_rot = (_drag_rot + 90) % 360
		_active_drag["rot"] = _drag_rot
		if is_instance_valid(_ghost):
			_ghost.rotation.y = -deg_to_rad(float(_drag_rot))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_drag_rot = (_drag_rot + 90) % 360
		_active_drag["rot"] = _drag_rot
		if is_instance_valid(_ghost):
			_ghost.rotation.y = -deg_to_rad(float(_drag_rot))


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		cancel_drag()


func on_viewport_drag_over(vp: SubViewport, local_pos: Vector2, data: Dictionary) -> bool:
	var root := EditorInterface.get_edited_scene_root()
	if not is_instance_valid(root) or not is_instance_valid(vp):
		return false
	var cam := vp.get_camera_3d()
	if not is_instance_valid(cam):
		return false

	_ensure_ghost()
	var ray_o := cam.project_ray_origin(local_pos)
	var ray_d := cam.project_ray_normal(local_pos)

	# 1. Check RoomPuzzleBoard3D snap first
	var board_hit := _find_board_hit(root, ray_o, ray_d)
	if not board_hit.is_empty():
		var board: BoardScript = board_hit["board"]
		var cell: Vector2i = board_hit["cell"]
		var cells_arr := _extract_cells(data)
		var open_edges := _extract_open_edges(data)
		var eval := board.evaluate_doorway_links(cells_arr, open_edges, cell, _drag_rot)
		var valid := bool(eval.get("valid_footprint", false))
		var connected := int(eval.get("connected_edges", 0)) > 0
		var col := Color("22c55e", 0.55) if (valid and connected) else (Color("f59e0b", 0.55) if valid else Color("ef4444", 0.55))
		_update_ghost(board.to_global(board.grid_to_world(cell)), _drag_rot, Vector3(board.cell_size * 0.92, 0.25, board.cell_size * 0.92), col)
		return valid

	# 2. World Fallback raycast (ground plane y=0 or physics hit)
	var world_pos := _raycast_world(vp, ray_o, ray_d, float(data.get("grid_hint", 0.5)))
	_update_ghost(world_pos, _drag_rot, Vector3(1.8, 0.2, 1.8), Color("38bdf8", 0.48))
	return true


func on_viewport_drop(vp: SubViewport, local_pos: Vector2, data: Dictionary) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if not is_instance_valid(root) or not is_instance_valid(vp):
		cancel_drag()
		return
	var cam := vp.get_camera_3d()
	if not is_instance_valid(cam):
		cancel_drag()
		return
	var ray_o := cam.project_ray_origin(local_pos)
	var ray_d := cam.project_ray_normal(local_pos)

	var board_hit := _find_board_hit(root, ray_o, ray_d)
	if not board_hit.is_empty():
		_drop_onto_board(root, board_hit["board"], board_hit["cell"], data, _drag_rot)
	else:
		var world_pos := _raycast_world(vp, ray_o, ray_d, float(data.get("grid_hint", 0.5)))
		_drop_into_world(root, world_pos, data, _drag_rot)
	cancel_drag()


func _find_board_hit(root: Node, ray_o: Vector3, ray_d: Vector3) -> Dictionary:
	if not _drag_boards_cached:
		_cache_drag_boards(root)
	for b in _drag_boards:
		if not is_instance_valid(b):
			continue
		var board := b as BoardScript
		var cell := board.raycast_grid_cell(ray_o, ray_d)
		if cell.x >= 0:
			return {"board": board, "cell": cell}
	return {}


func _raycast_world(vp: SubViewport, ray_o: Vector3, ray_d: Vector3, grid_step: float) -> Vector3:
	var w3d := vp.find_world_3d()
	var hit_pos := Vector3.ZERO
	var got_hit := false
	if w3d != null and w3d.direct_space_state != null:
		var q := PhysicsRayQueryParameters3D.create(ray_o, ray_o + ray_d * 200.0)
		var res := w3d.direct_space_state.intersect_ray(q)
		if not res.is_empty():
			hit_pos = res["position"]
			got_hit = true
	if not got_hit:
		if absf(ray_d.y) > 0.0001:
			var t := -ray_o.y / ray_d.y
			if t > 0.0:
				hit_pos = ray_o + ray_d * t
				got_hit = true
	if not got_hit:
		hit_pos = ray_o + ray_d * 8.0
	if grid_step > 0.01 and not Input.is_key_pressed(KEY_ALT):
		hit_pos.x = snappedf(hit_pos.x, grid_step)
		hit_pos.z = snappedf(hit_pos.z, grid_step)
	return hit_pos


func _drop_onto_board(root: Node, board: BoardScript, cell: Vector2i, data: Dictionary, rot_deg: int) -> void:
	var cells_arr := _extract_cells(data)
	if not board.can_place_cells(cells_arr, cell, rot_deg):
		return
	var piece := _build_puzzle_piece(board, data, cells_arr)
	var ur := plugin.get_undo_redo() if plugin != null else null
	if ur != null:
		ur.create_action("拖放房间到拼图盘：%s" % piece.display_name, UndoRedo.MERGE_DISABLE, board)
		ur.add_do_method(self, "_do_register_piece", board, piece, cell, rot_deg, root)
		ur.add_do_reference(piece)
		ur.add_undo_method(self, "_undo_register_piece", board, piece)
		ur.commit_action()
	else:
		_do_register_piece(board, piece, cell, rot_deg, root)


func _do_register_piece(board: BoardScript, piece: PieceScript, cell: Vector2i, rot_deg: int, root: Node) -> void:
	if is_instance_valid(board) and is_instance_valid(piece):
		board.register_piece(piece, cell, rot_deg, root)


func _undo_register_piece(board: BoardScript, piece: PieceScript) -> void:
	if is_instance_valid(piece) and piece.get_parent() != null:
		piece.get_parent().remove_child(piece)
	if is_instance_valid(board):
		board.apply_board_state()


const StructureScript := preload("res://world/structure/LevelStructure3D.gd")


func _drop_parent(root: Node) -> Node:
	if root is StructureScript:
		return root
	if plugin != null and is_instance_valid(plugin.plan):
		var active: Node = plugin.plan.find_structure()
		if is_instance_valid(active) and (active == root or root.is_ancestor_of(active)):
			return active
	for n in root.find_children("*", "Node3D", true, false):
		if n is StructureScript:
			return n
	return root


func _drop_into_world(root: Node, world_pos: Vector3, data: Dictionary, rot_deg: int) -> void:
	var node := _instantiate_world_node(data)
	if node == null:
		return
	var target := _drop_parent(root)
	if target is Node3D:
		var t3 := target as Node3D
		node.position = t3.to_local(world_pos)
		node.rotation = Vector3(0.0, -deg_to_rad(float(rot_deg)) - t3.global_rotation.y, 0.0)
	else:
		node.position = world_pos
		node.rotation = Vector3(0.0, -deg_to_rad(float(rot_deg)), 0.0)
	var ur := plugin.get_undo_redo() if plugin != null else null
	if ur != null:
		ur.create_action("拖放资产到场景：%s" % str(data.get("display_name", node.name)), UndoRedo.MERGE_DISABLE, root)
		ur.add_do_method(self, "_do_add_world_node", root, target, node)
		ur.add_do_reference(node)
		ur.add_undo_method(self, "_undo_add_world_node", target, node)
		ur.commit_action()
	else:
		_do_add_world_node(root, target, node)


func _do_add_world_node(root: Node, target: Node, node: Node3D) -> void:
	if not is_instance_valid(root) or not is_instance_valid(target) or not is_instance_valid(node):
		return
	if node.get_parent() != target:
		target.add_child(node)
	node.owner = root
	var sel := EditorInterface.get_selection()
	if sel != null:
		sel.clear()
		sel.add_node(node)
		EditorInterface.edit_node(node)


func _undo_add_world_node(target: Node, node: Node3D) -> void:
	if is_instance_valid(node) and is_instance_valid(target) and node.get_parent() == target:
		target.remove_child(node)


func _build_puzzle_piece(board: BoardScript, data: Dictionary, cells_arr: Array[Vector2i]) -> PieceScript:
	var piece: PieceScript = null
	var child_node := _instantiate_world_node(data)
	if child_node is PieceScript:
		piece = child_node as PieceScript
	else:
		piece = PieceScript.new()
		if child_node != null:
			piece.add_child(child_node)
	var base_id := str(data.get("entry_id", "Room"))
	piece.piece_id = board.make_unique_piece_id(base_id)
	piece.name = piece.piece_id
	piece.display_name = str(data.get("display_name", piece.piece_id))
	piece.structure_type = str(data.get("structure_type", "compound"))
	piece.piece_color = Color(data.get("piece_color", Color("38bdf8")))
	piece.cells = cells_arr
	piece.open_edges = _extract_open_edges(data)
	return piece


func _instantiate_world_node(data: Dictionary) -> Node3D:
	var src := str(data.get("source", ""))
	if src == "scene":
		var sp := str(data.get("scene_path", ""))
		if sp != "" and ResourceLoader.exists(sp):
			var packed := ResourceLoader.load(sp) as PackedScene
			if packed != null:
				var inst := packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
				if inst is Node3D:
					return inst as Node3D
				if inst != null:
					inst.free()
	elif src == "catalog":
		var entry: Dictionary = data.get("entry", {})
		if not entry.is_empty():
			var node := Components.create_entry(entry)
			if node is Node3D:
				return node as Node3D
			if node != null:
				node.free()
	return null


func _extract_cells(data: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var raw = data.get("cells", [])
	if raw is Array and not raw.is_empty():
		for c in raw:
			out.append(Vector2i(c))
		return out
	out.append(Vector2i(0, 0))
	return out


func _extract_open_edges(data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var raw = data.get("open_edges", [])
	if raw is Array:
		for e in raw:
			out.append(str(e))
	return out


func _ensure_ghost() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if not is_instance_valid(root):
		return
	if is_instance_valid(_ghost) and _ghost.get_parent() == root:
		return
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = Node3D.new()
	_ghost.name = "_ArchBuilderDropGhost"
	_ghost.set_meta(Adopt.TRANSIENT, true)
	_ghost.set_meta(Adopt.NO_PICK, true)
	_ghost_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.2, 0.25, 2.2)
	_ghost_mesh.mesh = box
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.albedo_color = Color("38bdf8", 0.5)
	_ghost_mesh.material_override = _ghost_mat
	_ghost_mesh.set_meta(Adopt.TRANSIENT, true)
	_ghost_mesh.set_meta(Adopt.NO_PICK, true)
	_ghost.add_child(_ghost_mesh)
	root.add_child(_ghost)


func _update_ghost(world_pos: Vector3, rot_deg: int, box_size: Vector3, col: Color) -> void:
	if not is_instance_valid(_ghost):
		return
	_ghost.global_position = world_pos + Vector3(0.0, box_size.y * 0.5, 0.0)
	_ghost.rotation = Vector3(0.0, -deg_to_rad(float(rot_deg)), 0.0)
	if is_instance_valid(_ghost_mesh) and _ghost_mesh.mesh is BoxMesh:
		(_ghost_mesh.mesh as BoxMesh).size = box_size
	if _ghost_mat != null:
		_ghost_mat.albedo_color = col
