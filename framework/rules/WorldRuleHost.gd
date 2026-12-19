extends Node
class_name WorldRuleHost
## WorldOS: the resident rules of the world, for one level (framework/rules/README.md).
## AcademyLevelBase gives every level one. Which rules exist is project data — the script list in
## project settings `academy/world_rules/systems`, read like autoloads — and a level never
## switches a rule: the host looks for the nodes that carry each rule's tags (groups) inside the
## level and wakes only those rules. A room with one switched lamp and one quantum door wakes the
## quantum rule alone; with no branch cut the spin rule is not even instantiated (nothing to
## process, nothing to configure).
##
## Every awake rule writes to one blackboard of facts with identifier keys (phase_<axis>,
## variant_<id>, anchored_<id>, collapsed_<id>…); rules stepped later see what earlier ones just
## wrote, so a quantum anchor can pin a branch cut's phase with no code joining the two. Nodes in
## the group `fact_reader` (FactSwitch3D, PortalPort3D gates, PhaseIndicator3D gauges) read it
## every physics step through `apply_facts(facts, ctx)`.

signal attached()
signal facts_changed(keys: PackedStringArray)
## A fact reader swapped a shape in or out of the tree (interactables may have come or gone).
signal shapes_changed()

const SETTING := "academy/world_rules/systems"
const READER_GROUP := &"fact_reader"
const PROBE_GROUP := &"rule_probe"
const SAVE_DIR := "user://world_rules/"

var scope: Node
var level: Node
var ui_layer: CanvasLayer
var systems: Array[WorldRuleSystem] = []
## Registered rules that found nothing to bite on in this level.
var dormant := PackedStringArray()
var facts := {}
## Save slot of this level's one-shot states ("" = nothing is saved); `save_path` overrides the file.
var save_key := ""
var save_path := ""
## Callable() -> Node3D (null = fall back); default: the first node of the group "player" inside the scope.
var player_provider := Callable()
## Callable() -> Transform3D; default: the viewport's current camera.
var eye_provider := Callable()
var is_attached := false
var debug_visible := false
var readers: Array[Node] = []
var _keys := {}

var _suspended := {}

static var _registry: Array = []
static var _registry_override := PackedStringArray()

# ── registry ─────────────────────────────────────────────────────────────────

## Every registered rule: [{rule_id, title_zh, title_en, tags, script}], in registry order.
static func registered() -> Array:
	if _registry.is_empty():
		var paths: PackedStringArray = _registry_override if not _registry_override.is_empty() \
			else PackedStringArray(ProjectSettings.get_setting(SETTING, PackedStringArray()))
		for path in paths:
			if not ResourceLoader.exists(path):
				push_error("WorldRuleHost: registered rule script missing: %s" % path)
				continue
			var script := load(path) as Script
			if script != null:
				_registry.append(WorldRuleSystem.meta_of(script))
	return _registry

## Tests: run with this list of rule scripts instead of the project's (empty = back to the project's).
static func override_registry(paths: PackedStringArray) -> void:
	_registry_override = paths
	_registry.clear()

## The nodes inside `root` (itself included) that are in any of `tags` — also those inside a shape
## that a shape holder under `root` keeps out of the tree right now (a sector's other variant, a
## fact switch's other shape): the morning room that is not there yet still wakes its rules.
static func tagged_in(root: Node, tags: PackedStringArray) -> Array[Node]:
	var out: Array[Node] = []
	if root == null or not root.is_inside_tree():
		return out
	for t in tags:
		for n in root.get_tree().get_nodes_in_group(StringName(t)):
			if (n == root or root.is_ancestor_of(n)) and not out.has(n):
				out.append(n)
	for shape in shapes_out_of_tree(root):
		_collect_tagged(shape, tags, out)
	return out

## Shapes kept out of the tree by the shape holders under `root` (anything with `variant_nodes()`:
## ObservedSector3D, FactSwitch3D), nested ones too → the holder that keeps each.
static func shapes_out_of_tree(root: Node) -> Dictionary:
	var out := {}
	if root == null:
		return out
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.has_method(&"variant_nodes"):
			for v in n.variant_nodes():
				if is_instance_valid(v) and v.get_parent() == null and not out.has(v):
					out[v] = n
					stack.append(v)
		for c in n.get_children():
			stack.append(c)
	return out

static func _collect_tagged(node: Node, tags: PackedStringArray, out: Array[Node]) -> void:
	for t in tags:
		if node.is_in_group(StringName(t)):
			if not out.has(node):
				out.append(node)
			break
	for c in node.get_children(true):   # rule drawings hang as internal children
		_collect_tagged(c, tags, out)

## The rules a subtree would wake: [{rule_id, title_zh, title_en, tags, count, nodes}] (editor
## badges, the F2 blueprint, tests).
static func rules_in(root: Node) -> Array:
	var out := []
	for m in registered():
		var nodes := tagged_in(root, m.tags)
		if not nodes.is_empty():
			var row: Dictionary = m.duplicate()
			row.erase("script")
			row["count"] = nodes.size()
			row["nodes"] = nodes
			out.append(row)
	return out

