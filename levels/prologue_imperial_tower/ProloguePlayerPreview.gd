extends Node3D
## Opt-in controller preview, not a gameplay flow or narrative objective system.
const Cast := preload("res://gameplay/crossing/ProductionCast.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const SkirtClearance := preload("res://levels/prologue_imperial_tower/PrologueSkirtClearance.gd")
const StreetCounter := preload("res://levels/prologue_imperial_tower/PreviewStreetCounter.gd")
const HERO_PREFIX := "--prologue-preview="
const STAGED_NAME := {"detective": "DetectiveRig", "quer": "QuerRig"}
const PREVIEW_START := Vector3(0.0, 0.12, -2.0)

func _ready() -> void:
	var hero := ""
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with(HERO_PREFIX):
			continue
		if not hero.is_empty() or not STAGED_NAME.has(arg.trim_prefix(HERO_PREFIX)):
			push_error("Specify exactly one --prologue-preview=detective or --prologue-preview=quer.")
			get_tree().quit(2)
			return
		hero = arg.trim_prefix(HERO_PREFIX)
	if hero.is_empty():
		return  # Keep the underlying staged scene and audit cameras intact.
	_start_player(hero)


func _start_player(hero: String) -> ShoulderPlayer3D:
	var stage := $Prologue
	var staged_actor := stage.get_node_or_null("Characters/" + String(STAGED_NAME[hero])) as Node3D
	if staged_actor == null:
		push_error("Prologue preview could not find the selected staged actor: " + hero)
		get_tree().quit(1)
		return null
	staged_actor.hide()
	# Audit keyboard camera shortcuts belong to the staged preview, not player mode.
	stage.set_process_unhandled_input(false)
	var player := Player.new()
	player.name = "Player"
	player.hero_id = hero
	# This preview stages the other lead separately; a gallery skin swap would duplicate them.
	player.allow_actor_cycle = false
	player.position = PREVIEW_START
	stage.add_child(player)
	if not Cast.apply_prologue_finish(player.visual, hero == "detective"):
		push_error("Prologue preview could not apply appearance to " + hero)
		get_tree().quit(1)
		return null
	if hero == "quer":
		var skirt := SkirtClearance.new()
		skirt.name = "SkirtClearance"
		skirt.configure(player)
		player.add_child(skirt)
	var inventory := SlotInventory.new()
	inventory.name = "SlotInventory"
	player.add_child(inventory)
	player.set_slot_inventory(inventory)
	var hud := InventoryHud.new()
	player.add_child(hud)
	hud.bind_inventory(inventory)
	var reader := NewspaperReaderOverlay.new()
	reader.name = "NewspaperReaderOverlay"
	player.add_child(reader)
	hud.item_read_requested.connect(func(_container: StringName, _uid: String, item: Dictionary) -> void:
		reader.open_issue_by_id(str(item.get("issue_id", "")), false)
	)
	var counter := StreetCounter.new()
	counter.bind(player, inventory)
	stage.add_child(counter)
	player.camera.make_current()
	if stage.has_meta("cloud_review"):
		_place_cloud_cast.call_deferred(stage, hero)
	return player


func _place_cloud_cast(stage: Node3D, hero: String) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	preload("res://levels/prologue_imperial_tower/BaileyCastPlacement.gd").place(stage, hero)
