@tool
extends VBoxContainer
## Unified context-sensitive Dock Host ("上下文工具").
## Consolidates 关卡结构 / 规则 / 房间拼图 / 剧情摘要 into a single Dock tab,
## automatically switching sub-panels based on the currently selected scene node
## ("选谁弹谁") unless pinned by the user.

const ToolTheme := preload("res://world/building/ToolTheme.gd")
const META_KEY := &"academy_context_dock"

var _providers: Dictionary = {} # id -> spec dict
var _order: Array[String] = []
var _buttons: Dictionary = {} # id -> Button
var _active_id := ""
var _pinned := false
var _route_pending := false

var _switcher_row: HBoxContainer
var _pin_btn: Button
var _hint_lbl: Label
var _stack: TabContainer


func _px(v: float) -> int:
	var s := EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	return roundi(v * s)


func _init() -> void:
	name = "上下文工具"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", _px(4))

	var bar_panel := PanelContainer.new()
	bar_panel.add_theme_stylebox_override("panel", ToolTheme.box(Color("121822"), _px(4), Vector4(_px(4), _px(3), _px(4), _px(3)), 1, Color("263244")))
	add_child(bar_panel)

	var bar_vb := VBoxContainer.new()
	bar_vb.add_theme_constant_override("separation", _px(2))
	bar_panel.add_child(bar_vb)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", _px(3))
	bar_vb.add_child(top_hb)

	_switcher_row = HBoxContainer.new()
	_switcher_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_switcher_row.add_theme_constant_override("separation", _px(3))
	top_hb.add_child(_switcher_row)

	_pin_btn = Button.new()
	_pin_btn.text = "锁"
	_pin_btn.toggle_mode = true
	_pin_btn.tooltip_text = "锁定当前子面板（切换选中节点时不自动跳转）"
	_pin_btn.toggled.connect(set_pinned)
	top_hb.add_child(_pin_btn)

	_hint_lbl = Label.new()
	_hint_lbl.text = "自动联动：选中场景节点切换工具"
	_hint_lbl.clip_text = true
	_hint_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint_lbl.resize_font_to_fit = true
	_hint_lbl.add_theme_font_size_override("font_size", _px(10))
	_hint_lbl.add_theme_color_override("font_color", Color("94a3b8"))
	bar_vb.add_child(_hint_lbl)

	_stack = TabContainer.new()
	_stack.tabs_visible = false
	_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_stack)


func attach_to_editor() -> void:
	var base := EditorInterface.get_base_control()
	if is_instance_valid(base):
		base.set_meta(META_KEY, self)
	var sel := EditorInterface.get_selection()
	if is_instance_valid(sel) and not sel.selection_changed.is_connected(_schedule_route):
		sel.selection_changed.connect(_schedule_route)


func detach_from_editor() -> void:
	var sel := EditorInterface.get_selection()
	if is_instance_valid(sel) and sel.selection_changed.is_connected(_schedule_route):
		sel.selection_changed.disconnect(_schedule_route)
	var base := EditorInterface.get_base_control()
	if is_instance_valid(base) and base.has_meta(META_KEY) and base.get_meta(META_KEY) == self:
		base.remove_meta(META_KEY)


func _exit_tree() -> void:
	detach_from_editor()


static func find_host() -> Control:
	var base := EditorInterface.get_base_control()
	if is_instance_valid(base) and base.has_meta(META_KEY):
		var h = base.get_meta(META_KEY)
		if is_instance_valid(h):
			return h as Control
	return null


func register_provider(spec: Dictionary) -> void:
	var id := str(spec.get("id", ""))
	var ctrl := spec.get("control", null) as Control
	if id == "" or not is_instance_valid(ctrl):
		return
	if _providers.has(id):
		unregister_provider(id)
	if ctrl.get_parent() != null:
		ctrl.get_parent().remove_child(ctrl)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stack.add_child(ctrl)
	_providers[id] = {
		"id": id,
		"title": str(spec.get("title", id)),
		"control": ctrl,
		"priority": int(spec.get("priority", 10)),
		"matcher": spec.get("matcher", Callable()),
		"on_activate": spec.get("on_activate", Callable()),
		"scene_matcher": spec.get("scene_matcher", Callable()),
	}
	if not _order.has(id):
		_order.append(id)
	_rebuild_switcher()
	if _active_id == "":
		select_provider(id, "默认")
	else:
		_schedule_route()


