extends "res://framework/level/AcademyLevelBase.gd"
class_name Chapter1NorthWingLevel
## Chapter 1 Formal North Wing (N-01 -> N-02 -> N-03), built strictly on AcademyLevelBase,
## ArchBuilder, AcademyFurnitureCatalog, AcademyEnvironmentSystem, RuleAstEngine, and StagedTeammate3D.

signal returned(summary: Dictionary)

const Story := preload("res://gameplay/screenplay/AcademyStoryScript.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const RuleBook := preload("res://gameplay/rulebook/AcademyRuleBook.gd")
const EnvSystem := preload("res://framework/environment/AcademyEnvironmentSystem.gd")
const EnvAudio := preload("res://framework/environment/EnvAudioSynth.gd")
const Facts := preload("res://framework/rules/EnvFacts.gd")
const InkBleedShader := preload("res://framework/rendering/feedback/InkBleed.gdshader")
const Lantern := preload("res://world/props/desk_kit/DeskLantern3D.gd")
const Watch := preload("res://world/props/desk_kit/PocketWatch3D.gd")
const LanternSensor := preload("res://world/instruments/LanternFlame3D.gd")
const Volume := preload("res://world/environment/EnvVolumeItem3D.gd")

const SPAWN_POS := Vector3(4.0, 0.05, 37.5)
const LOGBOOK_POS := Vector3(15.0, 0.85, 22.0)

var story := Story.engine()
var rules := RuleBook.engine()
var env_sys: AcademyEnvironmentSystem
var player: ShoulderPlayer3D
var hale: StagedTeammate3D
var _lamp_sensor: LanternFlame3D
var _root: Node3D
var _sea_shutter: LevelMover3D
var _n02_latch_door: LevelMover3D
var _n02_latch: EnvLatch3D
var _floodgate: LevelMover3D
var _dorm_gate: LevelMover3D
var _loop_corridor: EnvLoopCorridor3D
var _archive_zone: EnvAnchorZone3D
var _realign_zone: EnvAnchorZone3D
var _n02_tide: EnvFloorTide3D
var _logbook_tag: Volume
var _logbook_node: Node3D
var _repl_medium: Node3D
var _fx_rect: ColorRect
var _fx_mat: ShaderMaterial
var _chime_audio: AudioStreamPlayer
var _tinnitus_audio: AudioStreamPlayer

var hall_hale_named := true
var hall_knows_gravity := true
var hall_rules_held := true
var hall_trust := 0

var shutter_closed := false
var drift_swept := false
var logbook_taken := false
var carrying_replacement := false
var cavity_settled := false
var notes_copied := false
var analyzing := false
var analyze_left := 0.0
var floodgate_shut := false
var loop_escaped := false
var clocks_pair_seen := false
var n03_archived := false
var portals_released := false
var completed := false
var _dose := 0.0
var _stare := 0.0
var _hp := 9
var _mistake_05_fired := false
var _mistake_08_fired := false
var _last_rooms: Array[String] = []
var _tick_accum := 0.0

func apply_hall_context(ctx: Dictionary) -> void:
	hall_hale_named = bool(ctx.get("hale_named", true))
	hall_knows_gravity = bool(ctx.get("knows_gravity", true))
	hall_rules_held = bool(ctx.get("rules_held", true))
	hall_trust = int(ctx.get("hale_trust", 0))

func hale_display_name() -> String:
	return R18n.pick("霍铎", "Hale") if hall_hale_named else R18n.pick("那人", "The man")

func define_level_manifest() -> Dictionary:
	var dialogues: Array = []
	for cue: StoryCue in story.book.cues_in("north_wing"):
		if cue.scene != "north_wing" or cue.silent():
			continue
		dialogues.append({"id": cue.id, "text_zh": cue.text_zh, "text_en": cue.text_en,
			"speaker": "霍铎" if cue.by == "hale" else "", "voice_profile": "hale" if cue.by == "hale" else "resident"})
	return {
		"level_id": "chapter1_north_wing",
		"title": "第一章 · 北翼 (N-01 ~ N-03)",
		"env_profile": {"climate": "../Environment/Climate", "danger_phase": "main"},
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			{"id": "n01_desk", "kind": "recipe", "catalog_id": "reception_desk", "pos": Vector3(2.2, 0.0, 32.5), "yaw": PI * 0.5, "params": {"width": 1.6}},
			{"id": "n01_banker", "kind": "recipe", "catalog_id": "banker_lamp", "pos": Vector3(2.2, 1.08, 32.5)},
			{"id": "n01_chest", "kind": "glb", "catalog_id": "manor_chest", "pos": Vector3(1.5, 0.0, 35.5), "yaw": PI * 0.5, "scale": 0.8,
			 "interaction": {"from_catalog": true, "action_id": "search_n01_chest"}},
			{"id": "n01_side_table", "kind": "glb", "catalog_id": "manor_table_long", "pos": Vector3(15.2, 0.0, 29.2), "yaw": PI * 0.5, "scale": 0.75},
			{"id": "n01_candle", "kind": "glb", "catalog_id": "brass_candle_triple", "pos": Vector3(15.2, 0.74, 29.2), "yaw": 0.2, "scale": 0.65},
			{"id": "n02_archive_desk", "kind": "recipe", "catalog_id": "pedestal_desk", "pos": Vector3(15.0, 0.0, 22.0), "params": {"width": 2.0, "depth": 0.9, "height": 0.8}},
			{"id": "n02_shelf_repl", "kind": "recipe", "catalog_id": "bookshelf", "pos": Vector3(18.6, 0.0, 22.0), "yaw": -PI * 0.5,
			 "material_preset": "oak_aged", "params": {"width": 3.0, "depth": 0.4, "height": 2.2, "bays": 3, "shelves": 4}},
			{"id": "n02_north_shelf", "kind": "recipe", "catalog_id": "bookshelf", "pos": Vector3(15.0, 2.4, 15.3),
			 "material_preset": "walnut_varnish", "params": {"width": 1.8, "depth": 0.35, "height": 2.1, "bays": 2, "shelves": 4}},
			{"id": "n03_duty_desk", "kind": "recipe", "catalog_id": "reception_desk", "pos": Vector3(32.5, 2.4, -3.5), "params": {"width": 1.8}},
			{"id": "n03_duty_table", "kind": "recipe", "catalog_id": "dining_table", "pos": Vector3(31.0, 2.4, -0.5), "params": {"width": 2.2, "depth": 1.0}},
		],
		"interactables": [
			{"id": "n01_shutter", "title": "海侧窗百叶", "title_en": "Sea Window Shutter", "anchor_world": Vector3(14.0, 1.5, 28.4),
			 "hotspots": [{"id": "close_shutter", "part_name": "拉绳", "part_name_en": "Cord", "verb": "拉下/拉起百叶", "verb_en": "Toggle shutter", "world_pos": Vector3(14.0, 1.5, 28.4), "action_id": "toggle_shutter"}]},
			{"id": "n01_drift", "title": "湿咸漂流信件", "title_en": "Damp Salted Letter", "anchor_world": Vector3(15.2, 0.9, 29.2),
			 "hotspots": [
				{"id": "inspect_drift", "part_name": "封口", "part_name_en": "Seal", "verb": "俯身观察", "verb_en": "Inspect", "world_pos": Vector3(15.2, 0.9, 29.2), "action_id": "inspect_drift"},
				{"id": "sweep_drift", "part_name": "铜尺", "part_name_en": "Brass rule", "verb": "用铜尺拨离通道", "verb_en": "Sweep aside", "world_pos": Vector3(15.0, 0.9, 29.2), "action_id": "sweep_drift", "unlock_when": "drift_inspected"},
			]},
			{"id": "n02_logbook", "title": "北翼交班总册与钥匙", "title_en": "North Watch Ledger & Key", "anchor_world": LOGBOOK_POS,
			 "hotspots": [
				{"id": "take_logbook", "part_name": "总册与钥匙", "part_name_en": "Ledger & Key", "verb": "取走总册与钥匙", "verb_en": "Take ledger & key", "world_pos": LOGBOOK_POS, "action_id": "take_logbook"},
				{"id": "place_repl", "part_name": "空出桌位", "part_name_en": "Empty spot", "verb": "放回同档镇纸补位", "verb_en": "Place replacement", "world_pos": LOGBOOK_POS + Vector3(0.2, 0, 0), "action_id": "place_replacement", "unlock_when": "carrying_replacement"},
			]},
			{"id": "n02_repl_item", "title": "档案架备用镇纸", "title_en": "Medium Shelf Weight", "anchor_world": Vector3(18.6, 0.9, 22.0),
			 "hotspots": [{"id": "take_repl", "part_name": "同档重物", "part_name_en": "Medium weight", "verb": "拎起补位镇纸", "verb_en": "Pick up weight", "world_pos": Vector3(18.6, 0.9, 22.0), "action_id": "pickup_replacement"}]},
			{"id": "n02_notes", "title": "水文抄录本", "title_en": "Hydrography Notes", "anchor_world": Vector3(14.3, 0.9, 22.0),
			 "hotspots": [
				{"id": "notes_copy", "part_name": "抄本", "part_name_en": "Notebook", "verb": "机械抄录刻度", "verb_en": "Copy readings", "world_pos": Vector3(14.3, 0.9, 22.0), "action_id": "copy_notes"},
				{"id": "notes_analyze", "part_name": "推演", "part_name_en": "Analyze", "verb": "现场推演含义", "verb_en": "Analyze now", "world_pos": Vector3(14.3, 1.05, 22.0), "action_id": "analyze_notes"},
				{"id": "notes_close", "part_name": "合本", "part_name_en": "Close", "verb": "合上本子", "verb_en": "Close book", "world_pos": Vector3(14.3, 1.2, 22.0), "action_id": "close_notes", "unlock_when": "analyzing_notes"},
			]},
			{"id": "n02_pump_wheel", "title": "外海防风防水巨闸手轮", "title_en": "Sea Floodgate Wheel", "anchor_world": Vector3(24.0, 3.4, 13.5),
			 "hotspots": [{"id": "shut_gate", "part_name": "泵阀手轮", "part_name_en": "Pump wheel", "verb": "泄压并放下外海巨闸", "verb_en": "Drop floodgate", "world_pos": Vector3(24.0, 3.4, 13.5), "action_id": "shut_floodgate"}]},
			{"id": "n03_archive_slot", "title": "值班总台归档处", "title_en": "Watch Desk Archive", "anchor_world": Vector3(32.5, 3.4, -3.5),
			 "hotspots": [{"id": "archive_ledger", "part_name": "交班架", "part_name_en": "Filing slot", "verb": "归档《北翼交班总册》", "verb_en": "File watch ledger", "world_pos": Vector3(32.5, 3.4, -3.5), "action_id": "archive_logbook", "unlock_when": "has_logbook"}]},
			{"id": "n03_portal_lever", "title": "大厅东西偏翼总控释放杆", "title_en": "Hall Wing Portal Release", "anchor_world": Vector3(31.2, 3.3, -3.5),
			 "hotspots": [{"id": "pull_portals", "part_name": "总控杆", "part_name_en": "Master lever", "verb": "拉下东西偏翼释放杆", "verb_en": "Release wing portals", "world_pos": Vector3(31.2, 3.3, -3.5), "action_id": "release_portals", "unlock_when": "n03_archived"}]},
			{"id": "n03_dorm_gate", "title": "东宿舍隔离铁门", "title_en": "East Dormitory Gate", "anchor_world": Vector3(37.5, 3.5, -3.0),
			 "hotspots": [{"id": "open_dorm", "part_name": "锁孔", "part_name_en": "Lock", "verb": "开锁救出学员并撤回大厅", "verb_en": "Unlock dorm & return", "world_pos": Vector3(37.5, 3.5, -3.0), "action_id": "open_dorm_return", "unlock_when": "portals_released"}]},
		],
		"dialogues": dialogues,
	}

