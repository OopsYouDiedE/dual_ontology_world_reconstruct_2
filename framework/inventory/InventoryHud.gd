class_name InventoryHud
extends CanvasLayer
## Player equipment, world containers and docked surface inventory.
const Tuning := preload("res://gameplay/player/GameFeel.tres")

const Palette := preload("res://framework/ui/WhiteboxHudTheme.tres")
const UiTheme := preload("res://framework/ui/UiTheme.gd")
const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")
const _Container := preload("res://framework/inventory/InventoryContainer.gd")
const _SlotInventory := preload("res://framework/inventory/SlotInventory.gd")
const _GridView := preload("res://framework/inventory/InventoryGridView.gd")
const _SlotView := preload("res://framework/inventory/InventorySlotView.gd")
const _RadialHud := preload("res://framework/inventory/InventoryRadialHud.gd")

signal menu_toggled(is_open: bool)
signal item_read_requested(container_id: StringName, uid: String, item: Dictionary)

const MODAL_ID := &"inventory_hud"

# Unified cell scale so item proportions stay 1:1 across Pocket, Backpack, and Crates
const UNIFIED_CELL_PX := 44.0
const CELL_GAP_PX := 2.0
const MAIN_HAND_PX := 66.0
const OFF_HAND_PX := 66.0
const STRAP_SLOT_PX := 44.0

@export var anchor_right_side: bool = false
@export var enable_hotkeys: bool = true
var reserved_world_keys: Array[Key] = []

var _inventory: _SlotInventory = null
var _summary := Palette.label("", 13, Palette.mint)
var _instructions := Palette.label("", 13, Palette.muted)
var _menu_open: bool = false
var _font: Font = null
var _root: Control = null
var _radial_hud: _RadialHud = null
var _menu_scrim: ColorRect = null
var _menu_center: CenterContainer = null
var _menu_vbox: VBoxContainer = null
var _close_btn: Button = null
var _columns_hbox: HBoxContainer = null

# Left column: Player Loadout
var _player_panel: PanelContainer = null
var _hands_row: HBoxContainer = null
var _right_hand_view: _SlotView = null
var _left_hand_view: _SlotView = null
var _pocket_section: VBoxContainer = null
var _pocket_grid_view: _GridView = null
var _strap_section: VBoxContainer = null
var _strap_row: HBoxContainer = null
var _strap_views: Array[_SlotView] = []
var _bag_sep: ColorRect = null
var _bag_section: VBoxContainer = null
var _bag_header: Label = null
var _bag_sort_btn: Button = null
var _bag_grid_view: _GridView = null

# Right column: World Container (Crate / Drawer)
var _world_panel: PanelContainer = null
var _world_header: Label = null
var _world_sort_btn: Button = null
var _world_grid_view: _GridView = null

# Hover-only minimal item readout (blank when idle — zero shortcut wall)
var _hover_bar: PanelContainer = null
var _hover_label: Label = null
var _notice_label: Label = null

var _notice_tween: Tween = null
var _sfx_player: AudioStreamPlayer = null
var _sfx_streams: Dictionary = {}
var _hovered_container: _Container = null
var _hovered_uid: String = ""


func _init() -> void:
	layer = 15
	name = "InventoryHud"


func _ready() -> void:
	layer = 15
	_ensure_ui()
	_refresh_view()


func _modal_guard() -> Node:
	return get_tree().root.get_node_or_null("WindowFocusMouseGuard") if is_inside_tree() else null


func _exit_tree() -> void:
	var guard := _modal_guard()
	if guard != null:
		guard.call("pop_modal", MODAL_ID)
	_disconnect_inventory()


func is_menu_open() -> bool:
	return _menu_open


func set_menu_open(open: bool) -> void:
	var guard := _modal_guard()
	if not open and _inventory != null and is_instance_valid(_inventory) and _inventory.get_active_world_container() != null:
		var was_open := _menu_open
		_menu_open = false
		_inventory.close_world_container()
		if _hover_bar != null:
			_hover_bar.visible = false
		if guard != null:
			guard.call("pop_modal", MODAL_ID)
		_apply_menu_visibility()
		_refresh_view()
		if was_open:
			menu_toggled.emit(false)
		return
	if _menu_open == open:
		if guard != null:
			if open:
				guard.call("push_modal", MODAL_ID, Callable(self, "set_menu_open").bind(false), {"fullscreen": false, "keep_captions_visible": true})
			else:
				guard.call("pop_modal", MODAL_ID)
		_apply_menu_visibility()
		return
	_menu_open = open
	if _menu_open:
		if guard != null:
			guard.call("push_modal", MODAL_ID, Callable(self, "set_menu_open").bind(false), {"fullscreen": false, "keep_captions_visible": true})
	else:
		if _hover_bar != null:
			_hover_bar.visible = false
		if guard != null:
			guard.call("pop_modal", MODAL_ID)
	_apply_menu_visibility()
	_refresh_view()
	menu_toggled.emit(_menu_open)


func toggle_menu() -> void:
	set_menu_open(not _menu_open)


func get_radial_hud() -> _RadialHud:
	_ensure_ui()
	return _radial_hud


