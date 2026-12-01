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
const RuleBook := preload("res://gameplay/rulebook/AcademyRuleBook.gd")
const Help := preload("res://addons/archbuilder/piece_help.gd")
const BeatScript := preload("res://world/actors/ActorBeat3D.gd")
const UiCapture := preload("res://addons/archbuilder/ui_capture.gd")
const AddPreview := preload("res://addons/archbuilder/add_preview.gd")
const ToolTheme := preload("res://world/building/ToolTheme.gd")

const INTRO := "环境场（公理 I–VIII）：器物只读这里叠出来的场。热图与探针用的是游戏运行时同一个采样器。"
const PAGES := ["看场", "时间", "添加", "路线"]
const PAGE_VIEW := 0
const PAGE_TIME := 1
const PAGE_ADD := 2
const PAGE_ROUTES := 3
const HEIGHT_PRESETS := [[0.1, "鞋面"], [0.8, "灯焰"], [1.0, "蹲伏"], [1.55, "站立"]]
const HEIGHT_TIPS := ["0.1 m：鞋面高度", "0.8 m：手提灯焰高度", "1.0 m：蹲伏时的口鼻高度", "1.55 m：站立时的口鼻高度"]
const PROBE_HINT := "[i]打开「探针」后在 2D 平面上单击，或选中节点后点下面的按钮。[/i]"

## channel -> [中文名, 含义（取自 EnvSample 注释与初始规则文档 §4）, 单位]
const CHANNEL_INFO := {
	"phi": ["浓度 φ", "源质势（富集度）：场源叠出的浓度", ""],
	"grad_phi": ["浓度梯度 |∇φ|", "φ 的空间梯度大小；提灯倒向 = 风 + k·(−∇φ)", ""],
	"wind": ["风速", "房间内真实气流（敞开的门窗带来），m/s", " m/s"],
	"tide_height": ["潮位", "贴地重气溶胶涨潮的上沿高度，m", " m"],
	"humidity": ["湿度", "局部湿度 0–1，与温度一起决定白雾是否析出", ""],
	"g_eff": ["等效重力 |g|", "等效重力大小，m/s²；偏离标准值的地方发亮", " m/s²"],
	"time_rate": ["时间流速", "本地相对主钟楼的时间流速，1 = 同步、0 = 停摆；偏离 1 的地方发亮", ""],
	"glass_lag": ["玻璃迟滞", "玻璃与镜面成像的滞后量，s", " s"],
	"boundary_pressure": ["边界压力", "外界边界逼近强度 0–1", ""],
	"presence": ["在场", "不可见代管者的位置投影 0–1", ""],
	"wake": ["尾迹", "代管者经过门洞留下、尚未散去的尾迹 0–1", ""],
}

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
var _slice_dirty := true
var _slice: MeshInstance3D
var _arrows: MeshInstance3D
var clock_detail: Label
var chime_btn: Button
var play_check: Button
var route_tree: Tree
var preview: AddPreview
var add_button: Button
var _page := PAGE_VIEW
var _page_buttons: Array[Button] = []
var _pages: Array[Control] = []
var _channel_menu: OptionButton
var _height_slider: HSlider
var _height_label: Label
var _toggle_2d: Button
var _toggle_3d: Button
var _toggle_probe: Button
var _scale_bar: TextureRect
var _scale_min: Label
var _scale_max: Label
var _scale_name: Label
var _add_tree: Tree
var _landing_label: Label
var _pending: Array = []   # the ADDABLE row picked in the list, [] = nothing picked
var _landing_left := 0.0
var route_empty: Label
var _route_buttons: Array[Button] = []
var _playing := false
var _play_sys: AcademyEnvironmentSystem
var _chime_nodes: Array = []
var _route_sig := "?"   # "?" = never built (an empty list has the signature "")
var _route_left := 0.0
var _syncing := false

func setup(p: EditorPlugin, o) -> void:
	plugin = p
	ops = o
	dock = _build()
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)
	plugin.get_undo_redo().version_changed.connect(_route_dirty)
	_show_page(int(EditorInterface.get_editor_settings().get_project_metadata("archbuilder", "env_page", PAGE_VIEW)))

func _exit_tree() -> void:
	_free_slice()
	_clear_pending()
	_preview_chime(false)
	if _play_sys != null and is_instance_valid(_play_sys):
		_play_sys.editor_play = false
	var sel := EditorInterface.get_selection()
	if sel != null and sel.selection_changed.is_connected(_on_selection_changed):
		sel.selection_changed.disconnect(_on_selection_changed)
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
	_clear_pending()
	_cells.clear()
	_cells_left = 0.0
	probe_point = null
	_engine = null
	if probe_label != null:
		probe_label.text = PROBE_HINT
	if time_slider != null:
		time_slider.set_value_no_signal(0.0)
		clock_label.text = "—"
		clock_detail.text = ""
	_route_sig = "?"
	_route_left = 0.0

