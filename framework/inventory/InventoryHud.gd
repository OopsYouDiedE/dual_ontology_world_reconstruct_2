class_name InventoryHud
extends CanvasLayer
## Dual-mode spatial & slot HUD for SlotInventory:
##   1. Normal gameplay mode (menu_open == false):
##        Shows ONLY the wordless, 50%-opacity bottom-left InventoryRadialHud
##        (Right Main Hand 2.0x at -X, Left Off Hand 1.5x at -Y, and 0/1/3/N
##        1.0x quick-select slots along the back arc of the imaginary ring).
##        Zero text labels or sentences; no quick-select boxes when no strap is equipped.
##   2. Inventory menu mode (menu_open == true, toggled via I or auto-opened by WorldContainer):
##        Reveals full equipment panels (Pocket 1x2, Strap, Backpack, WorldContainer)
##        at full opacity with drag-and-drop, R/RMB live rotation, Auto-Sort, and
##        off-grid Chinese inspection strip.
## Runs on layer = 9 so UnifiedLevelUiLayer (layer = 10) captions stay unobstructed.

const UiTheme := preload("res://framework/ui/UiTheme.gd")
const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")
const _Container := preload("res://framework/inventory/InventoryContainer.gd")
const _SlotInventory := preload("res://framework/inventory/SlotInventory.gd")
const _GridView := preload("res://framework/inventory/InventoryGridView.gd")
const _RadialHud := preload("res://framework/inventory/InventoryRadialHud.gd")

signal menu_toggled(is_open: bool)

const FLASH_DURATION := 0.65
const FULL_NOTICE_DURATION := 1.45
const NORMAL_HUD_ALPHA := 0.50

const POCKET_CELL_PX := 48.0
const BAG_CELL_PX := 38.0
const WORLD_CELL_PX := 40.0
const CELL_GAP_PX := 3.0

@export var anchor_right_side: bool = false
@export var enable_hotkeys: bool = true

var _inventory: _SlotInventory = null
var _menu_open: bool = false
var _font: Font = null
var _root: Control = null
var _radial_hud: _RadialHud = null
var _anchor_box: VBoxContainer = null
var _world_panel: PanelContainer = null
var _world_header: Label = null
var _world_sort_btn: Button = null
var _world_grid_view: _GridView = null
var _bar_panel: PanelContainer = null
var _bar_vbox: VBoxContainer = null
var _bar_hbox: HBoxContainer = null
var _hands_row: HBoxContainer = null
var _pocket_section: VBoxContainer = null
var _pocket_header: Label = null
var _pocket_grid_view: _GridView = null
var _strap_sep: ColorRect = null
var _strap_section: VBoxContainer = null
var _strap_header: Label = null
var _strap_row: HBoxContainer = null
var _bag_sep: ColorRect = null
var _bag_section: VBoxContainer = null
var _bag_header: Label = null
var _bag_sort_btn: Button = null
var _bag_grid_view: _GridView = null
var _inspect_label: Label = null
var _notice_label: Label = null

var _slot_cards: Dictionary = {}
var _slot_tweens: Dictionary = {}
var _notice_tween: Tween = null
var _sfx_player: AudioStreamPlayer = null


func _init() -> void:
	layer = 9
	name = "InventoryHud"


func _ready() -> void:
	layer = 9
	_ensure_ui()
	_refresh_view()


func is_menu_open() -> bool:
	return _menu_open


func set_menu_open(open: bool) -> void:
	if _menu_open == open:
		_apply_menu_visibility()
		return
	_menu_open = open
	_apply_menu_visibility()
	_refresh_view()
	menu_toggled.emit(_menu_open)


func toggle_menu() -> void:
	set_menu_open(not _menu_open)


