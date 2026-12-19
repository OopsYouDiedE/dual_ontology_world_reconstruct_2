@tool
extends Node
## The plan of a level structure, drawn and edited inside Godot's own 2D tab.
## Godot's 2D editor shows only 2D nodes, and level structures are 3D, so this plugin part
## paints the plan over the 2D viewport (1 m = PX canvas pixels, X right, Z down) and takes
## the mouse there: Godot keeps its own wheel zoom and middle-mouse pan, we handle the rest.
## Every piece is drawn from its plan outline; drag pieces and handles with grid and
## snap-point snapping; draw walls, floors, doors, windows, columns, arches, colonnades,
## stairs, triggers, stations, movers and anchors from the tool buttons in the 2D toolbar.
## The plan is only another view of the same nodes: every edit writes the nodes' exported
## values (undoable) and the 3D view rebuilds.
##
## Mouse: left = select / drag / draw · wheel, middle drag, Space + drag = Godot zoom and pan
##        hold and drag on empty plan = box select, committed on release: left to right
##        takes pieces fully inside, right to left takes every piece the box touches;
##        Shift adds / removes · right click or Esc = cancel the drag in progress
## Keys: V W F D N C A L S T B K M O = tools · Del = delete · R / Shift+R = rotate 90°
##       Ctrl+D = duplicate · Ctrl+click = add / remove a vertex or opening
##       Esc = stop drawing · G = toggle snapping · Alt while dragging = no snapping
##       arrows = nudge one grid step (Shift ×4) · Home = frame the plan · F1 = help card
## Height slice (left panel, PgUp / PgDn): the plan is cut by a horizontal plane at the
## slice height. Only pieces whose geometry reaches that height are drawn in colour and can
## be picked, hovered or box-selected; everything else is drawn grey and ignored by the mouse.
## Feedback: hovered handles grow and name themselves, a ring marks a snap to another
## piece's snap point, selected pieces show their size, and the help card (piece_help.gd)
## explains the current tool or the selected piece.

const Ops := preload("res://addons/archbuilder/structure_ops.gd")
const Piece := preload("res://world/structure/StructurePiece3D.gd")
const Queue := preload("res://world/structure/StructureRebuildQueue.gd")
const ToolTheme := preload("res://world/building/ToolTheme.gd")
const Help := preload("res://addons/archbuilder/piece_help.gd")

## Canvas pixels per metre in the 2D tab (a 32 m lot fits the default 2D view).
const PX := 20.0
## Screen pixels the mouse must travel with the button held before a press becomes a drag.
const DRAG_PX := 4.0
## Screen pixels around an outline that still count as a hit (thin walls, route lines).
const PICK_PX := 6.0

## [id, label, key, hint, toolbar group]; groups are separated in the 2D toolbar.
const TOOLS := [
	["select", "选择", KEY_V, "点选 / 拖动构件与手柄；空白处按住拖出选框，松开才选中（Shift 加减选）", 0],
	["wall", "墙", KEY_W, "单击起点，再单击下一点连续画墙；Esc 或右键结束", 1],
	["floor", "地面", KEY_F, "拖出矩形地面；Ctrl+单击边加顶点", 1],
	["stair", "楼梯", KEY_S, "单击两点放楼梯（升高 3 m）", 1],
	["door", "门", KEY_D, "单击墙体放一扇门（0.9 × 2.1 m）", 1],
	["window", "窗", KEY_N, "单击墙体放一扇窗（1.2 m，离地 0.9 m）", 1],
	["column", "柱", KEY_C, "单击放柱", 2],
	["arch", "拱", KEY_A, "单击两点放拱", 2],
	["colonnade", "柱廊", KEY_L, "单击两点放一排柱与拱", 2],
	["trigger", "触发器", KEY_T, "拖出触发区域", 3],
	["mover", "移动体", KEY_M, "拖出移动体（门、升降台）", 3],
	["station", "站位", KEY_B, "拖出占位脚印", 3],
	["anchor", "锚点", KEY_K, "单击放锚点", 3],
	["note", "注释", KEY_O, "单击放一块注释牌", 3],
]
## Names of plan handles shown when the mouse is over them.
const HANDLE_NAMES := {&"start": "起点", &"end": "终点", &"radius": "半径", &"corner": "角点", &"move": "移动", &"size": "尺寸"}
const COLORS := {
	"floor": [Color(0.27, 0.31, 0.37, 0.9), Color(0.45, 0.52, 0.6)],
	"wall": [Color(0.82, 0.84, 0.88), Color(0.95, 0.96, 0.98)],
	"column": [Color(0.78, 0.7, 0.56), Color(0.95, 0.86, 0.68)],
	"arch": [Color(0.55, 0.68, 0.82, 0.55), Color(0.7, 0.82, 0.95)],
	"stair": [Color(0.55, 0.47, 0.33, 0.85), Color(0.82, 0.7, 0.5)],
	"trigger": [Color(0.3, 0.95, 0.55, 0.14), Color(0.35, 0.95, 0.6)],
	"station": [Color(1.0, 0.55, 0.2, 0.18), Color(1.0, 0.62, 0.3)],
	"mover": [Color(0.7, 0.45, 1.0, 0.18), Color(0.78, 0.6, 1.0)],
	"note": [Color(0.93, 0.9, 0.82, 0.9), Color(1.0, 0.7, 0.28)],
	"demo": [Color(1.0, 0.86, 0.55, 0.5), Color(1.0, 0.86, 0.55)],
	"sample": [Color(0.75, 0.6, 0.95, 0.35), Color(0.75, 0.6, 0.95)],
	"assembly": [Color(0, 0, 0, 0), Color(0.55, 0.85, 0.95)],
	"piece": [Color(0.5, 0.56, 0.66, 0.35), Color(0.62, 0.68, 0.78)],
	"tea_piece": [Color(0.95, 0.72, 0.32, 0.45), Color(1.0, 0.82, 0.45)],
	"hillside_piece": [Color(0.42, 0.74, 0.48, 0.42), Color(0.56, 0.88, 0.62)],
	"period_piece": [Color(0.76, 0.52, 0.38, 0.45), Color(0.9, 0.68, 0.5)],
	"envelope_piece": [Color(0.52, 0.76, 0.88, 0.3), Color(0.68, 0.88, 0.96)],
	"workshop_piece": [Color(0.84, 0.58, 0.36, 0.45), Color(0.96, 0.74, 0.48)],
	"generic": [Color(0.6, 0.6, 0.6, 0.12), Color(0.6, 0.6, 0.6)],
	"env": [Color(1.0, 0.6, 0.3, 0.09), Color(1.0, 0.65, 0.35)],
	"route": [Color(0, 0, 0, 0), Color(0.37, 0.78, 0.91)],
	"beat": [Color(0.37, 0.78, 0.91, 0.8), Color(0.6, 0.9, 1.0)],
}
const DRAW_ORDER := ["floor", "generic", "env", "piece", "envelope_piece", "hillside_piece", "period_piece", "workshop_piece", "tea_piece", "station", "stair", "assembly", "arch", "wall", "column", "mover", "trigger", "route", "beat", "sample", "note", "demo"]
const ACCENT := Color(1.0, 0.7, 0.28)
const BACKDROP := Color(0.115, 0.125, 0.145)

var plugin: EditorPlugin
var ops
var structure: Node3D
var toolbar: HBoxContainer
var grid_menu: OptionButton
var snap_box: CheckBox
var help_button: Button
## The help card in the plan's top-left corner (F1 / the "帮助" button).
var show_help := false
var hover_handle := {}
## Plan point the cursor snapped to on another piece (drawn as a ring), else null.
var snapped_to = null
var tool_buttons := {}
var tool := "select"
var snap := true
var items: Array = []          # {node, kind, outline, area, handles, label}
var selected: Array = []
var hover: Object = null
var cursor := Vector2.ZERO     # plan space
var drag := {}
var chain = null               # wall / arch start point while drawing
var canvas: Control            # the 2D viewport overlay while drawing
var xform := Transform2D()     # plan metres -> overlay pixels
var zoom := PX                 # overlay pixels per metre
## True while Godot's 2D tab is the main screen (set by the plugin).
var in_2d := false
var hold_2d_until := 0
## Footprint of a piece chosen in a dock but not added yet (plan space), with its name.
var ghost := PackedVector2Array()
var ghost_label := ""
var _dirty := true
var _last_rebuilds := -1
var _refresh_clock := 0.0
## Height slice: only pieces whose vertical extent (structure space) contains slice_h are
## live; the rest are drawn grey and the mouse ignores them.
const SLICE_STEP := 0.25
const GREY := [Color(0.5, 0.52, 0.56, 0.05), Color(0.5, 0.52, 0.56, 0.32)]
const FX_HOLDER := &"_LightEffects"
const NO_PICK := &"_editor_no_pick"
var slice_on := true
var slice_h := 1.2
var slice_panel: VBoxContainer
var slice_check: CheckBox
var slice_slider: VSlider
var slice_spin: SpinBox
var _y_cache := {}  # node instance id -> Vector2(lowest, highest) in structure space
var _snap_cache := PackedVector2Array()
var _snap_cache_valid := false