func _on_level_ready() -> void:
	_root = content_root() as Node3D
	story.load_scene("north_wing", true)
	story.set_var("hale.named", hall_hale_named)
	story.set_var("player.knows_gravity", hall_knows_gravity)
	story.set_var("rules.held", hall_rules_held)
	story.set_var("hale.trust", float(hall_trust))
	story.posted.connect(_on_story_posted)
	env_sys = EnvSystem.of(self)
	if env_sys != null:
		env_sys.set_danger_phase(EnvSystem.DangerPhase.MAIN)
		env_sys.refresh()
		env_sys.hour_chime_started.connect(func(_h):
			if is_instance_valid(_chime_audio):
				_chime_audio.play())

	_sea_shutter = _root.get_node_or_null("Movers/SeaShutter_N01") as LevelMover3D
	_n02_latch_door = _root.get_node_or_null("Movers/Door_N02_North") as LevelMover3D
	_n02_latch = _root.get_node_or_null("Movers/Door_N02_North/Latch") as EnvLatch3D
	if _n02_latch != null:
		_n02_latch.shut_by_hand()
	_floodgate = _root.get_node_or_null("Movers/SeaFloodGate_N02") as LevelMover3D
	_dorm_gate = _root.get_node_or_null("Movers/DormIsolateGate_N03") as LevelMover3D
	_loop_corridor = _root.get_node_or_null("Environment/N02_LoopCorridor") as EnvLoopCorridor3D
	_archive_zone = _root.get_node_or_null("Environment/N02_ArchiveZone") as EnvAnchorZone3D
	_realign_zone = _root.get_node_or_null("Environment/N03_RealignZone") as EnvAnchorZone3D
	_n02_tide = _root.get_node_or_null("Environment/N02_Tide") as EnvFloorTide3D
	_repl_medium = _root.get_node_or_null("Props/Repl_N02_Medium") as Node3D
	if _archive_zone != null:
		_archive_zone.cavity_opened.connect(func(_i): story.fire("event", "n02_cavity_open"))
		_archive_zone.cavity_settled.connect(func(_i): cavity_settled = true)
		_archive_zone.cavity_collapsed.connect(func(_i): _apply_harm("H4", "cavity_collapse"))
	if _loop_corridor != null:
		_loop_corridor.looped.connect(func(body, _n):
			if body == player:
				story.fire("event", "n03_loop_detected"))

	# Logbook Volume Item in Archive Zone (child of Level so we don't mutate parent during _ready)
	_logbook_node = Node3D.new()
	_logbook_node.name = "LogbookVolumeSlot"
	_logbook_node.position = LOGBOOK_POS
	_logbook_node.set_meta(&"carried", false)
	add_child(_logbook_node)
	_logbook_tag = Volume.new()
	_logbook_tag.volume_class = "medium"
	_logbook_node.add_child(_logbook_tag)

	# Player with carried Lantern & Watch
	player = Player.new()
	player.name = "NorthPlayer"
	player.allow_lamp_toggle = true
	player.allow_watch_peek = true
	player.allow_gaze_lower = true
	player.allow_crouch = true
	player.position = SPAWN_POS
	add_child(player)
	player.spawn_at(SPAWN_POS, 0.0)
	player.watch_inspected.connect(_on_watch_inspected)
	player.lantern_toggled.connect(func(_lit): _sync_lantern())

	var lamp := Lantern.new()
	add_child(lamp)
	lamp.take()
	player.hold_lantern(lamp)
	var watch := Watch.new()
	add_child(watch)
	watch.take()
	watch.set_held(true)
	player.hold_watch(watch)

	_lamp_sensor = LanternSensor.new()
	_lamp_sensor.draw_body = false
	_lamp_sensor.visible = false
	player.facing.add_child(_lamp_sensor)
	_lamp_sensor.position = Vector3(-0.35, 0.9, -0.25)

	# Hale StagedTeammate3D
	hale = _root.get_node_or_null("Hale") as StagedTeammate3D
	if hale != null:
		hale.level = self
		hale.rule_engine = rules
		hale.foreshadow = 4.0
		hale.display_zh = "霍铎" if hall_hale_named else "那人"
		hale.display_en = "Hale" if hall_hale_named else "The man"
		var h_ui := hale.get_node_or_null("TeammateInteractable")
		if h_ui != null:
			h_ui.title_zh = hale.display_zh
			h_ui.title_en = hale.display_en
		hale.state = StagedTeammate3D.State.FOLLOW
		hale.mistake_started.connect(func(rid: String):
			if rid == "05":
				story.fire("event", "n02_shadow_mistake")
			elif rid == "08":
				story.fire("event", "n03_clock_watch_mistake"))
		hale.mistake_stopped.connect(func(rid: String):
			if rid == "05":
				story.fire("interact", "n02_shadow_stop")
			elif rid == "08":
				story.fire("interact", "n03_clock_watch_stop"))

	_build_fx()
	story.fire("event", "n01_enter")