func get_radial_hud() -> _RadialHud:
	_ensure_ui()
	return _radial_hud


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not enable_hotkeys or _inventory == null or not is_instance_valid(_inventory):
		return

	# Live 90-degree rotation while dragging via R or Right Mouse Button
	if get_viewport() != null and get_viewport().gui_is_dragging():
		var want_rotate := false
		if event is InputEventKey:
			var ke := event as InputEventKey
			if ke.pressed and not ke.echo and ke.keycode == KEY_R:
				want_rotate = true
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				want_rotate = true
		if want_rotate:
			var drag_data: Variant = get_viewport().gui_get_drag_data()
			if drag_data is Dictionary and (drag_data as Dictionary).has("item"):
				var d: Dictionary = drag_data
				if _ItemData.can_rotate_item(d["item"] as Dictionary):
					d["rotated"] = not bool(d.get("rotated", false))
					_play_ui_sfx(&"click")
					get_viewport().set_input_as_handled()
			return

	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		match ke.keycode:
			KEY_I:
				toggle_menu()
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				if _menu_open:
					set_menu_open(false)
					get_viewport().set_input_as_handled()
			KEY_F:
				if _inventory.swap_hands():
					_play_ui_sfx(&"snap")
			KEY_1:
				_trigger_strap_hotkey(0)
			KEY_2:
				_trigger_strap_hotkey(1)
			KEY_3:
				_trigger_strap_hotkey(2)


func _trigger_strap_hotkey(idx: int) -> void:
	if not _inventory.has_container(_SlotInventory.CONTAINER_STRAP):
		return
	var res := _inventory.quick_draw_strap_slot(idx)
	if bool(res.get("ok", false)):
		_play_ui_sfx(&"snap")
		if _radial_hud != null:
			_radial_hud.flash_slot(StringName("strap_%d" % idx))
			_radial_hud.flash_slot(_SlotInventory.SLOT_RIGHT_HAND)
		if _menu_open:
			var action := str(res.get("action", "draw"))
			var item_name := _ItemData.get_display_name(res.get("item", {}) as Dictionary)
			var verb := "收起至挂带" if action == "stow" else "快拔"
			_show_notice("%s：%s (%.2fs)" % [verb, item_name, float(res.get("draw_time", 0.4))], UiTheme.ACCENT)
	else:
		_play_ui_sfx(&"invalid")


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
		if _inventory.world_container_opened.is_connected(_on_world_container_opened):
			_inventory.world_container_opened.disconnect(_on_world_container_opened)
		if _inventory.world_container_closed.is_connected(_on_world_container_closed):
			_inventory.world_container_closed.disconnect(_on_world_container_closed)

	_inventory = inv
	if _inventory != null and is_instance_valid(_inventory):
		_inventory.inventory_changed.connect(_on_inventory_changed)
		_inventory.item_added.connect(_on_item_added)
		_inventory.container_equipped.connect(_on_container_equipped)
		_inventory.inventory_full.connect(_on_inventory_full)
		_inventory.world_container_opened.connect(_on_world_container_opened)
		_inventory.world_container_closed.connect(_on_world_container_closed)

	_ensure_ui()
	if _radial_hud != null:
		_radial_hud.setup(_inventory)
	_refresh_view()


