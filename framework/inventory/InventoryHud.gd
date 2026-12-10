class_name InventoryHud
extends CanvasLayer
## Minimalist dark translucent slot bar HUD for SlotInventory.
## Runs on layer = 9 so UnifiedLevelUiLayer (layer = 10) captions stay unobstructed.

const UiTheme := preload("res://framework/ui/UiTheme.gd")
const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")
const _SlotInventory := preload("res://framework/inventory/SlotInventory.gd")

const BASE_SLOT_LABELS: Dictionary = {
	&"left_hand": "左手",
	&"right_hand": "右手",
	&"pocket": "裤兜 1×1",
}

const FLASH_DURATION := 0.65
const FULL_NOTICE_DURATION := 1.45

@export var anchor_right_side: bool = false

var _inventory: _SlotInventory = null
var _font: Font = null
var _root: Control = null
var _bar_panel: PanelContainer = null
var _bar_hbox: HBoxContainer = null
var _base_row: HBoxContainer = null
var _belt_sep: ColorRect = null
var _belt_section: VBoxContainer = null
var _belt_header: Label = null
var _belt_grid: GridContainer = null
var _bag_sep: ColorRect = null
var _bag_section: VBoxContainer = null
var _bag_header: Label = null
var _bag_grid: GridContainer = null
var _notice_label: Label = null

var _slot_cards: Dictionary = {}
var _slot_tweens: Dictionary = {}
var _notice_tween: Tween = null


func _init() -> void:
	layer = 9
	name = "InventoryHud"


func _ready() -> void:
	layer = 9
	_ensure_ui()
	_refresh_view()


func bind_inventory(inv: _SlotInventory) -> void:
	if _inventory != null and is_instance_valid(_inventory):
		if _inventory.inventory_changed.is_connected(_on_inventory_changed):
			_inventory.inventory_changed.disconnect(_on_inventory_changed)
		if _inventory.item_added.is_connected(_on_item_added):
			_inventory.item_added.disconnect(_on_item_added)
		if _inventory.container_equipped.is_connected(_on_container_equipped):
			_inventory.container_equipped.disconnect(_on_container_equipped)
		if _inventory.inventory_full.is_connected(_on_inventory_full):
			_inventory.inventory_full.disconnect(_on_inventory_full)

	_inventory = inv
	if _inventory != null and is_instance_valid(_inventory):
		_inventory.inventory_changed.connect(_on_inventory_changed)
		_inventory.item_added.connect(_on_item_added)
		_inventory.container_equipped.connect(_on_container_equipped)
		_inventory.inventory_full.connect(_on_inventory_full)

	_ensure_ui()
	_refresh_view()


func _ensure_ui() -> void:
	if _root != null:
		return

	_font = UiTheme.make_font()

	_root = Control.new()
	_root.name = "InventoryHudRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var anchor_box := VBoxContainer.new()
	anchor_box.name = "SlotBarAnchor"
	anchor_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_box.add_theme_constant_override("separation", 4)
	if anchor_right_side:
		anchor_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		anchor_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		anchor_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
		anchor_box.offset_right = -18.0
		anchor_box.offset_bottom = -14.0
	else:
		anchor_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		anchor_box.grow_horizontal = Control.GROW_DIRECTION_END
		anchor_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
		anchor_box.offset_left = 18.0
		anchor_box.offset_bottom = -14.0
	_root.add_child(anchor_box)

	_notice_label = Label.new()
	_notice_label.name = "StatusNotice"
	_notice_label.visible = false
	UiTheme.style_label(_notice_label, _font, 12, UiTheme.WARN, 3)
	anchor_box.add_child(_notice_label)

	_bar_panel = PanelContainer.new()
	_bar_panel.name = "SlotBarPanel"
	_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_panel.add_theme_stylebox_override("panel", _make_bar_style())
	anchor_box.add_child(_bar_panel)

	_bar_hbox = HBoxContainer.new()
	_bar_hbox.name = "SlotBarRow"
	_bar_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	_bar_hbox.add_theme_constant_override("separation", 8)
	_bar_panel.add_child(_bar_hbox)

	_base_row = HBoxContainer.new()
	_base_row.name = "BaseSlots"
	_base_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base_row.add_theme_constant_override("separation", 6)
	_bar_hbox.add_child(_base_row)

	_belt_sep = _make_divider()
	_bar_hbox.add_child(_belt_sep)

	_belt_section = VBoxContainer.new()
	_belt_section.name = "BeltSection"
	_belt_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_belt_section.add_theme_constant_override("separation", 3)
	_belt_section.visible = false
	_bar_hbox.add_child(_belt_section)

	_belt_header = Label.new()
	UiTheme.style_label(_belt_header, _font, 11, UiTheme.ACCENT_SOFT, 2)
	_belt_section.add_child(_belt_header)

	_belt_grid = GridContainer.new()
	_belt_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_belt_grid.add_theme_constant_override("h_separation", 5)
	_belt_grid.add_theme_constant_override("v_separation", 4)
	_belt_section.add_child(_belt_grid)

	_bag_sep = _make_divider()
	_bar_hbox.add_child(_bag_sep)

	_bag_section = VBoxContainer.new()
	_bag_section.name = "BagSection"
	_bag_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_section.add_theme_constant_override("separation", 3)
	_bag_section.visible = false
	_bar_hbox.add_child(_bag_section)

	_bag_header = Label.new()
	UiTheme.style_label(_bag_header, _font, 11, UiTheme.ACCENT_SOFT, 2)
	_bag_section.add_child(_bag_header)

	_bag_grid = GridContainer.new()
	_bag_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_grid.add_theme_constant_override("h_separation", 5)
	_bag_grid.add_theme_constant_override("v_separation", 4)
	_bag_section.add_child(_bag_grid)


