@tool
extends EditorPlugin
## Godot editor front-end for level structures. Levels are ordinary scenes built from @tool
## nodes (LevelStructure3D + walls, floors, columns, arches, stairs, triggers, movers,
## anchors, stations, catalog components); everything is edited as plain Godot nodes:
##   - 3D viewport: click any piece (its generated meshes select it), drag its handles
##     (structure_gizmo.gd), move it with the gizmo (snap points pull it into place);
##   - Godot's 2D tab: the plan view (plan_view.gd) painted over the 2D viewport, with grid
##     snapping and drawing tools in the 2D toolbar (Godot's 2D editor itself draws only
##     2D nodes, so without this a 3D level shows nothing there);
##   - this dock: add pieces, group a selection into a StructureAssembly3D and expose its
##     member properties as the assembly's own parameters, save it as a reusable scene;
##   - the Inspector: every exported parameter, trigger actions, mover poses.
##
## Verification hook (real editor window, see addons/archbuilder/README.md):
##   Godot --editor --path . -- --archbuilder-editor-capture=<scene.tscn>,<out.jpg>[,<node path>[,<view>]]
##   view: 3d (default) | 2d (plan in the 2D tab) | pick (clicks the 3D viewport centre, reports the selection)

const Components := preload("res://world/building/recipes/Shared/ComponentFactory.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const ToolTheme := preload("res://world/building/ToolTheme.gd")
const Ops := preload("res://addons/archbuilder/structure_ops.gd")
const Adopt := preload("res://addons/archbuilder/structure_adopt.gd")
const PlanView := preload("res://addons/archbuilder/plan_view.gd")
const Gizmo := preload("res://addons/archbuilder/structure_gizmo.gd")
const Assembly := preload("res://world/structure/StructureAssembly3D.gd")
const Help := preload("res://addons/archbuilder/piece_help.gd")
const RulePanel := preload("res://addons/archbuilder/rule_modifier_panel.gd")
const UiCapture := preload("res://addons/archbuilder/ui_capture.gd")
const AddPreview := preload("res://addons/archbuilder/add_preview.gd")
const ContextDockHost := preload("res://addons/archbuilder/context_dock_host.gd")
const PrefabBrowserDock := preload("res://addons/archbuilder/prefab_browser/prefab_browser_dock.gd")
const PlacementController := preload("res://addons/archbuilder/prefab_browser/placement_controller.gd")
const SEGMENTS := ["结构", "机关与标记", "目录"]
const STRUCTURE_TILES := [["墙", "wall"], ["地面", "floor"], ["楼梯", "stair"], ["柱", "column"], ["拱", "arch"], ["柱廊", "colonnade"], ["时代细木构", "period_piece"], ["工坊构件", "workshop_piece"], ["体量研究块", "envelope_piece"], ["山城烘焙件", "hillside_piece"], ["茶摊器物", "tea_piece"]]
const MARKER_TILES := [["触发器", "trigger"], ["移动体", "mover"], ["站位", "station"], ["锚点", "anchor"], ["注释", "note"]]
const PLAN_TOOLS := ["wall", "floor", "stair", "column", "arch", "colonnade", "trigger", "mover", "station", "anchor", "note"]
const STAT_NAMES := {"floors": "地面", "walls": "墙", "anchors": "锚点", "stations": "站位", "triggers": "触发器", "movers": "移动体"}
## The shared catalog (catalog.json) is English / snake_case; the dock shows designer-facing Chinese.
const CATEGORY_ZH := {"Walls": "墙", "Floors": "地面", "Stairs": "楼梯", "Railings": "栏杆", "Doors": "门", "Windows": "窗",
	"Tables": "桌台", "Lighting": "灯具", "Chairs": "座椅", "Cabinets": "柜架", "Beds": "床", "Props": "道具与设备",
	"Outdoor": "室外", "Mechanisms": "机关装置"}
const LABEL_ZH := {"SmartWall3D": "智能墙", "SmartFloorZone3D": "智能地面", "SmartStair3D": "智能楼梯", "RecipeBookshelf": "书架",
	"RecipeTable": "雕花长桌", "RecipeBench": "长凳", "RecipeReceptionDesk": "接待台", "RecipeBankerLamp": "银行家台灯",
	"RecipeBed": "床", "RecipeStove": "炉灶", "RecipeWorkCounter": "工作台", "RecipeWashstand": "盥洗台", "RecipeScreen": "屏风",
	"RecipeChalkboard": "黑板", "RecipeCrates": "木箱堆", "RecipeCrockeryShelf": "碗碟架", "RecipeLinenCabinet": "亚麻柜",
	"RecipeKitchenHood": "厨房排烟罩", "RecipeMedicineCabinet": "药柜", "RecipeArchedWindow": "拱形窗", "RecipeRoundWindow": "圆窗",
	"RecipeCagedLamp": "笼罩壁灯", "RecipeSchematic": "示意图板", "RecipeGothicLancetBay": "哥特尖拱窗龛", "RecipeGothicRoseWindow": "哥特玫瑰窗",
	"RecipeFloorLamp": "落地灯", "RecipePottedPlant": "盆栽"}
const MOUNT_ZH := {"ground": "落在地面上", "wall": "挂在墙上", "surface": "放在台面上", "opening": "嵌进墙上的洞口", "deck": "铺在地上", "run": "沿两点之间延伸"}
## The demo gallery: one numbered exhibit per piece type (see world/building/).
const GALLERY := ""

var dock: Control
var _scroll: ScrollContainer
var _mode_bar: PanelContainer
var _mode_label: Label
var _cancel_pending_btn: Button
var _action_footer: VBoxContainer
var category: OptionButton
var items: ItemList
var search: LineEdit
var title_label: Label
var stats_label: Label
var selection_label: Label
var footer_label: Label
var where_label: Label
var piece_text: Label
var piece_fold: FoldableContainer
var group_fold: FoldableContainer
var empty_card: PanelContainer
var body: VBoxContainer
var plan_btn: Button
var add_btn: Button
var draw_btn: Button
var group_btn: Button
var save_btn: Button
var segment_row: HBoxContainer
var preview
var segment_buttons: Array[Button] = []
var panes: Array[Control] = []
var tiles := {}
var _tile_group := ButtonGroup.new()
## What a click selected for adding: {kind, label[, entry]} or {}. Nothing is in the scene yet.
var pending := {}
var _ghost_token := 0
var _dbl_added := {}
var catalog: Dictionary
var entries: Array = []
var ops
var env = null
var rule_panel
class PrefabEditorDock extends EditorDock:
	var browser: Control

	func _update_layout_and_slot(layout: int, _slot: int) -> void:
		if is_instance_valid(browser) and browser.has_method("set_dock_layout"):
			browser.set_dock_layout(layout)


var context_host: ContextDockHost
var context_editor_dock: EditorDock
var prefab_browser: PrefabBrowserDock
var prefab_editor_dock: PrefabEditorDock
var placement_ctrl: PlacementController
var plan
var gizmo
var assembly_box: VBoxContainer
var bind_member: OptionButton
var bind_property: OptionButton
var bind_name: LineEdit
var bind_list: ItemList
var _adopt_queue: Array = []
var _info_pending := false
var _last_selected: Array = []
var _scene_tree: SceneTree
var _scene_changed_cb: Callable
## Scenes (by scene-root instance id: unsaved scenes have no path) already checked for an unframed camera.
var _framed := {}

static func _make_alt_shortcut(keycode: Key) -> Shortcut:
	var sc := Shortcut.new()
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.alt_pressed = true
	sc.events = [ev]
	return sc

func _enter_tree() -> void:
	ops = Ops.new(self)
	catalog = Components.load_catalog()
	dock = _build_dock()
	context_host = ContextDockHost.new()
	context_editor_dock = EditorDock.new()
	context_editor_dock.name = "ContextToolsDock"
	context_editor_dock.title = "上下文工具"
	context_editor_dock.layout_key = "上下文工具"
	context_editor_dock.icon_name = &"Tools"
	context_editor_dock.default_slot = EditorDock.DOCK_SLOT_RIGHT_UL
	context_editor_dock.available_layouts = EditorDock.DOCK_LAYOUT_ALL
	context_editor_dock.dock_shortcut = _make_alt_shortcut(KEY_1)
	context_editor_dock.add_child(context_host)
	add_dock(context_editor_dock)
	context_host.attach_to_editor()
	gizmo = Gizmo.new(ops)
	add_node_3d_gizmo_plugin(gizmo)
	plan = PlanView.new()
	plan.setup(self, ops)
	add_child(plan)
	plan.set_process(false)
	add_control_to_container(CONTAINER_CANVAS_EDITOR_MENU, plan.toolbar)
	add_control_to_container(CONTAINER_CANVAS_EDITOR_SIDE_LEFT, plan.slice_panel)
	rule_panel = RulePanel.new()
	rule_panel.name = "RuleModifierPanel"
	add_child(rule_panel)
	rule_panel.setup(self)
	context_host.register_provider({
		"id": "structure",
		"title": "结构",
		"control": dock,
		"priority": 50,
		"matcher": func(n: Node) -> bool: return _matches_structure_node(n),
		"scene_matcher": func(root: Node) -> bool: return plan != null and plan.find_structure() != null,
		"on_activate": func(): _schedule_info(),
	})
	context_host.register_provider({
		"id": "rules",
		"title": "规则",
		"control": rule_panel.dock,
		"priority": 90,
		"matcher": func(n: Node) -> bool: return _matches_rule_node(n),
		"on_activate": func():
			if rule_panel != null:
				rule_panel._schedule_refresh(),
	})
	placement_ctrl = PlacementController.new()
	placement_ctrl.name = "PrefabPlacementController"
	add_child(placement_ctrl)
	placement_ctrl.setup(self)
	prefab_browser = PrefabBrowserDock.new()
	prefab_browser.setup(placement_ctrl)
	prefab_editor_dock = PrefabEditorDock.new()
	prefab_editor_dock.name = "AssetLibraryDock"
	prefab_editor_dock.browser = prefab_browser
	prefab_editor_dock.title = "资产库"
	prefab_editor_dock.layout_key = "资产库"
	prefab_editor_dock.icon_name = &"Grid"
	prefab_editor_dock.default_slot = EditorDock.DOCK_SLOT_RIGHT_BL
	prefab_editor_dock.available_layouts = EditorDock.DOCK_LAYOUT_ALL
	prefab_editor_dock.dock_shortcut = _make_alt_shortcut(KEY_2)
	prefab_editor_dock.add_child(prefab_browser)
	add_dock(prefab_editor_dock)
	set_force_draw_over_forwarding_enabled()
	main_screen_changed.connect(_on_main_screen_changed)
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)
	_scene_tree = get_tree()
	if _scene_tree != null and not _scene_tree.node_added.is_connected(_on_node_added):
		_scene_tree.node_added.connect(_on_node_added)
	_scene_changed_cb = func(root):
		_set_pending({})
		if rule_panel != null: rule_panel._schedule_refresh()
		if is_instance_valid(context_host): context_host.on_scene_changed()
		_sync_plan_processing()
		_sweep.call_deferred(); _schedule_info(); _auto_frame.call_deferred(root)
	scene_changed.connect(_scene_changed_cb)
	_sweep.call_deferred()
	_refresh()
	_update_info()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--archbuilder-editor-capture="):
			_capture.call_deferred(arg.get_slice("=", 1))
		if arg.begins_with("--archbuilder-rule-capture="):
			_capture_rule.call_deferred(arg.get_slice("=", 1))

