extends AcademyLevelBase
## The first watch starts in the porter's rest room. The authored ArchBuilder shell
## owns all three spaces; this controller owns the kit, the latch and the handoff.

signal enter_hall(state: Dictionary)

const Story := preload("res://gameplay/screenplay/AcademyStoryScript.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Cast := preload("res://gameplay/crossing/ProductionCast.gd")
const TeammateActor := preload("res://gameplay/crew/StagedTeammate3D.gd")
const RuleBook := preload("res://gameplay/rulebook/AcademyRuleBook.gd")
const EnvSystem := preload("res://framework/environment/AcademyEnvironmentSystem.gd")
const Facts := preload("res://framework/rules/EnvFacts.gd")
const LanternSensor := preload("res://world/instruments/LanternFlame3D.gd")
const Pickup := preload("res://gameplay/crossing/HallPickupSound.gd")
const Note := preload("res://world/props/desk_kit/DeskNote3D.gd")
const Watch := preload("res://world/props/desk_kit/PocketWatch3D.gd")
const Lantern := preload("res://world/props/desk_kit/DeskLantern3D.gd")
const DoorRecipe := preload("res://world/building/production/rule/OpeningRecipes.gd")
const Geometry := preload("res://world/building/recipes/Shared/RecipeGeometry.gd")
const Teammate := preload("res://framework/interaction/TeammateInteractable.gd")
const DESK := Vector3(0, 0, 2.82)
const WAKE := Vector3(0, 0.035, 5.28)
const HALE_MARK := Vector3(5.42, 0, -6.18)
const HALE_EXIT := Vector3(7.68, 0, -6.74)
const PLATE := Vector3(6.58, 1.99, -7.30)
const HALE_CHECKPOINT := Vector3(6.14, 0, -7.06)
const SIDE_DOOR_POS := Vector3(7.40, 1.10, -7.55)
const G02_DOOR_POS := Vector3(8.66, 1.13, -5.95)
const G03_LEVER_POS := Vector3(22.2, 1.12, -5.50)
const G03_HALE_BRACE := Vector3(22.2, 0.0, -6.55)
const G03_HALE_PANIC_PT := Vector3(20.2, 2.4, -9.25)
const G03_BYPASS_POS := Vector3(25.4, 3.45, -6.20)
const HALL_DOOR := Vector3(26.75, 3.55, -5.50)
const HALE_ROOM_INSIDE := Vector3(0.0, 0.0, 1.15)
const HALE_IDLE_EXIT := Vector3(0.0, 0.0, -0.95)
const SAFE_LANDING := Vector3(24.0, 2.4, -9.15)
const SAFE_REST_POINT := Vector3(23.35, 2.4, -9.05)
const SAFE_REST_ANCHOR := Vector3(24.35, 3.16, -9.50)
const COMMAND_LEAD_IN := 3.0
const COMMAND_NEAR_RADIUS := 1.8
const IDLE_VISIT_SECONDS := 8.0
const REST_FLOOD_DELAY := 5.0
const SLOW_RISE_RATE := 0.012
const FLOOD_TARGET_HEIGHT := 3.9
const FLOOD_SURGE_SECONDS := 9.0
const RUN_WARNING_DELAY := 3.2
const RULE_WARNING_LEAD := 0.75
const PLATE_ID := "G-01"
const G03_REPLAY_CUES := ["opening_g03_brace_needed", "opening_g03_brace_arrival_needed",
	"opening_g03_brace_order", "opening_g03_crisis_start", "opening_g03_climb_with_me",
	"opening_g03_safe_landing", "opening_g03_safe_rest", "opening_g03_flood_start",
	"opening_g03_run_with_me", "opening_g03_rule_warning", "opening_g03_hale_panic_mistake",
	"opening_g03_hale_stop", "opening_g03_bypass_wheel"]
const KIT := {
	"letter": {"label": "Night porter’s note", "zh": "夜班门房的信纸", "pos": Vector3(0, 0.808, 3.02), "aim": Vector3(0, 0.838, 3.02)},
	"watch": {"label": "Pocket watch", "zh": "怀表", "pos": Vector3(0.57, 0.809, 3.00), "aim": Vector3(0.57, 0.835, 3.00)},
	"lamp": {"label": "Lantern", "zh": "提灯", "pos": Vector3(-0.61, 0.808, 2.89), "aim": Vector3(-0.61, 0.97, 2.89)},
}

var player: ShoulderPlayer3D
var story := Story.engine()
var rules := RuleBook.engine()
var env_sys: AcademyEnvironmentSystem
var _kit := {}
var _door: LevelMover3D
var _door_g02: LevelMover3D
var _door_g01s: LevelMover3D
var _latch_g01s: EnvLatch3D
var _bulkhead: LevelMover3D
var _g02_pocket: Node3D
var _g03_tide: Node3D
var _custodian_g01s: Node3D
var _lamp_sensor: LanternFlame3D
var _door_body: AnimatableBody3D
var _door_collision: CollisionShape3D
var _one_way_block: CollisionShape3D
var _hale: TeammateActor
var _hale_target: TeammateInteractable
var _woke := false
var _leaving := false
var _latching := false
var _door_locked := false
var _at_closed_door := false
var _look_hint := false
var _e_hint := false
var _said_hello := false
var _elapsed := 0.0
var _idle_seconds := 0.0
var _idle_anchor := WAKE
var _idle_hale_called := false
var _idle_hale_entered := false
var _latched_at := -10.0
var _met_at := -10.0
var _rules_shared := false
var _hale_task := ""
var _hale_depart_at := INF
var _plate_verified := false
var _side_door_latched := false
var _reunited_at := INF
var _g02_entered := false
var _g02_anomaly_s := 0.0
var _g02_cleared := false
var _hale_saved_player := false
var _g03_braced := false
var _g03_crisis := false
var _g03_crisis_at := INF
var _g03_panic_started := false
var _g03_hale_stopped := false
var _g03_hale_climb_stage := 0
var _g03_withdraw_ordered := false
var _g03_safe_arrived := false
var _g03_rest_started_at := INF
var _g03_flood_at := INF
var _g03_run_ordered := false
var _g03_run_ordered_at := INF
var _g03_rule_warned := false
var _g03_rule_warning_at := INF
var _g03_rule_mistake_at := INF
var _fainting := false
var _read_reverse := false
var _read_reverse_seen := false
var _flip := 0.0
var _pickup_sfx: AudioStreamPlayer
var _latch_sfx: AudioStreamPlayer3D
var _reading: DeskNote3D
var _reading_fill: OmniLight3D
var _read_from := Transform3D.IDENTITY
var _read_t := 0.0
var _read_tilt := Vector2.ZERO
const LIFT_SECONDS := 0.46
const RETURN_SECONDS := 0.28
var _returning_note := false
var _guide_panel: PanelContainer

func define_level_manifest() -> Dictionary:
	var groups: Array = []
	for id: String in KIT:
		var item: Dictionary = KIT[id]
		groups.append(_group(id, item.zh, item.label, item.aim, "拿起阅读" if id == "letter" else "收下",
			"Read note" if id == "letter" else "Take", "take_" + id))
	groups.append(_group("rest_door", "休息室门", "Rest room door", Vector3(0, 1.18, 0.08), "开门", "Open", "try_door"))
	var plate := _group("gallery_plate", "G-01 廊牌", "G-01 gallery plate", PLATE, "核对编号", "Verify the number", "verify_plate")
	plate["unlock_when"] = "plate_available"
	groups.append(plate)
	var side := _group("side_door_g01s", "G-01S 铜闩侧门", "G-01S Latched Side Door", SIDE_DOOR_POS, "关紧并扣上铜闩", "Shut & bolt side door", "shut_side_door")
	side["unlock_when"] = "rules_shared"
	groups.append(side)
	var g02_door := _group("g02_door", "无风库房门", "Storeroom G-02 Door", G02_DOOR_POS, "推开前往 G-02", "Open to G-02", "open_g02_door")
	g02_door["unlock_when"] = "g02_unlocked"
	groups.append(g02_door)
	var lever := _group("g03_lever", "配重释放杆", "Counterweight Release", G03_LEVER_POS, "协同拔出释放销", "Pull release pin", "g03_joint_release")
	lever["unlock_when"] = "g02_cleared"
	groups.append(lever)
	var rest := _group("g03_safe_rest", "安全高台长凳", "Safe Landing Bench", SAFE_REST_ANCHOR, "坐下歇息", "Sit and rest", "rest_safe")
	rest["unlock_when"] = "safe_rest_available"
	groups.append(rest)
	var wheel := _group("g03_bypass_wheel", "二层总闸手轮", "Bypass Gate Wheel", G03_BYPASS_POS, "转动手轮撑开大厅闸门", "Turn wheel to raise bulkhead", "g03_bypass_wheel")
	wheel["unlock_when"] = "bypass_ready"
	groups.append(wheel)
	var exit := _group("hall_door", "公共大厅南防风闸", "Public Hall South Bulkhead", HALL_DOOR, "冲入公共大厅", "Enter the hall", "enter_hall")
	exit["unlock_when"] = "hall_available"
	groups.append(exit)
	var lines: Array = []
	for cue: StoryCue in story.book.cues_in("wake_room"):
		if cue.scene != "wake_room" or cue.silent():
			continue
		lines.append({"id": cue.id, "text_en": cue.text_en, "text_zh": cue.text_zh,
			"speaker": "霍铎" if cue.by == "hale" else "", "voice_profile": "hale" if cue.by == "hale" else "resident"})
	return {
		"level_id": "wake_room", "title": "The Porter's Rest Room & Gate Lock",
		"env_profile": {"climate": "../Climate", "danger_phase": "prologue"},
		"capabilities": LevelPipeline.capabilities_for("expedition", {"allow_jump": false, "allow_stomp": false, "render_look": "res://levels/chapter1/wake_room_look.tres"}),
		"objects": [
			{"id": "writing_desk", "kind": "recipe", "catalog_id": "pedestal_desk", "pos": DESK,
			 "params": {"width": 2.32, "depth": 0.82, "height": 0.80}},
			{"id": "porter_bed", "kind": "recipe", "catalog_id": "bed_turned_down", "pos": Vector3(-1.52, 0, 5.0), "yaw": PI},
			{"id": "bedside_cabinet", "kind": "recipe", "catalog_id": "bedside_cabinet", "pos": Vector3(-0.62, 0, 5.94)},
			{"id": "porter_shelf_west", "kind": "recipe", "catalog_id": "bookshelf", "pos": Vector3(-1.54, 0, 0.42),
			 "material_preset": "walnut_varnish", "params": {"width": 1.06, "depth": 0.36, "height": 2.32, "bays": 1, "shelves": 5, "fill": 0.91, "seed": 7}},
			{"id": "porter_shelf_east", "kind": "recipe", "catalog_id": "bookshelf", "pos": Vector3(1.54, 0, 0.42),
			 "material_preset": "walnut_varnish", "params": {"width": 1.06, "depth": 0.36, "height": 2.32, "bays": 1, "shelves": 5, "fill": 0.91, "seed": 19}},
			{"id": "porter_study_chair", "kind": "recipe", "catalog_id": "high_back_chair", "pos": Vector3(0.40, 0, 2.10),
			 "params": {"width": 0.48, "depth": 0.49, "back_height": 1.20}},
			{"id": "passage_shelf", "kind": "recipe", "catalog_id": "bookshelf", "pos": Vector3(0.90, 0, -2.55), "yaw": -PI / 2,
			 "params": {"width": 1.8, "depth": 0.24, "height": 2.05, "bays": 2, "shelves": 4}},
			{"id": "desk_inkwell", "kind": "recipe", "catalog_id": "inkwell_quill", "pos": DESK + Vector3(0.89, 0.807, -0.21)},
			{"id": "desk_ledger", "kind": "recipe", "catalog_id": "book_stack", "pos": DESK + Vector3(-0.81, 0.807, -0.18)},
			{"id": "g02_shelf_north", "kind": "recipe", "catalog_id": "bookshelf", "pos": Vector3(11.4, 0, -8.15),
			 "material_preset": "oak_aged", "params": {"width": 2.0, "depth": 0.36, "height": 2.3, "bays": 2, "shelves": 4}},
			{"id": "g02_table_south", "kind": "glb", "catalog_id": "manor_table_long", "pos": Vector3(13.6, 0, -3.35), "scale": 0.82},
			{"id": "g02_supply_chest", "kind": "glb", "catalog_id": "manor_chest", "pos": Vector3(10.0, 0, -3.15), "scale": 0.82,
			 "interaction": {"from_catalog": true, "action_id": "inspect_g02_chest"}},
			{"id": "g03_work_counter", "kind": "recipe", "catalog_id": "work_counter", "pos": Vector3(22.2, 0, -5.5),
			 "params": {"width": 1.4, "depth": 0.8, "height": 0.95}},
			{"id": "g03_crates", "kind": "glb", "catalog_id": "supply_crates", "pos": Vector3(25.4, 2.4, -6.2), "scale": 0.75},
			{"id": "g03_safe_bench", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(24.2, 2.4, -9.82),
			 "params": {"width": 2.1, "depth": 0.58, "height": 1.0}, "zone": "G-03 L2 safe landing"},
		],
		"interactables": groups,
		"triggers": [
			{"id": "open_eyes", "source_id": "WakePlayer", "how": "Wake fade completes", "dialogue_id": "opening_hint_move"},
			{"id": "show_look", "source_id": "WakePlayer", "how": "First movement or a short pause", "dialogue_id": "opening_hint_look"},
			{"id": "reach_kit", "source_id": "DeskFootprint", "how": "Approach the desk", "dialogue_id": "opening_hint_interact"},
			{"id": "release_latch", "source_id": "rest_door", "how": "Interact with the rest room door", "condition": "All three items held"},
			{"id": "one_way_lock", "source_id": "RestDoorHinge", "how": "Clear the threshold and finish closing", "dialogue_id": "opening_lock_heard"},
			{"id": "hale_calls", "source_id": "GalleryHale", "how": "Turn into the gallery and see Hale", "dialogue_id": "opening_hale_signal"},
			{"id": "hale_room_visit", "source_id": "GalleryHale", "how": "Stay idle after collecting all gear", "condition": "exit_ready and not room_locked", "dialogue_id": "opening_hale_enters_room"},
			{"id": "hale_introduces", "source_id": "GalleryHale", "how": "Talk to Hale in the gallery", "dialogue_id": "opening_hale_meet"},
			{"id": "share_note", "source_id": "GalleryHale", "how": "Give Hale the 8-rule sheet via Q/E", "dialogue_id": "opening_share_note_hale"},
			{"id": "latch_side_door", "source_id": "side_door_g01s", "how": "Shut the brass-latched side door G-01S", "dialogue_id": "opening_shut_side_door"},
			{"id": "check_plate", "source_id": "gallery_plate", "how": "Verify G-01 after agreeing who leads", "dialogue_id": "opening_plate_confirm"},
			{"id": "g02_pocket_trigger", "source_id": "G02_Pocket", "how": "Step into windless room G-02 while carrying the lit lantern", "dialogue_id": "opening_g02_entered"},
			{"id": "g03_release_trigger", "source_id": "g03_lever", "how": "Coordinate with Hale to pull counterweight release", "dialogue_id": "opening_g03_crisis_start"},
			{"id": "g03_climb_order", "source_id": "GalleryHale", "how": "Order Hale up to the safe landing", "dialogue_id": "opening_g03_climb_with_me"},
			{"id": "g03_safe_landing", "source_id": "G03SafeLanding", "how": "Both reach the G-03 L2 landing", "dialogue_id": "opening_g03_safe_landing"},
			{"id": "g03_safe_rest", "source_id": "g03_safe_rest", "how": "Sit on the safe landing bench", "dialogue_id": "opening_g03_safe_rest"},
			{"id": "g03_flood_start", "source_id": "G03_Tide", "how": "White mist accelerates while the pair rests", "dialogue_id": "opening_g03_flood_start"},
			{"id": "g03_run_order", "source_id": "GalleryHale", "how": "Order Hale to run with the player", "dialogue_id": "opening_g03_run_with_me"},
			{"id": "g03_rule_warning", "source_id": "GalleryHale", "how": "Hale turns toward the self-opened side door", "dialogue_id": "opening_g03_rule_warning"},
			{"id": "g03_panic_mistake", "source_id": "GalleryHale", "how": "Hale forgets Rule 07 during the evacuation", "dialogue_id": "opening_g03_hale_panic_mistake"},
			{"id": "hall_handoff", "source_id": "hall_door", "how": "Cross HallSouthBulkhead after turning L2 wheel"},
		],
		"dialogues": lines,
		"ai_routes": [{"actor_id": "hale", "actor_name": "Hale", "role": "partner", "waypoints": [
			{"pos": HALE_MARK, "action": "Turn toward the player and raise a hand under the lamp", "dialogue_id": "opening_hale_signal"},
			{"pos": HALE_ROOM_INSIDE, "action": "Optional: enter the rest room after the player idles with the full kit", "dialogue_id": "opening_hale_enters_room"},
			{"pos": HALE_CHECKPOINT, "action": "Reach G-01 after sharing the 8-rule note and receiving the lead/hold order", "dialogue_id": "opening_hale_at_plate", "foreshadow_sec": COMMAND_LEAD_IN},
			{"pos": Vector3(12.2, 0, -5.5), "action": "Follow into G-02 and step in to smother the pale flame if the player freezes (Rule 04)", "rule_tag": "Rule-04"},
			{"pos": G03_HALE_BRACE, "action": "Brace the counterweight opposite the release pin", "dialogue_id": "opening_g03_crisis_start"},
			{"pos": SAFE_LANDING, "action": "Climb with the player and rest on the safe landing", "dialogue_id": "opening_g03_safe_landing"},
			{"pos": G03_HALE_PANIC_PT, "action": "Panicked mistake: forget Rule 07 and bolt toward the self-reopened side-door shortcut", "rule_tag": "Rule-07", "is_rule_mistake": true, "foreshadow_sec": 4.0, "dialogue_id": "opening_g03_hale_panic_mistake"},
			{"pos": HALL_DOOR, "action": "Follow across the L2 catwalk to HallSouthBulkhead", "dialogue_id": "opening_g03_bypass_wheel", "foreshadow_sec": COMMAND_LEAD_IN},
		]}],
	}

static func _group(id: String, zh: String, en: String, anchor: Vector3, verb_zh: String, verb_en: String, action: String) -> Dictionary:
	return {"id": id, "title": zh, "title_en": en, "anchor_world": anchor,
		"dist_selected": 1.84, "dist_activatable": 2.10, "dist_potential": 2.9,
		"hotspots": [{"id": id + "_use", "part_name": zh, "part_name_en": en, "verb": verb_zh, "verb_en": verb_en, "world_pos": anchor, "action_id": action}]}

func _on_level_ready() -> void:
	story.load_scene("wake_room", true)
	story.attach_debugger()
	story.posted.connect(_present)
	env_sys = EnvSystem.of(self)
	_g02_pocket = get_parent().get_node_or_null("G02_Pocket")
	_g03_tide = get_parent().get_node_or_null("G03_Tide")
	_custodian_g01s = get_parent().get_node_or_null("G01S_Custodian")
	_door_g01s = get_parent().get_node_or_null("SideDoor_G01S") as LevelMover3D
	_latch_g01s = get_parent().get_node_or_null("SideDoor_G01S/Latch") as EnvLatch3D
	_bulkhead = get_parent().get_node_or_null("HallSouthBulkhead") as LevelMover3D
	_build_door()
	var sheet := Note.new()
	var message := story.book.cue("opening_letter_read")
	sheet.text_zh = message.text_zh
	sheet.text_en = message.text_en.replace(" — ", "\n\n— ")
	sheet.line_mm = 7.0
	sheet.set_rule_sides(_printed_side(0, 4), _printed_side(4, 8))
	_build_gallery_plate()
	_add_kit("letter", sheet, -0.13)
	_add_kit("watch", Watch.new(), 0.38)
	_add_kit("lamp", Lantern.new(), -0.19)
	_pickup_sfx = AudioStreamPlayer.new()
	_pickup_sfx.volume_db = -13.0
	add_child(_pickup_sfx)
	player = Player.new()
	player.name = "WakePlayer"
	player.pitch = deg_to_rad(-15.0)
	player.controls = false
	player.allow_crouch = true
	player.position = WAKE
	add_child(player)
	player.spawn_at(WAKE, 0.0)
	player.examine_turn.connect(_tilt_note)
	player.lantern_toggled.connect(_on_player_lantern_toggled)
	player.watch_inspected.connect(_on_player_watch_inspected)
	_lamp_sensor = LanternSensor.new()
	_lamp_sensor.name = "PlayerFlameSensor"
	_lamp_sensor.draw_body = false
	_lamp_sensor.visible = false
	player.facing.add_child(_lamp_sensor)
	_lamp_sensor.position = Vector3(-0.35, 0.9, -0.25)
	_reading_fill = OmniLight3D.new()
	_reading_fill.name = "ReadingFill"
	_reading_fill.position = Vector3(-0.20, 0.12, 0.07)
	_reading_fill.light_color = Color("ffdfb2")
	_reading_fill.light_energy = 0.46
	_reading_fill.light_specular = 0.0
	_reading_fill.omni_range = 0.84
	_reading_fill.omni_attenuation = 0.62
	_reading_fill.light_cull_mask = DeskProp3D.EXAMINE_LAYER
	_reading_fill.hide()
	player.camera.add_child(_reading_fill)
	_stage_hale()
	if _latch_g01s != null:
		_latch_g01s.sprung_open.connect(func():
			if _latch_sfx != null and is_inside_tree():
				_latch_sfx.play())
	if env_sys != null:
		env_sys.refresh()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var veil := ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.color = Color(0.026, 0.019, 0.016, 1)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(veil)
	var fade := create_tween()
	fade.tween_property(veil, "color:a", 0.0, 0.85).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(veil.queue_free)
	fade.tween_callback(func():
		_woke = true
		player.controls = true
		story.fire("event", "opening_wake"))

func _exit_tree() -> void:
	story.detach_debugger()

static func _printed_side(start: int, end: int) -> Dictionary:
	var zh: PackedStringArray = ["夜班守则  ·  %s / 2" % ("1" if start == 0 else "2")]
	var en: PackedStringArray = ["NIGHT WATCH RULES  ·  %s / 2" % ("1" if start == 0 else "2")]
	var printed := AcademyRuleBook.printed()
	for i in range(start, end):
		var rule: Dictionary = printed[i]
		zh.append("%s. %s" % [rule.id, rule.zh])
		en.append("%s. %s" % [rule.id, rule.en])
	return {"zh": "\n\n".join(zh), "en": "\n\n".join(en)}

func _build_gallery_plate() -> void:
	var plaque := Node3D.new()
	plaque.name = "NumberedGalleryPlate"
	plaque.position = PLATE
	add_child(plaque)
	var brass: StandardMaterial3D = Geometry.gen_solid_material("Gallery brass", Color("754a21"), 0.51, 0.53)
	plaque.add_child(Geometry.finish(Geometry.gen_box("Gallery plate", [0, 0, 0], [0.46, 0.19, 0.03], brass, 0.006)))
	var digits := Label3D.new()
	digits.text = PLATE_ID
	digits.position.y = 0.028
	digits.font_size = 46
	digits.pixel_size = 0.0026
	digits.position.z = 0.020
	digits.modulate = Color("fff1cb")
	digits.outline_modulate = Color("271a14")
	plaque.add_child(digits)
	var nameplate := Label3D.new()
	nameplate.text = R18n.pick("值夜廊", "NIGHT GALLERY")
	nameplate.font_size = 26
	nameplate.pixel_size = 0.0013
	nameplate.position = Vector3(0, -0.048, 0.020)
	nameplate.modulate = digits.modulate
	nameplate.outline_modulate = digits.outline_modulate
	plaque.add_child(nameplate)

func _add_kit(id: String, prop: DeskProp3D, yaw: float) -> void:
	prop.name = id.capitalize()
	prop.position = KIT[id].pos
	prop.rotation.y = yaw
	add_child(prop)
	_kit[id] = prop

func _build_door() -> void:
	var palette: Dictionary = Geometry.gen_palette()
	palette.wood_dark = FurnitureCatalog.material("oak_aged")
	palette.wood = FurnitureCatalog.material("walnut_matte")
	palette.wood_light = FurnitureCatalog.material("walnut_varnish")
	palette.brass = FurnitureCatalog.material("brass_antique")
	var door := Geometry.finish(DoorRecipe.gen_closed_door("PorterDoor", palette, 1.38, 2.35))
	add_child(door)
	var leaf := door.get_node("PorterDoor_Left_hinge") as Node3D
	_door = LevelMover3D.new()
	_door.name = "RestDoorHinge"
	_door.open_offset = Vector3.ZERO
	_door.open_rotation_degrees.y = 103.0
	_door.duration = 0.55
	_door.position = leaf.position
	_door.plan_size = Vector2(1.38, 0.18)
	add_child(_door)
	leaf.reparent(_door, true)
	leaf.owner = self  # LevelMover3D poses authored children, not generated helper nodes.
	_door_body = AnimatableBody3D.new()
	_door_body.sync_to_physics = false
	_door_body.position = Vector3(0.681, 1.17, -0.06)
	var collision := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(1.365, 2.34, 0.16)
	collision.shape = slab
	_door_collision = collision
	_door_body.add_child(collision)
	_door.add_child(_door_body)
	_door_body.owner = self

	# Door from NightGallery (G-01) into G-02 windless storeroom
	var g02_door := Geometry.finish(DoorRecipe.gen_closed_door("G02EntryDoor", palette, 1.50, 2.65))
	g02_door.position = Vector3(8.78, 0, -5.95)
	g02_door.rotation.y = -PI / 2.0
	add_child(g02_door)
	var g02_leaf := g02_door.get_node("G02EntryDoor_Left_hinge") as Node3D
	_door_g02 = LevelMover3D.new()
	_door_g02.name = "G02DoorHinge"
	_door_g02.open_offset = Vector3.ZERO
	_door_g02.open_rotation_degrees.y = -95.0
	_door_g02.duration = 0.65
	_door_g02.position = g02_leaf.global_position
	_door_g02.rotation.y = -PI / 2.0
	_door_g02.plan_size = Vector2(1.50, 0.18)
	add_child(_door_g02)
	g02_leaf.reparent(_door_g02, true)
	g02_leaf.owner = self
	_attach_door_collider(_door_g02, Vector3(0.74, 1.32, 0.0), Vector3(1.48, 2.62, 0.16))

	# Side door G-01S with brass draught-sprung latch (starts open, shut by player, springs open on G-03 crisis)
	if is_instance_valid(_door_g01s):
		var side_leaf := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(1.18, 2.32, 0.10)
		side_leaf.mesh = sbox
		side_leaf.material_override = FurnitureCatalog.material("walnut_matte")
		side_leaf.position = Vector3(0.59, 1.16, 0.0)
		_door_g01s.add_child(side_leaf)
		_attach_door_collider(_door_g01s, Vector3(0.59, 1.16, 0.0), Vector3(1.18, 2.32, 0.12))
		if is_instance_valid(_latch_g01s):
			var bolt := MeshInstance3D.new()
			bolt.name = "Bolt"
			var bmesh := BoxMesh.new()
			bmesh.size = Vector3(0.24, 0.06, 0.06)
			bolt.mesh = bmesh
			bolt.material_override = FurnitureCatalog.material("brass_antique")
			_latch_g01s.add_child(bolt)
		_door_g01s.open()

	# South Bulkhead into Public Hall at L2 (+2.4m) + Bypass Wheel pedestal
	if is_instance_valid(_bulkhead):
		var gate_mesh := MeshInstance3D.new()
		var gbox := BoxMesh.new()
		gbox.size = Vector3(0.22, 2.58, 1.78)
		gate_mesh.mesh = gbox
		gate_mesh.material_override = FurnitureCatalog.material("iron_wrought")
		gate_mesh.position = Vector3(0.0, 1.29, 0.0)
		_bulkhead.add_child(gate_mesh)
		_attach_door_collider(_bulkhead, Vector3(0.0, 1.29, 0.0), Vector3(0.22, 2.58, 1.78))

	var wheel_stand := MeshInstance3D.new()
	wheel_stand.name = "BypassWheelProp"
	var wbox := CylinderMesh.new()
	wbox.top_radius = 0.28; wbox.bottom_radius = 0.34; wbox.height = 0.14
	wheel_stand.mesh = wbox
	wheel_stand.material_override = FurnitureCatalog.material("brass_antique")
	wheel_stand.position = Vector3(25.4, 3.25, -6.2)
	wheel_stand.rotation.z = PI / 2.0
	add_child(wheel_stand)

	# Close the threshold immediately after the player clears it, so reversing at a
	# sprint during the swing can never put the player inside the closing leaf.
	var block := StaticBody3D.new()
	block.name = "OneWayThreshold"
	block.position = Vector3(0, 1.16, -0.125)
	add_child(block)
	_one_way_block = CollisionShape3D.new()
	_one_way_block.shape = slab
	_one_way_block.disabled = true
	block.add_child(_one_way_block)
	_latch_sfx = AudioStreamPlayer3D.new()
	_latch_sfx.stream = Pickup.stream("watch")
	_latch_sfx.position = Vector3(0.65, 1.04, 0)
	_latch_sfx.volume_db = -7.0
	_latch_sfx.unit_size = 2.0
	add_child(_latch_sfx)
	_door.motion_finished.connect(func(is_open: bool):
		if not is_open and _latching:
			_door_locked = true
			_latched_at = _elapsed
			if is_instance_valid(_door_collision):
				_door_collision.set_deferred("disabled", false)
			_latch_sfx.play()
			story.fire("event", "opening_room_locked"))

func _attach_door_collider(mover: LevelMover3D, center: Vector3, extents: Vector3) -> void:
	var ab := AnimatableBody3D.new()
	ab.sync_to_physics = false
	ab.position = center
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = extents
	cs.shape = sh
	ab.add_child(cs)
	mover.add_child(ab)
	if self.is_ancestor_of(mover):
		ab.owner = self

func _stage_hale() -> void:
	_hale = TeammateActor.new()
	_hale.name = "GalleryHale"
	_hale.position = HALE_MARK
	_hale.rotation.y = -1.0
	_hale.foreshadow = 4.0
	_hale.level = self
	_hale.rule_engine = rules
	_hale_target = Teammate.new()
	_hale_target.name = "TeammateInteractable"
	_hale_target.interactable_id = "gallery_hale"
	_hale_target.title_en = "Figure in the gallery"
	_hale_target.title_zh = "廊下的人"
	_hale_target.dist_selected = 2.6
	_hale_target.dist_activatable = 3.6
	_hale_target.dist_potential = 8.0
	_hale.add_child(_hale_target)
	add_child(_hale)
	_hale.state = TeammateActor.State.HOLD
	_hale.goal = HALE_MARK
	_hale_target.provider_path = _hale_target.get_path_to(self)
	_hale.mistake_started.connect(func(rid: String):
		if rid == "07" and not _g03_panic_started:
			_g03_panic_started = true
			story.fire("event", "g03_hale_panic_mistake")
			runtime.refresh_interactions())
	_hale.mistake_stopped.connect(func(rid: String):
		if rid == "C-01" and not _g03_hale_stopped:
			_g03_hale_stopped = true
			_hale.calm_down()
			unlocked_flags["bypass_ready"] = true
			story.fire("interact", "g03_hale_stop")
			_flash_g01s_silhouette()
			runtime.refresh_interactions())

func actor_facts(_actor: Node) -> Dictionary:
	if _g03_crisis and not _g03_hale_stopped and _g03_hale_climb_stage >= 3 and is_instance_valid(_hale) and _hale.global_position.distance_to(G03_HALE_PANIC_PT) <= 1.2 and is_instance_valid(_latch_g01s) and _latch_g01s.reopened_after_hand():
		return {"checkout_pending": true}
	return {}

func actor_focus(_actor: Node, rule_id: String) -> Variant:
	if rule_id == "C-01":
		return Vector3(16.8, 3.6, -9.5)
	return null

func actor_say(_actor: Node, text: String) -> void:
	if is_instance_valid(dialogue_presenter):
		dialogue_presenter.say("hale_live", R18n.pick("霍铎", "Hale"), text, "hale")

func on_actor_mistake(_actor: Node, _rule_id: String) -> void:
	_trigger_prologue_reset("rule07")

func teammate_orders() -> Array:
	if not _said_hello or not is_instance_valid(_hale):
		return []
	if _hale.state in [TeammateActor.State.NOTICE, TeammateActor.State.WINDUP]:
		return [{"id": "stop", "verb_zh": "停下！别进那扇门！", "verb_en": "Stop! Don't go through!", "part": "hand", "urgent": true}]
	if not bool(story.get_var("hale.met")):
		return [
			{"id": "opening_hale_lantern", "verb_en": "Show your lantern", "verb_zh": "亮灯示意", "part": "hand"},
			{"id": "opening_hale_voice", "verb_en": "Call softly", "verb_zh": "轻声招呼", "part": "head"},
		]
	if not _rules_shared:
		if _elapsed < _met_at + COMMAND_LEAD_IN:
			return []
		return [
			{"id": "share_note", "verb_en": "Share the 8-rule note", "verb_zh": "递给他看八条守则", "part": "hand"},
		]
	if _hale_task.is_empty():
		return [
			{"id": "opening_hale_lead", "verb_en": "Lead to G-01", "verb_zh": "带路到 G-01", "part": "shoulder"},
			{"id": "opening_hale_hold", "verb_en": "Hold here; I'll check", "verb_zh": "留在灯下，我去核对", "part": "head"},
		]
	if _g02_cleared and not _g03_counterweight_ready() and not _g03_braced and player.global_position.x >= 16.5:
		return [
			{"id": "brace_lever", "verb_en": "Brace opposite counterweight", "verb_zh": "拉住对侧配重掣杆", "part": "hand"},
		]
	if _g03_counterweight_ready() and not _g03_safe_arrived and not _g03_withdraw_ordered:
		return [
			{"id": "g03_climb_with_me", "verb_en": "Come up to the safe landing", "verb_zh": "跟我上安全高台", "part": "shoulder"},
		]
	if _g03_crisis and not _g03_hale_stopped and not _g03_run_ordered:
		return [
			{"id": "g03_run_with_me", "verb_en": "Hale—run with me!", "verb_zh": "霍铎，跟我跑！", "part": "hand"},
		]
	return []

func on_teammate_order(id: String, _ctx: Dictionary) -> void:
	var room_contact := _idle_hale_entered and not _door_locked
	var max_dist := 14.0 if id == "stop" else (6.0 if room_contact else 3.4)
	var hale_dist := _hale.global_position.distance_to(player.global_position)
	if not _said_hello or hale_dist > max_dist:
		return
	if id != "stop" and not room_contact and hale_dist > COMMAND_NEAR_RADIUS and not _can_call_hale():
		return
	if not teammate_orders().any(func(order): return order.id == id):
		return
	if id == "stop":
		_hale.stop_mistake()
		return
	if id == "share_note":
		_rules_shared = true
		_hale.share_rules(PackedStringArray(["04", "05", "07", "08"]))
		story.fire("interact", "opening_share_note")
		_hale.assist_player("share")
		if _idle_hale_entered:
			_hale_task = "follow"
			_hale.state = TeammateActor.State.FOLLOW
			unlocked_flags["plate_available"] = true
		unlocked_flags["rules_shared"] = true
		runtime.refresh_interactions()
		return
	if id == "brace_lever":
		_g03_braced = true
		_hale.state = TeammateActor.State.GOTO
		_hale.goal = G03_HALE_BRACE
		story.fire("interact", "opening_g03_brace_order")
		runtime.refresh_interactions()
		return
	if id == "g03_climb_with_me":
		_g03_withdraw_ordered = true
		_g03_hale_climb_stage = 0
		_hale.state = TeammateActor.State.GOTO
		story.fire("interact", "g03_climb_with_me")
		runtime.refresh_interactions()
		return
	if id == "g03_run_with_me":
		_g03_run_ordered = true
		_g03_run_ordered_at = _elapsed
		_hale.state = TeammateActor.State.FOLLOW
		story.fire("interact", "g03_run_with_me")
		runtime.refresh_interactions()
		return
	story.fire("interact", id)
	if id in ["opening_hale_lantern", "opening_hale_voice"] and bool(story.get_var("hale.met")):
		if id == "opening_hale_lantern":
			var lamp := player.held_lantern as DeskLantern3D
			if is_instance_valid(lamp):
				lamp.signal_light()
		_met_at = _elapsed
		_hale_target.title_en = "Hale"
		_hale_target.title_zh = "霍铎"
		_hale.assist_player("greet")
	elif id in ["opening_hale_lead", "opening_hale_hold"]:
		_hale_task = "lead" if id == "opening_hale_lead" else "hold"
		if _hale_task == "lead":
			_hale_depart_at = _elapsed + COMMAND_LEAD_IN
		unlocked_flags["plate_available"] = true
		runtime.refresh_interactions()

func _process(dt: float) -> void:
	if not _woke or _leaving or _fainting:
		return
	_update_note(dt)
	_elapsed += dt
	story.tick(dt)
	var feet := player.global_position
	_tick_idle_visit(feet, dt)
	_sync_held_lantern_to_env()
	if not _look_hint and (_elapsed > 2.2 or WAKE.distance_to(feet) > 0.45):
		_look_hint = true
		story.fire("event", "opening_look_hint")
	if not _e_hint and _look_hint and feet.distance_to(DESK) < 1.95:
		_e_hint = true
		story.fire("event", "opening_interact_hint")
	var at_door := feet.z > 0.0 and feet.z < 0.95 and absf(feet.x) < 0.87
	if at_door and not _at_closed_door and not _door.is_open and not bool(story.get_var("opening.exit_ready")):
		story.fire("interact", "opening_exit")
	_at_closed_door = at_door
	if _door.is_open and not _latching and feet.z < -1.76:
		if _idle_hale_entered and not _door_locked and is_instance_valid(_hale) and _hale.global_position.z > -0.35:
			# The idle-route Hale entered the room; let him clear the leaf before locking it behind both.
			pass
		else:
			_latching = true
			_one_way_block.set_deferred("disabled", false)
			_door.close()
	if _door_locked:
		if feet.z < -1.0 and feet.z > -4.6:
			story.fire("event", "opening_stationery_passage")
		if feet.z < -4.95:
			story.fire("event", "opening_service_gallery")
			if not _said_hello and _elapsed - _latched_at > 1.1 and _can_see_hale():
				_said_hello = true
				_hale.assist_player("wave")
				story.fire("event", "opening_hale_visible")
	_tick_g02(feet, dt)
	_tick_g03(feet, dt)
	_update_hale(feet, dt)

func _tick_idle_visit(feet: Vector3, dt: float) -> void:
	if _idle_hale_called or _idle_hale_entered or _door.is_open or _door_locked:
		return
	if not bool(story.get_var("opening.exit_ready")) or _reading != null or is_instance_valid(_guide_panel):
		_idle_anchor = feet
		_idle_seconds = 0.0
		return
	if _idle_anchor.distance_to(feet) > 0.08:
		_idle_anchor = feet
		_idle_seconds = 0.0
		return
	_idle_seconds += dt
	if _idle_seconds < IDLE_VISIT_SECONDS:
		return
	_idle_hale_called = true
	_idle_seconds = 0.0
	_door.open()
	if is_instance_valid(_door_collision):
		_door_collision.set_deferred("disabled", true)
	if interactable_nodes.has("rest_door"):
		interactable_nodes["rest_door"].enabled = false
	if is_instance_valid(_hale):
		_hale.state = TeammateActor.State.GOTO
		_hale.goal = HALE_ROOM_INSIDE

func _sync_held_lantern_to_env() -> void:
	var lamp := player.held_lantern as DeskLantern3D
	if not is_instance_valid(lamp) or not is_instance_valid(_lamp_sensor):
		return
	lamp.lit = player.lantern_lit
	_lamp_sensor.lit = player.lantern_lit
	lamp.pale = _lamp_sensor.pale
	lamp.lean = Vector2(_lamp_sensor.lean.x, _lamp_sensor.lean.z)

func _tick_g02(feet: Vector3, dt: float) -> void:
	if _g02_cleared or feet.x < 9.1 or feet.x > 16.6:
		return
	if not _g02_entered:
		_g02_entered = true
		story.fire("event", "opening_g02_pocket")
	if player.lantern_lit and is_instance_valid(_lamp_sensor) and _lamp_sensor.warns():
		_g02_anomaly_s += dt
		if _g02_anomaly_s >= 2.6:
			_g02_cleared = true
			_hale_saved_player = true
			player.set_lantern_lit(false)
			_hale.state = TeammateActor.State.GOTO
			_hale.goal = feet + Vector3(-0.9, 0.0, 0.0)
			_hale.assist_player("04")
			story.fire("event", "opening_g02_hale_save")
			runtime.refresh_interactions()

func _tick_g03(feet: Vector3, _dt: float) -> void:
	if not _g03_counterweight_ready():
		return
	if not _g03_crisis:
		if _g03_safe_arrived:
			if not is_inf(_g03_flood_at) and _elapsed >= _g03_flood_at:
				_start_g03_flood()
			return
		if _g03_withdraw_ordered and feet.y >= 2.15:
			var player_safe := Vector2(feet.x - SAFE_LANDING.x, feet.z - SAFE_LANDING.z).length()
			var hale_safe := Vector2(_hale.global_position.x - SAFE_REST_POINT.x, _hale.global_position.z - SAFE_REST_POINT.z).length()
			if player_safe <= 2.2 and hale_safe <= 1.1:
				_arrive_safe()
		return
	if is_instance_valid(env_sys):
		var s: EnvSample = env_sys.sample(feet + Vector3(0, 0.05, 0))
		if s.tide_height >= feet.y + 1.45:
			_trigger_prologue_reset("mist")
			return
	if is_instance_valid(_latch_g01s) and _latch_g01s.reopened_after_hand() and feet.z < -8.0 and feet.x < 16.0:
		_trigger_prologue_reset("shadow")
	if not _g03_hale_stopped and _g03_run_ordered:
		if not _g03_rule_warned and _elapsed >= _g03_run_ordered_at + RUN_WARNING_DELAY:
			_g03_rule_warned = true
			_g03_rule_warning_at = _elapsed
			_g03_rule_mistake_at = _elapsed + RULE_WARNING_LEAD
			story.fire("event", "g03_rule_warning")
			runtime.refresh_interactions()
		if _g03_rule_warned and not _g03_panic_started and _elapsed >= _g03_rule_mistake_at:
			_hale.start_mistake("C-01")
	if unlocked_flags.get("hall_available", false) and feet.x >= 26.2 and feet.y >= 1.8:
		_enter_hall_now()

func _g03_counterweight_ready() -> bool:
	return bool(story.get_var("opening.g03_counterweight_ready"))

func _arrive_safe() -> void:
	if _g03_safe_arrived:
		return
	_g03_safe_arrived = true
	_hale.state = TeammateActor.State.HOLD
	_hale.goal = SAFE_REST_POINT
	unlocked_flags["safe_rest_available"] = true
	story.fire("event", "g03_safe_landing")
	runtime.refresh_interactions()

func _start_g03_flood() -> void:
	if _g03_crisis or not _g03_safe_arrived:
		return
	_g03_crisis = true
	_g03_crisis_at = _elapsed
	if is_instance_valid(_g03_tide):
		if _g03_tide.has_method("surge"):
			_g03_tide.surge(FLOOD_TARGET_HEIGHT, FLOOD_SURGE_SECONDS)
		else:
			_g03_tide.rise_rate = 0.052
	if is_instance_valid(_custodian_g01s):
		_custodian_g01s.active = true
	if is_instance_valid(_door_g01s):
		_door_g01s.open()
	if is_instance_valid(_latch_g01s):
		_latch_g01s.sprung = true
	_hale.state = TeammateActor.State.HOLD
	_hale.goal = _hale.global_position
	story.fire("event", "g03_flood_start")
	runtime.refresh_interactions()

func _can_see_hale() -> bool:
	var eye := player.camera.global_position
	var target := _hale.global_position + Vector3.UP * 1.52
	if player.camera.is_position_behind(target) or not player.camera.is_position_in_frustum(target):
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye, target, 1, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

## Voice orders work while the pair are close and nothing solid separates them.
## Facing Hale is useful for aiming, but turning away should not swallow a command.
func _can_call_hale() -> bool:
	var eye := player.camera.global_position
	var target := _hale.global_position + Vector3.UP * 1.52
	var ray := PhysicsRayQueryParameters3D.create(eye, target, 1, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _update_hale(feet: Vector3, _dt: float) -> void:
	if not is_instance_valid(_hale) or _hale.state in [TeammateActor.State.NOTICE, TeammateActor.State.WINDUP, TeammateActor.State.DOWN]:
		return
	if _idle_hale_called and not _idle_hale_entered:
		_hale.state = TeammateActor.State.GOTO
		_hale.goal = HALE_ROOM_INSIDE
		if _hale.global_position.distance_to(HALE_ROOM_INSIDE) <= 0.65:
			_idle_hale_entered = true
			_said_hello = true
			_met_at = _elapsed
			_hale.state = TeammateActor.State.HOLD
			_hale.goal = HALE_ROOM_INSIDE
			_hale_target.title_en = "Hale"
			_hale_target.title_zh = "霍铎"
			_hale.assist_player("greet")
			story.fire("event", "opening_hale_enters_room")
			runtime.refresh_interactions()
		return
	if _idle_hale_entered and not _door_locked:
		if _rules_shared and feet.z < -0.4:
			_hale.state = TeammateActor.State.GOTO
			_hale.goal = HALE_IDLE_EXIT
		else:
			_hale.state = TeammateActor.State.HOLD
			_hale.goal = _hale.global_position
		return
	if _idle_hale_entered and is_inf(_reunited_at):
		if _plate_verified:
			if _hale.global_position.distance_to(HALE_CHECKPOINT) <= 0.5:
				_reunited_at = _elapsed
				_hale.state = TeammateActor.State.HOLD
				story.fire("event", "opening_hale_at_plate")
				_check_g02_door_unlock()
			else:
				_hale.state = TeammateActor.State.GOTO
				_hale.goal = HALE_CHECKPOINT
		else:
			_hale.state = TeammateActor.State.FOLLOW
		return
	if _g03_counterweight_ready() and not _g03_hale_stopped and not _g03_crisis:
		if not _g03_withdraw_ordered:
			_hale.state = TeammateActor.State.HOLD
			_hale.goal = G03_HALE_BRACE
		elif not _g03_safe_arrived:
			_stage_hale_safe_climb()
		else:
			_hale.state = TeammateActor.State.HOLD
		return
	if _g03_crisis and not _g03_hale_stopped:
		if _g03_rule_warned and not _g03_panic_started:
			_hale.state = TeammateActor.State.GOTO
			_hale.goal = G03_HALE_PANIC_PT
		elif _g03_run_ordered:
			_hale.state = TeammateActor.State.FOLLOW
		else:
			_hale.state = TeammateActor.State.HOLD
			_hale.goal = _hale.global_position
		return
	if _g03_hale_stopped:
		_hale.state = TeammateActor.State.FOLLOW
		return
	if _g02_entered and _hale.state != TeammateActor.State.FOLLOW and not _g03_braced:
		_hale.state = TeammateActor.State.FOLLOW
		return
	if _elapsed >= _reunited_at + COMMAND_LEAD_IN and _hale.goal != HALE_EXIT and not _g03_braced:
		_hale.state = TeammateActor.State.GOTO
		_hale.goal = HALE_EXIT
	elif _elapsed >= _depart_at_or_inf() and _hale.goal != HALE_CHECKPOINT and is_inf(_reunited_at):
		_hale.state = TeammateActor.State.GOTO
		_hale.goal = HALE_CHECKPOINT
	if _plate_verified and is_inf(_reunited_at) and _hale.global_position.distance_to(HALE_CHECKPOINT) <= 0.5 and feet.distance_to(HALE_CHECKPOINT) < 2.6:
		_reunited_at = _elapsed
		story.fire("event", "opening_hale_at_plate")
		_check_g02_door_unlock()

func _stage_hale_safe_climb() -> void:
	_hale.state = TeammateActor.State.GOTO
	var hp := _hale.global_position
	if Vector2(hp.x - SAFE_REST_POINT.x, hp.z - SAFE_REST_POINT.z).length() <= 0.55:
		_g03_hale_climb_stage = 3
		_hale.state = TeammateActor.State.HOLD
		return
	if _g03_hale_climb_stage == 0:
		var stair_approach := Vector3(17.8, 0.0, -2.6)
		_hale.goal = stair_approach
		if hp.distance_to(stair_approach) <= 0.65:
			_g03_hale_climb_stage = 1
	elif _g03_hale_climb_stage == 1:
		var stair_top := Vector3(23.6, 2.4, -2.6)
		_hale.goal = stair_top
		if hp.y >= 2.15 and hp.x >= 23.0:
			_g03_hale_climb_stage = 2
	elif _g03_hale_climb_stage == 2:
		var north_corner := Vector3(24.0, 2.4, -9.25)
		_hale.goal = north_corner
		if hp.z <= -8.5:
			_g03_hale_climb_stage = 3
	else:
		_hale.goal = SAFE_REST_POINT
		if Vector2(hp.x - SAFE_REST_POINT.x, hp.z - SAFE_REST_POINT.z).length() <= 0.55:
			_hale.state = TeammateActor.State.HOLD

func _depart_at_or_inf() -> float:
	return _hale_depart_at

func _check_g02_door_unlock() -> void:
	if _plate_verified and _side_door_latched and not is_inf(_reunited_at):
		unlocked_flags["g02_unlocked"] = true
		runtime.refresh_interactions()

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if not _woke or _leaving or _fainting or _reading != null:
		return
	if action_id == "take_letter":
		_begin_note()
	elif action_id.begins_with("take_"):
		_take(action_id.trim_prefix("take_"))
	elif action_id == "try_door" and not _latching and not _door.is_open:
		story.fire("interact", "opening_exit")
		if bool(story.get_var("opening.exit_ready")):
			interactable_nodes["rest_door"].enabled = false
			_door.open()
			if is_instance_valid(_door_collision):
				_door_collision.set_deferred("disabled", true)
	elif action_id == "verify_plate" and not _plate_verified and not _hale_task.is_empty() and player.position.distance_to(Vector3(PLATE.x, 0, PLATE.z)) < 2.4:
		_plate_verified = true
		interactable_nodes["gallery_plate"].enabled = false
		story.fire("interact", "opening_gallery_plate")
		if _hale_task == "hold":
			_hale_depart_at = _elapsed + COMMAND_LEAD_IN
		_check_g02_door_unlock()
	elif action_id == "shut_side_door" and not _side_door_latched and _rules_shared:
		_side_door_latched = true
		if is_instance_valid(_latch_g01s):
			_latch_g01s.shut_by_hand()
		if _latch_sfx != null:
			_latch_sfx.play()
		interactable_nodes["side_door_g01s"].enabled = false
		story.fire("interact", "shut_side_door")
		_check_g02_door_unlock()
	elif action_id == "open_g02_door" and unlocked_flags.get("g02_unlocked", false):
		interactable_nodes["g02_door"].enabled = false
		if is_instance_valid(_door_g02):
			_door_g02.open()
	elif action_id == "g03_joint_release" and not _g03_counterweight_ready() and _g02_cleared:
		if not _g03_braced:
			story.fire("event", "opening_g03_brace_needed")
			return
		if _hale.global_position.distance_to(G03_HALE_BRACE) > 1.1:
			story.fire("event", "opening_g03_brace_arrival_needed")
			return
		_g03_hale_climb_stage = 0
		interactable_nodes["g03_lever"].enabled = false
		_hale.state = TeammateActor.State.HOLD
		_hale.goal = G03_HALE_BRACE
		story.fire("interact", "g03_joint_release")
		runtime.refresh_interactions()
	elif action_id == "rest_safe" and _g03_safe_arrived and not _g03_crisis:
		if interactable_nodes.has("g03_safe_rest"):
			interactable_nodes["g03_safe_rest"].enabled = false
		_g03_rest_started_at = _elapsed
		_g03_flood_at = _elapsed + REST_FLOOD_DELAY
		if is_instance_valid(_g03_tide):
			if _g03_tide.has_method("begin_rise"):
				_g03_tide.begin_rise(SLOW_RISE_RATE)
			else:
				_g03_tide.rise_rate = SLOW_RISE_RATE
		story.fire("interact", "g03_rest_safe")
		runtime.refresh_interactions()
	elif action_id == "g03_bypass_wheel" and unlocked_flags.get("bypass_ready", false):
		interactable_nodes["g03_bypass_wheel"].enabled = false
		if is_instance_valid(_bulkhead):
			_bulkhead.open()
		unlocked_flags["hall_available"] = true
		story.fire("interact", "g03_bypass_wheel")
		runtime.refresh_interactions()
	elif action_id == "enter_hall" and unlocked_flags.get("hall_available", false):
		_enter_hall_now()

func _enter_hall_now() -> void:
	if _leaving:
		return
	_leaving = true
	player.controls = false
	if is_instance_valid(_bulkhead):
		_bulkhead.close()
	enter_hall.emit({
		"from_wake_room": true,
		"letter_held": true,
		"watch_held": true,
		"lamp_held": true,
		"hale_met": true,
		"rules_read": _read_reverse_seen,
		"rules_shared": _rules_shared,
		"side_door_latched": _side_door_latched,
		"g02_cleared": _g02_cleared,
		"hale_saved_player": _hale_saved_player,
		"g03_counterweight_ready": _g03_counterweight_ready(),
		"g03_safe": _g03_safe_arrived,
		"g03_rested": not is_inf(_g03_rest_started_at),
		"g03_evacuating": _g03_run_ordered,
		"g03_crisis": _g03_crisis,
		"player_stopped_hale": _g03_hale_stopped,
		"hale_entered_room": _idle_hale_entered,
		"hale_trust": _hale.trust if is_instance_valid(_hale) else 0,
		"clock_minutes": story.state.clock_minutes,
	})

func _on_player_lantern_toggled(lit: bool) -> void:
	_sync_held_lantern_to_env()
	if not lit and _g02_entered and not _g02_cleared:
		_g02_cleared = true
		story.fire("interact", "opening_g02_douse_self")
		runtime.refresh_interactions()

func _on_player_watch_inspected() -> void:
	if is_instance_valid(dialogue_presenter):
		var m := int(story.state.clock_minutes)
		var h := (m / 60) % 24
		var mm := m % 60
		dialogue_presenter.thought("wake_watch_peek", R18n.pick("怀表指针指着 %02d:%02d，秒针跳得很稳。", "Pocket watch reads %02d:%02d, second hand ticking evenly.") % [h, mm])

func _flash_g01s_silhouette() -> void:
	var sil := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.24; cap.height = 1.72
	sil.mesh = cap
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.02, 0.02, 0.03, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sil.material_override = m
	sil.position = Vector3(14.5, 3.2, -9.6)
	add_child(sil)
	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.4)
	tw.tween_callback(sil.queue_free)

func _trigger_prologue_reset(reason: String) -> void:
	if _fainting:
		return
	_fainting = true
	player.controls = false
	story.fire("event", "prologue_reset_" + reason)
	var veil := ColorRect.new()
	veil.color = Color(0.02, 0.015, 0.015, 0.0)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(veil)
	var tw := create_tween()
	tw.tween_property(veil, "color:a", 1.0, 0.7)
	tw.tween_callback(func():
		_g03_braced = false
		_g03_crisis = false
		_g03_crisis_at = INF
		_g03_panic_started = false
		_g03_hale_stopped = false
		_g03_hale_climb_stage = 0
		_g03_withdraw_ordered = false
		_g03_safe_arrived = false
		_g03_rest_started_at = INF
		_g03_flood_at = INF
		_g03_run_ordered = false
		_g03_run_ordered_at = INF
		_g03_rule_warned = false
		_g03_rule_warning_at = INF
		_g03_rule_mistake_at = INF
		for cue_id: String in G03_REPLAY_CUES:
			story.unfire(cue_id)
		story.set_var("opening.g03_counterweight_ready", false)
		story.set_var("opening.g03_safe", false)
		story.set_var("opening.g03_rested", false)
		story.set_var("opening.g03_crisis", false)
		story.set_var("opening.g03_evacuating", false)
		story.set_var("opening.g03_hale_stopped", false)
		unlocked_flags["bypass_ready"] = false
		unlocked_flags["safe_rest_available"] = false
		unlocked_flags["hall_available"] = false
		if interactable_nodes.has("g03_lever"):
			interactable_nodes["g03_lever"].enabled = true
		if interactable_nodes.has("g03_safe_rest"):
			interactable_nodes["g03_safe_rest"].enabled = true
		if interactable_nodes.has("g03_bypass_wheel"):
			interactable_nodes["g03_bypass_wheel"].enabled = true
		if is_instance_valid(_g03_tide):
			_g03_tide.rise_rate = 0.0
			if _g03_tide.has_method("clear_surge"):
				_g03_tide.clear_surge()
			if _g03_tide.has_method("begin_rise"):
				_g03_tide.begin_rise(0.0)
		if is_instance_valid(_custodian_g01s):
			_custodian_g01s.active = false
		if is_instance_valid(_latch_g01s):
			_latch_g01s.sprung = false
			_latch_g01s.closed_by_hand = true
			if is_instance_valid(_door_g01s):
				_door_g01s.close()
		player.spawn_at(Vector3(17.2, 0.05, -5.5), -PI / 2.0)
		if is_instance_valid(_hale):
			_hale.reset_staging()
			_hale.global_position = Vector3(17.5, 0.0, -5.5)
			_hale.state = TeammateActor.State.FOLLOW
			_hale.goal = player.global_position
		runtime.refresh_interactions())
	tw.tween_property(veil, "color:a", 0.0, 0.6)
	tw.tween_callback(func():
		veil.queue_free()
		_fainting = false
		player.controls = true)

func _begin_note() -> void:
	var note := _kit.get("letter") as DeskNote3D
	if not is_instance_valid(note) or note.taken:
		return
	_reading = note
	_read_from = note.global_transform
	_read_t = 0.0
	_read_tilt = Vector2.ZERO
	_read_reverse = false
	_flip = 0.0
	_returning_note = false
	var eye := player.global_position + Vector3.UP * (Player.EYE_HEIGHT - 0.18)
	var toward := note.global_position - eye
	# Keep the eye over the player’s actual feet and lean into the reading pose. Aim above the desk
	# so the lantern and watch remain in the background of the printed page.
	var h := Vector3(toward.x, 0.0, toward.z).normalized()
	if h.is_zero_approx():
		h = -player.camera.global_basis.z.slide(Vector3.UP).normalized()
	var gaze := (h + Vector3.DOWN * 0.52).normalized()
	player.enter_first_person_examine(Transform3D(Basis.looking_at(gaze), eye))
	_reading.set_contact(false)
	_reading.set_examine_layer(true)
	_reading.set_grip_reach(0.0)
	_reading_fill.show()
	runtime.refresh_interactions()
	runtime.toast(R18n.pick("R：翻面    E：收下    Esc：放回", "R: flip sheet    E: keep    Esc: put back"), 90.0)

func _tilt_note(relative: Vector2) -> void:
	if _reading != null and not _returning_note:
		_read_tilt = (_read_tilt + relative * 0.004).clamp(Vector2(-0.24, -0.18), Vector2(0.24, 0.18))

func _update_note(dt: float) -> void:
	if _reading == null:
		return
	var duration := RETURN_SECONDS if _returning_note else LIFT_SECONDS
	_read_t = minf(_read_t + dt / duration, 1.0)
	var k := smoothstep(0.0, 1.0, _read_t)
	if _returning_note:
		var home := global_transform * _reading.home
		_reading.global_transform = _read_from.interpolate_with(home, k)
		_flip = move_toward(_flip, 0.0, dt / RETURN_SECONDS)
		_reading.set_reading_side(_flip)
		_reading.set_grip_reach(1.0 - k, _flip)
		if _read_t >= 1.0:
			_finish_note(false)
		return
	_flip = move_toward(_flip, 1.0 if _read_reverse else 0.0, dt / 0.46)
	if _flip >= 1.0:
		_read_reverse_seen = true
	var eye := player.eye_transform()
	var face := Basis(Vector3.UP, _read_tilt.x) * Basis(Vector3.RIGHT, _read_tilt.y) * Basis(Vector3.RIGHT, PI * 0.5)
	var held := eye * Transform3D(face, Vector3(0, -0.006, -_reading.examine_distance))
	_reading.global_transform = _read_from.interpolate_with(held, k)
	_reading.set_reading_side(_flip)
	_reading.set_grip_reach(k, _flip)

func _finish_note(keep: bool) -> void:
	var note := _reading
	_reading = null
	_returning_note = false
	_reading_fill.hide()
	player.leave_examine()
	runtime.toast("", 0.0)
	if keep:
		_take("letter")
	else:
		note.put_back()
	runtime.refresh_interactions()

func _runtime_view() -> Dictionary:
	var view_data := super._runtime_view()
	view_data["can_show"] = _reading == null
	return view_data

func _take(id: String) -> void:
	var prop := _kit.get(id) as DeskProp3D
	if not is_instance_valid(prop) or prop.taken:
		return
	story.fire("interact", "opening_" + id)
	prop.take()
	interactable_nodes[id].enabled = false
	_pickup_sfx.stream = Pickup.stream("paper" if id == "letter" else id)
	_pickup_sfx.play()
	if id in ["watch", "lamp"]:
		player.set_view(Player.VIEW_SHOULDER)
		prop.show()
	match id:
		"watch":
			prop.set_held(true)
			player.hold_watch(prop)
			player.allow_watch_peek = true
		"lamp":
			player.hold_lantern(prop)
			player.allow_lamp_toggle = true
		"letter":
			player.allow_gaze_lower = true

func _present(post: Dictionary) -> void:
	match str(post.by):
		"opening_hint": runtime.toast(post.text, 2.2)
		"thought": runtime.thought(post.id, post.text)
		"opening_letter": dialogue_presenter.captions.post(post.id, "", post.text, "opening_letter")
		_: runtime.say(post.id, post.speaker, post.text, "hale")

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else WAKE

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else null

func _input(event: InputEvent) -> void:
	if _reading != null:
		if event.is_action_pressed("interact"):
			if _read_t >= 1.0 and not _returning_note:
				_finish_note(true)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
			if _read_t >= 1.0 and not _returning_note:
				_read_reverse = not _read_reverse
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			if not _returning_note:
				_returning_note = true
				_read_from = _reading.global_transform
				_read_t = 0.0
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			if is_instance_valid(_guide_panel):
				_toggle_guide()
				get_viewport().set_input_as_handled()
				return
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.physical_keycode in [KEY_TAB, KEY_I] and bool(story.get_var("rules.held")):
			_toggle_guide()
			get_viewport().set_input_as_handled()
			return
		elif event.physical_keycode == KEY_F8:
			R18n.toggle_locale()
			var sheet := _kit.get("letter") as DeskNote3D
			if is_instance_valid(sheet) and not sheet.taken:
				sheet.refresh_ink()
				if _reading == sheet:
					sheet.set_examine_layer(true)
			get_viewport().set_input_as_handled()
			return
	super._input(event)

func _toggle_guide() -> void:
	if is_instance_valid(_guide_panel):
		_guide_panel.queue_free()
		_guide_panel = null
		player.controls = true
		return
	player.controls = false
	_guide_panel = PanelContainer.new()
	_guide_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_guide_panel.custom_minimum_size = Vector2(680, 420)
	var vb := VBoxContainer.new()
	_guide_panel.add_child(vb)
	var title := Label.new()
	title.text = R18n.pick("夜班守则（第一章 · Tab / Esc 合上）", "Night Watch Rules (Ch.1 · Tab / Esc to close)")
	vb.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(660, 360)
	vb.add_child(scroll)
	var list := VBoxContainer.new()
	scroll.add_child(list)
	for r: Dictionary in AcademyRuleBook.printed():
		var row := Label.new()
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.text = "%s. %s" % [r.id, R18n.pick(str(r.zh), str(r.en))]
		list.add_child(row)
	ui_layer.add_child(_guide_panel)

func mcp_observe() -> Dictionary:
	var stg := "rest_room"
	if player.position.x > 16.8:
		stg = "g03_upper_gallery" if player.position.y >= 1.9 else "g03_lock_chamber"
	elif player.position.x > 8.8:
		stg = "g02_storeroom"
	elif player.position.z < -4.95:
		stg = "night_gallery"
	elif player.position.z < -0.65:
		stg = "stationery_passage"
	return {"phase": "wake_room", "stage": stg,
		"player_observation": player.snapshot().merged({"yaw": player.yaw, "pitch": player.pitch}), "held": {"letter": story.get_var("opening.letter_held"),
		"watch": story.get_var("watch.held"), "lantern": story.get_var("lamp.held")},
		"door_open": _door.is_open, "door_locked": _door_locked,
		"reading_note": _reading != null, "note_ready": _reading != null and _read_t >= 1.0 and not _returning_note,
		"note_side": "reverse" if _read_reverse else "front",
		"hale_visible": _said_hello, "hale_met": story.get_var("hale.met"), "rules_shared": _rules_shared,
		"side_door_latched": _side_door_latched, "g02_cleared": _g02_cleared, "hale_saved_player": _hale_saved_player,
		"g03_crisis": _g03_crisis, "g03_hale_stopped": _g03_hale_stopped, "hale_task": _hale_task,
		"plate_verified": _plate_verified, "g02_unlocked": unlocked_flags.get("g02_unlocked", false),
		"bypass_ready": unlocked_flags.get("bypass_ready", false), "hall_available": unlocked_flags.get("hall_available", false),
		"interaction": dual_ui.get_state_snapshot(), "story_cues": story.state.fired.keys()}
