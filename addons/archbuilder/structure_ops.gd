@tool
extends RefCounted
## Editor operations shared by the 2D-tab plan, the 3D gizmo and the dock: undoable add,
## delete, duplicate, move and rotate in plan space, and "edit then commit" undo steps
## built from before/after snapshots of a node's saved properties.

const Wall := preload("res://world/building/recipes/Walls/SmartWall3D.gd")
const FloorZone := preload("res://world/building/recipes/Floors/SmartFloorZone3D.gd")
const Stair := preload("res://world/building/recipes/Stairs/SmartStair3D.gd")
const Anchor := preload("res://world/structure/LevelAnchor3D.gd")
const Station := preload("res://world/structure/LevelStation3D.gd")
const Column := preload("res://world/structure/StructureColumn3D.gd")
const Arch := preload("res://world/structure/StructureArch3D.gd")
const Colonnade := preload("res://world/structure/Colonnade3D.gd")
const Assembly := preload("res://world/structure/StructureAssembly3D.gd")
const Trigger := preload("res://world/structure/LevelTrigger3D.gd")
const Mover := preload("res://world/structure/LevelMover3D.gd")
const Piece := preload("res://world/structure/StructurePiece3D.gd")
const Note := preload("res://world/structure/LevelNote3D.gd")
const Help := preload("res://addons/archbuilder/piece_help.gd")

## Group (child of the structure) each kind of new node is filed under.
const GROUPS := {"wall": "Walls", "floor": "Floors", "anchor": "Anchors", "station": "Stations",
	"column": "Structure", "arch": "Structure", "colonnade": "Structure", "stair": "Stairs",
	"trigger": "Triggers", "mover": "Movers", "assembly": "Structure", "component": "Components", "note": "Notes",
	"env": "Environment", "instrument": "Instruments", "route": "Actors",
	"tea_piece": "Props", "hillside_piece": "Props",
	"period_piece": "Structure", "envelope_piece": "Structure", "workshop_piece": "Structure"}

var plugin: EditorPlugin

func _init(p: EditorPlugin) -> void:
	plugin = p

## Editor-corner toast for a refused action (the plugin owns the toaster).
func notify(text: String, warn := false) -> void:
	plugin.notify(text, warn)

## What an edit touched, as the History dock names it: 墙「Wall3」 for one node, "3 个构件"
## for several. Every undo step of the plugin reads "<verb><describe()>…".
static func describe(nodes: Array) -> String:
	if nodes.size() == 1 and is_instance_valid(nodes[0]):
		var kind: String = "结构根" if nodes[0] is LevelStructure3D else Help.of(Help.kind_of(nodes[0])).name.get_slice(" ", 0)
		if kind == "普通节点":
			kind = "构件"
		return "%s「%s」" % [kind, nodes[0].name]
	return "选中的 %d 个构件" % nodes.size()

func scene_root() -> Node:
	return EditorInterface.get_edited_scene_root()

func undo() -> EditorUndoRedoManager:
	return plugin.get_undo_redo() if is_instance_valid(plugin) else null

# ── snapshots ─────────────────────────────────────────────────────────────────

static func snapshot(node: Object) -> Dictionary:
	var out := {}
	for prop in node.get_property_list():
		if prop.usage & PROPERTY_USAGE_STORAGE and prop.name not in ["script", "owner", "scene_file_path"]:
			var v = node.get(prop.name)
			out[prop.name] = v.duplicate(true) if (v is Array or v is Dictionary) else v
	return out

static func restore(node: Object, snap: Dictionary) -> void:
	for k in snap:
		if node.get(k) != snap[k]:
			node.set(k, snap[k])

## One undo step for edits already applied to `nodes` since `before` was taken.
static func top_level(nodes: Array) -> Array:
	var out: Array = []
	for n in nodes:
		if not is_instance_valid(n) or not (n is Node):
			continue
		var dominated := false
		for m in nodes:
			if m != n and is_instance_valid(m) and m is Node and (m as Node).is_ancestor_of(n):
				dominated = true
				break
		if not dominated:
			out.append(n)
	return out