func unregister_provider(id: String) -> void:
	if not _providers.has(id):
		return
	var spec: Dictionary = _providers[id]
	var ctrl := spec.get("control", null) as Control
	if is_instance_valid(ctrl) and ctrl.get_parent() == _stack:
		_stack.remove_child(ctrl)
	_providers.erase(id)
	_order.erase(id)
	_rebuild_switcher()
	if _active_id == id:
		_active_id = ""
		if not _order.is_empty():
			select_provider(_order[0], "切换")


func set_pinned(pinned: bool) -> void:
	_pinned = pinned
	if is_instance_valid(_pin_btn):
		_pin_btn.button_pressed = pinned
		_pin_btn.text = "已锁" if pinned else "锁"
	_update_hint("手动锁定" if pinned else "自动联动")


func select_provider(id: String, reason: String = "") -> void:
	if not _providers.has(id):
		return
	var spec: Dictionary = _providers[id]
	var ctrl := spec["control"] as Control
	if not is_instance_valid(ctrl) or ctrl.get_parent() != _stack:
		return
	_active_id = id
	_stack.current_tab = ctrl.get_index()
	for pid in _buttons:
		var b := _buttons[pid] as Button
		if is_instance_valid(b):
			b.set_pressed_no_signal(pid == id)
	var cb: Callable = spec.get("on_activate", Callable())
	if cb.is_valid():
		cb.call()
	var title := str(spec.get("title", id))
	_update_hint(("%s → %s" % [reason, title]) if reason != "" else title)


func on_scene_changed() -> void:
	_schedule_route()


func _schedule_route() -> void:
	if _route_pending:
		return
	_route_pending = true
	_route_now.call_deferred()


func _route_now() -> void:
	_route_pending = false
	if _pinned or _providers.is_empty():
		return
	var sel := EditorInterface.get_selection()
	var nodes: Array[Node] = sel.get_selected_nodes() if is_instance_valid(sel) else []

	# Sort providers by descending priority
	var sorted_ids := _providers.keys()
	sorted_ids.sort_custom(func(a, b): return int(_providers[a]["priority"]) > int(_providers[b]["priority"]))

	if not nodes.is_empty():
		var primary: Node = nodes[0]
		if not is_instance_valid(primary):
			return
		for pid in sorted_ids:
			var matcher: Callable = _providers[pid]["matcher"]
			if matcher.is_valid() and bool(matcher.call(primary)):
				if _active_id != pid:
					select_provider(pid, "选中 %s" % primary.name)
				else:
					var cb: Callable = _providers[pid]["on_activate"]
					if cb.is_valid():
						cb.call()
					_update_hint("选中 %s → %s" % [primary.name, str(_providers[pid]["title"])])
				return

	# Scene fallback when nothing matched
	var root := EditorInterface.get_edited_scene_root()
	if is_instance_valid(root):
		for pid in sorted_ids:
			var sm: Callable = _providers[pid]["scene_matcher"]
			if sm.is_valid() and bool(sm.call(root)):
				if _active_id != pid:
					select_provider(pid, "场景自动")
				return


func _rebuild_switcher() -> void:
	for c in _switcher_row.get_children():
		_switcher_row.remove_child(c)
		c.queue_free()
	_buttons.clear()
	var display_ids := _order.duplicate()
	display_ids.sort_custom(func(a, b):
		var pa := _display_rank(a)
		var pb := _display_rank(b)
		return pa < pb)
	for id in display_ids:
		var spec: Dictionary = _providers[id]
		var btn := Button.new()
		btn.text = str(spec["title"])
		btn.toggle_mode = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.button_pressed = (id == _active_id)
		btn.pressed.connect(func(): select_provider(id, "手动切换"))
		_switcher_row.add_child(btn)
		_buttons[id] = btn


func _display_rank(id: String) -> int:
	match id:
		"structure": return 0
		"rules": return 1
		"room_puzzle": return 2
		"story": return 3
		_: return 10


func _update_hint(msg: String) -> void:
	if is_instance_valid(_hint_lbl):
		_hint_lbl.text = msg
