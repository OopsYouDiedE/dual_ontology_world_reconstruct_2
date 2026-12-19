@tool
extends VBoxContainer
## Right-side 3D Visual Prefab & Structure Browser Dock ("资产库").
## Displays baked 3D thumbnails of rooms, architectural structures, and procedural catalog items.
## Supports dragging directly onto the 3D viewport (auto-snapping to RoomPuzzleBoard3D or world)
## or directly onto the 2D RoomPuzzleBoard3D GridCanvas.

const ToolTheme := preload("res://world/building/ToolTheme.gd")
const Registry := preload("res://addons/archbuilder/prefab_browser/asset_registry.gd")
const BakerScript := preload("res://addons/archbuilder/prefab_browser/thumbnail_baker.gd")
const AddPreview := preload("res://addons/archbuilder/add_preview.gd")
const Components := preload("res://world/building/recipes/Shared/ComponentFactory.gd")


class DraggableAssetGrid extends ItemList:
	var dock_ref: Node

	func _get_drag_data(at_position: Vector2) -> Variant:
		var idx := get_item_at_position(at_position, true)
		if idx < 0 or not is_instance_valid(dock_ref):
			return null
		var raw = get_item_metadata(idx)
		if not (raw is Dictionary):
			return null
		var item: Dictionary = raw
		if item.is_empty():
			return null
		var payload: Dictionary = dock_ref.make_drag_payload(item)
		var icon := get_item_icon(idx)
		if icon != null:
			var tr := TextureRect.new()
			tr.texture = icon
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(72, 72)
			set_drag_preview(tr)
		else:
			var lbl := Label.new()
			lbl.text = "拖放：%s" % str(item.get("title", ""))
			set_drag_preview(lbl)
		dock_ref.notify_drag_started(payload)
		return payload


var placement_ctrl: Node
var _baker: Node
var _all_items: Array[Dictionary] = []
var _visible_items: Array[Dictionary] = []
var _key_to_idx: Dictionary = {}
var _placeholder_icon: ImageTexture
var _active_group := "all"
var _fuzzy: FuzzySearch

var _search: LineEdit
var _group_btns: Dictionary = {}
var _grid: DraggableAssetGrid
var _count_lbl: Label
var _preview_fold: FoldableContainer
var _preview: AddPreview


func _px(v: float) -> int:
	var s := EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	return roundi(v * s)


func setup(p_ctrl: Node) -> void:
	placement_ctrl = p_ctrl
	name = "资产库"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", _px(4))

	_placeholder_icon = _make_placeholder()
	_baker = BakerScript.new()
	_baker.name = "ThumbnailBaker"
	add_child(_baker)
	_baker.thumbnail_ready.connect(_on_thumb_ready)

	_build_ui()
	reload_index.call_deferred()


func _build_ui() -> void:
	# 1. Search + Refresh row
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", _px(4))
	add_child(top)

	_search = LineEdit.new()
	_search.placeholder_text = "搜索房间 / 建筑结构 / 构件…"
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t): _apply_filter())
	top.add_child(_search)

	var ref_btn := Button.new()
	ref_btn.text = "↻"
	ref_btn.tooltip_text = "重新扫描资产目录"
	ref_btn.pressed.connect(reload_index)
	top.add_child(ref_btn)

	# 2. Group filter tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", _px(3))
	add_child(tabs)
	for spec in [["all", "全部"], ["rooms", "房间结构"], ["catalog", "构件"], ["assemblies", "组装件"], ["scene", "交互物体"]]:
		var b := Button.new()
		b.text = spec[1]
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.button_pressed = (spec[0] == _active_group)
		b.pressed.connect(_set_group.bind(spec[0]))
		tabs.add_child(b)
		_group_btns[spec[0]] = b

	# 3. Visual Thumbnail Grid
	_grid = DraggableAssetGrid.new()
	_grid.dock_ref = self
	_grid.icon_mode = ItemList.ICON_MODE_TOP
	_grid.fixed_icon_size = Vector2i(_px(76), _px(76))
	_grid.same_column_width = true
	_grid.fixed_column_width = _px(92)
	_grid.max_columns = 0
	_grid.icon_scale = 1.0
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.item_selected.connect(_on_item_selected)
	add_child(_grid)

	# 4. Status + Hint
	_count_lbl = Label.new()
	_count_lbl.text = "拖拽卡片到 3D 视口或拼图盘 · R/右键旋转"
	_count_lbl.clip_text = true
	_count_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_count_lbl.add_theme_font_size_override("font_size", _px(10))
	_count_lbl.add_theme_color_override("font_color", Color("94a3b8"))
	add_child(_count_lbl)

	# 5. Collapsible 3D Turntable Detail Preview (collapsed by default = 0 GPU cost)
	_preview_fold = FoldableContainer.new()
	_preview_fold.title = "3D 实时转台预览"
	_preview_fold.folded = true
	add_child(_preview_fold)
	_preview = AddPreview.new()
	_preview_fold.add_child(_preview)


func reload_index() -> void:
	_all_items = Registry.build_index()
	_apply_filter()


func _set_group(g: String) -> void:
	_active_group = g
	for k in _group_btns:
		var b := _group_btns[k] as Button
		if is_instance_valid(b):
			b.set_pressed_no_signal(k == g)
	_apply_filter()