## Commit a handle drag. Walls whose start handle moved get their origin put back on the
## start point first (children shifted to stay put), all in the same undo step.
func commit_drag(action: String, node: Node, before: Dictionary) -> void:
	if not is_instance_valid(node):
		return
	var nodes: Array = [node]
	var befores: Array = [before]
	if node.has_method("recenter_origin") and not node.start_point.is_zero_approx():
		for c in node.authored_children():
			nodes.append(c)
			befores.append(snapshot(c))
		Piece.magnet_suspended = true
		node.recenter_origin()
		Piece.magnet_suspended = false
	commit(action, nodes, befores)

func commit(action: String, nodes: Array, before: Array) -> void:
	var changes: Array = []
	for i in mini(nodes.size(), before.size()):
		var node: Object = nodes[i]
		if not is_instance_valid(node):
			continue
		var after := snapshot(node)
		var diffs: Array = []
		for k in after:
			if not before[i].has(k) or after[k] != before[i][k]:
				diffs.append([k, after[k], before[i].get(k)])
		if not diffs.is_empty():
			changes.append([node, diffs])
	if changes.is_empty():
		return
	var ur := undo()
	if ur == null:
		return
	ur.create_action(action, UndoRedo.MERGE_DISABLE, scene_root())
	for entry in changes:
		var node: Object = entry[0]
		for d in entry[1]:
			ur.add_do_property(node, d[0], d[1])
			ur.add_undo_property(node, d[0], d[2])
		if node is Piece:
			ur.add_do_method(node, "mesh_changed")
			ur.add_undo_method(node, "mesh_changed")
	ur.commit_action(false)

# ── plan-space helpers ────────────────────────────────────────────────────────

static func relative(structure: Node3D, node: Node3D) -> Transform3D:
	var xf := node.transform
	var p := node.get_parent()
	while p != null and p != structure:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf

## Transform from the node's parent space to structure space.
static func parent_to_structure(structure: Node3D, node: Node3D) -> Transform3D:
	var p := node.get_parent()
	if p is Node3D and p != structure:
		return relative(structure, p as Node3D)
	return Transform3D.IDENTITY

static func move_plan(structure: Node3D, node: Node3D, delta: Vector2) -> void:
	var p := parent_to_structure(structure, node)
	if absf(p.basis.determinant()) < 1e-6:
		return
	node.position += p.basis.inverse() * Vector3(delta.x, 0, delta.y)

## Rotate about a plan point (structure space), around the vertical axis.
static func rotate_plan(structure: Node3D, node: Node3D, centre: Vector2, angle: float) -> void:
	var p := parent_to_structure(structure, node)
	if absf(p.basis.determinant()) < 1e-6:
		return
	var c := Vector3(centre.x, 0, centre.y)
	var spin := Transform3D(Basis(Vector3.UP, angle), Vector3.ZERO)
	var world := Transform3D(Basis(), c) * spin * Transform3D(Basis(), -c) * relative(structure, node)
	node.transform = p.affine_inverse() * world

# ── structure tree ────────────────────────────────────────────────────────────

## Existing group, or a new one registered in the open undo action `ur` (it goes away with it).
func _group_in(structure: Node3D, title: String, ur: EditorUndoRedoManager) -> Node3D:
	var g := structure.get_node_or_null(title) as Node3D
	if g == null:
		g = Node3D.new()
		g.name = title
		ur.add_do_method(structure, "add_child", g, true)
		ur.add_do_method(g, "set_owner", scene_root())
		ur.add_do_reference(g)
		ur.add_undo_method(structure, "remove_child", g)
	return g

## Add `node` under the structure's group for `kind` at plan transform `at` (structure space).
## `children` ([node, name, local position] each) join `node` in the same undo step.
## `action` overrides the History name (default: "添加" + what the node is).
func add(structure: Node3D, kind: String, node: Node3D, title: String, at := Transform3D.IDENTITY, children: Array = [], action := "") -> Node3D:
	var ur := undo()
	if ur == null:
		if is_instance_valid(node):
			node.free()
		for c in children:
			if c.size() > 0 and is_instance_valid(c[0]):
				(c[0] as Node).free()
		return null
	node.name = title
	var action_name := action
	if action_name == "":
		var shown := describe([node])
		if kind == "component":
			shown = "构件「%s」" % (str(plugin.call("component_label", title)) if plugin.has_method("component_label") else title)
		action_name = "添加" + shown
	ur.create_action(action_name, UndoRedo.MERGE_DISABLE, scene_root())
	var parent := _group_in(structure, GROUPS.get(kind, "Components"), ur)
	var parent_xf := relative(structure, parent)
	node.transform = parent_xf.affine_inverse() * at if absf(parent_xf.basis.determinant()) >= 1e-6 else at
	ur.add_do_method(parent, "add_child", node, true)
	ur.add_do_method(node, "set_owner", scene_root())
	ur.add_do_reference(node)
	ur.add_undo_method(parent, "remove_child", node)
	for c in children:
		var child: Node3D = c[0]
		child.name = c[1]
		child.position = c[2]
		ur.add_do_method(node, "add_child", child, true)
		ur.add_do_method(child, "set_owner", scene_root())
		ur.add_do_reference(child)
		ur.add_undo_method(node, "remove_child", child)
	ur.commit_action()
	return node