func _build_fx() -> void:
	_fx_rect = ColorRect.new()
	_fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_mat = ShaderMaterial.new()
	_fx_mat.shader = InkBleedShader
	_fx_mat.set_shader_parameter("intensity", 0.0)
	_fx_mat.set_shader_parameter("dark_adapt", 0.0)
	_fx_rect.material = _fx_mat
	ui_layer.add_child(_fx_rect)
	_chime_audio = AudioStreamPlayer.new()
	_chime_audio.stream = EnvAudio.hour_chime()
	add_child(_chime_audio)
	_tinnitus_audio = AudioStreamPlayer.new()
	_tinnitus_audio.stream = EnvAudio.tinnitus()
	_tinnitus_audio.volume_db = -24.0
	add_child(_tinnitus_audio)

func _sync_lantern() -> void:
	if not is_instance_valid(player):
		return
	var lamp := player.held_lantern as DeskLantern3D
	if is_instance_valid(lamp) and is_instance_valid(_lamp_sensor):
		lamp.lit = player.lantern_lit
		_lamp_sensor.lit = player.lantern_lit
		lamp.pale = _lamp_sensor.pale
		lamp.lean = Vector2(_lamp_sensor.lean.x, _lamp_sensor.lean.z)

func _process(dt: float) -> void:
	if completed or not is_instance_valid(player):
		return
	story.tick(dt)
	_sync_lantern()
	if analyzing:
		analyze_left = maxf(0.0, analyze_left - dt)
		if _fx_mat != null:
			_fx_mat.set_shader_parameter("intensity", clampf(analyze_left / 5.0, 0.25, 0.85))
		if analyze_left <= 0.0:
			analyzing = false
			unlocked_flags["analyzing_notes"] = false
			if _fx_mat != null:
				_fx_mat.set_shader_parameter("intensity", 0.0)
	_tick_accum += dt
	if _tick_accum >= 0.2:
		_tick_accum = 0.0
		_check_zones_and_rules(player.global_position)