## The "环境场" dock in each state worth looking at; returns how many pictures were saved.
## Everything it switches is put back, nothing is saved.
func tour(base: String) -> int:
	var saved := {"o": overlay_2d, "s": slice_3d, "p": probe_mode, "ch": channel, "h": height,
		"page": _page, "pp": probe_point}
	var sys := system()
	var elapsed := sys.elapsed if sys != null else 0.0
	var selection := EditorInterface.get_selection()
	var kept: Array = selection.get_selected_nodes()
	var shots := 0
	UiCapture.raise_dock(dock)
	await _frames(15)
	# 看场
	probe_mode = true
	overlay_2d = true
	_show_page(PAGE_VIEW)
	_sync_ui()
	shots += await _shot_dock(base, "00_view_heatmap")
	_probe_selection()
	await _frames(3)
	shots += await _shot_dock(base, "01_view_probe")
	channel = "g_eff"
	height = 1.0
	_sync_ui()
	shots += await _shot_dock(base, "02_view_g_eff")
	# 时间
	_show_page(PAGE_TIME)
	if sys != null:
		_scrub(1500.0)
		time_slider.set_value_no_signal(1500.0)
	shots += await _shot_dock(base, "03_time")
	# 添加
	_show_page(PAGE_ADD)
	_pick_named("GaussPocket")
	await _frames(25)
	shots += await _shot_dock(base, "04_add_gauss_pocket")
	_pick_named("Clock")
	await _frames(25)
	shots += await _shot_dock(base, "05_add_clock")
	selection.clear()
	_pick_named("Beat")
	await _frames(10)
	shots += await _shot_dock(base, "06_add_beat_no_route")
	for n in kept:
		selection.add_node(n)
	_pick_named("Route")
	await _frames(25)
	shots += await _shot_dock(base, "07_add_route")
	for i in ADDABLE.size():
		_pick_named(ADDABLE[i][3])
		await _frames(30)
		shots += await _shot_dock(base, "10_item_%02d_%s" % [i, ADDABLE[i][3]])
	_clear_pending()
	# 路线
	_show_page(PAGE_ROUTES)
	_route_sig = "?"
	_refresh_routes()
	shots += await _shot_dock(base, "08_routes")
	# 整个编辑器：2D 标签里的热图、色标和落点虚线轮廓（回到窄矮的真实槽位）
	await _frames(15)
	var window := EditorInterface.get_base_control()
	EditorInterface.set_main_screen_editor("2D")
	await _frames(30)
	plugin.plan.refresh()
	channel = "time_rate"
	height = 0.8
	_show_page(PAGE_ADD)
	_sync_ui()
	_pick_named("GaussPocket")
	_dirty()
	await _frames(25)
	if await UiCapture.shot(window, base + "_09_editor_2d.png") == OK:
		shots += 1
	# restore
	_clear_pending()
	overlay_2d = saved.o
	slice_3d = saved.s
	probe_mode = saved.p
	channel = saved.ch
	height = saved.h
	probe_point = saved.pp
	if sys != null and is_instance_valid(sys):
		_scrub(elapsed)
		time_slider.set_value_no_signal(elapsed)
	selection.clear()
	for n in kept:
		if is_instance_valid(n):
			selection.add_node(n)
	_show_page(saved.page)
	_sync_ui()
	_dirty()
	await _checks()
	EditorInterface.set_main_screen_editor("3D")
	return shots

# ── tour: real behaviour checks ───────────────────────────────────────────────

func _count_nodes(root: Node) -> int:
	return root.find_children("*", "", true, false).size()

func _count_script(root: Node, path: String) -> int:
	var n := 0
	for c in root.find_children("*", "", true, false):
		if c.get_script() != null and (c.get_script() as Script).resource_path == path:
			n += 1
	return n

func _last_action(hist: UndoRedo) -> String:
	return hist.get_action_name(hist.get_current_action())

## Drives the panel the way a user does and prints one TOUR_ENV_CHECK line (everything is undone,
## nothing is saved).
func _checks() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		print("TOUR_ENV_CHECK no_scene")
		return
	var ur: EditorUndoRedoManager = plugin.get_undo_redo()
	var hist: UndoRedo = ur.get_history_undo_redo(ur.get_object_history_id(root))
	var sel := EditorInterface.get_selection()
	var kept: Array = sel.get_selected_nodes()
	var res := {}
	var names: Array = []
	var n0 := _count_nodes(root)
	var gauss := "res://world/environment/EnvGaussPocket3D.gd"
	# single click picks and previews, scene untouched; clicking again cancels
	_show_page(PAGE_ADD)
	_pick_named("GaussPocket")
	await _frames(20)
	res["click_scene_unchanged"] = _count_nodes(root) == n0
	res["click_preview_has_content"] = preview.has_subject()
	var item := _tree_find(_add_tree.get_root().get_first_child(), _pending)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = _add_tree.get_item_area_rect(item, 0).position + Vector2(6, 6)
	_on_add_tree_input(ev)
	res["click_again_cancels"] = _pending.is_empty() and not preview.has_subject()
	# add a gauss pocket: one node more (plus its group), at the landing point, one undo
	for n in kept: sel.add_node(n)
	var count_before := hist.get_current_action()
	var pocket_spec: Array = ADDABLE[0]
	var land := _landing(pocket_spec)
	var g0 := _count_script(root, gauss)
	var ok := _add(pocket_spec)
	var node: Node3D = sel.get_selected_nodes()[0] if sel.get_selected_nodes().size() == 1 else null
	res["pocket_added"] = ok and _count_script(root, gauss) == g0 + 1
	res["pocket_at_landing"] = node != null and _plan_of(_host(), node, Vector3.ZERO).distance_to(land.at) < 0.01
	res["pocket_one_step"] = hist.get_current_action() == count_before + 1
	names.append(["添加气囊", _last_action(hist)])
	var nodes_after := _count_nodes(root)
	hist.undo()
	res["pocket_undo_clean"] = _count_nodes(root) == n0 and _count_script(root, gauss) == g0
	res["pocket_group_extra"] = nodes_after - n0 - 1
	# route: one step, two beats
	sel.clear()
	for n in kept: sel.add_node(n)
	var rspec: Array = ADDABLE[14]
	count_before = hist.get_current_action()
	var r0 := _count_script(root, "res://world/actors/ActorRoute3D.gd")
	var b0 := _count_script(root, "res://world/actors/ActorBeat3D.gd")
	_add(rspec)
	res["route_added_with_2_beats"] = _count_script(root, "res://world/actors/ActorRoute3D.gd") == r0 + 1 and _count_script(root, "res://world/actors/ActorBeat3D.gd") == b0 + 2
	res["route_one_step"] = hist.get_current_action() == count_before + 1
	names.append(["添加角色路线", _last_action(hist)])
	hist.undo()
	res["route_undo_clean"] = _count_nodes(root) == n0
	# a beat without a route cannot be added
	sel.clear()
	var bspec: Array = ADDABLE[15]
	var bl := _landing(bspec)
	var cnt := hist.get_history_count()
	res["beat_no_route_blocked"] = not bl.ok and not _add(bspec) and hist.get_history_count() == cnt and _count_nodes(root) == n0
	# beat added under the selected route (the check selects a route of the scene itself)
	for n in root.find_children("*", "Node3D", true, false):
		if n.has_method("route_manifest"):
			sel.clear()
			sel.add_node(n)
			break
	var bl2 := _landing(bspec)
	var rt: Node = bl2.get("parent", null)
	var nb: int = (rt.beats().size() if rt != null else -1)
	if bl2.ok and _add(bspec):
		names.append(["添加路拍", _last_action(hist)])
		res["beat_added_under_route"] = rt.beats().size() == nb + 1
		hist.undo()
		res["beat_undo_clean"] = _count_nodes(root) == n0
	else:
		res["beat_added_under_route"] = false
	# route page: move up / down / insert / delete, each undone
	_show_page(PAGE_ROUTES)
	_route_sig = "?"
	_refresh_routes()
	var route: Node = null
	for c in root.find_children("*", "Node3D", true, false):
		if c.has_method("route_manifest") and c.beats().size() >= 3:
			route = c
			break
	if route == null:
		res["route_page"] = "no route with 3+ beats"
	else:
		var order := func() -> Array: return route.beats().map(func(b): return str(b.name))
		var base_order: Array = order.call()
		var pick := func(b: Node) -> void:
			var it := _tree_find(route_tree.get_root().get_first_child(), b)
			if it != null: it.select(0)
		var btn_off := true
		sel.clear()
		_sync_route_selection()
		for b in _route_buttons:
			btn_off = btn_off and b.disabled
		res["route_buttons_disabled_without_selection"] = btn_off
		pick.call(route.beats()[1])
		await _frames(2)
		res["route_buttons_enabled_with_beat"] = not _route_buttons[0].disabled and not _route_buttons[3].disabled
		_move_beat(-1)
		res["move_up"] = order.call()[0] == base_order[1]
		names.append(["上移", _last_action(hist)])
		hist.undo()
		res["move_up_undo"] = order.call() == base_order
		pick.call(route.beats()[1])
		_move_beat(1)
		res["move_down"] = order.call()[2] == base_order[1]
		names.append(["下移", _last_action(hist)])
		hist.undo()
		res["move_down_undo"] = order.call() == base_order
		pick.call(route.beats()[1])
		var nbeats: int = route.beats().size()
		_insert_beat()
		res["insert"] = route.beats().size() == nbeats + 1
		names.append(["后插", _last_action(hist)])
		hist.undo()
		res["insert_undo"] = order.call() == base_order
		pick.call(route.beats()[1])
		_delete_route_node()
		res["delete"] = route.beats().size() == nbeats - 1
		names.append(["删除", _last_action(hist)])
		hist.undo()
		res["delete_undo"] = order.call() == base_order
	res["scene_restored"] = _count_nodes(root) == n0
	sel.clear()
	for n in kept:
		if is_instance_valid(n):
			sel.add_node(n)
	_show_page(PAGE_VIEW)
	var parts := PackedStringArray()
	for k in res:
		parts.append("%s=%s" % [k, res[k]])
	print("TOUR_ENV_CHECK ", " ".join(parts))
	for n in names:
		print("TOUR_ENV_ACTION ", n[0], " -> ", n[1])


