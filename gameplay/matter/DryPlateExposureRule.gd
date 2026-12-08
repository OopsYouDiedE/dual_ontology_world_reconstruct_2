extends WorldRuleSystem
class_name DryPlateExposureRule
## Resident rule M-02 (L4 · Matter & Set Theory — Silver-Halide Dry Plate 15s Double-Exposure Door).
## Wakes wherever any `dry_plate_source` or `plate_target_wall` stands.
## Zero-CSG atomic variant switching: capture an archetype on a blank dry plate (`capture_plate:<id>`),
## double-expose it onto a matching PlateTargetWall3D (`expose_plate:<id>`) for 15s, and recoat blank
## plates at a darkroom station (`recoat_plate:<id>`). Safely knocks back players caught inside the
## aperture when decay expires (`plate_truncated_<id>`).

signal plate_captured(source_id: String, kind: String)
signal plate_recoating_done(source_id: String)
signal wall_exposed(wall_id: String, duration: float)
signal wall_closed(wall_id: String, truncated: bool)

const RULE_ID := "M-02"
const TITLE_ZH := "银盐干版 · 叠拍造门"
const TITLE_EN := "Dry plate · 15s exposure door"
const TAGS := ["dry_plate_source", "plate_target_wall"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var sources: Array[DryPlateSource3D] = []
var walls: Array[PlateTargetWall3D] = []

var has_blank_plate := true
var loaded_kind := ""
var wall_decay_left: Dictionary = {} # wall_id -> float
var wall_truncated: Dictionary = {}  # wall_id -> bool
var truncation_count := 0

var sounds := true
var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_WORLD

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	sources.clear()
	walls.clear()
	has_blank_plate = true
	loaded_kind = ""
	wall_decay_left.clear()
	wall_truncated.clear()
	truncation_count = 0

	for n in nodes:
		if n is DryPlateSource3D:
			sources.append(n as DryPlateSource3D)
		elif n is PlateTargetWall3D:
			var w := n as PlateTargetWall3D
			walls.append(w)
			var wid := w.fact_id()
			wall_decay_left[wid] = 0.0
			wall_truncated[wid] = false

func reset_all() -> void:
	has_blank_plate = true
	loaded_kind = ""
	truncation_count = 0
	for w in walls:
		var wid := w.fact_id()
		wall_decay_left[wid] = 0.0
		wall_truncated[wid] = false
		w.set_exposure_visual(false, false)

func _find_source(sid: String) -> DryPlateSource3D:
	for s in sources:
		if s.fact_id() == sid:
			return s
	return null

func _find_wall(wid: String) -> PlateTargetWall3D:
	for w in walls:
		if w.fact_id() == wid:
			return w
	return null

func _player_node() -> Node3D:
	if host != null:
		var p := host.player()
		if p != null and is_instance_valid(p):
			return p
	return null

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("recoat_plate:"):
		return _act_recoat(action_id.substr(13))
	if action_id.begins_with("capture_plate:"):
		return _act_capture(action_id.substr(14))
	if action_id.begins_with("expose_plate:"):
		return _act_expose(action_id.substr(13))
	return false

func _act_recoat(sid: String) -> bool:
	var s := _find_source(sid)
	if s == null or not s.is_inside_tree() or not s.is_darkroom_station:
		return false
	has_blank_plate = true
	loaded_kind = ""
	_play(Sound.lamp_click(), s.global_position, -6.0)
	plate_recoating_done.emit(sid)
	return true

func _act_capture(sid: String) -> bool:
	var s := _find_source(sid)
	if s == null or not s.is_inside_tree() or s.is_darkroom_station:
		return false
	if not has_blank_plate:
		_play(Sound.thud(), s.global_position, -6.0)
		return true
	loaded_kind = s.kind_key()
	_play(Sound.latch(), s.global_position, -6.0)
	plate_captured.emit(sid, loaded_kind)
	return true

func _act_expose(wid: String) -> bool:
	var w := _find_wall(wid)
	if w == null or not w.is_inside_tree():
		return false
	if loaded_kind == "" or loaded_kind != w.accepts_key():
		_play(Sound.thud(), w.global_position, -6.0)
		return true
	has_blank_plate = false
	loaded_kind = ""
	wall_decay_left[wid] = w.exposure_duration
	wall_truncated[wid] = false
	w.set_exposure_visual(true, w.exposure_duration <= 3.0)
	_play(Sound.latch(), w.global_position, -5.0)
	wall_exposed.emit(wid, w.exposure_duration)
	return true

func step(delta: float) -> void:
	if suspended:
		return
	var p := _player_node()
	for w in walls:
		if not w.is_inside_tree():
			continue
		var wid := w.fact_id()
		var rem := float(wall_decay_left.get(wid, 0.0))
		if rem > 0.0:
			rem = maxf(0.0, rem - delta)
			wall_decay_left[wid] = rem
			if rem == 0.0:
				var trunc := false
				if p != null and w.contains_aperture_point(p.global_position):
					trunc = true
					wall_truncated[wid] = true
					truncation_count += 1
					if not w.eject_marker.is_empty():
						p.global_position = w.resolve_eject_position(p.global_position)
						if p is CharacterBody3D:
							(p as CharacterBody3D).velocity = Vector3.ZERO
				w.set_exposure_visual(false, false)
				_play(Sound.thud(), w.global_position, -4.0)
				wall_closed.emit(wid, trunc)
			else:
				w.set_exposure_visual(true, rem <= 3.0)

func facts() -> Dictionary:
	var out := {}
	var any_open := false
	out["dry_plate_loaded"] = (loaded_kind != "")
	out["dry_plate_kind"] = loaded_kind
	out["debt_m02"] = truncation_count
	for w in walls:
		var wid := w.fact_id()
		var rem := float(wall_decay_left.get(wid, 0.0))
		if rem > 0.0:
			any_open = true
		out["plate_wall_open_" + wid] = (rem > 0.0)
		out["plate_decay_left_" + wid] = rem
		out["plate_truncated_" + wid] = bool(wall_truncated.get(wid, false))
	out["unfixed_plate_active"] = any_open
	return out

func capture() -> Dictionary:
	return {
		"has_blank_plate": has_blank_plate,
		"loaded_kind": loaded_kind,
		"wall_decay_left": wall_decay_left.duplicate(),
		"wall_truncated": wall_truncated.duplicate(),
		"truncation_count": truncation_count,
	}

func restore(snap: Dictionary) -> void:
	has_blank_plate = bool(snap.get("has_blank_plate", true))
	loaded_kind = str(snap.get("loaded_kind", ""))
	wall_decay_left = (snap.get("wall_decay_left", {}) as Dictionary).duplicate()
	wall_truncated = (snap.get("wall_truncated", {}) as Dictionary).duplicate()
	truncation_count = int(snap.get("truncation_count", 0))

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_sources := {}
	var source_kinds := {}
	var has_darkroom := false
	for s in sources:
		out.append_array(s.rule_warnings())
		var sid := s.fact_id()
		if seen_sources.has(sid):
			out.append("M-02: duplicate DryPlateSource3D source_id '%s'." % sid)
		seen_sources[sid] = true
		if s.is_darkroom_station:
			has_darkroom = true
		else:
			source_kinds[s.kind_key()] = true

	var seen_walls := {}
	for w in walls:
		out.append_array(w.rule_warnings())
		var wid := w.fact_id()
		if seen_walls.has(wid):
			out.append("M-02: duplicate PlateTargetWall3D wall_id '%s'." % wid)
		seen_walls[wid] = true
		var ak := w.accepts_key()
		if ak != "" and not source_kinds.has(ak):
			out.append("M-02: PlateTargetWall3D '%s' accepts kind '%s' but no matching DryPlateSource3D exists." % [w.name, ak])

	if not walls.is_empty() and not has_darkroom:
		out.append("M-02: level has PlateTargetWall3D but no darkroom recoating station (DryPlateSource3D with is_darkroom_station=true).")
	return out

func describe() -> String:
	return "plate=%s blank=%s trunc=%d" % [loaded_kind if loaded_kind != "" else "NONE", str(has_blank_plate), truncation_count]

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