func _check_zones_and_rules(feet: Vector3) -> void:
	if env_sys == null:
		return
	var s: EnvSample = env_sys.sample(feet + Vector3(0, 0.5, 0))
	if not s.room_id.is_empty() and (_last_rooms.is_empty() or _last_rooms[-1] != s.room_id):
		_last_rooms.append(s.room_id)
		if "n03_clocks_a" in _last_rooms and "n03_clocks_b" in _last_rooms and not clocks_pair_seen:
			clocks_pair_seen = true
			story.fire("event", "n03_clock_stop_pair")
	if s.room_id == "n02_loop" and not loop_escaped and _loop_corridor != null and _loop_corridor.active:
		# Returning west/south toward N-02 upper plaque resolves the loop corridor
		if feet.x <= 15.0 and feet.z >= 9.0:
			loop_escaped = true
			_loop_corridor.active = false
			story.fire("event", "n03_loop_escape")
	if s.exterior_sound != "" and shutter_closed == false and s.room_id == "n01_sea_gallery":
		story.fire("event", "n01_foghorn")

func _on_watch_inspected() -> void:
	if clocks_pair_seen and player.global_position.x >= 24.0 and player.global_position.x <= 36.0:
		_apply_harm("08", "memory_lock")

func _apply_harm(_rule_id: String, kind: String) -> void:
	_hp = maxi(1, _hp - 1)
	if is_instance_valid(dialogue_presenter):
		dialogue_presenter.thought("harm_" + kind, R18n.pick("违反守则引发剧痛与视听失衡——立刻撤回稳态区！", "Violating the rule inflicts sharp disorientation—pull back!"))

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	match action_id:
		"toggle_shutter":
			if is_instance_valid(_sea_shutter):
				shutter_closed = not shutter_closed
				if shutter_closed:
					_sea_shutter.close()
				else:
					_sea_shutter.open()
		"inspect_drift":
			unlocked_flags["drift_inspected"] = true
			runtime.refresh_interactions()
		"sweep_drift":
			drift_swept = true
			interactable_nodes["n01_drift"].enabled = false
			story.fire("interact", "n01_drift_sweep")
		"take_logbook":
			logbook_taken = true
			if is_instance_valid(_logbook_node):
				_logbook_node.set_meta(&"carried", true)
				_logbook_node.visible = false
			unlocked_flags["has_logbook"] = true
			runtime.refresh_interactions()
		"pickup_replacement":
			carrying_replacement = true
			unlocked_flags["carrying_replacement"] = true
			if is_instance_valid(_repl_medium):
				_repl_medium.set_meta(&"carried", true)
				_repl_medium.hide()
			runtime.refresh_interactions()
		"place_replacement":
			if carrying_replacement:
				carrying_replacement = false
				cavity_settled = true
				unlocked_flags["carrying_replacement"] = false
				if is_instance_valid(_repl_medium):
					_repl_medium.set_meta(&"carried", false)
					_repl_medium.global_position = LOGBOOK_POS
					_repl_medium.show()
				if _archive_zone != null:
					if _archive_zone.collapsed:
						_archive_zone.reset_zone()
					else:
						_archive_zone.env_tick(env_sys, 0.05)
				runtime.refresh_interactions()
		"copy_notes":
			notes_copied = true
			if is_instance_valid(dialogue_presenter):
				dialogue_presenter.thought("n02_copied", R18n.pick("把水位与气压数字抄进怀表盖衬纸，不做推导。", "Copied the water and pressure figures onto scratch paper without analyzing."))
		"analyze_notes":
			analyzing = true
			analyze_left = 5.0
			unlocked_flags["analyzing_notes"] = true
			if is_instance_valid(_tinnitus_audio):
				_tinnitus_audio.play()
			story.fire("event", "n02_ink_bleed")
			runtime.refresh_interactions()
		"close_notes":
			analyzing = false
			analyze_left = 0.0
			unlocked_flags["analyzing_notes"] = false
			if _fx_mat != null:
				_fx_mat.set_shader_parameter("intensity", 0.0)
			if is_instance_valid(_tinnitus_audio) and _tinnitus_audio.playing:
				_tinnitus_audio.stop()
			runtime.refresh_interactions()
		"shut_floodgate":
			floodgate_shut = true
			interactable_nodes["n02_pump_wheel"].enabled = false
			if is_instance_valid(_floodgate):
				_floodgate.open()
			if is_instance_valid(_n02_tide):
				_n02_tide.rise_rate = 0.0
				_n02_tide.start_height = 0.02
			if is_instance_valid(_n02_latch) and is_instance_valid(_n02_latch_door):
				_n02_latch.sprung = true
				_n02_latch_door.open()
			story.fire("interact", "n02_floodgate_shut")
		"archive_logbook":
			if logbook_taken:
				n03_archived = true
				unlocked_flags["n03_archived"] = true
				runtime.refresh_interactions()
		"release_portals":
			if n03_archived:
				portals_released = true
				unlocked_flags["portals_released"] = true
				runtime.refresh_interactions()
		"open_dorm_return":
			if portals_released and not completed:
				completed = true
				if is_instance_valid(_dorm_gate):
					_dorm_gate.open()
				story.fire("interact", "n03_duty_complete")
				returned.emit({"floodgate_shut": floodgate_shut, "portals_released": portals_released,
					"notes_copied": notes_copied, "cavity_settled": cavity_settled, "hale_trust": hale.trust if is_instance_valid(hale) else hall_trust})

