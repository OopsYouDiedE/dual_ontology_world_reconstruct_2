@tool
extends Node
## ArchBuilder "环境场" dock: the environment field of the edited scene, made visible while
## editing (rules document §4). Everything shown is sampled from the same
## AcademyEnvironmentSystem the game runs, so what you see is what plays.
##   - channel heat map: a grid on the 2D-tab plan and a horizontal slice in the 3D viewport
##     at an adjustable height, with flow arrows (draught + k·(−∇φ), the lantern's lean);
##   - probe: click the plan (probe mode) or take the selected node: full EnvSample, the facts
##     it implies and which rules hold there — for the player and for Hale (blind spots marked);
##   - time line: scrub the level clock (P1), play it, day/night follows; preview the hourly
##     rearrangement of anchor zones (restored on release, never saved); prologue / main switch;
##   - add field sources, instruments and actor routes.

const EnvSystem := preload("res://framework/environment/AcademyEnvironmentSystem.gd")
const Facts := preload("res://framework/rules/EnvFacts.gd")
const RuleBook := preload("res://gameplay/rules/AcademyRuleBook.gd")
const Help := preload("res://addons/archbuilder/piece_help.gd")
const BeatScript := preload("res://world/actors/ActorBeat3D.gd")

## Audit floor for the visible wind-up of a rule-blind mistake (project hard rule).
const MIN_TELEGRAPH := 3.0
const ROUTE_ALERT := Color(1.0, 0.35, 0.35)

## [label, script path, ops group kind, default name]
const ADDABLE := [
	["气囊", "res://world/environment/EnvGaussPocket3D.gd", "env", "GaussPocket"],
	["渗漏", "res://world/environment/EnvLeakSource3D.gd", "env", "Leak"],
	["地潮", "res://world/environment/EnvFloorTide3D.gd", "env", "FloorTide"],
	["度量区", "res://world/environment/EnvMetricZone3D.gd", "env", "MetricZone"],
	["边界声源", "res://world/environment/EnvBoundaryEmitter3D.gd", "env", "Boundary"],
	["锚定区", "res://world/environment/EnvAnchorZone3D.gd", "env", "AnchorZone"],
	["重复走廊", "res://world/environment/EnvLoopCorridor3D.gd", "env", "LoopCorridor"],
	["代管者", "res://world/environment/CustodianPresence3D.gd", "env", "Custodian"],
	["气候", "res://world/environment/EnvClimate3D.gd", "env", "Climate"],
	["体积标签", "res://world/environment/EnvVolumeItem3D.gd", "env", "Volume"],
	["提灯焰", "res://world/instruments/LanternFlame3D.gd", "instrument", "Lantern"],
	["挂钟", "res://world/instruments/CorridorClock3D.gd", "instrument", "Clock"],
	["玻璃", "res://world/instruments/GlassPane3D.gd", "instrument", "Glass"],
	["门闩", "res://world/instruments/EnvLatch3D.gd", "instrument", "Latch"],
	["角色路线", "res://world/actors/ActorRoute3D.gd", "route", "Route"],
	["路拍", "res://world/actors/ActorBeat3D.gd", "route", "Beat"],
]

## Value range of each channel on the colour ramp.
const RANGES := {"phi": Vector2(0, 1.5), "grad_phi": Vector2(0, 2), "wind": Vector2(0, 1.2),
	"tide_height": Vector2(0, 1.8), "humidity": Vector2(0, 1), "g_eff": Vector2(6.5, 9.81),
	"time_rate": Vector2(0, 1.2), "glass_lag": Vector2(0, 1), "boundary_pressure": Vector2(0, 1),
	"presence": Vector2(0, 1), "wake": Vector2(0, 1)}

var plugin: EditorPlugin
var ops
var dock: Control
var channel := "phi"
var height := 0.8
var overlay_2d := false
var slice_3d := false
var probe_mode := false
var probe_point = null   # plan Vector2
var probe_label: RichTextLabel
var clock_label: Label
var time_slider: HSlider
var phase_menu: OptionButton
var grid_step := 0.5
var _engine
var _cells: Array = []   # [{rect: Rect2 (plan), color: Color, flow: Vector2}]
var _cells_left := 0.0
var _slice: MeshInstance3D
var _arrows: MeshInstance3D
var chime_btn: Button
var play_check: CheckBox
var route_tree: Tree
var route_empty: Label
var _playing := false
var _play_sys: AcademyEnvironmentSystem
var _chime_nodes: Array = []
var _route_sig := ""
var _route_left := 0.0
var _syncing := false