func _ensure_ui() -> void:
	if _root != null:
		return

	_font = UiTheme.make_font()
	if _font is FontFile:
		var ff := _font as FontFile
		ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		ff.hinting = TextServer.HINTING_LIGHT

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "InventoryUiSfx"
	_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_sfx_player.max_polyphony = 4
	add_child(_sfx_player)

	_root = Control.new()
	_root.name = "InventoryHudRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# 0. Normal Gameplay HUD: Wordless, 50%-opacity bottom-left radial hand & quick-select widget
	_radial_hud = _RadialHud.new()
	_radial_hud.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_radial_hud.grow_horizontal = Control.GROW_DIRECTION_END
	_radial_hud.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_radial_hud.offset_left = 18.0
	_radial_hud.offset_bottom = -16.0
	_radial_hud.modulate = Color(1.0, 1.0, 1.0, NORMAL_HUD_ALPHA)
	_radial_hud.slot_clicked.connect(_on_radial_slot_clicked)
	_root.add_child(_radial_hud)

	# Equipment & Inventory Menu Container (hidden until menu is opened or world container opened)
	_anchor_box = VBoxContainer.new()
	_anchor_box.name = "SlotBarAnchor"
	_anchor_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor_box.add_theme_constant_override("separation", 6)
	if anchor_right_side:
		_anchor_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		_anchor_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_anchor_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_anchor_box.offset_right = -18.0
		_anchor_box.offset_bottom = -14.0
	else:
		_anchor_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		_anchor_box.grow_horizontal = Control.GROW_DIRECTION_END
		_anchor_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_anchor_box.offset_left = 18.0
		_anchor_box.offset_bottom = -14.0
	_root.add_child(_anchor_box)

	# 1. External World Container Panel (Crate / Drawer)
	_world_panel = PanelContainer.new()
	_world_panel.name = "WorldContainerPanel"
	_world_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_world_panel.visible = false
	_world_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_world_panel.add_theme_stylebox_override("panel", _make_bar_style())
	_anchor_box.add_child(_world_panel)

	var world_vbox := VBoxContainer.new()
	world_vbox.add_theme_constant_override("separation", 4)
	_world_panel.add_child(world_vbox)

	var world_hdr_row := HBoxContainer.new()
	world_hdr_row.add_theme_constant_override("separation", 8)
	world_vbox.add_child(world_hdr_row)

	_world_header = Label.new()
	_world_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_label(_world_header, _font, 12, UiTheme.ACCENT_SOFT, 2)
	world_hdr_row.add_child(_world_header)

	_world_sort_btn = _make_small_button("整理")
	_world_sort_btn.pressed.connect(func() -> void:
		if _inventory != null:
			_inventory.auto_sort_container(&"world")
			_play_ui_sfx(&"snap")
	)
	world_hdr_row.add_child(_world_sort_btn)

	_world_grid_view = _GridView.new()
	_world_grid_view.name = "WorldGridView"
	_world_grid_view.item_hovered.connect(_on_grid_item_hovered)
	_world_grid_view.interaction_feedback.connect(_play_ui_sfx)
	world_vbox.add_child(_world_grid_view)

	# Status toast notice (only shown when menu is open)
	_notice_label = Label.new()
	_notice_label.name = "StatusNotice"
	_notice_label.visible = false
	UiTheme.style_label(_notice_label, _font, 12, UiTheme.WARN, 3)
	_anchor_box.add_child(_notice_label)

	# 2. Full Equipment & Inventory Menu Bar
	_bar_panel = PanelContainer.new()
	_bar_panel.name = "SlotBarPanel"
	_bar_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_bar_panel.add_theme_stylebox_override("panel", _make_bar_style())
	_anchor_box.add_child(_bar_panel)

	_bar_vbox = VBoxContainer.new()
	_bar_vbox.add_theme_constant_override("separation", 5)
	_bar_panel.add_child(_bar_vbox)

	_bar_hbox = HBoxContainer.new()
	_bar_hbox.name = "SlotBarRow"
	_bar_hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	_bar_hbox.add_theme_constant_override("separation", 8)
	_bar_vbox.add_child(_bar_hbox)

	# Hands (Right Main Hand & Left Off Hand, 1 item each <= 2x3)
	_hands_row = HBoxContainer.new()
	_hands_row.name = "HandsRow"
	_hands_row.add_theme_constant_override("separation", 6)
	_hands_row.size_flags_vertical = Control.SIZE_SHRINK_END
	_bar_hbox.add_child(_hands_row)

	# Pocket (1x2 spatial grid, unlimited count)
	_pocket_section = VBoxContainer.new()
	_pocket_section.name = "PocketSection"
	_pocket_section.add_theme_constant_override("separation", 3)
	_pocket_section.size_flags_vertical = Control.SIZE_SHRINK_END
	_bar_hbox.add_child(_pocket_section)

	_pocket_header = Label.new()
	UiTheme.style_label(_pocket_header, _font, 11, UiTheme.ACCENT_SOFT, 2)
	_pocket_section.add_child(_pocket_header)

	_pocket_grid_view = _GridView.new()
	_pocket_grid_view.name = "PocketGridView"
	_pocket_grid_view.item_hovered.connect(_on_grid_item_hovered)
	_pocket_grid_view.interaction_feedback.connect(_play_ui_sfx)
	_pocket_section.add_child(_pocket_grid_view)

	# Strap / 挂带 (3 slots, each <= 1x3)
	_strap_sep = _make_divider()
	_bar_hbox.add_child(_strap_sep)

	_strap_section = VBoxContainer.new()
	_strap_section.name = "StrapSection"
	_strap_section.add_theme_constant_override("separation", 3)
	_strap_section.visible = false
	_strap_section.size_flags_vertical = Control.SIZE_SHRINK_END
	_bar_hbox.add_child(_strap_section)

	_strap_header = Label.new()
	UiTheme.style_label(_strap_header, _font, 11, UiTheme.ACCENT_SOFT, 2)
	_strap_section.add_child(_strap_header)

	_strap_row = HBoxContainer.new()
	_strap_row.name = "StrapSlotsRow"
	_strap_row.add_theme_constant_override("separation", 5)
	_strap_section.add_child(_strap_row)

	# Backpack / 背包 (WxH spatial grid by model)
	_bag_sep = _make_divider()
	_bar_hbox.add_child(_bag_sep)

	_bag_section = VBoxContainer.new()
	_bag_section.name = "BagSection"
	_bag_section.add_theme_constant_override("separation", 3)
	_bag_section.visible = false
	_bar_hbox.add_child(_bag_section)

	var bag_hdr_row := HBoxContainer.new()
	bag_hdr_row.add_theme_constant_override("separation", 6)
	_bag_section.add_child(bag_hdr_row)

	_bag_header = Label.new()
	_bag_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_label(_bag_header, _font, 11, UiTheme.ACCENT_SOFT, 2)
	bag_hdr_row.add_child(_bag_header)

	_bag_sort_btn = _make_small_button("整理")
	_bag_sort_btn.pressed.connect(func() -> void:
		if _inventory != null:
			_inventory.auto_sort_container(_SlotInventory.CONTAINER_BAG)
			_play_ui_sfx(&"snap")
	)
	bag_hdr_row.add_child(_bag_sort_btn)

	_bag_grid_view = _GridView.new()
	_bag_grid_view.name = "BagGridView"
	_bag_grid_view.item_hovered.connect(_on_grid_item_hovered)
	_bag_grid_view.interaction_feedback.connect(_play_ui_sfx)
	_bag_section.add_child(_bag_grid_view)

	# 3. Fixed Off-Grid Inspection & Shortcut Legend Strip (visible ONLY when menu is open)
	_inspect_label = Label.new()
	_inspect_label.name = "InspectionStrip"
	_inspect_label.text = "Ctrl+点击快存 · Alt+点击持握 · 拖拽中R/右键旋转 · P钉选 · L锁定 · F换手 · 1-3挂带 · I关闭"
	UiTheme.style_label(_inspect_label, _font, 11, UiTheme.TEXT_MUTED, 1)
	_bar_vbox.add_child(_inspect_label)

	_apply_menu_visibility()