func setup(p: EditorPlugin, o) -> void:
	plugin = p
	ops = o
	toolbar = _build_toolbar()
	toolbar.visible = false
	slice_panel = _build_slice_panel()
	slice_panel.visible = false
	EditorInterface.get_selection().selection_changed.connect(_from_editor_selection)

func _exit_tree() -> void:
	var sel := EditorInterface.get_selection()
	if sel.selection_changed.is_connected(_from_editor_selection):
		sel.selection_changed.disconnect(_from_editor_selection)

func _build_toolbar() -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 2)
	bar.add_child(VSeparator.new())
	var title := Label.new()
	title.text = "关卡平面"
	title.add_theme_color_override("font_color", ToolTheme.MUTED)
	bar.add_child(title)
	var group := ButtonGroup.new()
	var last_group := 0
	for t in TOOLS:
		if t[4] != last_group:
			bar.add_child(VSeparator.new())
			last_group = t[4]
		var b := Button.new()
		b.text = t[1]
		b.flat = true
		b.toggle_mode = true
		b.button_group = group
		b.tooltip_text = "%s（%s）\n%s" % [t[1], OS.get_keycode_string(t[2]), t[3]]
		b.focus_mode = Control.FOCUS_NONE
		var active_sb := ToolTheme.box(Color("4a5a78"), 4, Vector4(6, 2, 6, 2), 1, Color("b9cdf2"))
		b.add_theme_stylebox_override("pressed", active_sb)
		b.add_theme_stylebox_override("hover_pressed", active_sb)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.pressed.connect(set_tool.bind(t[0]))
		bar.add_child(b)
		tool_buttons[t[0]] = b
	tool_buttons["select"].button_pressed = true
	bar.add_child(VSeparator.new())
	grid_menu = OptionButton.new()
	grid_menu.flat = true
	grid_menu.tooltip_text = "平面网格（吸附步长）"
	for g in [0.05, 0.1, 0.25, 0.5, 1.0]:
		grid_menu.add_item("网格 %s m" % str(g))
		grid_menu.set_item_metadata(grid_menu.item_count - 1, g)
	grid_menu.select(2)
	grid_menu.focus_mode = Control.FOCUS_NONE
	grid_menu.item_selected.connect(func(i):
		if structure:
			structure.editor_grid = float(grid_menu.get_item_metadata(i))
		redraw())
	bar.add_child(grid_menu)
	snap_box = CheckBox.new()
	snap_box.text = "吸附"
	snap_box.button_pressed = true
	snap_box.focus_mode = Control.FOCUS_NONE
	snap_box.toggled.connect(func(on): snap = on; redraw())
	bar.add_child(snap_box)
	bar.add_child(VSeparator.new())
	var fit := Button.new()
	fit.text = "适配"
	fit.flat = true
	fit.focus_mode = Control.FOCUS_NONE
	fit.tooltip_text = "适配视图
让整张平面图铺满 2D 视口（Home 键：有选中时只框选中的构件）"
	fit.pressed.connect(frame_view.bind(true))
	bar.add_child(fit)
	help_button = Button.new()
	help_button.text = "帮助"
	help_button.flat = true
	help_button.toggle_mode = true
	help_button.button_pressed = show_help
	help_button.focus_mode = Control.FOCUS_NONE
	help_button.tooltip_text = "帮助卡（F1）
左上角说明当前工具的步骤，或选中构件的手柄、快捷键和常用参数"
	help_button.toggled.connect(func(on): show_help = on; redraw())
	bar.add_child(help_button)
	return bar

## Left side of the 2D viewport: slice on / off, height spin box and a tall slider.
func _build_slice_panel() -> VBoxContainer:
	var sc := EditorInterface.get_editor_scale()
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(roundi(72 * sc), 0)
	box.add_theme_constant_override("separation", roundi(4 * sc))
	var title := Label.new()
	title.text = "切片高度"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ToolTheme.MUTED)
	box.add_child(title)
	slice_check = CheckBox.new()
	slice_check.text = "切片"
	slice_check.button_pressed = slice_on
	slice_check.focus_mode = Control.FOCUS_NONE
	slice_check.tooltip_text = "按高度切片\n开：只有几何穿过切片高度的构件才高亮、可点选，其余显示为灰色\n关：所有构件都可选"
	slice_check.toggled.connect(func(on):
		slice_on = on
		slice_slider.editable = on
		slice_spin.editable = on
		_after_slice())
	box.add_child(slice_check)
	slice_spin = SpinBox.new()
	slice_spin.step = 0.05
	slice_spin.min_value = -2.0
	slice_spin.max_value = 20.0
	slice_spin.allow_greater = true
	slice_spin.allow_lesser = true
	slice_spin.suffix = "m"
	slice_spin.value = slice_h
	slice_spin.tooltip_text = "切片高度（结构空间，地面 = 0）"
	slice_spin.value_changed.connect(set_slice)
	box.add_child(slice_spin)
	var presets := GridContainer.new()
	presets.columns = 2
	presets.add_theme_constant_override("h_separation", roundi(2 * sc))
	presets.add_theme_constant_override("v_separation", roundi(2 * sc))
	for sp in [["0.1", 0.1, "地雾 / 地面层 (0.1 m)"], ["1.2", 1.2, "常规门窗剖切 (1.2 m)"], ["2.8", 2.8, "高窗 / 上层 (2.8 m)"], ["全高", -1.0, "关闭高度切片，显示全部构件"]]:
		var pb := Button.new()
		pb.text = sp[0]
		pb.flat = false
		pb.focus_mode = Control.FOCUS_NONE
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.tooltip_text = sp[2]
		var target_h: float = sp[1]
		pb.pressed.connect(func():
			if target_h < 0.0:
				slice_check.button_pressed = false
			else:
				if not slice_check.button_pressed:
					slice_check.button_pressed = true
				set_slice(target_h))
		presets.add_child(pb)
	box.add_child(presets)
	slice_slider = VSlider.new()
	slice_slider.step = 0.05
	slice_slider.min_value = -0.5
	slice_slider.max_value = 13.0
	slice_slider.value = slice_h
	slice_slider.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slice_slider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slice_slider.custom_minimum_size = Vector2(0, 260)
	slice_slider.focus_mode = Control.FOCUS_NONE
	slice_slider.tooltip_text = "拖动调整切片高度（PgUp / PgDn 每次 %s m）" % str(SLICE_STEP)
	slice_slider.value_changed.connect(set_slice)
	box.add_child(slice_slider)
	return box

func set_slice(h: float) -> void:
	if is_equal_approx(h, slice_h):
		return
	slice_h = h
	if slice_spin and not is_equal_approx(slice_spin.value, h):
		slice_spin.set_value_no_signal(h)
	if slice_slider:
		if h > slice_slider.max_value:
			slice_slider.max_value = ceilf(h)
		if h < slice_slider.min_value:
			slice_slider.min_value = floorf(h)
		if not is_equal_approx(slice_slider.value, h):
			slice_slider.set_value_no_signal(h)
	_after_slice()

func _after_slice() -> void:
	hover = null
	hover_handle = {}
	redraw()

## Is the item cut by the slice plane (always true with slicing off)?
func in_slice(it: Dictionary) -> bool:
	if not slice_on or not it.has("y"):
		return true
	var y: Vector2 = it.y
	return slice_h >= y.x - 0.02 and slice_h <= y.y + 0.02

