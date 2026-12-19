extends Node3D
const Sale := preload("res://framework/commerce/CounterSale.gd")
const Catalog := preload("res://framework/documents/NewspaperCatalog.gd")
const Tuning := preload("res://gameplay/player/GameFeel.tres")
const LOCATION := Vector3(101.0, 18.0, -39.80)
const REACH := 2.5
const SCOPED_CJK := preload("res://assets/typography/NoticeFang.ttf")
const MODAL := &"prologue_preview_market"
const REPLY_FLAGS := {
	&"insufficient_funds": "余额不足。",
	&"no_room": "随身没有空位。",
	&"sold_out": "已经售完。",
}
var seller: RefCounted
var _actor: ShoulderPlayer3D
var _hint: Label
var _window: PanelContainer
var _heading: Label
var _status: Label
var _offer_buttons: Dictionary = {}
var _controls := true
var _owns_controls := false
var _offer_panel_generation := 0
var _guard: Node

func bind(actor: ShoulderPlayer3D, inventory: SlotInventory) -> void:
	name = "PreviewStreetCounter"
	_actor = actor
	var issue := Catalog.get_issue(Catalog.ISSUE_JIANGHAI_CHRONICLE_2891)
	seller = Sale.new(inventory, 8, {
		&"press": {"price_fen": 2, "stock": 2, "item": {"id": "newspaper_" + issue.issue_id, "name": issue.title, "issue_id": issue.issue_id, "category": "newspaper", "grid_size": Vector2i.ONE}},
		&"bun": {"price_fen": 3, "stock": 2, "item": {"id": "steamed_bun", "name": "馒头", "grid_size": Vector2i.ONE}},
		&"twine": {"price_fen": 4, "stock": 1, "item": {"id": "cotton_twine", "name": "棉线", "grid_size": Vector2i.ONE}},
	})

func _ready() -> void:
	global_position = LOCATION
	var shelves := preload("res://assets/architecture/prologue/PressShelvesInk.glb").instantiate() as Node3D
	shelves.name = "HistoricalPressShelves"
	add_child(shelves)
	shelves.position = Vector3(0.0, -0.0574, -1.15)
	shelves.rotation.z = atan(0.01091)
	# Match bench envelope, not separate newspaper stacks. Keep collider wholly behind walking lane.
	var body := StaticBody3D.new()
	body.name = "PressShelfCollision"
	shelves.add_child(body)
	body.position = Vector3(-0.05, 0.5475, 0.28)
	var shape := CollisionShape3D.new()
	var volume := BoxShape3D.new()
	volume.size = Vector3(1.26, 0.985, 0.73)
	shape.shape = volume
	body.add_child(shape)
	_guard = get_node_or_null("/root/WindowFocusMouseGuard")
	var hud := CanvasLayer.new()
	add_child(hud)
	# Reserve the HUD corners for hands/shortcuts; this cue has its own safe strip.
	var hint_strip := MarginContainer.new()
	hint_strip.name = "StreetCounterHintStrip"
	hint_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hint_strip)
	hint_strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_strip.offset_left = 16.0
	hint_strip.offset_right = -16.0
	hint_strip.offset_top = -64.0
	hint_strip.offset_bottom = -24.0
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_strip.add_child(center)
	_hint = Label.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_override("font", SCOPED_CJK)
	_hint.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.06, 0.90))
	_hint.add_theme_constant_override("outline_size", 5)
	_hint.text = "%s  看看报摊（可跳过）" % OS.get_keycode_string(Tuning.key_interact as Key)
	var hint_pill := PanelContainer.new()
	hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = Color(0.08, 0.07, 0.06, 0.72)
	pill_style.set_corner_radius_all(6)
	pill_style.content_margin_left = 12
	pill_style.content_margin_right = 12
	pill_style.content_margin_top = 4
	pill_style.content_margin_bottom = 4
	hint_pill.add_theme_stylebox_override("panel", pill_style)
	hint_pill.add_child(_hint)
	center.add_child(hint_pill)
	_hint.hide()
	hint_pill.hide()
	_window = PanelContainer.new()
	_window.theme = Theme.new()
	_window.theme.default_font = SCOPED_CJK
	var win_style := StyleBoxFlat.new()
	win_style.bg_color = Color(0.11, 0.10, 0.09, 0.92)
	win_style.border_color = Color(0.68, 0.56, 0.36, 0.65)
	win_style.set_border_width_all(1)
	win_style.set_corner_radius_all(6)
	win_style.set_content_margin_all(14)
	_window.add_theme_stylebox_override("panel", win_style)
	hud.add_child(_window)
	_window.position = Vector2(30, 30)
	_window.custom_minimum_size.x = 300
	_window.hide()
	if seller != null:
		_build_window("闲逛也可以。不必购买任何东西。")

