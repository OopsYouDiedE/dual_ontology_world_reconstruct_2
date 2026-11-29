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
## Verification hook (real editor window, see docs/production/tools-guide.md):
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
const EnvDock := preload("res://addons/archbuilder/env_dock.gd")
## The demo gallery: one numbered exhibit per piece type (see world/building/gallery/).
const GALLERY := "res://world/building/gallery/StructureGallery.tscn"

var dock: Control
var category: OptionButton
var items: ItemList
var search: LineEdit
var info: Label
var piece_card: PanelContainer
var piece_title: Label
var piece_text: Label
var catalog: Dictionary
var entries: Array = []
var ops
## The "环境场" dock (field heat map, probe, time line, field sources): env_dock.gd.
var env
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
## Scenes (by scene-root instance id: unsaved scenes have no path) already checked for an unframed camera.
var _framed := {}

func _enter_tree() -> void:
	ops = Ops.new(self)
	catalog = Components.load_catalog()
	dock = _build_dock()
	add_control_to_dock(DOCK_SLOT_LEFT_BR, dock)
	gizmo = Gizmo.new(ops)
	add_node_3d_gizmo_plugin(gizmo)
	plan = PlanView.new()
	plan.setup(self, ops)
	add_child(plan)
	add_control_to_container(CONTAINER_CANVAS_EDITOR_MENU, plan.toolbar)
	env = EnvDock.new()
	env.name = "EnvDock"
	env.setup(self, ops)
	add_child(env)
	add_control_to_dock(DOCK_SLOT_LEFT_BR, env.dock)
	set_force_draw_over_forwarding_enabled()
	main_screen_changed.connect(_on_main_screen_changed)
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)
	get_tree().node_added.connect(_on_node_added)
	scene_changed.connect(func(root):
		env.reset_scene()
		_sweep.call_deferred(); _schedule_info(); _auto_frame.call_deferred(root))
	_sweep.call_deferred()
	_refresh()
	_update_info()
	for arg in OS.get_cmdline_user_args():
		# --archbuilder-env=<channel>[,<height>]: start with the field heat map + 3D slice on (captures).
		if arg.begins_with("--archbuilder-env="):
			var spec := arg.get_slice("=", 1).split(",")
			env.channel = spec[0]
			if spec.size() > 1:
				env.height = float(spec[1])
			env.overlay_2d = true
			env.slice_3d = true
		if arg.begins_with("--archbuilder-editor-capture="):
			_capture.call_deferred(arg.get_slice("=", 1))

func _exit_tree() -> void:
	var sel := EditorInterface.get_selection()
	if sel.selection_changed.is_connected(_on_selection_changed):
		sel.selection_changed.disconnect(_on_selection_changed)
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if gizmo:
		remove_node_3d_gizmo_plugin(gizmo)
	if plan:
		remove_control_from_container(CONTAINER_CANVAS_EDITOR_MENU, plan.toolbar)
		plan.toolbar.queue_free()
		plan.queue_free()
	if dock:
		remove_control_from_docks(dock)
		dock.queue_free()
	if env:
		remove_control_from_docks(env.dock)
		env.dock.queue_free()
		env.queue_free()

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
	if plan == null:
		return false
	var root := EditorInterface.get_edited_scene_root()
	if root == null or plan.find_structure() == null:
		return false
	if object.is_class("MultiNodeEdit"):
		return true  # several pieces selected: the plan must keep the mouse
	return object is Node and (object == root or root.is_ancestor_of(object))

func _forward_canvas_force_draw_over_viewport(overlay: Control) -> void:
	plan.draw(overlay)

func _forward_canvas_gui_input(event: InputEvent) -> bool:
	return plan.input(event)

## Opening the 2D tab on a structure scene with nothing selected selects the structure,
## so the plan receives clicks right away.
func _on_main_screen_changed(screen: String) -> void:
	if screen != "2D" and Time.get_ticks_msec() < plan.hold_2d_until:
		(func(): EditorInterface.set_main_screen_editor("2D")).call_deferred()
		return
	plan.in_2d = screen == "2D"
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