func setup(p: EditorPlugin, o) -> void:
	plugin = p
	ops = o
	dock = _build()
	EditorInterface.get_selection().selection_changed.connect(_sync_route_selection)
	plugin.get_undo_redo().version_changed.connect(_route_dirty)

func _exit_tree() -> void:
	_free_slice()
	_preview_chime(false)
	if _play_sys != null and is_instance_valid(_play_sys):
		_play_sys.editor_play = false
	var sel := EditorInterface.get_selection()
	if sel != null and sel.selection_changed.is_connected(_sync_route_selection):
		sel.selection_changed.disconnect(_sync_route_selection)
	if plugin != null and plugin.get_undo_redo().version_changed.is_connected(_route_dirty):
		plugin.get_undo_redo().version_changed.disconnect(_route_dirty)

## The edited scene changed: nothing sampled, probed or previewed belongs to it any more.
func reset_scene() -> void:
	_preview_chime(false)
	if chime_btn != null:
		chime_btn.set_pressed_no_signal(false)
	_playing = false
	if _play_sys != null and is_instance_valid(_play_sys):
		_play_sys.editor_play = false
	_play_sys = null
	if play_check != null:
		play_check.set_pressed_no_signal(false)
	_free_slice()
	_cells.clear()
	_cells_left = 0.0
	probe_point = null
	_engine = null
	if probe_label != null:
		probe_label.text = "[i]打开「探针」后在 2D 平面上单击，或选中一个节点后点上面的按钮。[/i]"
	if time_slider != null:
		time_slider.set_value_no_signal(0.0)
		clock_label.text = "—"
	_route_sig = ""
	_route_left = 0.0

func rule_engine():
	if _engine == null:
		_engine = RuleBook.engine()
	return _engine

func system() -> AcademyEnvironmentSystem:
	var root := EditorInterface.get_edited_scene_root()
	return EnvSystem.of(root) if root != null and root.is_inside_tree() else null

func structure() -> Node3D:
	return plugin.plan.find_structure() if plugin.plan != null else null

# ── dock ──────────────────────────────────────────────────────────────────────