func _refresh_view() -> void:
	if _root == null:
		return

	_clear_slot_cards()

	var snapshot: Dictionary = {}
	if _inventory != null and is_instance_valid(_inventory):
		snapshot = _inventory.get_slot_snapshot()

	var slots_map: Dictionary = snapshot.get("slots", {})
	var containers_map: Dictionary = snapshot.get("containers", {})

	for slot_id in _SlotInventory.BASE_SLOTS:
		var item: Dictionary = slots_map.get(slot_id, {})
		var label_text := "[%s]" % str(BASE_SLOT_LABELS.get(slot_id, String(slot_id)))
		var card := _create_slot_card(slot_id, label_text, item, false)
		_base_row.add_child(card)
		_slot_cards[slot_id] = card

	var has_belt := containers_map.has(_SlotInventory.CONTAINER_BELT)
	_belt_sep.visible = has_belt
	_belt_section.visible = has_belt
	if has_belt:
		var belt_entry: Dictionary = containers_map[_SlotInventory.CONTAINER_BELT]
		var belt_item: Dictionary = belt_entry.get("item", {})
		var belt_name: String = _ItemData.get_display_name(belt_item)
		_belt_header.text = "[腰挂]" if belt_name.is_empty() else "[腰挂 · %s]" % belt_name
		var belt_slots: Array = belt_entry.get("slot_ids", [])
		_belt_grid.columns = maxi(belt_slots.size(), 1)
		for i in range(belt_slots.size()):
			var sid := StringName(belt_slots[i])
			var slot_item: Dictionary = slots_map.get(sid, {})
			var card := _create_slot_card(sid, "挂%d" % (i + 1), slot_item, true)
			_belt_grid.add_child(card)
			_slot_cards[sid] = card

	var has_bag := containers_map.has(_SlotInventory.CONTAINER_BAG)
	_bag_sep.visible = has_bag
	_bag_section.visible = has_bag
	if has_bag:
		var bag_entry: Dictionary = containers_map[_SlotInventory.CONTAINER_BAG]
		var bag_item: Dictionary = bag_entry.get("item", {})
		var bag_name: String = _ItemData.get_display_name(bag_item)
		var bag_slots: Array = bag_entry.get("slot_ids", [])
		var grid_tag := "2×2" if bag_slots.size() == 4 else "%d格" % bag_slots.size()
		_bag_header.text = "[包 %s]" % grid_tag if bag_name.is_empty() else "[包 %s · %s]" % [grid_tag, bag_name]
		_bag_grid.columns = 2 if bag_slots.size() >= 4 else maxi(bag_slots.size(), 1)
		for i in range(bag_slots.size()):
			var sid := StringName(bag_slots[i])
			var slot_item: Dictionary = slots_map.get(sid, {})
			var card := _create_slot_card(sid, "格%d" % (i + 1), slot_item, true)
			_bag_grid.add_child(card)
			_slot_cards[sid] = card


func _clear_slot_cards() -> void:
	for tween_variant in _slot_tweens.values():
		if tween_variant is Tween and tween_variant.is_valid():
			tween_variant.kill()
	_slot_tweens.clear()
	_slot_cards.clear()

	for container in [_base_row, _belt_grid, _bag_grid]:
		if container == null:
			continue
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()


func _create_slot_card(slot_id: StringName, header_text: String, item: Dictionary, compact: bool) -> PanelContainer:
	var occupied := not item.is_empty()
	var card := PanelContainer.new()
	card.name = "Slot_%s" % String(slot_id)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(76.0, 34.0) if compact else Vector2(92.0, 44.0)
	card.add_theme_stylebox_override("panel", _make_slot_style(occupied, false))

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 1)
	card.add_child(vbox)

	var slot_lbl := Label.new()
	slot_lbl.text = header_text
	slot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(slot_lbl, _font, 10 if compact else 11, UiTheme.ACCENT_SOFT if occupied else UiTheme.TEXT_MUTED, 2)
	vbox.add_child(slot_lbl)

	var item_lbl := Label.new()
	item_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if occupied:
		item_lbl.text = _ItemData.get_display_name(item)
		UiTheme.style_label(item_lbl, _font, 12 if compact else 13, UiTheme.TEXT_MAIN, 3)
	else:
		item_lbl.text = "—"
		UiTheme.style_label(item_lbl, _font, 11, Color(UiTheme.TEXT_MUTED, 0.55), 1)
	vbox.add_child(item_lbl)

	return card


