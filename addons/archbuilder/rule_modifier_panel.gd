@tool
extends Node
## Data-driven "规则" dock inside ArchBuilder for World-OS rules.
## Adding a new rule (e.g. C-01, U-02, T-01…) only requires registering a group entry in
## `RULE_GROUPS` and its node metadata entries in `NODE_REGISTRY` (or via `register_rule_group` /
## `register_node_spec` at runtime). No hardcoded script-name branching needed.

const ToolTheme := preload("res://world/building/ToolTheme.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")

const COLOR_QUANTUM := Color("5ec8e5")
const COLOR_SPIN := Color("c48df2")
const COLOR_CHECKOUT := Color("e8a849")
const COLOR_CONTAM := Color("6ec47e")
const COLOR_TEMPORAL := Color("f0b44c")
const COLOR_MEDIA := Color("d96b52")
const COLOR_BALANCE := Color("d4a24c")
const COLOR_VOLUME := Color("d95b43")
const COLOR_TRANSIT := Color("cc8844")
const COLOR_BOUNDARY := Color("5fa89a")
const COLOR_WAINSCOT := Color("a875d1")
const COLOR_REGISTRY := Color("5c7ec4")
const COLOR_LITERAL := Color("b89b5e")
const COLOR_TELEGRAPH := Color("d19a47")
const COLOR_HILBERT := Color("c4785a")
const COLOR_SUPERCOOLED := Color("66b8d9")
const COLOR_CELESTIAL := Color("7d8ce0")
const COLOR_DRYPLATE := Color("c9b896")
const COLOR_COUNTING := Color("d9534f")
const COLOR_LINEAR := Color("b8653e")
const COLOR_ESSENCE := Color("9b82c9")
const COLOR_OK := Color("7fd18b")
const COLOR_WARN := Color("f0c665")

## Registered rule groups displayed as badges, tree sections, and quick-add rows.
const DEFAULT_RULE_GROUPS := [
	{
		"id": "S-02",
		"short": "量子",
		"title": "S-02 量子变化",
		"color": COLOR_QUANTUM,
	},
	{
		"id": "S-06",
		"short": "非欧",
		"title": "S-06 非常规空间",
		"color": COLOR_SPIN,
	},
]