func _key_code(ke: InputEventKey) -> int:
	return ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not enable_hotkeys or _inventory == null or not is_instance_valid(_inventory):
		return

	# Live 90-degree rotation while dragging via R or Right Mouse Button
	if get_viewport() != null and get_viewport().gui_is_dragging():
		var want_rotate := false
		if event is InputEventKey:
			var ke := event as InputEventKey
			if ke.pressed and not ke.echo and _key_code(ke) == Tuning.key_rotate:
				want_rotate = true
		if want_rotate:
			var drag_data: Variant = get_viewport().gui_get_drag_data()
			if drag_data is Dictionary and (drag_data as Dictionary).has("item"):
				var d: Dictionary = drag_data
				if _ItemData.can_rotate_item(d["item"] as Dictionary):
					d["rotated"] = not bool(d.get("rotated", false))
					var pnode: Variant = d.get("preview_node", null)
					if pnode != null and is_instance_valid(pnode) and pnode.has_method("sync_rotation"):
						pnode.call("sync_rotation", bool(d["rotated"]), UNIFIED_CELL_PX, CELL_GAP_PX)
					for gv in [_pocket_grid_view, _bag_grid_view, _world_grid_view]:
						if gv != null and is_instance_valid(gv) and gv.has_method("refresh_drag_preview"):
							gv.call("refresh_drag_preview", d)
					_play_ui_sfx(&"click")
					get_viewport().set_input_as_handled()
			return

	var guard := _modal_guard()
	if guard != null and bool(guard.call("has_modal")):
		if _menu_open:
			if guard.has_method("is_top_modal") and not bool(guard.call("is_top_modal", MODAL_ID)):
				return
		else:
			if not _inventory.has_quick_place_handler():
				return

	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		if not _menu_open and _key_code(ke) in reserved_world_keys:
			return
		match _key_code(ke):
			Tuning.key_bag, Tuning.key_bag_alt:
				toggle_menu()
				get_viewport().set_input_as_handled()
			Tuning.key_pin:
				if _menu_open and _hovered_container != null and not _hovered_uid.is_empty():
					_inventory.toggle_pin(_hovered_container, _hovered_uid)
					_play_ui_sfx(&"click")
					get_viewport().set_input_as_handled()
			Tuning.key_lock:
				if _menu_open and _hovered_container != null and not _hovered_uid.is_empty():
					_inventory.toggle_lock(_hovered_container, _hovered_uid)
					_play_ui_sfx(&"click")
					get_viewport().set_input_as_handled()
			Tuning.key_swap:
				var exchange := ke.shift_pressed if Tuning.key_quick == KEY_SHIFT else Input.is_key_pressed(Tuning.key_quick as Key)
				var changed := _inventory.swap_hands() if exchange else _inventory.cycle_main_hand()
				if changed:
					_play_ui_sfx(&"snap")
					get_viewport().set_input_as_handled()
				elif _inventory.get_item(_SlotInventory.SLOT_LEFT_HAND).get("left_wrist", false):
					_show_notice("左腕装备不能换手，按 Q 卸下或 H 收纳", UiTheme.WARN)
					get_viewport().set_input_as_handled()
			Tuning.key_stow:
				var hand := _inventory.active_hand_id()
				var p := _inventory.get_storage_container(hand).get_placement_in_slot(0)
				if not p.is_empty():
					var item: Dictionary = p["item"]
					if p.get("locked", false):
						_play_ui_sfx(&"invalid")
						_show_notice("物品已锁定，在背包中指向物品按 L 解锁", UiTheme.WARN)
					elif _ItemData.is_two_handed(item):
						_play_ui_sfx(&"invalid")
						_show_notice("双手物品无法收入背包", UiTheme.WARN)
					else:
						var stowed_uid := _inventory.stow_hand_item(hand, false)
						if not stowed_uid.is_empty():
							_flash_slot(hand)
							_play_ui_sfx(&"snap")
						else:
							_play_ui_sfx(&"invalid")
					get_viewport().set_input_as_handled()
			Tuning.key_drop:
				if _inventory.has_quick_place_handler():
					var from_hand := _inventory.active_hand_id()
					if _inventory.try_quick_place_hand():
						_flash_slot(from_hand)
						_play_ui_sfx(&"snap")
					else:
						_play_ui_sfx(&"invalid")
					get_viewport().set_input_as_handled()
			Tuning.key_belt_1:
				_trigger_strap_hotkey(0)
			Tuning.key_belt_2:
				_trigger_strap_hotkey(1)
			Tuning.key_belt_3:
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
		if idx < _strap_views.size() and is_instance_valid(_strap_views[idx]):
			_strap_views[idx].flash()
		if _right_hand_view != null:
			_right_hand_view.flash()
	else:
		_play_ui_sfx(&"invalid")


func _disconnect_inventory() -> void:
	if _inventory != null and is_instance_valid(_inventory):
		if _inventory.inventory_changed.is_connected(_on_inventory_changed):
			_inventory.inventory_changed.disconnect(_on_inventory_changed)
		if _inventory.item_added.is_connected(_on_item_added):
			_inventory.item_added.disconnect(_on_item_added)
		if _inventory.container_equipped.is_connected(_on_container_equipped):
			_inventory.container_equipped.disconnect(_on_container_equipped)
		if _inventory.inventory_full.is_connected(_on_inventory_full):
			_inventory.inventory_full.disconnect(_on_inventory_full)
		if _inventory.hands_busy.is_connected(_on_hands_busy):
			_inventory.hands_busy.disconnect(_on_hands_busy)
		if _inventory.world_container_opened.is_connected(_on_world_container_opened):
			_inventory.world_container_opened.disconnect(_on_world_container_opened)
		if _inventory.world_container_closed.is_connected(_on_world_container_closed):
			_inventory.world_container_closed.disconnect(_on_world_container_closed)
	_inventory = null