func _shot_dock(base: String, state: String) -> int:
	await _frames(6)
	return 1 if await UiCapture.shot(dock, "%s_%s.png" % [base, state]) == OK else 0

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _pick_named(node_name: String) -> void:
	for spec in ADDABLE:
		if spec[3] == node_name:
			var item := _tree_find(_add_tree.get_root().get_first_child(), spec)
			if item != null:
				item.select(0)
				_add_tree.scroll_to_item(item)
			_pick(spec)
			return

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

func _px(v: float) -> int:
	return roundi(v * EditorInterface.get_editor_scale())

func _build() -> Control:
	var root := VBoxContainer.new()
	root.name = "环境场"
	root.tooltip_text = INTRO
	root.custom_minimum_size = Vector2(0, _px(170))   # the left-bottom slot is short: more would push the window taller than the screen
	root.add_theme_constant_override("separation", _px(4))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", _px(2))
	root.add_child(tabs)
	var group := ButtonGroup.new()
	var tab_pad := Vector4(_px(2), _px(4), _px(2), _px(4))
	var tab_off := ToolTheme.box(Color("2c303a"), 4, tab_pad, 1, Color("3d4352"))
	var tab_hov := ToolTheme.box(Color("383e4c"), 4, tab_pad, 1, Color("565f75"))
	var tab_on := ToolTheme.box(Color("565d6e"), 4, tab_pad, 1, Color("d3d8e3"))
	for i in PAGES.size():
		var b := Button.new()
		b.text = PAGES[i]
		b.toggle_mode = true
		b.button_group = group
		b.add_theme_stylebox_override("normal", tab_off)
		b.add_theme_stylebox_override("hover", tab_hov)
		b.add_theme_stylebox_override("pressed", tab_on)
		b.add_theme_stylebox_override("hover_pressed", tab_on)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_show_page.bind(i))
		tabs.add_child(b)
		_page_buttons.append(b)
	var builders: Array[Callable] = [_build_view, _build_time, _build_add, _build_routes]
	for build in builders:
		var box := _page_box(root)
		_pages.append(box.get_parent() as Control)
		build.call(box)
	_update_scale()
	return root

