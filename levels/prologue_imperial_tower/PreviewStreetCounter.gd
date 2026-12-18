extends Node3D
const Sale := preload("res://framework/commerce/CounterSale.gd")
const Catalog := preload("res://framework/documents/NewspaperCatalog.gd")
const Tuning := preload("res://gameplay/player/GameFeel.tres")
const LOCATION := Vector3(101.0, 18.0, -39.80)
const REACH := 2.5
const SCOPED_CJK := preload("res://assets/typography/NoticeFang.ttf")
const MODAL := &"prologue_preview_market"
var seller: RefCounted
var _actor: ShoulderPlayer3D
var _hint: Label
var _window: PanelContainer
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
	_guard = get_node("/root/WindowFocusMouseGuard")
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
	_hint.text = "%s  看看报摊（可跳过）" % OS.get_keycode_string(Tuning.key_interact)
	center.add_child(_hint)
	_hint.hide()
	_window = PanelContainer.new()
	_window.theme = Theme.new()
	_window.theme.default_font = SCOPED_CJK
	hud.add_child(_window)
	_window.position = Vector2(30, 30)
	_window.custom_minimum_size.x = 300
	_window.hide()
	_rebuild("闲逛也可以。不必购买任何东西。")

func can_open() -> bool:
	return is_instance_valid(_actor) and _actor.global_position.distance_to(global_position) <= REACH

func _process(_dt: float) -> void:
	_hint.visible = can_open() and not _window.visible and _actor.controls and not _guard.has_modal()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == Tuning.key_interact or event.keycode == Tuning.key_interact) and can_open() and not _window.visible:
		if open_counter():
			get_viewport().set_input_as_handled()

func open_counter() -> bool:
	if not can_open() or _window.visible or not _actor.controls or _guard.has_modal():
		return false
	_controls = _actor.controls
	_actor.controls = false
	_owns_controls = true
	_window.show()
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
	var flags := {&"insufficient_funds": "余额不足。", &"no_room": "随身没有空位。", &"sold_out": "已经售完。"}
	var reply := "已买下，物品收进随身物品。" if receipt.ok else String(flags.get(receipt.reason, "暂时无法购买。"))
	_rebuild(reply)

func _rebuild(message: String) -> void:
	_offer_panel_generation += 1
	for old in _window.get_children():
		_window.remove_child(old)
		old.queue_free()
	var body := VBoxContainer.new()
	_window.add_child(body)
	var heading := Label.new()
	heading.text = "报摊 · 日用　余额 %d 分" % seller.balance_fen
	body.add_child(heading)
	for sku: StringName in seller.list_offers():
		var offer: Dictionary = seller.list_offers()[sku]
		var buy := Button.new()
		buy.name = String(sku)
		buy.text = "%s  ·  %d 分  ·  余 %d" % [offer.item.name, offer.price_fen, offer.stock]
		buy.disabled = int(offer.stock) == 0
		body.add_child(buy)
		buy.pressed.connect(_order.bind(sku, _offer_panel_generation))
	var status := Label.new()
	status.text = message
	body.add_child(status)
	var close := Button.new()
	close.text = "不买 / 离开"
	body.add_child(close)
	close.pressed.connect(close_counter)
