extends AcademyLevelBase
## Rule / environment test house (levels/sandbox/test_rule_env/test_rule_env.tscn): every rule of the
## initial set (01–08, H1–H6) and every environment channel in one walkable enclosed block,
## run through the same pipeline as any level. What it adds on top of the authored scene:
##   - player tools: lantern (R, a 1.5 s dark-adaptation outline when doused), pocket watch (T),
##     lowered gaze (X), crouch (C / Ctrl), carrying items (E), debug panel toggle (F12);
##   - each tick: the player's facts → RuleAstEngine (known 01–08) → status line; forbidden acts
##     and physical axiom consequences (inhalation, boundary merge, cavity collapse, chime sweep)
##     first play a world staging of 1.5–3 s in the scene's own nodes (lamps die, the door bolts,
##     the custodian walks up, the tide rises …), then end in the danger phase's outcome:
##     prologue = faint and reset to 03:38, main = lethal; `reset_episode` undoes every staging;
##   - Axiom VI: violating 05 (turning toward shadow) or 07 (crossing reopened door) reveals the
##     motionless unconverged custodian entity; staring 2.8 s triggers cognitive overload, while
##     looking away lets the player escape cleanly;
##   - Axiom VI / H3: 5.0 s reversible capillary ink-bleed blur + high-frequency tinnitus (and the
##     ink creeping over the board); closing the notebook or leaving the anomaly zone recovers
##     cleanly in 1.2 s ("我不该看的。");
##   - Hale (StagedTeammate3D): his facts and goals for the rule engine; a blind spot plays the
##     same staging where he stands and he collapses (prologue), gets up and walks back;
##   - a test panel (F3–F11, G; F12 shows / hides it) to switch phase, jump to the hour, raise the
##     tide, send the custodian past the archive door, toggle the loop corridor, set daylight,
##     start Hale's route, move the archive pocket to where you look.

const EnvSystem := preload("res://framework/environment/AcademyEnvironmentSystem.gd")
const EnvAudio := preload("res://framework/environment/EnvAudioSynth.gd")
const InkBleedShader := preload("res://framework/rendering/feedback/InkBleed.gdshader")
const Facts := preload("res://framework/rules/EnvFacts.gd")
const Vocab := preload("res://framework/rules/RuleVocabulary.gd")
const RuleBook := preload("res://gameplay/rulebook/AcademyRuleBook.gd")
const Lantern := preload("res://world/instruments/LanternFlame3D.gd")
const Schema := preload("res://framework/interaction/AcademyInteractionSchema.gd")

const STAND_MOUTH := 1.55
const CROUCH_MOUTH := 1.0
const INHALE_LIMIT := 3.0
const MERGE_WATCH := 0.5
const ENTITY_STARE_LIMIT := 2.8
const GLASS_LOOK := 1.5
const ANALYSIS_WINDOW := 5.0
const HALE_HOME := Vector3(4.5, 0, 2.0)
const NO_FOCUS := Vector3.INF

## The staging has reached its fullest (veil not yet fading): what tests and captures look at.
signal stage_peak(rule_id: String, kind: String)
## Hale's consequence is over (he is back in the hall) and the world has been put back.
signal actor_stage_ended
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
var notes_copied := false
var actor_stage_kind := ""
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
## "" | "playing" | "peaked" | "fading" for the player's consequence.
var stage_phase := ""
var stage_kind := ""
var stage_seconds := 0.0
var stage_point := Vector3.ZERO
var _saved := {}                     # node -> {property: value before the staging}
var _undo: Array[Callable] = []      # undone by `_unstage`
var _episode_undo: Array[Callable] = []   # undone by the next `reset_episode` only
var _tweens: Array[Tween] = []
var _ink_full := Vector3.ONE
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
		z.cavity_collapsed.connect(func(i): _consequence("cavity_collapse", "H4", z.slots[i].pos))
	for l in sys.sources("loop"):
		l.looped.connect(func(body, _n):
			if body == visitor:
				_loop_seen())
	var blot := _n("Notes/Note_6/InkBlot") as Node3D
	if blot != null:
		_ink_full = blot.scale
	_build_ui()
	play_dialogue("tb_intro")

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
	_unstage()
	for undo in _episode_undo:
		undo.call()
	_episode_undo.clear()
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
		hale.global_position = HALE_HOME
		hale.reset_staging()
	if lantern:
		lantern.relight()
	_hide_revealed_entity()
	_stop_analysis_fx(true)
	_dose = 0.0
	_tick_left = 0.0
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
	var clock := _nearest_clock(get_player_position(), 12.0)
	if clock != null:
		clock.compare(3.0)

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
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
			_time_pendulum(p)
			toast(R18n.pick("你对着怀表数了十个来回：周期 %.1f 秒%s", "Ten swings against your watch: %.1f s%s") % [p.get_pendulum_period_sec(), R18n.pick("，而且没有经过中心。", ", and it misses the centre.") if p.drifting else "。"])
		"record":
			_mark_copied()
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
				_ink_recede()
				runtime.thought("tb_stop", R18n.pick("我不该看的。", "I shouldn't have looked."))
		"take":
			var host: Node = ctx.get("node")
			_take(host.get_parent() as Node3D if host != null else null)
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