func _apply_menu_visibility() -> void:
	if _root == null:
		return
	var has_world := _inventory != null and is_instance_valid(_inventory) and _inventory.get_active_world_container() != null
	var show_full_menu := _menu_open or has_world

	if _radial_hud != null:
		_radial_hud.visible = not show_full_menu
		_radial_hud.modulate = Color(1.0, 1.0, 1.0, NORMAL_HUD_ALPHA)

	if _anchor_box != null:
		_anchor_box.visible = show_full_menu
	if _bar_panel != null:
		_bar_panel.visible = show_full_menu
	if _world_panel != null:
		_world_panel.visible = has_world


func _on_radial_slot_clicked(slot_id: StringName, slot_index: int) -> void:
	if _inventory == null or not is_instance_valid(_inventory):
		return
	if slot_index >= 0:
		_trigger_strap_hotkey(slot_index)
	elif slot_id == _SlotInventory.SLOT_RIGHT_HAND or slot_id == _SlotInventory.SLOT_LEFT_HAND:
		if _inventory.swap_hands():
			_play_ui_sfx(&"snap")


func _on_world_container_opened(_container: _Container) -> void:
	_menu_open = true
	_apply_menu_visibility()
	_refresh_view()


func _on_world_container_closed(_container: _Container) -> void:
	_menu_open = false
	_apply_menu_visibility()
	_refresh_view()