## Fit the slider to the structure's height (lowest to highest piece).
func _fit_slice_range() -> void:
	if slice_slider == null or items.is_empty():
		return
	var lo := INF
	var hi := -INF
	for it in items:
		lo = minf(lo, it.y.x)
		hi = maxf(hi, it.y.y)
	if lo > hi or not is_finite(lo) or not is_finite(hi):
		return
	slice_slider.min_value = minf(floorf(lo), slice_h)
	slice_slider.max_value = maxf(ceilf(hi), slice_h)

func set_tool(id: String) -> void:
	cancel_drag()
	tool = id
	chain = null
	if tool_buttons.has(id):
		tool_buttons[id].set_pressed_no_signal(true)
	redraw()

func redraw() -> void:
	if plugin:
		plugin.update_overlays()

## Show where a piece about to be added will land, before it exists (empty outline = none).
func set_ghost(outline: PackedVector2Array, label := "") -> void:
	if outline == ghost and label == ghost_label:
		return
	ghost = outline
	ghost_label = label
	redraw()

func mark_dirty() -> void:
	_dirty = true

func _process(delta: float) -> void:
	if not in_2d and not _dirty:
		return
	_refresh_clock += delta
	var rebuilds := int(Queue.stats.get("rebuilds", 0))
	if rebuilds != _last_rebuilds or _refresh_clock > 0.6:
		_last_rebuilds = rebuilds
		_refresh_clock = 0.0
		_dirty = true
	if _dirty and drag.is_empty():
		_dirty = false
		if in_2d or find_structure() != structure:
			refresh()

## The 2D tab shows this plan only for scenes that contain a LevelStructure3D.
func _has_structure() -> bool:
	return is_instance_valid(structure) and structure.is_inside_tree()

func active() -> bool:
	return _has_structure()

# ── data ──────────────────────────────────────────────────────────────────────

func find_structure() -> Node3D:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return null
	for node in EditorInterface.get_selection().get_selected_nodes():
		var n: Node = node
		while n != null:
			if n is LevelStructure3D:
				return n
			n = n.get_parent()
	if root is LevelStructure3D:
		return root
	for n in root.find_children("*", "Node3D", true, true):
		if n is LevelStructure3D:
			return n
	return null

func refresh() -> void:
	var found := find_structure()
	if found != structure:
		structure = found
		if structure != null:
			var g := float(structure.editor_grid)
			for i in grid_menu.item_count:
				if is_equal_approx(float(grid_menu.get_item_metadata(i)), g):
					grid_menu.select(i)
	if toolbar:
		toolbar.visible = structure != null
	if slice_panel:
		slice_panel.visible = structure != null
	_y_cache.clear()  # rebuilt pieces may have changed height; plan drags never do
	_collect()
	_fit_slice_range()
	selected = selected.filter(func(n): return is_instance_valid(n) and n.is_inside_tree() and n != structure)
	if hover != null and (not is_instance_valid(hover) or not hover.is_inside_tree()):
		hover = null
	if not hover_handle.is_empty():
		var hh_node = hover_handle.get("node")
		if hh_node == null or not is_instance_valid(hh_node) or not hh_node.is_inside_tree():
			hover_handle = {}
	redraw()

func grid() -> float:
	var g := float(structure.editor_grid) if _has_structure() else 0.0
	return g if is_finite(g) and g > 0.0 else 0.25

func _authored(n: Node) -> bool:
	var root := EditorInterface.get_edited_scene_root()
	if root == null or not is_instance_valid(n):
		return false
	return n.owner != null and not n.has_meta(Piece.GENERATED_META) and (n.owner == root or root.is_editable_instance(n.owner) or n.owner == structure)

func _collect() -> void:
	items.clear()
	if not _has_structure():
		return
	for n in structure.find_children("*", "Node3D", true, false):
		if not _authored(n):
			continue
		var item := {"node": n, "handles": [], "label": ""}
		if n is LevelAnchor3D:
			var p: Vector2 = _plan_of(n)
			var r := 0.22
			item.kind = "anchor"
			item.outline = PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
			item.label = n.anchor_id if n.anchor_id != "" else n.role
		elif n.has_method("plan_outline") and n.has_method("plan_kind"):
			if n.scope() != structure:
				continue
			item.kind = n.plan_kind()
			item.outline = n.plan_outline()
			item.handles = n.plan_handles()
			if item.kind == "trigger":
				item.label = n.resolved_id()
			elif n.has_method("plan_label"):
				item.label = n.plan_label()
			item.open = n.has_method("plan_open_path") and n.plan_open_path()
			if n.has_method("env_color"):
				var c: Color = n.env_color()
				item.colors = [Color(c.r, c.g, c.b, 0.09), c]
		elif n is DirectionalLight3D or n is WorldEnvironment:
			continue  # lights the whole level: no place on the plan
		elif (n.get_script() != null or n is VisualInstance3D) and not _has_authored_children(n):
			item.kind = "generic"
			item.outline = _generic_outline(n)
			item.label = n.name
		else:
			continue
		item.area = absf(_area(item.outline)) if item.outline.size() >= 3 else 0.01
		item.can_fill = item.outline.size() >= 3 and not Geometry2D.triangulate_polygon(item.outline).is_empty()
		item.y = _height_of(n)
		if not COLORS.has(item.kind) and item.kind != "anchor":
			item.kind = "piece"
		items.append(item)

func _refresh_nodes(nodes: Array) -> void:
	var refreshed := {}
	for target in nodes:
		if not is_instance_valid(target):
			continue
		for it in items:
			if not is_instance_valid(it.node):
				continue
			if it.node != target and not target.is_ancestor_of(it.node):
				continue
			var id: int = it.node.get_instance_id()
			if refreshed.has(id):
				continue
			refreshed[id] = true
			var n: Node3D = it.node
			if n is LevelAnchor3D:
				var p: Vector2 = _plan_of(n)
				var r := 0.22
				it.outline = PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
			elif n.has_method("plan_outline") and n.has_method("plan_kind"):
				it.outline = n.plan_outline()
				it.handles = n.plan_handles()
			else:
				it.outline = _generic_outline(n)
			it.area = absf(_area(it.outline)) if it.outline.size() >= 3 else 0.01
			it.can_fill = it.outline.size() >= 3 and not Geometry2D.triangulate_polygon(it.outline).is_empty()
			_y_cache.erase(id)
			it.y = _height_of(n)

## Vertical extent of a node in structure space: its own and its generated geometry (not
## authored children, which are items of their own, nor lights and light effects). Nodes
## without geometry of their own (assemblies, groups) use their authored children's; markers
## (anchors, notes, routes…) reach from their origin to standing height, triggers their box.
func _height_of(n: Node3D) -> Vector2:
	var id := n.get_instance_id()
	if _y_cache.has(id):
		return _y_cache[id]
	var r := _visual_height(n, false)
	if r.x > r.y:
		r = _visual_height(n, true)
	if r.x > r.y:
		var o := Ops.relative(structure, n).origin.y
		var h := 2.2
		var sz = n.get(&"size")
		if sz is Vector3:
			h = (sz as Vector3).y
		r = Vector2(o - 0.05, o + h)
	_y_cache[id] = r
	return r

func _visual_height(n: Node3D, with_authored: bool) -> Vector2:
	var det := structure.global_transform.basis.determinant() if _has_structure() else 0.0
	if not _has_structure() or not is_finite(det) or absf(det) < 1e-6:
		return Vector2(INF, -INF)
	var inv := structure.global_transform.affine_inverse()
	var lo := INF
	var hi := -INF
	var stack: Array = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c != n and ((not with_authored and _authored(c)) or c.name == FX_HOLDER or c.has_meta(NO_PICK)):
			continue
		if c is VisualInstance3D and not (c is Light3D) and c.is_inside_tree():
			var a: AABB = (c as VisualInstance3D).get_aabb()
			if a.size != Vector3.ZERO:
				var t: Transform3D = inv * (c as Node3D).global_transform
				for k in 8:
					var y := (t * a.get_endpoint(k)).y
					lo = minf(lo, y)
					hi = maxf(hi, y)
		stack.append_array(c.get_children())
	return Vector2(lo, hi)

func _has_authored_children(n: Node) -> bool:
	for c in n.get_children():
		if c is Node3D and _authored(c):
			return true
	return false