## "Time it": the nearest corridor clock shows the watch's time in red against its own hands, and
## the pendulum's glow pulses once per swing it is being timed against.
func _time_pendulum(pend: Node3D) -> void:
	var clock := _nearest_clock(pend.global_position, 12.0)
	if clock != null:
		clock.compare(4.0)
	var glow := pend.get("essence_light") as OmniLight3D
	if glow != null:
		var base := glow.light_energy
		var tw := create_tween()
		for i in 3:
			tw.tween_property(glow, "light_energy", base * 3.0 + 1.0, 0.25)
			tw.tween_property(glow, "light_energy", base, 0.45)

## "Copy the readings": the plaque's colour stripe turns to the copied green until the next episode.
func _mark_copied() -> void:
	var stripe := _n("Notes/Note_6/Page/Stripe") as MeshInstance3D
	if stripe == null or not (stripe.material_override is StandardMaterial3D):
		return
	var mat := stripe.material_override as StandardMaterial3D
	if not notes_copied:
		var was := mat.albedo_color
		_episode_undo.append(func():
			mat.albedo_color = was
			notes_copied = false)
	mat.albedo_color = Color(0.4, 0.82, 0.5)
	notes_copied = true

## While analysing in the anomaly zone the ink creeps over the board; closing the book clears it.
func _ink_progress(p: float) -> void:
	var blot := _n("Notes/Note_6/InkBlot") as Node3D
	if blot == null:
		return
	blot.visible = p > 0.0
	blot.scale = _ink_full * maxf(p, 0.01)

func _ink_recede() -> void:
	var blot := _n("Notes/Note_6/InkBlot") as Node3D
	if blot == null or not blot.visible:
		return
	var tw := _tw()
	tw.tween_property(blot, "scale", _ink_full * 0.01, 1.2)
	tw.tween_callback(func(): blot.visible = false)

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
		_ink_progress(progress)
		if not player_facts.get("in_anomaly_zone", false):
			_stop_analysis_fx(false)
			_ink_recede()
			runtime.thought("tb_stop", R18n.pick("我不该看的。", "I shouldn't have looked."))
		elif analysis_left <= 0.0:
			_stop_analysis_fx(true)
			_consequence("clue_corruption", "H3")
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
	player_facts["extra_shadow"] = bool(player_facts.get("extra_shadow", false)) and _custodian_ahead()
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
	if fainting:
		return false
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

## A forbidden act or physical consequence: the world plays it out (1.5–3 s, in the scene's own
## nodes), then — prologue: you faint and wake at 03:38; main: the written lethal outcome (the
## testbed resets too). `reset_episode` undoes everything the staging changed.
func _consequence(kind: String, rule_id: String, at_override := Vector3.INF) -> void:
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
	var at: Vector3 = at_override if at_override != Vector3.INF else visitor.global_position
	stage_kind = _staged_kind(kind, rule_id)
	stage_point = at
	var plan := _stage(stage_kind, rule_id, at, visitor)
	stage_seconds = float(plan.sec)
	stage_phase = "playing"
	_hold_player(plan.get("focus", NO_FOCUS))
	var tw := create_tween()
	tw.tween_interval(stage_seconds)
	tw.tween_callback(func():
		stage_phase = "peaked"
		stage_peak.emit(rule_id, stage_kind))
	tw.tween_property(_veil, "color:a", 1.0, 0.5)
	if sys.is_lethal():
		tw.tween_interval(0.8)
	tw.tween_callback(func():
		stage_phase = "fading"
		reset_episode())
	tw.tween_property(_veil, "color:a", 0.0, 0.8)
	tw.tween_callback(func():
		fainting = false
		stage_phase = "")