func _refresh_view() -> void:
	if _root == null:
		return

	if _radial_hud != null:
		_radial_hud.refresh()

	_apply_menu_visibility()
	_clear_slot_cards()

	var snapshot: Dictionary = {}
	if _inventory != null and is_instance_valid(_inventory):
		snapshot = _inventory.get_slot_snapshot()

	var storages: Dictionary = snapshot.get("storages", {})

	# 1. Hands in full menu: Right Hand (Main Hand) first, Left Hand (Off Hand) second
	for hand_info in [
		{"id": _SlotInventory.SLOT_RIGHT_HAND, "label": "右手 主手 ≤2×3"},
		{"id": _SlotInventory.SLOT_LEFT_HAND, "label": "左手 副手 ≤2×3"},
	]:
		var hand_id: StringName = hand_info["id"]
		var hand_snap: Dictionary = storages.get(hand_id, {})
		var hand_slots: Array = hand_snap.get("slots", [])
		var hand_item: Dictionary = hand_slots[0] if not hand_slots.is_empty() else {}
		var card := _create_slot_card(hand_id, "[%s]" % str(hand_info["label"]), hand_item, false)
		_hands_row.add_child(card)
		_slot_cards[hand_id] = card

	# 2. Pocket: 1x2 spatial grid (custom _draw(), zero node rebuild)
	var pocket_c := _inventory.get_storage_container(_SlotInventory.SLOT_POCKET) if _inventory != null else null
	var pocket_count := pocket_c.get_item_count() if pocket_c != null else 0
	_pocket_header.text = "[裤兜 1×2 · %d件]" % pocket_count if pocket_count > 0 else "[裤兜 1×2]"
	_pocket_grid_view.setup(_inventory, pocket_c, _font, POCKET_CELL_PX, CELL_GAP_PX)

	# 3. Strap / 挂带: 3 slots, each <= 1x3
	var has_strap := storages.has(_SlotInventory.CONTAINER_STRAP)
	_strap_sep.visible = has_strap
	_strap_section.visible = has_strap
	if has_strap:
		var strap_snap: Dictionary = storages[_SlotInventory.CONTAINER_STRAP]
		var strap_name := str(strap_snap.get("display_name", "挂带"))
		var max_sz: Vector2i = strap_snap.get("max_item_size", _Container.STRAP_MAX_ITEM_SIZE)
		var slot_count := int(strap_snap.get("max_items", _Container.STRAP_DEFAULT_SLOTS))
		_strap_header.text = "[%s · ≤%s · %d件]" % [strap_name, _ItemData.format_grid_size(max_sz), slot_count]
		var strap_slots: Array = strap_snap.get("slots", [])
		for i: int in range(slot_count):
			var sid := StringName("strap_%d" % i)
			var slot_item: Dictionary = strap_slots[i] if i < strap_slots.size() else {}
			var card := _create_slot_card(sid, "挂%d [%d]" % [i + 1, i + 1], slot_item, true)
			_strap_row.add_child(card)
			_slot_cards[sid] = card

	# 4. Backpack / 背包: WxH spatial grid (custom _draw())
	var bag_c := _inventory.get_storage_container(_SlotInventory.CONTAINER_BAG) if _inventory != null else null
	var has_bag := bag_c != null
	_bag_sep.visible = has_bag
	_bag_section.visible = has_bag
	if has_bag:
		_bag_header.text = "[%s %s · %d/%d]" % [
			bag_c.display_name,
			_ItemData.format_grid_size(bag_c.grid_size),
			bag_c.get_used_cells(),
			bag_c.get_total_cells(),
		]
		_bag_grid_view.setup(_inventory, bag_c, _font, BAG_CELL_PX, CELL_GAP_PX)

	# 5. Active World Container (箱子 / 抽屉)
	var world_c := _inventory.get_active_world_container() if _inventory != null else null
	var has_world := world_c != null
	_world_panel.visible = has_world
	if has_world:
		var kind_cn := "抽屉" if world_c.container_kind == _Container.KIND_DRAWER else "箱子"
		_world_header.text = "[%s · %s %s · %d/%d]" % [
			kind_cn,
			world_c.display_name,
			_ItemData.format_grid_size(world_c.grid_size),
			world_c.get_used_cells(),
			world_c.get_total_cells(),
		]
		_world_grid_view.setup(_inventory, world_c, _font, WORLD_CELL_PX, CELL_GAP_PX)