## One page: a scroll area whose content is at least as tall as the area, so lists can fill it.
func _page_box(root: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", _px(4))
	scroll.add_child(box)
	scroll.resized.connect(func(): box.custom_minimum_size.y = scroll.size.y)
	return box

func _show_page(i: int) -> void:
	_page = clampi(i, 0, PAGES.size() - 1)
	for j in _pages.size():
		_pages[j].visible = j == _page
		_page_buttons[j].set_pressed_no_signal(j == _page)
	EditorInterface.get_editor_settings().set_project_metadata("archbuilder", "env_page", _page)
	_update_landing()

func _toggle(text: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.toggle_mode = true
	b.clip_text = true
	b.custom_minimum_size.y = _px(28)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.toggled.connect(cb)
	_style_pressed(b)
	return b

## A pressed toggle must be obvious at a glance, yet stay clearly below the one accent-coloured button.
func _style_pressed(b: Button) -> void:
	var pad := Vector4(_px(3), _px(4), _px(3), _px(4))
	var off := ToolTheme.box(Color("2c303a"), 4, pad, 1, Color("3d4352"))
	var on := ToolTheme.box(Color("565d6e"), 4, pad, 1, Color("d3d8e3"))
	b.add_theme_stylebox_override("normal", off)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)

func _hint(text: String) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.theme_type_variation = "HintLabel"
	l.text = text
	return l

func _build_view(box: Control) -> void:
	_channel_menu = OptionButton.new()
	_channel_menu.clip_text = true
	_channel_menu.fit_to_longest_item = false
	for c in EnvSample.CHANNELS:
		var info: Array = CHANNEL_INFO.get(c, [c, "", ""])
		_channel_menu.add_item("%s (%s)" % [info[0], c] if info[0] != c else c)
		_channel_menu.set_item_tooltip(_channel_menu.item_count - 1, "%s\n%s" % [c, info[1]])
	_channel_menu.select(maxi(0, EnvSample.CHANNELS.find(channel)))
	_channel_menu.item_selected.connect(func(i):
		channel = EnvSample.CHANNELS[i]
		_update_scale()
		_dirty())
	box.add_child(_channel_menu)
	_scale_bar = TextureRect.new()
	_scale_bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scale_bar.stretch_mode = TextureRect.STRETCH_SCALE
	_scale_bar.custom_minimum_size.y = _px(14)
	_scale_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(_scale_bar)
	var ends := HBoxContainer.new()
	box.add_child(ends)
	var mono := EditorInterface.get_base_control().get_theme_font(&"source", &"EditorFonts")
	_scale_min = Label.new()
	_scale_name = Label.new()
	_scale_name.theme_type_variation = "HintLabel"
	_scale_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scale_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scale_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_scale_max = Label.new()
	if mono != null:
		_scale_min.add_theme_font_override("font", mono)
		_scale_max.add_theme_font_override("font", mono)
	for l in [_scale_min, _scale_name, _scale_max]:
		ends.add_child(l)
	var toggles := HBoxContainer.new()
	box.add_child(toggles)
	_toggle_2d = _toggle("2D 热图", "在 2D 标签的平面上铺通道热图和气流箭头", func(on): overlay_2d = on; _dirty())
	_toggle_3d = _toggle("3D 切片", "在 3D 视口里按下面的高度铺一张水平切片", func(on): slice_3d = on; _dirty())
	_toggle_probe = _toggle("探针", "打开后在 2D 平面上单击取点，读出该处全部通道和规则", func(on):
		probe_mode = on
		_dirty())
	for t in [_toggle_2d, _toggle_3d, _toggle_probe]:
		toggles.add_child(t)
	var hrow := HBoxContainer.new()
	box.add_child(hrow)
	_height_label = Label.new()
	_height_label.custom_minimum_size.x = _px(78)
	if mono != null:
		_height_label.add_theme_font_override("font", mono)
	hrow.add_child(_height_label)
	_height_slider = HSlider.new()
	_height_slider.min_value = 0.05
	_height_slider.max_value = 2.5
	_height_slider.step = 0.05
	_height_slider.value = height
	_height_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_height_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_height_slider.value_changed.connect(func(v):
		height = v
		_sync_ui()
		_dirty())
	hrow.add_child(_height_slider)
	_set_height_label()
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", _px(2))
	box.add_child(chips)
	var chip_pad := Vector4(_px(2), _px(3), _px(2), _px(3))
	var chip_sb := ToolTheme.box(Color("2c303a"), 4, chip_pad, 1, Color("3d4352"))
	for i in HEIGHT_PRESETS.size():
		var b := Button.new()
		b.text = String.num(HEIGHT_PRESETS[i][0], 2)
		b.clip_text = true
		b.add_theme_stylebox_override("normal", chip_sb)
		b.tooltip_text = HEIGHT_TIPS[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): _height_slider.value = HEIGHT_PRESETS[i][0])
		chips.add_child(b)
	var take := Button.new()
	take.text = "取选中节点的位置（探针）"
	take.clip_text = true
	take.tooltip_text = "把探针放到选中节点所在处（并把切片高度对到它的口鼻高度）"
	take.pressed.connect(_probe_selection)
	box.add_child(take)
	probe_label = RichTextLabel.new()
	probe_label.fit_content = true
	probe_label.bbcode_enabled = true
	probe_label.scroll_active = false
	if mono != null:
		probe_label.add_theme_font_override("mono_font", mono)
	probe_label.text = PROBE_HINT
	box.add_child(probe_label)

func _build_time(box: Control) -> void:
	var mono := EditorInterface.get_base_control().get_theme_font(&"source", &"EditorFonts")
	clock_label = Label.new()
	clock_label.text = "03:38"
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_label.add_theme_font_size_override("font_size", _px(30))
	if mono != null:
		clock_label.add_theme_font_override("font", mono)
	box.add_child(clock_label)
	clock_detail = _hint("拖动下面的滑条推进关卡时钟，场按该时刻重算。")
	clock_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(clock_detail)
	time_slider = HSlider.new()
	time_slider.min_value = 0.0
	time_slider.max_value = 3600.0
	time_slider.step = 1.0
	time_slider.value_changed.connect(_scrub)
	box.add_child(time_slider)
	var step_row := HBoxContainer.new()
	step_row.add_theme_constant_override("separation", _px(3))
	box.add_child(step_row)
	for spec in [["-5m", -300.0, "倒回 5 分钟"], ["+5m", 300.0, "前进 5 分钟"], ["整点前", 0.0, "跳到整点前 15 秒，便于测试 H6 鸣钟重排"]]:
		var sb := Button.new()
		sb.text = spec[0]
		sb.clip_text = true
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.tooltip_text = spec[2]
		var delta_s: float = spec[1]
		sb.pressed.connect(func():
			if is_zero_approx(delta_s):
				var sys := system()
				var to_chime: float = sys.seconds_to_chime() if sys != null and sys.has_method("seconds_to_chime") else 0.0
				var target := clampf(time_slider.value + maxf(0.0, to_chime - 15.0), time_slider.min_value, time_slider.max_value)
				time_slider.value = target
			else:
				time_slider.value = clampf(time_slider.value + delta_s, time_slider.min_value, time_slider.max_value))
		step_row.add_child(sb)
	var trow := HBoxContainer.new()
	box.add_child(trow)
	play_check = _toggle("播放", "让关卡时钟在编辑器里自己走", func(on):
		var sys := system()
		if sys == null:
			plugin.notify("没有环境系统可播放：先打开含 EnvClimate3D 或环境场源的关卡场景。", true)
			play_check.set_pressed_no_signal(false)
			return
		sys.editor_play = on
		_playing = on
		_play_sys = sys if on else null)
	trow.add_child(play_check)
	chime_btn = _toggle("预演整点重排", "锚定区里 shuffle_nodes 按种子换位（松开复原，不会保存）", _preview_chime)
	trow.add_child(chime_btn)
	phase_menu = OptionButton.new()
	phase_menu.clip_text = true
	phase_menu.fit_to_longest_item = false
	phase_menu.add_item("序章：昏迷封顶")
	phase_menu.add_item("正篇：真实致死")
	phase_menu.item_selected.connect(func(i):
		var sys := system()
		if sys: sys.set_danger_phase(i)
		_reprobe())
	box.add_child(phase_menu)