func delete(nodes: Array) -> void:
	var targets := top_level(nodes)
	if targets.is_empty():
		return
	var ur := undo()
	if ur == null:
		return
	ur.create_action("删除%s" % describe(targets), UndoRedo.MERGE_DISABLE, scene_root())
	targets.sort_custom(func(a: Node, b: Node): return a.get_index() < b.get_index())
	for node: Node in targets:
		var parent := node.get_parent()
		if parent == null:
			continue
		var owned: Array = [node] + node.find_children("*", "", true, false).filter(func(n): return n.owner == scene_root())
		ur.add_do_method(parent, "remove_child", node)
		ur.add_undo_method(parent, "add_child", node, true)
		ur.add_undo_method(parent, "move_child", node, node.get_index())
		for n in owned:
			ur.add_undo_method(n, "set_owner", scene_root())
		ur.add_undo_reference(node)
	ur.commit_action()

func duplicate(structure: Node3D, nodes: Array, offset: Vector2) -> Array:
	var targets := top_level(nodes)
	if targets.is_empty():
		return []
	var out: Array = []
	var ur := undo()
	if ur == null:
		return []
	ur.create_action("复制%s" % describe(targets), UndoRedo.MERGE_DISABLE, scene_root())
	for raw_node: Node in targets:
		if not raw_node is Node3D:
			continue
		var node := raw_node as Node3D
		var parent := node.get_parent()
		if parent == null:
			continue
		var copy := node.duplicate(Node.DUPLICATE_SIGNALS | Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION) as Node3D
		if copy == null:
			continue
		var authored_copies: Array = [copy]
		_prune_and_collect_authored(copy, node, authored_copies)
		var p := parent_to_structure(structure, node)
		if absf(p.basis.determinant()) >= 1e-6:
			copy.position += p.basis.inverse() * Vector3(offset.x, 0, offset.y)
		ur.add_do_method(parent, "add_child", copy, true)
		for n in authored_copies:
			ur.add_do_method(n, "set_owner", scene_root())
		ur.add_do_reference(copy)
		ur.add_undo_method(parent, "remove_child", copy)
		out.append(copy)
	ur.commit_action()
	return out

static func _prune_and_collect_authored(copy_node: Node, src_node: Node, out_authored: Array) -> void:
	if src_node.scene_file_path != "":
		return
	var count := mini(copy_node.get_child_count(), src_node.get_child_count())
	for i in range(count - 1, -1, -1):
		var src_child := src_node.get_child(i)
		var copy_child := copy_node.get_child(i)
		if Piece.is_generated(src_child) or src_child.has_meta(&"_structure_generated"):
			copy_node.remove_child(copy_child)
			copy_child.free()
		else:
			out_authored.append(copy_child)
			_prune_and_collect_authored(copy_child, src_child, out_authored)

# ── factories (plan coordinates in structure space) ───────────────────────────

static func at_plan(p: Vector2, y := 0.0) -> Transform3D:
	return Transform3D(Basis(), Vector3(p.x, y, p.y))

## Unplaced node + where it goes: {node, kind, title, at}. Preview and add share these, so
## what the dock shows is exactly what lands in the scene.
static func _made(kind: String, node: Node3D, title: String, at: Vector2) -> Dictionary:
	return {"node": node, "kind": kind, "title": title, "at": at_plan(at)}