func _on_grid_item_hovered(_container: _Container, placement: Dictionary) -> void:
	if _inspect_label == null:
		return
	if placement.is_empty():
		_inspect_label.text = "Ctrl+点击快存 · Alt+点击持握 · 拖拽中R/右键旋转 · P钉选 · L锁定 · F换手 · 1-3挂带 · I关闭"
		return
	var item: Dictionary = placement["item"]
	var nm := _ItemData.get_display_name(item)
	var sz: Vector2i = placement["size"]
	var badges: PackedStringArray = PackedStringArray()
	if bool(placement.get("pinned", false)):
		badges.append("已钉选")
	if bool(placement.get("locked", false)):
		badges.append("已锁定")
	if _ItemData.is_two_handed(item):
		badges.append("双手")
	var badge_str := (" · [" + "/".join(badges) + "]") if not badges.is_empty() else ""
	var desc := str(item.get("description", "")).strip_edges()
	var desc_str := (" — " + desc) if not desc.is_empty() else ""
	_inspect_label.text = "%s (%s)%s%s" % [nm, _ItemData.format_grid_size(sz), badge_str, desc_str]


func _clear_slot_cards() -> void:
	for tween_variant in _slot_tweens.values():
		if tween_variant is Tween and tween_variant.is_valid():
			tween_variant.kill()
	_slot_tweens.clear()
	_slot_cards.clear()

	for container in [_hands_row, _strap_row]:
		if container == null:
			continue
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()


func _create_slot_card(slot_id: StringName, header_text: String, item: Dictionary, compact: bool) -> PanelContainer:
	var occupied := not item.is_empty()
	var card := PanelContainer.new()
	card.name = "Slot_%s" % String(slot_id)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.custom_minimum_size = Vector2(84.0, 42.0) if compact else Vector2(114.0, 48.0)
	card.add_theme_stylebox_override("panel", _make_slot_style(occupied, false))

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 1)
	card.add_child(vbox)

	var slot_lbl := Label.new()
	slot_lbl.text = header_text
	slot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_label(slot_lbl, _font, 10 if compact else 11, UiTheme.ACCENT_SOFT if occupied else UiTheme.TEXT_MUTED, 2)
	vbox.add_child(slot_lbl)

	var item_lbl := Label.new()
	item_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if occupied:
		var gsz := _ItemData.get_grid_size(item)
		item_lbl.text = "%s (%s)" % [_ItemData.get_display_name(item), _ItemData.format_grid_size(gsz)]
		UiTheme.style_label(item_lbl, _font, 11 if compact else 12, UiTheme.TEXT_MAIN, 3)
	else:
		item_lbl.text = "—"
		UiTheme.style_label(item_lbl, _font, 11, Color(UiTheme.TEXT_MUTED, 0.55), 1)
	vbox.add_child(item_lbl)

	return card


func _make_small_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(44.0, 20.0)
	btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", 10)
	return btn


func _play_ui_sfx(kind: StringName) -> void:
	if _sfx_player == null or _sfx_player.stream == null:
		return
	match kind:
		&"pickup":
			_sfx_player.pitch_scale = randf_range(1.02, 1.08)
		&"snap":
			_sfx_player.pitch_scale = randf_range(0.95, 1.04)
		&"invalid":
			_sfx_player.pitch_scale = 0.72
		_:
			_sfx_player.pitch_scale = randf_range(0.98, 1.05)
	_sfx_player.play()


