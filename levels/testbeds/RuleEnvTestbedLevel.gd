extends AcademyLevelBase
## Rule / environment test house (levels/testbeds/rule_env_testbed.tscn): every rule of the
## initial set (01–08, H1–H6) and every environment channel in one walkable enclosed block,
## run through the same pipeline as any level.
##   - Player tools: lantern (R, triggers 1.5 s dark-adaptation outline when doused), pocket watch (T),
##     lowered gaze (X), crouch (C / Ctrl), carrying items (E), debug panel toggle (F12).
##   - Axiom VI: violating 05 (turning toward shadow) or 07 (crossing reopened door) reveals the
##     motionless unconverged custodian entity; staring 2.8 s triggers cognitive overload, while
##     looking away lets the player escape cleanly.
##   - Axiom VI / H3: 5.0 s reversible capillary ink-bleed blur + high-frequency tinnitus; closing
##     the notebook or leaving the anomaly zone recovers cleanly in 1.2 s ("我不该看的。").

const EnvSystem := preload("res://framework/environment/AcademyEnvironmentSystem.gd")
const EnvAudio := preload("res://framework/environment/EnvAudioSynth.gd")
const InkBleedShader := preload("res://framework/rendering/feedback/InkBleed.gdshader")
const Facts := preload("res://framework/rules/EnvFacts.gd")
const Vocab := preload("res://framework/rules/RuleVocabulary.gd")
const RuleBook := preload("res://gameplay/rules/AcademyRuleBook.gd")
const Lantern := preload("res://world/instruments/LanternFlame3D.gd")
const Schema := preload("res://framework/interaction/AcademyInteractionSchema.gd")

const STAND_MOUTH := 1.55
const CROUCH_MOUTH := 1.0
const INHALE_LIMIT := 3.0
const MERGE_WATCH := 0.5
const ENTITY_STARE_LIMIT := 2.8
const GLASS_LOOK := 1.5
const ANALYSIS_WINDOW := 5.0
const RUN_VIOLATION_SEC := 0.6
const LINGER_VIOLATION_SEC := 2.5

var root: Node3D
var visitor: Node3D
var hale: Node
var sys: AcademyEnvironmentSystem
var rules: RuleAstEngine
var lantern: Node3D
var player_result: Dictionary = {}
var player_facts: Dictionary = {}
var gaze_lowered := false
var carrying: Node3D = null
var carrying_from_anomaly := false
var analysis_left := -1.0
var last_consequence := ""
var debug_visible := false
## True from a consequence until the reset has faded back in (nothing is judged meanwhile).
var fainting := false
var consequences: Array = []

var _rooms_seen: Array = []          # player's room sequence (ids)
var _actor_rooms := {}               # actor -> [room ids]
var _loop_count_at_fact := -1
var _dose := 0.0
var _watch := {"window": 0.0, "shadow": 0.0, "glass": 0.0, "run": 0.0, "linger": 0.0}
var _entity_stare := 0.0
var _entity_rule := ""
var _entity_custodian: Node = null
var _dark_adapt := 0.0
var _tick_left := 0.0
var _status: Label
var _clock_hud: Label
var _panel: PanelContainer
var _fx_rect: ColorRect
var _fx_mat: ShaderMaterial
var _fx_tween: Tween
var _veil: ColorRect
var _chime_audio: AudioStreamPlayer
var _tinnitus_audio: AudioStreamPlayer
var _door_side := 0.0
var _drift_pushed := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "rule_env_testbed",
		"title": "Rule & Environment Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {"allow_jump": false, "allow_stomp": false}),
		"env_profile": {"climate": "../Environment/Climate", "danger_phase": "prologue"},
		"objects": [],
		"interactables": [],
		"dialogues": [
			{"id": "tb_intro", "speaker": "霍铎", "voice_profile": "hale",
				"text_zh": "各间屋子我都查过一遍。走近我或按 Q，我可以按路线带你走一趟。",
				"text_en": "I've walked these rooms. Come to me or press Q and I'll walk the route."},
			{"id": "tb_hale_04", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "灯怎么暗了，我调大一点……", "text_en": "The lamp's going dim — I'll turn it up a little…"},
			{"id": "tb_hale_05", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "那边是谁？", "text_en": "Who's that over there?"},
			{"id": "tb_hale_07", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "刚才没关紧？走这边近。", "text_en": "Didn't latch it? This way's shorter."},
			{"id": "tb_hale_08", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "我看看表，离整点还有几分钟……", "text_en": "Let me check my watch — how long to the hour…"},
		],
	}

# ── setup ─────────────────────────────────────────────────────────────────────

