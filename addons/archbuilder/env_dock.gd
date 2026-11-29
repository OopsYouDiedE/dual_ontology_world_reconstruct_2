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

func setup(p: EditorPlugin, o) -> void:
	plugin = p
	ops = o
	dock = _build()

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
	trow.add_child(_check("播放", func(on):
		var sys := system()
		if sys: sys.editor_play = on))
	var chime := Button.new()
	chime.text = "预演整点重排"
	chime.toggle_mode = true
	chime.tooltip_text = "锚定区里 shuffle_nodes 按种子换位（松开复原，不会保存）"
	chime.toggled.connect(_preview_chime)
	trow.add_child(chime)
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
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_add.bind(spec))
		grid.add_child(b)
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
	clock_label.text = "%s  ·  距整点 %.0f s  ·  日照 %.2f" % [sys.clock_text(), sys.seconds_to_chime(), sys.daylight()]
	_dirty()
	_reprobe()

func _preview_chime(on: bool) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return
	for z in root.find_children("*", "Node3D", true, false):
		if "preview_chime" in z:
			z.preview_chime = on

func _add(spec: Array) -> void:
	var s := structure()
	var root := EditorInterface.get_edited_scene_root()
	var host: Node3D = s if s != null else root as Node3D
	if host == null:
		push_warning("先打开一个关卡场景。")
		return
	var node: Node3D = load(spec[1]).new()
	var at := Vector2(8, 8)
	var sel := EditorInterface.get_selection().get_selected_nodes()
	if spec[3] == "Beat" and not sel.is_empty() and sel[0].has_method("route_manifest"):
		_add_child_undoable(sel[0], node, "Beat")
		return
	if spec[2] == "instrument" and not sel.is_empty() and sel[0] is Node3D and spec[3] in ["Latch", "Lantern"]:
		_add_child_undoable(sel[0], node, spec[3])
		return
	if not sel.is_empty() and sel[0] is Node3D and host.is_ancestor_of(sel[0]):
		var o: Vector3 = host.global_transform.affine_inverse() * (sel[0] as Node3D).global_position
		at = Vector2(o.x, o.z) + Vector2(1, 1)
	var made: Node3D = ops.add(host, spec[2], node, spec[3], ops.at_plan(at))
	if spec[3] == "Route":
		for i in 2:
			_add_child_undoable(made, load("res://world/actors/ActorBeat3D.gd").new(), "Beat%d" % (i + 1), Vector3(i * 3.0, 0, 0))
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

# ── probe ─────────────────────────────────────────────────────────────────────

func probe_plan(p: Vector2) -> void:
	probe_point = p
	_reprobe()

func _probe_selection() -> void:
	var sel := EditorInterface.get_selection().get_selected_nodes()
	var s := structure()
	if sel.is_empty() or not (sel[0] is Node3D):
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
	_cells_left -= dt
	var sys := system()
	if sys != null and sys.editor_play and time_slider != null:
		time_slider.set_value_no_signal(sys.elapsed)
		clock_label.text = "%s  ·  距整点 %.0f s" % [sys.clock_text(), sys.seconds_to_chime()]
		if _cells_left <= 0.0 and overlay_2d and plugin.plan != null:
			plugin.plan.redraw()
	if slice_3d and _cells_left <= 0.0:
		_rebuild_cells()
		_cells_left = 0.5
		_update_slice()
	elif not slice_3d and is_instance_valid(_slice):
		_slice.queue_free()
		_arrows.queue_free()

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