## Fact names published by all tagged rule nodes under `root` (for design-time expression checks).
static func published_facts_in(root: Node) -> PackedStringArray:
	var seen := {}
	var out := PackedStringArray()
	if root == null or not root.is_inside_tree():
		return out
	for m in registered():
		for n in tagged_in(root, m.tags):
			if is_instance_valid(n) and n.has_method(&"published_facts"):
				for f in n.published_facts():
					var k := str(f)
					if not seen.has(k):
						seen[k] = true
						out.append(k)
	return out

# ── attach ───────────────────────────────────────────────────────────────────

## Find the tagged nodes under `scope_node` and wake their rules. Again = start over.
func attach(scope_node: Node, level_node: Node = null, ui: CanvasLayer = null) -> void:
	detach()
	scope = scope_node
	level = level_node
	ui_layer = ui
	var pending: Array[Dictionary] = []
	var reg := registered()
	for i in reg.size():
		var m: Dictionary = reg[i]
		var nodes := tagged_in(scope, m.tags)
		if nodes.is_empty():
			dormant.append(m.rule_id)
			continue
		var sys: WorldRuleSystem = m.script.new()
		sys.name = "Rule_" + str(m.rule_id).replace("-", "")
		sys.host = self
		pending.append({"sys": sys, "nodes": nodes, "priority": sys.phase_priority(), "order": i})
	# Stable sort by phase_priority() ascending (ties keep registry order).
	pending.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.order) < int(b.order) if int(a.priority) == int(b.priority) else int(a.priority) < int(b.priority)
	)
	for entry in pending:
		var sys: WorldRuleSystem = entry.sys
		add_child(sys)
		systems.append(sys)
		sys.attach(entry.nodes)
	_load_saved()
	readers.clear()
	_keys.clear()
	var held := shapes_out_of_tree(scope)
	for n in tagged_in(scope, PackedStringArray([READER_GROUP])):
		if n.has_method(&"apply_facts"):
			readers.append(n)
			_keys[n] = _key_of(n, held)
	_refresh(0.0)
	is_attached = true
	set_physics_process(not systems.is_empty() or not readers.is_empty())
	attached.emit()

func detach() -> void:
	for s in systems:
		remove_child(s)
		s.queue_free()
	systems.clear()
	dormant.clear()
	readers.clear()
	facts.clear()
	is_attached = false

func system(rule_id: String) -> WorldRuleSystem:
	for s in systems:
		if s.rule_id() == rule_id:
			return s
	return null

func is_awake(rule_id: String) -> bool:
	return system(rule_id) != null

func awake_ids() -> PackedStringArray:
	return PackedStringArray(systems.map(func(s): return s.rule_id()))

# ── who and where ────────────────────────────────────────────────────────────

func player() -> Node3D:
	if player_provider.is_valid():
		var p := player_provider.call() as Node3D
		if p != null:
			return p
	if scope != null and scope.is_inside_tree():
		for n in scope.get_tree().get_nodes_in_group(&"player"):
			if n is Node3D and (scope == n or scope.is_ancestor_of(n)):
				return n
	return null

func eye_transform() -> Transform3D:
	if eye_provider.is_valid():
		return eye_provider.call()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_transform if cam != null else Transform3D.IDENTITY

func space() -> PhysicsDirectSpaceState3D:
	var n := scope as Node3D
	if not is_instance_valid(n) or not n.is_inside_tree() or n.get_world_3d() == null:
		return null
	return n.get_world_3d().direct_space_state

# ── stepping ─────────────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	if is_attached:
		step(delta)

## One step of every awake rule, then the readers (also what tests drive).
func step(delta: float) -> void:
	if not _suspended.is_empty():
		return
	var changed := PackedStringArray()
	for s in systems:
		s.step(delta)
		changed.append_array(_merge(s.facts()))
	if not changed.is_empty():
		facts_changed.emit(changed)
	_apply_readers(delta)

func fact(key: String, default_value = null):
	return facts.get(key, default_value)

func _merge(more: Dictionary) -> PackedStringArray:
	var changed := PackedStringArray()
	for k in more:
		var key := str(k)
		if not facts.has(key) or facts[key] != more[k]:
			facts[key] = more[k]
			changed.append(key)
	return changed

func _refresh(delta: float) -> void:
	var changed := PackedStringArray()
	for s in systems:
		changed.append_array(_merge(s.facts()))
	if not changed.is_empty():
		facts_changed.emit(changed)
	_apply_readers(delta)

func _apply_readers(delta: float) -> void:
	if readers.is_empty():
		return
	var ctx := {
		"eye": eye_transform(),
		"space": space(),
		"player": player(),
		"delta": delta,
		"eyes_closed": bool(facts.get("eyes_closed", false)),
	}
	for s in systems:
		var extra := s.reader_context()
		for k in extra:
			ctx[k] = extra[k]
	var swapped := false
	for r in readers:
		if is_instance_valid(r) and r.is_inside_tree() and r.apply_facts(facts, ctx):
			swapped = true
	if swapped:
		shapes_changed.emit()

