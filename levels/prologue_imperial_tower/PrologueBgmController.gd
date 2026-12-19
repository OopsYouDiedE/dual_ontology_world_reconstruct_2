class_name PrologueBgmController
extends Node
## Adaptive 3-stem equal-power BGM controller for the Chongqing 10-segment Prologue spine.
##
## Loads alley, skybridge, and bridge_tower looping WAV stems on bus &"Music" (with
## InteractionCues-style _resolve_bus fallback & headless/editor guard), starts all 3
## players at exact 0.0 sync, and maps the player's world Vector3 along S1..S10 to
## equal-power smootherstep crossfade gains (g1^2 + g2^2 + g3^2 = 1, tau = 0.85s).

const STEM_ALLEY_PATH := "res://assets/audio/prologue/prologue_bgm_alley_loop.wav"
const STEM_SKYBRIDGE_PATH := "res://assets/audio/prologue/prologue_bgm_skybridge_loop.wav"
const STEM_BRIDGE_TOWER_PATH := "res://assets/audio/prologue/prologue_bgm_bridge_tower_loop.wav"

const PREFERRED_BUS := &"Music"
const CROSSFADE_TAU_SEC := 0.85
const SILENCE_DB := -80.0
const MIN_LINEAR_GAIN := 0.0001

## Equal-power crossfade bands along normalized spine progress u in [0.0, 1.0]:
## - Alley (S1..S3): u <= 0.25
## - Alley -> Skybridge crossfade (S3..S5): u in [0.25, 0.45]
## - Skybridge (S5..S7): u in [0.45, 0.65]
## - Skybridge -> Bridge/Tower crossfade (S7..S9): u in [0.65, 0.85]
## - Bridge/Tower (S9..S10): u >= 0.85
const XFADE_12_START := 0.25
const XFADE_12_END := 0.45
const XFADE_23_START := 0.65
const XFADE_23_END := 0.85

## Default 10-segment Chongqing prologue spine anchors (S1..S10, 11 polyline vertices).
const DEFAULT_SPINE_WAYPOINTS: PackedVector3Array = [
	Vector3(0.0, 0.0, -2.5),     # S1 start: Stepped alley spawn
	Vector3(0.0, 2.4, -18.0),    # S2: Que'er window ledge
	Vector3(0.0, 5.4, -36.0),    # S3: Upper alley / overpass
	Vector3(0.0, 5.4, -44.0),    # S4: Archway 90° turn
	Vector3(24.0, 5.6, -44.0),   # S5: Lower Imperial Avenue
	Vector3(52.0, 5.9, -44.0),   # S6: Baixiang skybridge window approach
	Vector3(68.0, 6.0, -44.0),   # S7: Press Pavilion
	Vector3(96.0, 6.8, -44.0),   # S8: Ceremonial Bridge west
	Vector3(127.0, 8.0, -44.0),  # S9: Ceremonial Bridge east / forecourt entry
	Vector3(158.0, 8.0, -44.0),  # S10 approach: Forecourt plaza
	Vector3(175.0, 8.0, -44.0),  # S10: Imperial Tower gate
]

@export var base_volume_db: float = -6.0
@export var player_node_path: NodePath
@export var spine_waypoints: PackedVector3Array = DEFAULT_SPINE_WAYPOINTS

var _players: Array[AudioStreamPlayer] = []
var _player_node: Node3D = null
var _segment_lengths: PackedFloat32Array = PackedFloat32Array()
var _total_spine_length: float = 0.0

var _spine_progress: float = 0.0
var _current_gains: Vector3 = Vector3(1.0, 0.0, 0.0)
var _target_gains: Vector3 = Vector3(1.0, 0.0, 0.0)
var _audio_active: bool = false
var _loaded_stem_count: int = 0
var _last_tracked_pos: Vector3 = Vector3(INF, INF, INF)


static func _resolve_bus(preferred: StringName) -> StringName:
	if AudioServer.get_bus_index(preferred) != -1:
		return preferred
	return &"Master"


static func _is_audio_disabled() -> bool:
	return Engine.is_editor_hint() or DisplayServer.get_name() == "headless"


static func smootherstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.00001), 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


func _ready() -> void:
	_rebuild_spine_metrics()
	_resolve_player_node()
	_setup_stems()
	if is_instance_valid(_player_node):
		_last_tracked_pos = _player_node.global_position
		_spine_progress = compute_spine_progress(_last_tracked_pos)
		_target_gains = compute_equal_power_gains(_spine_progress)
		_current_gains = _target_gains
	_apply_gains_to_players()


