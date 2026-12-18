extends SceneTree
const Preview=preload("res://levels/prologue_imperial_tower/ProloguePlayerPreview.tscn")
const Catalog=preload("res://framework/documents/NewspaperCatalog.gd")
var failures:=0
var checks:=0
func _initialize(): run.call_deferred()
func ok(test:bool,label:String):
	checks+=1
	if not test:failures+=1
	print("ORDER ", "PASS " if test else "FAIL ",label)
func esc():
	var e:=InputEventKey.new()
	e.keycode=KEY_ESCAPE
	e.physical_keycode=KEY_ESCAPE
	e.pressed=true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame
	e.pressed=false
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame
func run():
	var guard=root.get_node("WindowFocusMouseGuard")
	for hero in ["detective","quer"]:
		var stage=Preview.instantiate()
		root.add_child(stage)
		var p:ShoulderPlayer3D=stage._start_player(hero)
		var counter=stage.get_node("Prologue/PreviewStreetCounter")
		var hud=p.get_node("InventoryHud") as InventoryHud
		var reader=p.get_node("NewspaperReaderOverlay") as NewspaperReaderOverlay
		p.global_position=Vector3(99.2,18.05,-39.5)
		await physics_frame
		hud.set_menu_open(true)
		await process_frame
		var modal_before:bool=guard.has_modal()
		var opened:bool=counter.open_counter()
		ok(modal_before and not opened,hero+" open bag blocks market input")
		await esc()
		ok(not reader.is_open() and not guard.has_modal() and p.controls,hero+" Escape returns to normal movement without market stealing focus")
		ok(counter.open_counter(),hero+" market opens after closing bag")
		var price_before:int=counter.seller.balance_fen
		await esc()
		ok(p.controls and not guard.has_modal() and counter.seller.balance_fen==price_before,hero+" Escape market does not buy")
		ok(counter.open_counter(),hero+" market reopens after cancel")
		(counter.find_child("press",true,false) as Button).pressed.emit()
		await esc()
		hud.set_menu_open(true)
		await process_frame
		var grid:=hud.find_child("PocketGridView",true,false) as Control
		var c:=InputEventMouseButton.new()
		c.button_index=MOUSE_BUTTON_LEFT
		c.position=Vector2(12,12)
		c.pressed=true
		c.double_click=true
		grid._gui_input(c)
		ok(reader.is_open() and reader.get_current_issue().issue_id==Catalog.ISSUE_JIANGHAI_CHRONICLE_2891,hero+" physical pocket grid opens real bought issue")
		ok(not counter.open_counter(),hero+" open reader preserves newest modal")
		await esc()
		ok(not reader.is_open() and hud.is_menu_open(),hero+" Escape unwinds only top reader")
		await esc()
		ok(not guard.has_modal() and p.controls,hero+" second Escape restores world")
		ok(counter.open_counter(),hero+" returns to same stand after reading")
		await esc()
		var start:=p.global_position
		p.yaw=-PI/2
		Input.action_press("move_up")
		for i in 35:await physics_frame
		Input.action_release("move_up")
		ok(p.global_position.distance_to(start)>.45 and p.is_on_floor(),hero+" actual movement resumes along merchant lane")
		stage.queue_free()
		await process_frame
	print("ORDER SUMMARY ",checks," checks ",failures," failures")
	quit(0 if failures==0 else 1)