## The prologue's cap is always "faint_reset"; what the world shows is what the rule means.
func _staged_kind(kind: String, rule_id: String) -> String:
	if kind != "faint_reset" or rule_id == "":
		return kind
	return rules.consequence(rule_id, true)

# ── world stagings ────────────────────────────────────────────────────────────
# Every staging changes nodes the scene authored (lamps, lanterns, door, clocks, custodian,
# tide, glass, Stage/* props) and registers how to put them back; `_unstage` undoes all of it.

func _n(path: String) -> Node:
	return root.get_node_or_null(path)

func _tw() -> Tween:
	var tw := create_tween()
	_tweens.append(tw)
	return tw

## Remember a property's value before the staging first touches it.
func _keep(node: Object, prop: StringName) -> void:
	var d: Dictionary = _saved.get_or_add(node, {})
	if not d.has(prop):
		d[prop] = node.get(prop)

func _unstage() -> void:
	for tw in _tweens:
		if tw.is_valid():
			tw.kill()
	_tweens.clear()
	for undo in _undo:
		undo.call()
	_undo.clear()
	for node in _saved:
		if is_instance_valid(node):
			for prop in _saved[node]:
				node.set(prop, _saved[node][prop])
	_saved.clear()
	var blot := _n("Notes/Note_6/InkBlot") as Node3D
	if blot != null:
		blot.visible = false
		blot.scale = _ink_full

func _stage(kind: String, rule_id: String, at: Vector3, who: Node3D) -> Dictionary:
	match kind:
		"inhalation":
			return _stage_tide(at)
		"layer_stirred":
			return _stage_flame(at)
		"cognitive_overload":
			match rule_id:
				"05": return _stage_shadow(at)
				"06": return _stage_glass(at)
				"07": return _stage_door(at)
		"topology_lost":
			return _stage_corridor(at)
		"memory_lock":
			return _stage_clocks(at)
		"boundary_merge":
			return _stage_sea()
		"clue_corruption":
			return _stage_ink()
		"cavity_collapse":
			return _stage_cavity(at)
		"rearranged":
			return _stage_rearranged(at, who)
	return _stage_dim(at)

## You cannot act during the staging, only watch: frozen, and turned to what is happening.
func _hold_player(focus: Vector3) -> void:
	if visitor == null:
		return
	visitor.set_physics_process(false)
	visitor.velocity = Vector3.ZERO
	_undo.append(func(): visitor.set_physics_process(true))
	var d: Vector3 = focus - visitor.camera.global_position
	if focus == NO_FOCUS or d.length() < 0.4:
		return
	var yaw := atan2(-d.x, -d.z)
	var pitch := atan2(d.y, Vector2(d.x, d.z).length())
	var yaw0: float = visitor.rotation.y
	var pitch0: float = visitor._pitch
	_tw().tween_method(func(k: float):
		visitor.rotation.y = lerp_angle(yaw0, yaw, k)
		visitor._pitch = lerpf(pitch0, pitch, k)
		visitor.camera.rotation.x = visitor._pitch, 0.0, 1.0, 0.5)

func _lamps(at: Vector3, radius: float) -> Array:
	return root.find_children("*", "RoomLight3D", true, false).filter(func(l): return l.global_position.distance_to(at) <= radius)

func _lamps_in_room(at: Vector3) -> Array:
	var room := sys.sample(at + Vector3(0, 0.05, 0)).room_id
	return root.find_children("*", "RoomLight3D", true, false).filter(func(l): return sys.sample(Vector3(l.global_position.x, 0.05, l.global_position.z)).room_id == room)

## Lamps fade out, one after the other when `stagger` > 0 (the farthest from `at` first).
func _fade_lamps(lamps: Array, at: Vector3, fade_sec: float, stagger := 0.0) -> void:
	if stagger > 0.0:
		lamps.sort_custom(func(a, b): return a.global_position.distance_to(at) > b.global_position.distance_to(at))
	for i in lamps.size():
		var lamp: OmniLight3D = lamps[i]
		_keep(lamp, &"light_energy")
		var tw := _tw()
		tw.tween_interval(stagger * i)
		tw.tween_property(lamp, "light_energy", 0.0, fade_sec)
		var bulb := lamp.get_node_or_null("Bulb") as Node3D
		if bulb != null:
			_keep(bulb, &"visible")
			tw.tween_callback(func(): bulb.visible = false)