func bind_inventory(inv: _SlotInventory) -> void:
	_disconnect_inventory()

	_inventory = inv
	if _inventory != null and is_instance_valid(_inventory):
		_inventory.inventory_changed.connect(_on_inventory_changed)
		_inventory.item_added.connect(_on_item_added)
		_inventory.container_equipped.connect(_on_container_equipped)
		_inventory.inventory_full.connect(_on_inventory_full)
		_inventory.hands_busy.connect(_on_hands_busy)
		_inventory.world_container_opened.connect(_on_world_container_opened)
		_inventory.world_container_closed.connect(_on_world_container_closed)

	_ensure_ui()
	if _radial_hud != null:
		_radial_hud.setup(_inventory)
	_refresh_view()


func _ensure_ui() -> void:
	if _root != null:
		return

	_font = Palette.font
	if _font is FontFile:
		var ff := _font as FontFile
		ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		ff.hinting = TextServer.HINTING_LIGHT

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "InventoryUiSfx"
	_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_sfx_player.max_polyphony = 4
	_sfx_player.volume_db = -14.0
	add_child(_sfx_player)
	_build_ui_sfx_streams()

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
	_radial_hud.modulate = Color(1.0, 1.0, 1.0, Tuning.hud_alpha)
	_radial_hud.slot_clicked.connect(_on_radial_slot_clicked)
	_root.add_child(_radial_hud)
	_root.resized.connect(_fit_workspace)

	# 1. Open Menu Translucent Scrim (keeps 3D scene readable behind menu; click outside to close)
	_menu_scrim = ColorRect.new()
	_menu_scrim.name = "MenuBackdropScrim"
	_menu_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu_scrim.color = Color("06131c91")
	_menu_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu_scrim.gui_input.connect(_on_scrim_gui_input)
	_menu_scrim.visible = false
	_root.add_child(_menu_scrim)

	# 2. Centered 2-Column Equipment & Loot Workspace (clear of bottom captions & prompts)
	_menu_center = CenterContainer.new()
	_menu_center.name = "InventoryMenuCenter"
	_menu_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu_center.offset_bottom = -48.0
	_menu_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_center.visible = false
	_root.add_child(_menu_center)

	_menu_vbox = VBoxContainer.new()
	_menu_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu_vbox.add_theme_constant_override("separation", 8)
	_menu_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_center.add_child(_menu_vbox)
	_menu_vbox.minimum_size_changed.connect(_fit_workspace, CONNECT_DEFERRED)

	var top_action_bar := HBoxContainer.new()
	top_action_bar.name = "TopActionBar"
	top_action_bar.alignment = BoxContainer.ALIGNMENT_END
	top_action_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var page := Palette.label("随身物品", 22, Palette.heading)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_action_bar.add_child(page)
	top_action_bar.add_child(_summary)
	top_action_bar.add_theme_constant_override("separation", 16)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Palette.box(Palette.background, Vector2(18, 12), 10))
	bar.add_child(top_action_bar)
	_menu_vbox.add_child(bar)
	_close_btn = Palette.button("关闭    Esc", false, 13)
	_close_btn.name = "CloseInventoryButton"
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.pressed.connect(func() -> void: set_menu_open(false))
	top_action_bar.add_child(_close_btn)

	_notice_label = Label.new()
	_notice_label.name = "StatusNotice"
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice_label.z_index = 50
	_notice_label.visible = false
	UiTheme.style_label(_notice_label, _font, 14, Palette.accent, 0)
	_notice_label.add_theme_stylebox_override("normal", Palette.box(Palette.well, Vector2(14, 8), 7))
	_root.add_child(_notice_label)

	_columns_hbox = HBoxContainer.new()
	_columns_hbox.name = "TwoColumnWorkspace"
	_columns_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_columns_hbox.add_theme_constant_override("separation", 18)
	_columns_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_vbox.add_child(_columns_hbox)

	# === LEFT COLUMN: PLAYER LOADOUT ===
	_player_panel = PanelContainer.new()
	_player_panel.name = "PlayerLoadoutPanel"
	_player_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_player_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_player_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_columns_hbox.add_child(_player_panel)

	var player_vbox := VBoxContainer.new()
	player_vbox.custom_minimum_size.x = 312
	player_vbox.add_theme_constant_override("separation", 12)
	_player_panel.add_child(player_vbox)

	# Top row: Hands (Right Main + Left Off) + Pocket (1x2) + Strap (3x icon slots)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	top_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	player_vbox.add_child(top_row)

	_hands_row = HBoxContainer.new()
	_hands_row.name = "HandsRow"
	_hands_row.add_theme_constant_override("separation", 6)
	_hands_row.size_flags_vertical = Control.SIZE_SHRINK_END
	var hand_group := VBoxContainer.new()
	var hand_titles := HBoxContainer.new()
	hand_titles.add_theme_constant_override("separation", 6)
	for caption in ["左 · 副手", "右 · 主手"]:
		var title := Palette.label(caption, 14, Palette.mint)
		title.custom_minimum_size.x = MAIN_HAND_PX
		hand_titles.add_child(title)
	hand_group.add_child(hand_titles)
	hand_group.add_child(_hands_row)
	hand_group.size_flags_vertical = Control.SIZE_SHRINK_END
	top_row.add_child(hand_group)

	_right_hand_view = _SlotView.new()
	_right_hand_view.name = "RightMainHandSlot"
	_right_hand_view.size_flags_vertical = Control.SIZE_SHRINK_END
	_right_hand_view.slot_hovered.connect(_on_item_hovered)
	_right_hand_view.slot_clicked.connect(_on_radial_slot_clicked)
	_right_hand_view.slot_double_clicked.connect(_on_slot_quick_action)
	_right_hand_view.interaction_feedback.connect(_play_ui_sfx)

	_left_hand_view = _SlotView.new()
	_left_hand_view.name = "LeftOffHandSlot"
	_left_hand_view.size_flags_vertical = Control.SIZE_SHRINK_END
	_left_hand_view.slot_hovered.connect(_on_item_hovered)
	_left_hand_view.slot_clicked.connect(_on_radial_slot_clicked)
	_left_hand_view.slot_double_clicked.connect(_on_slot_quick_action)
	_left_hand_view.interaction_feedback.connect(_play_ui_sfx)
	_hands_row.add_child(_left_hand_view)
	_hands_row.add_child(_right_hand_view)

	# Pocket (1x2 spatial grid — zero dimension text, grid speaks for itself)
	_pocket_section = VBoxContainer.new()
	_pocket_section.name = "PocketSection"
	_pocket_section.add_theme_constant_override("separation", 4)
	_pocket_section.size_flags_vertical = Control.SIZE_SHRINK_END
	top_row.add_child(_pocket_section)
	_pocket_section.add_child(Palette.label("口袋", 14, Palette.mint))

	_pocket_grid_view = _GridView.new()
	_pocket_grid_view.name = "PocketGridView"
	_pocket_grid_view.item_hovered.connect(_on_item_hovered)
	_pocket_grid_view.item_clicked.connect(_on_grid_item_clicked)
	_pocket_grid_view.item_double_clicked.connect(_on_grid_item_double_clicked)
	_pocket_grid_view.interaction_feedback.connect(_play_ui_sfx)
	_pocket_section.add_child(_pocket_grid_view)

	# Strap (3x icon slots with tiny 1/2/3 corner pips — hidden when no strap equipped)
	_strap_section = VBoxContainer.new()
	_strap_section.name = "StrapSection"
	_strap_section.add_theme_constant_override("separation", 4)
	_strap_section.visible = false
	_strap_section.size_flags_vertical = Control.SIZE_SHRINK_END
	player_vbox.add_child(_strap_section)
	_strap_section.add_child(Palette.label("腰带挂载点   ·   %s 切换" % OS.get_keycode_string(Tuning.key_swap as Key), 13, Palette.mint))

	_strap_row = HBoxContainer.new()
	_strap_row.name = "StrapSlotsRow"
	_strap_row.add_theme_constant_override("separation", 4)
	_strap_section.add_child(_strap_row)

	# Bottom block: Backpack grid (unified 44px cell unit, minimal short title + sort button)
	_bag_sep = ColorRect.new()
	_bag_sep.custom_minimum_size = Vector2(0.0, 1.0)
	_bag_sep.color = Color(UiTheme.ACCENT_SOFT, 0.22)
	_bag_sep.visible = false
	player_vbox.add_child(_bag_sep)

	_bag_section = VBoxContainer.new()
	_bag_section.name = "BagSection"
	_bag_section.add_theme_constant_override("separation", 5)
	_bag_section.visible = false
	player_vbox.add_child(_bag_section)

	var bag_hdr := HBoxContainer.new()
	bag_hdr.add_theme_constant_override("separation", 8)
	_bag_section.add_child(bag_hdr)

	_bag_header = Label.new()
	_bag_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_label(_bag_header, _font, 14, Palette.mint, 0)
	bag_hdr.add_child(_bag_header)

	_bag_sort_btn = _make_small_button("整理")
	_bag_sort_btn.pressed.connect(func() -> void:
		if _inventory != null:
			_inventory.auto_sort_container(_SlotInventory.CONTAINER_BAG)
			_play_ui_sfx(&"snap")
	)
	bag_hdr.add_child(_bag_sort_btn)

	_bag_grid_view = _GridView.new()
	_bag_grid_view.name = "BagGridView"
	_bag_grid_view.item_hovered.connect(_on_item_hovered)
	_bag_grid_view.item_clicked.connect(_on_grid_item_clicked)
	_bag_grid_view.item_double_clicked.connect(_on_grid_item_double_clicked)
	_bag_grid_view.interaction_feedback.connect(_play_ui_sfx)
	_bag_section.add_child(_bag_grid_view)
	_instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_instructions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_vbox.add_child(_instructions)

	# === RIGHT COLUMN: WORLD CONTAINER (Crate / Drawer) ===
	_world_panel = PanelContainer.new()
	_world_panel.name = "WorldContainerPanel"
	_world_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_world_panel.visible = false
	_world_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_world_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_columns_hbox.add_child(_world_panel)

	var world_vbox := VBoxContainer.new()
	world_vbox.add_theme_constant_override("separation", 5)
	_world_panel.add_child(world_vbox)

	var world_hdr := HBoxContainer.new()
	world_hdr.add_theme_constant_override("separation", 8)
	world_vbox.add_child(world_hdr)

	_world_header = Label.new()
	_world_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_label(_world_header, _font, 14, Palette.mint, 0)
	world_hdr.add_child(_world_header)

	_world_sort_btn = _make_small_button("整理")
	_world_sort_btn.pressed.connect(func() -> void:
		if _inventory != null:
			_inventory.auto_sort_container(&"world")
			_play_ui_sfx(&"snap")
	)
	world_hdr.add_child(_world_sort_btn)

	_world_grid_view = _GridView.new()
	_world_grid_view.name = "WorldGridView"
	_world_grid_view.item_hovered.connect(_on_item_hovered)
	_world_grid_view.item_clicked.connect(_on_grid_item_clicked)
	_world_grid_view.item_double_clicked.connect(_on_grid_item_double_clicked)
	_world_grid_view.interaction_feedback.connect(_play_ui_sfx)
	world_vbox.add_child(_world_grid_view)

	# 3. Floating Hover-Only Item Readout Pill (mounted on _root, NEVER inside _menu_vbox so it never shifts/re-centers the menu)
	_hover_bar = PanelContainer.new()
	_hover_bar.name = "HoverReadoutBar"
	_hover_bar.visible = false
	_hover_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_bar.z_index = 50
	_hover_bar.add_theme_stylebox_override("panel", _make_pill_style())
	_root.add_child(_hover_bar)

	_hover_label = Label.new()
	_hover_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hover_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_label(_hover_label, _font, 14, Palette.text, 0)
	_hover_bar.add_child(_hover_label)

	_apply_menu_visibility()