## Data-driven node registry: each entry defines classification, quick-add creation,
## inline editable fields, and fact/wiring hints.
const DEFAULT_NODE_REGISTRY := [
	# ── S-02 量子变化 ──
	{
		"key": "sector",
		"rule_id": "S-02",
		"label": "量子变体",
		"script_path": "res://world/observation/ObservedSector3D.gd",
		"default_name": "ObservedSector",
		"fields": [
			{"type": "str", "label": "sector_id", "prop": "sector_id"},
			{"type": "str_list", "label": "变体名列表", "prop": "variant_names"},
			{"type": "float", "label": "背对漂移 (s)", "prop": "drift_seconds", "min": 0.5, "max": 60.0, "step": 0.5},
			{"type": "float", "label": "闭眼切换 (s)", "prop": "closed_eyes_seconds", "min": 0.5, "max": 15.0, "step": 0.5},
		],
		"hint_kind": "sector",
	},
	{
		"key": "subject",
		"rule_id": "S-02",
		"label": "量子生命周期",
		"script_path": "res://world/observation/QuantumSubject.gd",
		"default_name": "QuantumSubject",
		"is_spatial": false,
		"fields": [
			{"type": "enum", "label": "生命周期", "prop": "lifecycle", "items": ["一次锁死 (ONE_SHOT)", "循环顺序 (CYCLIC)"]},
			{"type": "str", "label": "坍缩形态", "prop": "collapse_variant"},
			{"type": "enum", "label": "确认方式", "prop": "confirm", "items": ["穿过确认 (PASS_THROUGH)", "仪式确认 (RITUAL)"]},
			{"type": "float", "label": "循环间隔 (s)", "prop": "cycle_seconds", "min": 0.0, "max": 60.0, "step": 0.1},
			{"type": "str", "label": "所属区 (zone)", "prop": "zone"},
			{"type": "bool", "label": "持久化存档 (persist)", "prop": "persist"},
		],
		"hint_kind": "subject",
	},
	{
		"key": "anchor",
		"rule_id": "S-02",
		"label": "观测锚点",
		"script_path": "res://world/observation/QuantumAnchor3D.gd",
		"default_name": "QuantumAnchor",
		"fields": [
			{"type": "str", "label": "anchor_id", "prop": "anchor_id"},
			{"type": "enum", "label": "锚定模式", "prop": "mode", "items": ["灯光电路", "镜面视锥", "静态照片"]},
			{"type": "bool", "label": "启用锚定 (engaged)", "prop": "engaged"},
			{"type": "nodepath", "label": "电路灯 (lamp)", "prop": "lamp"},
			{"type": "nodepath", "label": "中继镜 (mirror)", "prop": "mirror"},
		],
		"hint_kind": "anchor",
	},
	{
		"key": "lamp",
		"rule_id": "S-02",
		"label": "开关灯",
		"script_path": "res://world/observation/SwitchLamp3D.gd",
		"default_name": "SwitchLamp",
		"fields": [
			{"type": "str", "label": "lamp_id", "prop": "lamp_id"},
			{"type": "bool", "label": "初始点亮 (lit)", "prop": "lit"},
			{"type": "bool", "label": "可开关 (switchable)", "prop": "switchable"},
			{"type": "float", "label": "强光锚定半径", "prop": "hold_range", "min": 0.0, "max": 30.0, "step": 0.5},
			{"type": "float", "label": "微光可见半径", "prop": "glow_range", "min": 0.0, "max": 40.0, "step": 0.5},
		],
		"hint_text": "作为 S-02 光源或灯光电路锚点驱动（hold_range 强光锚定，glow_range 允许注视）",
	},
	{
		"key": "mirror",
		"rule_id": "S-02",
		"label": "中继镜",
		"script_path": "res://world/observation/RelayMirror3D.gd",
		"default_name": "RelayMirror",
		"fields": [
			{"type": "str", "label": "mirror_id", "prop": "mirror_id"},
			{"type": "bool", "label": "起雾失效 (fogged)", "prop": "fogged"},
			{"type": "float", "label": "转角 (turn_deg)", "prop": "turn_deg", "min": -60.0, "max": 60.0, "step": 5.0},
			{"type": "bool", "label": "实时反射 (reflect)", "prop": "reflect"},
		],
		"hint_text": "折返视线或灯光一次；可在 Inspector 配置 behind_paths 剔除镜后墙体",
	},
	{
		"key": "socket",
		"rule_id": "S-02",
		"label": "铜元/木楔槽",
		"script_path": "res://world/observation/PinSocket3D.gd",
		"default_name": "PinSocket",
		"fields": [
			{"type": "str", "label": "socket_id", "prop": "socket_id"},
			{"type": "str", "label": "槽内钉物 (coin/wedge)", "prop": "pin_kind"},
			{"type": "bool", "label": "仅收纳 (storage_only)", "prop": "storage_only"},
			{"type": "nodepath", "label": "锚定扇区 (sector_path)", "prop": "sector_path"},
		],
		"hint_kind": "socket",
	},
	# ── S-06 非常规空间 ──
	{
		"key": "cut",
		"rule_id": "S-06",
		"label": "绕柱割线",
		"script_path": "res://world/topology/BranchCutPlane3D.gd",
		"default_name": "BranchCut",
		"fields": [
			{"type": "str", "label": "axis_id", "prop": "axis_id"},
			{"type": "int", "label": "模数 (modulus)", "prop": "modulus", "min": 1, "max": 12},
			{"type": "int", "label": "初始相位 (start_phase)", "prop": "start_phase", "min": 0, "max": 11},
			{"type": "float", "label": "滞回防蹭线 (m)", "prop": "hysteresis", "min": 0.0, "max": 1.0, "step": 0.05},
		],
		"hint_kind": "cut",
	},
	{
		"key": "port",
		"rule_id": "S-06",
		"label": "传送缝",
		"script_path": "res://world/topology/PortalPort3D.gd",
		"default_name": "PortalPort",
		"fields": [
			{"type": "str", "label": "port_id", "prop": "port_id"},
			{"type": "str", "label": "所在区 (zone)", "prop": "zone"},
			{"type": "str", "label": "通往区 (leads_to)", "prop": "leads_to"},
			{"type": "nodepath", "label": "对端缝 (link)", "prop": "link"},
			{"type": "bool", "label": "单向传送 (one_way)", "prop": "one_way"},
			{"type": "bool", "label": "安全出口 (safe_exit)", "prop": "safe_exit"},
			{"type": "str", "label": "门禁表达式", "prop": "expression"},
		],
		"hint_kind": "port",
	},
	{
		"key": "switch",
		"rule_id": "S-06",
		"label": "状态切换",
		"script_path": "res://world/topology/FactSwitch3D.gd",
		"default_name": "FactSwitch",
		"fields": [
			{"type": "str", "label": "条件表达式", "prop": "expression"},
			{"type": "str_list", "label": "变体名列表", "prop": "variant_names"},
			{"type": "bool", "label": "防穿帮 (swap_unseen)", "prop": "swap_unseen"},
			{"type": "bool", "label": "触发后锁存 (latch)", "prop": "latch"},
		],
		"hint_text": "支持 phase_* / winding_* / tail_* / variant_* / anchored_* / eyes_closed",
	},
	{
		"key": "indicator",
		"rule_id": "S-06",
		"label": "相位指示",
		"script_path": "res://world/topology/PhaseIndicator3D.gd",
		"default_name": "PhaseIndicator",
		"fields": [
			{"type": "str", "label": "读取表达式", "prop": "expression"},
			{"type": "enum", "label": "显示样式", "prop": "style", "items": ["旋转指针 (ROTATE)", "指示灯 (LAMPS)", "单灯选择 (SELECT)", "灯光染色 (TINT)"]},
			{"type": "nodepath", "label": "指针 (needle)", "prop": "needle"},
			{"type": "nodepath", "label": "灯组 (lamps)", "prop": "lamps"},
			{"type": "nodepath", "label": "染色灯 (tint_light)", "prop": "tint_light"},
		],
		"hint_text": "为绕柱割线提供玩家可见的换叶反馈（每条割线需至少绑定一个指示器）",
	},

]

