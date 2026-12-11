@tool
extends Node
## The 「剧情」 dock: the story debugger. It reads the ONE story script
## (gameplay/screenplay/AcademyStoryScript.gd) through the same StoryEngine the game runs, so the
## list it shows is exactly what would play:
##   - pick the loaded scene, scrub the scene clock (or play it), set every object variable;
##   - the cue list shows every cue of the script with its status under that state —
##     ● 可触发  ✓ 已播  ✗ 被挡下（第一条不满足的条件）  — 他场景 — filtered by status, trigger
##     kind and text;
##   - the detail tab shows a cue's source block and each WHEN term ✓/✗; simulate its trigger
##     (the engine picks, so priorities and silent cues show up), force it, or mark it unplayed;
##   - 跟随游戏: while the game runs from the editor, the dock mirrors the game's live story
##     state, and edits / plays are sent into the game instead (EngineDebugger link).

const ScriptPath := ""
const Compiler := preload("res://framework/story/StoryDslCompiler.gd")
const EngineScript := preload("res://framework/story/StoryEngine.gd")
const StateScript := preload("res://framework/story/StoryState.gd")
const Term := preload("res://framework/story/StoryTerm.gd")

const SHOW := ["可触发", "全部", "已播", "被挡下", "他场景"]
const SHOW_STATUS := ["ready", "", "fired", "blocked", "scene"]
const KINDS := ["全部触发", "tick", "event", "gaze", "interact", "enter", "choice", "after"]
const STATUS_TEXT := {"ready": "● 可触发", "fired": "✓ 已播", "blocked": "✗ 挡下", "scene": "— 他场景"}
const STATUS_COLOR := {"ready": Color("7fd18b"), "fired": Color("8d95a3"), "blocked": Color("ef8f6b"), "scene": Color("5d6470")}
const CLOCK_SPAN := 45.0

var plugin: EditorPlugin
var bridge
var root: Control
var engine: StoryEngine
var selected := ""
var follow := false
var playing := false

var _scene_menu: OptionButton
var _errors: Label
var _clock_slider: HSlider
var _clock_label: Label
var _play_btn: Button
var _follow_btn: CheckButton
var _live_badge: Label
var _show_menu: OptionButton
var _show_pills: Array[Button] = []
var _kind_menu: OptionButton
var _search: LineEdit
var _tree: Tree
var _count: Label
var _tabs: TabContainer
var _split: SplitContainer
var _vars_box: VBoxContainer
var _detail: RichTextLabel
var _output: RichTextLabel
var _var_widgets := {}
var _syncing := false
var _dirty := true
var _live_recent: Array = []

func setup(p: EditorPlugin = null) -> void:
	plugin = p
	root = _build()
	recompile()

func set_dock_layout(layout: int) -> void:
	if is_instance_valid(_split):
		_split.vertical = (layout == EditorDock.DOCK_LAYOUT_VERTICAL)

func _px(v: float) -> int:
	return roundi(v * (EditorInterface.get_editor_scale() if Engine.is_editor_hint() and plugin != null else 1.0))

# ── model ─────────────────────────────────────────────────────────────────────

## Re-read the story script from disk (picks up edits without restarting the editor).
func recompile() -> void:
	var scr: GDScript = null
	if ScriptPath != "" and ResourceLoader.exists(ScriptPath):
		scr = load(ScriptPath) if not Engine.is_editor_hint() else ResourceLoader.load(ScriptPath, "", ResourceLoader.CACHE_MODE_REPLACE)
	var source := str(scr.get_script_constant_map().get("SCRIPT", "")) if scr != null else ""
	var prev_scene := engine.state.scene if engine != null else ""
	var prev: Dictionary = engine.state.to_dict() if engine != null else {}
	engine = EngineScript.new()
	engine.book = Compiler.compile(source)
	engine.state = StateScript.new(engine.book)
	engine.state.reset_vars()
	engine.posted.connect(_on_posted)
	engine.changed.connect(func(): _dirty = true)
	_errors.text = "编译错误：\n" + "\n".join(engine.book.errors) if not engine.book.ok() else ""
	_errors.visible = not engine.book.ok()
	_scene_menu.clear()
	for id in engine.book.scenes:
		_scene_menu.add_item("%s (%s)" % [engine.book.scenes[id].zh, id])
		_scene_menu.set_item_metadata(_scene_menu.item_count - 1, id)
	var scene: String = prev_scene if engine.book.scenes.has(prev_scene) else (str(engine.book.scenes.keys()[0]) if not engine.book.scenes.is_empty() else "")
	load_scene(scene)
	if not prev.is_empty() and prev.get("scene", "") == scene:
		engine.state.from_dict(prev)
	_build_vars()
	_dirty = true
	_refresh()

