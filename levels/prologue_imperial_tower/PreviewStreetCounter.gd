extends Node3D
const Sale := preload("res://framework/commerce/CounterSale.gd")
const Catalog := preload("res://framework/documents/NewspaperCatalog.gd")
const Tuning := preload("res://gameplay/player/GameFeel.tres")
const LOCATION := Vector3(10.2, 5.61, -49.80)
const REACH := 2.5
const MODAL := &"prologue_preview_market"
var seller: RefCounted
var _actor: ShoulderPlayer3D
var _hint: Label
var _window: PanelContainer
var _controls := true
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
	# Display-only stand behind the curb, never a new collision.
	var stand := MeshInstance3D.new()
	var volume := BoxMesh.new()
	volume.size = Vector3(1.0, 0.78, 0.42)
	stand.mesh = volume
	stand.position.y = 0.39
	var stain := StandardMaterial3D.new()
	stain.albedo_color = Color("#473628")
	stand.material_override = stain
	add_child(stand)
	_guard = get_node("/root/WindowFocusMouseGuard")
	var marker := Label3D.new()
	marker.text = "报摊 · 日用"
	marker.position.y = 1.32
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.modulate = Color("#fff0cb")
	add_child(marker)
	var hud := CanvasLayer.new()
	add_child(hud)
	_hint = Label.new()
	hud.add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(24, get_viewport().get_visible_rect().size.y - 52)
	_hint.text = "%s  看看报摊（可跳过）" % OS.get_keycode_string(Tuning.key_interact)
	_hint.hide()
	_window = PanelContainer.new()
	hud.add_child(_window)
	_window.position = Vector2(30, 30)
	_window.custom_minimum_size.x = 300
	_window.hide()
	_rebuild("闲逛也可以。不必购买任何东西。")

func can_open() -> bool:
	return is_instance_valid(_actor) and _actor.global_position.distance_to(global_position) <= REACH

func _process(_dt: float) -> void:
	_hint.visible = can_open() and not _window.visible

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == Tuning.key_interact or event.keycode == Tuning.key_interact) and can_open() and not _window.visible:
		open_counter()
		get_viewport().set_input_as_handled()

func open_counter() -> bool:
	if not can_open() or _window.visible or not _actor.controls:
		return false
	_controls = _actor.controls
	_actor.controls = false
	_window.show()
	_guard.push_modal(MODAL, close_counter, {"require_pointer": true})
	return true

func close_counter() -> void:
	if not is_instance_valid(_window) or not _window.visible:
		return
	_window.hide()
	if is_instance_valid(_actor):
		_actor.controls = _controls
	_guard.pop_modal(MODAL)

func _exit_tree() -> void:
	if is_instance_valid(_guard):
		_guard.pop_modal(MODAL)

func _order(sku: StringName) -> void:
	var receipt: Dictionary = seller.sell(sku)
	var flags := {&"insufficient_funds": "余额不足。", &"no_room": "随身没有空位。", &"sold_out": "已经售完。"}
	var reply := "已买下，物品收进随身物品。" if receipt.ok else String(flags.get(receipt.reason, "暂时无法购买。"))
	_rebuild(reply)

func _rebuild(message: String) -> void:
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
		buy.pressed.connect(_order.bind(sku))
	var status := Label.new()
	status.text = message
	body.add_child(status)
	var close := Button.new()
	close.text = "不买 / 离开"
	body.add_child(close)
	close.pressed.connect(close_counter)