var plugin: EditorPlugin
var dock: Control

var _rule_groups: Array[Dictionary] = []
var _node_registry: Array[Dictionary] = []
var _group_by_id: Dictionary = {}
var _spec_by_key: Dictionary = {}
var _spec_by_file: Dictionary = {}

var _badges: Dictionary = {}
var _status_lbl: Label
var _badge_row: HFlowContainer
var _card_panel: PanelContainer
var _card_box: VBoxContainer
var _tree: Tree
var _add_filter: LineEdit
var _add_toggle_all_btn: Button
var _add_groups: Array[Dictionary] = []
var _all_expanded := false
var _refreshing := false
var _syncing_ui := false


func _init() -> void:
	_reset_registry()


func _reset_registry() -> void:
	_rule_groups.clear()
	_node_registry.clear()
	_group_by_id.clear()
	_spec_by_key.clear()
	_spec_by_file.clear()
	for g in DEFAULT_RULE_GROUPS:
		register_rule_group(g)
	for s in DEFAULT_NODE_REGISTRY:
		register_node_spec(s)


## Register a new rule group (id, short, title, color) so future rules plug into the Dock cleanly.
func register_rule_group(group: Dictionary) -> void:
	var id := str(group.get("id", ""))
	if id == "":
		return
	var entry := group.duplicate(true)
	_group_by_id[id] = entry
	for i in _rule_groups.size():
		if str(_rule_groups[i].get("id", "")) == id:
			_rule_groups[i] = entry
			return
	_rule_groups.append(entry)


## Register a new rule node spec (key, rule_id, label, script_path, default_name, fields, hint_*).
func register_node_spec(spec: Dictionary) -> void:
	var key := str(spec.get("key", ""))
	var path := str(spec.get("script_path", ""))
	if key == "" or path == "":
		return
	var entry := spec.duplicate(true)
	entry["script_file"] = path.get_file()
	_spec_by_key[key] = entry
	_spec_by_file[entry["script_file"]] = entry
	for i in _node_registry.size():
		if str(_node_registry[i].get("key", "")) == key:
			_node_registry[i] = entry
			return
	_node_registry.append(entry)


func registered_groups() -> Array[Dictionary]:
	return _rule_groups