func _apply_menu_visibility() -> void:
	if _root == null:
		return
	var has_world := _inventory != null and is_instance_valid(_inventory) and _inventory.get_active_world_container() != null
	var show_full_menu := _menu_open or has_world

	if _radial_hud != null:
		_radial_hud.visible = not show_full_menu
		_radial_hud.modulate = Color(1.0, 1.0, 1.0, Tuning.hud_alpha)

	if _menu_scrim != null:
		_menu_scrim.visible = show_full_menu
	if _menu_center != null:
		_menu_center.visible = show_full_menu
	if _world_panel != null:
		_world_panel.visible = has_world
	if not show_full_menu:
		if _hover_bar != null:
			_hover_bar.visible = false
		_hovered_container = null
		_hovered_uid = ""
	else:
		call_deferred(&"_position_floating_overlays")


func _is_item_readable(item: Dictionary) -> bool:
	return str(item.get("category", "")) == "newspaper" \
		or not str(item.get("newspaper_id", "")).is_empty() \
		or bool(item.get("readable", false))


func _on_grid_item_clicked(container: _Container, placement: Dictionary, button: int) -> void:
	if placement.is_empty() or button != MOUSE_BUTTON_LEFT or not Input.is_key_pressed(Tuning.key_quick as Key) or not _inventory.has_quick_place_handler():
		return
	_handle_item_quick_action(container, str(placement.get("uid", "")))


