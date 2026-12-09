extends AcademyLevelBase
class_name Room302OpeningLevel
## Opening, room 302 (levels/sandbox/test_room302_opening/test_room302_opening.tscn).
##   1 film   2D painterly animation (Room302OpeningFilm): rainy/snowy night arrival at the hotel,
##            signing the register, front desk hands over a slip; he tears half off to light his
##            cigarette.
##   2 enter  real time: the door of 302 opens, the detective walks exhaustedly into the room,
##            slumps onto the bed, switches the bedside lamp off and closes his eyes.
##   3 night  eyes shut: the building is heard and felt rebuilding itself around the room.
##            Sleeping is the ritual of the room's quantum state (rule S-02): Room302/Layout, a
##            one-shot lock held in its night shape, collapses into the morning — for good.
##   4 awake  morning: eyes open on a room of another shape with no door, a column standing in it.
##            Walk the room round once — round the column, over its branch cut (rule S-06, spin ½) —
##            and the room is on its other leaf: the clock has jumped six hours and where the north
##            wall was plain plaster there is a vent with the daylight behind it. The detective
##            notices it; round again (720°) and it is plaster again. Climb up via the chest to
##            investigate — the end of the opening.
## Room302/Shared (bed, cabinet, lamp) stays through both shapes. Eyes and lamp: gameplay/observation;
## the rules are woken by the scene's tags (framework/rules), not by this script.
## Spec: docs/design/world-rules-quantum-spin.md §5, docs/design/observation-hold.md §8.

const Film := preload("res://levels/sandbox/test_room302_opening/Room302OpeningFilm.gd")
const Sound := preload("res://gameplay/observation/ObservationSound.gd")
const FADE_SECONDS := 0.8
const LAYOUT_ID := "room302_layout"
## The night: [seconds after the eyes close, sound, where (world)]. The room changes at REBUILD_SWAP.
const REBUILD := [
	[0.6, "creak", Vector3(-1.6, 2.2, 2.5)],
	[1.8, "thud", Vector3(2.0, 3.6, -1.2)],
	[2.6, "creak", Vector3(6.0, 1.2, 5.2)],
	[3.4, "chain", Vector3(0.9, 0.2, 0.3)],
	[4.4, "thud", Vector3(1.0, 0.4, 7.6)],
	[5.3, "creak", Vector3(4.8, 3.4, 1.0)],
	[6.4, "thud", Vector3(-0.8, 1.0, 6.0)],
]
const REBUILD_SWAP := 4.0
const REBUILD_END := 7.6

signal story_beat(beat: String)

var root: Node3D
var player: ShoulderPlayer3D
var director: ObservationDirector
## The two resident rules (S-02 quantum, S-06 spin), once awake.
var quantum
var spin
var layout: ObservedSector3D
var vent_sheet: FactSwitch3D
## film → enter → sleep → night → morning → awake → noticing → vent_noticed → vent
var phase := "film"
var beats: Array[String] = []
## The sequences run this many seconds per authored second (tests speed it up).
var pace := 1.0:
	set(v):
		pace = v
		if is_instance_valid(_film):
			_film.pace = v