func registered_specs() -> Array[Dictionary]:
	return _node_registry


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
	var root_scroll := ScrollContainer.new()
	root_scroll.name = "规则"
	root_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_scroll.custom_minimum_size = Vector2(0, _px(120))
	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", _px(6))
	root_scroll.add_child(outer)

	# 1. Header: title + dynamic rule summary badges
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

	_status_lbl = Label.new()
	_status_lbl.text = "当前场景尚未放置规则，可在下方一键添加"
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.custom_minimum_size.x = _px(180)
	_status_lbl.add_theme_color_override("font_color", ToolTheme.MUTED)
	_status_lbl.add_theme_font_size_override("font_size", _px(12))
	hbox.add_child(_status_lbl)

	_badge_row = HFlowContainer.new()
	_badge_row.add_theme_constant_override("h_separation", _px(10))
	_badge_row.add_theme_constant_override("v_separation", _px(2))
	_badge_row.visible = false
	_badges.clear()
	for g in _rule_groups:
		var gid := str(g.id)
		var lbl := Label.new()
		lbl.add_theme_color_override("font_color", g.color as Color)
		lbl.add_theme_font_size_override("font_size", _px(12))
		lbl.text = "● %s %s 0" % [gid, str(g.short)]
		lbl.visible = false
		_badge_row.add_child(lbl)
		_badges[gid] = lbl
	hbox.add_child(_badge_row)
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

	# 3. Scene rule nodes list (grouped dynamically by registered rule groups)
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
	_tree.size_flags_stretch_ratio = 1.1
	_tree.custom_minimum_size = Vector2(0, _px(150))
	_tree.set_column_expand(0, true)
	_tree.set_column_expand(1, false)
	_tree.set_column_custom_minimum_width(1, _px(92))
	_tree.item_selected.connect(_on_tree_selected)
	outer.add_child(_tree)

	# 4. Compact, collapsible, searchable quick-add footer for all 21 rule groups
	var add_margin := MarginContainer.new()
	add_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_margin.size_flags_stretch_ratio = 0.9
	for s in ["left", "right", "top", "bottom"]:
		add_margin.add_theme_constant_override("margin_" + s, _px(6))
	var add_box := VBoxContainer.new()
	add_box.add_theme_constant_override("separation", _px(4))
	add_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_margin.add_child(add_box)

	var add_hdr_row := HBoxContainer.new()
	var add_title := Label.new()
	add_title.text = "添加规则节点（共 %d 条）" % _rule_groups.size()
	add_title.add_theme_color_override("font_color", ToolTheme.MUTED)
	add_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_hdr_row.add_child(add_title)
	_all_expanded = false
	_add_toggle_all_btn = Button.new()
	_add_toggle_all_btn.text = "展开全部"
	_add_toggle_all_btn.flat = true
	_add_toggle_all_btn.add_theme_font_size_override("font_size", _px(11))
	_add_toggle_all_btn.pressed.connect(_toggle_all_add_groups)
	add_hdr_row.add_child(_add_toggle_all_btn)
	add_box.add_child(add_hdr_row)

	_add_filter = LineEdit.new()
	_add_filter.placeholder_text = "筛选规则或节点（如 M-01、量子、门牌…）"
	_add_filter.clear_button_enabled = true
	_add_filter.text_changed.connect(_apply_add_filter)
	add_box.add_child(_add_filter)

	var add_scroll := ScrollContainer.new()
	add_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_scroll.custom_minimum_size = Vector2(0, _px(150))
	var add_list := VBoxContainer.new()
	add_list.add_theme_constant_override("separation", _px(2))
	add_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_scroll.add_child(add_list)
	add_box.add_child(add_scroll)

	_add_groups.clear()
	for g in _rule_groups:
		var gid := str(g.id)
		var col: Color = g.color
		var specs := _specs_for_group(gid)
		if specs.is_empty():
			continue
		var grp_box := VBoxContainer.new()
		grp_box.add_theme_constant_override("separation", _px(3))
		grp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var hdr_btn := Button.new()
		hdr_btn.flat = true
		hdr_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		hdr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr_btn.text = "▸ %s (%d)" % [str(g.title), specs.size()]
		hdr_btn.add_theme_color_override("font_color", col)
		hdr_btn.add_theme_color_override("font_hover_color", col.lightened(0.18))
		hdr_btn.add_theme_color_override("font_pressed_color", col)
		hdr_btn.add_theme_font_size_override("font_size", _px(12))
		var idx := _add_groups.size()
		hdr_btn.pressed.connect(_toggle_add_group.bind(idx))
		grp_box.add_child(hdr_btn)

		var row_res := _make_add_row(specs, col)
		var grid: GridContainer = row_res["grid"]
		grid.visible = false
		grp_box.add_child(grid)
		add_list.add_child(grp_box)

		_add_groups.append({
			"id": gid,
			"title": str(g.title),
			"short": str(g.short),
			"color": col,
			"container": grp_box,
			"header_btn": hdr_btn,
			"grid": grid,
			"buttons": row_res["buttons"],
			"search_text": ("%s %s %s" % [gid, str(g.short), str(g.title)]).to_lower(),
			"expanded": false,
		})

	outer.add_child(add_margin)
	return root_scroll


