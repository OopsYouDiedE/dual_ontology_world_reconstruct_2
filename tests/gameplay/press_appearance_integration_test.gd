extends SceneTree
const Preview := preload("res://levels/prologue_imperial_tower/ProloguePlayerPreview.tscn")
const Tune := preload("res://gameplay/player/GameFeel.tres")
const FontResource := preload("res://assets/typography/NoticeFang.ttf")
const SIZES := [Vector2i(960,540), Vector2i(1280,720), Vector2i(720,540)]
var failed := 0
var count := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	count += 1
	if not ok: failed += 1
	print("PASS " if ok else "FAIL ",message)
func step(n:int)->void:
	for i in n: await process_frame
func resize_to(value:Vector2i)->void:
	root.content_scale_size=value
	root.size=value
	await step(8)
func visible_cue_clear(c:Node, radial:Control)->bool:
	var r: Rect2 = c._hint.get_global_rect()
	var baseline:Rect2 = radial.get_global_rect()
	var frame := root.get_visible_rect()
	return c._hint.visible and not r.intersects(baseline) and frame.encloses(r) and absf(frame.get_center().x-r.get_center().x)<2.1
func open_with_key()->void:
	var key := InputEventKey.new()
	key.physical_keycode=Tune.key_interact
	key.pressed=true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await step(3)
func run()->void:
	for hero in ["detective","quer"]:
		var preview = Preview.instantiate()
		root.add_child(preview)
		var a:ShoulderPlayer3D = preview._start_player(hero)
		var c = preview.get_node("Prologue/PreviewStreetCounter")
		var inv = a.get_node("SlotInventory")
		var pocket = inv.get_storage_container(inv.SLOT_POCKET)
		var radial := preview.find_child("InventoryRadialHud",true,false) as Control
		check(not c.open_counter(),hero+" can't shop from alley spawn")
		var stand := c.get_node("HistoricalPressShelves") as Node3D
		check(stand.scene_file_path=="res://assets/architecture/prologue/PressShelvesInk.glb", hero+" normal PackedScene import, no loose runtime GLTF")
		var front := stand.find_child("Enamel merchant sign front",true,false) as MeshInstance3D
		var back := stand.find_child("Enamel merchant sign back",true,false) as MeshInstance3D
		check(front!=null and back!=null and stand.find_child("Ink face open sheet leaf",true,false)!=null, hero+" printed goods + two side sign import")
		check(c.global_position.is_equal_approx(Vector3(101.0,18.0,-39.8)) and c.REACH==2.5,hero+" scripted merchant reach unchanged")
		check(c._hint.get_theme_font("font")==FontResource and c._window.theme.default_font==FontResource and c._hint.mouse_filter==Control.MOUSE_FILTER_IGNORE,hero+" scoped font and nonblocking cue")
		a.spawn_at(Vector3(100.9,18.05,-39.2),0.0)
		for i in 14: await physics_frame
		for i in SIZES.size():
			var closed_size:Vector2i = SIZES[i]
			var next:Vector2i = SIZES[(i+1)%SIZES.size()]
			await resize_to(closed_size)
			check(visible_cue_clear(c,radial) and not c._window.visible and a.controls,hero+" unoverlapped closed state "+str(closed_size))
			await open_with_key()
			check(c._window.visible and not c._hint.visible and not a.controls,hero+" physical E opens panel "+str(closed_size))
			await resize_to(next)
			check(c._window.visible and not c._hint.visible and not a.controls and root.get_visible_rect().encloses(c._window.get_global_rect()),hero+" resizes with modal open "+str(next))
			# First runs deliberately skip. Last runs actually buy via the normal GUI button.
			var expected := 6 if i==2 else 8
			if i==2:
				var button := c.find_child("press",true,false) as Button
				check(button != null and button.get_theme_font("font")==FontResource,hero+" visible product button uses local CJK")
				button.pressed.emit()
				check(c.seller.balance_fen==6 and pocket.get_items().size()==1 and pocket.get_items()[0].get("issue_id")=="jianghai_chronicle_1922_2891",hero+" actual button buys correct catalog issue")
			else:
				check(c.seller.balance_fen==8 and pocket.get_items().is_empty(),hero+" skips without changes")
			var box:VBoxContainer=c._window.get_child(0)
			var close := box.get_child(box.get_child_count()-1) as Button
			check(close != null and close.text=="不买 / 离开",hero+" true unchanged skip-close button")
			close.pressed.emit()
			await step(4)
			check(visible_cue_clear(c,radial) and not c._window.visible and a.controls and c.seller.balance_fen==expected,hero+" close button restores operation after resize")
		preview.queue_free()
		await step(3)
	print("PRESS_INTEGRATION ",count," checks, ",failed," failed")
	quit(failed)