## Lamps stutter and settle at a third of their strength.
func _flicker_lamps(lamps: Array, seconds: float) -> void:
	for i in lamps.size():
		var lamp: OmniLight3D = lamps[i]
		_keep(lamp, &"light_energy")
		var base := lamp.light_energy
		var tw := _tw()
		tw.tween_method(func(t: float): lamp.light_energy = base * (0.15 if (int(t * 20.0) + i) % 3 == 0 else 1.0), 0.0, 1.0, seconds * 0.85)
		tw.tween_property(lamp, "light_energy", base * 0.3, seconds * 0.15)

func _nearest_clock(at: Vector3, within: float) -> Node:
	var best: Node = null
	var best_d := within
	for c in root.find_children("*", "CorridorClock3D", true, false):
		var d: float = c.global_position.distance_to(at)
		if d < best_d:
			best = c
			best_d = d
	return best

## 01 inhalation: the floor layer climbs over your head.
func _stage_tide(at: Vector3) -> Dictionary:
	var sec := 2.6
	var tide := _n("Environment/WetTide")
	tide.surge(2.3, sec)
	_undo.append(tide.clear_surge)
	_flicker_lamps(_lamps(at, 9.0), sec)
	return {"sec": sec}

## 04 layer_stirred: the flames thrash and die, the pocket they were stirring swells into view,
## the room goes dark.
func _stage_flame(at: Vector3) -> Dictionary:
	var sec := 2.4
	var focus := NO_FOCUS
	for l in root.find_children("*", "LanternFlame3D", true, false):
		if not l.lit or l.global_position.distance_to(at) > 4.5:
			continue
		l.struggle(sec)
		_undo.append(l.relight)
		if focus == NO_FOCUS and not visitor.is_ancestor_of(l):
			focus = l.global_position
	var pocket := _n("Environment/ArchivePocket")
	var haze := _n("Stage/PocketHaze") as Node3D
	if pocket != null and haze != null:
		pocket.disturb(1.2)
		_undo.append(pocket.calm)
		_keep(haze, &"visible")
		_keep(haze, &"scale")
		var full := haze.scale
		haze.visible = true
		haze.scale = full * 0.3
		_tw().tween_property(haze, "scale", full, sec)
	_fade_lamps(_lamps(at, 9.0), at, sec * 0.85)
	return {"sec": sec, "focus": focus}

## 05: the custodian, whom you could not see, walks up to you; only its shadow shows it.
func _stage_shadow(at: Vector3) -> Dictionary:
	var sec := 2.6
	var c := _n("Environment/CustodianWet")
	c.approach(at, sec, 0.6)
	_undo.append(c.release)
	_flicker_lamps(_lamps(at, 9.0), sec)
	return {"sec": sec, "focus": c.position_at(sys.elapsed) + Vector3(0, 1.2, 0)}

## 06: the lagging figure in the glass overtakes you and presses against the pane.
func _stage_glass(at: Vector3) -> Dictionary:
	var sec := 2.4
	var pane: Node3D = null
	for g in root.find_children("*", "GlassPane3D", true, false):
		if not g.exterior and (pane == null or g.global_position.distance_to(at) < pane.global_position.distance_to(at)):
			pane = g
	if pane != null:
		pane.lunge(sec)
		_undo.append(pane.reset_lunge)
	_flicker_lamps(_lamps(at, 9.0), sec)
	return {"sec": sec, "focus": pane.global_position if pane != null else NO_FOCUS}

## 07: the door you must not use slams, its bolt shoots home, and the custodian stands on the
## far side of it.
func _stage_door(at: Vector3) -> Dictionary:
	var sec := 2.2
	var door := _n("Movers/ArchiveDoor")
	var latch := _n("Movers/ArchiveDoor/Latch")
	var c := _n("Environment/CustodianDoorway")
	var side := signf(at.z - door.global_position.z)
	side = side if side != 0.0 else 1.0
	_keep(door, &"duration")
	door.duration = 0.3
	door.close()
	var tw := _tw()
	tw.tween_interval(0.4)
	tw.tween_callback(func(): latch.lock(0.3))
	c.approach(door.global_position, sec - 0.2, 0.9, door.global_position + Vector3(0, 0, -side * 3.5))
	_undo.append(func():
		c.release()
		door.close()
		latch.reset())
	_flicker_lamps(_lamps(door.global_position, 9.0), sec)
	return {"sec": sec, "focus": door.global_position + Vector3(0, 1.4, 0)}