var _film: Film
var _fade: ColorRect
var _end_label: Label
var _enter_cam: Camera3D
var _sleep_cam: Camera3D
var _sleep_cam_rest: Transform3D
var _vent_cam_rest: Transform3D
var _night: Node3D
var _morning: Node3D
var _grille: Node3D
var _voice: AudioStreamPlayer
var _step_sfx: AudioStreamPlayer
var _vent_air: AudioStreamPlayer3D
var _cinema: Control

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "room302_opening",
		"title": "Room 302",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false, "allow_lamp": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_film", "how": "自动", "source_id": "opening_film", "condition": "开局", "effect": "平面动画：风雪中进酒店、登记、拿到纸条、撕一半点烟", "dialogue_id": ""},
			{"id": "trg_enter", "how": "自动", "source_id": "room302_door", "condition": "动画结束", "effect": "进 302，躺到床上，关灯，闭眼", "dialogue_id": "dlg_bed"},
			{"id": "trg_rebuild", "how": "自动", "source_id": "room302_layout", "condition": "闭眼入睡（房型这一量子态的仪式）", "effect": "外面传来结构重构的声音；房型一次性坍缩为早晨的形状并永久定形，门消失", "dialogue_id": ""},
			{"id": "trg_wake", "how": "自动", "source_id": "room302", "condition": "重构结束", "effect": "早晨睁眼，看向原来门的位置", "dialogue_id": "dlg_wake"},
			{"id": "trg_leaf", "how": "绕房间走一圈", "source_id": "cut_room302", "condition": "绕过房中的柱子，穿过柱南的割面", "effect": "房间换到另一叶：床头钟跳六小时、晨光转冷、北墙顶上出现通风口；再绕一圈又变回墙", "dialogue_id": "dlg_draft"},
			{"id": "trg_vent", "how": "看见通风口", "source_id": "vent", "condition": "通风口第一次出现", "effect": "注意到通风口，决定上去看看", "dialogue_id": "dlg_vent"},
			{"id": "trg_vent_gone", "how": "再绕一圈", "source_id": "vent", "condition": "已注意到通风口", "effect": "通风口又成了墙；再绕一圈它会回来", "dialogue_id": "dlg_vent_gone"},
			{"id": "trg_climb", "how": "E 爬上通风口", "source_id": "vent", "condition": "已注意到通风口，且它此刻在墙上", "effect": "开局结束", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_bed", "speaker": "", "text_zh": "鞋都懒得脱。", "text_en": "Can't be bothered with the shoes."},
			{"id": "dlg_wake", "speaker": "", "text_zh": "……这不是我睡下的那间屋。", "text_en": "...This isn't the room I fell asleep in."},
			{"id": "dlg_no_door", "speaker": "", "text_zh": "门呢？", "text_en": "Where's the door?"},
			{"id": "dlg_draft", "speaker": "", "text_zh": "有风。从上面来的。", "text_en": "A draught. From up there."},
			{"id": "dlg_vent", "speaker": "", "text_zh": "通风口……够大，人钻得进去。", "text_en": "The vent... it's big enough to crawl into."},
			{"id": "dlg_go_up", "speaker": "", "text_zh": "上去看看。", "text_en": "Let's have a look up there."},
			{"id": "dlg_vent_gone", "speaker": "", "text_zh": "……刚才还在的。", "text_en": "...It was there a moment ago."},
		],
	}

# ── setup ────────────────────────────────────────────────────────────────────

func _on_level_ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root = content_root() as Node3D
	runtime.interactions.add_scan_root(root)
	player = root.get_node("Player") as ShoulderPlayer3D
	_enter_cam = root.get_node("Room302/EnterCam") as Camera3D
	_sleep_cam = root.get_node("Room302/SleepCam") as Camera3D
	_sleep_cam_rest = _sleep_cam.global_transform
	# The room's two shapes: only the one it is now is in the tree.
	layout = root.get_node("Room302/Layout") as ObservedSector3D
	_night = layout.variant_nodes()[layout.variant_index("Night")]
	_morning = layout.variant_nodes()[layout.variant_index("Morning")]
	vent_sheet = _morning.get_node("VentSheet") as FactSwitch3D
	_grille = vent_sheet.variant_nodes()[vent_sheet.variant_names.find("Vent")].get_node("Grille") as Node3D
	var vent_cam := _morning.get_node("VentCam") as Camera3D
	# Out of the tree for now: its rest pose through the layout (the shapes sit at its origin).
	_vent_cam_rest = layout.global_transform * _morning.transform * vent_cam.transform
	# Godot keeps a camera's "current" through leaving the tree; the morning's VentCam (the scene's
	# first camera) would take the shot back the moment the morning shape comes in.
	vent_cam.current = false
	# Dual-backend 2-tone cel shader + outline on the stylized protagonist & environment.
	var env_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node != null and env_node.environment != null:
		DualRenderAdapter.configure_environment(env_node.environment, "night")
		env_node.environment.ambient_light_color = Color("2a374c")
		env_node.environment.ambient_light_energy = 0.40 if DualRenderAdapter.is_forward_plus() else 0.48
		if not DualRenderAdapter.is_forward_plus():
			env_node.environment.adjustment_contrast = 1.06
			env_node.environment.adjustment_brightness = 1.00
	_apply_room302_furniture_palette(false)
	DualRenderAdapter.apply_cel_actor(player.visual)
	_cinema = DualRenderAdapter.attach_cinema_overlay(ui_layer)
	if _cinema != null:
		_cinema.set_vignette(0.32, 0.48)
		_cinema.set_letterbox(0.0)
	# Cozy interior over-the-shoulder feel tuning for the compact hotel room.
	player.pivot_height_override = 1.50
	player.arm_length_override = 1.18
	player.shoulder_x_override = 0.30
	player.ots_fov_override = 64.0
	player.use_look_smoothing = true
	player.controls = false
	player.visible = false
	if not player.footstep.is_connected(_on_player_footstep):
		player.footstep.connect(_on_player_footstep)
	_enter_cam.make_current()
	_voice = AudioStreamPlayer.new()
	_voice.name = "StoryVoice"
	add_child(_voice)
	_step_sfx = AudioStreamPlayer.new()
	_step_sfx.name = "FootstepSfx"
	add_child(_step_sfx)
	_vent_air = AudioStreamPlayer3D.new()
	_vent_air.name = "VentAir"
	_vent_air.stream = Sound.wind_loop()
	_vent_air.volume_db = -14.0
	_grille.add_child(_vent_air)
	_fade = ColorRect.new()
	_fade.name = "StoryFade"
	_fade.color = Color.BLACK
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.modulate.a = 1.0
	ui_layer.add_child(_fade)
	_film = Film.new()
	_film.name = "OpeningFilm"
	_film.pace = pace
	_film.sound_allowed = func(): return director == null or director.sounds
	_film.beat.connect(_beat)
	ui_layer.add_child(_film)
	_end_label = Label.new()
	_end_label.name = "EndCard"
	_end_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_end_label.add_theme_font_size_override("font_size", 28)
	_end_label.add_theme_color_override("font_color", Color("c9bfa8"))
	_end_label.text = R18n.pick("未完待续", "To be continued")
	_end_label.visible = false
	ui_layer.add_child(_end_label)