func _flash_slot(slot_id: StringName) -> void:
	if not is_inside_tree():
		return
	if not _slot_cards.has(slot_id):
		return
	var card: PanelContainer = _slot_cards[slot_id]
	if card == null or not is_instance_valid(card):
		return

	if _slot_tweens.has(slot_id):
		var prev: Tween = _slot_tweens[slot_id]
		if prev != null and prev.is_valid():
			prev.kill()

	var flash_style := _make_slot_style(true, true)
	card.add_theme_stylebox_override("panel", flash_style)
	card.modulate = Color(1.22, 1.15, 0.96, 1.0)

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "modulate", Color(1.0, 1.0, 1.0, 1.0), FLASH_DURATION)
	tween.finished.connect(func() -> void:
		if is_instance_valid(card):
			var still_occupied: bool = _inventory != null and is_instance_valid(_inventory) and not _inventory.get_item(slot_id).is_empty()
			card.add_theme_stylebox_override("panel", _make_slot_style(still_occupied, false))
	)
	_slot_tweens[slot_id] = tween


func _show_notice(text: String, color: Color) -> void:
	if _notice_label == null:
		return
	_notice_label.text = text
	_notice_label.add_theme_color_override("font_color", color)
	_notice_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_notice_label.visible = true

	if not is_inside_tree():
		return
	if _notice_tween != null and _notice_tween.is_valid():
		_notice_tween.kill()
	_notice_tween = create_tween()
	_notice_tween.tween_interval(FULL_NOTICE_DURATION * 0.55)
	_notice_tween.tween_property(_notice_label, "modulate:a", 0.0, FULL_NOTICE_DURATION * 0.45)
	_notice_tween.finished.connect(func() -> void:
		if is_instance_valid(_notice_label):
			_notice_label.visible = false
	)


func _on_inventory_changed() -> void:
	_refresh_view()


func _on_item_added(slot_id: StringName, _item: Dictionary) -> void:
	_refresh_view()
	_flash_slot(slot_id)


func _on_container_equipped(kind: StringName, container_item: Dictionary, extra_slots: int) -> void:
	_refresh_view()
	var container_name: String = _ItemData.get_display_name(container_item)
	var fallback_label: String = "腰部挂件" if kind == _SlotInventory.CONTAINER_BELT else "包"
	var label: String = container_name if not container_name.is_empty() else fallback_label
	_show_notice("已装备 %s（+%d格）" % [label, extra_slots], UiTheme.ACCENT)
	if _inventory != null and is_instance_valid(_inventory):
		for sid in _inventory.get_container_slot_ids(kind):
			_flash_slot(sid)


func _on_inventory_full(item: Dictionary) -> void:
	var item_name: String = _ItemData.get_display_name(item)
	var msg: String = "槽位已满，无法收起" if item_name.is_empty() else "槽位已满，无法收起：%s" % item_name
	_show_notice(msg, UiTheme.DANGER)


func _make_divider() -> ColorRect:
	var sep := ColorRect.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sep.custom_minimum_size = Vector2(1.0, 36.0)
	sep.color = Color(UiTheme.ACCENT_SOFT, 0.28)
	sep.visible = false
	return sep


func _make_bar_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(UiTheme.PANEL_BG_DEEP.r, UiTheme.PANEL_BG_DEEP.g, UiTheme.PANEL_BG_DEEP.b, 0.78)
	s.border_color = Color(UiTheme.ACCENT, 0.32)
	s.border_width_left = 2
	s.border_width_top = 1
	s.border_width_right = 1
	s.border_width_bottom = 1
	s.set_corner_radius_all(4)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	s.shadow_size = 10
	return s


func _make_slot_style(occupied: bool, highlight: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	if highlight:
		s.bg_color = Color(0.20, 0.145, 0.075, 0.92)
		s.border_color = UiTheme.ACCENT
		s.set_border_width_all(2)
	elif occupied:
		s.bg_color = Color(0.09, 0.075, 0.058, 0.86)
		s.border_color = Color(UiTheme.ACCENT, 0.55)
		s.set_border_width_all(1)
	else:
		s.bg_color = Color(0.035, 0.030, 0.026, 0.65)
		s.border_color = Color(UiTheme.TEXT_MUTED, 0.25)
		s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	return s