## The "添加" page at the real (small) dock size: list and preview side by side so that what is
## picked, what it looks like and the button that adds it are all in view without scrolling.
func _build_add(box: Control) -> void:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", _px(4))
	box.add_child(row)
	_add_tree = Tree.new()
	_add_tree.hide_root = true
	_add_tree.select_mode = Tree.SELECT_SINGLE
	_add_tree.custom_minimum_size = Vector2(_px(84), _px(60))
	_add_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_tree.size_flags_stretch_ratio = 1.0
	_add_tree.add_theme_constant_override("v_separation", 0)
	_add_tree.add_theme_constant_override("item_margin", _px(8))
	_add_tree.tooltip_text = "单击 = 选为待添加并预览；双击 / Enter / 下面的按钮 = 添加；再点一次或 Esc = 取消"
	var tree_root := _add_tree.create_item()
	var first_group := true
	for g in [["env", "场源"], ["instrument", "器物"], ["route", "角色"]]:
		var n := 0
		var head := _add_tree.create_item(tree_root)
		head.set_selectable(0, false)
		head.set_custom_color(0, Color(1.0, 0.7, 0.28))
		for spec in ADDABLE:
			if spec[2] == g[0]:
				var it := _add_tree.create_item(head)
				it.set_text(0, spec[0])
				it.set_metadata(0, spec)
				it.set_tooltip_text(0, Help.add_tip(spec[3]))
				n += 1
		head.set_text(0, "%s（%d）" % [g[1], n])
		head.collapsed = not first_group
		first_group = false
	_add_tree.item_selected.connect(func():
		var it := _add_tree.get_selected()
		if it != null and it.get_metadata(0) != null:
			_pick(it.get_metadata(0)))
	_add_tree.gui_input.connect(_on_add_tree_input)
	row.add_child(_add_tree)
	preview = AddPreview.new()
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_stretch_ratio = 0.95
	preview.custom_minimum_size.x = _px(84)
	preview.add_theme_constant_override("separation", 0)
	var frame := preview.get_child(0) as Control
	frame.custom_minimum_size.y = _px(72)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# a narrow column: the name on one line, the size under it; the long hint lives in the tooltip
	var sl: Label = preview.size_label
	sl.get_parent().remove_child(sl)
	preview.add_child(sl)
	preview.move_child(sl, 2)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sl.add_theme_font_size_override("font_size", _px(10))
	preview.title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview.text_label.custom_minimum_size = Vector2.ZERO
	preview.text_label.hide()
	row.add_child(preview)
	_landing_label = Label.new()
	_landing_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_landing_label.max_lines_visible = 2
	_landing_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_landing_label.custom_minimum_size.x = _px(60)
	box.add_child(_landing_label)
	add_button = Button.new()
	add_button.text = "添加到场景"
	add_button.clip_text = true
	add_button.custom_minimum_size.y = _px(28)
	add_button.disabled = true
	for state in ["normal", "hover", "pressed", "focus"]:
		var c: Color = ToolTheme.ACCENT_HOVER if state == "hover" else ToolTheme.ACCENT
		if state == "pressed":
			c = c.darkened(0.2)
		add_button.add_theme_stylebox_override(state, ToolTheme.box(c, 6, Vector4(10, 3, 10, 3)))
	add_button.add_theme_stylebox_override("disabled", ToolTheme.box(ToolTheme.SURFACE, 6, Vector4(10, 3, 10, 3)))
	add_button.add_theme_color_override("font_color", Color.WHITE)
	add_button.add_theme_color_override("font_hover_color", Color.WHITE)
	add_button.add_theme_color_override("font_pressed_color", Color.WHITE)
	add_button.add_theme_color_override("font_focus_color", Color.WHITE)
	add_button.add_theme_color_override("font_disabled_color", ToolTheme.MUTED)
	add_button.pressed.connect(_add_pending)
	box.add_child(add_button)
	_update_landing()

## Colour bar of the current channel: the same `ramp` the heat map paints with, laid over a dark
## ground the way the plan shows it (no signal = transparent = bare ground).
func _update_scale() -> void:
	if _scale_bar == null:
		return
	var r: Vector2 = RANGES.get(channel, Vector2(0, 1))
	var info: Array = CHANNEL_INFO.get(channel, [channel, "", ""])
	var img := Image.create(64, 1, false, Image.FORMAT_RGBA8)
	var ground := Color("2a2e37")
	for x in 64:
		img.set_pixel(x, 0, ground.blend(ramp(channel, lerpf(r.x, r.y, x / 63.0))))
	_scale_bar.texture = ImageTexture.create_from_image(img)
	_scale_bar.tooltip_text = "%s：%s\n透明（与底色同色）= 该处没有信号。" % [info[0], info[1]]
	_scale_min.text = String.num(r.x, 2)
	_scale_max.text = String.num(r.y, 2) + info[2]
	_scale_name.text = info[0]

func _set_height_label() -> void:
	_height_label.text = "高度 %.2f m" % height

## The widgets show the state the variables hold (the plugin sets some from the command line).
func _sync_ui() -> void:
	if _channel_menu == null:
		return
	var idx := EnvSample.CHANNELS.find(channel)
	if idx >= 0 and _channel_menu.selected != idx:
		_channel_menu.select(idx)
		_update_scale()
	_toggle_2d.set_pressed_no_signal(overlay_2d)
	_toggle_3d.set_pressed_no_signal(slice_3d)
	_toggle_probe.set_pressed_no_signal(probe_mode)
	_height_slider.set_value_no_signal(height)
	_set_height_label()