func load_scene(scene_id: String) -> void:
	engine.load_scene(scene_id, true)
	engine.fire("event", "scene_loaded")
	for i in _scene_menu.item_count:
		if _scene_menu.get_item_metadata(i) == scene_id:
			_scene_menu.select(i)
	var start := float(engine.book.scenes.get(scene_id, {}).get("start", 0.0))
	_syncing = true
	_clock_slider.min_value = start
	_clock_slider.max_value = start + CLOCK_SPAN
	_clock_slider.value = start
	_syncing = false
	_output.clear()
	_dirty = true

## Rows shown under the current filters (uses Godot 4.8 FuzzySearch when a query is typed).
func visible_rows() -> Array:
	var want: String = SHOW_STATUS[_show_menu.selected]
	var kind: String = "" if _kind_menu.selected <= 0 else KINDS[_kind_menu.selected]
	var needle := _search.text.strip_edges()
	var filtered: Array = []
	for r in engine.rows():
		if want != "" and r.status != want:
			continue
		if kind != "" and not _on_has_kind(str(r.on), kind):
			continue
		filtered.append(r)
	if needle == "" or filtered.is_empty():
		return filtered
	var fuzzy := FuzzySearch.new()
	fuzzy.case_sensitive = false
	var targets := PackedStringArray()
	for r in filtered:
		targets.append("%s %s %s %s" % [str(r.id), str(r.text_zh), str(r.text_en), str(r.on)])
	var matches := fuzzy.search_all(needle, targets)
	var out: Array = []
	for m in matches:
		out.append(filtered[m.original_index])
	return out

static func _on_has_kind(on: String, kind: String) -> bool:
	for alt in on.split("|"):
		if alt.strip_edges().get_slice(" ", 0) == kind:
			return true
	return false

## Fire the selected cue's first trigger the way the game would (the engine picks the cue).
func simulate(cue_id: String) -> Array:
	var c: StoryCue = engine.book.cue(cue_id)
	if c == null or c.on.is_empty():
		return []
	var t := c.on[0]
	var kind := t.get_slice(" ", 0)
	var target := t.substr(kind.length()).strip_edges()
	if _live():
		bridge.send("sim", [kind, target, cue_id])
		return []
	match kind:
		"choice":
			return engine.choose(cue_id)
		"after":
			return engine.force(target) if not engine.state.fired.has(target) else engine.force(cue_id)
		_:
			return engine.fire(kind, target, false)

func force(cue_id: String) -> void:
	if _live():
		bridge.send("fire", [cue_id])
	else:
		engine.force(cue_id)

func unfire(cue_id: String) -> void:
	if _live():
		bridge.send("unfire", [cue_id])
	engine.unfire(cue_id)
	_dirty = true

func set_var(key: String, value) -> void:
	if _syncing:
		return
	if _live():
		bridge.send("set", [key, value])
	engine.set_var(key, value)

func set_clock(minutes: float) -> void:
	if _live():
		bridge.send("clock", [minutes])
	engine.set_clock(minutes)

func _live() -> bool:
	return follow and bridge != null and bridge.live()

## From the running game (story_debugger.gd).
func on_live_state(d: Dictionary, recent: Array) -> void:
	if not follow:
		return
	if str(d.get("scene", "")) != engine.state.scene and engine.book.scenes.has(str(d.get("scene", ""))):
		load_scene(str(d.scene))
	engine.state.from_dict(d)
	_live_recent = recent
	_dirty = true

func _on_posted(p: Dictionary) -> void:
	var who := str(p.speaker) if str(p.speaker) != "" else "（心声）"
	_output.append_text("[color=#8d95a3]%s  %s[/color]  [b]%s[/b]：%s\n" % [engine.clock_text(), p.id, who, str(p.text).replace("[", "[lb]")])

