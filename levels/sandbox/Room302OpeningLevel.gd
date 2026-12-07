extends AcademyLevelBase
class_name Room302OpeningLevel
## Opening whitebox, room 302 (levels/sandbox/room302_opening.tscn). The first time the room
## rearranges itself, told with one certain change: lights out, eyes shut, the door is gone.
##   Act 1  lobby: the manager slides the key and the house rules across the counter; the guest
##          tears the slip down the middle and lights his cigarette with one half. The half he
##          keeps can be read (every rule lost its ending).
##   Act 2  room 302 (the walk up is skipped): he drops onto the bed and switches the bedside
##          lamp off; in the dark the shot rests on the lamp; the eyes close; the room is heard
##          moving — timber taking load, something heavy settling, a chain hitting the floor —
##          then one latch.
##   Act 3  awake: the door is a wall — the coat hook, the doormat and the fallen chain are
##          still there at its foot.
##   Act 4  try things (the lamp, the mirror over the dresser, the wedge in the window), lamp off
##          and eyes shut until the door comes back, pin it with the coin or the wedge, go out
##          into north_corridor.
## Mechanic: gameplay/observation (ObservationDirector); spec docs/design/observation-hold.md.

const Director := preload("res://gameplay/observation/ObservationDirector.gd")
const Sound := preload("res://gameplay/observation/ObservationSound.gd")
const FADE_SECONDS := 0.8

signal story_beat(beat: String)

var root: Node3D
var player: ShoulderPlayer3D
var director: ObservationDirector
## lobby → check_in → sleep → awake → out
var phase := "lobby"
var beats: Array[String] = []
## The sequences wait on this many seconds per authored second (tests speed it up).
var pace := 1.0

var _fade: ColorRect
var _slip_panel: PanelContainer
var _slip_label: Label
var _counter_cam: Camera3D
var _sleep_cam: Camera3D
var _voice: AudioStreamPlayer
var _wall_seen := false
var _door_back_said := false

const SLIP_ZH := "住 店 须 知\n\n一、醒着的时候，灯要一直\n二、灯照得到的东西不会变；照不\n三、屋里少了什么，就关灯，闭\n四、出门之前，在门槛下压一枚铜元或"
const SLIP_EN := "HOUSE RULES\n\n1. While you are awake, keep a lamp l\n2. What the light reaches stays as it is. What it d\n3. If something in the room is missing, put out the light and cl\n4. Before you go out, set a coin or a wedge under the thr"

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
			{"id": "trg_check_in", "how": "E 和前台说话", "source_id": "manager", "condition": "大厅，首次", "effect": "递钥匙与住店须知；撕一半点烟；跳到 302", "dialogue_id": "dlg_mgr_room"},
			{"id": "trg_sleep", "how": "自动", "source_id": "bed", "condition": "进入 302", "effect": "倒头就睡，关床头灯，镜头停在灯上，闭眼听声", "dialogue_id": "dlg_bed"},
			{"id": "trg_door_gone", "how": "睡着时无光、闭眼、门未钉", "source_id": "room302_door", "condition": "单一确定变化", "effect": "门变成墙，衣钩、门垫、门链留在墙脚", "dialogue_id": "dlg_wake"},
			{"id": "trg_wall_seen", "how": "醒来后看见墙", "source_id": "room302_door", "condition": "首次", "effect": "内心独白", "dialogue_id": "dlg_no_door"},
			{"id": "trg_door_back", "how": "关灯 + 闭眼（或背对足够久）", "source_id": "room302_door", "condition": "墙未被灯稳住", "effect": "门回来", "dialogue_id": "dlg_door_back"},
			{"id": "trg_exit", "how": "E 开门出去", "source_id": "room302_exit", "condition": "门槛压着铜元或木楔", "effect": "走进 north_corridor", "dialogue_id": "dlg_out"},
		],
		"dialogues": [
			{"id": "dlg_mgr_room", "speaker": "前台", "voice_profile": "elder", "text_zh": "三〇二。三楼，走廊尽头。", "text_en": "Three-oh-two. Third floor, end of the hall."},
			{"id": "dlg_mgr_rules", "speaker": "前台", "voice_profile": "elder", "text_zh": "住店须知。睡前看一遍。", "text_en": "House rules. Read them before you turn in."},
			{"id": "dlg_mgr_copy", "speaker": "前台", "voice_profile": "elder", "text_zh": "……那是最后一张。", "text_en": "...That was the last copy."},
			{"id": "dlg_half_enough", "speaker": "", "text_zh": "半张够了。", "text_en": "Half is plenty."},
			{"id": "dlg_bed", "speaker": "", "text_zh": "鞋都懒得脱。", "text_en": "Can't be bothered with the shoes."},
			{"id": "dlg_wake", "speaker": "", "text_zh": "有东西掉了。门那边。", "text_en": "Something fell. Over by the door."},
			{"id": "dlg_no_door", "speaker": "", "text_zh": "我是从那儿进来的。", "text_en": "I came in through there."},
			{"id": "dlg_chain", "speaker": "", "text_zh": "门链。我睡前挂上的。", "text_en": "The door chain. I put it on before I slept."},
			{"id": "dlg_hook", "speaker": "", "text_zh": "衣钩还在。门没了。", "text_en": "The coat hook's still here. The door isn't."},
			{"id": "dlg_door_back", "speaker": "", "text_zh": "回来了。像从没走开过。", "text_en": "Back. As if it never left."},
			{"id": "dlg_not_yet", "speaker": "", "text_zh": "还不行。纸上写过门槛的事。", "text_en": "Not yet. The slip said something about the threshold."},
			{"id": "dlg_out", "speaker": "", "text_zh": "三〇二。还是一扇门。", "text_en": "Three-oh-two. Still a door."},
		],
	}