func actor_facts(actor: Node) -> Dictionary:
	if env_sys == null:
		return {}
	var p := (actor as Node3D).global_position
	var s: EnvSample = env_sys.sample(p + Vector3(0, 0.3, 0))
	var f := Facts.from_sample(s, env_sys, true, env_sys.sample(p + Vector3(0, 0.85, 0)))
	f["chime_imminent"] = f.get("chime_imminent", false) or clocks_pair_seen
	f["_sample"] = s
	if s.exterior_sound != "" and is_instance_valid(_root):
		var w := _root.get_node_or_null("Instruments/N01_SeaWindow") as Node3D
		if w != null:
			f["_window_pos"] = w.global_position
	return f

func actor_say(_actor: Node, text: String) -> void:
	if is_instance_valid(dialogue_presenter):
		dialogue_presenter.say("hale_live", hale_display_name(), text, "hale")

func on_actor_mistake(_actor: Node, rid: String) -> void:
	if is_instance_valid(hale):
		hale.collapse(SPAWN_POS, 2.5)
	_apply_harm(rid, "actor_mistake")

func _on_story_posted(post: Dictionary) -> void:
	match str(post.by):
		"thought": runtime.thought(post.id, post.text)
		"hale": runtime.say(post.id, hale_display_name(), post.text, "hale")
		_: runtime.say(post.id, post.speaker, post.text, "hale")

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else SPAWN_POS

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else null

func mcp_observe() -> Dictionary:
	return {
		"phase": "north_wing",
		"player_observation": player.snapshot() if is_instance_valid(player) else {},
		"shutter_closed": shutter_closed,
		"drift_swept": drift_swept,
		"logbook_taken": logbook_taken,
		"cavity_settled": cavity_settled,
		"floodgate_shut": floodgate_shut,
		"loop_escaped": loop_escaped,
		"clocks_pair_seen": clocks_pair_seen,
		"n03_archived": n03_archived,
		"portals_released": portals_released,
		"completed": completed,
		"hp": _hp,
		"story_cues": story.state.fired.keys(),
	}