func _on_level_ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root = content_root() as Node3D
	visitor = root.get_node_or_null("Visitor")
	hale = root.get_node_or_null("Hale")
	runtime.interactions.add_scan_root(root)
	runtime.interactions.register_provider("testbed", _testbed_groups)
	sys = EnvSystem.of(self)
	sys.refresh()
	rules = RuleBook.engine()
	if visitor != null:
		visitor.add_to_group(&"env_tracked_body")
		lantern = Lantern.new()
		lantern.name = "PlayerLantern"
		# Attach to visitor body (not camera pitch) so hand-held flame stays at ~0.85 m height.
		visitor.add_child(lantern)
		lantern.position = Vector3(0.28, 0.85, -0.45)
	if hale != null:
		hale.level = self
		hale.rule_engine = rules
		hale.show_debug_tag = debug_visible
	var climate = sys.climate()
	if climate != null:
		sys.set_danger_phase(1 if str(level_manifest.env_profile.danger_phase) == "main" else 0)
	_chime_audio = AudioStreamPlayer.new()
	_chime_audio.stream = EnvAudio.hour_chime()
	_chime_audio.volume_db = -8.0
	add_child(_chime_audio)
	_tinnitus_audio = AudioStreamPlayer.new()
	_tinnitus_audio.stream = EnvAudio.tinnitus()
	_tinnitus_audio.volume_db = -24.0
	add_child(_tinnitus_audio)
	sys.hour_chime_started.connect(func(_h):
		if is_instance_valid(_chime_audio):
			_chime_audio.play()
		toast(R18n.pick("主钟楼整点鸣钟", "The main clock tower chimes the hour")))
	for z in sys.sources("anchor"):
		z.swept.connect(func(body):
			if body == visitor:
				_consequence("rearranged", "H6"))
		z.cavity_opened.connect(func(_i): toast(R18n.pick("空气在扭曲……空位在往里吸东西", "The air warps — the empty spot is pulling things in")))
		z.cavity_collapsed.connect(func(_i): _consequence("cavity_collapse", "H4"))
	for l in sys.sources("loop"):
		l.looped.connect(func(body, _n):
			if body == visitor:
				_loop_seen())
	_wire_props()
	_build_ui()
	play_dialogue("tb_intro")

## Hotspots for the testbed's handles (authored nodes get interactables attached here).
func _wire_props() -> void:
	var door := root.get_node_or_null("Movers/ArchiveDoor")
	if door != null:
		Interactable.attach_to(door, {"id": "archive_door", "title_zh": "档案室门", "title_en": "Archive door",
			"anchor_offset": Vector3(0, 1.2, 0), "hotspots": [
				{"id": "archive_door_shut", "part_zh": "铜门闩", "part_en": "Brass latch", "verb_zh": "亲手关上", "verb_en": "Shut it yourself", "action_id": "door_shut", "offset": Vector3(0.45, 1.0, 0)},
				{"id": "archive_door_open", "part_zh": "门板", "part_en": "Door", "verb_zh": "打开", "verb_en": "Open", "action_id": "door_open", "offset": Vector3(0, 1.4, 0)},
			]})
	var shutter := root.get_node_or_null("Movers/SeaShutter")
	if shutter != null:
		Interactable.attach_to(shutter, {"id": "sea_shutter", "title_zh": "百叶窗", "title_en": "Shutter",
			"verb_zh": "拉下 / 拉起", "verb_en": "Draw / raise", "action_id": "shutter", "anchor_offset": Vector3(0.3, 1.6, 0)})
	var stand := root.get_node_or_null("Instruments/ArchiveLantern")
	if stand != null:
		Interactable.attach_to(stand, {"id": "archive_lantern", "title_zh": "桌上的提灯", "title_en": "Table lantern",
			"anchor_offset": Vector3(0, 0.2, 0), "hotspots": [
				{"id": "lantern_wick", "part_zh": "灯芯", "part_en": "Wick", "verb_zh": "调大灯芯", "verb_en": "Turn up the wick", "action_id": "wick_up"},
				{"id": "lantern_douse", "part_zh": "灯罩", "part_en": "Hood", "verb_zh": "盖灭", "verb_en": "Put it out", "action_id": "douse", "offset": Vector3(0, 0.15, 0)},
			]})
	var pend := root.get_node_or_null("Instruments/FoucaultPendulum")
	if pend != null:
		Interactable.attach_to(pend, {"id": "pendulum", "title_zh": "傅科摆", "title_en": "Foucault pendulum",
			"verb_zh": "对表默数", "verb_en": "Time it", "action_id": "time_pendulum", "anchor_offset": Vector3(0, 0.9, 0)})
	var board := root.get_node_or_null("Notes/Note_6")
	if board != null:
		Interactable.attach_to(board, {"id": "anomaly_notes", "title_zh": "刻度记录", "title_en": "Readings",
			"anchor_offset": Vector3(0, 1.2, 0), "hotspots": [
				{"id": "notes_record", "part_zh": "本子", "part_en": "Notebook", "verb_zh": "抄录刻度", "verb_en": "Copy the readings", "action_id": "record"},
				{"id": "notes_analyze", "part_zh": "本子", "part_en": "Notebook", "verb_zh": "推导它们的含义", "verb_en": "Work out what they mean", "action_id": "analyze", "offset": Vector3(0, 0.2, 0)},
				{"id": "notes_close", "part_zh": "本子", "part_en": "Notebook", "verb_zh": "合上本子", "verb_en": "Close the notebook", "action_id": "close_notes", "offset": Vector3(0, 0.4, 0)},
			]})
	var drift := root.get_node_or_null("Props/DriftBottle")
	if drift != null:
		Interactable.attach_to(drift, {"id": "drift_bottle", "title_zh": "海盐漂流瓶", "title_en": "Salt-crusted bottle",
			"anchor_offset": Vector3(0, 0.45, 0), "hotspots": [
				{"id": "drift_take", "part_zh": "瓶身", "part_en": "Bottle", "verb_zh": "徒手带入主楼", "verb_en": "Carry inside bare-handed", "action_id": "drift_take"},
				{"id": "drift_push", "part_zh": "铜尺", "part_en": "Brass rule", "verb_zh": "用铜尺拨离通道", "verb_en": "Push aside with brass rule", "action_id": "drift_push", "offset": Vector3(0, 0.18, 0)},
			]})
	for tag in root.find_children("*", "EnvVolumeItem3D", true, false):
		var item: Node3D = tag.item()
		Interactable.attach_to(item, {"id": "take_" + item.name, "title_zh": str(item.name), "title_en": str(item.name),
			"verb_zh": "拿起（%s）" % {"small": "单手", "medium": "双手", "large": "两人"}[tag.volume_class],
			"verb_en": "Pick up (%s)" % tag.volume_class, "action_id": "take:" + str(item.get_path()), "anchor_offset": Vector3(0, 1.0, 0)})