# ── setup ────────────────────────────────────────────────────────────────────

func _on_level_ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root = content_root() as Node3D
	runtime.interactions.add_scan_root(root)
	player = root.get_node("Player") as ShoulderPlayer3D
	_counter_cam = root.get_node("Lobby/CounterCam") as Camera3D
	_sleep_cam = root.get_node("Room302/SleepCam") as Camera3D
	director = root.get_node("ObservationDirector") as ObservationDirector
	director.bind(root, player, _eye)
	director.attach_veil(ui_layer)
	director.allow_close_eyes = false
	# Nothing in 302 moves while the guest is still downstairs.
	director.set_suspended("story", true)
	director.sector_flipped.connect(_on_sector_flipped)
	director.pins_changed.connect(_sync_flags)
	director.lamp_switched.connect(func(_l): runtime.refresh_interactions())
	director.settled.connect(func(): _beat("settled"))
	_voice = AudioStreamPlayer.new()
	_voice.name = "StoryVoice"
	add_child(_voice)
	_fade = ColorRect.new()
	_fade.name = "StoryFade"
	_fade.color = Color.BLACK
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.modulate.a = 0.0
	_fade.visible = false
	ui_layer.add_child(_fade)
	_build_slip_panel()
	_sync_flags()
	runtime.toast(R18n.pick("E 和前台说话", "E: talk to the front desk"), 4.0)
	_beat("lobby")

func _eye() -> Transform3D:
	if is_instance_valid(_sleep_cam) and _sleep_cam.current:
		return _sleep_cam.global_transform
	return player.camera.global_transform if is_instance_valid(player) else Transform3D.IDENTITY

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func _runtime_view() -> Dictionary:
	var v := super._runtime_view()
	v["can_show"] = phase == "lobby" or phase == "awake"
	return v

# ── actions ──────────────────────────────────────────────────────────────────

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	match action_id:
		"check_in":
			if phase == "lobby":
				check_in()
			return
		"read_slip":
			show_slip(true)
			return
		"inspect_chain":
			play_dialogue("dlg_chain")
			return
		"inspect_hook":
			play_dialogue("dlg_hook")
			return
		"room_exit":
			try_exit()
			return
	if director != null and director.handle_action(action_id):
		_sync_flags()

func _sync_flags() -> void:
	if director == null:
		return
	unlocked_flags["door_pinned"] = not director.room_unpinned()
	unlocked_flags["slip_kept"] = phase != "lobby" and phase != "check_in"
	runtime.refresh_interactions()

## Act 1: the counter. Key, rules, the slip torn and burnt, fade.
func check_in() -> void:
	phase = "check_in"
	_beat("check_in")
	player.controls = false
	_counter_cam.make_current()
	var slip := root.get_node("Lobby/Counter/Slip") as Node3D
	var kept := slip.get_node("Kept") as Node3D
	var burnt := slip.get_node("Burnt") as Node3D
	slip.visible = true
	play_dialogue("dlg_mgr_room")
	await _wait(2.4)
	play_dialogue("dlg_mgr_rules")
	await _wait(2.6)
	# Torn down the middle: one half goes to the candle.
	_play(Sound.paper_tear(), -6.0)
	_beat("slip_torn")
	var candle := root.get_node("Lobby/Counter/Candle") as Node3D
	var tw := create_tween()
	tw.tween_property(burnt, "global_position", candle.global_position + Vector3(0, 0.12, 0), 0.7 * pace)
	await tw.finished
	_play(Sound.lighter(), -8.0)
	var flare := candle.get_node("Flare") as OmniLight3D
	flare.light_energy = 2.4
	burnt.visible = false
	var ember := root.get_node("Lobby/Counter/Ember") as Node3D
	ember.visible = true
	_beat("cigarette_lit")
	await _wait(0.5)
	flare.light_energy = 0.0
	kept.visible = false
	play_dialogue("dlg_mgr_copy")
	await _wait(2.4)
	play_dialogue("dlg_half_enough")
	await _wait(1.8)
	await _fade_to(1.0)
	await go_to_bed()