# ── the player's hands, pauses, debug ────────────────────────────────────────

## Level actions the awake rules answer themselves (true = handled).
func handle_action(action_id: String) -> bool:
	for s in systems:
		if s.handle_action(action_id):
			_refresh(0.0)
			return true
	return false

## Freeze every rule for `reason` (open menu, blueprint, cut-scene); every reason must be lifted.
func set_suspended(reason: String, on: bool) -> void:
	if on:
		_suspended[reason] = true
	else:
		_suspended.erase(reason)
	for s in systems:
		s.set_suspended(not _suspended.is_empty())

func is_suspended() -> bool:
	return not _suspended.is_empty()

## Show the rule drawings (cut sheets, port frames, anchor lines, room badges) in the game.
func set_debug_visible(on: bool) -> void:
	debug_visible = on
	if not is_inside_tree():
		return
	get_tree().set_meta(&"rule_debug_visible", on)
	if scope == null:
		return
	for n in tagged_in(scope, PackedStringArray([str(RuleGizmo.GROUP)])):
		if n is Node3D:
			(n as Node3D).visible = on
	for p in tagged_in(scope, PackedStringArray([PROBE_GROUP])):
		if p.has_method(&"refresh"):
			p.refresh()

# ── state ────────────────────────────────────────────────────────────────────

## A reader's name in snapshots: its path from the scope, the same whether its shape is in the
## tree or kept out of it (then through the holder: "Room302/Layout/Morning/VentSheet").
func reader_key(r: Node) -> String:
	if _keys.has(r):
		return _keys[r]
	return _key_of(r, shapes_out_of_tree(scope))

func _key_of(n: Node, held: Dictionary) -> String:
	if n.is_inside_tree() and scope != null and scope.is_inside_tree():
		return str(scope.get_path_to(n))
	var top := n
	while top.get_parent() != null:
		top = top.get_parent()
	var holder = held.get(top)
	if holder == null:
		return str(n.name)
	var inner := str(top.get_path_to(n))
	return _key_of(holder, held) + "/" + str(top.name) + ("" if inner == "." else "/" + inner)

func capture() -> Dictionary:
	var snap := {"rules": {}, "readers": {}}
	for s in systems:
		snap.rules[s.rule_id()] = s.capture()
	for r in readers:
		if is_instance_valid(r) and r.has_method(&"capture_state"):
			snap.readers[reader_key(r)] = r.capture_state()
	return snap

func restore(snap: Dictionary) -> void:
	for s in systems:
		if snap.get("rules", {}).has(s.rule_id()):
			s.restore(snap.rules[s.rule_id()])
	for r in readers:
		var key := reader_key(r)
		if is_instance_valid(r) and r.has_method(&"restore_state") and snap.get("readers", {}).has(key):
			r.restore_state(snap.readers[key])
	_refresh(0.0)
	shapes_changed.emit()

func save_file() -> String:
	if save_path != "":
		return save_path
	return SAVE_DIR + save_key + ".json" if save_key != "" else ""

## Write what must outlive the level (one-shot collapses) to its save slot.
func save_now() -> void:
	var path := save_file()
	if path == "":
		return
	var data := {}
	for s in systems:
		var st := s.save_state()
		if not st.is_empty():
			data[s.rule_id()] = st
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("WorldRuleHost: cannot write %s" % path)
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()

## Forget this level's saved one-shot states (a new game, a testbed reset).
func forget_saved() -> void:
	var path := save_file()
	if path != "" and FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _load_saved() -> void:
	var path := save_file()
	if path == "" or not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return
	for s in systems:
		if data.has(s.rule_id()) and data[s.rule_id()] is Dictionary:
			s.load_state(data[s.rule_id()])

# ── checks and readouts ──────────────────────────────────────────────────────

## Design problems found by the awake rules, plus fact readers whose expression names a fact no
## rule publishes here.
func audit() -> PackedStringArray:
	var out := PackedStringArray()
	for s in systems:
		out.append_array(s.audit())
	var names := PackedStringArray(facts.keys().map(func(k): return str(k)))
	for r in readers:
		var text := str(r.get("expression")) if r.get("expression") != null else ""
		var err := FactExpression.check(text, names)
		if err != "":
			out.append("%s: expression '%s' does not read against the facts here (%s)" % [r.name, text, err])
	return out

## {awake: [{rule_id, title_zh, title_en, line}], dormant, facts} — for F2 and the game MCP.
func summary() -> Dictionary:
	var awake := []
	for s in systems:
		var m := s.meta()
		awake.append({"rule_id": m.rule_id, "title_zh": m.title_zh, "title_en": m.title_en, "line": s.describe()})
	return {"awake": awake, "dormant": dormant, "facts": facts.duplicate()}
