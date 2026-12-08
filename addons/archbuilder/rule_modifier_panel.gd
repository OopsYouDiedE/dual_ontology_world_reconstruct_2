@tool
extends Node
## Minimalist "规则" dock inside ArchBuilder for the two implemented World-OS rules:
##   - S-02 量子变化 (ObservedSector3D, QuantumAnchor3D, SwitchLamp3D, RelayMirror3D, PinSocket3D)
##   - S-06 非常规空间 (BranchCutPlane3D, PortalPort3D, FactSwitch3D, PhaseIndicator3D)
## Shows scene counts, an inline modifier card for the selected rule node (with Fact wiring),
## a clickable scene rule list, and two clean rows for adding S-02 / S-06 nodes with Undo/Redo.

const ToolTheme := preload("res://world/building/ToolTheme.gd")
const SectorScript := preload("res://world/observation/ObservedSector3D.gd")
const AnchorScript := preload("res://world/observation/QuantumAnchor3D.gd")
const LampScript := preload("res://world/observation/SwitchLamp3D.gd")
const MirrorScript := preload("res://world/observation/RelayMirror3D.gd")
const SocketScript := preload("res://world/observation/PinSocket3D.gd")
const CutScript := preload("res://world/topology/BranchCutPlane3D.gd")
const PortScript := preload("res://world/topology/PortalPort3D.gd")
const SwitchScript := preload("res://world/topology/FactSwitch3D.gd")
const IndScript := preload("res://world/topology/PhaseIndicator3D.gd")

const COLOR_QUANTUM := Color("5ec8e5")
const COLOR_SPIN := Color("c48df2")
const COLOR_OK := Color("7fd18b")
const COLOR_WARN := Color("f0c665")

const QUANTUM_ADD := [
	["量子变体", "sector"],
	["观测锚点", "anchor"],
	["开关灯", "lamp"],
	["中继镜", "mirror"],
]
const SPIN_ADD := [
	["绕柱割线", "cut"],
	["传送缝", "port"],
	["状态切换", "switch"],
	["指示器", "indicator"],
]

var plugin: EditorPlugin
var dock: Control

var _q_badge: Label
var _s_badge: Label
var _card_panel: PanelContainer
var _card_box: VBoxContainer
var _tree: Tree
var _refreshing := false
var _syncing_ui := false


func setup(p: EditorPlugin) -> void:
	plugin = p
	dock = _build()
	var sel := EditorInterface.get_selection()
	if sel != null and not sel.selection_changed.is_connected(_schedule_refresh):
		sel.selection_changed.connect(_schedule_refresh)
	_schedule_refresh()


func _exit_tree() -> void:
	var sel := EditorInterface.get_selection()
	if sel != null and sel.selection_changed.is_connected(_schedule_refresh):
		sel.selection_changed.disconnect(_schedule_refresh)
	plugin = null


func _px(v: float) -> int:
	return roundi(v * (EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0))