## While carrying: a "put it down here" marker where you look; near floor mist: temptation to touch it.
func _testbed_groups() -> Array:
	var out: Array = []
	var cam := get_level_camera()
	if cam == null:
		return out
	var dir := -cam.global_basis.z
	if carrying != null and dir.y < -0.05:
		var p := cam.global_position + dir * ((0.0 - cam.global_position.y) / dir.y)
		if p.distance_to(get_player_position()) <= 4.0:
			out.append(Schema.single("put_down", R18n.pick("放下 %s" % carrying.name, "Put down %s" % carrying.name), p,
				R18n.pick("放在这里", "Put it here"), func(): _put_down(p), {"force_selected": true}))
	elif player_facts.get("mist_above_shoes", false) and dir.y < -0.35:
		var mp := cam.global_position + dir * ((0.1 - cam.global_position.y) / dir.y)
		if mp.distance_to(get_player_position()) <= 2.5:
			out.append(Schema.single("touch_mist", R18n.pick("地面白雾", "Floor mist"), mp,
				R18n.pick("裸手触碰白雾", "Touch mist bare-handed"), func(): _forbidden("touch_mist")))
	return out

func _build_ui() -> void:
	# Fullscreen ink-bleed / dark-adaptation shader overlay (below HUD, above 3D).
	_fx_rect = ColorRect.new()
	_fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_mat = ShaderMaterial.new()
	_fx_mat.shader = InkBleedShader
	_fx_mat.set_shader_parameter("intensity", 0.0)
	_fx_mat.set_shader_parameter("dark_adapt", 0.0)
	_fx_rect.material = _fx_mat
	ui_layer.add_child(_fx_rect)
	# Minimal in-world corner indicator (no rule spoilers when debug panel is hidden).
	_clock_hud = Label.new()
	_clock_hud.position = Vector2(16, 18)
	_clock_hud.add_theme_font_size_override("font_size", 14)
	_clock_hud.add_theme_color_override("font_color", Color(0.92, 0.89, 0.80))
	_clock_hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_clock_hud.add_theme_constant_override("outline_size", 4)
	ui_layer.add_child(_clock_hud)
	# Detailed debug status (hidden by default; toggle with F12).
	_status = Label.new()
	_status.position = Vector2(16, 46)
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", Color(0.88, 0.84, 0.72))
	_status.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_status.add_theme_constant_override("outline_size", 4)
	_status.visible = debug_visible
	ui_layer.add_child(_status)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.position = Vector2(-330, 60)
	_panel.custom_minimum_size = Vector2(310, 0)
	_panel.visible = debug_visible
	var box := VBoxContainer.new()
	_panel.add_child(box)
	var head := Label.new()
	head.text = "测试面板（F12 收起 · Esc 放开鼠标可点）"
	box.add_child(head)
	for spec in [["F3 序章 / 正篇", toggle_phase], ["F4 跳到整点前 30 秒", jump_before_chime], ["F5 立即鸣钟", func(): sys.ring_chime()],
			["F6 潮湿走廊地潮上涨", raise_tide], ["F7 代管者经过档案室门", toggle_doorway_custodian], ["F9 重复走廊开关", toggle_loop],
			["F10 昼 / 夜", toggle_day], ["F11 霍铎按路线排查", func(): if hale: hale.start_patrol()], ["G 把气囊移到准星处", move_pocket_to_aim],
			["重置（昏迷后同样回到这里）", reset_episode]]:
		var b := Button.new()
		b.text = spec[0]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(spec[1])
		box.add_child(b)
	ui_layer.add_child(_panel)
	_veil = ColorRect.new()
	_veil.color = Color(0, 0, 0, 0)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(_veil)
	toast("WASD 走动 · C 蹲伏 · E 交互 · Q 叫霍铎 · R 提灯 · T 怀表 · X 压低视线 · F12 测试面板", 6.5)

func toast(text: String, duration := 2.4) -> void:
	runtime.toast(text, duration)

# ── test panel ────────────────────────────────────────────────────────────────

func toggle_debug_panel() -> void:
	debug_visible = not debug_visible
	if _panel: _panel.visible = debug_visible
	if _status: _status.visible = debug_visible
	if hale: hale.show_debug_tag = debug_visible

func toggle_phase() -> void:
	sys.set_danger_phase(1 - sys.danger_phase)
	toast(R18n.pick("危险阶段：", "Danger phase: ") + (R18n.pick("正篇（真实致死）", "main (lethal)") if sys.is_lethal() else R18n.pick("序章（昏迷封顶）", "prologue (faint cap)")))

func jump_before_chime() -> void:
	var m := sys.clock_minutes()
	sys.set_clock_minutes(ceil((m + 0.01) / 60.0) * 60.0 - 30.0 / sys.seconds_per_minute())
	toast(R18n.pick("距整点 30 秒", "30 s to the hour"))