## Default piece of `kind` for a drop at plan point `c`, not in any scene (dock preview).
static func make(kind: String, c: Vector2) -> Dictionary:
	match kind:
		"wall": return make_wall(c, c + Vector2(4, 0))
		"floor": return make_floor(Rect2(c - Vector2(2, 2), Vector2(4, 4)))
		"column": return make_column(c)
		"arch": return make_arch(c, c + Vector2(3, 0))
		"colonnade": return make_colonnade(c, c + Vector2(7.5, 0))
		"stair": return make_stair(c, c + Vector2(4, 0))
		"trigger": return make_trigger(Rect2(c - Vector2.ONE, Vector2(2, 2)))
		"mover": return make_mover(Rect2(c - Vector2(1, 0.2), Vector2(2, 0.4)))
		"station": return make_station(Rect2(c - Vector2(0.5, 0.5), Vector2.ONE))
		"anchor": return make_anchor(c)
		"note": return make_note(c)
		"tea_piece": return _made_script("tea_piece", "res://levels/prologue_imperial_tower/TeaPiece.gd", "茶摊器物", c)
		"hillside_piece": return _made_script("hillside_piece", "res://levels/prologue_imperial_tower/HillsidePiece.gd", "山城烘焙件", c)
		"period_piece": return _made_script("period_piece", "res://levels/prologue_imperial_tower/PeriodPiece.gd", "时代细木构", c)
		"envelope_piece": return _made_script("envelope_piece", "res://levels/prologue_imperial_tower/EnvelopePiece.gd", "体量研究块", c)
		"workshop_piece": return _made_script("workshop_piece", "res://levels/prologue_imperial_tower/WorkshopPiece.gd", "工坊构件", c)
	return {}

static func _made_script(kind: String, script_path: String, title: String, at: Vector2) -> Dictionary:
	if not ResourceLoader.exists(script_path):
		return {}
	var scr := load(script_path) as Script
	if scr == null:
		return {}
	var node := scr.new() as Node3D
	if node == null:
		return {}
	return _made(kind, node, title, at)

static func make_wall(a: Vector2, b: Vector2, height := 2.75, thickness := 0.15) -> Dictionary:
	var w: Node3D = Wall.new()
	w.grid_snap = 0.0
	w.start_point = Vector3.ZERO
	w.end_point = Vector3(b.x - a.x, 0, b.y - a.y)
	w.wall_height = height
	w.wall_thickness = thickness
	w.skirting_enabled = false
	return _made("wall", w, "Wall", a)

static func make_floor(rect: Rect2) -> Dictionary:
	var f: Node3D = FloorZone.new()
	var h := rect.size * 0.5
	f.polygon = PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)])
	f.floor_thickness = 0.15
	f.ceiling_enabled = true
	f.ceiling_height = 3.0
	return _made("floor", f, "Floor", rect.get_center())

static func make_column(p: Vector2) -> Dictionary:
	return _made("column", Column.new(), "Column", p)

static func make_arch(a: Vector2, b: Vector2) -> Dictionary:
	var arch: Node3D = Arch.new()
	arch.end_point = Vector3(b.x - a.x, 0, b.y - a.y)
	arch.rise = clampf(a.distance_to(b) * 0.55, 0.2, 6.0)
	return _made("arch", arch, "Arch", a)

static func make_colonnade(a: Vector2, b: Vector2) -> Dictionary:
	var c: Node3D = Colonnade.new()
	c.end_point = Vector3(b.x - a.x, 0, b.y - a.y)
	c.bays = maxi(1, roundi(a.distance_to(b) / 2.5))
	return _made("colonnade", c, "Colonnade", a)

static func make_stair(a: Vector2, b: Vector2, rise := 3.0) -> Dictionary:
	var s: Node3D = Stair.new()
	s.start_point = Vector3.ZERO
	s.end_point = Vector3(b.x - a.x, rise, b.y - a.y)
	return _made("stair", s, "Stair", a)

static func make_trigger(rect: Rect2) -> Dictionary:
	var t: Node3D = Trigger.new()
	t.size = Vector3(maxf(0.5, rect.size.x), 2.2, maxf(0.5, rect.size.y))
	return _made("trigger", t, "Trigger", rect.get_center())

static func make_station(rect: Rect2) -> Dictionary:
	var s: Node3D = Station.new()
	s.footprint = Vector2(maxf(0.2, rect.size.x), maxf(0.2, rect.size.y))
	return _made("station", s, "Station", rect.get_center())

static func make_mover(rect: Rect2) -> Dictionary:
	var m: Node3D = Mover.new()
	m.plan_size = Vector2(maxf(0.3, rect.size.x), maxf(0.3, rect.size.y))
	return _made("mover", m, "Mover", rect.get_center())