func _specs_for_group(rule_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for spec in _node_registry:
		if str(spec.get("rule_id", "")) == rule_id:
			out.append(spec)
	return out


func _make_add_row(specs: Array[Dictionary], accent: Color) -> Dictionary:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", _px(4))
	g.add_theme_constant_override("v_separation", _px(4))
	var btns: Array[Dictionary] = []
	for spec in specs:
		var b := Button.new()
		b.text = "+ " + str(spec.label)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", ToolTheme.box(ToolTheme.PANEL, _px(4), Vector4(_px(6), _px(3), _px(6), _px(3)), 1, Color(accent.r, accent.g, accent.b, 0.45)))
		b.pressed.connect(_add_rule_node.bind(str(spec.key)))
		g.add_child(b)
		btns.append({
			"btn": b,
			"search_text": ("%s %s %s" % [str(spec.label), str(spec.key), str(spec.get("default_name", ""))]).to_lower(),
		})
	return {"grid": g, "buttons": btns}


func _toggle_add_group(idx: int) -> void:
	if idx < 0 or idx >= _add_groups.size():
		return
	var entry: Dictionary = _add_groups[idx]
	entry["expanded"] = not bool(entry.get("expanded", false))
	_sync_toggle_all_label()
	_apply_add_filter(_add_filter.text if is_instance_valid(_add_filter) else "")


func _toggle_all_add_groups() -> void:
	_all_expanded = not _all_expanded
	for entry in _add_groups:
		entry["expanded"] = _all_expanded
	_sync_toggle_all_label()
	_apply_add_filter(_add_filter.text if is_instance_valid(_add_filter) else "")


func _sync_toggle_all_label() -> void:
	var any_collapsed := false
	for entry in _add_groups:
		if not bool(entry.get("expanded", false)):
			any_collapsed = true
			break
	_all_expanded = not any_collapsed
	if is_instance_valid(_add_toggle_all_btn):
		_add_toggle_all_btn.text = "收起全部" if _all_expanded else "展开全部"


func _apply_add_filter(raw: String) -> void:
	var q := raw.strip_edges()
	var fuzzy: FuzzySearch = null
	if q != "":
		fuzzy = FuzzySearch.new()
		fuzzy.case_sensitive = false
	for entry in _add_groups:
		var grp_box: VBoxContainer = entry["container"]
		var hdr_btn: Button = entry["header_btn"]
		var grid: GridContainer = entry["grid"]
		var btns: Array = entry["buttons"]
		var title_text := str(entry["title"])
		if q == "":
			grp_box.visible = true
			for binfo in btns:
				(binfo["btn"] as Button).visible = true
			var exp := bool(entry.get("expanded", false))
			grid.visible = exp
			hdr_btn.text = "%s %s (%d)" % ["▾" if exp else "▸", title_text, btns.size()]
		else:
			var group_match := fuzzy.search(q, str(entry["search_text"])) != null
			var shown := 0
			for binfo in btns:
				var matched := group_match or (fuzzy.search(q, str(binfo["search_text"])) != null)
				(binfo["btn"] as Button).visible = matched
				if matched:
					shown += 1
			grp_box.visible = shown > 0
			grid.visible = shown > 0
			hdr_btn.text = "▾ %s (%d)" % [title_text, shown]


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
	var grouped: Dictionary = {}
	for g in _rule_groups:
		grouped[str(g.id)] = [] as Array[Node]
	if root != null:
		_collect_rules(root, grouped)
	var active_count := 0
	var total_nodes := 0
	for g in _rule_groups:
		var gid := str(g.id)
		var cnt := (grouped[gid] as Array).size()
		if cnt > 0:
			active_count += 1
			total_nodes += cnt
		var lbl: Label = _badges.get(gid)
		if is_instance_valid(lbl):
			lbl.visible = cnt > 0
			if cnt > 0:
				lbl.text = "● %s %s %d" % [gid, str(g.short), cnt]
	if is_instance_valid(_badge_row):
		_badge_row.visible = active_count > 0
	if is_instance_valid(_status_lbl):
		if active_count > 0:
			_status_lbl.text = "已激活 %d / %d 条规则（%d 个节点）" % [active_count, _rule_groups.size(), total_nodes]
		else:
			_status_lbl.text = "当前场景尚未放置规则，可在下方一键添加"
	_rebuild_tree(grouped)
	_rebuild_card(_selected_node())


func classify_node(n: Node) -> Dictionary:
	if n == null or n.get_script() == null:
		return {}
	var sp := str(n.get_script().resource_path)
	var spec: Dictionary = _spec_by_file.get(sp.get_file(), {})
	if spec.is_empty():
		return {}
	var grp: Dictionary = _group_by_id.get(str(spec.rule_id), {})
	return {
		"rule_id": str(spec.rule_id),
		"label": str(spec.label),
		"color": grp.get("color", COLOR_QUANTUM),
		"spec": spec,
	}


func _collect_rules(node: Node, grouped: Dictionary) -> void:
	var info := classify_node(node)
	if not info.is_empty():
		var rid := str(info.rule_id)
		if grouped.has(rid):
			(grouped[rid] as Array).append(node)
	for c in node.get_children():
		_collect_rules(c, grouped)


func _rebuild_tree(grouped: Dictionary) -> void:
	_syncing_ui = true
	_tree.clear()
	var tr := _tree.create_item()
	var sel_node := _selected_node()
	for g in _rule_groups:
		var gid := str(g.id)
		var nodes: Array = grouped.get(gid, [])
		_add_tree_group(tr, str(g.title), g.color as Color, nodes, sel_node)
	_syncing_ui = false


func _add_tree_group(tr: TreeItem, title: String, col: Color, nodes: Array, sel_node: Node) -> void:
	if nodes.is_empty():
		return
	var grp := _tree.create_item(tr)
	grp.set_text(0, "%s (%d)" % [title, nodes.size()])
	grp.set_custom_color(0, col)
	grp.set_selectable(0, false)
	grp.set_selectable(1, false)
	for n in nodes:
		var info := classify_node(n)
		var it := _tree.create_item(grp)
		it.set_text(0, n.name)
		it.set_text(1, str(info.label))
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
	var info := classify_node(n)
	if info.is_empty():
		_card_panel.add_theme_stylebox_override("panel", ToolTheme.box(ToolTheme.PANEL, _px(6), Vector4(_px(8), _px(8), _px(8), _px(8)), 1))
		var hint := Label.new()
		hint.text = "选中任意规则节点，在此直接编辑核心参数、连线与 Fact 关联。"
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size.x = _px(180)
		hint.add_theme_color_override("font_color", ToolTheme.MUTED)
		_card_box.add_child(hint)
		return

	var col: Color = info.color
	var spec: Dictionary = info.spec
	_card_panel.add_theme_stylebox_override("panel", ToolTheme.box(ToolTheme.PANEL, _px(6), Vector4(_px(8), _px(8), _px(8), _px(8)), 1, col))

	var head := Label.new()
	head.text = "● %s · %s「%s」" % [str(info.rule_id), str(info.label), n.name]
	head.add_theme_color_override("font_color", col)
	_card_box.add_child(head)

	var fields: Array = spec.get("fields", [])
	for f in fields:
		_add_field_row(n, f as Dictionary)

	var hint_text := _build_hint_text(n, spec)
	if hint_text != "":
		_add_fact_hint(hint_text)

	if n.has_method(&"rule_warnings"):
		var warns: PackedStringArray = n.rule_warnings()
		for i in mini(2, warns.size()):
			_add_fact_hint("⚠ " + warns[i], COLOR_WARN)


func _add_field_row(node: Node, f: Dictionary) -> void:
	var ftype := str(f.get("type", "str"))
	var label_text := str(f.get("label", ""))
	var prop := str(f.get("prop", ""))
	match ftype:
		"str":
			_add_str_row(label_text, node, prop)
		"nodepath":
			_add_nodepath_row(label_text, node, prop)
		"str_list":
			_add_str_list_row(label_text, node, prop)
		"bool":
			_add_bool_row(label_text, node, prop)
		"int":
			_add_int_row(label_text, node, prop, int(f.get("min", 0)), int(f.get("max", 100)))
		"float":
			_add_float_row(label_text, node, prop, float(f.get("min", 0.0)), float(f.get("max", 100.0)), float(f.get("step", 0.1)))
		"enum":
			_add_enum_row(label_text, node, prop, f.get("items", []))


func _build_hint_text(n: Node, spec: Dictionary) -> String:
	var kind := str(spec.get("hint_kind", ""))
	match kind:
		"sector":
			var sid := Facts.sanitize_id(str(n.fact_id()))
			var q = n.quantum() if n.has_method(&"quantum") else null
			var q_info := ("生命周期: %s" % q.lifecycle_name()) if q != null else "未挂载 QuantumSubject 子节点（默认自由漂移）"
			return "写出 Fact: variant_%s, collapsed_%s, anchored_%s · %s" % [sid, sid, sid, q_info]
		"subject":
			var sec = n.sector() if n.has_method(&"sector") else null
			if sec == null:
				return "需作为 ObservedSector3D 的子节点挂载"
			return "修饰扇区「%s」· 变体: %s" % [sec.name, ", ".join(sec.variant_names)]
		"anchor":
			var tids: PackedStringArray = n.target_ids() if n.has_method(&"target_ids") else PackedStringArray()
			var facts_str := ", ".join(Array(tids).map(func(x): return "anchored_" + Facts.sanitize_id(str(x))))
			var body := ("写出 Fact: " + facts_str) if not tids.is_empty() else "（尚未在 Inspector 绑定 targets）"
			return body
		"socket":
			var sec = n.sector() if n.has_method(&"sector") else null
			return "绑定扇区: " + (sec.name if sec != null else "（未绑定 sector_path 且不在扇区变体内）")
		"cut":
			var cid := Facts.sanitize_id(str(n.fact_id()))
			return "读: anchored_%s · 写: phase_%s, winding_%s, tail_%s" % [cid, cid, cid, cid]
		"port":
			var dst = n.linked() if n.has_method(&"linked") else null
			var arrow := "单向 →" if bool(n.get("one_way")) else "双向 ⇄"
			return "对端连接 (%s): %s" % [arrow, dst.name if dst != null else "（未连接 link，普通门洞）"]
		"checkout_zone":
			var hid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "inn"
			return "写出 Fact: checkout_state_%s, checkout_open_%s, affiliated_locked_%s, keys_returned_%s, checkout_pending, debt_c01" % [hid, hid, hid, hid]
		"affiliated_door":
			var expr := str(n.get("expression")).strip_edges()
			return "门禁表达式: " + (expr if expr != "" else "（翻窗逃生口，穿越即触发 BREACHED）")
		"functional_zone":
			var zid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "dining"
			return "写出 Fact: zone_exposed_%s, zone_grace_%s, zone_tainted_%s, item_out_of_place" % [zid, zid, zid]
		"temporal_pendulum":
			var pid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "hall"
			return "写出 Fact: pendulum_double_tick, pendulum_double_tick_%s, pendulum_period_%s, watch_synced_%s, watch_offset_%s" % [pid, pid, pid, pid]
		"temporal_gate":
			var gid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "main_iron_gate"
			return "读: pendulum_double_tick_%s · 写: temporal_gate_warped_%s" % [str(n.get("pendulum_id")), gid]
		"annotated_map":
			var mid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "east_wing_map"
			return "写出 Fact: old_map_diverges, map_truth_revealed_%s" % mid
		"wax_cylinder":
			var cid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "archivist_tape_01"
			return "写出 Fact: wax_replays_%s, wax_polluted_%s, media_pollution_level" % [cid, cid]
		"balance_scale":
			return "汇总上游 debt_* · 写出: balance_debt, balance_limit, balance_paid, balance_state, balance_warning, balance_liquidation, causal_deficit_high"
		"volume_slot":
			var sid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "slot_a"
			return "写出 Fact: volume_req_%s, volume_cur_%s, volume_state_%s, volume_balanced_%s, volume_collapsed_%s, debt_p03" % [sid, sid, sid, sid, sid]
		"liminal_transit":
			var tid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "revolving"
			return "读: anchored_%s · 写: transit_layer_%s, transit_dwell_%s, in_transitional_space, transit_displaced, pursuit_severed, debt_s05" % [tid, tid, tid]
		"boundary_node":
			var fk := str(n.fact_key()) if n.has_method(&"fact_key") else "boundary_hall_node"
			return "写出 Fact: %s (当前通量值)" % fk
		"boundary_bulk":
			var rk := str(n.room_key()) if n.has_method(&"room_key") else "hall"
			return "写出 Fact: bulk_locked, boundary_flux_%s, boundary_active_%s, boundary_solved_%s" % [rk, rk, rk]
	return str(spec.get("hint_text", "完整参数请在右侧「Inspector」中编辑。"))


func _add_str_row(label_text: String, node: Node, prop: String) -> void:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size.x = _px(108)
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


func _add_nodepath_row(label_text: String, node: Node, prop: String) -> void:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size.x = _px(108)
	r.add_child(l)
	var le := LineEdit.new()
	le.text = str(node.get(prop))
	le.placeholder_text = "NodePath (可在 Inspector 拖选)"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.text_submitted.connect(func(v: String): _set_prop(node, prop, NodePath(v.strip_edges())))
	le.focus_exited.connect(func():
		if is_instance_valid(node) and str(node.get(prop)) != le.text.strip_edges():
			_set_prop(node, prop, NodePath(le.text.strip_edges())))
	r.add_child(le)
	_card_box.add_child(r)


func _add_str_list_row(label_text: String, node: Node, prop: String) -> void:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size.x = _px(108)
	r.add_child(l)
	var le := LineEdit.new()
	var cur: PackedStringArray = node.get(prop) if node.get(prop) is PackedStringArray else PackedStringArray()
	le.text = ", ".join(cur)
	le.placeholder_text = "逗号分隔，如 Wall, Door"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var commit := func(raw: String):
		var out := PackedStringArray()
		for part in raw.split(","):
			var item := part.strip_edges()
			if item != "":
				out.append(item)
		_set_prop(node, prop, out)
	le.text_submitted.connect(commit)
	le.focus_exited.connect(func():
		if is_instance_valid(node):
			var existing: PackedStringArray = node.get(prop) if node.get(prop) is PackedStringArray else PackedStringArray()
			if ", ".join(existing) != le.text:
				commit.call(le.text))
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
	if label_text.contains("(s)"):
		sb.format = "%s s"
	elif label_text.contains("(m)") or label_text.contains("半径"):
		sb.format = "%s m"
	elif label_text.contains("deg") or label_text.contains("角"):
		sb.format = "%s°"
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
	ob.selected = clampi(int(node.get(prop)), 0, maxi(0, items.size() - 1))
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.item_selected.connect(func(i: int): _set_prop(node, prop, i))
	r.add_child(ob)
	_card_box.add_child(r)


func _add_fact_hint(text: String, color: Color = ToolTheme.MUTED) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = _px(180)
	l.add_theme_color_override("font_color", color)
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
	var spec: Dictionary = _spec_by_key.get(kind, {})
	if spec.is_empty():
		return
	var script := load(str(spec.script_path)) as Script
	if script == null:
		push_error("RuleModifierPanel: cannot load script %s" % str(spec.script_path))
		return
	var n: Node = script.new()
	n.name = str(spec.get("default_name", kind.to_pascal_case()))
	var parent: Node = _selected_node()
	var is_spatial := bool(spec.get("is_spatial", true))
	if parent == null or (is_spatial and not (parent is Node3D)):
		parent = root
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