func raise_tide() -> void:
	var tide := root.get_node_or_null("Environment/WetTide")
	if tide:
		tide.begin_rise(0.045)
		toast(R18n.pick("潮湿走廊的地面白雾开始上涨", "The white floor mist in the wet corridor is rising"))

func toggle_doorway_custodian() -> void:
	var c := root.get_node_or_null("Environment/CustodianDoorway")
	if c:
		c.active = not c.active
		sys.refresh()
		toast("档案室门外动静：%s" % ("经过门口" if c.active else "离开"))

func toggle_loop() -> void:
	var l := root.get_node_or_null("Environment/LoopCorridor")
	if l:
		l.active = not l.active
		toast("北侧连廊异常：%s" % ("开" if l.active else "关"))

func toggle_day() -> void:
	var c = sys.climate()
	if c:
		c.day_override = 1.0 if float(c.day_override) < 0.5 else 0.0
		toast("昼夜切换：%.0f" % c.day_override)

func move_pocket_to_aim() -> void:
	var pocket := root.get_node_or_null("Environment/ArchivePocket") as Node3D
	var cam := get_level_camera()
	if pocket == null or cam == null:
		return
	var dir := -cam.global_basis.z
	if dir.y < -0.05:
		pocket.global_position = cam.global_position + dir * (-cam.global_position.y / dir.y)
		sys.refresh()

func reset_episode() -> void:
	sys.elapsed = 0.0
	sys.set_clock_minutes(sys.start_minutes())
	var tide := root.get_node_or_null("Environment/WetTide")
	if tide:
		tide.begin_rise(0.0)
	var spawn := root.get_node_or_null("Anchors/PlayerSpawn") as Node3D
	if visitor and spawn:
		visitor.crouching = false
		visitor.crouching_toggle = false
		visitor.gaze_slow = false
		visitor.look_from(spawn.global_position, spawn.global_position + Vector3(0, 1.6, 4))
	if hale:
		hale.global_position = Vector3(4.5, 0, 2.0)
		hale.reset_staging()
	if lantern:
		lantern.relight()
	_hide_revealed_entity()
	_stop_analysis_fx(true)
	_dose = 0.0
	_dark_adapt = 0.0
	if _fx_mat:
		_fx_mat.set_shader_parameter("dark_adapt", 0.0)
	_loop_count_at_fact = -1
	_drift_pushed = false
	var frost := root.get_node_or_null("Props/HallSaltFrost") as Node3D
	if frost:
		frost.visible = false
	var drift := root.get_node_or_null("Props/DriftBottle") as Node3D
	if drift:
		drift.visible = true
		drift.position = Vector3(4.3, 0, 7.3)
	_rooms_seen.clear()
	_actor_rooms.clear()
	for z in sys.sources("anchor"):
		if z.has_method("reset_zone"): z.reset_zone()
		else: z.collapsed = false
	for k in _watch:
		_watch[k] = 0.0

# ── input ─────────────────────────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	super._input(event)
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).physical_keycode:
		KEY_R:
			if lantern:
				if lantern.lit: lantern.extinguish()
				else: lantern.relight()
		KEY_T: check_watch()
		KEY_X:
			gaze_lowered = not gaze_lowered
			if visitor:
				visitor._pitch = -0.75 if gaze_lowered else -0.08
				visitor.gaze_slow = gaze_lowered
			toast(R18n.pick("压低视线" if gaze_lowered else "抬起视线", "Gaze lowered" if gaze_lowered else "Gaze raised"), 1.2)
		KEY_F3: toggle_phase()
		KEY_F4: jump_before_chime()
		KEY_F5: sys.ring_chime()
		KEY_F6: raise_tide()
		KEY_F7: toggle_doorway_custodian()
		KEY_F9: toggle_loop()
		KEY_F10: toggle_day()
		KEY_F11:
			if hale: hale.start_patrol()
		KEY_F12: toggle_debug_panel()
		KEY_G: move_pocket_to_aim()

