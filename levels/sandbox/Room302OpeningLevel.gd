extends AcademyLevelBase
class_name Room302OpeningLevel
## Opening, room 302 (levels/sandbox/room302_opening.tscn).
##   1 film   flat animation (Room302OpeningFilm): through a blizzard to the hotel door, the
##            register, the slip from the front desk; he tears off half and lights his cigarette
##            with it.
##   2 enter  real time: the door of 302 opens, he goes in, drops onto the bed, switches the lamp
##            off and closes his eyes.
##   3 night  eyes shut: the building is heard rebuilding itself around the room. Sleeping is the
##            ritual of the room's quantum state (rule S-02): Room302/Layout, a one-shot lock held in
##            its night shape, collapses into the morning — for good.
##   4 awake  morning. The room has another shape and the door is gone; a column stands in it. Walk
##            the room round once — round the column, over its branch cut (rule S-06, spin ½) — and
##            the room is on its other leaf: the clock has jumped six hours, the light is colder, and
##            where the north wall was plain there is a vent. It is noticed; round again (720°) and it
##            is wall again. Climb up to have a look — the end of the opening.
## Room302/Shared (bed, cabinet, lamp) stays through both shapes. Eyes and lamp: gameplay/observation;
## the rules are woken by the scene's tags (framework/rules), not by this script.
## Spec: docs/design/world-rules-quantum-spin.md §5, docs/design/observation-hold.md §8.

const Film := preload("res://levels/sandbox/Room302OpeningFilm.gd")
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
var _night: Node3D
var _morning: Node3D
var _grille: Node3D
var _voice: AudioStreamPlayer
var _vent_air: AudioStreamPlayer3D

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
	# The room's two shapes: only the one it is now is in the tree.
	layout = root.get_node("Room302/Layout") as ObservedSector3D
	_night = layout.variant_nodes()[layout.variant_index("Night")]
	_morning = layout.variant_nodes()[layout.variant_index("Morning")]
	vent_sheet = _morning.get_node("VentSheet") as FactSwitch3D
	_grille = vent_sheet.variant_nodes()[vent_sheet.variant_names.find("Vent")].get_node("Grille") as Node3D
	# The first camera in the scene is the morning's VentCam; Godot keeps a camera's "current" through
	# leaving the tree, so it would take the shot back the moment the morning shape comes in.
	(_morning.get_node("VentCam") as Camera3D).current = false
	player.controls = false
	player.visible = false
	_enter_cam.make_current()
	_voice = AudioStreamPlayer.new()
	_voice.name = "StoryVoice"
	add_child(_voice)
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

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _runtime_view() -> Dictionary:
	var v := super._runtime_view()
	v["can_show"] = phase == "awake" or phase == "vent_noticed"
	return v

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

## Act 2: the door of 302 opens; in, to the bed, down; the lamp goes off; the eyes close.
func enter_room() -> void:
	phase = "enter"
	_beat("enter")
	var hinge := _night.get_node("Door/Hinge") as Node3D
	_enter_cam.make_current()
	await _fade_to(0.0)
	_play(Sound.latch(), -8.0)
	var tw := create_tween()
	tw.tween_property(hinge, "rotation:y", deg_to_rad(-80.0), 1.2 * pace).set_trans(Tween.TRANS_SINE)
	await tw.finished
	_beat("door_open")
	for mark in ["EnterPath/Inside", "EnterPath/Bedside"]:
		await _move_cam(_enter_cam, (_night.get_node(mark) as Node3D).global_transform, 1.9)
	# Down onto the bed: the shot ends where the sleep camera lies.
	await _move_cam(_enter_cam, _sleep_cam.global_transform, 1.4)
	_sleep_cam.make_current()
	phase = "sleep"
	_beat("on_bed")
	play_dialogue("dlg_bed")
	await _wait(2.0)
	director.switch_lamp("bedside_lamp")
	_beat("lamp_off")
	await _wait(1.6)
	director.force_eyes(true)
	while not director.eyes_closed:
		await get_tree().physics_frame
	_beat("eyes_closed")
	await night()

## Act 3: eyes shut, the building is heard rebuilding itself; the room takes its morning shape.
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
		director.play_at(_rebuild_sound(str(cue[1])), cue[2], -4.0)
	await _wait(REBUILD_END - t)
	director.play_at(Sound.latch(), _sleep_cam.global_position + Vector3(0, 0.5, -1.5), -6.0)
	_beat("rebuilt")
	await _wait(2.0)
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
		env.environment.ambient_light_color = Color("8f9bb0")
		env.environment.ambient_light_energy = 0.6
		env.environment.background_color = Color("9fb0c4")
	_beat("room_changed")

## Act 4: eyes open on a morning room of another shape; where the door was is wall.
func wake() -> void:
	phase = "morning"
	_beat("morning")
	director.force_eyes(false)
	await _wait(1.0)
	play_dialogue("dlg_wake")
	await _move_cam(_sleep_cam, (_morning.get_node("WakeLook") as Node3D).global_transform, 2.6)
	_beat("door_gone")
	play_dialogue("dlg_no_door")
	await _wait(2.0)
	var spot := root.get_node("Room302/Shared/WakeSpot") as Node3D
	player.spawn_at(spot.global_position, spot.global_rotation.y)
	player.visible = true
	player.camera.make_current()
	director.force_eyes(null)
	player.controls = true
	phase = "awake"
	_sync_flags()
	_beat("awake")
	runtime.toast(R18n.pick("四处看看", "Look around"), 4.0)

## The vent shows (leaf 1) or is wall again (leaf 0) — the spin rule turned the room, the sheet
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

## Round the room once: a draught from the vent; it looks big enough; he'll go up.
func notice_vent() -> void:
	phase = "noticing"
	player.controls = false
	director.play_at(Sound.creak(), _grille.global_position, -6.0)
	if director.sounds:
		_vent_air.play()
	var cam := _morning.get_node("VentCam") as Camera3D
	cam.make_current()
	player.visible = false
	_beat("vent_noticed")
	play_dialogue("dlg_draft")
	await _wait(2.4)
	play_dialogue("dlg_vent")
	await _wait(2.6)
	play_dialogue("dlg_go_up")
	await _wait(1.6)
	player.visible = true
	player.camera.make_current()
	player.controls = true
	phase = "vent_noticed"
	_sync_flags()
	runtime.toast(R18n.pick("E 爬上通风口", "E: climb into the vent"), 5.0)

func vent_open() -> bool:
	return is_instance_valid(vent_sheet) and vent_sheet.current_name() == "Vent"

func climb_vent() -> void:
	if phase != "vent_noticed" or not vent_open():
		return
	phase = "vent"
	_sync_flags()
	player.controls = false
	var cam := _morning.get_node("VentCam") as Camera3D
	cam.make_current()
	player.visible = false
	_beat("climb")
	await _move_cam(cam, (_morning.get_node("VentInside") as Node3D).global_transform, 2.2)
	await _fade_to(1.0)
	_vent_air.stop()
	_end_label.visible = true
	_beat("opening_end")

# ── helpers ──────────────────────────────────────────────────────────────────

func _beat(b: String) -> void:
	beats.append(b)
	story_beat.emit(b)

func _wait(seconds: float) -> void:
	if seconds <= 0.0:
		return
	await get_tree().create_timer(seconds * pace).timeout

func _move_cam(cam: Camera3D, to: Transform3D, seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(cam, "global_transform", to, seconds * pace).set_trans(Tween.TRANS_SINE)
	await tw.finished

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