## 03 topology_lost: the corridor's lamps go out one by one, the far ones first.
func _stage_corridor(at: Vector3) -> Dictionary:
	var sec := 2.6
	var lamps := _lamps_in_room(at)
	_fade_lamps(lamps, at, 0.6, (sec - 0.6) / maxf(1.0, float(lamps.size() - 1)))
	return {"sec": sec, "focus": lamps[0].global_position if not lamps.is_empty() else NO_FOCUS}

## 08 memory_lock: every clock around whirls and locks on one wrong reading.
func _stage_clocks(at: Vector3) -> Dictionary:
	var sec := 2.8
	var lock_to := fposmod(sys.clock_minutes() + 361.0, 1440.0)
	for c in root.find_children("*", "CorridorClock3D", true, false):
		if c.global_position.distance_to(at) <= 16.0:
			c.scramble(sec, lock_to)
			_undo.append(c.release_scramble)
	var nearest := _nearest_clock(at, 16.0)
	return {"sec": sec, "focus": nearest.global_position if nearest != null else NO_FOCUS}

## H2 / H5 boundary_merge: the far side's light pours through the window, the frame shakes, the
## horn holds at its peak.
func _stage_sea() -> Dictionary:
	var sec := 2.2
	var light := _n("Stage/SeaLight") as OmniLight3D
	var win := _n("Instruments/SeaWindow") as Node3D
	var horn := _n("Environment/SeaHorn")
	horn.forced = true
	_undo.append(func(): horn.forced = false)
	if light != null:
		_keep(light, &"light_energy")
		_tw().tween_property(light, "light_energy", 12.0, sec * 0.4)
	if win != null:
		_keep(win, &"position")
		var base := win.position
		_tw().tween_method(func(k: float): win.position = base + Vector3(sin(k * 130.0), cos(k * 170.0), sin(k * 90.0)) * 0.03 * k, 0.0, 1.0, sec)
	return {"sec": sec, "focus": win.global_position if win != null else NO_FOCUS}

## H3 clue_corruption: the ink runs over the readings and the writing dissolves.
func _stage_ink() -> Dictionary:
	var sec := 1.8
	var blot := _n("Notes/Note_6/InkBlot") as Node3D
	var body := _n("Notes/Note_6/Page/Body") as Label3D
	var note := _n("Notes/Note_6") as Node3D
	if blot != null:
		blot.visible = true
		_tw().tween_property(blot, "scale", _ink_full, sec * 0.6)
	if body != null:
		_keep(body, &"modulate")
		_tw().tween_property(body, "modulate:a", 0.08, sec)
	return {"sec": sec, "focus": note.global_position + Vector3(0, 0.95, 0) if note != null else NO_FOCUS}

## H4 cavity_collapse: everything in the zone is drawn into the emptied slot and shrinks, the
## zone's lamps die.
func _stage_cavity(at: Vector3) -> Dictionary:
	var sec := 2.4
	var zone := _n("Environment/AnomalyZone")
	for p in root.get_node("Props").get_children():
		if not (p is Node3D) or p.has_meta(&"carried") or not zone.contains_world(p.global_position, 1.0):
			continue
		_keep(p, &"global_position")
		_keep(p, &"scale")
		var pull := Vector3(at.x, p.global_position.y, at.z).lerp(p.global_position, 0.2)
		var tw := _tw().set_parallel(true)
		tw.tween_property(p, "global_position", pull, sec * 0.9).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw.tween_property(p, "scale", p.scale * 0.55, sec * 0.9).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_fade_lamps(_lamps(at, 9.0), at, sec * 0.8)
	return {"sec": sec, "focus": at + Vector3(0, 0.5, 0)}

## H6 rearranged: the hour moves the zone's furniture, and whoever stands free in it is carried
## to another partition's place.
func _stage_rearranged(at: Vector3, who: Node3D) -> Dictionary:
	var sec := 2.4
	var zone := _n("Environment/AnomalyZone")
	var far: Node3D = null
	for path in zone.shuffle_nodes:
		var crate := zone.get_node_or_null(path) as Node3D
		if crate != null and (far == null or crate.global_position.distance_to(at) > far.global_position.distance_to(at)):
			far = crate
	var i := 0
	for p in root.get_node("Props").get_children():
		if not (p is Node3D) or p.has_meta(&"carried") or not zone.contains_world(p.global_position, 1.0):
			continue
		_keep(p, &"position")
		var tw := _tw()
		tw.tween_interval(0.12 * i)
		tw.tween_property(p, "position:y", p.position.y + 0.35, 0.25)
		tw.tween_property(p, "position:y", p.position.y, 0.25)
		i += 1
	if far != null and who != null:
		_tw().tween_property(who, "global_position", far.global_position + Vector3(0, 0, -1.2), sec * 0.85).set_trans(Tween.TRANS_SINE)
	_flicker_lamps(_lamps(at, 9.0), sec)
	return {"sec": sec}