func _plan_of(n: Node3D) -> Vector2:
	var o := Ops.relative(structure, n).origin
	return Vector2(o.x, o.z)

## Plan footprint of a non-piece node: its visual bounds (generated meshes included).
func _generic_outline(n: Node3D) -> PackedVector2Array:
	var det := structure.global_transform.basis.determinant() if _has_structure() else 0.0
	if not _has_structure() or not is_finite(det) or absf(det) < 1e-6:
		return PackedVector2Array()
	var inv := structure.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	var list: Array = [n] + n.find_children("*", "VisualInstance3D", true, false)
	for vi in list:
		if not (vi is VisualInstance3D) or not vi.is_inside_tree():
			continue
		var a: AABB = vi.get_aabb()
		if a.size == Vector3.ZERO:
			continue
		var t: Transform3D = inv * vi.global_transform
		for k in 8:
			var p: Vector3 = t * a.get_endpoint(k)
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
	if first:
		var c := _plan_of(n)
		return PackedVector2Array([c + Vector2(-0.2, -0.2), c + Vector2(0.2, -0.2), c + Vector2(0.2, 0.2), c + Vector2(-0.2, 0.2)])
	return PackedVector2Array([Vector2(box.position.x, box.position.z), Vector2(box.end.x, box.position.z), Vector2(box.end.x, box.end.z), Vector2(box.position.x, box.end.z)])

static func _area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		a += p.x * q.y - q.x * p.y
	return a * 0.5

func _item_of(node: Object) -> Dictionary:
	for it in items:
		if it.node == node:
			return it
	return {}

# ── coordinates & snapping ────────────────────────────────────────────────────

## Follow Godot's 2D view (its own zoom and pan) every time we draw or take input.
func _sync_view() -> void:
	var vp := EditorInterface.get_editor_viewport_2d()
	var canvas_xf := vp.global_canvas_transform if vp else Transform2D()
	xform = canvas_xf * Transform2D(0.0, Vector2(PX, PX), 0.0, Vector2.ZERO)
	zoom = maxf(0.01, absf(xform.get_scale().x))

func to_screen(p: Vector2) -> Vector2:
	return xform * p

func to_plan(s: Vector2) -> Vector2:
	if not s.is_finite():
		return Vector2.ZERO
	var det := xform.determinant()
	if not is_finite(det) or absf(det) < 1e-6:
		return Vector2.ZERO
	return xform.affine_inverse() * s