func set_dock_layout(layout: int) -> void:
	if not is_instance_valid(_grid):
		return
	if layout == EditorDock.DOCK_LAYOUT_HORIZONTAL:
		_grid.fixed_icon_size = Vector2i(_px(60), _px(60))
		_grid.fixed_column_width = _px(80)
	else:
		_grid.fixed_icon_size = Vector2i(_px(76), _px(76))
		_grid.fixed_column_width = _px(92)


func _apply_filter() -> void:
	if not is_instance_valid(_grid):
		return
	var q := _search.text.strip_edges() if is_instance_valid(_search) else ""
	_visible_items.clear()
	_key_to_idx.clear()
	_grid.clear()

	var candidates: Array[Dictionary] = []
	for item in _all_items:
		if _active_group != "all" and str(item.get("group", "")) != _active_group:
			continue
		candidates.append(item)

	var ordered: Array[Dictionary] = candidates
	if q != "" and not candidates.is_empty():
		if _fuzzy == null:
			_fuzzy = FuzzySearch.new()
			_fuzzy.case_sensitive = false
		var targets := PackedStringArray()
		for item in candidates:
			targets.append("%s %s %s" % [item.get("title", ""), item.get("id", ""), item.get("category", "")])
		var matches := _fuzzy.search_all(q, targets)
		ordered = []
		for m in matches:
			ordered.append(candidates[m.original_index])

	for item in ordered:
		var idx := _visible_items.size()
		_visible_items.append(item)
		var key := str(item.get("cache_key", ""))
		var icon: Texture2D = _baker.get_cached(key) if is_instance_valid(_baker) else null
		if icon == null:
			icon = _placeholder_icon
			if is_instance_valid(_baker) and idx < 24:
				_baker.request_thumbnail(item, idx < 12)
		var short_title := str(item.get("title", "")).left(14)
		_grid.add_item(short_title, icon)
		_grid.set_item_metadata(idx, item)
		_grid.set_item_tooltip(idx, "%s [%s]\n拖拽到 3D 视口或拼图盘（R / 右键旋转）" % [
			str(item.get("title", "")), str(item.get("category", ""))
		])
		if key != "":
			_key_to_idx[key] = idx

	if is_instance_valid(_count_lbl):
		_count_lbl.text = "共 %d 项 · 拖到 3D 视口或拼图盘 · R/右键旋转" % _visible_items.size()


func _on_thumb_ready(cache_key: String, tex: Texture2D) -> void:
	if not is_instance_valid(_grid) or not _key_to_idx.has(cache_key):
		return
	var idx: int = _key_to_idx[cache_key]
	if idx >= 0 and idx < _grid.item_count:
		_grid.set_item_icon(idx, tex)


func _on_item_selected(idx: int) -> void:
	if idx < 0 or idx >= _visible_items.size():
		return
	var item := _visible_items[idx]
	if is_instance_valid(_baker):
		_baker.request_thumbnail(item, true)
	if is_instance_valid(_preview_fold) and not _preview_fold.folded and is_instance_valid(_preview):
		var node := _make_preview_node(item)
		_preview.show_subject(node, str(item.get("title", "")), str(item.get("category", "")))


func _make_preview_node(item: Dictionary) -> Node3D:
	var kind := str(item.get("source_kind", ""))
	if kind == "scene":
		var p := str(item.get("path", ""))
		if p != "" and ResourceLoader.exists(p):
			var packed := ResourceLoader.load(p) as PackedScene
			if packed != null:
				var inst := packed.instantiate()
				if inst is Node3D:
					return inst as Node3D
				if inst != null:
					inst.free()
	elif kind == "catalog":
		var entry: Dictionary = item.get("entry", {})
		if not entry.is_empty():
			var n := Components.create_entry(entry)
			if n is Node3D:
				return n as Node3D
			if n != null:
				n.free()
	return null


func make_drag_payload(item: Dictionary) -> Dictionary:
	return {
		"kind": "prefab_room",
		"source": str(item.get("source_kind", "scene")),
		"entry_id": str(item.get("id", "Room")),
		"scene_path": str(item.get("path", "")),
		"entry": item.get("entry", {}),
		"display_name": str(item.get("title", "")),
		"structure_type": str(item.get("structure_type", "compound")),
		"piece_color": item.get("piece_color", Color("38bdf8")),
		"cells": item.get("cells", [Vector2i(0, 0)]),
		"open_edges": item.get("open_edges", []),
		"grid_hint": float(item.get("grid_hint", 1.0)),
		"rot": 0,
	}


func notify_drag_started(payload: Dictionary) -> void:
	if is_instance_valid(placement_ctrl) and placement_ctrl.has_method("begin_drag"):
		placement_ctrl.begin_drag(payload)


func _make_placeholder() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color("16202e"))
	for x in range(8, 56):
		img.set_pixel(x, 8, Color("334155"))
		img.set_pixel(x, 55, Color("334155"))
	for y in range(8, 56):
		img.set_pixel(8, y, Color("334155"))
		img.set_pixel(55, y, Color("334155"))
	return ImageTexture.create_from_image(img)