func _on_grid_item_double_clicked(container: _Container, placement: Dictionary) -> void:
	if placement.is_empty():
		return
	_handle_item_quick_action(container, str(placement.get("uid", "")))


func _on_slot_quick_action(slot_id: StringName, slot_index: int) -> void:
	if _inventory == null or not is_instance_valid(_inventory):
		return
	var container_id := _SlotInventory.CONTAINER_STRAP if String(slot_id).begins_with("strap_") else slot_id
	var c := _inventory.get_storage_container(container_id)
	if c == null:
		return
	var p := c.get_placement_in_slot(maxi(0, slot_index))
	if p.is_empty():
		return
	_handle_item_quick_action(c, str(p.get("uid", "")))


func _handle_item_quick_action(container: _Container, uid: String) -> void:
	if _inventory == null or not is_instance_valid(_inventory) or container == null or uid.is_empty():
		return
	var p := container.get_placement(uid)
	if p.is_empty():
		return
	var item: Dictionary = p["item"]
	if _is_item_readable(item):
		item_read_requested.emit(container.container_id, uid, item.duplicate(true))
		_play_ui_sfx(&"click")
		return
	# When a focused furniture/table/drawer quick-place handler is active, let it own quick placement
	if _inventory.has_quick_place_handler():
		_play_ui_sfx(&"snap" if _inventory.try_quick_place_item(container, uid) else &"invalid")
		return
	var cid := container.container_id
	if cid == _SlotInventory.SLOT_RIGHT_HAND or cid == _SlotInventory.SLOT_LEFT_HAND:
		if _ItemData.is_two_handed(item):
			_play_ui_sfx(&"invalid")
			_show_notice("双手物品无法收入背包", UiTheme.WARN)
			return
		var stowed := _inventory.stow_hand_item(cid)
		if not stowed.is_empty():
			_flash_slot(cid)
			_play_ui_sfx(&"snap")
		else:
			_play_ui_sfx(&"invalid")
		return
	if _inventory.get_active_world_container() != null:
		var moved := _inventory.quick_transfer(container, uid)
		_play_ui_sfx(&"snap" if not moved.is_empty() else &"invalid")
		return
	var equipped := _inventory.quick_equip_hand(container, uid)
	if not equipped.is_empty():
		_play_ui_sfx(&"snap")
	else:
		_play_ui_sfx(&"invalid")


func _on_radial_slot_clicked(slot_id: StringName, slot_index: int) -> void:
	if _inventory == null or not is_instance_valid(_inventory):
		return
	if slot_index >= 0 and String(slot_id).begins_with("strap_"):
		_trigger_strap_hotkey(slot_index)
	elif slot_id == _SlotInventory.SLOT_RIGHT_HAND or slot_id == _SlotInventory.SLOT_LEFT_HAND:
		if _inventory.swap_hands():
			_play_ui_sfx(&"snap")


func _on_scrim_gui_input(event: InputEvent) -> void:
	if not _menu_open:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if get_viewport() != null and get_viewport().gui_is_dragging():
				return
			set_menu_open(false)
			_menu_scrim.accept_event()


func _on_world_container_opened(_container: _Container) -> void:
	var was_open := _menu_open
	_menu_open = true
	var guard := _modal_guard()
	if guard != null:
		guard.call("push_modal", MODAL_ID, Callable(self, "set_menu_open").bind(false), {"fullscreen": false, "keep_captions_visible": true})
	_apply_menu_visibility()
	_refresh_view()
	if not was_open:
		menu_toggled.emit(true)


func _on_world_container_closed(_container: _Container) -> void:
	var was_open := _menu_open
	_menu_open = false
	if _hover_bar != null:
		_hover_bar.visible = false
	var guard := _modal_guard()
	if guard != null:
		guard.call("pop_modal", MODAL_ID)
	_apply_menu_visibility()
	_refresh_view()
	if was_open:
		menu_toggled.emit(false)