## Act 2: skip the stairs — on the bed, the lamp goes off, the shot rests on it, eyes close.
func go_to_bed() -> void:
	phase = "sleep"
	_sync_flags()
	var bed_spot := root.get_node("Room302/WakeSpot") as Node3D
	player.spawn_at(bed_spot.global_position, bed_spot.global_rotation.y)
	player.visible = false
	_sleep_cam.make_current()
	_beat("room302")
	director.set_suspended("story", false)
	await _fade_to(0.0)
	play_dialogue("dlg_bed")
	await _wait(2.2)
	director.switch_lamp("bedside_lamp")
	_beat("lamp_off")
	# In the dark the shot rests on the lamp: a slow lean in.
	var tw := create_tween()
	var lamp_at := (root.get_node("Room302/Observation/BedsideLamp") as Node3D).global_position
	var from := _sleep_cam.global_transform
	var to := Transform3D(Basis.looking_at(lamp_at - from.origin, Vector3.UP), from.origin.lerp(lamp_at, 0.22))
	tw.tween_property(_sleep_cam, "global_transform", to, 3.0 * pace).set_trans(Tween.TRANS_SINE)
	await tw.finished
	director.force_eyes(true)
	_beat("eyes_closed")
	await director.settled
	await _wait(1.4)
	await wake()

## Act 3: eyes open on the dark room; the guest is up and the room is the player's.
func wake() -> void:
	phase = "awake"
	_beat("awake")
	var spot := root.get_node("Room302/WakeSpot") as Node3D
	player.spawn_at(spot.global_position, spot.global_rotation.y)
	player.visible = true
	player.camera.make_current()
	director.force_eyes(false)
	await _wait(0.6)
	director.force_eyes(null)
	director.allow_close_eyes = true
	player.controls = true
	_sync_flags()
	play_dialogue("dlg_wake")
	runtime.toast(R18n.pick("长按 B 闭眼 · E 开灯 / 读纸条", "Hold B to close your eyes · E lamp / read the slip"), 5.0)

func try_exit() -> void:
	if phase != "awake":
		return
	if director.room_unpinned():
		play_dialogue("dlg_not_yet")
		return
	phase = "out"
	player.controls = false
	director.set_suspended("story", true)
	await _fade_to(1.0)
	var spot := root.get_node("NorthCorridor/ArriveSpot") as Node3D
	player.spawn_at(spot.global_position, spot.global_rotation.y)
	await _fade_to(0.0)
	player.controls = true
	play_dialogue("dlg_out")
	unlocked_flags["north_corridor"] = true
	_beat("north_corridor")

# ── the room reacting ────────────────────────────────────────────────────────

func _on_sector_flipped(sector: Node, _from: int, to: int) -> void:
	runtime.refresh_interactions()
	if sector.resolved_id() != "room302_door":
		return
	if sector.variant_name(to) == "Wall":
		var chain := root.get_node_or_null("Room302/Observation/Room302Door/Wall/FallenChain") as Node3D
		if chain != null:
			director.play_at(Sound.chain_drop(), chain.global_position, -3.0)
		_beat("door_gone")
	else:
		_beat("door_back")
		if phase == "awake" and not _door_back_said:
			_door_back_said = true
			_say_when_open("dlg_door_back")

func _say_when_open(id: String) -> void:
	while director.eye_amount > 0.05:
		await get_tree().process_frame
	play_dialogue(id)

func _process(_delta: float) -> void:
	if phase != "awake" or director == null or _wall_seen:
		return
	var door := director.sector("room302_door")
	if door != null and door.variant_name() == "Wall" and door.holders & (ObservedSector3D.BY_GAZE | ObservedSector3D.BY_MIRROR_GAZE):
		_wall_seen = true
		_beat("wall_seen")
		play_dialogue("dlg_no_door")

# ── the half slip ────────────────────────────────────────────────────────────

func _build_slip_panel() -> void:
	_slip_panel = PanelContainer.new()
	_slip_panel.name = "HalfSlip"
	_slip_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_slip_panel.custom_minimum_size = Vector2(460, 300)
	_slip_panel.position -= _slip_panel.custom_minimum_size * 0.5
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("e9dfc8")
	sb.set_content_margin_all(26)
	_slip_panel.add_theme_stylebox_override("panel", sb)
	_slip_label = Label.new()
	UiStyle.style_label(_slip_label, UiStyle.make_font(), 17, Color("2b2118"), 0)
	_slip_label.text = R18n.pick(SLIP_ZH, SLIP_EN)
	_slip_panel.add_child(_slip_label)
	_slip_panel.visible = false
	ui_layer.add_child(_slip_panel)

## Reading is a menu: the room holds still while the slip is up.
func show_slip(on: bool) -> void:
	_slip_panel.visible = on
	director.set_suspended("slip", on)
	if on:
		_beat("slip_read")

func set_blueprint_inspector_visible(visible_flag: bool) -> void:
	super.set_blueprint_inspector_visible(visible_flag)
	if director != null:
		director.set_suspended("blueprint", visible_flag)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and is_instance_valid(_slip_panel) and _slip_panel.visible:
		var code := (event as InputEventKey).physical_keycode
		if code == KEY_ESCAPE or code == KEY_E or code == KEY_F:
			show_slip(false)
			get_viewport().set_input_as_handled()
			return
	super._input(event)

# ── helpers ──────────────────────────────────────────────────────────────────

func _beat(b: String) -> void:
	beats.append(b)
	story_beat.emit(b)

func _wait(seconds: float) -> void:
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
