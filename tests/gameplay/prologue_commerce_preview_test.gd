extends SceneTree
const Preview := preload("res://levels/prologue_imperial_tower/ProloguePlayerPreview.tscn")
const Service := preload("res://framework/commerce/CounterSale.gd")
const Catalog := preload("res://framework/documents/NewspaperCatalog.gd")
const Tuning := preload("res://gameplay/player/GameFeel.tres")
var count := 0
var failed := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, msg: String) -> void:
	count += 1
	print("PASS " if ok else "FAIL ", msg)
	if not ok: failed += 1
func run() -> void:
	for hero in ["detective", "quer"]:
		var preview := Preview.instantiate() as Node3D
		root.add_child(preview)
		var actor: ShoulderPlayer3D = preview._start_player(hero)
		var stage := preview.get_node("Prologue")
		var inv := actor.get_node("SlotInventory") as SlotInventory
		var counter := stage.get_node("PreviewStreetCounter")
		var sale: RefCounted = counter.seller
		check(actor.slot_inventory == inv, hero + " actual controller bound to SlotInventory")
		check(not counter.open_counter(), hero + " spawn no shop modal")
		# Place the real player on the avenue sidewalk to isolate the kiosk integration.
		actor.global_position = Vector3(99.2, 18.05, -39.5)
		for i in 6: await physics_frame
		check(counter.can_open(), hero + " street counter within reach")
		var interact := InputEventKey.new()
		interact.physical_keycode = Tuning.key_interact
		interact.pressed = true
		Input.parse_input_event(interact)
		Input.flush_buffered_events()
		await process_frame
		check(not actor.controls, hero + " actual interact opens the counter")
		counter.close_counter()
		check(actor.controls and sale.balance_fen == 8 and inv.get_storage_container(inv.SLOT_POCKET).get_item_count() == 0, hero + " leaving without buy preserves balance/storage")
		# Continue to the existing onward area, with zero purchases.
		var seen: Array[String] = []
		stage.call("reset_beat_triggers")
		stage.prologue_beat_reached.connect(func(id: String) -> void: seen.append(id))
		actor.global_position = Vector3(93.0, 18.05, -39.5)
		for _w in range(3): await physics_frame
		actor.yaw = -PI/2.0
		var from := actor.global_position.x
		Input.action_press("move_up")
		for i in 145: await physics_frame
		Input.action_release("move_up")
		print("MOVEMENT ",from," => ",actor.global_position," seen ",seen)
		check(actor.global_position.x > from + 1 and seen.has("beat_s8_press_pavilion") and sale.balance_fen == 8, hero + " grounded input reaches press pavilion without buying [local route]")
		actor.global_position = Vector3(99.2, 18.05, -39.5)
		check(counter.open_counter(), hero + " reopens at street counter")
		var seen_at_notice: Array = []
		inv.item_added.connect(func(_slot: StringName, _item: Dictionary) -> void:
			var retry: Dictionary = sale.sell(&"press")
			seen_at_notice.append([sale.balance_fen, sale.list_offers()[&"press"].stock, retry.reason])
		)
		counter.find_child("press", true, false).pressed.emit()
		check(sale.balance_fen == 6 and sale.list_offers()[&"press"].stock == 1, hero + " paper button deducts exactly 2 fen and one copy")
		var items := inv.get_storage_container(inv.SLOT_POCKET).get_items()
		check(items.size() == 1 and items[0].get("issue_id", "") == Catalog.ISSUE_JIANGHAI_CHRONICLE_2891, hero + " actual catalog ID in real pocket")
		check(seen_at_notice == [[6, 1, &"busy"]], hero + " post-commit inventory notice and reentrant buy blocked")
		var reply: Dictionary = sale.sell(&"press")
		check(reply.ok and sale.balance_fen == 4, hero + " intentional repeat consumes next real copy")
		var sold: Dictionary = sale.sell(&"press")
		check(not sold.ok and sold.reason == &"sold_out" and sale.balance_fen == 4, hero + " sold out is not charged")
		check(sale.sell(&"bun").ok, hero + " daily goods purchasable")
		var snapshot := inv.serialize_state()
		var old: Dictionary = sale.list_offers()
		var old_balance: int = sale.balance_fen
		var more: Dictionary = sale.sell(&"twine")
		check(more.reason == &"insufficient_funds" and snapshot == inv.serialize_state() and old == sale.list_offers() and old_balance == sale.balance_fen, hero + " insufficient funds no item, stock, or balance change")
		var full: RefCounted = Service.new(inv, 30, {&"mass":{"price_fen": 2, "stock":2, "item":{"id":"oversize","grid_size":Vector2i(9,9)}}})
		var nofit: Dictionary = full.sell(&"mass")
		check(nofit.reason == &"no_room" and full.balance_fen == 30 and full.list_offers()[&"mass"].stock == 2 and snapshot == inv.serialize_state(), hero + " out-of-space transaction has no side effects")
		counter.close_counter()
		preview.queue_free()
		await process_frame
	print("Commerce preview: ", count, " checks; failures=", failed)
	quit(0 if failed == 0 else 1)