func snap_targets(exclude: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for it in items:
		if not is_instance_valid(it.node) or not it.node.is_inside_tree() or it.node in exclude:
			continue
		if it.node.has_method("snap_targets"):
			out.append_array(it.node.snap_targets())
		elif it.kind == "anchor":
			out.append(_plan_of(it.node))
	return out

## Snap a plan point: snap points within 10 px win, else the grid. A snap to another
## piece's snap point is remembered in `snapped_to` (drawn as a ring).
func _snap_plan(p: Vector2, exclude: Array = []) -> Vector2:
	snapped_to = null
	if not snap or Input.is_key_pressed(KEY_ALT):
		return p
	var targets := _snap_cache if _snap_cache_valid else snap_targets(exclude)
	var q := Piece.snap_point(p, grid(), targets, 10.0 / zoom)
	for t in targets:
		if t.is_equal_approx(q):
			snapped_to = q
			break
	return q

## Plan bounds in metres (for framing the 2D view).
func bounds() -> Rect2:
	var box := Rect2()
	var first := true
	for it in items:
		for p in it.outline:
			box = Rect2(p, Vector2.ZERO) if first else box.expand(p)
			first = false
	return box

func _selection_bounds() -> Rect2:
	var box := Rect2()
	var first := true
	for n in selected:
		for p in _item_of(n).get("outline", PackedVector2Array()):
			box = Rect2(p, Vector2.ZERO) if first else box.expand(p)
			first = false
	return box

## Fit the plan (or the selection) into Godot's 2D view: Home / the "适配" button.
## Godot exposes no view setter: the zoom goes through its zoom widget (as if its buttons
## were pressed), the centre through CanvasItemEditor.center_at.
func frame_view(whole := false) -> bool:
	if items.is_empty():
		return false
	var box := _selection_bounds() if not selected.is_empty() and not whole else Rect2()
	if box == Rect2():
		box = bounds()
	if box == Rect2() or not box.position.is_finite() or not box.size.is_finite():
		return false
	box = box.grow(maxf(1.0, maxf(box.size.x, box.size.y) * 0.08))
	var vp := EditorInterface.get_editor_viewport_2d()
	var cie := canvas_item_editor()
	if vp == null or cie == null:
		return false
	var view: Vector2 = (vp.get_parent() as Control).size
	if view.x < 100.0 or view.y < 100.0:
		return false  # the 2D view is not laid out yet
	var z := clampf(minf(view.x / (box.size.x * PX), view.y / (box.size.y * PX)), 0.05, 6.0)
	var widgets := cie.find_children("*", "EditorZoomWidget", true, false)
	if not widgets.is_empty():
		var zw: Node = widgets[0]
		if zw.has_method("set_zoom"):
			zw.set_zoom(z)
		zw.emit_signal("zoom_changed", z)
	# The zoom lands on the next frame; centre after it (centring first would be undone).
	await get_tree().process_frame
	cie.center_at(box.get_center() * PX)
	await get_tree().process_frame
	cie.center_at(box.get_center() * PX)
	redraw()
	return true

## Whether the plan is (mostly) inside the visible 2D view.
func plan_in_view() -> bool:
	if items.is_empty() or canvas == null:
		return true
	_sync_view()
	var b := bounds()
	var r := Rect2(to_screen(b.position), Vector2.ZERO).expand(to_screen(b.end))
	var shown := r.intersection(Rect2(Vector2.ZERO, canvas.size))
	return r.get_area() > 0.0 and shown.get_area() > r.get_area() * 0.5 and r.size.x > 120.0

## Godot's 2D editor (the CanvasItemEditor control inside the 2D main screen).
static func canvas_item_editor() -> Control:
	var found := EditorInterface.get_base_control().find_children("*", "CanvasItemEditor", true, false)
	return found[0] if not found.is_empty() else null

# ── selection ─────────────────────────────────────────────────────────────────

func _pick(s: Vector2) -> Dictionary:
	var p := to_plan(s)
	var best := {}
	var best_area := INF
	var near := {}
	var near_d := PICK_PX
	var line := {}
	var line_d := PICK_PX
	for it in items:
		if not is_instance_valid(it.node) or not it.node.is_inside_tree() or not in_slice(it):
			continue
		if it.kind == "anchor":
			if to_screen(_plan_of(it.node)).distance_to(s) < 9.0:
				return it
			continue
		var d := _outline_distance(it, s)
		if it.get("open", false):
			if d < line_d:
				line_d = d
				line = it
			continue
		if d < near_d:
			near_d = d
			near = it
		if it.outline.size() >= 3 and Geometry2D.is_point_in_polygon(p, it.outline) and it.area < best_area:
			best_area = it.area
			best = it
	if not line.is_empty():
		return line  # a line has no inside: it wins over the floor it runs across
	return best if not best.is_empty() else near

## Screen distance from s to the nearest edge of an item's outline.
func _outline_distance(it: Dictionary, s: Vector2) -> float:
	var n: int = it.outline.size()
	var best := INF
	for i in (n - 1 if it.get("open", false) else n):
		var a := to_screen(it.outline[i])
		var b := to_screen(it.outline[(i + 1) % n])
		best = minf(best, Geometry2D.get_closest_point_to_segment(s, a, b).distance_to(s))
	return best

func _pick_handle(s: Vector2) -> Dictionary:
	for node in selected:
		var it := _item_of(node)
		for h in it.get("handles", []):
			if to_screen(h.position).distance_to(s) < 8.0:
				return {"node": node, "id": h.id, "position": h.position}
	return {}

## push = false changes only the plan's own selection. A press must not touch the editor
## selection: selecting a 3D node makes Godot leave the 2D tab for a moment, the viewport
## drops the mouse and the release never arrives, so the drag would follow a free mouse.
func _select(nodes: Array, additive := false, push := true) -> void:
	if additive:
		for n in nodes:
			if n in selected:
				selected.erase(n)
			else:
				selected.append(n)
	else:
		selected = nodes.duplicate()
	if push:
		_push_selection()
	redraw()

## Nothing picked keeps the structure itself selected, so the 2D tab keeps the mouse.
func _push_selection() -> void:
	stay_in_2d()  # before touching the selection: Godot switches to 3D synchronously
	var sel := EditorInterface.get_selection()
	sel.clear()
	for n in selected:
		sel.add_node(n)
	if selected.is_empty() and structure != null:
		sel.add_node(structure)
	# No edit_node() here: it makes its node the only selected one, and the scene dock
	# already edits whatever is selected (several nodes as one MultiNodeEdit object).

## Selecting a 3D node makes Godot jump to the 3D tab; picking in the plan stays in 2D.
## (The plugin switches straight back if Godot moves to 3D within this window.)
func stay_in_2d() -> void:
	if in_2d:
		hold_2d_until = Time.get_ticks_msec() + 400

func _from_editor_selection() -> void:
	selected = EditorInterface.get_selection().get_selected_nodes().filter(func(n): return n != structure and not (n is LevelStructure3D))
	_dirty = true

# ── input (from EditorPlugin._forward_canvas_gui_input) ────────────────────────

## Returns true when the event was used (Godot's 2D editor then ignores it).
func input(event: InputEvent) -> bool:
	in_2d = true
	if not _has_structure():
		return false
	_sync_view()
	if event is InputEventMouseMotion:
		cursor = to_plan(event.position)
		var mode: String = drag.get("mode", "")
		if mode != "":
			if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
				_finish_drag(false)  # the release went to another control or window
				redraw()
				return false
			if not drag.moved and event.position.distance_to(drag.press) > DRAG_PX:
				drag.moved = true
			if not drag.moved:
				mode = "pressed"
		match mode:
			"handle":
				drag.node.set_plan_handle(drag.id, _snap_plan(cursor, [drag.node]))
				_refresh_nodes([drag.node])
			"move":
				var raw: Vector2 = drag.ref + (cursor - drag.start)
				var d: Vector2 = _snap_plan(raw, drag.nodes) - drag.ref - drag.applied
				if d != Vector2.ZERO:
					for n in drag.nodes:
						Ops.move_plan(structure, n, d)
					drag.applied += d
					_refresh_nodes(drag.nodes)
			"":
				hover = _pick(event.position).get("node")
				hover_handle = _pick_handle(event.position)
				if tool != "select":
					_snap_plan(cursor)
		redraw()
		return not drag.is_empty()
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and (chain != null or not drag.is_empty()):
			cancel_drag()
			chain = null
			redraw()
			return true
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return false  # wheel / middle / right: Godot's zoom, pan and menus
		if mb.pressed and Input.is_key_pressed(KEY_SPACE):
			return false  # Space + drag is Godot's pan
		if mb.pressed and plugin != null and plugin.get("env") != null and plugin.env.probe_mode:
			plugin.env.probe_plan(to_plan(mb.position))
			redraw()
			return true
		if mb.pressed:
			_press(mb)
		elif drag.is_empty():
			return false
		else:
			cursor = to_plan(mb.position)
			drag.shift = mb.shift_pressed
			_finish_drag(true)
		redraw()
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		return _key(event)
	return false

func _press(mb: InputEventMouseButton) -> void:
	var p := to_plan(mb.position)
	match tool:
		"select":
			var h := _pick_handle(mb.position)
			if mb.ctrl_pressed:
				_ctrl_click(mb.position, h)
				return
			if not h.is_empty():
				_begin_drag("handle", mb, {"node": h.node, "id": h.id, "before": [Ops.snapshot(h.node)]})
				return
			var it := _pick(mb.position)
			if it.is_empty():
				_begin_drag("box", mb, {"start": p})
				return
			var single = null  # clicking one piece of a multi-selection without dragging keeps only it
			if not (it.node in selected):
				_select([it.node], mb.shift_pressed, false)
			elif mb.shift_pressed:
				_select([it.node], true)
				return
			elif selected.size() > 1:
				single = it.node
			var ref := p
			if not it.handles.is_empty():
				ref = it.handles[0].position
			elif it.node is Node3D:
				ref = _plan_of(it.node)
			var move_nodes := Ops.top_level(selected)
			_begin_drag("move", mb, {"nodes": move_nodes, "start": p, "ref": ref, "applied": Vector2.ZERO,
				"before": move_nodes.map(func(n): return Ops.snapshot(n)), "single": single})
		"wall", "arch", "colonnade", "stair":
			var q := _snap_plan(p)
			if chain == null:
				chain = q
			elif q.distance_to(chain) > 0.05:
				var made: Node3D
				match tool:
					"wall": made = ops.add_wall(structure, chain, q)
					"arch": made = ops.add_arch(structure, chain, q)
					"colonnade": made = ops.add_colonnade(structure, chain, q)
					"stair": made = ops.add_stair(structure, chain, q)
				chain = q if tool == "wall" else null
				_after_create(made)
		"floor", "trigger", "station", "mover":
			_begin_drag("rect", mb, {"start": _snap_plan(p)})
		"column":
			_after_create(ops.add_column(structure, _snap_plan(p)))
		"anchor":
			_after_create(ops.add_anchor(structure, _snap_plan(p)))
		"note":
			_after_create(ops.add_note(structure, _snap_plan(p)))
		"door", "window":
			var wall := _nearest_wall(p)
			if wall == null:
				push_warning("门窗要放在墙上：单击离墙更近一些。")
				return
			var before := [Ops.snapshot(wall)]
			if tool == "door":
				wall.add_opening_at(p, 0.9, 0.0, 2.1)
			else:
				wall.add_opening_at(p, 1.2, 0.9, 2.1)
			ops.commit("在%s上开%s" % [Ops.describe([wall]), "门" if tool == "door" else "窗"], [wall], before)
			_select([wall])
			_dirty = true

func _begin_drag(mode: String, mb: InputEventMouseButton, more: Dictionary) -> void:
	drag = {"mode": mode, "press": mb.position, "moved": false, "shift": mb.shift_pressed}
	drag.merge(more)
	if mode == "handle":
		_snap_cache = snap_targets([drag.node])
		_snap_cache_valid = true
	elif mode == "move":
		_snap_cache = snap_targets(drag.nodes)
		_snap_cache_valid = true
	elif mode == "rect":
		_snap_cache = snap_targets([])
		_snap_cache_valid = true

## End the drag at the cursor. released = false when the button came up somewhere this view
## never saw: finished edits are kept as one undo step, an unfinished box or shape is dropped.
func _finish_drag(released: bool) -> void:
	var d := drag
	drag = {}
	_clear_snap_cache()
	_dirty = true
	match d.get("mode", ""):
		"handle":
			if d.moved and is_instance_valid(d.node):
				ops.commit_drag("拖动%s的%s" % [Ops.describe([d.node]), _handle_name(d.node, d.id).get_slice("（", 0)], d.node, d.before[0])
		"move":
			var nodes: Array = []
			var before: Array = []
			for i in d.nodes.size():
				if is_instance_valid(d.nodes[i]):
					nodes.append(d.nodes[i])
					before.append(d.before[i])
			if d.applied != Vector2.ZERO and not nodes.is_empty():
				ops.commit("移动%s" % Ops.describe(nodes), nodes, before)
			elif released and d.single != null and is_instance_valid(d.single):
				selected = [d.single]
			_push_selection()
		"box":
			if not released:
				return
			if not d.moved:
				if not d.shift:
					_select([])
				return
			_select(_box_hits(Rect2(d.start, Vector2.ZERO).expand(cursor), cursor.x < d.start.x), d.shift)
		"rect":
			if not released:
				return
			var a: Vector2 = d.start
			var r := Rect2(a, Vector2.ZERO).expand(_snap_plan(cursor))
			if r.size.x < 0.1 or r.size.y < 0.1:
				r = Rect2(a - Vector2.ONE, Vector2.ONE * 2.0)
			var made: Node3D
			match tool:
				"floor": made = ops.add_floor(structure, r)
				"trigger": made = ops.add_trigger(structure, r)
				"station": made = ops.add_station(structure, r)
				"mover": made = ops.add_mover(structure, r)
			_after_create(made)

## Abandon the drag in progress and put the dragged pieces back.
func cancel_drag() -> void:
	var d := drag
	drag = {}
	_clear_snap_cache()
	match d.get("mode", ""):
		"handle":
			if is_instance_valid(d.node):
				Ops.restore(d.node, d.before[0])
		"move":
			for i in d.nodes.size():
				if is_instance_valid(d.nodes[i]):
					Ops.restore(d.nodes[i], d.before[i])
			_push_selection()
		"":
			return
	_dirty = true

## Pieces a selection box takes (plan space). A box dragged left to right takes pieces that
## lie fully inside; dragged right to left (crossing) it takes every piece whose outline it
## touches, so a floor is taken only when the box reaches one of its edges.
func _box_hits(r: Rect2, crossing: bool) -> Array:
	var hits: Array = []
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var inside := r.grow(0.001)
	for it in items:
		if not is_instance_valid(it.node) or it.outline.is_empty() or not in_slice(it):
			continue
		var n: int = it.outline.size()
		var count := 0
		for q in it.outline:
			if inside.has_point(q):
				count += 1
		var hit := count == n
		if crossing and not hit:
			hit = count > 0
			for i in (n - 1 if it.get("open", false) else n):
				if hit:
					break
				for k in 4:
					if Geometry2D.segment_intersects_segment(it.outline[i], it.outline[(i + 1) % n], corners[k], corners[(k + 1) % 4]) != null:
						hit = true
						break
		if hit:
			hits.append(it.node)
	return hits

func _ctrl_click(s: Vector2, h: Dictionary) -> void:
	var node: Node3D = h.get("node")
	if node != null:
		var before := [Ops.snapshot(node)]
		if node.plan_remove_handle(h.id):
			ops.commit("删除%s的一个顶点" % Ops.describe([node]), [node], before)
	else:
		node = _pick(s).get("node")
		if node != null and node.has_method("plan_insert_handle"):
			var before := [Ops.snapshot(node)]
			if node.plan_insert_handle(_snap_plan(to_plan(s), [node])):
				ops.commit("给%s加一个顶点" % Ops.describe([node]), [node], before)
				_select([node])
	_dirty = true

func _after_create(node: Node3D) -> void:
	if node == null:
		return
	refresh()
	_select([node])

func _nearest_wall(p: Vector2) -> Node3D:
	var best: Node3D = null
	var best_d := maxf(0.5, 12.0 / zoom)
	for it in items:
		if it.kind != "wall":
			continue
		var n: Node3D = it.node
		var d := Geometry2D.get_closest_point_to_segment(p, n.to_plan(n.start_point), n.to_plan(n.end_point)).distance_to(p)
		if d < best_d:
			best_d = d
			best = n
	return best

func _key(event: InputEventKey) -> bool:
	if event.keycode == KEY_ESCAPE:
		if drag.is_empty() and chain == null and tool == "select":
			return false
		set_tool("select")
	elif not drag.is_empty():
		return true
	elif event.keycode == KEY_DELETE:
		if selected.is_empty():
			return false
		ops.delete(selected.duplicate())
		_select([])
	elif event.keycode == KEY_D and event.ctrl_pressed:
		if selected.is_empty():
			return false
		var copies: Array = ops.duplicate(structure, selected.duplicate(), Vector2(grid() * 4.0, grid() * 4.0))
		refresh()
		_select(copies)
	elif event.keycode == KEY_R and not event.ctrl_pressed:
		_rotate(-PI * 0.5 if event.shift_pressed else PI * 0.5)
	elif event.keycode == KEY_G and not event.ctrl_pressed:
		snap_box.button_pressed = not snap_box.button_pressed
	elif event.keycode == KEY_F1:
		help_button.button_pressed = not help_button.button_pressed
	elif event.keycode == KEY_HOME:
		frame_view()
	elif event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		if not slice_on:
			slice_check.button_pressed = true
		set_slice(snappedf(slice_h, SLICE_STEP) + (SLICE_STEP if event.keycode == KEY_PAGEUP else -SLICE_STEP))
	elif event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN] and not event.ctrl_pressed:
		if selected.is_empty():
			return false
		nudge({KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}[event.keycode] * grid() * (4.0 if event.shift_pressed else 1.0))
	else:
		for t in TOOLS:
			if event.keycode == t[2] and not event.ctrl_pressed and not event.alt_pressed:
				set_tool(t[0])
				return true
		return false
	_dirty = true
	redraw()
	return true