func _build() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "环境场"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 6)
	scroll.add_child(root)
	var intro := Label.new()
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.theme_type_variation = "HintLabel"
	intro.text = "环境场（公理 I–VIII）：器物只读这里叠出来的场。热图与探针用的是游戏运行时同一个采样器。"
	root.add_child(intro)
	_section(root, "看场")
	var row := HBoxContainer.new()
	root.add_child(row)
	var ch := OptionButton.new()
	for c in EnvSample.CHANNELS:
		ch.add_item(c)
	ch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch.item_selected.connect(func(i): channel = ch.get_item_text(i); _dirty())
	row.add_child(ch)
	var hrow := HBoxContainer.new()
	root.add_child(hrow)
	var hl := Label.new()
	hl.text = "切片高度 0.80 m"
	hrow.add_child(hl)
	var hs := HSlider.new()
	hs.min_value = 0.05
	hs.max_value = 2.5
	hs.step = 0.05
	hs.value = height
	hs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hs.tooltip_text = "0.1 鞋面 · 0.8 手提灯焰 · 1.0 蹲伏口鼻 · 1.55 站立口鼻"
	hs.value_changed.connect(func(v): height = v; hl.text = "切片高度 %.2f m" % v; _dirty())
	hrow.add_child(hs)
	var toggles := HBoxContainer.new()
	root.add_child(toggles)
	toggles.add_child(_check("2D 热图", func(on): overlay_2d = on; _dirty()))
	toggles.add_child(_check("3D 切片", func(on): slice_3d = on; _dirty()))
	toggles.add_child(_check("探针", func(on): probe_mode = on))
	var take := Button.new()
	take.text = "探针：取选中节点的位置"
	take.pressed.connect(_probe_selection)
	root.add_child(take)
	probe_label = RichTextLabel.new()
	probe_label.fit_content = true
	probe_label.bbcode_enabled = true
	probe_label.custom_minimum_size = Vector2(220, 60)
	probe_label.text = "[i]打开「探针」后在 2D 平面上单击，或选中一个节点后点上面的按钮。[/i]"
	root.add_child(probe_label)
	_section(root, "时间轴")
	clock_label = Label.new()
	clock_label.text = "03:38"
	root.add_child(clock_label)
	time_slider = HSlider.new()
	time_slider.min_value = 0.0
	time_slider.max_value = 3600.0
	time_slider.step = 1.0
	time_slider.value_changed.connect(_scrub)
	root.add_child(time_slider)
	var trow := HBoxContainer.new()
	root.add_child(trow)
	play_check = _check("播放", func(on):
		var sys := system()
		if sys == null:
			plugin.notify("没有环境系统可播放：先打开含 EnvClimate3D 或环境场源的关卡场景。", true)
			play_check.set_pressed_no_signal(false)
			return
		sys.editor_play = on
		_playing = on
		_play_sys = sys if on else null)
	trow.add_child(play_check)
	chime_btn = Button.new()
	chime_btn.text = "预演整点重排"
	chime_btn.toggle_mode = true
	chime_btn.tooltip_text = "锚定区里 shuffle_nodes 按种子换位（松开复原，不会保存）"
	chime_btn.toggled.connect(_preview_chime)
	trow.add_child(chime_btn)
	phase_menu = OptionButton.new()
	phase_menu.add_item("序章：昏迷封顶")
	phase_menu.add_item("正篇：真实致死")
	phase_menu.item_selected.connect(func(i):
		var sys := system()
		if sys: sys.set_danger_phase(i)
		_reprobe())
	root.add_child(phase_menu)
	_section(root, "添加")
	var grid := GridContainer.new()
	grid.columns = 3
	root.add_child(grid)
	for spec in ADDABLE:
		var b := Button.new()
		b.text = "+ " + spec[0]
		b.tooltip_text = Help.add_tip(spec[3])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_add.bind(spec))
		grid.add_child(b)
	_build_routes(root)
	return scroll

func _section(root: Control, title: String) -> void:
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", Color(1.0, 0.7, 0.28))
	root.add_child(l)