func can_open() -> bool:
	return is_inside_tree() and seller != null and is_instance_valid(_actor) and _actor.global_position.distance_to(global_position) <= REACH

func _process(_dt: float) -> void:
	var show_hint: bool = can_open() and is_instance_valid(_window) and not _window.visible and _actor.controls and (not is_instance_valid(_guard) or not _guard.has_modal())
	if is_instance_valid(_hint):
		_hint.visible = show_hint
		var hint_holder := _hint.get_parent() as CanvasItem
		if hint_holder != null and hint_holder != _hint:
			hint_holder.visible = show_hint

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == Tuning.key_interact or event.keycode == Tuning.key_interact) and can_open() and is_instance_valid(_window) and not _window.visible:
		if open_counter():
			get_viewport().set_input_as_handled()

func open_counter() -> bool:
	if not can_open() or not is_instance_valid(_window) or _window.visible or not _actor.controls or (is_instance_valid(_guard) and _guard.has_modal()):
		return false
	_controls = _actor.controls
	_actor.controls = false
	_owns_controls = true
	_window.show()
	if is_instance_valid(_guard):
		_guard.push_modal(MODAL, close_counter, {"require_pointer": true})
	return true

func close_counter() -> void:
	if not is_instance_valid(_window) or not _window.visible:
		return
	_window.hide()
	_release_counter_modal()

func _release_counter_modal() -> void:
	if not _owns_controls:
		return
	_owns_controls = false
	if is_instance_valid(_actor):
		_actor.controls = _controls
	if is_instance_valid(_guard):
		_guard.pop_modal(MODAL)

func _exit_tree() -> void:
	_release_counter_modal()

func _order(sku: StringName, panel_generation: int) -> void:
	if not _owns_controls or not _window.visible or not can_open() or panel_generation != _offer_panel_generation:
		return
	var receipt: Dictionary = seller.sell(sku)
	var reply := "已买下，物品收进随身物品。" if receipt.ok else String(REPLY_FLAGS.get(receipt.reason, "暂时无法购买。"))
	_refresh_window(reply)

func _build_window(message: String) -> void:
	_offer_panel_generation += 1
	_offer_buttons.clear()
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	_window.add_child(body)
	_heading = Label.new()
	body.add_child(_heading)
	for sku: StringName in seller.list_offers():
		var buy := Button.new()
		buy.name = String(sku)
		body.add_child(buy)
		buy.pressed.connect(_order.bind(sku, _offer_panel_generation))
		_offer_buttons[sku] = buy
	_status = Label.new()
	body.add_child(_status)
	var close := Button.new()
	close.text = "不买 / 离开"
	body.add_child(close)
	close.pressed.connect(close_counter)
	_refresh_window(message)

func _refresh_window(message: String) -> void:
	_heading.text = "报摊 · 日用　余额 %d 分" % seller.balance_fen
	var offers: Dictionary = seller.list_offers()
	for sku: StringName in offers:
		var buy := _offer_buttons.get(sku) as Button
		if is_instance_valid(buy):
			var offer: Dictionary = offers[sku]
			buy.text = "%s  ·  %d 分  ·  余 %d" % [offer.item.name, offer.price_fen, offer.stock]
			buy.disabled = int(offer.stock) == 0
	_status.text = message