## T: the pocket watch. Personal time is never slowed; comparing it with stopped clocks is the
## forbidden act of rule 08.
func check_watch() -> void:
	if _forbidden("check_watch"):
		return
	toast(R18n.pick("怀表：%s", "Watch: %s") % sys.clock_text())

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	match action_id:
		"door_shut":
			var latch := root.get_node_or_null("Movers/ArchiveDoor/Latch")
			if latch:
				latch.shut_by_hand()
				toast(R18n.pick("你亲手关上了门，铜门闩扣好了。", "You shut the door yourself; the latch is home."))
		"door_open":
			var door := root.get_node_or_null("Movers/ArchiveDoor")
			if door:
				door.open()
		"shutter":
			var sh := root.get_node_or_null("Movers/SeaShutter")
			if sh:
				sh.toggle()
		"wick_up":
			if _forbidden("turn_up_wick"):
				return
			root.get_node("Instruments/ArchiveLantern").turn_up_wick()
		"douse":
			root.get_node("Instruments/ArchiveLantern").extinguish()
		"time_pendulum":
			var p := root.get_node("Instruments/FoucaultPendulum")
			toast(R18n.pick("你对着怀表数了十个来回：周期 %.1f 秒%s", "Ten swings against your watch: %.1f s%s") % [p.get_pendulum_period_sec(), R18n.pick("，而且没有经过中心。", ", and it misses the centre.") if p.drifting else "。"])
		"record":
			toast(R18n.pick("你照抄了刻度，没有多想。", "You copy the readings down without thinking."))
		"analyze":
			if not player_facts.get("in_anomaly_zone", false):
				toast(R18n.pick("在这里可以慢慢想。", "Out here you can think it through."))
			elif analysis_left < 0.0:
				if _fx_tween != null and _fx_tween.is_valid():
					_fx_tween.kill()
				analysis_left = ANALYSIS_WINDOW
				if is_instance_valid(_tinnitus_audio) and not _tinnitus_audio.playing:
					_tinnitus_audio.volume_db = -26.0
					_tinnitus_audio.play()
				runtime.thought("tb_analyze", R18n.pick("我似乎应该停下……", "I should probably stop…"))
		"close_notes":
			if analysis_left >= 0.0:
				_stop_analysis_fx(false)
				runtime.thought("tb_stop", R18n.pick("我不该看的。", "I shouldn't have looked."))
		"drift_take":
			var frost := root.get_node_or_null("Props/HallSaltFrost") as Node3D
			if frost:
				frost.visible = true
			toast(R18n.pick("石板与铜栏瞬间析出湿冷白霜！", "White salt frost blooms across the flagstones and brass!"), 3.0)
			_consequence("boundary_merge" if sys.is_lethal() else "faint_reset", "H5")
		"drift_push":
			_drift_pushed = true
			var drift := root.get_node_or_null("Props/DriftBottle") as Node3D
			if drift:
				drift.position += Vector3(0, 0, 0.9)
				drift.visible = false
			toast(R18n.pick("你用铜尺把带海盐味的漂流物拨离了主通道。", "You push the salt-crusted object clear of the passage with a brass rule."))
		_:
			if action_id.begins_with("take:"):
				_take(get_node_or_null(NodePath(action_id.trim_prefix("take:"))) as Node3D)

func _stop_analysis_fx(immediate: bool) -> void:
	analysis_left = -1.0
	if _fx_tween != null and _fx_tween.is_valid():
		_fx_tween.kill()
		_fx_tween = null
	if is_instance_valid(_tinnitus_audio) and _tinnitus_audio.playing:
		_tinnitus_audio.stop()
	if _fx_mat == null:
		return
	if immediate:
		_fx_mat.set_shader_parameter("intensity", 0.0)
	else:
		var cur := float(_fx_mat.get_shader_parameter("intensity"))
		_fx_tween = create_tween()
		_fx_tween.tween_method(func(v: float): _fx_mat.set_shader_parameter("intensity", v), cur, 0.0, 1.2)

func _take(item: Node3D) -> void:
	if item == null or carrying != null:
		return
	carrying_from_anomaly = not sys.sample(item.global_position + Vector3(0, 0.3, 0)).anchored
	carrying = item
	item.set_meta(&"carried", true)
	item.visible = false
	toast(R18n.pick("拿起了 %s", "Picked up %s") % item.name)

func _put_down(p: Vector3) -> void:
	if carrying == null:
		return
	carrying.global_position = p
	carrying.visible = true
	carrying.remove_meta(&"carried")
	toast(R18n.pick("放下了 %s", "Put down %s") % carrying.name)
	carrying = null
	carrying_from_anomaly = false

# ── Axiom VI: unconverged entity gaze overload ────────────────────────────────

func _reveal_entity_for(rule_id: String, at_pos: Vector3) -> void:
	if _entity_custodian != null and _entity_custodian.entity_revealed():
		return
	var cs := sys.sources("presence")
	if cs.is_empty():
		return
	_entity_custodian = cs[0]
	_entity_rule = rule_id
	_entity_stare = 0.0
	_entity_custodian.reveal_entity(at_pos, visitor.global_position)
	runtime.thought("tb_entity_" + rule_id, R18n.pick("……它就站在那里。移开视线！", "…It is standing right there. Look away!"))

func _hide_revealed_entity() -> void:
	if _entity_custodian != null and is_instance_valid(_entity_custodian):
		_entity_custodian.hide_entity()
	_entity_custodian = null
	_entity_rule = ""
	_entity_stare = 0.0

func _staring_at_revealed_entity() -> bool:
	if _entity_custodian == null or not _entity_custodian.entity_revealed() or gaze_lowered:
		return false
	var cam := get_level_camera()
	if cam == null:
		return false
	var to: Vector3 = _entity_custodian.entity_position() + Vector3(0, 1.45, 0) - cam.global_position
	return to.length() < 9.0 and rad_to_deg((-cam.global_basis.z).angle_to(to)) < 28.0

# ── facts & judging ───────────────────────────────────────────────────────────