# ── per frame ─────────────────────────────────────────────────────────────────

var _play_ui_accum := 0.0

func _process(dt: float) -> void:
	if engine == null:
		return
	if playing and not _live():
		engine.tick(dt, false)
		_play_ui_accum += dt
		if _play_ui_accum >= 0.25:
			_play_ui_accum = 0.0
			_dirty = true
	if _dirty:
		_dirty = false
		_refresh()

# ── UI ────────────────────────────────────────────────────────────────────────

func _build() -> Control:
	var box := VBoxContainer.new()
	box.name = "剧情"
	box.tooltip_text = "剧情调试：全部台词出自同一份剧情脚本，按当前场景、时间与物体变量筛出此刻能播的那些。"
	box.custom_minimum_size = Vector2(0, _px(200))
	box.add_theme_constant_override("separation", _px(4))

	var top := HBoxContainer.new()
	box.add_child(top)
	_scene_menu = OptionButton.new()
	_scene_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scene_menu.clip_text = true
	_scene_menu.tooltip_text = "载入场景：时钟回到该场景的 CLOCK 起点，变量回到默认值"
	_scene_menu.item_selected.connect(func(i): load_scene(str(_scene_menu.get_item_metadata(i))); _build_vars())
	top.add_child(_scene_menu)
	top.add_child(_button("重编译", "重新读取剧情脚本（改完脚本后点一下）", recompile))
	top.add_child(_button("重置", "当前场景从头开始：变量回默认，已播清空", func(): load_scene(engine.state.scene)))
	_follow_btn = CheckButton.new()
	_follow_btn.text = "跟随游戏"
	_follow_btn.tooltip_text = "从编辑器运行游戏时，镜像游戏里的实时剧情状态；改变量、播台词都发进游戏"
	_follow_btn.toggled.connect(func(on: bool):
		follow = on
		if on and bridge != null:
			bridge.send("pull", [])
		_dirty = true)
	top.add_child(_follow_btn)
	_live_badge = Label.new()
	_live_badge.text = "○ 离线沙盒"
	_live_badge.tooltip_text = "实时状态：开启「跟随游戏」且从编辑器运行游戏时切为实时跟随，否则为本地离线沙盒推演"
	_live_badge.add_theme_color_override("font_color", Color("8d95a3"))
	top.add_child(_live_badge)

	_errors = Label.new()
	_errors.add_theme_color_override("font_color", Color("ef6b62"))
	_errors.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_errors.visible = false
	box.add_child(_errors)

	var clock := HBoxContainer.new()
	box.add_child(clock)
	var cl := Label.new()
	cl.text = "时间"
	clock.add_child(cl)
	_clock_slider = HSlider.new()
	_clock_slider.step = 1.0
	_clock_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clock_slider.tooltip_text = "场景时钟（游戏里每 CLOCK 秒走一分钟）：拖到某个时刻，看那时能播的台词"
	_clock_slider.value_changed.connect(func(v: float):
		if not _syncing:
			set_clock(v))
	clock.add_child(_clock_slider)
	_clock_label = Label.new()
	_clock_label.custom_minimum_size.x = _px(48)
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var mono := EditorInterface.get_base_control().get_theme_font(&"source", &"EditorFonts") if Engine.is_editor_hint() and plugin != null else null
	if mono != null:
		_clock_label.add_theme_font_override("font", mono)
	clock.add_child(_clock_label)
	_play_btn = Button.new()
	_play_btn.text = "▶"
	_play_btn.toggle_mode = true
	_play_btn.tooltip_text = "按游戏速度走时间，并像游戏一样逐帧评估 tick / 定时台词（输出页可看）"
	_play_btn.toggled.connect(func(on: bool):
		playing = on
		_play_btn.text = "❚❚" if on else "▶")
	clock.add_child(_play_btn)

	var pills := HFlowContainer.new()
	pills.add_theme_constant_override("h_separation", _px(4))
	pills.add_theme_constant_override("v_separation", _px(3))
	box.add_child(pills)
	var pill_group := ButtonGroup.new()
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color("4a5a78")
	pill_sb.border_color = Color("b9cdf2")
	pill_sb.set_border_width_all(1)
	pill_sb.set_corner_radius_all(_px(4))
	pill_sb.content_margin_left = _px(7)
	pill_sb.content_margin_right = _px(7)
	pill_sb.content_margin_top = _px(2)
	pill_sb.content_margin_bottom = _px(2)
	_show_pills.clear()
	for i in SHOW.size():
		var pb := Button.new()
		pb.text = SHOW[i]
		pb.toggle_mode = true
		pb.button_group = pill_group
		pb.button_pressed = i == 0
		pb.add_theme_stylebox_override("pressed", pill_sb)
		pb.add_theme_stylebox_override("hover_pressed", pill_sb)
		pb.add_theme_color_override("font_pressed_color", Color.WHITE)
		pb.pressed.connect(func():
			_show_menu.select(i)
			_dirty = true)
		pills.add_child(pb)
		_show_pills.append(pb)

	var filters := HBoxContainer.new()
	box.add_child(filters)
	_show_menu = OptionButton.new()
	for s in SHOW:
		_show_menu.add_item(s)
	_show_menu.select(0)
	_show_menu.visible = false
	_show_menu.item_selected.connect(func(i):
		if i >= 0 and i < _show_pills.size():
			_show_pills[i].set_pressed_no_signal(true)
		_dirty = true)
	filters.add_child(_show_menu)
	_kind_menu = OptionButton.new()
	for k in KINDS:
		_kind_menu.add_item(k)
	_kind_menu.item_selected.connect(func(_i): _dirty = true)
	filters.add_child(_kind_menu)
	_search = LineEdit.new()
	_search.placeholder_text = "搜 id / 台词 / 触发"
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.clear_button_enabled = true
	if Engine.is_editor_hint() and plugin != null:
		_search.right_icon = EditorInterface.get_base_control().get_theme_icon(&"Search", &"EditorIcons")
	_search.text_changed.connect(func(_t): _dirty = true)
	filters.add_child(_search)

	_split = SplitContainer.new()
	_split.vertical = true
	_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_split)
	var list := VBoxContainer.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.size_flags_stretch_ratio = 1.15
	_split.add_child(list)
	_count = Label.new()
	_count.add_theme_color_override("font_color", Color("8d95a3"))
	list.add_child(_count)
	_tree = Tree.new()
	_tree.columns = 4
	_tree.hide_root = true
	_tree.column_titles_visible = true
	for i in 4:
		_tree.set_column_title(i, ["状态", "触发", "谁", "台词 / 效果"][i])
		_tree.set_column_expand(i, i == 3)
	_tree.set_column_custom_minimum_width(0, _px(88))
	_tree.set_column_custom_minimum_width(1, _px(102))
	_tree.set_column_custom_minimum_width(2, _px(42))
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.custom_minimum_size.y = _px(135)
	_tree.item_selected.connect(func():
		var it := _tree.get_selected()
		selected = str(it.get_metadata(0)) if it != null else ""
		_tabs.current_tab = 1
		_refresh_detail())
	list.add_child(_tree)

	_tabs = TabContainer.new()
	_tabs.tab_sizing = TabBar.TAB_SIZING_UNIFORM
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_stretch_ratio = 1.0
	_tabs.custom_minimum_size.y = _px(180)
	_split.add_child(_tabs)
	var vs := ScrollContainer.new()
	vs.name = "变量"
	vs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(vs)
	_vars_box = VBoxContainer.new()
	_vars_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vs.add_child(_vars_box)
	var det := VBoxContainer.new()
	det.name = "详情"
	det.add_theme_constant_override("separation", _px(4))
	_tabs.add_child(det)
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", _px(6))
	det.add_child(acts)
	var sim_btn := _button("按触发模拟", "安全模拟：用这句的第一个触发去触发引擎，按优先级挑台词（可看出被谁抢先）", func(): simulate(selected))
	sim_btn.add_theme_color_override("font_color", Color("8ce39b"))
	acts.add_child(sim_btn)
	var force_btn := _button("强制播放", "受控干预：无视 WHEN 条件直接播这句（并执行它的 DO / CALL）", func(): force(selected))
	force_btn.add_theme_color_override("font_color", Color("f2b866"))
	acts.add_child(force_btn)
	var act_spacer := Control.new()
	act_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_child(act_spacer)
	var unfire_btn := _button("设为未播", "状态回退：从已播列表去掉这句", func(): unfire(selected))
	unfire_btn.add_theme_color_override("font_color", Color("a9b2c0"))
	acts.add_child(unfire_btn)
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.selection_enabled = true
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	det.add_child(_detail)
	_output = RichTextLabel.new()
	_output.name = "输出"
	_output.bbcode_enabled = true
	_output.scroll_following = true
	_output.selection_enabled = true
	_tabs.add_child(_output)
	return box