## Move the selection by a plan offset (arrow keys), one undo step.
func nudge(d: Vector2) -> void:
	var targets := Ops.top_level(selected)
	if targets.is_empty():
		return
	var before: Array = targets.map(func(n): return Ops.snapshot(n))
	for n in targets:
		Ops.move_plan(structure, n, d)
	ops.commit("微移%s" % Ops.describe(targets), targets, before)

func _rotate(angle: float) -> void:
	var targets := Ops.top_level(selected)
	if targets.is_empty():
		return
	var box := Rect2()
	var first := true
	for n in targets:
		for p in _item_of(n).get("outline", PackedVector2Array([_plan_of(n)])):
			box = Rect2(p, Vector2.ZERO) if first else box.expand(p)
			first = false
	var centre := box.get_center().snappedf(grid()) if snap else box.get_center()
	var before: Array = targets.map(func(n): return Ops.snapshot(n))
	for n in targets:
		Ops.rotate_plan(structure, n, centre, angle)
	ops.commit("%s%s90°" % ["旋转" if angle > 0.0 else "反向旋转", Ops.describe(targets)], targets, before)

# ── drawing (from EditorPlugin._forward_canvas_force_draw_over_viewport) ───────

func draw(overlay: Control) -> void:
	in_2d = true
	if not _has_structure():
		return
	canvas = overlay
	_sync_view()
	_draw_grid()
	if plugin != null and plugin.get("env") != null:
		plugin.env.draw_plan(self)
	var by_kind := {}
	var grey := {}
	for it in items:
		(by_kind if in_slice(it) else grey).get_or_add(it.kind, []).append(it)
	for kind in DRAW_ORDER:  # outside the slice first, underneath
		for it in grey.get(kind, []):
			_draw_item(it, true)
	for it in grey.get("anchor", []):
		_draw_anchor(it, true)
	for kind in DRAW_ORDER:
		for it in by_kind.get(kind, []):
			_draw_item(it)
	for kind in by_kind:
		if kind not in DRAW_ORDER and kind != "anchor":
			for it in by_kind[kind]:
				_draw_item(it)
	for it in by_kind.get("anchor", []):
		_draw_anchor(it)
	_draw_ghost()
	for n in selected:
		var it := _item_of(n)
		if it.is_empty():
			continue
		if it.outline.size() >= 2:
			_poly_line(it.outline, ACCENT, 2.0)
		_draw_dimensions(it)
		for h in it.handles:
			var s := to_screen(h.position)
			var hot: bool = (hover_handle.get("node") == n and hover_handle.get("id") == h.id) or (drag.get("mode") == "handle" and drag.node == n and drag.id == h.id)
			var r := 7.0 if hot else 5.0
			canvas.draw_rect(Rect2(s - Vector2(r, r), Vector2(r, r) * 2.0), Color(0.1, 0.1, 0.12))
			canvas.draw_rect(Rect2(s - Vector2(r - 1, r - 1), Vector2(r - 1, r - 1) * 2.0), Color.WHITE if hot else ACCENT)
			if hot:
				_tag(s + Vector2(10, -10), _handle_name(n, h.id))
	if hover != null and is_instance_valid(hover) and not (hover in selected):
		var it := _item_of(hover)
		if not it.is_empty() and it.outline.size() >= 2:
			_poly_line(it.outline, Color(1, 1, 1, 0.55), 1.0)
	_draw_previews()
	if snapped_to != null and (tool != "select" or not drag.is_empty()):
		canvas.draw_arc(to_screen(snapped_to), 9.0, 0, TAU, 24, Color(0.45, 0.95, 1.0), 2.0)
	if show_help:
		_draw_help()
	_draw_status()