func _process(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	var pos := _get_tracked_world_position()
	if pos.distance_squared_to(_last_tracked_pos) > 0.0004:
		_last_tracked_pos = pos
		_spine_progress = compute_spine_progress(pos)
		_target_gains = compute_equal_power_gains(_spine_progress)
	if _current_gains.distance_squared_to(_target_gains) < 1e-8:
		if _current_gains != _target_gains:
			_current_gains = _target_gains
			_apply_gains_to_players()
		return

	# Smooth gains with tau = 0.85s and re-normalize onto unit sphere so g1^2 + g2^2 + g3^2 == 1.
	var alpha := 1.0 - exp(-delta / CROSSFADE_TAU_SEC)
	var blended := _current_gains.lerp(_target_gains, alpha)
	_current_gains = _normalize_equal_power(blended)
	_apply_gains_to_players()


## Explicitly binds the tracked player node (called by PrologueImperialTower wiring).
func _exit_tree() -> void:
	for player in _players:
		if is_instance_valid(player):
			player.stop()
	_players.clear()
	_player_node = null
	_audio_active = false


func set_player_node(node: Node3D, snap_gains: bool = true) -> void:
	_player_node = node
	if is_instance_valid(_player_node):
		_last_tracked_pos = _player_node.global_position
		_spine_progress = compute_spine_progress(_player_node.global_position)
		_target_gains = compute_equal_power_gains(_spine_progress)
		if snap_gains:
			_current_gains = _target_gains
			_apply_gains_to_players()
	else:
		_last_tracked_pos = Vector3(INF, INF, INF)


## Updates spine waypoints at runtime if a level supplies custom S1..S10 anchors.
func set_spine_waypoints(waypoints: PackedVector3Array) -> void:
	if waypoints.size() < 2:
		return
	spine_waypoints = waypoints
	_rebuild_spine_metrics()
	_last_tracked_pos = Vector3(INF, INF, INF)
	if is_instance_valid(_player_node):
		_spine_progress = compute_spine_progress(_player_node.global_position)
		_target_gains = compute_equal_power_gains(_spine_progress)


## Projects world_pos onto the S1..S10 polyline and returns normalized progress in [0.0, 1.0].
func compute_spine_progress(world_pos: Vector3) -> float:
	if not world_pos.is_finite() or spine_waypoints.size() < 2 or _total_spine_length <= 0.001:
		return 0.0
	var best_dist_sq := INF
	var best_arc_len := 0.0
	var accum_len := 0.0

	for i in range(spine_waypoints.size() - 1):
		var a := spine_waypoints[i]
		var b := spine_waypoints[i + 1]
		var ab := b - a
		var seg_len_sq := ab.length_squared()
		var seg_len := _segment_lengths[i] if i < _segment_lengths.size() else sqrt(seg_len_sq)
		var t := 0.0
		if seg_len_sq > 1e-6:
			t = clampf((world_pos - a).dot(ab) / seg_len_sq, 0.0, 1.0)
		var proj := a + ab * t
		var diff := world_pos - proj
		var d_sq := diff.x * diff.x + (diff.y * 1.5) * (diff.y * 1.5) + diff.z * diff.z
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best_arc_len = accum_len + seg_len * t
		accum_len += seg_len

	return clampf(best_arc_len / _total_spine_length, 0.0, 1.0)


## Maps normalized spine progress u in [0.0, 1.0] to equal-power gains (g1, g2, g3)
## satisfying g1^2 + g2^2 + g3^2 = 1.0 everywhere.
static func compute_equal_power_gains(u: float) -> Vector3:
	if not is_finite(u):
		return Vector3(1.0, 0.0, 0.0)
	var clamped_u := clampf(u, 0.0, 1.0)
	if clamped_u <= XFADE_12_START:
		return Vector3(1.0, 0.0, 0.0)
	if clamped_u < XFADE_12_END:
		var t12 := smootherstep(XFADE_12_START, XFADE_12_END, clamped_u)
		var theta12 := t12 * PI * 0.5
		return Vector3(cos(theta12), sin(theta12), 0.0)
	if clamped_u <= XFADE_23_START:
		return Vector3(0.0, 1.0, 0.0)
	if clamped_u < XFADE_23_END:
		var t23 := smootherstep(XFADE_23_START, XFADE_23_END, clamped_u)
		var theta23 := t23 * PI * 0.5
		return Vector3(0.0, cos(theta23), sin(theta23))
	return Vector3(0.0, 0.0, 1.0)


func evaluate_gains_for_position(world_pos: Vector3) -> Vector3:
	return compute_equal_power_gains(compute_spine_progress(world_pos))


func get_current_gains() -> Vector3:
	return _current_gains


func get_spine_progress() -> float:
	return _spine_progress


func qa_get_audio_state() -> Dictionary:
	var power_sum := _current_gains.x * _current_gains.x + _current_gains.y * _current_gains.y + _current_gains.z * _current_gains.z
	return {
		"audio_active": _audio_active,
		"loaded_stem_count": _loaded_stem_count,
		"spine_progress": _spine_progress,
		"gains": _current_gains,
		"target_gains": _target_gains,
		"equal_power_sum": power_sum,
		"bus": String(_resolve_bus(PREFERRED_BUS)),
	}


func _setup_stems() -> void:
	for old_player in _players:
		if is_instance_valid(old_player):
			remove_child(old_player)
			old_player.queue_free()
	_players.clear()
	_loaded_stem_count = 0
	_audio_active = not _is_audio_disabled()
	if not _audio_active:
		return

	var bus_name := _resolve_bus(PREFERRED_BUS)
	var specs: Array[Dictionary] = [
		{"name": "BgmStem_Alley", "path": STEM_ALLEY_PATH},
		{"name": "BgmStem_Skybridge", "path": STEM_SKYBRIDGE_PATH},
		{"name": "BgmStem_BridgeTower", "path": STEM_BRIDGE_TOWER_PATH},
	]

	for spec in specs:
		var player := AudioStreamPlayer.new()
		player.name = String(spec["name"])
		player.bus = bus_name
		player.volume_db = SILENCE_DB
		var path := String(spec["path"])
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream != null:
				stream = _ensure_wav_looping(stream)
				player.stream = stream
				_loaded_stem_count += 1
		else:
			push_warning("[PrologueBgmController] Pending BGM stem not found: %s" % path)
		add_child(player)
		_players.append(player)

	# Start all 3 stems together at exact 0.0 sync.
	for player in _players:
		if player.stream != null:
			player.play(0.0)


func _ensure_wav_looping(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav = wav.duplicate() as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = -1
			return wav
	return stream


func _apply_gains_to_players() -> void:
	if _players.size() != 3:
		return
	for i in range(3):
		var player := _players[i]
		if not is_instance_valid(player):
			continue
		var g := clampf(_current_gains[i], 0.0, 1.0)
		var target_db := SILENCE_DB if g <= MIN_LINEAR_GAIN else base_volume_db + linear_to_db(g)
		if absf(player.volume_db - target_db) > 0.01:
			player.volume_db = target_db


func _rebuild_spine_metrics() -> void:
	_segment_lengths.clear()
	_total_spine_length = 0.0
	if spine_waypoints.size() < 2:
		return
	for i in range(spine_waypoints.size() - 1):
		var seg_len := spine_waypoints[i].distance_to(spine_waypoints[i + 1])
		_segment_lengths.append(seg_len)
		_total_spine_length += seg_len


func _resolve_player_node() -> void:
	if not player_node_path.is_empty():
		var node := get_node_or_null(player_node_path)
		if node is Node3D:
			_player_node = node as Node3D
			return
	var parent := get_parent()
	if parent != null:
		var chars := parent.get_node_or_null("Characters")
		if chars != null:
			var detective := chars.get_node_or_null("DetectiveRig")
			if detective is Node3D:
				_player_node = detective as Node3D


func _get_tracked_world_position() -> Vector3:
	if is_instance_valid(_player_node):
		return _player_node.global_position
	var vp := get_viewport()
	if vp != null:
		var cam := vp.get_camera_3d()
		if is_instance_valid(cam):
			return cam.global_position
	return spine_waypoints[0] if not spine_waypoints.is_empty() else Vector3.ZERO


static func _normalize_equal_power(v: Vector3) -> Vector3:
	var clamped := Vector3(maxf(v.x, 0.0), maxf(v.y, 0.0), maxf(v.z, 0.0))
	var norm := clamped.length()
	if norm <= 1e-6:
		return Vector3(1.0, 0.0, 0.0)
	return clamped / norm
