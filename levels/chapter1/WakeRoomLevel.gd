extends AcademyLevelBase
## The first watch starts in the porter's rest room. The authored ArchBuilder shell
## owns all three spaces; this controller owns the kit, the latch and the handoff.

signal enter_hall(state: Dictionary)

const Story := preload("res://gameplay/screenplay/AcademyStoryScript.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Cast := preload("res://gameplay/crossing/ProductionCast.gd")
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
const COMMAND_LEAD_IN := 3.0
const PLATE_ID := "G-01"
const HALL_DOOR := Vector3(8.52, 1.13, -5.95)
const KIT := {
	"letter": {"label": "Night porter’s note", "zh": "夜班门房的信纸", "pos": Vector3(0, 0.808, 3.02), "aim": Vector3(0, 0.838, 3.02)},
	"watch": {"label": "Pocket watch", "zh": "怀表", "pos": Vector3(0.57, 0.809, 3.00), "aim": Vector3(0.57, 0.835, 3.00)},
	"lamp": {"label": "Lantern", "zh": "提灯", "pos": Vector3(-0.61, 0.808, 2.89), "aim": Vector3(-0.61, 0.97, 2.89)},
}

var player: ShoulderPlayer3D
var story := Story.engine()
var _kit := {}
var _door: LevelMover3D
var _door_body: AnimatableBody3D
var _one_way_block: CollisionShape3D
var _hale: Node3D
var _hale_target: TeammateInteractable
var _hale_anim: CharacterAnimator
var _hale_walking := false
var _woke := false
var _leaving := false
var _latching := false
var _door_locked := false
var _at_closed_door := false
var _look_hint := false
var _e_hint := false
var _said_hello := false
var _elapsed := 0.0
var _latched_at := -10.0
var _met_at := -10.0
var _hale_task := ""
var _hale_depart_at := INF
var _plate_verified := false
var _reunited_at := INF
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

func define_level_manifest() -> Dictionary:
	var groups: Array = []
	for id: String in KIT:
		var item: Dictionary = KIT[id]
		groups.append(_group(id, item.zh, item.label, item.aim, "拿起阅读" if id == "letter" else "收下",
			"Read note" if id == "letter" else "Take", "take_" + id))
	groups.append(_group("rest_door", "休息室门", "Rest room door", Vector3(0, 1.18, 0.08), "开门", "Open", "try_door"))
	var exit := _group("hall_door", "公共大厅", "Public Hall", HALL_DOOR, "走进大厅", "Enter the hall", "enter_hall")
	exit["unlock_when"] = "hall_available"
	groups.append(exit)
	var plate := _group("gallery_plate", "G-01 廊牌", "G-01 gallery plate", PLATE, "核对编号", "Verify the number", "verify_plate")
	plate["unlock_when"] = "plate_available"
	groups.append(plate)
	var lines: Array = []
	for cue: StoryCue in story.book.cues_in("wake_room"):
		if cue.scene != "wake_room" or cue.silent():
			continue
		lines.append({"id": cue.id, "text_en": cue.text_en, "text_zh": cue.text_zh,
			"speaker": "霍铎" if cue.by == "hale" else "", "voice_profile": "hale" if cue.by == "hale" else "resident"})
	return {
		"level_id": "wake_room", "title": "The Porter's Rest Room",
		"capabilities": LevelPipeline.capabilities_for("hall", {"render_look": "res://levels/chapter1/wake_room_look.tres"}),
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
		],
		"interactables": groups,
		"triggers": [
			{"id": "open_eyes", "source_id": "WakePlayer", "how": "Wake fade completes", "dialogue_id": "opening_hint_move"},
			{"id": "show_look", "source_id": "WakePlayer", "how": "First movement or a short pause", "dialogue_id": "opening_hint_look"},
			{"id": "reach_kit", "source_id": "DeskFootprint", "how": "Approach the desk", "dialogue_id": "opening_hint_interact"},
			{"id": "release_latch", "source_id": "rest_door", "how": "Interact with the rest room door", "condition": "All three items held"},
			{"id": "one_way_lock", "source_id": "RestDoorHinge", "how": "Clear the threshold and finish closing", "dialogue_id": "opening_lock_heard"},
			{"id": "hale_calls", "source_id": "GalleryHale", "how": "Turn into the gallery and see Hale", "dialogue_id": "opening_hale_signal"},
			{"id": "hale_introduces", "source_id": "GalleryHale", "how": "Talk to Hale in the gallery", "dialogue_id": "opening_hale_meet"},
			{"id": "check_plate", "source_id": "gallery_plate", "how": "Verify G-01 after agreeing who leads", "dialogue_id": "opening_plate_confirm"},
			{"id": "rejoin_plate", "source_id": "GalleryHale", "how": "Both people reach the verified plate", "dialogue_id": "opening_hale_at_plate"},
			{"id": "hall_handoff", "source_id": "hall_door", "how": "Interact with the hall threshold after both verify G-01"},
		],
		"dialogues": lines,
		"ai_routes": [{"actor_id": "hale", "actor_name": "Hale", "role": "partner", "waypoints": [
			{"pos": HALE_MARK, "action": "Turn toward the player and raise a hand under the lamp", "dialogue_id": "opening_hale_signal"},
			{"pos": HALE_CHECKPOINT, "action": "Reach G-01 after the lead command, or after the player scouts", "dialogue_id": "opening_hale_at_plate", "foreshadow_sec": COMMAND_LEAD_IN},
			{"pos": HALE_EXIT, "action": "Move to the hall threshold when both have confirmed G-01", "dialogue_id": "opening_hale_at_plate", "foreshadow_sec": COMMAND_LEAD_IN},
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
	player.position = WAKE
	add_child(player)
	player.spawn_at(WAKE, 0.0)
	player.examine_turn.connect(_tilt_note)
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
	var exit_door := Geometry.finish(DoorRecipe.gen_closed_door("HallEntryDoor", palette, 1.76, 2.68, true))
	exit_door.position = Vector3(8.66, 0, -5.95)
	exit_door.rotation.y = -PI / 2.0
	add_child(exit_door)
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
	_door_body.add_child(collision)
	_door.add_child(_door_body)
	_door_body.owner = self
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
			_latch_sfx.play()
			story.fire("event", "opening_room_locked"))

func _stage_hale() -> void:
	_hale = Node3D.new()
	_hale.name = "GalleryHale"
	_hale.position = HALE_MARK
	_hale.rotation.y = -1.0
	add_child(_hale)
	if not "--logic-lite" in OS.get_cmdline_user_args():
		if Cast.attach_hero(_hale, "hale"):
			_hale_anim = _hale.get_meta("character_animator") as CharacterAnimator
	_hale_target = Teammate.new()
	_hale_target.interactable_id = "gallery_hale"
	_hale_target.title_en = "Figure in the gallery"
	_hale_target.title_zh = "廊下的人"
	_hale_target.dist_selected = 2.1
	_hale_target.dist_activatable = 2.65
	_hale_target.dist_potential = 4.6
	_hale.add_child(_hale_target)
	_hale_target.provider_path = _hale_target.get_path_to(self)

func teammate_orders() -> Array:
	if not _said_hello or not is_instance_valid(_hale):
		return []
	if not bool(story.get_var("hale.met")):
		return [
			{"id": "opening_hale_lantern", "verb_en": "Show your lantern", "verb_zh": "亮灯示意", "part": "hand"},
			{"id": "opening_hale_voice", "verb_en": "Call softly", "verb_zh": "轻声招呼", "part": "head"},
		]
	if _hale_task.is_empty() and _elapsed >= _met_at + COMMAND_LEAD_IN:
		return [
			{"id": "opening_hale_lead", "verb_en": "Lead to G-01", "verb_zh": "带路到 G-01", "part": "shoulder"},
			{"id": "opening_hale_hold", "verb_en": "Hold here; I'll check", "verb_zh": "留在灯下，我去核对", "part": "head"},
		]
	return []

func on_teammate_order(id: String, _ctx: Dictionary) -> void:
	if not _said_hello or _hale.position.distance_to(player.position) > 2.8 or not _can_see_hale():
		return
	if not teammate_orders().any(func(order): return order.id == id):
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
		if _hale_anim != null:
			_hale_anim.play_gesture(&"interact", 0.9)
	elif id in ["opening_hale_lead", "opening_hale_hold"]:
		_hale_task = "lead" if id == "opening_hale_lead" else "hold"
		if _hale_task == "lead":
			_hale_depart_at = _elapsed + COMMAND_LEAD_IN
		unlocked_flags["plate_available"] = true
		runtime.refresh_interactions()

func _process(dt: float) -> void:
	if not _woke or _leaving:
		return
	_update_note(dt)
	_elapsed += dt
	story.tick(dt)
	var feet := player.global_position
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
				if _hale_anim != null:
					_hale_anim.play_gesture(&"interact", 0.9)
				story.fire("event", "opening_hale_visible")
	_update_hale(feet, dt)

func _can_see_hale() -> bool:
	var eye := player.camera.global_position
	var target := _hale.global_position + Vector3.UP * 1.52
	if player.camera.is_position_behind(target) or not player.camera.is_position_in_frustum(target):
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye, target, 1, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _update_hale(feet: Vector3, dt: float) -> void:
	var target := feet if _said_hello else _hale.position
	var destination := _hale.position
	if _elapsed >= _hale_depart_at:
		destination = HALE_CHECKPOINT
	if _elapsed >= _reunited_at + COMMAND_LEAD_IN:
		destination = HALE_EXIT
	_hale_walking = _hale.position.distance_to(destination) > 0.035
	if _hale_walking:
		target = destination
	var direction := target - _hale.position
	if direction.length_squared() > 0.0005:
		_hale.rotation.y = lerp_angle(_hale.rotation.y, atan2(direction.x, direction.z), minf(1.0, dt * 6.5))
	if _hale_walking:
		_hale.position = _hale.position.move_toward(destination, dt * 1.55)
	if _plate_verified and is_inf(_reunited_at) and _hale.position.distance_to(HALE_CHECKPOINT) <= 0.06 and feet.distance_to(HALE_CHECKPOINT) < 2.6:
		_reunited_at = _elapsed
		story.fire("event", "opening_hale_at_plate")
		unlocked_flags["hall_available"] = true
	if _hale_anim != null:
		_hale_anim.drive_locomotion(1.55 if _hale_walking else 0.0, dt)

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if not _woke or _leaving or _reading != null:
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
	elif action_id == "verify_plate" and not _plate_verified and not _hale_task.is_empty() and player.position.distance_to(Vector3(PLATE.x, 0, PLATE.z)) < 2.2:
		_plate_verified = true
		interactable_nodes["gallery_plate"].enabled = false
		story.fire("interact", "opening_gallery_plate")
		if _hale_task == "hold":
			_hale_depart_at = _elapsed + COMMAND_LEAD_IN
	elif action_id == "enter_hall" and unlocked_flags.get("hall_available", false):
		_leaving = true
		player.controls = false
		enter_hall.emit({"letter_held": true, "watch_held": true, "lamp_held": true, "hale_met": true,
			"rules_read": _read_reverse_seen, "clock_minutes": story.state.clock_minutes})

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
		"lamp": player.hold_lantern(prop)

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
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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

func mcp_observe() -> Dictionary:
	return {"phase": "wake_room", "stage": "night_gallery" if player.position.z < -4.95 else (
		"stationery_passage" if player.position.z < -0.65 else "rest_room"),
		"player_observation": player.snapshot().merged({"yaw": player.yaw, "pitch": player.pitch}), "held": {"letter": story.get_var("opening.letter_held"),
		"watch": story.get_var("watch.held"), "lantern": story.get_var("lamp.held")},
		"door_open": _door.is_open, "door_locked": _door_locked,
		"reading_note": _reading != null, "note_ready": _reading != null and _read_t >= 1.0 and not _returning_note,
		"note_side": "reverse" if _read_reverse else "front",
		"hale_visible": _said_hello, "hale_met": story.get_var("hale.met"), "hale_task": _hale_task,
		"plate_verified": _plate_verified, "hall_available": unlocked_flags.get("hall_available", false),
		"interaction": dual_ui.get_state_snapshot(), "story_cues": story.state.fired.keys()}