func _build() -> Control:
	var outer := VBoxContainer.new()
	outer.name = "规则"
	outer.add_theme_constant_override("separation", _px(6))

	# 1. Header: title + S-02 / S-06 summary badges
	var hdr := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		hdr.add_theme_constant_override("margin_" + s, _px(6))
	var hbox := VBoxContainer.new()
	hbox.add_theme_constant_override("separation", _px(4))
	hdr.add_child(hbox)

	var title_row := HBoxContainer.new()
	var title := Label.new()
	title.text = "规则修改器"
	title.add_theme_font_size_override("font_size", _px(14))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var ref_btn := Button.new()
	ref_btn.text = "刷新"
	ref_btn.flat = true
	ref_btn.pressed.connect(refresh)
	title_row.add_child(ref_btn)
	hbox.add_child(title_row)

	var badge_row := HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", _px(10))
	_q_badge = Label.new()
	_q_badge.add_theme_color_override("font_color", COLOR_QUANTUM)
	_q_badge.text = "● S-02 量子 0"
	badge_row.add_child(_q_badge)
	_s_badge = Label.new()
	_s_badge.add_theme_color_override("font_color", COLOR_SPIN)
	_s_badge.text = "● S-06 非欧 0"
	badge_row.add_child(_s_badge)
	hbox.add_child(badge_row)
	outer.add_child(hdr)

	# 2. Selected node modifier card
	var card_margin := MarginContainer.new()
	card_margin.add_theme_constant_override("margin_left", _px(6))
	card_margin.add_theme_constant_override("margin_right", _px(6))
	_card_panel = PanelContainer.new()
	_card_panel.add_theme_stylebox_override("panel", ToolTheme.box(ToolTheme.PANEL, _px(6), Vector4(_px(8), _px(8), _px(8), _px(8)), 1))
	_card_box = VBoxContainer.new()
	_card_box.add_theme_constant_override("separation", _px(5))
	_card_panel.add_child(_card_box)
	card_margin.add_child(_card_panel)
	outer.add_child(card_margin)

	# 3. Scene rule nodes list (S-02 & S-06 grouped)
	var list_hdr := MarginContainer.new()
	list_hdr.add_theme_constant_override("margin_left", _px(6))
	list_hdr.add_theme_constant_override("margin_right", _px(6))
	var list_lbl := Label.new()
	list_lbl.text = "当前场景规则节点（单击定位）"
	list_lbl.add_theme_color_override("font_color", ToolTheme.MUTED)
	list_hdr.add_child(list_lbl)
	outer.add_child(list_hdr)

	_tree = Tree.new()
	_tree.columns = 2
	_tree.hide_root = true
	_tree.select_mode = Tree.SELECT_ROW
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.custom_minimum_size = Vector2(0, _px(140))
	_tree.set_column_expand(0, true)
	_tree.set_column_expand(1, false)
	_tree.set_column_custom_minimum_width(1, _px(86))
	_tree.item_selected.connect(_on_tree_selected)
	outer.add_child(_tree)

	# 4. Compact two-row quick-add footer (S-02 Quantum / S-06 Non-Euclidean)
	var add_margin := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		add_margin.add_theme_constant_override("margin_" + s, _px(6))
	var add_box := VBoxContainer.new()
	add_box.add_theme_constant_override("separation", _px(4))
	add_margin.add_child(add_box)

	var q_lbl := Label.new()
	q_lbl.text = "添加 · S-02 量子变化"
	q_lbl.add_theme_color_override("font_color", COLOR_QUANTUM)
	add_box.add_child(q_lbl)
	add_box.add_child(_make_add_row(QUANTUM_ADD, COLOR_QUANTUM))

	var s_lbl := Label.new()
	s_lbl.text = "添加 · S-06 非常规空间"
	s_lbl.add_theme_color_override("font_color", COLOR_SPIN)
	add_box.add_child(s_lbl)
	add_box.add_child(_make_add_row(SPIN_ADD, COLOR_SPIN))

	outer.add_child(add_margin)
	return outer