func _physics_process(dt: float) -> void:
	if sys == null or visitor == null or _status == null or fainting:
		return
	# Keep player lantern height decoupled from camera pitch (0.85 m standing, 0.55 m crouching).
	if lantern != null:
		var target_y := 0.55 if visitor.crouching else 0.85
		lantern.position.y = lerpf(lantern.position.y, target_y, clampf(dt * 10.0, 0.0, 1.0))
		# Rule 04: 1.5 s dark adaptation rim outline when lantern is extinguished.
		var target_adapt := 1.0 if not lantern.lit else 0.0
		_dark_adapt = move_toward(_dark_adapt, target_adapt, dt / 1.5)
		if _fx_mat:
			_fx_mat.set_shader_parameter("dark_adapt", _dark_adapt)
	# H3 reversible capillary ink-bleed blur + tinnitus window (4.5-6.0 s).
	if analysis_left >= 0.0:
		analysis_left -= dt
		var progress := clampf(1.0 - analysis_left / ANALYSIS_WINDOW, 0.0, 1.0)
		if _fx_mat:
			_fx_mat.set_shader_parameter("intensity", progress)
		if is_instance_valid(_tinnitus_audio):
			_tinnitus_audio.volume_db = lerpf(-26.0, -8.0, progress)
		if not player_facts.get("in_anomaly_zone", false):
			_stop_analysis_fx(false)
			runtime.thought("tb_stop", R18n.pick("我不该看的。", "I shouldn't have looked."))
		elif analysis_left <= 0.0:
			_stop_analysis_fx(true)
			_consequence("clue_corruption" if sys.is_lethal() else "faint_reset", "H3")
			return
	# Axiom VI: continuous gaze overload on revealed unconverged entity (2.8 s; look away to escape).
	if _entity_custodian != null and _entity_custodian.entity_revealed():
		if _staring_at_revealed_entity():
			_entity_stare += dt
			if _fx_mat and analysis_left < 0.0:
				_fx_mat.set_shader_parameter("intensity", clampf(_entity_stare / ENTITY_STARE_LIMIT * 0.85, 0.0, 0.85))
			if _entity_stare >= ENTITY_STARE_LIMIT:
				var rid := _entity_rule
				_hide_revealed_entity()
				if _fx_mat:
					_fx_mat.set_shader_parameter("intensity", 0.0)
				_consequence(rules.consequence(rid, sys.is_lethal()), rid)
				return
		else:
			_entity_stare = maxf(0.0, _entity_stare - dt * 1.4)
			if _fx_mat and analysis_left < 0.0:
				_fx_mat.set_shader_parameter("intensity", clampf(_entity_stare / ENTITY_STARE_LIMIT * 0.85, 0.0, 0.85))
			if _entity_stare <= 0.0 and visitor.global_position.distance_to(_entity_custodian.entity_position()) > 3.2:
				_hide_revealed_entity()
	_tick_left -= dt
	if _tick_left > 0.0:
		return
	_tick_left = 0.2
	var step := 0.2
	var feet: Vector3 = visitor.global_position
	var s_feet := sys.sample(feet + Vector3(0, 0.05, 0))
	var s_lamp := sys.sample(lantern.global_position) if lantern else s_feet
	player_facts = Facts.from_sample(s_feet, sys, lantern != null and lantern.lit, s_lamp)
	_history_facts(visitor, s_feet, player_facts, _rooms_seen)
	# Rule 03: retreating back to a numbered passage / duty room cleanly clears the loop state.
	if _loop_count_at_fact >= 0 and s_feet.room_id in ["duty", "c1_numbered", "c2_numbered"]:
		_loop_count_at_fact = -1
		toast(R18n.pick("回到明确编号通道，走廊恢复正常。", "Back in a numbered passage — the corridor settles."))
	player_facts["corridor_repeated"] = _loop_count_at_fact >= 0
	player_facts["reflection_lag"] = _looking_at_glass("lagging")
	player_facts["reflection_stranger"] = _looking_at_glass("foreign_figure")
	player_facts["extra_shadow"] = bool(player_facts.extra_shadow) and _custodian_ahead()
	player_facts["holding_anomaly_item"] = carrying_from_anomaly
	player_facts["analyzing"] = analysis_left >= 0.0
	player_result = rules.evaluate({"scope": "player", "known": PackedStringArray(RuleBook.PLAYER_RULES), "facts": player_facts.duplicate(), "sample": s_feet})
	_update_hud(s_feet)
	# Physical axiom consequences (apply whatever the rules say).
	# Axiom III: mouth height is 1.55 m standing, 1.0 m crouching (or low mist if crouched!).
	var mouth_h: float = CROUCH_MOUTH if visitor.crouching else STAND_MOUTH
	var inhaling: bool = s_feet.tide_height >= mouth_h or (visitor.crouching and s_feet.tide_height >= 0.04)
	_dose = _dose + step if inhaling else maxf(0.0, _dose - step)
	if _dose >= INHALE_LIMIT:
		_consequence("inhalation", "01")
		return
	if visitor.crouching and player_result.forbid.has("crouch"):
		_violate("crouch")
		return
	var window := root.get_node_or_null("Instruments/SeaWindow")
	var looking_out: bool = window != null and not gaze_lowered and window.watched_by(get_level_camera().global_position, -get_level_camera().global_basis.z)
	var blocked := bool(root.get_node("Movers/SeaShutter").is_open) if root.has_node("Movers/SeaShutter") else false
	_watch.window = _watch.window + step if looking_out and not blocked and s_feet.boundary_pressure > 0.5 else 0.0
	if _watch.window >= MERGE_WATCH:
		_consequence("boundary_merge", "H2")
		return
	# Rule 05: turning toward shadow reveals unconverged entity (2.8 s gaze overload); run/linger also judged.
	if player_result.forbid.has("look_toward_shadow"):
		var seen_c := _facing_custodian()
		if seen_c != null:
			_watch.shadow += step
			if _watch.shadow >= 0.4:
				_reveal_entity_for("05", seen_c.position_at(sys.elapsed))
		else:
			_watch.shadow = 0.0
		if visitor.sprinting:
			_watch.run += step
			if _watch.run >= RUN_VIOLATION_SEC:
				_violate("run")
				return
		else:
			_watch.run = 0.0
		if visitor.horizontal_speed < 0.15:
			_watch.linger += step
			if _watch.linger >= LINGER_VIOLATION_SEC:
				_violate("linger")
				return
		else:
			_watch.linger = 0.0
	else:
		_watch.shadow = 0.0
		_watch.run = 0.0
		_watch.linger = 0.0
	if player_result.forbid.has("look_at_glass") and (player_facts.reflection_lag or player_facts.reflection_stranger):
		_watch.glass += step
		if _watch.glass >= GLASS_LOOK:
			_violate("look_at_glass")
			return
	else:
		_watch.glass = 0.0
	_check_reopened_door()