## Anything else: the lights around give out.
func _stage_dim(at: Vector3) -> Dictionary:
	var sec := 1.8
	_fade_lamps(_lamps(at, 9.0), at, sec)
	return {"sec": sec}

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

## What a blind spot makes him look at / reach for while the wind-up runs (StagedTeammate3D).
func actor_focus(actor: Node3D, rule_id: String):
	match rule_id:
		"04":
			var l: Node3D = actor.lantern()
			return l.global_position if l != null else null
		"05":
			var c := _n("Environment/CustodianWet")
			return c.position_at(sys.elapsed) + Vector3(0, 1.2, 0) if c != null else null
		"07":
			var door := _n("Movers/ArchiveDoor") as Node3D
			return door.global_position + Vector3(0, 1.2, 0) if door != null else null
		"08":
			var clock := _nearest_clock(actor.global_position, 30.0)
			return clock.global_position if clock != null else null
	return null

## Nobody stopped him: the blind spot's consequence plays where he stands. Prologue: he stumbles,
## lies down, gets up and walks back to the hall by himself, through the doors; the world's
## change lasts until he is there.
func on_actor_mistake(actor: Node, rule_id: String) -> void:
	var kind := rules.consequence(rule_id, true)
	var what: String = Vocab.CONSEQUENCES.get(rules.consequence(rule_id, sys.is_lethal()), "")
	consequences.append("hale:%s" % rule_id)
	toast(R18n.pick("霍铎触犯了 %s：%s%s", "Hale broke %s: %s%s") % [rule_id, what, R18n.pick("（序章：他昏迷，稍后自己走回大厅）", " (prologue: he faints, then walks back to the hall)") if not sys.is_lethal() else ""], 4.0)
	var plan := _stage(kind, rule_id, (actor as Node3D).global_position, actor as Node3D)
	actor_stage_kind = kind
	get_tree().create_timer(90.0).timeout.connect(_end_actor_stage)
	if sys.is_lethal():
		get_tree().create_timer(float(plan.sec) + 1.5).timeout.connect(_end_actor_stage)
		return
	var legs := _route(actor.global_position, HALE_HOME)
	actor.recovered.connect(func(): _walk_legs(actor, legs.slice(1)), CONNECT_ONE_SHOT)
	actor.collapse(legs[0], 2.5)

func _end_actor_stage() -> void:
	if not fainting:
		_unstage()
		actor_stage_ended.emit()

## Door-to-door way from `from` to `to` over the room graph: before and after each doorway.
func _route(from: Vector3, to: Vector3) -> Array[Vector3]:
	var g := sys.graph
	var start := g.room_at(from + Vector3(0, 0.05, 0))
	var goal := g.room_at(to + Vector3(0, 0.05, 0))
	var out: Array[Vector3] = []
	var came := {start: null}
	var queue := [start]
	while start >= 0 and goal >= 0 and not queue.is_empty():
		var r: int = queue.pop_front()
		for p in g.portals_of(r):
			var o: int = p.b if p.a == r else p.a
			if p.window or o < 0 or came.has(o):
				continue
			came[o] = {"from": r, "portal": p}
			queue.append(o)
	if came.has(goal) and start != goal:
		var chain := []
		var r := goal
		while came[r] != null:
			chain.push_front(came[r])
			r = came[r].from
		for step in chain:
			var p: Dictionary = step.portal
			var dir: Vector3 = p.normal if p.a == step.from else -p.normal
			var c := Vector3(p.centre.x, 0.0, p.centre.z)
			out.append(c - dir * 0.9)
			out.append(c + dir * 0.9)
	out.append(to)
	return out

## Hale walks the remaining legs of his way back, then the world is put back.
func _walk_legs(actor: Node, legs: Array) -> void:
	for point in legs:
		actor.goal = point
		actor.state = actor.State.GOTO
		var t := 0.0
		while is_instance_valid(actor) and actor.state == actor.State.GOTO and t < 20.0:
			await get_tree().create_timer(0.2).timeout
			t += 0.2
		if not is_instance_valid(actor) or actor.state != actor.State.HOLD:
			break
	_end_actor_stage()