func _build_dock() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "关卡结构"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 6)
	scroll.add_child(root)
	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.theme_type_variation = "HintLabel"
	root.add_child(info)
	# Learn: the demo gallery (one exhibit per piece) and where the help lives.
	var learn := HBoxContainer.new()
	root.add_child(learn)
	var gallery := Button.new()
	gallery.text = "打开演示长廊"
	gallery.tooltip_text = "打开 StructureGallery.tscn：每种构件一个编号展台，带说明牌和多种参数的样例。\n在编辑器里直接拖它们的手柄试；按 F6 运行可以走进去看触发器、移动体和参数演示。"
	gallery.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gallery.pressed.connect(func():
		if not ResourceLoader.exists(GALLERY):
			notify("找不到演示长廊场景 %s。先运行 `Godot --headless --path . -s res://world/building/gallery/build_gallery.gd` 重新生成。" % GALLERY, true)
			return
		EditorInterface.open_scene_from_path(GALLERY)
		notify("已打开演示长廊：每个编号展台是一种构件，直接拖手柄试；F6 运行可走进去。"))
	learn.add_child(gallery)
	var plan_btn := Button.new()
	plan_btn.text = "去 2D 平面"
	plan_btn.tooltip_text = "切到 2D 标签，在平面图上画和拖（F1 开关帮助卡，Home 适配视图）"
	plan_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plan_btn.pressed.connect(func():
		EditorInterface.set_main_screen_editor("2D")
		plan.refresh()
		plan.frame_view.call_deferred(true))
	learn.add_child(plan_btn)
	# Selected piece: what it is and how to edit it (same text as the 2D help card).
	piece_card = PanelContainer.new()
	var card_box := VBoxContainer.new()
	piece_card.add_child(card_box)
	piece_title = Label.new()
	piece_title.add_theme_color_override("font_color", Color(1.0, 0.7, 0.28))
	card_box.add_child(piece_title)
	piece_text = Label.new()
	piece_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	piece_text.custom_minimum_size = Vector2(200, 0)
	card_box.add_child(piece_text)
	piece_card.hide()
	root.add_child(piece_card)
	_section(root, "添加构件（也可在 2D 标签里直接画）")
	var grid := GridContainer.new()
	grid.columns = 3
	root.add_child(grid)
	for spec in [["墙", "wall"], ["地面", "floor"], ["楼梯", "stair"], ["柱", "column"], ["拱", "arch"], ["柱廊", "colonnade"],
			["触发器", "trigger"], ["移动体", "mover"], ["站位", "station"], ["锚点", "anchor"], ["注释", "note"]]:
		var b := Button.new()
		b.text = "+ " + spec[0]
		b.tooltip_text = Help.text(spec[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_add_kind.bind(spec[1]))
		grid.add_child(b)
	var row := HBoxContainer.new()
	root.add_child(row)
	var rebuild := Button.new()
	rebuild.text = "重建结构"
	rebuild.tooltip_text = "把当前结构里所有构件的网格、碰撞和摘要从参数重新生成一遍（手改过的生成物会被覆盖）。画面看起来不对时用。"
	rebuild.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rebuild.pressed.connect(func():
		var s := _structure()
		if s == null:
			notify("没有可重建的结构：先打开含 LevelStructure3D 的关卡场景，或点「新建结构根」。", true)
			return
		s.rebuild_all()
		_update_info()
		notify("已重建结构「%s」。" % s.name))
	row.add_child(rebuild)
	var new_root := Button.new()
	new_root.text = "新建结构根"
	new_root.tooltip_text = "在当前场景新建 LevelStructure3D"
	new_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_root.pressed.connect(_add_structure_root)
	row.add_child(new_root)
	var group_fold := _fold(root, "组合结构", true)
	var group_row := HBoxContainer.new()
	group_fold.add_child(group_row)
	var group_btn := Button.new()
	group_btn.text = "组合选中"
	group_btn.tooltip_text = "把选中的构件放进一个新的 StructureAssembly3D"
	group_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group_btn.pressed.connect(_group_selection)
	group_row.add_child(group_btn)
	var save_btn := Button.new()
	save_btn.text = "存为组件场景"
	save_btn.tooltip_text = "把选中的结构组存成 world/assemblies/<名字>.tscn，并换成它的实例"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.pressed.connect(_save_assembly)
	group_row.add_child(save_btn)
	assembly_box = VBoxContainer.new()
	group_fold.add_child(assembly_box)
	var hint := Label.new()
	hint.text = "暴露参数：成员 + 属性 → 结构组检视器里的「参数/名字」；同名参数一起驱动"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.theme_type_variation = "HintLabel"
	assembly_box.add_child(hint)
	bind_member = OptionButton.new()
	bind_member.item_selected.connect(func(_i): _fill_properties())
	assembly_box.add_child(bind_member)
	bind_property = OptionButton.new()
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
	bind_list.custom_minimum_size = Vector2(0, 70)
	bind_list.item_activated.connect(_unexpose_param)
	bind_list.tooltip_text = "双击删除一个参数"
	assembly_box.add_child(bind_list)
	assembly_box.hide()
	var catalog_fold := _fold(root, "目录构件（家具、灯具、门…）", false)
	search = LineEdit.new()
	search.placeholder_text = "搜索构件…"
	search.clear_button_enabled = true
	search.text_changed.connect(func(_t): _refresh())
	catalog_fold.add_child(search)
	category = OptionButton.new()
	for key in catalog.get("categories", {}):
		category.add_item(str(catalog.categories[key]))
		category.set_item_metadata(category.item_count - 1, key)
	category.item_selected.connect(func(_i): _refresh())
	catalog_fold.add_child(category)
	items = ItemList.new()
	items.custom_minimum_size = Vector2(220, 200)
	items.size_flags_vertical = Control.SIZE_EXPAND_FILL
	items.item_activated.connect(func(_i): _add_component())
	catalog_fold.add_child(items)
	var add := Button.new()
	add.text = "添加到结构（双击列表项也可以）"
	add.theme_type_variation = "PrimaryButton"
	add.pressed.connect(_add_component)
	catalog_fold.add_child(add)
	return scroll

## A foldable section; returns the box its controls go in.
func _fold(parent: Control, title: String, open: bool) -> VBoxContainer:
	var fold := FoldableContainer.new()
	fold.title = title
	fold.folded = not open
	parent.add_child(fold)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	fold.add_child(box)
	return box

func _section(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", ToolTheme.MUTED)
	parent.add_child(l)

func _refresh() -> void:
	if items == null:
		return
	items.clear()
	entries.clear()
	var query := search.text.strip_edges().to_lower()
	var key = category.get_item_metadata(category.selected) if category.item_count > 0 else null
	for entry in catalog.get("items", []):
		var hit: bool = (query in str(entry.label).to_lower() or query in str(entry.id).to_lower()) if query != "" else entry.category == key
		if hit:
			entries.append(entry)
			var row := items.add_item(str(entry.label))
			items.set_item_tooltip(row, Components.production_note(entry))

## Selection changes are frequent: the dock text refreshes at most once per idle frame and
## shows the cached summary (walking the whole structure on every click made clicks lag).
func _schedule_info() -> void:
	if not _info_pending:
		_info_pending = true
		_update_info.call_deferred()

func _update_info() -> void:
	_info_pending = false
	if info == null:
		return
	var s := _structure()
	if s == null:
		info.text = "打开一个含 LevelStructure3D 的关卡场景，或点「新建结构根」。切到 2D 标签可在平面图上拖拽、吸附和绘制。"
	else:
		if s.summary == "":
			s.refresh_summary()
		var grid: float = s.editor_grid if "editor_grid" in s else 0.25
		info.text = "%s\n%s\n%s\n网格 %.2f m · 拖动时按住 Alt = 不吸附" % [s.name, s.summary, _selection_summary(), grid]
	_update_piece_card()
	_update_assembly_panel()

func _selection_summary() -> String:
	var sel: Array = EditorInterface.get_selection().get_selected_nodes()
	var counts := {}
	for n in sel:
		var label: String = "结构根" if n is LevelStructure3D else Help.of(Help.kind_of(n)).name.get_slice(" ", 0)
		counts[label] = int(counts.get(label, 0)) + 1
	if counts.is_empty():
		return "已选 0 个"
	var parts := PackedStringArray()
	for k in counts:
		parts.append("%s×%d" % [k, counts[k]])
	return "已选 %d 个：%s" % [sel.size(), "、".join(parts)]

## The selected piece's help (one piece selected inside a structure).
func _update_piece_card() -> void:
	var sel: Array = EditorInterface.get_selection().get_selected_nodes()
	var node: Node = sel[0] if sel.size() == 1 else null
	if node == null or node is LevelStructure3D or not (node is Node3D) or _structure() == null:
		piece_card.hide()
		return
	var h := Help.of(Help.kind_of(node))
	piece_title.text = "%s · %s" % [h.name, node.name]
	var lines := PackedStringArray([h.what])
	for line in h.handles + h.keys:
		lines.append("· " + line)
	lines.append("检视器：" + "、".join(h.params))
	piece_text.text = "\n".join(lines)
	piece_card.show()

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

func _add_kind(kind: String) -> void:
	var s := _structure()
	if s == null:
		notify("没有结构根，无法添加构件：先打开含 LevelStructure3D 的关卡场景，或点「新建结构根」。", true)
		return
	var c := _spawn_point(s)
	var made: Node3D
	match kind:
		"wall": made = ops.add_wall(s, c, c + Vector2(4, 0))
		"floor": made = ops.add_floor(s, Rect2(c - Vector2(2, 2), Vector2(4, 4)))
		"column": made = ops.add_column(s, c)
		"arch": made = ops.add_arch(s, c, c + Vector2(3, 0))
		"colonnade": made = ops.add_colonnade(s, c, c + Vector2(7.5, 0))
		"stair": made = ops.add_stair(s, c, c + Vector2(4, 0))
		"trigger": made = ops.add_trigger(s, Rect2(c - Vector2.ONE, Vector2(2, 2)))
		"mover": made = ops.add_mover(s, Rect2(c - Vector2(1, 0.2), Vector2(2, 0.4)))
		"station": made = ops.add_station(s, Rect2(c - Vector2(0.5, 0.5), Vector2.ONE))
		"anchor": made = ops.add_anchor(s, c)
		"note": made = ops.add_note(s, c)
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
	if node == null:
		return
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(node)
	EditorInterface.edit_node(node)
	_schedule_info()

func _add_component() -> void:
	var selected := items.get_selected_items()
	if selected.is_empty():
		notify("还没选构件：先在「目录构件」列表里点一项（可用搜索框过滤），再点添加。", true)
		return
	var s := _structure()
	if s == null:
		notify("没有结构根，无法添加构件：先打开含 LevelStructure3D 的关卡场景，或点「新建结构根」。", true)
		return
	var entry: Dictionary = entries[selected[0]]
	var instance := Components.create_entry(entry)
	if instance == null:
		notify("无法加载构件 %s（%s）：文件可能已被移动或脚本有错误，看输出面板，或改选别的构件。" % [entry.label, entry.path], true)
		return
	_select(ops.add(s, "component", instance, str(entry.id), Ops.at_plan(_spawn_point(s))))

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
	undo.create_action("新建关卡结构", UndoRedo.MERGE_DISABLE, root)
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
	for n in EditorInterface.get_selection().get_selected_nodes():
		if n is Assembly:
			return n
	return null

func _group_selection() -> void:
	var s := _structure()
	if s == null:
		notify("没有结构根，无法组合：先打开含 LevelStructure3D 的关卡场景。", true)
		return
	var nodes: Array = EditorInterface.get_selection().get_selected_nodes().filter(func(n): return n is Node3D and n != s and s.is_ancestor_of(n))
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
	var path := save_assembly_scene(a, "res://world/assemblies")
	if path == "":
		notify("保存结构组失败：看输出面板的错误信息，检查 res://world/assemblies 是否可写。", true)
		return
	EditorInterface.get_resource_filesystem().scan()
	# Replace the assembly by an instance of the saved scene (undoable).
	var packed := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	if packed == null:
		notify("已保存 %s，但重新加载失败，没有替换成实例：在文件系统面板里确认它能打开后再试。" % path, true)
		return
	var instance: Node3D = packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	instance.name = a.name
	instance.transform = a.transform
	var parent := a.get_parent()
	var index := a.get_index()
	var owned: Array = [a] + a.find_children("*", "", true, false).filter(func(n): return n.owner == root)
	var undo := get_undo_redo()
	undo.create_action("存为组件场景 %s" % path.get_file(), UndoRedo.MERGE_DISABLE, root)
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
	if a == null or bind_member.item_count == 0:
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
	if a == null or bind_member.item_count == 0 or bind_property.item_count == 0:
		notify("无法暴露参数：先选中一个含成员的结构组，再选「成员」和「属性」。", true)
		return
	var member := bind_member.get_item_text(bind_member.selected)
	var prop := bind_property.get_item_text(bind_property.selected)
	var param := bind_name.text.strip_edges()
	if param == "":
		param = prop
	var before := [Ops.snapshot(a)]
	a.expose(param, member, prop)
	ops.commit("暴露参数 %s" % param, [a], before)
	_update_assembly_panel()

func _unexpose_param(index: int) -> void:
	var a := _selected_assembly()
	if a == null:
		notify("无法删除参数：当前没有选中结构组。", true)
		return
	var before := [Ops.snapshot(a)]
	a.unexpose(str(bind_list.get_item_metadata(index)))
	ops.commit("删除参数", [a], before)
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

## Click a piece's plan outline in the 2D tab like a user and report the selection.
func _pick_2d_test(piece_name: String) -> String:
	var target: Dictionary = {}
	for it in plan.items:
		if it.node.name == piece_name:
			target = it
	var vp2 := EditorInterface.get_editor_viewport_2d()
	if target.is_empty() or vp2 == null:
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