## Room sequence and "two stopped clocks in a row" (rule 08) for any actor.
func _history_facts(actor: Node3D, s: EnvSample, facts: Dictionary, seq: Array) -> void:
	if s.room_id != "" and (seq.is_empty() or seq[-1] != s.room_id):
		seq.append(s.room_id)
		while seq.size() > 4:
			seq.pop_front()
	var stopped := func(rid: String) -> bool:
		var clock := _clock_in(rid)
		return clock != null and clock.stopped
	facts["clocks_stopped_pair"] = seq.size() >= 2 and stopped.call(seq[-1]) and stopped.call(seq[-2])
	var latch := root.get_node_or_null("Movers/ArchiveDoor/Latch") as Node3D
	facts["door_reopened"] = latch != null and latch.reopened_after_hand() and latch.global_position.distance_to(actor.global_position) < 4.0
	var seep := root.get_node_or_null("Environment/NorthDoorSeep") as Node3D
	facts["drift_item_found"] = not _drift_pushed and seep != null and bool(seep.drift_item) and seep.global_position.distance_to(actor.global_position) < 2.5
	var shutter := root.get_node_or_null("Movers/SeaShutter")
	facts["view_blocked"] = shutter != null and bool(shutter.is_open)
	var pend := root.get_node_or_null("Instruments/FoucaultPendulum") as Node3D
	facts["pendulum_abnormal"] = pend != null and pend.drifting and pend.global_position.distance_to(actor.global_position) < 5.0

func _clock_in(room_id: String) -> Node:
	for c in root.find_children("*", "CorridorClock3D", true, false):
		if c.last_sample != null and c.last_sample.room_id == room_id:
			return c
	return null

func _looking_at_glass(prop: String) -> bool:
	if gaze_lowered:
		return false
	var cam := get_level_camera()
	for g in root.find_children("*", "GlassPane3D", true, false):
		if bool(g.get(prop)) and not g.exterior and g.watched_by(cam.global_position, -cam.global_basis.z, 30.0) and g.global_position.distance_to(cam.global_position) < 6.0:
			return true
	return false

func _custodians() -> Array:
	return sys.sources("presence").filter(func(c): return c.active)

## The unowned shadow falls obliquely ahead only when the custodian is ahead of the lamp.
func _custodian_ahead() -> bool:
	var cam := get_level_camera()
	for c in _custodians():
		var to: Vector3 = c.position_at(sys.elapsed) - cam.global_position
		to.y = 0.0
		var fwd := -cam.global_basis.z
		fwd.y = 0.0
		if to.length() < 6.0 and fwd.normalized().dot(to.normalized()) > 0.0:
			return true
	return false

func _facing_custodian() -> Node:
	if gaze_lowered:
		return null
	var cam := get_level_camera()
	for c in _custodians():
		var to: Vector3 = c.position_at(sys.elapsed) + Vector3(0, 1.2, 0) - cam.global_position
		if to.length() < 8.0 and rad_to_deg((-cam.global_basis.z).angle_to(to)) < 30.0:
			return c
	return null

func _check_reopened_door() -> void:
	var door := root.get_node_or_null("Movers/ArchiveDoor") as Node3D
	var latch := root.get_node_or_null("Movers/ArchiveDoor/Latch")
	if door == null or latch == null:
		return
	var side := signf(visitor.global_position.z - door.global_position.z)
	var near := absf(visitor.global_position.x - door.global_position.x) < 1.0
	if near and _door_side != 0.0 and side != _door_side and latch.reopened_after_hand():
		_door_side = side
		# Axiom VI: stepping through a reopened door confronts the motionless unconverged entity.
		var ahead := door.global_position + Vector3(0, 0, side * 2.2)
		_reveal_entity_for("07", ahead)
		return
	_door_side = side

func _loop_seen() -> void:
	if _loop_count_at_fact < 0:
		_loop_count_at_fact = 1
		toast(R18n.pick("……这一段和刚才那段一模一样。", "…This stretch is exactly the one you just walked."))
	elif _forbidden("go_forward"):
		return

## True (and the consequence applied) when `act` is forbidden for the player right now.
func _forbidden(act: String) -> bool:
	var rid := RuleAstEngine.violated_by(player_result, act)
	if rid == "":
		return false
	_consequence(rules.consequence(rid, sys.is_lethal()), rid)
	return true

func _violate(act: String) -> void:
	_forbidden(act)

func _update_hud(s: EnvSample) -> void:
	if _clock_hud != null:
		var lamp_state := "灭" if lantern and not lantern.lit else ("苍白" if lantern and lantern.pale else ("倒向" if lantern and lantern.leaning else "暖黄"))
		var posture := " · 蹲伏" if visitor and visitor.crouching else (" · 压低视线" if gaze_lowered else "")
		_clock_hud.text = "%s  ·  提灯 %s%s" % [sys.clock_text(), lamp_state, posture]
	if _status != null and _status.visible:
		_status.text = _status_text(s)