func _exit_tree() -> void:
	_clear_slice()

func _dirty() -> void:
	_cells_left = 0.0
	_slice_dirty = true
	if plugin.plan != null:
		plugin.plan.redraw()

func _scrub(v: float) -> void:
	var sys := system()
	if sys == null:
		return
	sys.elapsed = v
	sys.refresh()
	clock_label.text = sys.clock_text()
	clock_detail.text = "距整点 %.0f s  ·  日照 %.2f" % [sys.seconds_to_chime(), sys.daylight()]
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
			plugin.notify("场景里没有锚定区（EnvAnchorZone3D），没有可预演的重排：先到「添加」页加一个锚定区。", true)
			chime_btn.set_pressed_no_signal(false)
		return
	for z in _chime_nodes:
		if is_instance_valid(z):
			z.preview_chime = false
	_chime_nodes.clear()

## The node an ADDABLE row stands for, built the same way for the preview and for the real add:
## {node, beats: [[beat, name, local position]]} (a route comes with its two default beats).
func _make(spec: Array) -> Dictionary:
	var node: Node3D = load(spec[1]).new()
	var beats: Array = []
	if spec[3] == "Route":
		for i in 2:
			beats.append([BeatScript.new(), "Beat%d" % (i + 1), Vector3(i * 3.0, 0, 0)])
	return {"node": node, "beats": beats}

func _host() -> Node3D:
	var s := structure()
	return s if s != null else EditorInterface.get_edited_scene_root() as Node3D

## Plan position (structure space, X right Z down) of `node`'s local point `offset`.
func _plan_of(host: Node3D, node: Node3D, offset: Vector3) -> Vector2:
	var l := host.global_transform.affine_inverse() * node.to_global(offset)
	return Vector2(l.x, l.z)

## Where `spec` would land with the current selection: {ok, text, at (plan), parent (null = the
## structure's group for its kind)}; `text` doubles as the reason when it cannot be added.
func _landing(spec: Array) -> Dictionary:
	var host := _host()
	if host == null:
		return {"ok": false, "text": "没有打开的场景：先打开关卡场景。"}
	var sel := EditorInterface.get_selection().get_selected_nodes()
	var first: Node = sel[0] if not sel.is_empty() else null
	if spec[3] == "Beat":
		var route: Node = null
		if first != null:
			route = first if first.has_method("route_manifest") else (first.get_parent() if first.has_method("manifest_entry") else null)
		if route == null:
			return {"ok": false, "text": "路拍要挂在路线下：先选中一条角色路线或它的路拍。"}
		return {"ok": true, "parent": route, "at": _plan_of(host, route, Vector3(1, 0, 0)),
			"text": "挂到路线「%s」末尾" % route.name}
	if spec[2] == "instrument" and first is Node3D and spec[3] in ["Latch", "Lantern"]:
		return {"ok": true, "parent": first, "at": _plan_of(host, first, Vector3(1, 0, 0)),
			"text": "挂在「%s」下面" % first.name}
	if first is Node3D and host.is_ancestor_of(first):
		return {"ok": true, "parent": null, "at": _plan_of(host, first, Vector3.ZERO) + Vector2(1, 1),
			"text": "「%s」旁边" % first.name}
	return {"ok": true, "parent": null, "at": Vector2(8, 8), "text": "结构 (8, 8) 米处（未选节点）"}

## Single click on a row: it becomes the pending item and the preview shows it. Nothing is added.
func _pick(spec: Array) -> void:
	if spec == _pending:
		return
	_pending = spec
	var made := _make(spec)
	var node: Node3D = made.node
	if spec[3] == "Route":
		# A route has no body of its own: the preview is a stand-in, the beats joined by their path.
		node.free()
		node = Node3D.new()
	for b in made.beats:
		b[0].name = b[1]
		b[0].position = b[2]
		node.add_child(b[0])
	if spec[3] == "Route":
		_route_glyph(node, made.beats)
	else:
		_standin(node, spec[3])
	preview.size_label.text = ""   # the preview keeps the last size when the new subject has no body
	preview.show_subject(node, spec[0], Help.add_tip(spec[3]))
	preview.text_label.hide()
	(preview.get_child(0) as Control).tooltip_text = Help.add_tip(spec[3])
	_update_landing()

func _glyph_material(c: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _glyph_lines(parent: Node3D, strips: Array, c: Color) -> void:
	var im := ImmediateMesh.new()
	var lm := _glyph_material(c)
	for strip in strips:
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, lm)
		for v in strip:
			im.surface_add_vertex(v)
		im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	parent.add_child(mi)

## Preview only, for the items that have no body in the editor (the real node is added unchanged):
## a stand-in that says what the thing is and roughly how big.
func _standin(node: Node3D, kind: String) -> void:
	var gold := Color(1.0, 0.7, 0.28)
	match kind:
		"Volume":
			var h := 0.25
			var box := [Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h), Vector3(-h, 0, -h)]
			var top := box.map(func(v): return v + Vector3(0, 2 * h, 0))
			_glyph_lines(node, [box, top, [box[0], top[0]], [box[1], top[1]], [box[2], top[2]], [box[3], top[3]]], gold)
			var cube := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3.ONE * h * 2
			bm.material = _glyph_material(gold, 0.3)
			cube.mesh = bm
			cube.position = Vector3(0, h, 0)
			node.add_child(cube)
		"Glass":
			var w := 0.6
			_glyph_lines(node, [[Vector3(-w, -0.8, 0), Vector3(w, -0.8, 0), Vector3(w, 0.8, 0), Vector3(-w, 0.8, 0), Vector3(-w, -0.8, 0)]], Color("9fd6f0"))
			var q := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(2 * w, 1.6)
			qm.material = _glyph_material(Color("9fd6f0"), 0.28)
			q.mesh = qm
			node.add_child(q)
		"Latch":
			var bolt := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.5, 0.07, 0.07)
			bm.material = _glyph_material(Color("c9a24a"))
			bolt.mesh = bm
			node.add_child(bolt)
			var plate := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.7, 0.16, 0.02)
			pm.material = _glyph_material(Color("6b6f78"))
			plate.mesh = pm
			plate.position = Vector3(0, 0, -0.05)
			node.add_child(plate)