func _refresh_view() -> void:
	if _root == null:
		return

	if _radial_hud != null:
		_radial_hud.refresh()

	_apply_menu_visibility()

	var right_c := _inventory.get_storage_container(_SlotInventory.SLOT_RIGHT_HAND) if _inventory != null else null
	var left_c := _inventory.get_storage_container(_SlotInventory.SLOT_LEFT_HAND) if _inventory != null else null
	_left_hand_view.setup(_inventory, left_c, _SlotInventory.SLOT_LEFT_HAND, 0, OFF_HAND_PX, 1, 0, _font)
	_right_hand_view.setup(_inventory, right_c, _SlotInventory.SLOT_RIGHT_HAND, 0, MAIN_HAND_PX, 2, 0, _font)

	var pocket_c := _inventory.get_storage_container(_SlotInventory.SLOT_POCKET) if _inventory != null else null
	_pocket_grid_view.setup(_inventory, pocket_c, _font, UNIFIED_CELL_PX, CELL_GAP_PX)

	var strap_c := _inventory.get_storage_container(_SlotInventory.CONTAINER_STRAP) if _inventory != null else null
	var has_strap := strap_c != null
	_strap_section.visible = has_strap
	if has_strap:
		var want_n := maxi(0, strap_c.max_items)
		while _strap_views.size() < want_n:
			var sv := _SlotView.new()
			sv.slot_hovered.connect(_on_item_hovered)
			sv.slot_clicked.connect(_on_radial_slot_clicked)
			sv.slot_double_clicked.connect(_on_slot_quick_action)
			sv.interaction_feedback.connect(_play_ui_sfx)
			_strap_row.add_child(sv)
			_strap_views.append(sv)
		for i: int in range(_strap_views.size()):
			var sv := _strap_views[i]
			sv.visible = i < want_n
			if i < want_n:
				sv.setup(_inventory, strap_c, StringName("strap_%d" % i), i, STRAP_SLOT_PX, 0, i + 1, _font)

	var bag_c := _inventory.get_storage_container(_SlotInventory.CONTAINER_BAG) if _inventory != null else null
	var total := 0
	for container in [right_c, left_c, pocket_c, strap_c, bag_c]:
		if container != null:
			total += container.get_item_count()
	_summary.text = "%d 件" % total
	_instructions.text = "拖动摆放    R  旋转    双击快放" if anchor_right_side else "拖动整理    R  旋转    双击取用或收起"
	if _inventory != null and _inventory.get_active_world_container() != null:
		_instructions.text = "拖动整理    R  旋转    双击快速转移"
	var has_bag := bag_c != null
	_bag_sep.visible = has_bag
	_bag_section.visible = has_bag
	if has_bag:
		_bag_header.text = "%s    %d / %d 格" % [bag_c.display_name, bag_c.get_used_cells(), bag_c.grid_size.x * bag_c.grid_size.y]
		_bag_grid_view.setup(_inventory, bag_c, _font, UNIFIED_CELL_PX, CELL_GAP_PX)

	var world_c := _inventory.get_active_world_container() if _inventory != null else null
	var has_world := world_c != null
	_world_panel.visible = has_world
	if has_world:
		_world_header.text = world_c.display_name
		_world_grid_view.setup(_inventory, world_c, _font, UNIFIED_CELL_PX, CELL_GAP_PX)
	_fit_workspace()


func _on_item_hovered(container: _Container, placement: Dictionary) -> void:
	if _hover_bar == null or _hover_label == null:
		return
	if placement.is_empty():
		_hovered_container = null
		_hovered_uid = ""
		_hover_bar.visible = false
		return
	_hovered_container = container
	_hovered_uid = str(placement.get("uid", ""))
	var item: Dictionary = placement["item"]
	var nm := _ItemData.get_display_name(item)
	var tags: PackedStringArray = PackedStringArray()
	if bool(placement.get("pinned", false)):
		tags.append("固定")
	if bool(placement.get("locked", false)):
		tags.append("锁定")
	if _ItemData.is_two_handed(item):
		tags.append("双手")
	var tag_str := (" · " + "/".join(tags)) if not tags.is_empty() else ""
	var desc := str(item.get("description", "")).strip_edges()
	var desc_str := (" — " + desc) if not desc.is_empty() else ""
	var action_hint := ""
	if _is_item_readable(item):
		action_hint = " · [双击]阅读"
	elif _inventory != null and _inventory.has_quick_place_handler():
		action_hint = " · [双击]快放"
	elif container != null and (container.container_id == _SlotInventory.SLOT_RIGHT_HAND or container.container_id == _SlotInventory.SLOT_LEFT_HAND):
		action_hint = "" if _ItemData.is_two_handed(item) else " · [双击]收起"
	elif _inventory != null and _inventory.get_active_world_container() != null:
		action_hint = " · [双击]快移"
	else:
		action_hint = " · [双击]手持"
	_hover_label.text = "%s%s%s%s" % [nm, tag_str, desc_str, action_hint]
	_hover_bar.visible = true
	_position_floating_overlays()
	call_deferred(&"_position_floating_overlays")