func _draw_grid() -> void:
	var g := grid()
	var lo := to_plan(Vector2.ZERO)
	var hi := to_plan(canvas.size)
	if not lo.is_finite() or not hi.is_finite():
		return
	for spec in [[g, Color(1, 1, 1, 0.035)], [1.0, Color(1, 1, 1, 0.07)], [5.0, Color(1, 1, 1, 0.13)]]:
		var step: float = spec[0]
		if not is_finite(step) or step <= 0.0 or step * zoom < 6.0:
			continue
		var x := floorf(lo.x / step) * step
		while x <= hi.x:
			var sx := to_screen(Vector2(x, 0)).x
			canvas.draw_line(Vector2(sx, 0), Vector2(sx, canvas.size.y), spec[1])
			x += step
		var y := floorf(lo.y / step) * step
		while y <= hi.y:
			var sy := to_screen(Vector2(0, y)).y
			canvas.draw_line(Vector2(0, sy), Vector2(canvas.size.x, sy), spec[1])
			y += step

## grey = outside the height slice: flat grey outline, no labels or details.
func _draw_item(it: Dictionary, grey := false) -> void:
	var col: Array = GREY if grey else it.get("colors", COLORS.get(it.kind, COLORS.piece))
	var pts := PackedVector2Array()
	for p in it.outline:
		pts.append(to_screen(p))
	if it.get("open", false) and pts.size() >= 2:
		canvas.draw_polyline(pts, col[1], 2.0)
		for q in pts:
			canvas.draw_circle(q, 3.0, col[1])
	elif pts.size() >= 3:
		if col[0].a > 0.0 and bool(it.get("can_fill", false)):
			canvas.draw_colored_polygon(pts, col[0])
		if it.kind in ["trigger", "mover", "assembly", "env", "envelope_piece"]:
			_dashed(pts, col[1])
		else:
			_poly_line_screen(pts, col[1].darkened(0.25), 1.0)
	elif pts.size() == 2:
		canvas.draw_line(pts[0], pts[1], col[1], 2.0)
	if grey or not is_instance_valid(it.node) or not it.node.is_inside_tree():
		return
	match it.kind:
		"wall": _draw_openings(it.node)
		"stair": _draw_steps(it.node)
		"mover":
			var open := PackedVector2Array()
			for p in it.node.plan_open_outline():
				open.append(to_screen(p))
			_dashed(open, Color(0.78, 0.6, 1.0, 0.6))
	if it.label != "" and zoom > 10.0 and pts.size() > 0:
		var centre := Vector2.ZERO
		for p in pts:
			centre += p
		centre /= float(pts.size())
		canvas.draw_string(canvas.get_theme_default_font(), centre + Vector2(-20, 4), str(it.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.12, 0.1, 0.08) if it.kind == "note" else Color(1, 1, 1, 0.75))

func _draw_openings(wall: Node3D) -> void:
	var a: Vector2 = wall.to_plan(wall.start_point)
	var b: Vector2 = wall.to_plan(wall.end_point)
	if a.distance_squared_to(b) < 1e-8:
		return
	var dir := (b - a).normalized()
	var side := dir.orthogonal() * float(wall.wall_thickness) * 0.5
	for op: Dictionary in wall.openings:
		var p0 := a + dir * float(op.get("from", 0))
		var p1 := a + dir * float(op.get("to", 0))
		canvas.draw_colored_polygon(PackedVector2Array([to_screen(p0 + side), to_screen(p1 + side), to_screen(p1 - side), to_screen(p0 - side)]), BACKDROP)
		if float(op.get("bottom", 0)) <= 0.01:
			var r := p0.distance_to(p1) * zoom
			var hinge := to_screen(p0)
			var swing_vec := to_screen(p1) - hinge
			if swing_vec.length_squared() < 1e-8:
				continue
			var swing := swing_vec.normalized()
			canvas.draw_arc(hinge, r, swing.angle(), swing.angle() + PI * 0.5, 16, Color(0.95, 0.85, 0.6, 0.8), 1.0)
			canvas.draw_line(hinge, hinge + swing.rotated(PI * 0.5) * r, Color(0.95, 0.85, 0.6, 0.8), 1.5)
		else:
			canvas.draw_line(to_screen(p0), to_screen(p1), Color(0.6, 0.85, 1.0), 2.0)

func _draw_steps(stair: Node3D) -> void:
	var a: Vector2 = stair.to_plan(stair.start_point)
	var b: Vector2 = stair.to_plan(stair.end_point)
	if a.distance_squared_to(b) < 1e-8:
		return
	var step_h := maxf(0.05, float(stair.standard_step_height))
	var steps := maxi(1, roundi(absf(float(stair.end_point.y - stair.start_point.y)) / step_h))
	var side := (b - a).orthogonal().normalized() * float(stair.stair_width) * 0.5
	for i in range(1, steps):
		var p := a.lerp(b, float(i) / float(steps))
		canvas.draw_line(to_screen(p + side), to_screen(p - side), Color(0, 0, 0, 0.35))
	canvas.draw_line(to_screen(a), to_screen(b), Color(1, 1, 1, 0.5), 1.0)

func _draw_anchor(it: Dictionary, grey := false) -> void:
	if not is_instance_valid(it.node) or not it.node.is_inside_tree():
		return
	var s := to_screen(_plan_of(it.node))
	var r := 6.0
	canvas.draw_colored_polygon(PackedVector2Array([s + Vector2(0, -r), s + Vector2(r, 0), s + Vector2(0, r), s + Vector2(-r, 0)]), GREY[1] if grey else Color(1.0, 0.85, 0.3))
	if zoom > 8.0 and not grey:
		canvas.draw_string(canvas.get_theme_default_font(), s + Vector2(8, 4), str(it.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.9, 0.55))

## The piece about to be added, in its own colour (mint: orange is the selection): a dark halo so it
## reads on any floor, a tinted fill, a bold dashed outline (never thinner than 10 px, so a wall's
## 0.15 m footprint is still a visible bar), corner dots and a tag that names it.
func _draw_ghost() -> void:
	if ghost.size() < 3:
		return
	var mint := Color(0.3, 1.0, 0.82)
	var pts := PackedVector2Array()
	var top := Vector2(INF, INF)
	var box := Rect2(to_screen(ghost[0]), Vector2.ZERO)
	for p in ghost:
		var q := to_screen(p)
		pts.append(q)
		box = box.expand(q)
		if q.y < top.y:
			top = q
	var thin := box.size.x < 10.0 or box.size.y < 10.0
	if thin:
		box = box.grow_individual(maxf(0.0, (10.0 - box.size.x) * 0.5), maxf(0.0, (10.0 - box.size.y) * 0.5), maxf(0.0, (10.0 - box.size.x) * 0.5), maxf(0.0, (10.0 - box.size.y) * 0.5))
		pts = PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
		top = box.position
	canvas.draw_colored_polygon(pts, Color(mint, 0.26))
	for i in pts.size():
		canvas.draw_line(pts[i], pts[(i + 1) % pts.size()], Color(0, 0, 0, 0.55), 6.0)
	for i in pts.size():
		canvas.draw_dashed_line(pts[i], pts[(i + 1) % pts.size()], mint, 3.0, 9.0)
	for q in pts:
		canvas.draw_circle(q, 4.5, Color.BLACK)
		canvas.draw_circle(q, 3.0, mint)
	var font := canvas.get_theme_default_font()
	var text := "待添加 · %s" % ghost_label if ghost_label != "" else "待添加"
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var at := top + Vector2(0, -10)
	canvas.draw_rect(Rect2(at + Vector2(-5, -15), Vector2(w + 10, 21)), Color(0.02, 0.1, 0.09, 0.92))
	canvas.draw_rect(Rect2(at + Vector2(-5, -15), Vector2(w + 10, 21)), mint, false, 1.5)
	canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, mint)