func _status_text(s: EnvSample) -> String:
	var lines := PackedStringArray()
	lines.append("[调试] %s  ·  房间 %s%s" % [R18n.pick("正篇" if sys.is_lethal() else "序章", "MAIN" if sys.is_lethal() else "PROLOGUE"),
		s.room_id if s.room_id != "" else "—", "" if s.anchored else " · 未锚定"])
	if not (player_result.get("active", PackedStringArray()) as PackedStringArray).is_empty():
		var acts := PackedStringArray(player_result.instant)
		if player_result.move != "":
			acts.append(Vocab.ACTIONS[player_result.move].zh)
		lines.append("守则 %s → %s；禁止：%s" % [", ".join(player_result.active),
			"、".join(PackedStringArray(Array(acts).map(func(a): return Vocab.ACTIONS.get(a, {}).get("zh", a)))),
			"、".join(PackedStringArray(player_result.forbid.keys().map(func(k): return Vocab.PROHIBITIONS.get(k, k))))])
	if hale != null and hale.last_result.has("blind") and not (hale.last_result.blind as PackedStringArray).is_empty():
		lines.append("霍铎盲区：%s" % ", ".join(hale.last_result.blind))
	if _dose > 0.0:
		lines.append("吸入 %.1f / %.1f s" % [_dose, INHALE_LIMIT])
	if _entity_stare > 0.0:
		lines.append("直视过载 %.1f / %.1f s" % [_entity_stare, ENTITY_STARE_LIMIT])
	return "\n".join(lines)

## Prologue: faint and reset to 03:38. Main: the written lethal outcome (testbed resets too).
func _consequence(kind: String, rule_id: String) -> void:
	if fainting:
		return
	fainting = true
	last_consequence = "%s:%s" % [rule_id, kind]
	consequences.append(last_consequence)
	var what: String = Vocab.CONSEQUENCES.get(kind, kind)
	if sys.is_lethal():
		toast(R18n.pick("【正篇】%s · %s —— 致死", "[MAIN] %s · %s — lethal") % [rule_id, what], 4.0)
	else:
		toast(R18n.pick("【序章】%s · %s —— 昏迷，重置回 03:38", "[PROLOGUE] %s · %s — you faint; back to 03:38") % [rule_id, what], 4.0)
	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 1.0, 0.5)
	tw.tween_callback(reset_episode)
	tw.tween_property(_veil, "color:a", 0.0, 0.8)
	tw.tween_callback(func(): fainting = false)

# ── Hale (StagedTeammate3D) hooks ─────────────────────────────────────────────

func actor_facts(actor: Node3D) -> Dictionary:
	var feet := actor.global_position
	var s := sys.sample(feet + Vector3(0, 0.05, 0))
	var lamp: Node3D = actor.lantern() if actor.has_method("lantern") else null
	var s_lamp := sys.sample(lamp.global_position) if lamp != null else s
	var facts := Facts.from_sample(s, sys, lamp != null and lamp.lit, s_lamp)
	var seq: Array = _actor_rooms.get_or_add(actor, [])
	_history_facts(actor, s, facts, seq)
	facts["in_anomaly_zone"] = not s.anchored
	facts["_sample"] = s
	var window := root.get_node_or_null("Instruments/SeaWindow") as Node3D
	if window != null and s.exterior_sound != "":
		facts["_window_pos"] = window.global_position
	return facts

func actor_goal(action: String, actor: Node3D):
	match action:
		"go_high":
			return _anchor_pos("Anchors/HighGround")
		"stand_adapt", "detour":
			return actor.global_position
		"brace_bearing_wall":
			return Vector3(clampf(actor.global_position.x, 20.6, 29.4), 0, 23.4)
		"leave_room", "retreat_numbered", "evacuate_before_chime":
			var a := _anchor_pos("Anchors/Numbered_C1")
			var b := _anchor_pos("Anchors/Numbered_C2")
			return a if a.distance_to(actor.global_position) < b.distance_to(actor.global_position) else b
		"retreat_clock_zone":
			return _anchor_pos("Anchors/DutyRoom")
		"close_shutter":
			var sh := root.get_node_or_null("Movers/SeaShutter") as Node3D
			if sh == null or sh.is_open:
				return null
			if sh.global_position.distance_to(actor.global_position) < 1.4:
				sh.open()
				return null
			return sh.global_position + Vector3(0.9, 0, 0)
	return null

func _anchor_pos(path: String) -> Vector3:
	var n := root.get_node_or_null(path) as Node3D
	return n.global_position if n != null else Vector3.ZERO

func actor_say(actor: Node, text: String) -> void:
	runtime.say("hale_%d" % Time.get_ticks_msec(), R18n.pick(str(actor.display_zh), str(actor.display_en)), text, str(actor.voice_profile))

## Nobody stopped him: the blind spot's consequence (prologue: he faints and is reset).
func on_actor_mistake(actor: Node, rule_id: String) -> void:
	var what: String = Vocab.CONSEQUENCES.get(rules.consequence(rule_id, sys.is_lethal()), "")
	consequences.append("hale:%s" % rule_id)
	toast(R18n.pick("霍铎触犯了 %s：%s%s", "Hale broke %s: %s%s") % [rule_id, what, R18n.pick("（序章：他昏迷，稍后回到大厅）", " (prologue: he faints, back in the hall soon)") if not sys.is_lethal() else ""], 4.0)
	if not sys.is_lethal():
		get_tree().create_timer(3.0).timeout.connect(func():
			if is_instance_valid(actor):
				actor.global_position = Vector3(4.5, 0, 2.0)
				actor.reset_staging())
