extends WorldRuleSystem
class_name EssenceAssimilationRule
## Resident rule E-02 (Meta-Essence · Irreversible Assimilation Ladder).
## Wakes wherever any `arcane_altar` or `tea_smoke_station` stands.
## Runs at PHASE_META (80). Separates reversible `acute_strain` (0..1, suppressed by tea/smoke)
## from irreversible `essence_stage` (0..3, persisted via `save_state()` / `load_state()`).
## Crossing a stage requires a 10s frost-breath warning (`essence_warning`) followed by an
## intentional second invocation—zero involuntary ambush. Stage 3 locks the Non-Human Ascension ending.

signal arcane_invoked(altar_id: String, stage: int, crossed: bool)
signal stage_crossed(new_stage: int)
signal strain_soothed(station_id: String, strain_left: float)

const RULE_ID := "E-02"
const TITLE_ZH := "异化阶梯 · 不可逆升格"
const TITLE_EN := "Essence ladder · irreversible"
const TAGS := ["arcane_altar", "tea_smoke_station"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var altars: Array[ArcaneAltar3D] = []
var stations: Array[TeaSmokeStation3D] = []

var essence_stage := 0       # 0..3 irreversible
var acute_strain := 0.0      # 0.0..1.0 reversible via tea/smoke
var warning_left := 0.0      # > 0.0 during 10s frost-breath confirmation window
var invocations_count := 0

var sounds := true
var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_META

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	altars.clear()
	stations.clear()
	essence_stage = 0
	acute_strain = 0.0
	warning_left = 0.0
	invocations_count = 0

	for n in nodes:
		if n is ArcaneAltar3D:
			altars.append(n as ArcaneAltar3D)
		elif n is TeaSmokeStation3D:
			stations.append(n as TeaSmokeStation3D)

func reset_all() -> void:
	essence_stage = 0
	acute_strain = 0.0
	warning_left = 0.0
	invocations_count = 0
	_sync_altars()

func _find_altar(aid: String) -> ArcaneAltar3D:
	for a in altars:
		if a.fact_id() == aid:
			return a
	return null

func _find_station(sid: String) -> TeaSmokeStation3D:
	for s in stations:
		if s.fact_id() == sid:
			return s
	return null

func _sync_altars() -> void:
	for a in altars:
		if a.is_inside_tree():
			a.set_visual_state(essence_stage, warning_left > 0.0)

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("invoke_arcane:"):
		return _act_invoke(action_id.substr(14))
	if action_id.begins_with("soothe_strain:"):
		return _act_soothe(action_id.substr(14))
	return false

func _act_invoke(aid: String) -> bool:
	var a := _find_altar(aid)
	if a == null or not a.is_inside_tree():
		return false
	invocations_count += 1
	if essence_stage >= 3:
		_play(Sound.lamp_click(), a.global_position, -6.0)
		arcane_invoked.emit(aid, essence_stage, false)
		return true

	# Intentional 2nd confirmation during 10s warning window crosses the irreversible stage!
	if warning_left > 0.0:
		essence_stage = mini(3, essence_stage + 1)
		acute_strain = 0.2
		warning_left = 0.0
		_sync_altars()
		_play(Sound.latch(), a.global_position, -4.0)
		stage_crossed.emit(essence_stage)
		arcane_invoked.emit(aid, essence_stage, true)
		return true

	acute_strain = minf(1.0, acute_strain + a.strain_per_invoke)
	if acute_strain >= 0.75:
		warning_left = a.warning_window
		_play(Sound.thud(), a.global_position, -5.0)
	else:
		_play(Sound.lamp_click(), a.global_position, -6.0)
	_sync_altars()
	arcane_invoked.emit(aid, essence_stage, false)
	return true

func _act_soothe(sid: String) -> bool:
	var s := _find_station(sid)
	if s == null or not s.is_inside_tree():
		return false
	acute_strain = maxf(0.0, acute_strain - s.soothe_amount)
	if acute_strain < 0.75:
		warning_left = 0.0
	_sync_altars()
	_play(Sound.lamp_click(), s.global_position, -6.0)
	strain_soothed.emit(sid, acute_strain)
	return true

func step(delta: float) -> void:
	if suspended:
		return
	if warning_left > 0.0:
		warning_left = maxf(0.0, warning_left - delta)
		if warning_left == 0.0 and acute_strain >= 0.75:
			acute_strain = 0.65
		_sync_altars()

func facts() -> Dictionary:
	var warn := warning_left > 0.0
	return {
		"essence_stage": essence_stage,
		"essence_strain": acute_strain,
		"essence_warning": warn,
		"assimilation_warning": warn,
		"human_privilege_intact": essence_stage < 3,
		"essence_ascended": essence_stage >= 3,
		"frost_breath_active": warn or essence_stage >= 1,
	}

func save_state() -> Dictionary:
	return {
		"essence_stage": essence_stage,
	}

func load_state(data: Dictionary) -> void:
	essence_stage = clampi(int(data.get("essence_stage", 0)), 0, 3)
	_sync_altars()

func capture() -> Dictionary:
	return {
		"essence_stage": essence_stage,
		"acute_strain": acute_strain,
		"warning_left": warning_left,
	}

func restore(snap: Dictionary) -> void:
	essence_stage = clampi(int(snap.get("essence_stage", 0)), 0, 3)
	acute_strain = float(snap.get("acute_strain", 0.0))
	warning_left = float(snap.get("warning_left", 0.0))
	_sync_altars()

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_altars := {}
	var seen_stations := {}
	for a in altars:
		out.append_array(a.rule_warnings())
		var aid := a.fact_id()
		if seen_altars.has(aid):
			out.append("E-02: duplicate ArcaneAltar3D altar_id '%s'." % aid)
		seen_altars[aid] = true
	for s in stations:
		out.append_array(s.rule_warnings())
		var sid := s.fact_id()
		if seen_stations.has(sid):
			out.append("E-02: duplicate TeaSmokeStation3D station_id '%s'." % sid)
		seen_stations[sid] = true
	if not altars.is_empty() and stations.is_empty():
		out.append("E-02: level has ArcaneAltar3D but no TeaSmokeStation3D (tea/smoke relief required to prevent involuntary stage crossing).")
	return out

func describe() -> String:
	return "stage=%d/3 strain=%.2f warn=%s" % [essence_stage, acute_strain, str(warning_left > 0.0)]

func _play(stream: AudioStream, at: Vector3, volume_db: float) -> void:
	if not sounds or not is_inside_tree():
		return
	if _voice == null:
		_voice = AudioStreamPlayer3D.new()
		_voice.unit_size = 5.0
		_voice.max_distance = 35.0
		add_child(_voice)
	_voice.stream = stream
	_voice.volume_db = volume_db
	_voice.global_position = at
	_voice.play()