func _position_floating_overlays() -> void:
	if _root == null or _columns_hbox == null or not is_inside_tree():
		return
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return
	var cols_rect := _columns_hbox.get_global_rect()
	var anchor_cx := cols_rect.position.x + cols_rect.size.x * 0.5
	if cols_rect.size.x <= 1.0 or not _menu_open:
		anchor_cx = vp_size.x * 0.5

	if _hover_bar != null and _hover_bar.visible:
		_hover_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		_hover_label.custom_minimum_size.x = 0.0
		_hover_bar.reset_size()
		var bar_sz := _hover_bar.get_combined_minimum_size()
		var max_w := minf(maxf(160.0, vp_size.x - 24.0), 540.0)
		if bar_sz.x > max_w:
			_hover_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_hover_label.custom_minimum_size.x = max_w - 24.0
			_hover_bar.reset_size()
			bar_sz = _hover_bar.get_combined_minimum_size()
		_hover_bar.size = bar_sz
		var hx := clampf(anchor_cx - bar_sz.x * 0.5, 12.0, maxf(12.0, vp_size.x - bar_sz.x - 12.0))
		var hy := clampf(cols_rect.end.y + 10.0, 12.0, maxf(12.0, vp_size.y - bar_sz.y - 12.0))
		_hover_bar.position = Vector2(hx, hy)

	if _notice_label != null and _notice_label.visible:
		_notice_label.reset_size()
		var nsz := _notice_label.get_combined_minimum_size()
		_notice_label.size = nsz
		var nx := clampf(anchor_cx - nsz.x * 0.5, 12.0, maxf(12.0, vp_size.x - nsz.x - 12.0))
		var ny: float
		if _menu_open:
			var top_y := _menu_vbox.get_global_rect().position.y if _menu_vbox != null else cols_rect.position.y
			ny = clampf(top_y - nsz.y - 8.0, 12.0, maxf(12.0, vp_size.y - nsz.y - 12.0))
		else:
			ny = clampf(vp_size.y - 138.0 - nsz.y, 12.0, maxf(12.0, vp_size.y - nsz.y - 12.0))
		_notice_label.position = Vector2(nx, ny)


func _make_small_button(label_text: String) -> Button:
	var btn := Palette.button(label_text, false, 12)
	btn.focus_mode = Control.FOCUS_NONE
	return btn