func _exit_tree() -> void:
	var sel := EditorInterface.get_selection()
	if sel != null and sel.selection_changed.is_connected(_on_selection_changed):
		sel.selection_changed.disconnect(_on_selection_changed)
	if main_screen_changed.is_connected(_on_main_screen_changed):
		main_screen_changed.disconnect(_on_main_screen_changed)
	if _scene_changed_cb.is_valid() and scene_changed.is_connected(_scene_changed_cb):
		scene_changed.disconnect(_scene_changed_cb)
	_scene_changed_cb = Callable()
	var tree := _scene_tree if is_instance_valid(_scene_tree) else get_tree()
	if tree != null and tree.node_added.is_connected(_on_node_added):
		tree.node_added.disconnect(_on_node_added)
	_scene_tree = null
	if gizmo:
		remove_node_3d_gizmo_plugin(gizmo)
	_clear_ghost()
	if is_instance_valid(plan):
		if is_instance_valid(plan.toolbar):
			remove_control_from_container(CONTAINER_CANVAS_EDITOR_MENU, plan.toolbar)
			plan.toolbar.queue_free()
		if is_instance_valid(plan.slice_panel):
			remove_control_from_container(CONTAINER_CANVAS_EDITOR_SIDE_LEFT, plan.slice_panel)
			plan.slice_panel.queue_free()
		plan.queue_free()
	if is_instance_valid(prefab_editor_dock):
		remove_dock(prefab_editor_dock)
		prefab_editor_dock.queue_free()
	prefab_editor_dock = null
	prefab_browser = null
	if is_instance_valid(placement_ctrl):
		placement_ctrl.queue_free()
	placement_ctrl = null
	if is_instance_valid(context_host):
		context_host.detach_from_editor()
	if is_instance_valid(context_editor_dock):
		remove_dock(context_editor_dock)
		context_editor_dock.queue_free()
	context_editor_dock = null
	context_host = null
	if is_instance_valid(dock):
		dock.queue_free()
	dock = null
	if is_instance_valid(rule_panel):
		if is_instance_valid(rule_panel.dock):
			rule_panel.dock.queue_free()
		rule_panel.queue_free()
	rule_panel = null
	env = null
	plan = null
	gizmo = null
	ops = null

## Editor-corner toast for every refused or finished button press (warnings also go to the log).
func notify(text: String, warn := false) -> void:
	if warn:
		push_warning("ArchBuilder：" + text)
	var toaster := EditorInterface.get_editor_toaster()
	if toaster != null:
		toaster.push_toast(text, EditorToaster.SEVERITY_WARNING if warn else EditorToaster.SEVERITY_INFO)

# ── plan in Godot's 2D tab ─────────────────────────────────────────────────────

## Nodes of a scene with a level structure are "ours" in the 2D tab: the plan takes the mouse.
func _handles(object: Object) -> bool:
	if not is_instance_valid(plan):
		return false
	var root := EditorInterface.get_edited_scene_root()
	if root == null or plan.find_structure() == null:
		return false
	if object.is_class("MultiNodeEdit"):
		return true  # several pieces selected: the plan must keep the mouse
	return object is Node and (object == root or root.is_ancestor_of(object))

func _forward_canvas_force_draw_over_viewport(overlay: Control) -> void:
	if is_instance_valid(plan):
		plan.draw(overlay)

func _forward_canvas_gui_input(event: InputEvent) -> bool:
	return plan.input(event) if is_instance_valid(plan) else false

func _sync_plan_processing() -> void:
	if not is_instance_valid(plan):
		return
	var active_2d: bool = bool(plan.in_2d) and plan.find_structure() != null
	plan.set_process(active_2d)

## Opening the 2D tab on a structure scene with nothing selected selects the structure,
## so the plan receives clicks right away.
func _on_main_screen_changed(screen: String) -> void:
	if not is_instance_valid(plan):
		return
	if screen != "2D" and Time.get_ticks_msec() < plan.hold_2d_until:
		(func(): EditorInterface.set_main_screen_editor("2D")).call_deferred()
		return
	plan.in_2d = screen == "2D"
	_sync_plan_processing()
	if screen != "2D":
		return
	plan.refresh()
	var s: Node = plan.find_structure()
	_auto_frame_2d.call_deferred()
	if s != null and EditorInterface.get_selection().get_selected_nodes().is_empty():
		plan.stay_in_2d()
		EditorInterface.get_selection().add_node(s)
		EditorInterface.edit_node(s)
	update_overlays()

# ── framing: a structure scene never opens onto an empty view ─────────────────