func _button(text: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.pressed.connect(cb)
	return b

## One row per variable, grouped by object; engine-maintained ones are read-only.
func _build_vars() -> void:
	for c in _vars_box.get_children():
		c.queue_free()
	_var_widgets.clear()
	for obj in engine.book.objects:
		var keys := engine.book.vars_of(obj)
		if keys.is_empty():
			continue
		var head := Label.new()
		head.text = "%s  (%s)" % [engine.book.objects[obj].zh, obj]
		head.add_theme_color_override("font_color", Color("e0c79a"))
		_vars_box.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_vars_box.add_child(grid)
		for key in keys:
			var info: Dictionary = engine.book.vars[key]
			var name := Label.new()
			name.text = key.get_slice(".", 1)
			name.tooltip_text = "%s\n%s" % [key, info.get("zh", "")]
			name.mouse_filter = Control.MOUSE_FILTER_STOP
			name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(name)
			var w: Control
			if info.type == "bool":
				var cb := CheckBox.new()
				cb.toggled.connect(func(on: bool): set_var(key, on))
				w = cb
			else:
				var sb := SpinBox.new()
				sb.step = 0.5 if key.ends_with("_s") else 1.0
				sb.min_value = float(info.get("min", -9999.0))
				sb.max_value = float(info.get("max", 9999.0))
				sb.allow_greater = not info.has("max")
				sb.value_changed.connect(func(v: float): set_var(key, v))
				w = sb
			w.tooltip_text = name.tooltip_text
			if w is BaseButton:
				(w as BaseButton).disabled = key.begins_with("story.")
			if w is SpinBox:
				(w as SpinBox).editable = not key.begins_with("story.")
			grid.add_child(w)
			_var_widgets[key] = w

func _refresh() -> void:
	if engine == null or _tree == null:
		return
	_syncing = true
	_clock_slider.value = engine.state.clock_minutes
	_clock_label.text = engine.clock_text()
	for key in _var_widgets:
		var w: Control = _var_widgets[key]
		var v = engine.get_var(key)
		if w is CheckBox:
			(w as CheckBox).set_pressed_no_signal(bool(v))
		elif w is SpinBox:
			(w as SpinBox).set_value_no_signal(float(v))
	_syncing = false
	var rows := visible_rows()
	_tree.clear()
	var top := _tree.create_item()
	var all := engine.rows()
	var counts := {"ready": 0, "fired": 0, "blocked": 0, "scene": 0}
	for r in all:
		counts[r.status] = int(counts.get(r.status, 0)) + 1
	if _live_badge != null:
		var live_now := _live()
		_live_badge.text = "● 实时跟随" if live_now else ("◐ 等待运行" if follow else "○ 离线沙盒")
		_live_badge.add_theme_color_override("font_color", Color("7fd18b") if live_now else (Color("f2b866") if follow else Color("8d95a3")))
	for i in _show_pills.size():
		var st: String = str(SHOW_STATUS[i])
		var n: int = all.size() if st == "" else int(counts.get(st, 0))
		_show_pills[i].text = "%s %d" % [SHOW[i], n]
		_show_pills[i].set_pressed_no_signal(_show_menu.selected == i)
		_show_pills[i].modulate.a = 0.55 if (n == 0 and _show_menu.selected != i) else 1.0
	_count.text = "%s · %s · 当前显示 %d / %d 句" % [engine.state.scene, engine.clock_text(), rows.size(), all.size()]
	for r in rows:
		var it := _tree.create_item(top)
		it.set_metadata(0, r.id)
		it.set_text(0, STATUS_TEXT[r.status])
		it.set_custom_color(0, STATUS_COLOR[r.status])
		it.set_text(1, str(r.on))
		it.set_text(2, _who(str(r.by), bool(r.silent)))
		var text := str(r.text) if not r.silent else "（静默）" + _effects_text(r)
		if str(r.choice) != "":
			text = "〔%s〕 %s" % [r.choice, text]
		it.set_text(3, text)
		var tip := "%s\n%s" % [r.id, text]
		if not r.blockers.is_empty():
			tip += "\n挡下：" + "  ·  ".join(r.blockers)
		it.set_tooltip_text(3, tip)
		it.set_tooltip_text(0, tip)
		if r.id == selected:
			it.select(0)
		if r.id in _live_recent:
			it.set_custom_bg_color(3, Color(0.3, 0.45, 0.3, 0.25))
	_refresh_detail()

func _who(by: String, silent: bool) -> String:
	if silent:
		return "—"
	match by:
		"thought": return "心声"
		"player": return "主角"
	var sp_name := engine.speaker_name(by)
	return sp_name if sp_name != "" else by

func _effects_text(r: Dictionary) -> String:
	var parts := PackedStringArray()
	for e in r.effects:
		parts.append("%s %s %s" % [e.key, e.op, str(e.value)])
	for c in r.calls:
		parts.append("CALL " + c)
	return "  ".join(parts)

func _refresh_detail() -> void:
	if _detail == null:
		return
	var c: StoryCue = engine.book.cue(selected)
	if c == null:
		_detail.text = "[i]在上面的列表里选一句台词。[/i]"
		return
	var lines := PackedStringArray()
	var cd_left := engine.cooldown_remaining(c.id)
	var status := "fired" if (not c.repeat and engine.state.fired.has(c.id)) else ("scene" if c.scene != "" and c.scene != engine.state.scene else ("ready" if (c.holds(engine.state) and cd_left <= 0.0) else "blocked"))
	var tags := ""
	if c.repeat:
		tags += "   可重复"
	if c.cooldown_s > 0.0:
		tags += "   冷却 %.1fs%s" % [c.cooldown_s, ("（余 %.1fs）" % cd_left) if cd_left > 0.0 else ""]
	if c.stop_chain:
		tags += "   [STOP]"
	lines.append("[b]%s[/b]   [color=#%s]%s[/color]   场景 %s   优先级 %d · 特异度 %d%s" % [c.id, STATUS_COLOR[status].to_html(false), STATUS_TEXT[status],
		c.scene if c.scene != "" else "全场景", c.priority, c.specificity(), tags])
	lines.append("触发：" + " | ".join(c.on))
	if not c.on.is_empty():
		var t0 := c.on[0]
		var k0 := t0.get_slice(" ", 0)
		var tg0 := t0.substr(k0.length()).strip_edges()
		if k0 != "after":
			var plan := engine.plan_event(k0, tg0, false)
			var win := str(plan.get("spoken_id", ""))
			if win != "":
				lines.append("[color=#8d95a3]当前触发预演：胜出 %s%s[/color]" % [win, "" if win == c.id else "（高于本条）"])
	if c.when_all.is_empty():
		lines.append("条件：（无）")
	for t in c.when_all:
		var ok: bool = t.test(engine.state)
		lines.append("  [color=#%s]%s[/color]  %s" % [("7fd18b" if ok else "ef8f6b"), ("✓" if ok else "✗"), t.to_dsl()])
	if not c.effects.is_empty() or not c.calls.is_empty():
		lines.append("效果：" + _effects_text({"effects": c.effects, "calls": c.calls}))
	if c.note != "":
		lines.append("[color=#8d95a3]注：%s[/color]" % c.note.replace("[", "[lb]"))
	if not c.silent():
		lines.append("中：" + c.text_zh.replace("[", "[lb]"))
		lines.append("[color=#8d95a3]EN：%s[/color]" % c.text_en.replace("[", "[lb]"))
	lines.append("[code]%s[/code]" % c.source.replace("[", "[lb]"))
	_detail.text = "\n".join(lines)