func _check(text: String, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.toggled.connect(cb)
	return c

func _dirty() -> void:
	_cells_left = 0.0
	if plugin.plan != null:
		plugin.plan.redraw()

func _scrub(v: float) -> void:
	var sys := system()
	if sys == null:
		return
	sys.elapsed = v
	sys.refresh()
	clock_label.text = "%s  ·  距整点 %.0f s  ·  日照 %.2f" % [sys.clock_text(), sys.seconds_to_chime(), sys.daylight()]
	_dirty()
	_reprobe()

func _preview_chime(on: bool) -> void:
	if on:
		var root := EditorInterface.get_edited_scene_root()
		if root == null:
			plugin.notify("没有打开的场景，无法预演整点重排。", true)
			if chime_btn != null:
				chime_btn.set_pressed_no_signal(false)
			return
		for z in root.find_children("*", "Node3D", true, false):
			if "preview_chime" in z:
				z.preview_chime = true
				_chime_nodes.append(z)
		if _chime_nodes.is_empty():
			plugin.notify("场景里没有锚定区（EnvAnchorZone3D），没有可预演的重排：先点「+ 锚定区」。", true)
			chime_btn.set_pressed_no_signal(false)
		return
	for z in _chime_nodes:
		if is_instance_valid(z):
			z.preview_chime = false
	_chime_nodes.clear()

func _add(spec: Array) -> void:
	var s := structure()
	var root := EditorInterface.get_edited_scene_root()
	var host: Node3D = s if s != null else root as Node3D
	if host == null:
		plugin.notify("没有打开的场景，无法添加「%s」：先打开或新建一个关卡场景。" % spec[0], true)
		return
	var node: Node3D = load(spec[1]).new()
	var at := Vector2(8, 8)
	var sel := EditorInterface.get_selection().get_selected_nodes()
	if spec[3] == "Beat":
		var route: Node = null
		if not sel.is_empty():
			route = sel[0] if sel[0].has_method("route_manifest") else (sel[0].get_parent() if sel[0].has_method("manifest_entry") else null)
		if route == null:
			node.free()
			plugin.notify("路拍必须挂在路线下：先选中一条角色路线（或它的某个节拍），再点「+ 路拍」；也可在「角色路线」区用「在此后插入节拍」。", true)
			return
		_add_child_undoable(route, node, "Beat")
		return
	if spec[2] == "instrument" and not sel.is_empty() and sel[0] is Node3D and spec[3] in ["Latch", "Lantern"]:
		_add_child_undoable(sel[0], node, spec[3])
		return
	if not sel.is_empty() and sel[0] is Node3D and host.is_ancestor_of(sel[0]):
		var o: Vector3 = host.global_transform.affine_inverse() * (sel[0] as Node3D).global_position
		at = Vector2(o.x, o.z) + Vector2(1, 1)
	var beats: Array = []
	if spec[3] == "Route":
		for i in 2:
			beats.append([BeatScript.new(), "Beat%d" % (i + 1), Vector3(i * 3.0, 0, 0)])
	var made: Node3D = ops.add(host, spec[2], node, spec[3], ops.at_plan(at), beats)
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(made)

func _add_child_undoable(parent: Node, node: Node3D, title: String, pos := Vector3(1, 0, 0)) -> void:
	node.name = title
	node.position = pos
	var ur: EditorUndoRedoManager = plugin.get_undo_redo()
	ur.create_action("添加%s" % title, UndoRedo.MERGE_DISABLE, EditorInterface.get_edited_scene_root())
	ur.add_do_method(parent, "add_child", node, true)
	ur.add_do_method(node, "set_owner", EditorInterface.get_edited_scene_root())
	ur.add_do_reference(node)
	ur.add_undo_method(parent, "remove_child", node)
	ur.commit_action()

# ── actor routes ──────────────────────────────────────────────────────────────

## Routes of `host` with their beats, as plain rows: {route, beats: [{node, index, name, action,
## hold, rule_tag, mistake, foreshadow, short}]}. `short` = a rule mistake whose wind-up is under
## the audit floor.
static func route_rows(host: Node) -> Array:
	var rows: Array = []
	if host == null:
		return rows
	var routes: Array = host.find_children("*", "Node3D", true, false)
	if host.has_method("route_manifest"):
		routes.push_front(host)
	for r in routes:
		if not r.has_method("route_manifest"):
			continue
		var beats: Array = []
		var i := 0
		for b in r.beats():
			beats.append({"node": b, "index": i, "name": str(b.name), "action": b.action, "hold": b.hold_sec,
				"rule_tag": b.rule_tag, "mistake": b.is_rule_mistake, "foreshadow": b.foreshadow_sec,
				"short": b.is_rule_mistake and b.foreshadow_sec < MIN_TELEGRAPH})
			i += 1
		rows.append({"route": r, "beats": beats})
	return rows

## Everything the list shows, so an unchanged scene never rebuilds the tree.
static func rows_signature(rows: Array) -> String:
	var parts := PackedStringArray()
	for row in rows:
		var r: Node = row.route
		parts.append("%d|%s|%s|%s|%s" % [r.get_instance_id(), r.name, r.actor_name, r.actor_id, r.role])
		for b in row.beats:
			parts.append("%d|%s|%s|%.2f|%s|%s|%.2f" % [b.node.get_instance_id(), b.name, b.action, b.hold, b.rule_tag, b.mistake, b.foreshadow])
	return "\n".join(parts)

func _build_routes(root: Control) -> void:
	_section(root, "角色路线")
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.theme_type_variation = "HintLabel"
	hint.text = "单击一行选中节点（检视器改字段，视口里拖位置）。红色 = 规则失误的前摇不足 3.0 s。"
	root.add_child(hint)
	route_tree = Tree.new()
	route_tree.columns = 4
	route_tree.column_titles_visible = true
	route_tree.hide_root = true
	route_tree.select_mode = Tree.SELECT_ROW
	route_tree.custom_minimum_size = Vector2(0, 190)
	route_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for c in 4:
		route_tree.set_column_title(c, ["节拍", "动作", "停留", "规则 / 前摇"][c])
		route_tree.set_column_expand(c, c != 2)
		route_tree.set_column_custom_minimum_width(c, 56 if c == 2 else 60)
	route_tree.item_selected.connect(_on_route_item)
	root.add_child(route_tree)
	route_empty = Label.new()
	route_empty.theme_type_variation = "HintLabel"
	route_empty.text = "当前结构里还没有角色路线：点上面的「+ 角色路线」。"
	root.add_child(route_empty)
	var bar := HFlowContainer.new()
	root.add_child(bar)
	for spec in [["上移", "把选中的节拍在路线里提前一位（Ctrl+Z 撤销）", func(): _move_beat(-1)],
			["下移", "把选中的节拍在路线里推后一位（Ctrl+Z 撤销）", func(): _move_beat(1)],
			["删除", "删除选中的节拍或整条路线（Ctrl+Z 撤销）", _delete_route_node],
			["在此后插入节拍", "在选中节拍与下一节拍的中点插入新节拍；选中路线则接在末尾", _insert_beat]]:
		var b := Button.new()
		b.text = spec[0]
		b.tooltip_text = spec[1]
		b.pressed.connect(spec[2])
		bar.add_child(b)

func _route_dirty() -> void:
	_route_left = 0.0

func _refresh_routes() -> void:
	if route_tree == null:
		return
	var host: Node = structure()
	if host == null:
		host = EditorInterface.get_edited_scene_root()
	var rows := route_rows(host)
	var sig := rows_signature(rows)
	if sig == _route_sig:
		return
	_route_sig = sig
	route_tree.clear()
	route_empty.visible = rows.is_empty()
	var tree_root := route_tree.create_item()
	for row in rows:
		var r: Node = row.route
		var ri := route_tree.create_item(tree_root)
		ri.set_metadata(0, r)
		ri.set_text(0, "%s（%s）" % [r.actor_name, r.actor_id])
		ri.set_text(1, "%s · %d 拍" % [r.role, row.beats.size()])
		ri.set_custom_color(0, Color(1.0, 0.7, 0.28))
		for b in row.beats:
			var bi := route_tree.create_item(ri)
			bi.set_metadata(0, b.node)
			bi.set_text(0, "%d  %s" % [b.index + 1, b.name])
			bi.set_text(1, b.action if b.action != "" else "—")
			bi.set_text(2, "%.1f s" % b.hold)
			var rule := ""
			if b.mistake:
				rule = "⚠ %s · 前摇 %.1f s" % [b.rule_tag if b.rule_tag != "" else "未填规则", b.foreshadow]
			elif b.rule_tag != "":
				rule = b.rule_tag
			bi.set_text(3, rule)
			var tip := "%s：%s，停留 %.1f s" % [b.name, b.action if b.action != "" else "（未填动作）", b.hold]
			if b.short:
				tip = "AI 前摇必须 ≥ 3.0 s（项目硬规则）：当前 %.1f s，在检视器里调大 foreshadow_sec。\n" % b.foreshadow + tip
			for c in 4:
				bi.set_tooltip_text(c, tip)
				if b.short:
					bi.set_custom_color(c, ROUTE_ALERT)
	_sync_route_selection()

func _tree_find(item: TreeItem, node: Object) -> TreeItem:
	while item != null:
		if item.get_metadata(0) == node:
			return item
		var found := _tree_find(item.get_first_child(), node)
		if found != null:
			return found
		item = item.get_next()
	return null

func _sync_route_selection() -> void:
	if route_tree == null or route_tree.get_root() == null:
		return
	var sel := EditorInterface.get_selection().get_selected_nodes()
	var item: TreeItem = _tree_find(route_tree.get_root().get_first_child(), sel[0]) if sel.size() == 1 else null
	_syncing = true
	if item != null:
		item.select(0)
		route_tree.scroll_to_item(item)
	else:
		route_tree.deselect_all()
	_syncing = false

func _on_route_item() -> void:
	if _syncing:
		return
	var node := _route_node()
	if node == null:
		return
	var sel := EditorInterface.get_selection()
	sel.clear()
	sel.add_node(node)
	EditorInterface.edit_node(node)

func _route_node() -> Node:
	var item := route_tree.get_selected() if route_tree != null else null
	var node = item.get_metadata(0) if item != null else null
	return node if node != null and is_instance_valid(node) else null

func _route_undo(title: String) -> EditorUndoRedoManager:
	var ur: EditorUndoRedoManager = plugin.get_undo_redo()
	ur.create_action(title, UndoRedo.MERGE_DISABLE, EditorInterface.get_edited_scene_root())
	return ur

func _move_beat(dir: int) -> void:
	var node := _route_node()
	if node == null or not node.has_method("manifest_entry"):
		plugin.notify("先在「角色路线」列表里点选一个节拍（不是路线行），再移动。", true)
		return
	var route := node.get_parent()
	var beats: Array = route.beats()
	var j := beats.find(node) + dir
	if j < 0 or j >= beats.size():
		plugin.notify("「%s」已经是路线里%s节拍了。" % [node.name, "第一个" if dir < 0 else "最后一个"], true)
		return
	var ur := _route_undo("移动节拍 %s" % node.name)
	ur.add_do_method(route, "move_child", node, beats[j].get_index())
	ur.add_undo_method(route, "move_child", node, node.get_index())
	ur.commit_action()

func _delete_route_node() -> void:
	var node := _route_node()
	if node == null:
		plugin.notify("先在「角色路线」列表里点选要删除的节拍或路线。", true)
		return
	ops.delete([node])

func _insert_beat() -> void:
	var node := _route_node()
	if node == null:
		plugin.notify("先在「角色路线」列表里点选一个节拍（插在它后面）或一条路线（接在末尾）。", true)
		return
	var route: Node = node if node.has_method("route_manifest") else node.get_parent()
	var beats: Array = route.beats()
	var after = node if node != route else (beats.back() if not beats.is_empty() else null)
	var pos := Vector3.ZERO
	var index := route.get_child_count()
	if after != null:
		var i := beats.find(after)
		pos = after.position + Vector3(2, 0, 0)
		if i + 1 < beats.size():
			pos = (after.position + beats[i + 1].position) * 0.5
		index = after.get_index() + 1
	var beat: Node3D = BeatScript.new()
	beat.name = "Beat"
	beat.position = pos
	var ur := _route_undo("插入节拍")
	ur.add_do_method(route, "add_child", beat, true)
	ur.add_do_method(route, "move_child", beat, index)
	ur.add_do_method(beat, "set_owner", EditorInterface.get_edited_scene_root())
	ur.add_do_reference(beat)
	ur.add_undo_method(route, "remove_child", beat)
	ur.commit_action()
	var sel := EditorInterface.get_selection()
	sel.clear()
	sel.add_node(beat)

# ── probe ─────────────────────────────────────────────────────────────────────

func probe_plan(p: Vector2) -> void:
	probe_point = p
	_reprobe()

func _probe_selection() -> void:
	var sel := EditorInterface.get_selection().get_selected_nodes()
	var s := structure()
	if sel.is_empty() or not (sel[0] is Node3D):
		plugin.notify("没有可取位置的节点：先在场景树或视口里选中一个 3D 节点，再点「探针：取选中节点的位置」。", true)
		return
	if system() == null:
		plugin.notify("场景里没有环境系统，探针无从采样：先打开含环境场源的关卡场景。", true)
		return
	var g: Vector3 = (sel[0] as Node3D).global_position
	if s != null:
		var l := s.global_transform.affine_inverse() * g
		probe_point = Vector2(l.x, l.z)
		height = maxf(0.05, l.y + 0.8)
	_reprobe()

func probe_world() -> Vector3:
	var s := structure()
	var p: Vector2 = probe_point
	var local := Vector3(p.x, height, p.y)
	return s.global_transform * local if s != null else local

func _reprobe() -> void:
	if probe_point == null or probe_label == null:
		return
	var sys := system()
	if sys == null:
		return
	sys.refresh()
	var at := probe_world()
	var smp := sys.sample(at)
	var floor_s := sys.sample(Vector3(at.x, at.y - height + 0.05, at.z))
	var facts := Facts.from_sample(floor_s, sys, true, smp)
	var lines := PackedStringArray()
	lines.append("[b]探针[/b] (%.2f, %.2f, %.2f)  房间 %s  %s" % [at.x, at.y, at.z, smp.room_id if smp.room_id != "" else "—", "锚定" if smp.anchored else "[color=#f07]未锚定[/color]"])
	lines.append("φ %.2f  |∇φ| %.2f  风 %.2f m/s%s" % [smp.phi, smp.grad_phi.length(), smp.wind.length(), "（无风）" if smp.draught_free else ""])
	lines.append("潮位 %.2f m  湿度 %.2f  温度 %.1f °C  海雾 %.2f" % [floor_s.tide_height, floor_s.humidity, floor_s.temperature, floor_s.sea_fog])
	lines.append("g %.2f m/s²（12.24 m 摆 %.2f s）  时速 ×%.2f  玻璃迟滞 %.2f s" % [smp.g_magnitude(), smp.pendulum_period(12.24), smp.time_rate, smp.glass_lag])
	lines.append("边界 %.2f %s  在场 %.2f  尾迹 %.2f" % [smp.boundary_pressure, smp.exterior_sound, smp.presence, smp.wake])
	var on := PackedStringArray()
	for k in facts:
		if facts[k] == true and k not in ["lantern_lit", "walking_with_lantern", "room_no_draught"]:
			on.append(k)
	lines.append("[color=#aaa]现象：%s[/color]" % (", ".join(on) if not on.is_empty() else "—"))
	var eng = rule_engine()
	var lethal := sys.is_lethal()
	for who in [["主角", "player", PackedStringArray(RuleBook.PLAYER_RULES)], ["霍铎", "contracted", PackedStringArray(RuleBook.HALE_KNOWN)]]:
		var r: Dictionary = eng.evaluate({"scope": who[1], "known": who[2], "facts": facts.duplicate(), "sample": smp})
		var parts := PackedStringArray()
		parts.append("[b]%s[/b] 生效 %s" % [who[0], ", ".join(r.active) if not r.active.is_empty() else "—"])
		if not r.blind.is_empty():
			parts.append("[color=#f90]盲区 %s[/color]" % ", ".join(r.blind))
		if not r.forbid.is_empty():
			parts.append("禁 %s" % ", ".join(PackedStringArray(r.forbid.keys())))
		if not r.instant.is_empty():
			parts.append("立即 %s" % ", ".join(r.instant))
		if r.move != "":
			parts.append("行动 %s（%s，违规后果：%s）" % [r.move, r.move_rule, eng.consequence(r.move_rule, lethal)])
		lines.append("  ".join(parts))
	probe_label.text = "\n".join(lines)

# ── overlays ──────────────────────────────────────────────────────────────────

static func ramp(channel_name: String, v: float) -> Color:
	var r: Vector2 = RANGES.get(channel_name, Vector2(0, 1))
	var t := clampf((v - r.x) / maxf(0.0001, r.y - r.x), 0.0, 1.0)
	if channel_name == "g_eff" or channel_name == "time_rate":
		t = 1.0 - t  # deviation from normal glows
	if t < 0.02:
		return Color(0, 0, 0, 0)
	var cold := Color(0.15, 0.35, 0.9, 0.25)
	var mid := Color(0.95, 0.75, 0.2, 0.4)
	var hot := Color(0.95, 0.25, 0.2, 0.55)
	return cold.lerp(mid, t * 2.0) if t < 0.5 else mid.lerp(hot, (t - 0.5) * 2.0)

func _rebuild_cells() -> void:
	_cells.clear()
	var sys := system()
	var s := structure()
	if sys == null or s == null:
		return
	var b: Rect2 = plugin.plan.bounds().grow(1.0)
	var n := int(b.size.x / grid_step) * int(b.size.y / grid_step)
	var step := grid_step if n < 6000 else grid_step * sqrt(float(n) / 6000.0)
	var z := b.position.y
	while z < b.end.y:
		var x := b.position.x
		while x < b.end.x:
			var w := s.global_transform * Vector3(x + step * 0.5, height, z + step * 0.5)
			var smp := sys.sample(w)
			var flow := smp.wind + 0.9 * (-smp.grad_phi)
			var lw := s.global_transform.basis.inverse() * flow
			_cells.append({"rect": Rect2(x, z, step, step), "color": ramp(channel, smp.scalar(channel)),
				"flow": Vector2(lw.x, lw.z)})
			x += step
		z += step

func draw_plan(pv) -> void:
	if probe_point != null and probe_mode:
		pv.canvas.draw_arc(pv.to_screen(probe_point), 8.0, 0, TAU, 20, Color(0.4, 1.0, 0.9), 2.0)
	if not overlay_2d:
		return
	if _cells.is_empty() or _cells_left <= 0.0:
		_rebuild_cells()
		_cells_left = 0.5
	for c in _cells:
		var r: Rect2 = c.rect
		if c.color.a > 0.0:
			var a: Vector2 = pv.to_screen(r.position)
			var e: Vector2 = pv.to_screen(r.end)
			pv.canvas.draw_rect(Rect2(a, e - a), c.color)
		var f: Vector2 = c.flow
		if f.length() > 0.15:
			var centre: Vector2 = pv.to_screen(r.get_center())
			var tip := centre + f.normalized() * clampf(f.length(), 0.2, 1.0) * 10.0
			pv.canvas.draw_line(centre, tip, Color(1, 1, 1, 0.7), 1.0)
			pv.canvas.draw_circle(tip, 1.5, Color(1, 1, 1, 0.8))

func _process(dt: float) -> void:
	if dock != null and dock.is_visible_in_tree():
		_route_left -= dt
		if _route_left <= 0.0:
			_route_left = 0.5
			_refresh_routes()
	if not (slice_3d or overlay_2d or _playing):
		if is_instance_valid(_slice):
			_free_slice()
		return
	_cells_left -= dt
	var sys := system()
	if _playing and sys != null and sys.editor_play and time_slider != null and (overlay_2d or dock.is_visible_in_tree()):
		time_slider.set_value_no_signal(sys.elapsed)
		clock_label.text = "%s  ·  距整点 %.0f s" % [sys.clock_text(), sys.seconds_to_chime()]
		if _cells_left <= 0.0 and overlay_2d and plugin.plan != null:
			plugin.plan.redraw()
	if slice_3d and _cells_left <= 0.0:
		_rebuild_cells()
		_cells_left = 0.5
		_update_slice()
	elif not slice_3d and is_instance_valid(_slice):
		_free_slice()

func _free_slice() -> void:
	if is_instance_valid(_slice):
		_slice.queue_free()
	if is_instance_valid(_arrows):
		_arrows.queue_free()
	_slice = null
	_arrows = null

## The 3D slice: an unshaded quad textured with the heat map, plus flow arrows; it lives under
## the (unsaved) environment system node, so it never enters the scene file.
func _update_slice() -> void:
	var sys := system()
	var s := structure()
	if sys == null or s == null or _cells.is_empty():
		return
	if not is_instance_valid(_slice):
		_slice = MeshInstance3D.new()
		_slice.name = "EnvSlice"
		_slice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sys.add_child(_slice)
		_arrows = MeshInstance3D.new()
		_arrows.name = "EnvFlow"
		sys.add_child(_arrows)
	var b: Rect2 = plugin.plan.bounds().grow(1.0)
	var step: float = (_cells[0].rect as Rect2).size.x
	var w := maxi(1, ceili(b.size.x / step))
	var h := maxi(1, ceili(b.size.y / step))
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for c in _cells:
		var r: Rect2 = c.rect
		var ix := clampi(int((r.position.x - b.position.x) / step), 0, w - 1)
		var iy := clampi(int((r.position.y - b.position.y) / step), 0, h - 1)
		img.set_pixel(ix, iy, c.color)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_texture = ImageTexture.create_from_image(img)
	var plane := PlaneMesh.new()
	plane.size = Vector2(w * step, h * step)
	plane.material = mat
	_slice.mesh = plane
	_slice.global_transform = s.global_transform * Transform3D(Basis(), Vector3(b.position.x + w * step * 0.5, height, b.position.y + h * step * 0.5))
	var im := ImmediateMesh.new()
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(1, 1, 1, 0.85)
	im.surface_begin(Mesh.PRIMITIVE_LINES, lm)
	var any := false
	for c in _cells:
		var f: Vector2 = c.flow
		if f.length() <= 0.15:
			continue
		any = true
		var o: Vector2 = (c.rect as Rect2).get_center()
		var tip := o + f.normalized() * clampf(f.length(), 0.2, 1.0) * step * 0.9
		im.surface_add_vertex(Vector3(o.x, height + 0.02, o.y))
		im.surface_add_vertex(Vector3(tip.x, height + 0.02, tip.y))
	if not any:
		im.surface_add_vertex(Vector3.ZERO)
		im.surface_add_vertex(Vector3.ZERO)
	im.surface_end()
	_arrows.mesh = im
	_arrows.global_transform = s.global_transform