## The rules woke on the scene's tags: the quantum rule bound the room's director (eyes, lamp,
## the layout), the spin rule took the morning column's cut. Now the opening can run.
func _on_world_rules_attached() -> void:
	quantum = world_rules.system("S-02")
	spin = world_rules.system("S-06")
	if quantum == null or spin == null:
		push_error("room 302: the resident rules did not wake (S-02 %s, S-06 %s)" % [quantum != null, spin != null])
		return
	# The story's cameras are the eyes until the player has them.
	world_rules.eye_provider = _eye
	director = quantum.director
	director.allow_close_eyes = false
	director.lamp_switched.connect(func(_l): runtime.refresh_interactions())
	vent_sheet.switched.connect(_on_vent_switched)
	_sync_flags()
	_run_opening()

func _eye() -> Transform3D:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null and cam != player.camera:
		return cam.global_transform
	return player.camera.global_transform if is_instance_valid(player) else Transform3D.IDENTITY

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_level_player() -> Node3D:
	return player

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func _runtime_view() -> Dictionary:
	var v := super._runtime_view()
	v["can_show"] = phase == "awake" or phase == "vent_noticed"
	return v

func _on_player_footstep(_side: int, speed: float) -> void:
	if speed < 0.2 or (director != null and not director.sounds):
		return
	_step_sfx.stream = Sound.thud()
	_step_sfx.pitch_scale = randf_range(1.45, 1.75)
	_step_sfx.volume_db = lerpf(-26.0, -18.0, clampf(speed / 2.2, 0.0, 1.0))
	_step_sfx.play()

func _actor_anim() -> CharacterAnimator:
	if not is_instance_valid(player) or not is_instance_valid(player.visual):
		return null
	return player.visual.get_meta("character_animator", null) as CharacterAnimator