func _draw_previews() -> void:
	if drag.get("mode") == "box":
		if drag.moved:
			var r := Rect2(to_screen(drag.start), Vector2.ZERO).expand(to_screen(cursor))
			if cursor.x < drag.start.x:
				canvas.draw_rect(r, Color(0.45, 0.9, 0.55, 0.1))
				_dashed(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), Color(0.45, 0.9, 0.55, 0.9))
			else:
				canvas.draw_rect(r, Color(0.5, 0.75, 1.0, 0.1))
				canvas.draw_rect(r, Color(0.5, 0.75, 1.0, 0.8), false, 1.0)
		return
	if tool == "select" and chain == null and drag.get("mode") != "rect":
		return
	var q := _snap_plan(cursor)
	if tool != "select" and drag.is_empty():
		canvas.draw_circle(to_screen(q), 3.5, ACCENT)
	if chain != null:
		canvas.draw_line(to_screen(chain), to_screen(q), ACCENT, 2.0)
		var mid := (to_screen(chain) + to_screen(q)) * 0.5
		canvas.draw_string(canvas.get_theme_default_font(), mid + Vector2(6, -6), "%.2f m" % chain.distance_to(q), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ACCENT)
	if drag.get("mode") == "rect":
		var r := Rect2(to_screen(drag.start), Vector2.ZERO).expand(to_screen(q))
		canvas.draw_rect(r, Color(ACCENT, 0.15))
		canvas.draw_rect(r, ACCENT, false, 1.5)
		var size: Vector2 = (q - drag.start).abs()
		canvas.draw_string(canvas.get_theme_default_font(), r.end + Vector2(6, 0), "%.2f × %.2f m" % [size.x, size.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ACCENT)

func _draw_status() -> void:
	var hint := ""
	for t in TOOLS:
		if t[0] == tool:
			hint = t[3]
	if drag.get("mode") == "box" and drag.moved:
		hint = "碰到即选中（右→左）" if cursor.x < drag.start.x else "完全框住才选中（左→右）"
		hint += " · 松开确定 · 右键 / Esc 取消"
	var slice_count := 0
	if slice_on:
		for it in items:
			if in_slice(it):
				slice_count += 1
	var slice := ("切片 %.2f m（%d 个可选）" % [slice_h, slice_count]) if slice_on else "切片关"
	var text := "%s · %d 个构件 · 选中 %d　|　X %.2f  Z %.2f m　|　%s　|　%s　|　网格 %s m%s" % [
		structure.name, items.size(), selected.size(), cursor.x, cursor.y, slice, hint, str(grid()), "" if snap else "（吸附关）"]
	var font := canvas.get_theme_default_font()
	var pos := Vector2(28, canvas.size.y - 12)
	canvas.draw_rect(Rect2(pos + Vector2(-6, -16), Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12, 22)), Color(0, 0, 0, 0.55))
	canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 0.87, 0.9))

func _handle_name(node: Node, id: StringName) -> String:
	var s := str(id)
	if HANDLE_NAMES.has(id):
		return HANDLE_NAMES[id]
	if s.begins_with("op"):
		var i := s.trim_prefix("op").to_int()
		var op: Dictionary = node.openings[i] if "openings" in node and i < node.openings.size() else {}
		return "%s %d（Ctrl+单击删除）" % ["门" if float(op.get("bottom", 0)) <= 0.01 else "窗", i + 1]
	if s.begins_with("v"):
		return "顶点 %d（Ctrl+单击删除）" % (s.trim_prefix("v").to_int() + 1)
	return s

## Size readout of a selected piece: span length, radius or footprint.
func _draw_dimensions(it: Dictionary) -> void:
	var n: Node = it.node
	var text := ""
	var at := Vector2.ZERO
	if "start_point" in n and "end_point" in n and n.has_method("to_plan"):
		var a: Vector2 = n.to_plan(n.start_point)
		var b: Vector2 = n.to_plan(n.end_point)
		if a.distance_squared_to(b) < 1e-8:
			return
		var off := (b - a).orthogonal().normalized() * (16.0 / zoom)
		canvas.draw_line(to_screen(a + off), to_screen(b + off), Color(ACCENT, 0.8), 1.0)
		for p in [a, b]:
			canvas.draw_line(to_screen(p + off * 0.5), to_screen(p + off * 1.5), Color(ACCENT, 0.8), 1.0)
		text = "%.2f m" % a.distance_to(b)
		if it.kind == "colonnade":
			text += " · %d 跨" % int(n.bays)
		elif it.kind == "stair":
			text += " · 升 %.2f m" % absf(float(n.end_point.y - n.start_point.y))
		at = to_screen((a + b) * 0.5 + off * 1.8)
	elif it.kind == "column":
		text = "r %.2f m" % float(n.radius)
		at = to_screen(_plan_of(n)) + Vector2(0, 22)
	elif it.kind in ["period_piece", "envelope_piece", "workshop_piece"] and "width" in n and "depth" in n and "height" in n:
		var box := Rect2(it.outline[0], Vector2.ZERO) if it.outline.size() > 0 else Rect2(_plan_of(n), Vector2.ZERO)
		for p in it.outline:
			box = box.expand(p)
		text = "%.2f × %.2f × %.2f m" % [float(n.width), float(n.depth), float(n.height)]
		at = to_screen(Vector2(box.get_center().x, box.end.y)) + Vector2(0, 18)
	elif it.outline.size() >= 3:
		var box := Rect2(it.outline[0], Vector2.ZERO)
		for p in it.outline:
			box = box.expand(p)
		text = "%.2f × %.2f m" % [box.size.x, box.size.y]
		at = to_screen(Vector2(box.get_center().x, box.end.y)) + Vector2(0, 18)
	if text != "":
		_tag(at, text, true)

## Small dark label with accent text.
func _tag(at: Vector2, text: String, centred := false) -> void:
	var font := canvas.get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var pos := at - Vector2(w * 0.5, 0) if centred else at
	canvas.draw_rect(Rect2(pos + Vector2(-4, -13), Vector2(w + 8, 18)), Color(0, 0, 0, 0.7))
	canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ACCENT)

## Help card: the selected piece's handles, keys and parameters, else the current tool's steps.
func help_lines() -> Array:
	var out: Array = []  # [text, is_heading]
	if selected.size() == 1 and tool == "select" and is_instance_valid(selected[0]):
		var h := Help.of(Help.kind_of(selected[0]))
		out.append(["%s · %s" % [h.name, selected[0].name], true])
		out.append([h.what, false])
		for line in h.handles:
			out.append(["  " + line, false])
		for line in h.keys:
			out.append(["  " + line, false])
		out.append(["  检视器：" + "、".join(h.params.slice(0, 4)), false])
	else:
		var label := ""
		for t in TOOLS:
			if t[0] == tool:
				label = "%s 工具（%s）" % [t[1], OS.get_keycode_string(t[2])]
		out.append([label, true])
		for line in Help.TOOL_STEPS.get(tool, []):
			out.append(["  " + line, false])
		if tool == "select":
			out.append(["  Del 删除 · Ctrl+D 复制 · R 旋转 90° · G 吸附 · Home 适配 · F1 隐藏本卡", false])
			out.append(["  PgUp / PgDn 升降切片高度（左侧面板）：灰色构件不在这个高度上，点不中", false])
		else:
			out.append(["  按住 Alt 不吸附 · 青色圆圈 = 吸到了其他构件 · Esc 回到选择", false])
	return out

func _draw_help() -> void:
	var font := canvas.get_theme_default_font()
	var lines := help_lines()
	var h := 12.0 + lines.size() * 18.0
	var w := 0.0
	for l in lines:
		w = maxf(w, font.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13 if l[1] else 12).x)
	var origin := Vector2(28, canvas.size.y - 40 - h)  # bottom-left, above the status line
	canvas.draw_rect(Rect2(origin, Vector2(w + 24, h)), Color(0.07, 0.075, 0.09, 0.86))
	canvas.draw_rect(Rect2(origin, Vector2(3, h)), ACCENT)
	var y := origin.y + 20.0
	for l in lines:
		canvas.draw_string(font, Vector2(origin.x + 14, y), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13 if l[1] else 12, ACCENT if l[1] else Color(0.86, 0.88, 0.92))
		y += 18.0

func _clear_snap_cache() -> void:
	_snap_cache_valid = false
	_snap_cache = PackedVector2Array()

func _poly_line_screen(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() >= 3:
		var closed := pts.duplicate()
		closed.append(pts[0])
		canvas.draw_polyline(closed, color, width)
	else:
		canvas.draw_polyline(pts, color, width)

func _poly_line(outline: PackedVector2Array, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for p in outline:
		pts.append(to_screen(p))
	_poly_line_screen(pts, color, width)

func _dashed(pts: PackedVector2Array, color: Color) -> void:
	for i in pts.size():
		canvas.draw_dashed_line(pts[i], pts[(i + 1) % pts.size()], color, 1.5, 6.0)