func _make_tone_wav(freq_hz: float, duration_sec: float, end_freq_hz: float = -1.0) -> AudioStreamWAV:
	var sr := 22050
	var n := maxi(64, int(sr * duration_sec))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var f1 := freq_hz if end_freq_hz <= 0.0 else end_freq_hz
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var f := lerpf(freq_hz, f1, t)
		phase += TAU * f / float(sr)
		var env := pow(1.0 - t, 1.8) * minf(1.0, t * 18.0)
		var sample := clampi(int(sin(phase) * env * 14000.0), -32767, 32767)
		pcm[i * 2] = sample & 0xFF
		pcm[i * 2 + 1] = (sample >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.data = pcm
	return wav


func _build_ui_sfx_streams() -> void:
	_sfx_streams = {
		&"click": _make_tone_wav(520.0, 0.028, 620.0),
		&"pickup": _make_tone_wav(380.0, 0.042, 540.0),
		&"snap": _make_tone_wav(460.0, 0.045, 340.0),
		&"invalid": _make_tone_wav(210.0, 0.075, 140.0),
	}


func _play_ui_sfx(kind: StringName) -> void:
	if _sfx_player == null:
		return
	var st: AudioStream = _sfx_streams.get(kind, _sfx_streams.get(&"click", null)) as AudioStream
	if st == null:
		return
	_sfx_player.stream = st
	match kind:
		&"pickup":
			_sfx_player.pitch_scale = randf_range(1.02, 1.08)
		&"snap":
			_sfx_player.pitch_scale = randf_range(0.95, 1.04)
		&"invalid":
			_sfx_player.pitch_scale = 0.88
		_:
			_sfx_player.pitch_scale = randf_range(0.98, 1.05)
	_sfx_player.play()


func _flash_slot(slot_id: StringName) -> void:
	if _radial_hud != null:
		_radial_hud.flash_slot(slot_id)
	if slot_id == _SlotInventory.SLOT_RIGHT_HAND and _right_hand_view != null:
		_right_hand_view.flash()
	elif slot_id == _SlotInventory.SLOT_LEFT_HAND and _left_hand_view != null:
		_left_hand_view.flash()
	elif String(slot_id).begins_with("strap_"):
		var idx := int(String(slot_id).get_slice("_", 1))
		if idx >= 0 and idx < _strap_views.size() and is_instance_valid(_strap_views[idx]):
			_strap_views[idx].flash()


func _show_notice(text: String, color: Color) -> void:
	if _notice_label == null:
		return
	_notice_label.text = text
	_notice_label.add_theme_color_override("font_color", Palette.danger if color.r > color.g * 1.5 else Palette.mint)
	_notice_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_notice_label.visible = true
	_position_floating_overlays()
	call_deferred(&"_position_floating_overlays")

	if not is_inside_tree():
		return
	if _notice_tween != null and _notice_tween.is_valid():
		_notice_tween.kill()
	_notice_tween = create_tween()
	_notice_tween.tween_interval(Tuning.notice_duration * 0.55)
	_notice_tween.tween_property(_notice_label, "modulate:a", 0.0, Tuning.notice_duration * 0.45)
	_notice_tween.finished.connect(func() -> void:
		if is_instance_valid(_notice_label):
			_notice_label.visible = false
	)


func _on_inventory_changed() -> void:
	_refresh_view()


func _on_item_added(slot_id: StringName, _item: Dictionary) -> void:
	_refresh_view()
	_flash_slot(slot_id)


func _on_container_equipped(kind: StringName, container_item: Dictionary, _extra_slots: int) -> void:
	_refresh_view()
	if _menu_open:
		var label := _ItemData.get_display_name(container_item)
		if not label.is_empty():
			_show_notice("已装备 %s" % label, UiTheme.ACCENT)
	if kind == _SlotInventory.CONTAINER_STRAP and _inventory != null and is_instance_valid(_inventory):
		for sid in _inventory.get_container_slot_ids(kind):
			_flash_slot(sid)


func _on_inventory_full(item: Dictionary) -> void:
	var item_name: String = _ItemData.get_display_name(item)
	var msg: String = "随身空间不足" if item_name.is_empty() else "空间不足：%s" % item_name
	_show_notice(msg, UiTheme.DANGER)


func _on_hands_busy(_item: Dictionary) -> void:
	_play_ui_sfx(&"invalid")
	_show_notice("双手需空出才能搬运", UiTheme.WARN)


func _make_panel_style() -> StyleBoxFlat:
	return Palette.box(Palette.background, Vector2(18, 16), 10, Palette.line)


func _make_pill_style() -> StyleBoxFlat:
	return Palette.box(Palette.well, Vector2(12, 8), 7, Palette.line)


func dock_to_surface(docked: bool) -> void:
	anchor_right_side = docked
	_fit_workspace()


func _fit_workspace() -> void:
	if not is_inside_tree() or not is_instance_valid(_menu_center) or not is_instance_valid(_menu_vbox):
		return
	var vp := get_viewport()
	if vp == null:
		return
	var docked := anchor_right_side
	_menu_center.anchor_left = 1.0 if docked else 0.0
	_menu_center.anchor_top = 0.0
	var viewport_size := vp.get_visible_rect().size
	var content_size := _menu_vbox.get_combined_minimum_size().max(Vector2(300, 100))
	var available := Vector2(viewport_size.x * (0.44 if docked else 1.0) - 28.0, viewport_size.y - 66)
	var zoom := minf(1.0, minf(available.x / content_size.x, available.y / content_size.y))
	_menu_center.scale = Vector2.ONE * maxf(zoom, 0.1)
	var w := (content_size.x + 4) * _menu_center.scale.x
	var h := (content_size.y + 4) * _menu_center.scale.y
	var x := -w - 20 if docked else (viewport_size.x - w) * 0.5
	var y := (viewport_size.y - h) * 0.5 - 16
	_menu_center.anchor_right = _menu_center.anchor_left
	_menu_center.anchor_bottom = 0
	_menu_center.offset_left = x
	_menu_center.offset_top = y
	_menu_center.offset_right = x + content_size.x + 4
	_menu_center.offset_bottom = y + content_size.y + 4
	if is_instance_valid(_menu_scrim):
		_menu_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE if docked else Control.MOUSE_FILTER_STOP
		_menu_scrim.color = Color.TRANSPARENT if docked else Color("06131c91")


func _get_inventory_targets() -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	if not _menu_open or not is_instance_valid(_inventory):
		return targets
	for pair in [[_bag_grid_view, _SlotInventory.CONTAINER_BAG], [_pocket_grid_view, _SlotInventory.SLOT_POCKET], [_right_hand_view, _SlotInventory.SLOT_RIGHT_HAND], [_left_hand_view, _SlotInventory.SLOT_LEFT_HAND]]:
		var c := _inventory.get_storage_container(pair[1])
		if c != null and pair[0].is_visible_in_tree():
			targets.append({"kind": "grid" if pair[0] is _GridView else "slot", "view": pair[0], "container": c, "slot_index": 0})
	var strap := _inventory.get_storage_container(_SlotInventory.CONTAINER_STRAP)
	for i in _strap_views.size():
		if strap != null and _strap_views[i].is_visible_in_tree():
			targets.append({"kind": "slot", "view": _strap_views[i], "container": strap, "slot_index": i})
	return targets


func hit_test_inventory_at(screen_pos: Vector2) -> Dictionary:
	var stride: float = UNIFIED_CELL_PX + CELL_GAP_PX
	for t in _get_inventory_targets():
		var view: Control = t["view"]
		var rect: Rect2 = view.get_global_rect()
		if not rect.has_point(screen_pos):
			continue
		var c: _Container = t["container"]
		if t["kind"] == "grid":
			var local_pos: Vector2 = view.get_global_transform_with_canvas().affine_inverse() * screen_pos
			var cell := Vector2i(int(floor((local_pos.x - 2.0) / stride)), int(floor((local_pos.y - 2.0) / stride)))
			var placement := c.get_placement_at_cell(cell)
			return {"hit": true, "container": c, "cell": cell, "placement": placement, "slot_index": -1}
		else:
			var s_idx: int = int(t["slot_index"])
			var placement := c.get_placement_in_slot(s_idx)
			return {"hit": true, "container": c, "cell": Vector2i(s_idx, 0), "placement": placement, "slot_index": s_idx}
	return {"hit": false}


func get_inventory_item_screen_center(container_id: StringName, uid: String) -> Vector2:
	var stride: float = UNIFIED_CELL_PX + CELL_GAP_PX
	for t in _get_inventory_targets():
		var c: _Container = t["container"]
		if c.container_id != container_id:
			continue
		var p := c.get_placement(uid)
		if p.is_empty():
			continue
		var view: Control = t["view"]
		var rect: Rect2 = view.get_global_rect()
		if t["kind"] == "grid":
			var pos: Vector2i = p["pos"]
			var sz: Vector2i = p["size"]
			var cx: float = 2.0 + (float(pos.x) + float(sz.x) * 0.5) * stride - CELL_GAP_PX * 0.5
			var cy: float = 2.0 + (float(pos.y) + float(sz.y) * 0.5) * stride - CELL_GAP_PX * 0.5
			return view.get_global_transform_with_canvas() * Vector2(cx, cy)
		elif int(t["slot_index"]) == int(p.get("slot_index", 0)):
			return rect.get_center()
	return Vector2(-1.0, -1.0)