static func make_anchor(p: Vector2) -> Dictionary:
	var a: Node3D = Anchor.new()
	a.anchor_id = "anchor"
	return _made("anchor", a, "Anchor", p)

static func make_note(p: Vector2, title := "注释") -> Dictionary:
	var n: Node3D = Note.new()
	n.title = title
	return _made("note", n, "Note", p)

## Put a made piece into the structure (one undo step).
func place(structure: Node3D, made: Dictionary) -> Node3D:
	return add(structure, made.kind, made.node, made.title, made.at)

func add_wall(structure: Node3D, a: Vector2, b: Vector2, height := 2.75, thickness := 0.15) -> Node3D:
	return place(structure, make_wall(a, b, height, thickness))

func add_floor(structure: Node3D, rect: Rect2) -> Node3D:
	return place(structure, make_floor(rect))

func add_column(structure: Node3D, p: Vector2) -> Node3D:
	return place(structure, make_column(p))

func add_arch(structure: Node3D, a: Vector2, b: Vector2) -> Node3D:
	return place(structure, make_arch(a, b))

func add_colonnade(structure: Node3D, a: Vector2, b: Vector2) -> Node3D:
	return place(structure, make_colonnade(a, b))

func add_stair(structure: Node3D, a: Vector2, b: Vector2, rise := 3.0) -> Node3D:
	return place(structure, make_stair(a, b, rise))

func add_trigger(structure: Node3D, rect: Rect2) -> Node3D:
	return place(structure, make_trigger(rect))

func add_station(structure: Node3D, rect: Rect2) -> Node3D:
	return place(structure, make_station(rect))

func add_mover(structure: Node3D, rect: Rect2) -> Node3D:
	return place(structure, make_mover(rect))

func add_anchor(structure: Node3D, p: Vector2) -> Node3D:
	return place(structure, make_anchor(p))

func add_note(structure: Node3D, p: Vector2, title := "注释") -> Node3D:
	return place(structure, make_note(p, title))

## Wrap authored nodes into a new StructureAssembly3D at their centre (one undo step).
func group_into_assembly(structure: Node3D, nodes: Array) -> Node3D:
	var targets := top_level(nodes).filter(func(n): return n is Node3D)
	if targets.is_empty():
		return null
	nodes = targets
	var centre := Vector3.ZERO
	for n: Node3D in nodes:
		centre += relative(structure, n).origin
	centre /= float(nodes.size())
	centre.y = 0.0
	var ur := undo()
	if ur == null:
		return null
	ur.create_action("把%s组合为结构组" % describe(nodes), UndoRedo.MERGE_DISABLE, scene_root())
	var parent := _group_in(structure, "Structure", ur)
	var assembly: Node3D = Assembly.new()
	assembly.name = "Assembly"
	var parent_xf := relative(structure, parent)
	var target_xf := Transform3D(Basis(), centre)
	assembly.transform = parent_xf.affine_inverse() * target_xf if absf(parent_xf.basis.determinant()) >= 1e-6 else target_xf
	ur.add_do_method(parent, "add_child", assembly, true)
	ur.add_do_method(assembly, "set_owner", scene_root())
	ur.add_do_reference(assembly)
	for n: Node3D in nodes:
		var old_parent := n.get_parent()
		if old_parent == null:
			continue
		var keep := relative(structure, n)
		var inside := Transform3D(Basis(), centre).affine_inverse() * keep
		var owned: Array = [n] + n.find_children("*", "", true, false).filter(func(c): return c.owner == scene_root())
		ur.add_do_method(old_parent, "remove_child", n)
		ur.add_do_method(assembly, "add_child", n, true)
		ur.add_do_property(n, "transform", inside)
		for c in owned:
			ur.add_do_method(c, "set_owner", scene_root())
		ur.add_undo_method(assembly, "remove_child", n)
		ur.add_undo_method(old_parent, "add_child", n, true)
		ur.add_undo_method(old_parent, "move_child", n, n.get_index())
		ur.add_undo_property(n, "transform", n.transform)
		for c in owned:
			ur.add_undo_method(c, "set_owner", scene_root())
	ur.add_undo_method(parent, "remove_child", assembly)
	ur.commit_action()
	return assembly