static func _room_mat(hex: String, roughness := 0.82, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = roughness
	m.metallic = metallic
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	return m

## Room 302 instance-only furniture & bedding palette override (leaves AcademyFurnitureCatalog untouched).
func _apply_room302_furniture_palette(is_morning: bool) -> void:
	var blanket_mat := _room_mat("8a939e" if is_morning else "7c766e", 0.92, 0.0)
	var fold_mat := _room_mat("7a838e" if is_morning else "6d6760", 0.92, 0.0)
	var linen_mat := _room_mat("c6cdd4" if is_morning else "bfb8ad", 0.92, 0.0)
	var walnut_mat := _room_mat("3a2c24", 0.78, 0.0)
	var walnut_inset := _room_mat("33261f", 0.80, 0.0)
	var wash_wood := _room_mat("302a27", 0.78, 0.0)
	var wash_inset := _room_mat("292421", 0.80, 0.0)
	var basin_mat := _room_mat("9ba2aa", 0.62, 0.0)
	var iron_mat := _room_mat("2a2e34", 0.72, 0.18)
	var brass_mat := _room_mat("846e48", 0.55, 0.25)

	var shared := root.get_node("Room302/Shared")
	var targets := [
		[shared.get_node_or_null("Bed"), "bed"],
		[shared.get_node_or_null("BedsideCabinet"), "wood"],
		[_night.get_node_or_null("Chest") if is_instance_valid(_night) else null, "chest"],
		[_night.get_node_or_null("Washstand") if is_instance_valid(_night) else null, "washstand"],
		[_morning.get_node_or_null("Chest"), "chest"],
		[_morning.get_node_or_null("Washstand"), "washstand"],
	]
	for entry in targets:
		var node: Node = entry[0]
		if node == null:
			continue
		var kind := str(entry[1])
		for child in node.find_children("*", "MeshInstance3D", true, false):
			var mi := child as MeshInstance3D
			if mi == null:
				continue
			var n := str(mi.name)
			match kind:
				"bed":
					if "Blanket" in n:
						mi.material_override = blanket_mat
					elif "Fold" in n:
						mi.material_override = fold_mat
					elif "Pillow" in n or "Mattress" in n:
						mi.material_override = linen_mat
					elif "Inset" in n:
						mi.material_override = walnut_inset
					else:
						mi.material_override = walnut_mat
				"wood":
					if "Handle" in n:
						mi.material_override = brass_mat
					elif "Inset" in n:
						mi.material_override = walnut_inset
					else:
						mi.material_override = walnut_mat
				"chest":
					if "Band" in n:
						mi.material_override = iron_mat
					elif "Lock" in n:
						mi.material_override = brass_mat
					else:
						mi.material_override = walnut_mat
				"washstand":
					if "Rim" in n or "Bottom" in n:
						mi.material_override = basin_mat
					elif "Tap" in n or "Handle" in n:
						mi.material_override = brass_mat
					elif "Drain" in n:
						mi.material_override = iron_mat
					elif "Inset" in n:
						mi.material_override = wash_inset
					else:
						mi.material_override = wash_wood

# ── actions ──────────────────────────────────────────────────────────────────

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	match action_id:
		"climb_vent":
			climb_vent()
			return
	if ctx.get("handled_by_rules", false) or (director != null and director.handle_action(action_id)):
		_sync_flags()

func _sync_flags() -> void:
	unlocked_flags["vent_noticed"] = phase == "vent_noticed"
	runtime.refresh_interactions()

# ── the opening ──────────────────────────────────────────────────────────────

func _run_opening() -> void:
	await get_tree().process_frame
	await _film.play()
	_film.visible = false
	await enter_room()

## Act 2: the door of 302 opens; the detective walks exhaustedly into the room,
## slumps onto the bed, switches off the bedside lamp and closes his eyes.
func enter_room() -> void:
	phase = "enter"
	var anim := _actor_anim()
	# Stage the detective in the corridor just outside door 302, facing the door (+Z).
	player.set_physics_process(false)
	player.spawn_at(Vector3(0.92, 0.0, -0.72), PI)
	player.visible = true
	if anim != null:
		anim.drive_locomotion(0.0, 0.016)
		anim.set_expression(&"sad", 0.55, 0.0)
		anim.set_look_target(Vector3(0.90, 1.35, 0.05))

	# Clean corridor over-the-shoulder angle with zero wall-edge clipping, showing door 302.
	_enter_cam.fov = 56.0
	_enter_cam.global_transform = _look_xf(Vector3(1.16, 1.50, -1.85), Vector3(0.90, 1.32, 0.15))
	if _cinema != null:
		_cinema.set_letterbox(0.065)
	_enter_cam.make_current()
	_beat("enter")
	await _fade_to(0.0)

	# Reach for the handle and push the heavy wooden door open.
	var hinge := _night.get_node("Door/Hinge") as Node3D
	_play(Sound.latch(), -8.0)
	if anim != null:
		anim.play_gesture(&"interact", 0.9 * pace, 0.95)
	var door_tw := create_tween().set_parallel(true)
	door_tw.tween_property(hinge, "rotation:y", deg_to_rad(-80.0), 1.15 * pace)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var cam_door_xf := _look_xf(Vector3(1.12, 1.48, -1.25), Vector3(1.30, 1.24, 1.45))
	door_tw.tween_property(_enter_cam, "global_transform", cam_door_xf, 1.15 * pace)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await door_tw.finished
	_beat("door_open")

	# Tired walk through the doorway into the dim room, clearing the foot chest on the north side.
	var leg1_cam0 := _enter_cam.global_transform
	var leg1_cam1 := _look_xf(Vector3(1.02, 1.48, 0.55), Vector3(2.35, 1.12, 2.35))
	await _walk_actor_with_cam(
		Vector3(0.92, 0.0, -0.72),
		Vector3(1.12, 0.0, 1.28),
		Vector3(2.65, 1.05, 2.45),
		_enter_cam, leg1_cam0, leg1_cam1,
		2.0, 0.92
	)

	var leg2_cam0 := _enter_cam.global_transform
	var leg2_cam1 := _look_xf(Vector3(1.42, 1.44, 1.38), Vector3(3.25, 0.92, 2.68))
	await _walk_actor_with_cam(
		Vector3(1.12, 0.0, 1.28),
		Vector3(2.58, 0.0, 1.88),
		Vector3(3.55, 0.78, 2.85),
		_enter_cam, leg2_cam0, leg2_cam1,
		1.85, 0.85
	)

	# Pause beside the bed, turn toward the pillow, then collapse into first-person pillow POV.
	await _turn_actor(Vector3(3.55, 0.55, 2.85), 0.35)
	if anim != null:
		anim.clear_look_target()
		anim.drive_locomotion(0.0, 0.016)
	var mid_drop := _look_xf(Vector3(3.32, 1.12, 2.52), Vector3(4.05, 0.86, 2.02))
	await _glide_cam(_enter_cam, mid_drop, 0.65, 0.008)
	player.visible = false
	await _glide_cam(_enter_cam, _sleep_cam_rest, 0.78, 0.012)
	_sleep_cam.global_transform = _sleep_cam_rest
	_sleep_cam.fov = 60.0
	_sleep_cam.make_current()
	phase = "sleep"
	_beat("on_bed")
	play_dialogue("dlg_bed")
	await _wait(1.85)

	# Glance slightly toward the bedside lamp and click it off.
	var lamp_glance := _look_xf(_sleep_cam_rest.origin + Vector3(0.02, 0.03, -0.02), Vector3(4.05, 0.88, 1.95))
	lamp_glance.basis = lamp_glance.basis.rotated(lamp_glance.basis.z, deg_to_rad(-10.0))
	await _glide_cam(_sleep_cam, lamp_glance, 0.45, 0.004)
	_play(Sound.lamp_click(), -7.0)
	director.switch_lamp("bedside_lamp")
	_beat("lamp_off")
	await _glide_cam(_sleep_cam, _sleep_cam_rest, 0.55, 0.004)
	await _wait(1.0)

	# Heavy eyelids close.
	director.force_eyes(true)
	while not director.eyes_closed:
		await get_tree().physics_frame
	_beat("eyes_closed")
	await night()

## Act 3: eyes shut, the building is heard and felt rebuilding itself; the room takes its morning shape.
func night() -> void:
	phase = "night"
	_beat("rebuild")
	var t := 0.0
	var swapped := false
	for cue in REBUILD:
		var at := float(cue[0])
		if not swapped and at >= REBUILD_SWAP:
			await _wait(REBUILD_SWAP - t)
			t = REBUILD_SWAP
			_change_room()
			swapped = true
		await _wait(at - t)
		t = at
		var kind := str(cue[1])
		director.play_at(_rebuild_sound(kind), cue[2], -4.0)
		_tremor_cam(_sleep_cam, _sleep_cam_rest, 0.022 if kind != "creak" else 0.010, 0.45)
	await _wait(REBUILD_END - t)
	director.play_at(Sound.latch(), _sleep_cam.global_position + Vector3(0, 0.5, -1.5), -6.0)
	_beat("rebuilt")
	await _wait(1.8)
	await wake()

func _rebuild_sound(kind: String) -> AudioStream:
	match kind:
		"thud": return Sound.thud()
		"chain": return Sound.chain_drop()
	return Sound.creak()

## The ritual: the room's quantum state collapses into its morning shape (another shape, no door)
## and stays so. The night shape leaves the tree; the morning's column and cut come in with it.
func _change_room() -> void:
	director.collapse(LAYOUT_ID)
	var env := (get_node_or_null("WorldEnvironment") as WorldEnvironment)
	if env != null and env.environment != null:
		DualRenderAdapter.configure_environment(env.environment, "daylight")
		env.environment.ambient_light_color = Color("5a6d85")
		env.environment.ambient_light_energy = 0.48 if DualRenderAdapter.is_forward_plus() else 0.55
		env.environment.background_color = Color("1a2230")
		if not DualRenderAdapter.is_forward_plus():
			env.environment.adjustment_contrast = 1.06
			env.environment.adjustment_brightness = 1.00
	_apply_room302_furniture_palette(true)
	_beat("room_changed")

## Act 4: eyes open on a morning room of another shape; where the door was is solid wall.
func wake() -> void:
	phase = "morning"
	_beat("morning")
	_sleep_cam.global_transform = _sleep_cam_rest
	director.force_eyes(false)
	await _wait(0.95)
	play_dialogue("dlg_wake")

	# Two-beat human wake-up: first sit up & scan the altered slanted west wall + sunlit floor,
	# then whip-focus to the blank north wall where Door 302 vanished.
	var sit_up := _look_xf(Vector3(3.68, 1.22, 2.75), Vector3(1.35, 1.35, 4.65))
	await _glide_cam(_sleep_cam, sit_up, 1.15, 0.008)
	var wake_look := (_morning.get_node("WakeLook") as Node3D).global_transform
	await _glide_cam(_sleep_cam, wake_look, 1.35, 0.007)
	_beat("door_gone")
	play_dialogue("dlg_no_door")
	await _wait(1.85)

	# Prepare the player at WakeSpot facing the vanished door, then smoothly blend camera into gameplay.
	var spot := root.get_node("Room302/Shared/WakeSpot") as Node3D
	var door_ghost := Vector3(0.9, 1.1, 1.0)
	var wake_yaw := _yaw_toward(spot.global_position, door_ghost)
	player.set_physics_process(true)
	player.spawn_at(spot.global_position, wake_yaw)
	player.pitch = deg_to_rad(-4.0)
	player.visible = true
	var anim := _actor_anim()
	if anim != null:
		anim.clear_pose()
		anim.clear_look_target()
		anim.set_expression(&"focused", 0.5, 0.25)
	await get_tree().physics_frame
	var target_cam_xf := player.camera.global_transform
	await _glide_cam(_sleep_cam, target_cam_xf, 0.65, 0.0)
	player.camera.make_current()
	director.force_eyes(null)
	if _cinema != null:
		_cinema.hide_letterbox(0.45 * pace)
	player.controls = true
	phase = "awake"
	_sync_flags()
	_beat("awake")
	runtime.toast(R18n.pick("四处看看", "Look around"), 4.0)

## The vent shows (leaf 1) or is plaster again (leaf 0) — the spin rule turned the room, the sheet
## swapped where he could not see it.
func _on_vent_switched(_from: int, to: int) -> void:
	_sync_flags()
	if to == 1:
		_beat("vent_shown")
		if phase == "awake":
			notice_vent()
		elif phase == "vent_noticed" and director.sounds:
			_vent_air.play()
	else:
		_beat("vent_hidden")
		if phase == "vent_noticed":
			play_dialogue("dlg_vent_gone")

func vent_open() -> bool:
	return is_instance_valid(vent_sheet) and vent_sheet.current_name() == "Vent"

## Round the room once (the other leaf): a draught from the vent; detective reacts and looks up at it.
func notice_vent() -> void:
	phase = "noticing"
	player.controls = false
	player.set_physics_process(false)
	var vent := _grille
	var cam := _morning.get_node("VentCam") as Camera3D
	cam.global_transform = player.camera.global_transform
	cam.fov = 58.0
	if _cinema != null:
		_cinema.show_letterbox(0.065, 0.4 * pace)
	cam.make_current()
	director.play_at(Sound.creak(), vent.global_position, -6.0)
	if director.sounds:
		_vent_air.play()
	_beat("vent_noticed")

	# Keep the detective visible: turn toward the vent, tilt head up, hold attentive pose.
	var anim := _actor_anim()
	if anim != null:
		anim.drive_locomotion(0.0, 0.016)
		anim.set_look_target(vent.global_position)
		anim.set_pose(&"listen", 0.85)
	_turn_actor(vent.global_position, 0.55)

	# Beat 1: low-angle over-the-shoulder reaction shot framing the detective looking up at the vent.
	var to_vent_flat := Vector3(vent.global_position.x - player.global_position.x, 0.0, vent.global_position.z - player.global_position.z)
	if to_vent_flat.length_squared() < 0.01:
		to_vent_flat = Vector3.FORWARD
	var fwd_v := to_vent_flat.normalized()
	var right_v := fwd_v.cross(Vector3.UP).normalized()
	var react_pos := player.global_position - fwd_v * 1.15 + right_v * 0.42 + Vector3(0, 1.28, 0)
	react_pos.x = clampf(react_pos.x, 0.65, 4.15)
	react_pos.z = clampf(react_pos.z, 1.55, 6.25)
	var react_xf := _look_xf(react_pos, vent.global_position.lerp(player.global_position + Vector3(0, 1.65, 0), 0.35))
	play_dialogue("dlg_draft")
	await _glide_cam(cam, react_xf, 0.95, 0.005)
	await _wait(1.05)

	# Beat 2: crane up and push in on the high vent grille & chest beneath it.
	play_dialogue("dlg_vent")
	await _glide_cam(cam, _vent_cam_rest, 1.15, 0.006)
	var push_in := _look_xf(_vent_cam_rest.origin.lerp(vent.global_position, 0.24), vent.global_position)
	await _glide_cam(cam, push_in, 1.25, 0.005)
	play_dialogue("dlg_go_up")
	await _wait(1.25)

	# Orient player look gently toward the vent before returning control, and blend camera back seamlessly.
	if anim != null:
		anim.clear_pose()
		anim.clear_look_target()
	var to_vent := vent.global_position - (player.global_position + Vector3(0, 1.50, 0))
	player.yaw = _yaw_toward(player.global_position, vent.global_position)
	player.body_yaw = player.yaw
	player.facing.rotation.y = player.body_yaw
	player.pitch = clampf(atan2(to_vent.y, Vector2(to_vent.x, to_vent.z).length()), deg_to_rad(-20.0), deg_to_rad(32.0))
	player.set_physics_process(true)
	await get_tree().physics_frame
	await _glide_cam(cam, player.camera.global_transform, 0.6, 0.0)
	player.camera.make_current()
	if _cinema != null:
		_cinema.hide_letterbox(0.4 * pace)
	player.controls = true
	phase = "vent_noticed"
	_sync_flags()
	runtime.toast(R18n.pick("E 爬上通风口", "E: climb into the vent"), 5.0)

## Climb up via the chest beneath the vent to inspect the duct.
func climb_vent() -> void:
	if phase != "vent_noticed" or not vent_open():
		return
	phase = "vent"
	_sync_flags()
	player.controls = false
	player.set_physics_process(false)
	var vent := _grille
	var cam := _morning.get_node("VentCam") as Camera3D
	cam.global_transform = player.camera.global_transform
	cam.fov = 58.0
	if _cinema != null:
		_cinema.show_letterbox(0.065, 0.35 * pace)
	cam.make_current()
	_beat("climb")

	# Detective walks briskly up to the chest under the vent while camera tracks from a low angle.
	var approach_pos := Vector3(vent.global_position.x, 0.0, 2.02)
	var track_cam := _look_xf(Vector3(2.15, 1.38, 2.95), vent.global_position + Vector3(0, -0.45, 0.1))
	var dist := Vector2(player.global_position.x - approach_pos.x, player.global_position.z - approach_pos.z).length()
	if dist > 0.25:
		var walk_dur := clampf(dist / 1.25, 0.55, 1.75)
		await _walk_actor_with_cam(
			player.global_position, approach_pos, vent.global_position,
			cam, cam.global_transform, track_cam,
			walk_dur, 1.15
		)
	else:
		await _glide_cam(cam, track_cam, 0.45, 0.004)

	await _turn_actor(vent.global_position, 0.3)
	var anim := _actor_anim()
	if anim != null:
		anim.set_look_target(vent.global_position)
		anim.play_gesture(&"interact", 0.8 * pace, 1.1)

	# Step up onto the wooden chest beneath the vent.
	_play(Sound.thud(), -10.0)
	var on_chest := Vector3(vent.global_position.x, 0.54, 1.54)
	var chest_cam := _look_xf(Vector3(1.88, 1.72, 2.38), vent.global_position)
	var step_tw := create_tween().set_parallel(true)
	step_tw.tween_property(player, "global_position", on_chest, 0.62 * pace)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	step_tw.tween_property(cam, "global_transform", chest_cam, 0.65 * pace)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await step_tw.finished

	# Pry open the slats and pull up into the dark duct.
	director.play_at(Sound.creak(), vent.global_position, -5.0)
	var mouth_xf := _look_xf(Vector3(vent.global_position.x, vent.global_position.y - 0.08, vent.global_position.z + 0.55), vent.global_position + Vector3(0, 0, -2.0))
	await _glide_cam(cam, mouth_xf, 0.72, 0.012)
	player.visible = false
	await _glide_cam(cam, (_morning.get_node("VentInside") as Node3D).global_transform, 1.15, 0.018)
	await _fade_to(1.0)
	_vent_air.stop()
	_end_label.visible = true
	_beat("opening_end")

# ── choreography & camera helpers ────────────────────────────────────────────

static func _look_xf(from: Vector3, at: Vector3) -> Transform3D:
	var dir := at - from
	if dir.length_squared() < 0.0001:
		dir = Vector3.FORWARD
	return Transform3D(Basis.looking_at(dir, Vector3.UP), from)

static func _yaw_toward(from: Vector3, to: Vector3) -> float:
	var d := Vector2(to.x - from.x, to.z - from.z)
	if d.length_squared() < 0.0001:
		return 0.0
	return atan2(-d.x, -d.y)

func _turn_actor(target_world: Vector3, seconds: float) -> void:
	if not is_instance_valid(player):
		return
	var dur := maxf(seconds * pace, 0.02)
	var from_yaw := player.facing.rotation.y
	var to_yaw := _yaw_toward(player.global_position, target_world)
	var diff := wrapf(to_yaw - from_yaw, -PI, PI)
	var elapsed := 0.0
	while elapsed < dur:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		elapsed = minf(elapsed + dt, dur)
		var u := _ease_in_out(elapsed / dur)
		player.body_yaw = wrapf(from_yaw + diff * u, -PI, PI)
		player.facing.rotation.y = player.body_yaw
	player.yaw = player.body_yaw

func _walk_actor_with_cam(
	from_pos: Vector3,
	to_pos: Vector3,
	look_target: Vector3,
	cam: Camera3D,
	cam_from: Transform3D,
	cam_to: Transform3D,
	seconds: float,
	anim_speed: float
) -> void:
	var anim := _actor_anim()
	var dur := maxf(seconds * pace, 0.03)
	var start_yaw := player.facing.rotation.y
	var walk_yaw := _yaw_toward(from_pos, to_pos)
	var yaw_diff := wrapf(walk_yaw - start_yaw, -PI, PI)
	var elapsed := 0.0
	var step_accum := 0.0
	if anim != null:
		anim.set_look_target(look_target)
	while elapsed < dur:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		elapsed = minf(elapsed + dt, dur)
		var u := elapsed / dur
		var ease_u := _ease_in_out(u)
		player.global_position = from_pos.lerp(to_pos, ease_u)
		var turn_u := clampf(u / 0.25, 0.0, 1.0)
		player.body_yaw = wrapf(start_yaw + yaw_diff * _ease_in_out(turn_u), -PI, PI)
		player.facing.rotation.y = player.body_yaw
		var spd_env := sin(clampf(u, 0.0, 1.0) * PI)
		var cur_spd := anim_speed * clampf(0.45 + 0.75 * spd_env, 0.2, 1.2)
		if anim != null:
			anim.drive_locomotion(cur_spd, maxf(dt, 0.008))
		step_accum += dt * maxf(cur_spd, 0.4) / maxf(pace, 0.05)
		if pace >= 0.4 and step_accum >= 0.62:
			step_accum = 0.0
			_on_player_footstep(0, cur_spd)
		# Smooth camera dolly with subtle organic handheld breathing sway.
		var cxf := cam_from.interpolate_with(cam_to, ease_u)
		var sway := Vector3(sin(elapsed * 2.3) * 0.012, cos(elapsed * 4.1) * 0.009, 0.0) * (1.0 - absf(2.0 * u - 1.0))
		cxf.origin += cxf.basis * sway
		cam.global_transform = cxf
	if anim != null:
		anim.drive_locomotion(0.0, 0.016)

func _glide_cam(cam: Camera3D, to_xf: Transform3D, seconds: float, sway_amp: float) -> void:
	var dur := maxf(seconds * pace, 0.02)
	var from_xf := cam.global_transform
	var elapsed := 0.0
	while elapsed < dur:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		elapsed = minf(elapsed + dt, dur)
		var u := elapsed / dur
		var ease_u := _ease_in_out(u)
		var xf := from_xf.interpolate_with(to_xf, ease_u)
		if sway_amp > 0.0:
			var env := sin(u * PI)
			xf.origin += xf.basis * Vector3(sin(elapsed * 3.1) * sway_amp, cos(elapsed * 5.2) * sway_amp * 0.7, 0.0) * env
		cam.global_transform = xf
	cam.global_transform = to_xf

func _tremor_cam(cam: Camera3D, rest_xf: Transform3D, amp: float, seconds: float) -> void:
	var dur := maxf(seconds * pace, 0.02)
	var tw := create_tween()
	var steps := 6
	for i in steps:
		var env := 1.0 - float(i) / float(steps)
		var off := Vector3(randf_range(-amp, amp), randf_range(-amp * 0.7, amp * 0.7), 0.0) * env
		var xf := rest_xf
		xf.origin += xf.basis * off
		tw.tween_property(cam, "global_transform", xf, dur / float(steps))
	tw.tween_property(cam, "global_transform", rest_xf, dur * 0.25)

static func _ease_in_out(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)

# ── helpers ──────────────────────────────────────────────────────────────────

func _beat(b: String) -> void:
	beats.append(b)
	story_beat.emit(b)

func _wait(seconds: float) -> void:
	if seconds <= 0.0:
		return
	await get_tree().create_timer(seconds * pace).timeout

func _fade_to(alpha: float) -> void:
	_fade.visible = true
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", alpha, FADE_SECONDS * pace)
	await tw.finished
	_fade.visible = alpha > 0.0

func _play(stream: AudioStream, volume_db: float) -> void:
	if director != null and not director.sounds:
		return
	_voice.stream = stream
	_voice.volume_db = volume_db
	_voice.play()