## Preview only: the path that joins a route's beats, an arrow at its end and the beat numbers, so
## the picture reads as "a route with its beats" (the real node has none of these).
func _route_glyph(route: Node3D, beats: Array) -> void:
	var gold := Color(1.0, 0.7, 0.28)
	var pts: Array = beats.map(func(b): return b[2] + Vector3(0, 0.05, 0))
	_glyph_lines(route, [pts], gold)
	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.28
	cone.height = 0.6
	cone.material = _glyph_material(gold)
	tip.mesh = cone
	tip.rotation_degrees = Vector3(0, 0, -90)
	tip.position = beats.back()[2] + Vector3(1.0, 0.05, 0)
	route.add_child(tip)
	for i in beats.size():
		var l := Label3D.new()
		l.text = str(i + 1)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.pixel_size = 0.012
		l.font_size = 64
		l.outline_size = 16
		l.position = beats[i][2] + Vector3(0, 0.75, 0)
		route.add_child(l)

func _clear_pending() -> void:
	_pending = []
	if _add_tree != null:
		_add_tree.deselect_all()
	if preview != null:
		preview.clear()
	_update_landing()

func _set_ghost(outline: PackedVector2Array, label := "") -> void:
	if plugin != null and is_instance_valid(plugin.plan):
		plugin.plan.set_ghost(outline, label)

func _update_landing() -> void:
	if add_button == null:
		return
	if _pending.is_empty():
		_landing_label.text = "单击左侧一项先预览；双击或点按钮添加。"
		_landing_label.add_theme_color_override("font_color", ToolTheme.MUTED)
		add_button.disabled = true
		add_button.text = "添加到场景"
		add_button.tooltip_text = "先在左边的列表里单击一项。"
		_set_ghost(PackedVector2Array())
		return
	var land := _landing(_pending)
	_landing_label.text = "落点：" + land.text if land.ok else land.text
	_landing_label.tooltip_text = _landing_label.text
	add_button.text = "添加「%s」到场景" % _pending[0]
	_landing_label.add_theme_color_override("font_color", ToolTheme.MUTED if land.ok else Color(1.0, 0.62, 0.3))
	add_button.disabled = not land.ok
	add_button.tooltip_text = "" if land.ok else land.text
	if land.ok and _page == PAGE_ADD and preview != null and preview.has_subject():
		var pts := PackedVector2Array()
		for p in preview.outline():
			pts.append(p + land.at)
		_set_ghost(pts, _pending[0])
	else:
		_set_ghost(PackedVector2Array())

func _add_pending() -> void:
	if _pending.is_empty():
		return
	if _add(_pending):
		_clear_pending()

func _on_add_tree_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var item := _add_tree.get_item_at_position(ev.position)
		var spec = item.get_metadata(0) if item != null else null
		if spec == null:
			return
		if ev.double_click:
			_pick(spec)
			_add_pending()
			_add_tree.accept_event()
		elif spec == _pending:
			_clear_pending()
			_add_tree.accept_event()
	elif ev is InputEventKey and ev.pressed and not _pending.is_empty():
		if ev.keycode == KEY_ESCAPE:
			_clear_pending()
			_add_tree.accept_event()
		elif ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER:
			_add_pending()
			_add_tree.accept_event()

func _unhandled_key_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE and not _pending.is_empty() \
			and _page == PAGE_ADD and dock != null and dock.is_visible_in_tree():
		_clear_pending()
		get_viewport().set_input_as_handled()

func _on_selection_changed() -> void:
	_sync_route_selection()
	_update_landing()

## Add `spec` for real, as one undo step named "添加气囊「GaussPocket」". False when it cannot land.
func _add(spec: Array) -> bool:
	var land := _landing(spec)
	if not land.ok:
		plugin.notify("无法添加「%s」：%s" % [spec[0], land.text], true)
		return false
	var made := _make(spec)
	var node: Node3D = made.node
	var root := EditorInterface.get_edited_scene_root()
	node.name = spec[3]
	var action := "添加%s「%s」" % [spec[0], spec[3]]
	if land.parent == null:
		ops.add(_host(), spec[2], node, spec[3], ops.at_plan(land.at), made.beats, action)
	else:
		var ur: EditorUndoRedoManager = plugin.get_undo_redo()
		ur.create_action(action, UndoRedo.MERGE_DISABLE, root)
		node.position = Vector3(1, 0, 0)
		ur.add_do_method(land.parent, "add_child", node, true)
		ur.add_undo_method(land.parent, "remove_child", node)
		ur.add_do_method(node, "set_owner", root)
		ur.add_do_reference(node)
		for b in made.beats:
			var beat: Node3D = b[0]
			beat.name = b[1]
			beat.position = b[2]
			ur.add_do_method(node, "add_child", beat, true)
			ur.add_do_method(beat, "set_owner", root)
			ur.add_do_reference(beat)
			ur.add_undo_method(node, "remove_child", beat)
		ur.commit_action()
	var sel := EditorInterface.get_selection()
	sel.clear()
	sel.add_node(node)
	return true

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