func _flash_slot(slot_id: StringName) -> void:
	if _radial_hud != null:
		_radial_hud.flash_slot(slot_id)
	if not is_inside_tree() or not _slot_cards.has(slot_id):
		return
	var card: PanelContainer = _slot_cards[slot_id]
	if card == null or not is_instance_valid(card):
		return
	if _slot_tweens.has(slot_id):
		var prev: Tween = _slot_tweens[slot_id]
		if prev != null and prev.is_valid():
			prev.kill()
	card.add_theme_stylebox_override("panel", _make_slot_style(true, true))
	card.modulate = Color(1.22, 1.15, 0.96, 1.0)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "modulate", Color(1.0, 1.0, 1.0, 1.0), FLASH_DURATION)
	tween.finished.connect(func() -> void:
		if is_instance_valid(card):
			card.add_theme_stylebox_override("panel", _make_slot_style(true, false))
	)
	_slot_tweens[slot_id] = tween


func _show_notice(text: String, color: Color) -> void:
	if _notice_label == null or not _menu_open:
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
	if _menu_open:
		var container_name: String = _ItemData.get_display_name(container_item)
		if kind == _SlotInventory.CONTAINER_STRAP:
			var label: String = container_name if not container_name.is_empty() else "挂带"
			_show_notice("已装备 %s（%d件 · ≤1×3）" % [label, extra_slots], UiTheme.ACCENT)
		else:
			var label: String = container_name if not container_name.is_empty() else "背包"
			var gsz: Vector2i = _ItemData.parse_grid_size(container_item.get("container_grid_size", Vector2i.ZERO))
			var cap_text := _ItemData.format_grid_size(gsz) if (gsz.x > 0 and gsz.y > 0) else "%d格" % extra_slots
			_show_notice("已装备 %s（拓展 %s 空间）" % [label, cap_text], UiTheme.ACCENT)
	if kind == _SlotInventory.CONTAINER_STRAP and _inventory != null and is_instance_valid(_inventory):
		for sid in _inventory.get_container_slot_ids(kind):
			_flash_slot(sid)


func _on_inventory_full(item: Dictionary) -> void:
	var item_name: String = _ItemData.get_display_name(item)
	var gsz := _ItemData.get_grid_size(item)
	var msg: String = "随身空间不足，无法收起" if item_name.is_empty() else "空间不足，无法收起：%s (%s)" % [item_name, _ItemData.format_grid_size(gsz)]
	_show_notice(msg, UiTheme.DANGER)


func _make_divider() -> ColorRect:
	var sep := ColorRect.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sep.custom_minimum_size = Vector2(1.0, 44.0)
	sep.color = Color(UiTheme.ACCENT_SOFT, 0.28)
	sep.visible = false
	return sep


func _make_bar_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(UiTheme.PANEL_BG_DEEP.r, UiTheme.PANEL_BG_DEEP.g, UiTheme.PANEL_BG_DEEP.b, 0.82)
	s.border_color = Color(UiTheme.ACCENT, 0.36)
	s.border_width_left = 2
	s.border_width_top = 1
	s.border_width_right = 1
	s.border_width_bottom = 1
	s.set_corner_radius_all(4)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.44)
	s.shadow_size = 10
	return s


func _make_slot_style(occupied: bool, highlight: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	if highlight:
		s.bg_color = Color(0.20, 0.145, 0.075, 0.92)
		s.border_color = UiTheme.ACCENT
		s.set_border_width_all(2)
	elif occupied:
		s.bg_color = Color(0.09, 0.075, 0.058, 0.88)
		s.border_color = Color(UiTheme.ACCENT, 0.58)
		s.set_border_width_all(1)
	else:
		s.bg_color = Color(0.035, 0.030, 0.026, 0.68)
		s.border_color = Color(UiTheme.TEXT_MUTED, 0.28)
		s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 5
	s.content_margin_right = 5
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s