## A room built away from the origin (most rooms sit at 12–21 m) used to open onto an empty
## 3D view: Godot's default camera orbits the origin. Whenever a structure scene becomes the
## edited tab and none of it is in front of the 3D camera, frame the whole structure.
func _auto_frame(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	var s: Node3D = plan.find_structure()
	if s == null:
		return
	for i in 8:
		await get_tree().process_frame
	# Restoring several tabs fires this for each: act only on the tab that stays open.
	if not is_instance_valid(s) or not s.is_inside_tree() or EditorInterface.get_edited_scene_root() != root:
		return
	_schedule_info()
	var key := "3d:%d" % root.get_instance_id()
	if _framed.has(key):
		return
	if not structure_in_view(s) or default_camera(root.scene_file_path):
		_framed[key] = true
		frame_3d(s)

## The scene's 3D camera was never moved: no saved editor state, or Godot's default orbit
## (pivot at the origin, 4 m away). A level whose origin lies inside it would otherwise open
## staring at whatever wall is next to the origin.
static func default_camera(scene: String) -> bool:
	if scene == "":
		return false
	var state := ConfigFile.new()
	if state.load("res://.godot/editor/%s-editstate-%s.cfg" % [scene.get_file(), scene.md5_text()]) != OK:
		return true
	var views: Array = state.get_value("editor_states", "3D", {}).get("viewports", [])
	if views.is_empty():
		return true
	var v: Dictionary = views[0]
	return Vector3(v.get("position", Vector3.ZERO)).is_zero_approx() and is_equal_approx(float(v.get("distance", 4.0)), 4.0)

## Whether any part of the structure is in front of the 3D editor camera.
static func structure_in_view(s: Node3D) -> bool:
	var box := structure_aabb(s)
	var vp := EditorInterface.get_editor_viewport_3d(0)
	var cam := vp.get_camera_3d() if vp else null
	if box.size == Vector3.ZERO or cam == null:
		return true
	for k in 8:
		if cam.is_position_in_frustum(box.get_endpoint(k)):
			return true
	return cam.is_position_in_frustum(box.get_center())

## First 2D visit of a structure scene: fit the plan if it is off screen or tiny.
func _auto_frame_2d() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null or plan.structure == null or _framed.has("2d:%d" % root.get_instance_id()):
		return
	_framed["2d:%d" % root.get_instance_id()] = true
	update_overlays()
	await get_tree().process_frame
	await get_tree().process_frame
	if not plan.plan_in_view():
		plan.frame_view(true)

## World bounds of everything a structure draws.
static func structure_aabb(s: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for vi: VisualInstance3D in s.find_children("*", "VisualInstance3D", true, false):
		var a := vi.get_aabb()
		if a.size == Vector3.ZERO or not vi.is_visible_in_tree():
			continue
		var world := vi.global_transform * a
		box = world if first else box.merge(world)
		first = false
	return box

## Frame a structure in the 3D view. Godot has no camera setter for plugins, and its own
## "Focus Selection" (F) only moves the pivot to the selected nodes' origins (a structure
## root sits at the origin, its rooms 12–21 m away). So: focus a temporary marker at the
## structure's centre, then wheel out until every corner of its bounds is on screen.
func frame_3d(s: Node3D) -> bool:
	var box := structure_aabb(s)
	var vp3 := EditorInterface.get_editor_viewport_3d(0)
	var root := EditorInterface.get_edited_scene_root()
	if box.size == Vector3.ZERO or vp3 == null or root == null:
		return false
	var keep: Array = EditorInterface.get_selection().get_selected_nodes()
	var marker := Node3D.new()
	marker.name = "_ArchBuilderFrameTarget"
	root.add_child(marker)
	marker.global_position = box.get_center()
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(marker)
	await get_tree().process_frame
	var focused := _press_view_item(KEY_F)
	for i in 12:
		await get_tree().process_frame
	if EditorInterface.get_edited_scene_root() == root:
		EditorInterface.get_selection().clear()
	if is_instance_valid(marker):
		marker.queue_free()
	# Wheel out (or in) over the viewport until the bounds fit.
	var cam := vp3.get_camera_3d() if is_instance_valid(vp3) else null
	var surface := vp3.get_parent() as Control if is_instance_valid(vp3) else null
	if focused and cam != null and surface != null and surface.is_visible_in_tree():
		var at := surface.get_global_rect().get_center()
		for step in 80:
			if EditorInterface.get_edited_scene_root() != root or not is_instance_valid(cam) or not surface.is_visible_in_tree():
				break
			var corners_in := 0
			for k in 8:
				if cam.is_position_in_frustum(box.get_endpoint(k)):
					corners_in += 1
			if corners_in == 8:
				break
			for pressed in [true, false]:
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_WHEEL_DOWN
				ev.pressed = pressed
				ev.factor = 1.0
				ev.position = at
				ev.global_position = at
				Input.parse_input_event(ev)
			for i in 3:
				await get_tree().process_frame
	if EditorInterface.get_edited_scene_root() == root:
		for n in keep:
			if is_instance_valid(n) and n.is_inside_tree():
				EditorInterface.get_selection().add_node(n)
	if not focused:
		notify("没找到 3D 视图的「聚焦选中」菜单项，无法自动取景：请选中结构后在 3D 视图里按 F。", true)
	return focused

## Run the first visible 3D viewport's view-menu item bound to `key` (no modifiers).
func _press_view_item(key: Key) -> bool:
	for vp: Control in EditorInterface.get_base_control().find_children("*", "Node3DEditorViewport", true, false):
		if not vp.is_visible_in_tree():
			continue
		for menu: MenuButton in vp.find_children("*", "MenuButton", true, false):
			var popup := menu.get_popup()
			for i in popup.item_count:
				var sc := popup.get_item_shortcut(i)
				if sc == null:
					continue
				for ev in sc.events:
					if ev is InputEventKey and ev.keycode == key and not (ev.ctrl_pressed or ev.shift_pressed or ev.alt_pressed):
						popup.id_pressed.emit(popup.get_item_id(i))
						return true
		return false
	return false

# ── click selection of generated meshes ───────────────────────────────────────

func _on_node_added(node: Node) -> void:
	if Adopt.wants(node):
		if _adopt_queue.is_empty():
			_flush_adopt.call_deferred()
		_adopt_queue.append(node)

## Deferred: nodes the editor adds itself get their owner in the same step and are skipped.
func _flush_adopt() -> void:
	var root := EditorInterface.get_edited_scene_root()
	var queue := _adopt_queue
	_adopt_queue = []
	for node in queue:
		if is_instance_valid(node):
			Adopt.adopt(node, root)

func _sweep() -> void:
	Adopt.sweep(EditorInterface.get_edited_scene_root())

func _on_selection_changed() -> void:
	# Redraw the outline / handles of pieces that were or now are selected.
	var now: Array = EditorInterface.get_selection().get_selected_nodes()
	for n in _last_selected + now:
		if is_instance_valid(n) and n is Node3D:
			n.update_gizmos()
	_last_selected = now.duplicate()
	_schedule_info()

# ── dock ──────────────────────────────────────────────────────────────────────

func _px(v: float) -> int:
	return roundi(v * EditorInterface.get_editor_scale())

func _build_dock() -> Control:
	var sc := EditorInterface.get_editor_scale()
	var outer := VBoxContainer.new()
	outer.name = "关卡结构"
	outer.add_theme_constant_override("separation", _px(4))
	outer.gui_input.connect(_on_dock_input)

	# 1. Sticky Header: title, 2D tab, menu, stats, and dual-channel mode badge.
	var header_margin := MarginContainer.new()
	for side in ["left", "right", "top"]:
		header_margin.add_theme_constant_override("margin_" + side, _px(4))
	header_margin.add_theme_constant_override("margin_bottom", _px(2))
	outer.add_child(header_margin)
	var header_box := VBoxContainer.new()
	header_box.add_theme_constant_override("separation", _px(4))
	header_margin.add_child(header_box)

	var base_size := EditorInterface.get_base_control().get_theme_font_size("main_size", "EditorFonts")
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", _px(4))
	header_box.add_child(head)
	title_label = Label.new()
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.clip_text = true
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.mouse_filter = Control.MOUSE_FILTER_PASS
	title_label.add_theme_font_size_override("font_size", int((base_size if base_size > 0 else 14 * sc) * 1.25))
	title_label.add_theme_font_override("font", EditorInterface.get_base_control().get_theme_font("bold", "EditorFonts"))
	head.add_child(title_label)
	plan_btn = Button.new()
	plan_btn.text = "2D 平面"
	plan_btn.tooltip_text = "切到 2D 标签，在平面图上画和拖（F1 开关帮助卡，Home 适配视图）"
	plan_btn.pressed.connect(_open_plan)
	head.add_child(plan_btn)
	var more := MenuButton.new()
	more.text = "⋯"
	more.tooltip_text = "演示长廊、重建结构、新建结构根"
	var popup := more.get_popup()
	popup.add_item("打开演示长廊", 0)
	popup.add_item("重建结构", 1)
	popup.add_item("新建结构根", 2)
	popup.set_item_tooltip(0, "打开 StructureGallery.tscn：每种构件一个编号展台，带说明牌和多种参数的样例。\n按 F6 运行可以走进去看触发器、移动体和参数演示。")
	popup.set_item_tooltip(1, "把所有构件的网格、碰撞和摘要从参数重新生成一遍（手改过的生成物会被覆盖）。画面看起来不对时用。")
	popup.id_pressed.connect(_on_menu)
	head.add_child(more)
	stats_label = Label.new()
	stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_label.theme_type_variation = "HintLabel"
	stats_label.mouse_filter = Control.MOUSE_FILTER_PASS
	header_box.add_child(stats_label)

	_mode_bar = PanelContainer.new()
	_mode_bar.visible = false
	_mode_bar.add_theme_stylebox_override("panel", ToolTheme.box(Color("273a54"), _px(4), Vector4(_px(8), _px(3), _px(8), _px(3)), 1, Color("6ca0dc")))
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", _px(4))
	_mode_bar.add_child(mode_row)
	_mode_label = Label.new()
	_mode_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_label.clip_text = true
	_mode_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_mode_label.text = "编辑态：点击下方构件预览并添加"
	mode_row.add_child(_mode_label)
	_cancel_pending_btn = Button.new()
	_cancel_pending_btn.text = "取消 (Esc)"
	_cancel_pending_btn.flat = true
	_cancel_pending_btn.visible = false
	_cancel_pending_btn.pressed.connect(func(): _set_pending({}))
	mode_row.add_child(_cancel_pending_btn)
	header_box.add_child(_mode_bar)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, _px(4))
	_scroll.add_child(margin)
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", _px(6))
	margin.add_child(root)

	# Empty state.
	empty_card = PanelContainer.new()
	empty_card.add_theme_stylebox_override("panel", ToolTheme.box(ToolTheme.PANEL, _px(6), Vector4(_px(10), _px(10), _px(10), _px(10)), 1))
	var empty_box := VBoxContainer.new()
	empty_box.add_theme_constant_override("separation", _px(8))
	empty_card.add_child(empty_box)
	var empty_text := Label.new()
	empty_text.text = "这个场景里还没有关卡结构。新建一个结构根，就能添加墙、地面和家具，并在 2D 标签里画平面。"
	empty_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_box.add_child(empty_text)
	var empty_btn := Button.new()
	empty_btn.text = "新建结构根"
	_style_primary(empty_btn)
	empty_btn.pressed.connect(_add_structure_root)
	empty_box.add_child(empty_btn)
	root.add_child(empty_card)

	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", _px(6))
	root.add_child(body)

	# 2. Selection row; how to edit the selected piece is folded away.
	selection_label = Label.new()
	selection_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(selection_label)
	var help_box := _fold(body, "怎么改它", false)
	piece_fold = help_box.get_parent()
	piece_text = Label.new()
	piece_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	piece_text.add_theme_color_override("font_color", ToolTheme.MUTED)
	help_box.add_child(piece_text)
	piece_fold.hide()

	# 3. Add area: three tabs, a preview, where it will land, the one primary button.
	body.add_child(HSeparator.new())
	segment_row = HBoxContainer.new()
	segment_row.add_theme_constant_override("separation", 0)
	body.add_child(segment_row)
	var seg_group := ButtonGroup.new()
	for i in SEGMENTS.size():
		var sb := Button.new()
		sb.text = SEGMENTS[i]
		sb.toggle_mode = true
		sb.button_group = seg_group
		sb.clip_text = true
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.size_flags_stretch_ratio = 1.6 if i == 1 else 1.0
		sb.button_pressed = i == 0
		_style_toggle(sb)
		sb.pressed.connect(_set_segment.bind(i))
		segment_row.add_child(sb)
		segment_buttons.append(sb)
	_tile_group.allow_unpress = true
	for specs in [STRUCTURE_TILES, MARKER_TILES]:
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", _px(4))
		grid.add_theme_constant_override("v_separation", _px(4))
		for spec in specs:
			grid.add_child(_make_tile(spec[0], spec[1]))
		body.add_child(grid)
		panes.append(grid)
	var catalog_box := VBoxContainer.new()
	catalog_box.add_theme_constant_override("separation", _px(4))
	body.add_child(catalog_box)
	panes.append(catalog_box)
	search = LineEdit.new()
	search.placeholder_text = "搜索构件…"
	search.clear_button_enabled = true
	search.right_icon = EditorInterface.get_base_control().get_theme_icon(&"Search", &"EditorIcons")
	search.text_changed.connect(func(_t): _refresh())
	catalog_box.add_child(search)
	category = OptionButton.new()
	category.clip_text = true
	for key in catalog.get("categories", {}):
		var has_items := false
		for entry in catalog.get("items", []):
			has_items = has_items or entry.category == key
		if not has_items:
			continue  # an empty category would only show an empty list
		category.add_item(str(CATEGORY_ZH.get(key, catalog.categories[key])))
		category.set_item_metadata(category.item_count - 1, key)
	category.item_selected.connect(func(_i): _refresh())
	catalog_box.add_child(category)
	items = ItemList.new()
	items.custom_minimum_size = Vector2(0, _px(130))
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	items.item_selected.connect(_on_catalog_selected)
	items.item_activated.connect(func(_i): _add_pending())
	var chosen := ToolTheme.box(Color("565f75"), _px(4), Vector4(_px(6), _px(2), _px(6), _px(2)), maxi(2, _px(2)), Color("f2f4f8"))
	items.add_theme_stylebox_override("selected", chosen)
	items.add_theme_stylebox_override("selected_focus", chosen)
	items.add_theme_color_override("font_selected_color", Color.WHITE)
	catalog_box.add_child(items)

	preview = AddPreview.new()
	body.add_child(preview)

	# 4. Grouping (folded unless it applies).
	var group_box := _fold(body, "组合结构", false)
	group_fold = group_box.get_parent()
	var group_row := HBoxContainer.new()
	group_box.add_child(group_row)
	group_btn = Button.new()
	group_btn.text = "组合选中"
	group_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group_btn.pressed.connect(_group_selection)
	group_row.add_child(group_btn)
	save_btn = Button.new()
	save_btn.text = "存为组件场景"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.pressed.connect(_save_assembly)
	group_row.add_child(save_btn)
	assembly_box = VBoxContainer.new()
	group_box.add_child(assembly_box)
	var hint := Label.new()
	hint.text = "暴露参数：成员 + 属性 → 结构组检视器里的「参数/名字」；同名参数一起驱动"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.theme_type_variation = "HintLabel"
	assembly_box.add_child(hint)
	bind_member = OptionButton.new()
	bind_member.clip_text = true
	bind_member.item_selected.connect(func(_i): _fill_properties())
	assembly_box.add_child(bind_member)
	bind_property = OptionButton.new()
	bind_property.clip_text = true
	assembly_box.add_child(bind_property)
	var bind_row := HBoxContainer.new()
	assembly_box.add_child(bind_row)
	bind_name = LineEdit.new()
	bind_name.placeholder_text = "参数名"
	bind_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bind_row.add_child(bind_name)
	var bind_btn := Button.new()
	bind_btn.text = "暴露"
	bind_btn.pressed.connect(_expose_param)
	bind_row.add_child(bind_btn)
	bind_list = ItemList.new()
	bind_list.custom_minimum_size = Vector2(0, _px(70))
	bind_list.item_activated.connect(_unexpose_param)
	bind_list.tooltip_text = "双击删除一个参数"
	assembly_box.add_child(bind_list)
	assembly_box.hide()

	# 5. Footer.
	footer_label = Label.new()
	footer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer_label.theme_type_variation = "HintLabel"
	body.add_child(footer_label)
	# 6. Sticky Action Footer (always visible regardless of scroll).
	_action_footer = VBoxContainer.new()
	_action_footer.add_theme_constant_override("separation", _px(4))
	outer.add_child(_action_footer)
	_action_footer.add_child(HSeparator.new())
	var f_margin := MarginContainer.new()
	for side in ["left", "right", "bottom"]:
		f_margin.add_theme_constant_override("margin_" + side, _px(4))
	f_margin.add_theme_constant_override("margin_top", _px(2))
	_action_footer.add_child(f_margin)
	var f_box := VBoxContainer.new()
	f_box.add_theme_constant_override("separation", _px(4))
	f_margin.add_child(f_box)
	where_label = Label.new()
	where_label.clip_text = true
	where_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	where_label.add_theme_color_override("font_color", ToolTheme.MUTED)
	f_box.add_child(where_label)
	var add_row := HBoxContainer.new()
	add_row.add_theme_constant_override("separation", _px(4))
	f_box.add_child(add_row)
	add_btn = Button.new()
	add_btn.text = "添加到场景"
	add_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_btn.custom_minimum_size = Vector2(0, _px(30))
	_style_primary(add_btn)
	add_btn.pressed.connect(_add_pending)
	add_row.add_child(add_btn)
	draw_btn = Button.new()
	draw_btn.text = "去 2D 里画"
	draw_btn.flat = true
	draw_btn.pressed.connect(_draw_in_2d)
	add_row.add_child(draw_btn)
	_set_segment(0)
	return outer

## A foldable section; returns the box its controls go in (its parent is the FoldableContainer).
func _fold(parent: Control, title: String, open: bool) -> VBoxContainer:
	var fold := FoldableContainer.new()
	fold.title = title
	fold.folded = not open
	parent.add_child(fold)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", _px(6))
	fold.add_child(box)
	return box

## The only accent-coloured button of the dock (the editor theme has no PrimaryButton variation here).
func _style_primary(b: Button) -> void:
	var m := Vector4(_px(10), _px(5), _px(10), _px(5))
	b.add_theme_stylebox_override("normal", ToolTheme.box(ToolTheme.ACCENT, _px(5), m))
	b.add_theme_stylebox_override("hover", ToolTheme.box(ToolTheme.ACCENT_HOVER, _px(5), m))
	b.add_theme_stylebox_override("pressed", ToolTheme.box(ToolTheme.ACCENT.darkened(0.15), _px(5), m))
	b.add_theme_stylebox_override("focus", ToolTheme.box(Color(0, 0, 0, 0), _px(5), m, 1, Color.WHITE))
	b.add_theme_stylebox_override("disabled", ToolTheme.box(Color(0, 0, 0, 0), _px(5), m, 1, ToolTheme.BORDER))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", ToolTheme.MUTED.darkened(0.15))

func _make_tile(label: String, kind: String) -> Button:
	var b := Button.new()
	b.text = label
	b.toggle_mode = true
	b.button_group = _tile_group
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, _px(28))
	_style_toggle(b)
	b.tooltip_text = "%s\n单击：预览；双击：直接添加；再点一次或按 Esc：取消。" % Help.of(kind).what
	b.toggled.connect(func(on: bool):
		if on and Time.get_ticks_msec() - int(_dbl_added.get(kind, -10000)) < 500:
			# The release that ends a double-click add must not select the tile again.
			b.set_pressed_no_signal(false)
			return
		if on:
			_set_pending({"kind": kind, "label": label})
		elif pending.get("kind", "") == kind:
			_set_pending({}, false))
	b.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed and ev.double_click:
			b.accept_event()
			if pending.get("kind", "") != kind:
				_set_pending({"kind": kind, "label": label}, false)
			_dbl_added[kind] = Time.get_ticks_msec()
			_add_pending())
	tiles[kind] = b
	return b