func _build_routes(page: Control) -> void:
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.theme_type_variation = "HintLabel"
	hint.text = "⚠ = 失误前摇；红色 = 不足 3.0 s"
	page.add_child(hint)
	route_empty = Label.new()
	route_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	route_empty.theme_type_variation = "HintLabel"
	route_empty.text = "还没有角色路线：到「添加」页加一条。"
	page.add_child(route_empty)
	route_tree = Tree.new()
	route_tree.columns = 3
	route_tree.column_titles_visible = true
	route_tree.hide_root = true
	route_tree.select_mode = Tree.SELECT_ROW
	route_tree.custom_minimum_size = Vector2(0, _px(120))
	route_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	route_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for c in 3:
		route_tree.set_column_title(c, ["拍", "名字 · 动作", "失误前摇"][c])
		route_tree.set_column_expand(c, c == 1)
		route_tree.set_column_clip_content(c, true)
		route_tree.set_column_custom_minimum_width(c, _px([24, 60, 62][c]))
	route_tree.item_selected.connect(_on_route_item)
	page.add_child(route_tree)
	var bar := HBoxContainer.new()
	page.add_child(bar)
	_route_buttons.clear()
	for spec in [["上移", "把选中的节拍在路线里提前一位（Ctrl+Z 撤销）", func(): _move_beat(-1)],
			["下移", "把选中的节拍在路线里推后一位（Ctrl+Z 撤销）", func(): _move_beat(1)],
			["删除", "删除选中的节拍或整条路线（Ctrl+Z 撤销）", _delete_route_node],
			["后插", "在选中节拍与下一节拍的中点插入新节拍；选中路线则接在末尾", _insert_beat]]:
		var b := Button.new()
		b.text = spec[0]
		b.clip_text = true
		b.tooltip_text = spec[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(spec[2])
		bar.add_child(b)
		_route_buttons.append(b)
	_update_route_buttons()

## 上移 / 下移 need a beat; 删除 / 后插 need a route or a beat. Nothing selected = all greyed.
func _update_route_buttons() -> void:
	if _route_buttons.size() < 4:
		return
	var node := _route_node()
	var beat: bool = node != null and node.has_method("manifest_entry")
	var any: bool = node != null
	var on := [beat, beat, any, any]
	for i in 4:
		_route_buttons[i].disabled = not on[i]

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
	route_tree.visible = not rows.is_empty()
	var tree_root := route_tree.create_item()
	for row in rows:
		var r: Node = row.route
		var ri := route_tree.create_item(tree_root)
		ri.set_metadata(0, r)
		ri.set_text(0, "%s · %d 拍" % [r.actor_name if r.actor_name != "" else r.name, row.beats.size()])
		ri.set_tooltip_text(0, "%s（%s） · %s" % [r.actor_name, r.actor_id, r.role])
		ri.set_expand_right(0, true)
		ri.set_custom_color(0, Color(1.0, 0.7, 0.28))
		for b in row.beats:
			var bi := route_tree.create_item(ri)
			bi.set_metadata(0, b.node)
			bi.set_text(0, str(b.index + 1))
			bi.set_text(1, b.name + (" · " + b.action if b.action != "" else ""))
			var rule := "—"
			if b.mistake:
				rule = "⚠ %.1f s" % b.foreshadow
			elif b.rule_tag != "":
				rule = b.rule_tag
			bi.set_text(2, rule)
			var tip := "第 %d 拍「%s」：%s，停留 %.1f s%s" % [b.index + 1, b.name, b.action if b.action != "" else "（未填动作）", b.hold,
				"
规则 %s%s" % [b.rule_tag if b.rule_tag != "" else "未填", "，失误前摇 %.1f s" % b.foreshadow if b.mistake else ""] if (b.mistake or b.rule_tag != "") else ""]
			if b.short:
				tip = "AI 前摇必须 ≥ 3.0 s（项目硬规则）：当前 %.1f s，在检视器里调大 foreshadow_sec。\n" % b.foreshadow + tip
			for c in 3:
				bi.set_tooltip_text(c, tip)
				if b.short:
					bi.set_custom_color(c, ROUTE_ALERT)
	_sync_route_selection()

func _tree_find(item: TreeItem, node) -> TreeItem:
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
	_update_route_buttons()

func _on_route_item() -> void:
	_update_route_buttons()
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
		plugin.notify("先在「路线」页的列表里点选一个节拍（不是路线行），再移动。", true)
		return
	var route := node.get_parent()
	var beats: Array = route.beats()
	var j := beats.find(node) + dir
	if j < 0 or j >= beats.size():
		plugin.notify("「%s」已经是路线里%s节拍了。" % [node.name, "第一个" if dir < 0 else "最后一个"], true)
		return
	var ur := _route_undo("%s%s" % ["上移" if dir < 0 else "下移", ops.describe([node])])
	ur.add_do_method(route, "move_child", node, beats[j].get_index())
	ur.add_undo_method(route, "move_child", node, node.get_index())
	ur.commit_action()

func _delete_route_node() -> void:
	var node := _route_node()
	if node == null:
		plugin.notify("先在「路线」页的列表里点选要删除的节拍或路线。", true)
		return
	ops.delete([node])

func _insert_beat() -> void:
	var node := _route_node()
	if node == null:
		plugin.notify("先在「路线」页的列表里点选一个节拍（插在它后面）或一条路线（接在末尾）。", true)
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
	var ur := _route_undo("在%s%s插入路拍" % [ops.describe([node]), "末尾" if node == route else "后"])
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
	_show_probe_text()

## The reading is the point of probing, but it sits under the controls: bring it into view.
func _show_probe_text() -> void:
	if probe_label == null or not is_instance_valid(probe_label):
		return
	var scroll := probe_label.get_parent().get_parent() as ScrollContainer
	if scroll != null and _page == PAGE_VIEW:
		await get_tree().process_frame
		await get_tree().process_frame
		scroll.scroll_vertical = 100000

func _probe_selection() -> void:
	var sel := EditorInterface.get_selection().get_selected_nodes()
	var s := structure()
	if sel.is_empty() or not (sel[0] is Node3D):
		plugin.notify("没有可取位置的节点：先在场景树或视口里选中一个 3D 节点，再点「取选中节点的位置」。", true)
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
	if channel_name == "g_eff":
		t = clampf(absf(v - 9.80665) / 2.5, 0.0, 1.0)
	elif channel_name == "time_rate":
		t = clampf(absf(v - 1.0) / 0.5, 0.0, 1.0)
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
		_sync_ui()
		_landing_left -= dt
		if _landing_left <= 0.0 and _page == PAGE_ADD:
			_landing_left = 0.3
			_update_landing()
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
		clock_label.text = sys.clock_text()
		clock_detail.text = "距整点 %.0f s" % sys.seconds_to_chime()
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
	if is_instance_valid(_slice) and _slice.get_parent() != sys:
		_clear_slice()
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
		var ix := clampi(roundi((r.position.x - b.position.x) / step), 0, w - 1)
		var iy := clampi(roundi((r.position.y - b.position.y) / step), 0, h - 1)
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