func _make_add_row(specs: Array, accent: Color) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", _px(4))
	g.add_theme_constant_override("v_separation", _px(4))
	for spec in specs:
		var b := Button.new()
		b.text = "+ " + str(spec[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", ToolTheme.box(ToolTheme.PANEL, _px(4), Vector4(_px(6), _px(4), _px(6), _px(4)), 1, Color(accent.r, accent.g, accent.b, 0.45)))
		b.pressed.connect(_add_rule_node.bind(str(spec[1])))
		g.add_child(b)
	return g


func _schedule_refresh() -> void:
	if _refreshing:
		return
	_refreshing = true
	refresh.call_deferred()


func refresh() -> void:
	_refreshing = false
	if not is_instance_valid(_tree):
		return
	var root := EditorInterface.get_edited_scene_root()
	var q_nodes: Array[Node] = []
	var s_nodes: Array[Node] = []
	if root != null:
		_collect_rules(root, q_nodes, s_nodes)
	_q_badge.text = "● S-02 量子 %d" % q_nodes.size()
	_s_badge.text = "● S-06 非欧 %d" % s_nodes.size()
	_rebuild_tree(q_nodes, s_nodes)
	_rebuild_card(_selected_node())


func _classify(n: Node) -> Array:
	if n == null or n.get_script() == null:
		return []
	var sp := str(n.get_script().resource_path)
	if sp.ends_with("ObservedSector3D.gd"): return ["S-02", "量子变体", COLOR_QUANTUM]
	if sp.ends_with("QuantumAnchor3D.gd"): return ["S-02", "观测锚点", COLOR_QUANTUM]
	if sp.ends_with("SwitchLamp3D.gd"): return ["S-02", "开关灯", COLOR_QUANTUM]
	if sp.ends_with("RelayMirror3D.gd"): return ["S-02", "中继镜", COLOR_QUANTUM]
	if sp.ends_with("PinSocket3D.gd"): return ["S-02", "照片钉槽", COLOR_QUANTUM]
	if sp.ends_with("BranchCutPlane3D.gd"): return ["S-06", "绕柱割线", COLOR_SPIN]
	if sp.ends_with("PortalPort3D.gd"): return ["S-06", "传送缝", COLOR_SPIN]
	if sp.ends_with("FactSwitch3D.gd"): return ["S-06", "状态切换", COLOR_SPIN]
	if sp.ends_with("PhaseIndicator3D.gd"): return ["S-06", "相位指示", COLOR_SPIN]
	return []


func _collect_rules(node: Node, q_nodes: Array[Node], s_nodes: Array[Node]) -> void:
	var info := _classify(node)
	if not info.is_empty():
		if info[0] == "S-02":
			q_nodes.append(node)
		else:
			s_nodes.append(node)
	for c in node.get_children():
		_collect_rules(c, q_nodes, s_nodes)


func _rebuild_tree(q_nodes: Array[Node], s_nodes: Array[Node]) -> void:
	_syncing_ui = true
	_tree.clear()
	var tr := _tree.create_item()
	var sel_node := _selected_node()
	_add_tree_group(tr, "S-02 量子变化", COLOR_QUANTUM, q_nodes, sel_node)
	_add_tree_group(tr, "S-06 非常规空间", COLOR_SPIN, s_nodes, sel_node)
	_syncing_ui = false


func _add_tree_group(tr: TreeItem, title: String, col: Color, nodes: Array[Node], sel_node: Node) -> void:
	if nodes.is_empty():
		return
	var grp := _tree.create_item(tr)
	grp.set_text(0, "%s (%d)" % [title, nodes.size()])
	grp.set_custom_color(0, col)
	grp.set_selectable(0, false)
	grp.set_selectable(1, false)
	for n in nodes:
		var info := _classify(n)
		var it := _tree.create_item(grp)
		it.set_text(0, n.name)
		it.set_text(1, str(info[1]))
		it.set_custom_color(1, col)
		it.set_metadata(0, n)
		if n == sel_node:
			it.select(0)


func _on_tree_selected() -> void:
	if _syncing_ui:
		return
	var it := _tree.get_selected()
	if it == null:
		return
	var n = it.get_metadata(0)
	if n is Node and is_instance_valid(n):
		var sel := EditorInterface.get_selection()
		sel.clear()
		sel.add_node(n)


func _selected_node() -> Node:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return null
	var arr := sel.get_selected_nodes()
	return arr[0] if arr.size() == 1 else null


func _rebuild_card(n: Node) -> void:
	for c in _card_box.get_children():
		c.queue_free()
	var info := _classify(n)
	if info.is_empty():
		_card_panel.add_theme_stylebox_override("panel", ToolTheme.box(ToolTheme.PANEL, _px(6), Vector4(_px(8), _px(8), _px(8), _px(8)), 1))
		var hint := Label.new()
		hint.text = "选中任意 S-02 量子节点或 S-06 非欧节点，在此直接编辑核心参数与 Fact 关联。"
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.add_theme_color_override("font_color", ToolTheme.MUTED)
		_card_box.add_child(hint)
		return

	var col: Color = info[2]
	_card_panel.add_theme_stylebox_override("panel", ToolTheme.box(ToolTheme.PANEL, _px(6), Vector4(_px(8), _px(8), _px(8), _px(8)), 1, col))

	var head := Label.new()
	head.text = "● %s · %s「%s」" % [info[0], info[1], n.name]
	head.add_theme_color_override("font_color", col)
	_card_box.add_child(head)

	var sp := str(n.get_script().resource_path)
	if sp.ends_with("ObservedSector3D.gd"):
		_add_str_row("sector_id", n, "sector_id")
		_add_float_row("背对漂移 (s)", n, "drift_seconds", 0.5, 60.0, 0.5)
		_add_float_row("闭眼切换 (s)", n, "closed_eyes_seconds", 0.5, 15.0, 0.5)
		_add_fact_hint("写出 Fact: variant_%s, collapsed_%s" % [n.fact_id(), n.fact_id()])
	elif sp.ends_with("QuantumAnchor3D.gd"):
		_add_str_row("anchor_id", n, "anchor_id")
		_add_enum_row("锚定模式", n, "mode", ["灯光电路", "镜面视锥", "静态照片"])
		_add_bool_row("启用锚定 (engaged)", n, "engaged")
		var tids: PackedStringArray = n.target_ids()
		_add_fact_hint("写出 Fact: " + (", ".join(Array(tids).map(func(x): return "anchored_" + str(x))) if not tids.is_empty() else "（尚未绑定 targets）"))
	elif sp.ends_with("SwitchLamp3D.gd"):
		_add_str_row("lamp_id", n, "lamp_id")
		_add_bool_row("初始点亮 (lit)", n, "lit")
		_add_fact_hint("作为 S-02 光源/锚点电路驱动")
	elif sp.ends_with("BranchCutPlane3D.gd"):
		_add_str_row("axis_id", n, "axis_id")
		_add_int_row("模数 (modulus)", n, "modulus", 1, 12)
		_add_int_row("初始相位 (start_phase)", n, "start_phase", 0, 11)
		_add_fact_hint("读: anchored_%s · 写: phase_%s, winding_%s, tail_%s" % [n.fact_id(), n.fact_id(), n.fact_id(), n.fact_id()])
	elif sp.ends_with("PortalPort3D.gd"):
		_add_str_row("port_id", n, "port_id")
		_add_bool_row("单向传送 (one_way)", n, "one_way")
		_add_bool_row("安全出口 (safe_exit)", n, "safe_exit")
		var dst = n.linked()
		_add_fact_hint("对端连接: " + (dst.name if dst != null else "（未连接 link）"))
	elif sp.ends_with("FactSwitch3D.gd"):
		_add_str_row("条件表达式", n, "expression")
		_add_bool_row("防穿帮 (swap_unseen)", n, "swap_unseen")
		_add_bool_row("触发后锁存 (latch)", n, "latch")
		_add_fact_hint("支持 phase_* / winding_* / variant_* / anchored_*")
	elif sp.ends_with("PhaseIndicator3D.gd"):
		_add_str_row("读取表达式", n, "expression")
		_add_enum_row("显示样式", n, "style", ["旋转指针", "指示灯"])
		_add_fact_hint("为绕柱割线提供玩家可见的换叶反馈")
	else:
		_add_fact_hint("完整参数请在右侧「Inspector」中编辑。")


func _add_str_row(label_text: String, node: Node, prop: String) -> void:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size.x = _px(92)
	r.add_child(l)
	var le := LineEdit.new()
	le.text = str(node.get(prop))
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.text_submitted.connect(func(v: String): _set_prop(node, prop, v))
	le.focus_exited.connect(func():
		if is_instance_valid(node) and str(node.get(prop)) != le.text:
			_set_prop(node, prop, le.text))
	r.add_child(le)
	_card_box.add_child(r)


func _add_bool_row(label_text: String, node: Node, prop: String) -> void:
	var cb := CheckButton.new()
	cb.text = label_text
	cb.button_pressed = bool(node.get(prop))
	cb.toggled.connect(func(v: bool): _set_prop(node, prop, v))
	_card_box.add_child(cb)


func _add_int_row(label_text: String, node: Node, prop: String, lo: int, hi: int) -> void:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size.x = _px(118)
	r.add_child(l)
	var sb := SpinBox.new()
	sb.min_value = lo
	sb.max_value = hi
	sb.step = 1
	sb.value = int(node.get(prop))
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb.value_changed.connect(func(v: float): _set_prop(node, prop, int(v)))
	r.add_child(sb)
	_card_box.add_child(r)


func _add_float_row(label_text: String, node: Node, prop: String, lo: float, hi: float, st: float) -> void:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size.x = _px(118)
	r.add_child(l)
	var sb := SpinBox.new()
	sb.min_value = lo
	sb.max_value = hi
	sb.step = st
	sb.value = float(node.get(prop))
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb.value_changed.connect(func(v: float): _set_prop(node, prop, v))
	r.add_child(sb)
	_card_box.add_child(r)


func _add_enum_row(label_text: String, node: Node, prop: String, items: Array) -> void:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size.x = _px(92)
	r.add_child(l)
	var ob := OptionButton.new()
	for it in items:
		ob.add_item(str(it))
	ob.selected = clampi(int(node.get(prop)), 0, items.size() - 1)
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.item_selected.connect(func(i: int): _set_prop(node, prop, i))
	r.add_child(ob)
	_card_box.add_child(r)


func _add_fact_hint(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", ToolTheme.MUTED)
	l.add_theme_font_size_override("font_size", _px(11))
	_card_box.add_child(l)


func _set_prop(node: Node, prop: String, val) -> void:
	if not is_instance_valid(node) or plugin == null:
		return
	var old_val = node.get(prop)
	if old_val == val:
		return
	var ur := plugin.get_undo_redo()
	ur.create_action("修改规则属性 " + prop)
	ur.add_do_property(node, prop, val)
	ur.add_undo_property(node, prop, old_val)
	ur.commit_action()
	_schedule_refresh()


func _add_rule_node(kind: String) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null or plugin == null:
		return
	var parent: Node = _selected_node()
	if parent == null or not (parent is Node3D):
		parent = root
	var n: Node3D
	match kind:
		"sector":
			n = SectorScript.new()
			n.name = "ObservedSector"
		"anchor":
			n = AnchorScript.new()
			n.name = "QuantumAnchor"
		"lamp":
			n = LampScript.new()
			n.name = "SwitchLamp"
		"mirror":
			n = MirrorScript.new()
			n.name = "RelayMirror"
		"cut":
			n = CutScript.new()
			n.name = "BranchCut"
		"port":
			n = PortScript.new()
			n.name = "PortalPort"
		"switch":
			n = SwitchScript.new()
			n.name = "FactSwitch"
		"indicator":
			n = IndScript.new()
			n.name = "PhaseIndicator"
		_:
			return
	var ur := plugin.get_undo_redo()
	ur.create_action("添加规则节点 " + n.name)
	ur.add_do_method(parent, &"add_child", n, true)
	ur.add_do_property(n, &"owner", root)
	ur.add_do_reference(n)
	ur.add_undo_method(parent, &"remove_child", n)
	ur.commit_action()
	var sel := EditorInterface.get_selection()
	sel.clear()
	sel.add_node(n)
	_schedule_refresh()