func _on_menu(id: int) -> void:
	match id:
		0: _open_gallery()
		1: _rebuild_structure()
		2: _add_structure_root()

## Designer-facing name of a catalog piece by id (used by the History names).
func component_label(id: String) -> String:
	return str(LABEL_ZH.get(id, id))

static func entry_label(entry: Dictionary) -> String:
	return str(LABEL_ZH.get(str(entry.get("id", "")), entry.get("label", "")))

## One line for a designer: what kind of piece, where it sits, whether its parameters can be tuned.
static func entry_note(entry: Dictionary) -> String:
	var parts := PackedStringArray([str(CATEGORY_ZH.get(str(entry.get("category", "")), "构件"))])
	var mount := str(MOUNT_ZH.get(str(entry.get("mount", "")), ""))
	if mount != "":
		parts.append(mount)
	var line := "，".join(parts) + "。"
	if entry.get("parametric", false):
		line += "添加后可在检视器里改尺寸和样式。"
	if not entry.get("interaction", {}).is_empty():
		line += "带可交互热点。"
	return line

## Toggle buttons: the chosen one must be unmistakable (light fill, thick light border, bold white text);
## the accent colour stays reserved for the one primary button.
func _style_toggle(b: Button) -> void:
	var m := Vector4(_px(4), _px(4), _px(4), _px(4))
	var on := ToolTheme.box(Color("565f75"), _px(5), m, maxi(2, _px(2)), Color("f2f4f8"))
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	for c in ["font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE)

func _set_segment(index: int) -> void:
	for i in panes.size():
		panes[i].visible = i == index
	for i in segment_buttons.size():
		segment_buttons[i].set_pressed_no_signal(i == index)
	_set_pending({})

## Esc cancels the pending piece. A focused button takes key events itself (they do not bubble to the
## dock), so this listens for the unhandled key while focus sits anywhere inside the dock.
func _unhandled_key_input(event: InputEvent) -> void:
	if pending.is_empty() or not (event is InputEventKey) or not event.pressed or event.keycode != KEY_ESCAPE:
		return
	var owner_control := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if dock != null and owner_control != null and dock.is_ancestor_of(owner_control):
		_set_pending({})
		get_viewport().set_input_as_handled()

func _on_dock_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and not pending.is_empty():
		_set_pending({})
		dock.accept_event()

func _on_catalog_selected(index: int) -> void:
	if index >= 0 and index < entries.size():
		_set_pending({"kind": "component", "entry": entries[index], "label": entry_label(entries[index])}, false)

# ── pending piece: preview, landing point, 2D ghost ───────────────────────────

## `p` = {kind, label[, entry]} or {} for none. Single click only previews; nothing enters the scene.
func _set_pending(p: Dictionary, sync_controls := true) -> void:
	pending = p
	if preview == null:
		return
	if p.is_empty():
		preview.clear()
		if sync_controls:
			var pressed := _tile_group.get_pressed_button()
			if pressed != null:
				pressed.set_pressed_no_signal(false)
			if items != null:
				items.deselect_all()
	else:
		var node: Node3D = null
		var what := ""
		if p.has("entry"):
			node = Components.create_entry(p.entry)
			what = entry_note(p.entry)
		else:
			node = Ops.make(p.kind, Vector2.ZERO).get("node")
			what = Help.of(p.kind).what
		preview.show_subject(node, str(p.label), what)
	_update_landing()
	_settle_ghost()

## Meshes of catalog pieces appear a few frames after the node is built; the footprint follows.
func _settle_ghost() -> void:
	_ghost_token += 1
	var token := _ghost_token
	for i in 14:
		await get_tree().process_frame
		if token != _ghost_token or not is_inside_tree():
			return
	_update_landing()

## Selected piece the next one lands beside, if any.
func _spawn_anchor(s: Node3D) -> Node3D:
	for n in EditorInterface.get_selection().get_selected_nodes():
		if n is Node3D and n != s and s.is_ancestor_of(n):
			return n
	return null

func _update_landing() -> void:
	if where_label == null:
		return
	var s := _structure()
	var has := not pending.is_empty()
	if _mode_bar != null:
		_mode_bar.visible = has and s != null
		if has:
			_mode_label.text = "待放置：%s" % str(pending.get("label", ""))
			_cancel_pending_btn.visible = true
	where_label.visible = has or s == null
	add_btn.disabled = not has or s == null
	add_btn.tooltip_text = "把预览的这一件放进场景（可用 Ctrl+Z 撤销）。" if has else "先在上面选一项：单击会在预览框里显示它，这里才能添加。"
	draw_btn.disabled = not has or not PLAN_TOOLS.has(str(pending.get("kind", "")))
	draw_btn.tooltip_text = "切到 2D 标签，用对应的绘制工具直接画出来。" if not draw_btn.disabled else "只有墙、地面、楼梯、柱、拱、柱廊、触发器、移动体、站位、锚点、注释有 2D 绘制工具。"
	if s == null or not has:
		where_label.text = "还没选要加的东西：单击上面的一项预览它，再点「添加到场景」。" if s != null else "没有结构根，先新建一个。"
		if plan != null:
			plan.set_ghost(PackedVector2Array())
		return
	var c := _spawn_point(s)
	var near := _spawn_anchor(s)
	var at := "X %.2f · Z %.2f" % [c.x, c.y]
	where_label.text = "将放在：选中的 %s旁（%s）" % [Ops.describe([near]), at] if near != null else "将放在：地块中央（%s）" % at
	if plan != null:
		var out := PackedVector2Array()
		for pt in preview.outline():
			out.append(pt + c)
		plan.set_ghost(out, str(pending.label))

func _clear_ghost() -> void:
	if plan != null:
		plan.set_ghost(PackedVector2Array())

func _open_plan() -> void:
	EditorInterface.set_main_screen_editor("2D")
	plan.refresh()
	plan.frame_view.call_deferred(true)

func _draw_in_2d() -> void:
	var kind := str(pending.get("kind", ""))
	if not PLAN_TOOLS.has(kind):
		return
	plan.set_tool(kind)
	_open_plan()

func _open_gallery() -> void:
	if GALLERY == "" or not ResourceLoader.exists(GALLERY):
		notify("演示长廊场景未配置或不存在。", true)
		return
	EditorInterface.open_scene_from_path(GALLERY)
	notify("已打开演示长廊：每个编号展台是一种构件，直接拖手柄试；F6 运行可走进去。")

func _rebuild_structure() -> void:
	var s := _structure()
	if s == null:
		notify("没有可重建的结构：先打开含 LevelStructure3D 的关卡场景，或点「新建结构根」。", true)
		return
	s.rebuild_all()
	_update_info()
	notify("已重建结构「%s」。" % s.name)

func _refresh() -> void:
	if items == null:
		return
	if pending.has("entry"):
		_set_pending({})
	items.clear()
	entries.clear()
	var query := search.text.strip_edges().to_lower()
	var key = category.get_item_metadata(category.selected) if category.item_count > 0 else null
	for entry in catalog.get("items", []):
		var hit: bool = (query in str(entry.label).to_lower() or query in entry_label(entry).to_lower() or query in str(entry.id).to_lower()) if query != "" else entry.category == key
		if hit:
			entries.append(entry)
			var row := items.add_item(entry_label(entry))
			items.set_item_tooltip(row, Components.production_note(entry))

## Selection changes are frequent: the dock text refreshes at most once per idle frame and
## shows the cached summary (walking the whole structure on every click made clicks lag).
func _schedule_info() -> void:
	if not _info_pending:
		_info_pending = true
		_update_info.call_deferred()

func _update_info() -> void:
	_info_pending = false
	if title_label == null:
		return
	var s := _structure()
	empty_card.visible = s == null
	body.visible = s != null
	if _action_footer != null:
		_action_footer.visible = s != null
	if _mode_bar != null:
		_mode_bar.visible = s != null and not pending.is_empty()
	plan_btn.disabled = s == null
	if s == null:
		title_label.text = "关卡结构"
		stats_label.text = "未找到结构根"
		stats_label.tooltip_text = ""
		if not pending.is_empty():
			_set_pending({})
		_clear_ghost()
		return
	if s.summary == "":
		s.refresh_summary()
	title_label.text = str(s.name)
	title_label.tooltip_text = str(s.name)
	stats_label.text = _stats_text(s.summary)
	stats_label.tooltip_text = _stats_detail(s.summary)
	var grid: float = s.editor_grid if "editor_grid" in s else 0.25
	footer_label.text = "网格 %.2f m · 拖动时按住 Alt = 不吸附" % grid
	var sel: Array = EditorInterface.get_selection().get_selected_nodes()
	selection_label.text = "未选中构件" if sel.is_empty() else ("已选 1 个：" + Ops.describe(sel) if sel.size() == 1 else "已选 %d 个构件" % sel.size())
	_update_piece_card()
	_update_group(s, sel)
	_update_assembly_panel()
	_update_landing()

static var _stats_re: RegEx
static var _stats_detail_re: RegEx

func _stats_text(summary: String) -> String:
	var parts := PackedStringArray()
	if _stats_re == null:
		_stats_re = RegEx.create_from_string("(\\d+) (floors|walls|anchors|stations|triggers|movers)")
	for m in _stats_re.search_all(summary):
		if int(m.get_string(1)) > 0:
			parts.append("%s %s" % [m.get_string(1), STAT_NAMES[m.get_string(2)]])
	return " · ".join(parts) if not parts.is_empty() else "空结构"

func _stats_detail(summary: String) -> String:
	if _stats_detail_re == null:
		_stats_detail_re = RegEx.create_from_string("(\\d+) walkable cells · (\\d+) wall edges · (\\d+) lot objects")
	var m := _stats_detail_re.search(summary)
	if m == null:
		return summary
	return "可走格子 %s · 墙边 %s · 关卡物件 %s" % [m.get_string(1), m.get_string(2), m.get_string(3)]

## The selected piece's help (one piece selected inside a structure), folded by default.
func _update_piece_card() -> void:
	var sel: Array = EditorInterface.get_selection().get_selected_nodes()
	var node: Node = sel[0] if sel.size() == 1 else null
	if node == null or node is LevelStructure3D or not (node is Node3D) or _structure() == null:
		piece_fold.hide()
		return
	var h := Help.of(Help.kind_of(node))
	piece_fold.title = "怎么改它 · %s" % h.name.get_slice(" ", 0)
	var lines := PackedStringArray([h.what])
	for line in h.handles + h.keys:
		lines.append("· " + line)
	lines.append("检视器：" + "、".join(h.params))
	piece_text.text = "\n".join(lines)
	piece_fold.show()

func _update_group(s: Node, sel: Array) -> void:
	var members: Array = sel.filter(func(n): return n is Node3D and n != s and s.is_ancestor_of(n))
	var assembly := _selected_assembly()
	group_fold.folded = not (members.size() >= 2 or assembly != null)
	group_btn.disabled = members.is_empty()
	group_btn.tooltip_text = "把选中的构件放进一个新的 StructureAssembly3D（Ctrl+Z 可撤销）。" if not members.is_empty() else "先在场景树或 2D 平面里选中结构内的构件（Shift 多选；结构根本身不能组合）。"
	var can_save := assembly != null and assembly != _scene_root() and assembly.get_parent() != null
	save_btn.disabled = not can_save
	save_btn.tooltip_text = "把选中的结构组存成 world/assemblies/<名字>.tscn，并换成它的实例。" if can_save else "先选中一个结构组（可用「组合选中」生成；场景根节点本身不能原地替换）。"

# ── structure helpers ─────────────────────────────────────────────────────────

func _scene_root() -> Node:
	return EditorInterface.get_edited_scene_root()

func _structure() -> Node:
	var root := _scene_root()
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
	var found := root.find_children("*", "LevelStructure3D", true, true)
	return found[0] if not found.is_empty() else null

## Add what the preview shows; a fresh node from the same factory as the preview's.
func _add_pending() -> void:
	if pending.is_empty():
		notify("还没选要添加的构件：单击一个磁贴或目录项，在预览里确认后再添加。", true)
		return
	var s := _structure()
	if s == null:
		notify("没有结构根，无法添加构件：先打开含 LevelStructure3D 的关卡场景，或点「新建结构根」。", true)
		return
	var c := _spawn_point(s)
	var made: Node3D
	if pending.has("entry"):
		var entry: Dictionary = pending.entry
		var instance := Components.create_entry(entry)
		if instance == null:
			notify("无法加载构件 %s（%s）：文件可能已被移动或脚本有错误，看输出面板，或改选别的构件。" % [entry_label(entry), str(entry.path).get_file()], true)
			return
		made = ops.add(s, "component", instance, str(entry.id), Ops.at_plan(c))
	else:
		made = ops.place(s, Ops.make(str(pending.kind), c))
	_set_pending({})
	_select(made)

## New pieces appear next to the selected node, else in the middle of the lot.
func _spawn_point(s: Node3D) -> Vector2:
	for n in EditorInterface.get_selection().get_selected_nodes():
		if n is Node3D and n != s and s.is_ancestor_of(n):
			var o := Ops.relative(s, n).origin
			return Vector2(o.x, o.z).snappedf(0.25) + Vector2(1, 1)
	var lot: int = s.lot_size if "lot_size" in s else 16
	return Vector2(lot, lot) * 0.5

func _select(node: Node) -> void:
	if not is_instance_valid(node):
		return
	var sel := EditorInterface.get_selection()
	if is_instance_valid(sel):
		sel.clear()
		sel.add_node(node)
	EditorInterface.edit_node(node)
	_schedule_info()

func _add_structure_root() -> void:
	var root := _scene_root()
	if root == null:
		notify("没有打开的场景：先新建或打开一个 3D 场景，再点「新建结构根」。", true)
		return
	var s: Node3D = Structure.new()
	s.name = "LevelStructure"
	var groups: Array[Node3D] = []
	for title in ["Floors", "Walls", "Structure", "Anchors", "Stations", "Triggers", "Components", "Notes"]:
		var g := Node3D.new()
		g.name = title
		s.add_child(g)
		groups.append(g)
	var undo := get_undo_redo()
	if undo == null:
		s.free()
		return
	undo.create_action("新建%s" % Ops.describe([s]), UndoRedo.MERGE_DISABLE, root)
	undo.add_do_method(root, "add_child", s, true)
	undo.add_do_method(s, "set_owner", root)
	for g in groups:
		undo.add_do_method(g, "set_owner", root)
	undo.add_do_reference(s)
	undo.add_undo_method(root, "remove_child", s)
	undo.commit_action()
	_select(s)

# ── assemblies ────────────────────────────────────────────────────────────────

func _selected_assembly() -> Node:
	var sel := EditorInterface.get_selection()
	if not is_instance_valid(sel):
		return null
	for n in sel.get_selected_nodes():
		if n is Assembly:
			return n
	return null

func _group_selection() -> void:
	var s := _structure()
	if s == null:
		notify("没有结构根，无法组合：先打开含 LevelStructure3D 的关卡场景。", true)
		return
	var sel := EditorInterface.get_selection()
	var nodes: Array = sel.get_selected_nodes().filter(func(n): return is_instance_valid(n) and n is Node3D and n != s and s.is_ancestor_of(n)) if is_instance_valid(sel) else []
	if nodes.is_empty():
		notify("没有可组合的构件：先在场景树或 2D 平面里选中结构内的构件（Shift 多选；结构根本身不能组合）。", true)
		return
	_select(ops.group_into_assembly(s, nodes))

func _save_assembly() -> void:
	var a := _selected_assembly()
	var root := _scene_root()
	if a == null or root == null:
		notify("没选中结构组：先选中一个 StructureAssembly3D（可先用「组合选中」生成）。", true)
		return
	if a == root or a.get_parent() == null:
		notify("这个结构组本身就是场景根节点，无法原地替换为实例：把它放进别的关卡场景里的结构根下再存。", true)
		return
	var path := save_assembly_scene(a, "res://world/structure")
	if path == "":
		notify("保存结构组失败：看输出面板的错误信息，检查 res://world/structure 是否可写。", true)
		return
	EditorInterface.get_resource_filesystem().scan()
	# Replace the assembly by an instance of the saved scene (undoable).
	var packed := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	if packed == null:
		notify("已保存 %s，但重新加载失败，没有替换成实例：在文件系统面板里确认它能打开后再试。" % path, true)
		return
	var instance := packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	if instance == null:
		notify("已保存 %s，但实例不是 Node3D，没有替换。" % path, true)
		return
	var undo := get_undo_redo()
	if undo == null:
		instance.queue_free()
		return
	instance.name = a.name
	instance.transform = a.transform
	var parent := a.get_parent()
	var index := a.get_index()
	var owned: Array = [a] + a.find_children("*", "", true, false).filter(func(n): return n.owner == root)
	undo.create_action("把%s存为组件场景「%s」" % [Ops.describe([a]), path.get_file()], UndoRedo.MERGE_DISABLE, root)
	undo.add_do_method(parent, "remove_child", a)
	undo.add_do_method(parent, "add_child", instance, true)
	undo.add_do_method(parent, "move_child", instance, index)
	undo.add_do_method(instance, "set_owner", _scene_root())
	undo.add_do_reference(instance)
	undo.add_undo_method(parent, "remove_child", instance)
	undo.add_undo_method(parent, "add_child", a, true)
	undo.add_undo_method(parent, "move_child", a, index)
	for n in owned:
		undo.add_undo_method(n, "set_owner", _scene_root())
	undo.add_undo_reference(a)
	undo.commit_action()
	_select(instance)
	print("ARCHBUILDER_ASSEMBLY_SAVED ", path)
	notify("已存为组件场景 %s，并替换成它的实例（Ctrl+Z 可撤销替换）。" % path)

## Save an assembly (its authored members only) as <dir>/<name>.tscn. Returns the path.
static func save_assembly_scene(a: Node3D, dir: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := "%s/%s.tscn" % [dir, str(a.name).to_snake_case()]
	var packed: PackedScene = a.to_packed_scene()
	if packed == null or ResourceSaver.save(packed, path) != OK:
		push_error("保存结构组失败：" + path)
		return ""
	return path

func _update_assembly_panel() -> void:
	var a := _selected_assembly()
	if assembly_box == null:
		return
	assembly_box.visible = a != null
	if a == null:
		return
	bind_member.clear()
	for n in a.find_children("*", "Node3D", true, false):
		if n.owner != null and not n.has_meta(&"_structure_generated"):
			bind_member.add_item(str(a.get_path_to(n)))
	_fill_properties()
	bind_list.clear()
	for param in a.bindings:
		bind_list.add_item("%s → %s" % [param, ", ".join(a.bindings[param])])
		bind_list.set_item_metadata(bind_list.item_count - 1, param)

func _fill_properties() -> void:
	bind_property.clear()
	var a := _selected_assembly()
	if a == null or bind_member.item_count == 0 or bind_member.selected < 0:
		return
	var n := a.get_node_or_null(bind_member.get_item_text(bind_member.selected))
	if n == null:
		return
	for prop in n.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and prop.usage & PROPERTY_USAGE_EDITOR:
			bind_property.add_item(prop.name)
	for extra in ["position", "rotation_degrees", "scale", "visible"]:
		bind_property.add_item(extra)

func _expose_param() -> void:
	var a := _selected_assembly()
	if a == null or bind_member.item_count == 0 or bind_member.selected < 0 or bind_property.item_count == 0 or bind_property.selected < 0:
		notify("无法暴露参数：先选中一个含成员的结构组，再选「成员」和「属性」。", true)
		return
	var member := bind_member.get_item_text(bind_member.selected)
	var prop := bind_property.get_item_text(bind_property.selected)
	var param := bind_name.text.strip_edges()
	if param == "":
		param = prop
	var before := [Ops.snapshot(a)]
	a.expose(param, member, prop)
	ops.commit("给%s暴露参数「%s」" % [Ops.describe([a]), param], [a], before)
	_update_assembly_panel()

func _unexpose_param(index: int) -> void:
	var a := _selected_assembly()
	if a == null or index < 0 or index >= bind_list.item_count:
		notify("无法删除参数：当前没有选中结构组。", true)
		return
	var before := [Ops.snapshot(a)]
	var param := str(bind_list.get_item_metadata(index))
	a.unexpose(param)
	ops.commit("删除%s的参数「%s」" % [Ops.describe([a]), param], [a], before)
	_update_assembly_panel()

# ── real-window verification ──────────────────────────────────────────────────

func _capture(spec: String) -> void:
	var parts := spec.split(",")
	var scene := parts[0]
	var out := parts[1]
	var select_path := parts[2] if parts.size() > 2 else ""
	var view := parts[3] if parts.size() > 3 else "3d"
	var ei := EditorInterface
	while ei.get_resource_filesystem().is_scanning():
		await get_tree().process_frame
	# Let the editor finish restoring last session's scene tabs first.
	var settle := 0
	while settle < 600 and (ei.get_open_scenes().is_empty() or ei.get_open_scenes() == PackedStringArray([""])):
		settle += 1
		await get_tree().process_frame
	for i in 60:
		await get_tree().process_frame
	# A scene restored from the last session keeps its old camera: close it first, then
	# write the framing state, then open it fresh.
	if scene in ei.get_open_scenes():
		ei.open_scene_from_path(scene)
		for i in 20:
			await get_tree().process_frame
		ei.close_scene()
		for i in 20:
			await get_tree().process_frame
	if not view.begins_with("auto"):
		_frame_editor_camera(scene)
	var t0 := Time.get_ticks_msec()
	for attempt in 5:
		ei.open_scene_from_path(scene)
		for i in 40:
			await get_tree().process_frame
		var current := ei.get_edited_scene_root()
		if current and current.scene_file_path == scene:
			break
	print("ARCHBUILDER_OPEN_MS %d" % (Time.get_ticks_msec() - t0))
	if view.begins_with("auto"):
		# As a user opens it: no prepared camera, no selection; the plugin frames it.
		ei.set_main_screen_editor("3D" if view == "auto" else "2D")
		for i in 150:
			await get_tree().process_frame
		if view == "autofit":
			plan._sync_view()
			var z0: float = plan.zoom / PlanView.PX
			var fitted: bool = await plan.frame_view(true)
			for i in 30:
				await get_tree().process_frame
			plan._sync_view()
			print("ARCHBUILDER_FIT2D ok=%s zoom %.3f -> %.3f" % [str(fitted), z0, plan.zoom / PlanView.PX])
		var cam := ei.get_editor_viewport_3d(0).get_camera_3d()
		var s3: Node3D = plan.find_structure()
		var box := structure_aabb(s3) if s3 else AABB()
		var looking := s3 != null and structure_in_view(s3) and cam != null and box.size != Vector3.ZERO
		await RenderingServer.frame_post_draw
		var shot := ei.get_base_control().get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		var e := shot.save_jpg(ProjectSettings.globalize_path(out), 0.86)
		print("ARCHBUILDER_EDITOR_CAPTURE %s %s view=%s centre_in_3d_view=%s plan_in_2d_view=%s" % [out, error_string(e), view, str(looking), str(plan.plan_in_view())])
		get_tree().quit()
		return
	var root := ei.get_edited_scene_root()
	var target: Node = root
	if root:
		var walls := root.find_children("*", "", true, true).filter(func(n): return LevelStructure3D.is_wall(n))
		if select_path != "" and root.has_node(select_path):
			target = root.get_node(select_path)
		elif not walls.is_empty():
			target = walls[0]
	ei.set_main_screen_editor("3D")
	_select(target)
	var vp3 := ei.get_editor_viewport_3d(0)
	if vp3:
		vp3.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# Bring the "关卡结构" dock tab to the front (the dock may sit inside a wrapper).
	var page: Node = dock
	while page != null and page.get_parent() != null and not (page.get_parent() is TabContainer):
		page = page.get_parent()
	if page != null and page.get_parent() is TabContainer:
		(page.get_parent() as TabContainer).current_tab = page.get_index()
	for i in 60:
		await get_tree().process_frame
	var report := "selected=%s" % (target.name if target else "none")
	if view == "2d":
		ei.set_main_screen_editor("2D")
		for i in 30:
			await get_tree().process_frame
		plan.refresh()
		update_overlays()
		for i in 20:
			await get_tree().process_frame
		report += " plan_items=%d handles_target=%s" % [plan.items.size(), str(_handles(target))]
		report += " " + await _pick_2d_test("PierW1")
	elif view == "box":
		ei.set_main_screen_editor("2D")
		for i in 30:
			await get_tree().process_frame
		plan.refresh()
		await plan.frame_view(true)
		for i in 20:
			await get_tree().process_frame
		report += " " + await _box_2d_test(out.get_basename() + "_drag.jpg")
	elif view == "ui":
		# Pictures of the plugin's own panels, state by state: <out base>_structure_NN_*.png
		# and <out base>_env_NN_*.png.
		var base := out.get_basename()
		report += " ui_shots=%d" % (await _tour_structure(base + "_structure"))
	elif view == "uicheck":
		if is_instance_valid(context_host): context_host.select_provider("structure", "截图"); UiCapture.raise_dock(context_host)
		for i in 20:
			await get_tree().process_frame
		await _tour_checks(_structure(), _scroll)
		await _tour_history(_structure())
	elif view == "pick":
		report += " " + await _pick_test(vp3)
	# Swap tab timing: switch away and back (was ~0.9 s per switch before the queue fix).
	var swap := Time.get_ticks_msec()
	if view != "2d" and view != "box":
		ei.set_main_screen_editor("Script")
		await get_tree().process_frame
		ei.set_main_screen_editor("3D")
		await get_tree().process_frame
	report += " swap_ms=%d" % (Time.get_ticks_msec() - swap)
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := ei.get_base_control().get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var err := img.save_jpg(ProjectSettings.globalize_path(out), 0.86)
	print("ARCHBUILDER_EDITOR_CAPTURE %s %s %s" % [out, error_string(err), report])
	get_tree().quit()

## The "关卡结构" dock in each state worth looking at; returns how many pictures were saved.
func _tour_structure(base: String) -> int:
	var shots := 0
	var sel_before: Array = EditorInterface.get_selection().get_selected_nodes().duplicate()
	var s := _structure()
	var scroll := _scroll
	if is_instance_valid(context_host): context_host.select_provider("structure", "截图"); UiCapture.raise_dock(context_host)
	for i in 20:
		await get_tree().process_frame
	if s != null:
		# Real-input checks and the History names first: they need the editor untouched by the later shots.
		await _tour_checks(s, scroll)
		await _tour_history(s)
		EditorInterface.get_selection().clear()
		for n in sel_before:
			if is_instance_valid(n):
				EditorInterface.get_selection().add_node(n)
		_update_info()
		for i in 10:
			await get_tree().process_frame
	scroll.scroll_vertical = 0
	await UiCapture.shot(dock, base + "_00_top.png")
	shots += 1
	if s == null:
		await UiCapture.shot(dock, base + "_01_empty.png")
		return shots + 1
	# Structure tab: "wall" pending, the preview turning.
	_set_segment(0)
	tiles["wall"].button_pressed = true
	for i in 45:
		await get_tree().process_frame
	await _tour_scroll_to(scroll, segment_row)
	await UiCapture.shot(dock, base + "_01_pending_wall.png")
	shots += 1
	await _tour_scroll_to(scroll, add_btn, true)
	await UiCapture.shot(dock, base + "_02_add_button.png")
	shots += 1
	# Markers tab: trigger.
	_set_segment(1)
	tiles["trigger"].button_pressed = true
	for i in 45:
		await get_tree().process_frame
	await _tour_scroll_to(scroll, segment_row)
	await UiCapture.shot(dock, base + "_03_pending_trigger.png")
	shots += 1
	# Catalog tab: a piece of furniture.
	_set_segment(2)
	for i in category.item_count:
		if str(category.get_item_metadata(i)) == "Tables":
			category.select(i)
	_refresh()
	if items.item_count > 0:
		items.select(0)
		_on_catalog_selected(0)
	for i in 60:
		await get_tree().process_frame
	await _tour_scroll_to(scroll, segment_row)
	await UiCapture.shot(dock, base + "_04_pending_catalog.png")
	shots += 1
	await _tour_scroll_to(scroll, add_btn, true)
	await UiCapture.shot(dock, base + "_05_catalog_add.png")
	shots += 1
	# Two pieces selected: the grouping section opens.
	_set_segment(0)
	var two: Array = []
	for n in s.find_children("*", "Node3D", true, true):
		if LevelStructure3D.is_wall(n) and two.size() < 2:
			two.append(n)
	EditorInterface.get_selection().clear()
	for n in two:
		EditorInterface.get_selection().add_node(n)
	_update_info()
	for i in 20:
		await get_tree().process_frame
	await _tour_scroll_to(scroll, group_fold, true)
	await UiCapture.shot(dock, base + "_06_group.png")
	shots += 1
	# 2D tab with a pending wall: the dashed footprint.
	_set_segment(0)
	tiles["wall"].button_pressed = true
	for i in 10:
		await get_tree().process_frame
	_open_plan()
	for i in 40:
		await get_tree().process_frame
	update_overlays()
	print("TOUR_GHOST pending=%s ghost=%s label=%s outline=%s" % [str(pending.get("kind", "")), str(plan.ghost), plan.ghost_label, str(preview.outline())])
	await UiCapture.shot(EditorInterface.get_base_control(), base + "_07_2d_ghost.png")
	shots += 1
	shots += await _tour_kinds(scroll, base)
	shots += await _tour_narrow(scroll, base)
	# Back to how it was.
	_set_segment(0)
	EditorInterface.set_main_screen_editor("3D")
	EditorInterface.get_selection().clear()
	for n in sel_before:
		if is_instance_valid(n):
			EditorInterface.get_selection().add_node(n)
	_update_info()
	for i in 10:
		await get_tree().process_frame
	return shots

## Scroll the dock so `target` is at the top, or (bottom) at the bottom edge of the visible area.
func _tour_scroll_to(scroll: ScrollContainer, target: Control, bottom := false) -> void:
	for i in 3:
		await get_tree().process_frame
	if bottom:
		scroll.ensure_control_visible(target)
	else:
		UiCapture.scroll_to(scroll, target)

## Click a piece's plan outline in the 2D tab like a user and report the selection.
func _pick_2d_test(piece_name: String) -> String:
	var target: Dictionary = {}
	for it in plan.items:
		if it.node.name == piece_name:
			target = it
	var vp2 := EditorInterface.get_editor_viewport_2d()
	if target.is_empty() or target.outline.is_empty() or vp2 == null:
		return "pick2d=no-target"
	plan._sync_view()
	var centre := Vector2.ZERO
	for p in target.outline:
		centre += p
	centre /= float(target.outline.size())
	var container := vp2.get_parent() as Control
	var at: Vector2 = container.get_global_rect().position + plan.to_screen(centre)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		Input.parse_input_event(ev)
		for i in 4:
			await get_tree().process_frame
	update_overlays()
	for i in 12:
		await get_tree().process_frame
	var screen := "2D" if plan.in_2d else "other"
	var picked: Array = EditorInterface.get_selection().get_selected_nodes().map(func(n): return str(n.name))
	return "pick2d=%s still_in=%s" % [",".join(picked), screen]

## Box select in the 2D tab with real mouse events: nothing is selected while the button is
## held, the release selects, a release that never arrives ends the drag, a click on empty
## plan clears the selection.
func _box_2d_test(drag_shot: String) -> String:
	var vp2 := EditorInterface.get_editor_viewport_2d()
	if vp2 == null or plan.items.is_empty():
		return "box2d=no-plan"
	plan._sync_view()
	var container := vp2.get_parent() as Control
	var origin: Vector2 = container.get_global_rect().position
	var view := Rect2(Vector2.ZERO, container.size).grow(-48.0)  # clear of the rulers and scroll bars
	# An empty press point on the left edge, clear of the zoom buttons and the help card.
	var from := Vector2.INF
	for f in [0.3, 0.4, 0.5, 0.6, 0.2]:
		var c := Vector2(view.position.x, view.position.y + view.size.y * f)
		if from == Vector2.INF and plan._pick(c).is_empty():
			from = c
	if from == Vector2.INF:
		return "box2d=no-empty-point"
	var to: Vector2 = view.end
	plan._select([])
	for i in 6:
		await get_tree().process_frame
	var before: int = plan.selected.size()
	await _mouse(origin + from, true, true)
	for k in 8:
		await _mouse(origin + from.lerp(to, float(k + 1) / 8.0), true)
	var during: int = plan.selected.size()
	var banding: bool = plan.drag.get("mode", "") == "box" and plan.drag.moved
	update_overlays()
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var shot := EditorInterface.get_base_control().get_viewport().get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	shot.save_jpg(ProjectSettings.globalize_path(drag_shot), 0.86)
	var expected: int = plan._box_hits(Rect2(plan.to_plan(from), Vector2.ZERO).expand(plan.to_plan(to)), false).size()
	await _mouse(origin + to, false, true)
	for i in 12:
		await get_tree().process_frame
	var after: int = plan.selected.size()
	var in_editor: int = EditorInterface.get_selection().get_selected_nodes().size()
	# The button comes up where the 2D view cannot see it: the next free move ends the drag.
	await _mouse(origin + from, true, true)
	await _mouse(origin + from.lerp(to, 0.5), true)
	await _mouse(origin + from.lerp(to, 0.6), false)
	var lost_ended: bool = plan.drag.is_empty() and plan.selected.size() == after
	await _mouse(origin + from, true, true)
	await _mouse(origin + from, false, true)
	for i in 12:
		await get_tree().process_frame
	return "box2d before=%d during=%d banding=%s after=%d expected=%d editor=%d lost_release_ended=%s click_empty=%d still_in=%s" % [
		before, during, str(banding), after, expected, in_editor, str(lost_ended), plan.selected.size(), "2D" if plan.in_2d else "other"]

## One real mouse event at a screen point: a press / release (button = true) or a move with
## the left button held or free.
func _mouse(at: Vector2, held: bool, button := false) -> void:
	var ev: InputEventMouse
	if button:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = held
		ev = mb
	else:
		ev = InputEventMouseMotion.new()
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	ev.position = at
	ev.global_position = at
	Input.parse_input_event(ev)
	for i in 3:
		await get_tree().process_frame

## Click the middle of the 3D viewport like a user and report what the editor selected.
func _pick_test(vp3: SubViewport) -> String:
	var container := vp3.get_parent() as Control if vp3 else null
	if container == null:
		return "pick=no-viewport"
	EditorInterface.get_selection().clear()
	await get_tree().process_frame
	var adopted := Adopt.sweep(EditorInterface.get_edited_scene_root())
	var centre := container.get_global_rect().get_center()
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = centre
		ev.global_position = centre
		Input.parse_input_event(ev)
		for i in 4:
			await get_tree().process_frame
	for i in 10:
		await get_tree().process_frame
	var picked: Array = EditorInterface.get_selection().get_selected_nodes().map(func(n): return "%s(%s)" % [n.name, n.get_script().resource_path.get_file() if n.get_script() else n.get_class()])
	return "late_adopted=%d pick=%s" % [adopted, ",".join(picked) if not picked.is_empty() else "none"]

## The editor restores each scene's 3D camera from .godot/editor/<scene>-editstate-<md5>.cfg.
## Writing that state before opening frames the whole structure from above at 3/4 view.
func _frame_editor_camera(scene: String) -> void:
	var packed := load(scene) as PackedScene
	if packed == null:
		return
	var probe := packed.instantiate()
	var center := Vector3(16, 0, 16)
	var span := 16.0
	var box2 := Rect2(0, 0, 32, 32)
	if probe is LevelStructure3D:
		var lot: Dictionary = probe.derive_lot()
		if not lot.floors.is_empty():
			var box := Rect2(Vector2(lot.floors[0]), Vector2.ONE)
			for c: Vector2i in lot.floors:
				box = box.merge(Rect2(Vector2(c), Vector2.ONE))
			center = Vector3(box.get_center().x, 0.0, box.get_center().y)
			span = maxf(box.size.x, box.size.y)
			box2 = box
	probe.free()
	# Start from the state the editor itself saved (complete keys), override only the camera.
	var file := "res://.godot/editor/%s-editstate-%s.cfg" % [scene.get_file(), scene.md5_text()]
	var state := ConfigFile.new()
	state.load(file)
	var three: Dictionary = state.get_value("editor_states", "3D", {})
	var views: Array = three.get("viewports", [{}])
	if views.is_empty():
		views.append({})
	var v: Dictionary = views[0]
	v["position"] = center
	v["distance"] = span * 1.6
	v["x_rotation"] = 0.95
	v["y_rotation"] = 0.0
	v["orthogonal"] = false
	v["view_type"] = 0
	views[0] = v
	three["viewports"] = views
	three["viewport_mode"] = 1
	state.set_value("editor_states", "3D", three)
	# 2D tab: frame the plan (PlanView.PX canvas pixels per metre) in a ~1280 x 560 view.
	var two: Dictionary = state.get_value("editor_states", "2D", {})
	var z := minf(1240.0 / (box2.size.x * PlanView.PX + 80.0), 380.0 / (box2.size.y * PlanView.PX + 80.0))
	two["zoom"] = z
	two["ofs"] = box2.get_center() * PlanView.PX - Vector2(620, 250) / z
	state.set_value("editor_states", "2D", two)
	state.save(file)

# ── acceptance tour: previews of every piece, narrow dock, real-input checks, undo names ──

## One preview picture per plan kind and per sample catalog piece, with its size reading and fit.
func _tour_kinds(scroll: ScrollContainer, base: String) -> int:
	var shots := 0
	var jobs: Array = []
	for t in STRUCTURE_TILES:
		jobs.append([0, t[1], null])
	for t in MARKER_TILES:
		jobs.append([1, t[1], null])
	for id in ["SmartWall3D", "RecipeTable", "RecipeBench", "RecipeBankerLamp", "RecipeGothicRoseWindow", "RecipeBed", "RecipeBookshelf", "RecipePottedPlant"]:
		for e in catalog.items:
			if e.id == id:
				jobs.append([2, "component", e])
	for job in jobs:
		_set_segment(job[0])
		if job[2] == null:
			tiles[job[1]].button_pressed = true
		else:
			_set_pending({"kind": "component", "entry": job[2], "label": entry_label(job[2])}, false)
		for i in 30:
			await get_tree().process_frame
		var tag: String = job[1] if job[2] == null else str(job[2].id)
		var a: Rect2 = preview.screen_extent()
		for i in 10:
			await get_tree().process_frame
		var b: Rect2 = preview.screen_extent()
		var u := a.merge(b)
		var inside := u.size == Vector2.ZERO or Rect2(0, 0, 1, 1).encloses(u.grow(-0.001))
		print("TOUR_KIND %s subject=%s size='%s' title='%s' extent=(x %.2f..%.2f, y %.2f..%.2f) centre=(%.2f,%.2f) inside=%s" % [tag, str(preview.has_subject()), preview.size_label.text, preview.title_label.text, u.position.x, u.end.x, u.position.y, u.end.y, u.get_center().x, u.get_center().y, str(inside)])
		scroll.ensure_control_visible(preview)
		await get_tree().process_frame
		await UiCapture.shot(preview, "%s_10_kind_%s.png" % [base, tag])
		shots += 1
	_set_segment(0)
	return shots

## Dock squeezed to about 280 logical px: the real dock is lent to a narrow holder panel for the
## shots (the dock's own width is set by the editor layout), then put back where it was.
func _tour_narrow(scroll: ScrollContainer, base: String) -> int:
	var parent := dock.get_parent()
	var index := dock.get_index()
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override("panel", ToolTheme.box(Color("282828"), 0, Vector4.ZERO))
	holder.z_index = 100
	var width := 280.0 * EditorInterface.get_editor_scale()
	holder.custom_minimum_size = Vector2(width, 900)
	holder.size = Vector2(width, 900)
	holder.position = Vector2(40, 40)
	parent.remove_child(dock)
	holder.add_child(dock)
	EditorInterface.get_base_control().add_child(holder)
	for i in 12:
		await get_tree().process_frame
	print("TOUR_NARROW dock_w %.0f (logical %.0f at scale %.2f)" % [dock.size.x, dock.size.x / EditorInterface.get_editor_scale(), EditorInterface.get_editor_scale()])
	var shots := 0
	_set_segment(0)
	tiles["wall"].button_pressed = true
	for i in 30:
		await get_tree().process_frame
	scroll.scroll_vertical = 0
	await UiCapture.shot(holder, base + "_20_narrow_wall.png")
	shots += 1
	_set_segment(1)
	tiles["trigger"].button_pressed = true
	for i in 30:
		await get_tree().process_frame
	await UiCapture.shot(holder, base + "_21_narrow_marker.png")
	shots += 1
	_set_segment(2)
	_refresh()
	if items.item_count > 0:
		items.select(0)
		_on_catalog_selected(0)
	for i in 30:
		await get_tree().process_frame
	scroll.scroll_vertical = 0
	await UiCapture.shot(holder, base + "_22_narrow_catalog.png")
	shots += 1
	_set_segment(0)
	holder.remove_child(dock)
	parent.add_child(dock)
	parent.move_child(dock, index)
	holder.queue_free()
	for i in 12:
		await get_tree().process_frame
	return shots

## One whole click, delivered to the window's viewport as the OS would (Input.parse_input_event is
## dropped while the real mouse is outside the editor window). Move, press and release go out in
## the same frame: with frames in between, events of the real mouse can land inside the click.
func _t_press_release(at: Vector2, dbl := false) -> void:
	var win := get_tree().root
	win.notification(1010)  # NOTIFICATION_VP_MOUSE_ENTER
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	win.push_input(mv)
	for pressed in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = pressed
		mb.double_click = dbl and pressed
		mb.position = at
		mb.global_position = at
		mb.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		win.push_input(mb)
	for i in 3:
		await get_tree().process_frame

func _t_click(c: Control, dbl := false, at := Vector2.INF) -> void:
	(_scroll).ensure_control_visible(c)
	for i in 4:
		await get_tree().process_frame
	var pos := c.get_global_rect().get_center() if at == Vector2.INF else at
	# A Button ignores a press unless it is hovered, and a native window works hover out from the
	# real cursor, which is somewhere else during a capture: tell the target it is hovered. Which
	# control receives the click is still decided by the viewport from the click position.
	c.notification(Control.NOTIFICATION_MOUSE_ENTER)
	await _t_press_release(pos)
	if dbl:
		await _t_press_release(pos, true)
	if is_instance_valid(c):
		c.notification(Control.NOTIFICATION_MOUSE_EXIT)
	for i in 6:
		await get_tree().process_frame

func _authored_count(root: Node) -> int:
	return root.find_children("*", "", true, true).size()

func _plan_rect(pts: PackedVector2Array) -> Rect2:
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	return r

## Real mouse / key events on the dock; one line TOUR_STRUCTURE_CHECK; scene put back by undo.
func _tour_checks(s: Node3D, scroll: ScrollContainer) -> void:
	var root := EditorInterface.get_edited_scene_root()
	var ur := EditorInterface.get_editor_undo_redo()
	var hist := ur.get_history_undo_redo(ur.get_object_history_id(root))
	var n0 := _authored_count(root)
	var r := PackedStringArray()
	# Synthetic events only reach the GUI while the viewport believes the mouse is inside it
	# (the real mouse may be elsewhere during a capture): tell it so, as the OS would.
	get_tree().root.notification(1010)  # NOTIFICATION_VP_MOUSE_ENTER
	EditorInterface.get_selection().clear()
	EditorInterface.set_main_screen_editor("3D")
	if is_instance_valid(context_host): context_host.select_provider("structure", "截图"); UiCapture.raise_dock(context_host)
	_set_segment(0)
	for i in 20:
		await get_tree().process_frame
	# 1. single click = preview only
	await _t_click(tiles["wall"])
	r.append("click1: nodes_same=%s pending=%s preview=%s pressed=%s" % [str(_authored_count(root) == n0), str(pending.get("kind", "")), str(preview.has_subject()), str(tiles["wall"].button_pressed)])
	# 2. click again = cancel
	await _t_click(tiles["wall"])
	r.append("click2: pending_empty=%s preview_cleared=%s pressed=%s" % [str(pending.is_empty()), str(not preview.has_subject()), str(tiles["wall"].button_pressed)])
	# 3. Esc cancels (focus stays on the tile that was clicked)
	await _t_click(tiles["column"])
	var had := str(pending.get("kind", ""))
	var focus_owner := get_viewport().gui_get_focus_owner()
	var focus_at_esc := "none" if focus_owner == null else ("dock" if dock.is_ancestor_of(focus_owner) else str(focus_owner.get_path()).right(60))
	if focus_at_esc != "dock":
		# Right after start-up the script editor can take the focus back a few frames after the click.
		tiles["column"].grab_focus()
		focus_at_esc = "dock (taken back from %s)" % focus_at_esc
		await get_tree().process_frame
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	get_tree().root.push_input(esc)
	for i in 6:
		await get_tree().process_frame
	var esc_up := InputEventKey.new()
	esc_up.keycode = KEY_ESCAPE
	esc_up.physical_keycode = KEY_ESCAPE
	get_tree().root.push_input(esc_up)
	for i in 3:
		await get_tree().process_frame
	r.append("esc: had=%s focus=%s now_empty=%s pressed=%s" % [had, focus_at_esc, str(pending.is_empty()), str(tiles["column"].button_pressed)])
	# 4. double click adds, selects, lands at the landing point, one undo
	var c := _spawn_point(s)
	var h0 := hist.get_history_count()
	await _t_click(tiles["wall"], true)
	var after := _authored_count(root)
	var sel: Array = EditorInterface.get_selection().get_selected_nodes()
	var added: Node = sel[0] if sel.size() == 1 else null
	var land := false
	var ghost_ok := false
	if added != null and "start_point" in added:
		var o := Ops.relative(s, added).origin
		land = Vector2(o.x, o.z).distance_to(c) < 0.05
	r.append("dbl: added=%d type=%s selected=%s landed=%s pending_empty=%s pressed=%s actions=%d name='%s'" % [after - n0, str(added.get_script().resource_path.get_file()) if added else "none", str(added != null), str(land), str(pending.is_empty()), str(tiles["wall"].button_pressed), hist.get_history_count() - h0, hist.get_action_name(hist.get_history_count() - 1) if hist.get_history_count() > h0 else ""])
	hist.undo()
	for i in 4:
		await get_tree().process_frame
	r.append("undo1: nodes_back=%s" % str(_authored_count(root) == n0))
	# ghost vs landed footprint
	EditorInterface.get_selection().clear()
	await _t_click(tiles["floor"])
	var ghost_rect := _plan_rect(plan.ghost) if plan.ghost.size() >= 3 else Rect2()
	await _t_click(add_btn)
	var fl: Array = EditorInterface.get_selection().get_selected_nodes()
	plan.refresh()
	if fl.size() == 1:
		for it in plan.items:
			if it.node == fl[0]:
				var fr := _plan_rect(it.outline)
				ghost_ok = fr.position.distance_to(ghost_rect.position) < 0.06 and fr.size.distance_to(ghost_rect.size) < 0.06
	r.append("main_btn_floor: added=%d ghost_matches_result=%s" % [_authored_count(root) - n0, str(ghost_ok)])
	hist.undo()
	for i in 4:
		await get_tree().process_frame
	# 5. main button adds a catalog piece
	await _t_click(segment_buttons[2])
	for i in category.item_count:
		if str(category.get_item_metadata(i)) == "Tables":
			category.select(i)
	_refresh()
	await _t_click(items, false, items.get_global_rect().position + items.get_item_rect(0).get_center())
	var pend_cat := str(pending.get("kind", ""))
	var landing := where_label.text
	await _t_click(add_btn)
	var cat_sel: Array = EditorInterface.get_selection().get_selected_nodes()
	r.append("catalog: pending=%s added=%d selected=%s landing='%s'" % [pend_cat, _authored_count(root) - n0, str(cat_sel.size() == 1), landing])
	hist.undo()
	for i in 4:
		await get_tree().process_frame
	r.append("undo_cat: nodes_back=%s" % str(_authored_count(root) == n0))
	# 6. "去 2D 里画"
	await _t_click(segment_buttons[1])
	await _t_click(tiles["trigger"])
	await _t_click(draw_btn)
	for i in 20:
		await get_tree().process_frame
	r.append("draw2d: in_2d=%s tool=%s" % [str(plan.in_2d), str(plan.tool)])
	plan.set_tool("select")
	EditorInterface.set_main_screen_editor("3D")
	_set_segment(0)
	print("TOUR_STRUCTURE_CHECK " + " | ".join(r) + " | scene_restored=%s" % str(_authored_count(root) == n0))

## Names of the actions made after the one that was current at `from` (a redo branch is dropped by a new action).
func _hist_names(hist: UndoRedo, from: int) -> String:
	var out := PackedStringArray()
	for i in range(from + 1, hist.get_current_action() + 1):
		out.append(hist.get_action_name(i))
	return " / ".join(out)

func _key_ev(code: int, ctrl := false, shift := false) -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = code
	k.physical_keycode = code
	k.pressed = true
	k.ctrl_pressed = ctrl
	k.shift_pressed = shift
	return k

func _plan_mouse(at: Vector2, pressed: bool, ctrl := false) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = pressed
	mb.ctrl_pressed = ctrl
	mb.position = at
	mb.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	plan.input(mb)

func _plan_drag(from: Vector2, to: Vector2) -> void:
	_plan_mouse(from, true)
	for k in 4:
		var mv := InputEventMouseMotion.new()
		mv.position = from.lerp(to, float(k + 1) / 4.0)
		mv.button_mask = MOUSE_BUTTON_MASK_LEFT
		plan.input(mv)
	_plan_mouse(to, false)

func _plan_item(n: Node) -> Dictionary:
	for it in plan.items:
		if it.node == n:
			return it
	return {}

func _log_hist(hist: UndoRedo, op: String, from: int) -> void:
	print("TOUR_HISTORY %s => %s" % [op, _hist_names(hist, from)])

## Every plan / dock operation once; prints the History names (TOUR_HISTORY lines), then undoes all.
func _tour_history(s: Node3D) -> void:
	var root := EditorInterface.get_edited_scene_root()
	var ur := EditorInterface.get_editor_undo_redo()
	var hist := ur.get_history_undo_redo(ur.get_object_history_id(root))
	var h0 := hist.get_current_action()
	var n0 := _authored_count(root)
	EditorInterface.set_main_screen_editor("2D")
	for i in 20:
		await get_tree().process_frame
	plan.refresh()
	await plan.frame_view(true)
	for i in 20:
		await get_tree().process_frame
	plan._sync_view()
	var m := hist.get_current_action()
	var w: Node3D = ops.add_wall(s, Vector2(30, 28), Vector2(34, 28))
	_log_hist(hist, "添加墙", m)
	m = hist.get_current_action()
	var f: Node3D = ops.add_floor(s, Rect2(Vector2(24, 24), Vector2(4, 4)))
	_log_hist(hist, "添加地面", m)
	m = hist.get_current_action()
	var col: Node3D = ops.add_column(s, Vector2(36, 28))
	_log_hist(hist, "添加柱", m)
	m = hist.get_current_action()
	var tr: Node3D = ops.add_trigger(s, Rect2(Vector2(26, 31), Vector2(2, 2)))
	_log_hist(hist, "添加触发器", m)
	plan.refresh()
	await get_tree().process_frame
	plan._select([f])
	var fit := _plan_item(f)
	var cen := _plan_rect(fit.outline).get_center()
	m = hist.get_current_action()
	_plan_drag(plan.to_screen(cen), plan.to_screen(cen) + Vector2(60, 0))
	_log_hist(hist, "拖动地面本体", m)
	plan.refresh()
	plan._select([w])
	var wit := _plan_item(w)
	var hp := Vector2.ZERO
	if not wit.handles.is_empty():
		hp = wit.handles[wit.handles.size() - 1].position
	m = hist.get_current_action()
	_plan_drag(plan.to_screen(hp), plan.to_screen(hp) + Vector2(70, 0))
	_log_hist(hist, "拖墙端手柄", m)
	plan._select([w])
	m = hist.get_current_action()
	plan.input(_key_ev(KEY_RIGHT))
	_log_hist(hist, "方向键微移", m)
	m = hist.get_current_action()
	plan.input(_key_ev(KEY_R))
	_log_hist(hist, "R 旋转", m)
	m = hist.get_current_action()
	plan.input(_key_ev(KEY_R, false, true))
	_log_hist(hist, "Shift+R 反向旋转", m)
	plan.refresh()
	wit = _plan_item(w)
	var mid: Vector2 = (wit.outline[0] + wit.outline[2]) * 0.5 if wit.outline.size() >= 3 else Vector2.ZERO
	plan.set_tool("door")
	m = hist.get_current_action()
	_plan_mouse(plan.to_screen(mid), true)
	_plan_mouse(plan.to_screen(mid), false)
	_log_hist(hist, "门工具单击墙", m)
	plan.set_tool("window")
	m = hist.get_current_action()
	_plan_mouse(plan.to_screen(mid), true)
	_plan_mouse(plan.to_screen(mid), false)
	_log_hist(hist, "窗工具单击墙", m)
	plan.set_tool("select")
	plan.refresh()
	plan._select([f])
	fit = _plan_item(f)
	var fr := _plan_rect(fit.outline)
	var edge_mid := Vector2(fr.position.x + fr.size.x * 0.25, fr.position.y + 0.25)
	m = hist.get_current_action()
	_plan_mouse(plan.to_screen(edge_mid), true, true)
	_plan_mouse(plan.to_screen(edge_mid), false, true)
	_log_hist(hist, "Ctrl+单击地面边（加顶点）", m)
	print("TOUR_VERTEX floor_outline=%s click=%s" % [str(fit.outline), str(edge_mid)])
	plan.refresh()
	fit = _plan_item(f)
	if not fit.handles.is_empty():
		var hv: Vector2 = fit.handles[0].position
		m = hist.get_current_action()
		_plan_mouse(plan.to_screen(hv), true, true)
		_plan_mouse(plan.to_screen(hv), false, true)
		_log_hist(hist, "Ctrl+单击顶点（删顶点）", m)
	plan._select([col])
	m = hist.get_current_action()
	plan.input(_key_ev(KEY_D, true))
	_log_hist(hist, "Ctrl+D 复制", m)
	m = hist.get_current_action()
	plan.input(_key_ev(KEY_DELETE))
	_log_hist(hist, "Delete 删除", m)
	m = hist.get_current_action()
	var asm: Node3D = ops.group_into_assembly(s, [tr, col])
	_log_hist(hist, "组合选中", m)
	_select(asm)
	_update_info()
	for i in 6:
		await get_tree().process_frame
	if bind_member.item_count > 0 and bind_property.item_count > 0:
		bind_name.text = "demo_param"
		m = hist.get_current_action()
		_expose_param()
		_log_hist(hist, "暴露参数", m)
		if bind_list.item_count > 0:
			m = hist.get_current_action()
			_unexpose_param(0)
			_log_hist(hist, "删除参数", m)
	else:
		print("TOUR_HISTORY expose skipped: no members/properties")
	m = hist.get_current_action()
	_add_structure_root()
	_log_hist(hist, "新建结构根", m)
	var entry: Dictionary = catalog.items[4]
	m = hist.get_current_action()
	ops.add(s, "component", Components.create_entry(entry), str(entry.id), Ops.at_plan(Vector2(20, 20)))
	_log_hist(hist, "添加目录件", m)
	var guard := 0
	while hist.has_undo() and hist.get_current_action() > h0 and guard < 80:
		hist.undo()
		guard += 1
	for i in 6:
		await get_tree().process_frame
	print("TOUR_HISTORY_RESTORE nodes_back=%s (before %d, now %d) undone=%d" % [str(_authored_count(root) == n0), n0, _authored_count(root), guard])
	plan.set_tool("select")
	EditorInterface.set_main_screen_editor("3D")


func _capture_rule(spec: String) -> void:
	var parts := spec.split(",")
	var scene := parts[0]
	var out := parts[1]
	var select_name := parts[2] if parts.size() > 2 else ""
	var ei := EditorInterface
	while ei.get_resource_filesystem().is_scanning():
		await get_tree().process_frame
	for i in 45:
		await get_tree().process_frame
	ei.open_scene_from_path(scene)
	for i in 45:
		await get_tree().process_frame
	ei.set_main_screen_editor("3D")
	var root := ei.get_edited_scene_root()
	if root != null and select_name != "":
		var matches := root.find_children(select_name, "", true, false)
		if not matches.is_empty():
			var sel := ei.get_selection()
			sel.clear()
			sel.add_node(matches[0])
	if rule_panel != null:
		rule_panel.refresh()
		if is_instance_valid(context_host): context_host.select_provider("rules", "截图"); UiCapture.raise_dock(context_host)
	for i in 15:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var shot := ei.get_base_control().get_viewport().get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	var e := shot.save_jpg(ProjectSettings.globalize_path(out), 0.88)
	print("ARCHBUILDER_RULE_CAPTURE %s %s" % [out, error_string(e)])
	get_tree().quit()


func _matches_rule_node(n: Node) -> bool:
	if not is_instance_valid(n):
		return false
	var cur: Node = n
	for _depth in 3:
		if cur == null:
			break
		var cname := str(cur.get_class())
		var scr := cur.get_script()
		var sname := str(scr.get_global_name()) if scr is Script else ""
		if sname == "WorldRuleHost" or sname == "ActiveRulesProbe3D" or cname == "WorldRuleHost":
			return true
		if cur.is_in_group(&"world_rule") or cur.has_meta(&"rule_id"):
			return true
		if rule_panel != null and rule_panel.has_method("classify_node"):
			var cls = rule_panel.classify_node(cur)
			if cls is Dictionary and not cls.is_empty():
				return true
			if cls is String and cls != "":
				return true
		cur = cur.get_parent()
	return false


func _matches_structure_node(n: Node) -> bool:
	if not is_instance_valid(n):
		return false
	var cur: Node = n
	for _depth in 3:
		if cur == null:
			break
		if cur.has_method("plan_kind") and cur.has_method("plan_outline"):
			return true
		var scr := cur.get_script()
		var sname := str(scr.get_global_name()) if scr is Script else ""
		if sname in ["AcademyLevelBase", "LevelStructure3D", "WhiteboxZoneLoader3D", "StructurePiece3D", "StructureAssembly3D", "Colonnade3D", "StructureArch3D", "StructureColumn3D", "StructureMass3D", "StructureParapet3D", "StructureRamp3D", "LevelMover3D", "LevelStation3D", "LevelAnchor3D", "LevelNote3D", "LevelTrigger3D"]:
			return true
		if sname.begins_with("Recipe") or sname.begins_with("Smart"):
			return true
		cur = cur.get_parent()
	return false
