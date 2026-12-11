class_name Level2NarratorController
extends Node
## Level 2 Narrator Controller ("Dry Sarcastic Narrator / 复盘嘲讽旁白").
## Modeled on WakeNarratorController.gd: reads `res://levels/whitebox/1-2/audio/vo/vo_manifest.json`,
## supports beat-once playback, P1/P2 priority arbitration with P1 preemption, global MIN_VO_GAP pacing,
## graceful subtitle-only fallback when `.ogg` audio files are not yet present, and UnifiedDialoguePresenter integration.

const VO_DIR := "res://levels/whitebox/1-2/audio/vo/"
const MANIFEST_PATH := VO_DIR + "vo_manifest.json"
const SPEAKER_LABEL := "旁白"
var speaker_label: String = SPEAKER_LABEL
const DEFAULT_VOICE_BUS := "L2Voice"

# Internal semantic tiers (P1 mainline > P2 reactive commentary).
const PRIORITY_P1 := 1
const PRIORITY_P2 := 2

# UnifiedDialoguePresenter.say_voiced treats higher numeric priority as higher precedence.
const PRESENTER_PRIORITY_P1 := 2
const PRESENTER_PRIORITY_P2 := 1

const MIN_VO_GAP := 0.65
const P2_BUFFER_TTL_S := 12.0

# Built-in fallback table mirroring vo_manifest.json in case the JSON or .ogg files are absent.
const FALLBACK_BEATS := {
	&"l2_01_arrival": {
		"filename": "vo_l2_01_arrival.ogg",
		"priority": PRIORITY_P1,
		"en": "Welcome to the Center Survey Hall, Detective. The building's architects left the floor plan in pieces—evidently assuming someone with your pedigree would enjoy reassembling a wing by hand.",
		"zh": "欢迎来到中心测绘厅，侦探。这栋楼的建筑师把平面图拆得七零八落——显然是笃定像您这样的大侦探乐意亲手把整片翼楼拼回去。",
	},
	&"l2_02_board_open": {
		"filename": "vo_l2_02_board_open.ogg",
		"priority": PRIORITY_P1,
		"en": "Ah, the survey console. Move a room on the board and the masonry outside dutifully obeys. Try not to drop a hallway on your own shoes.",
		"zh": "啊，测绘拼图台。在沙盘上挪动一间屋子，外头的砖石就会老老实实照办。尽量别把走廊砸自己脚背上。",
	},
	&"l2_03_landmark_unlock": {
		"filename": "vo_l2_03_landmark_unlock.ogg",
		"priority": PRIORITY_P1,
		"en": "Another copper blueprint recovered from the outer wings. The puzzle grows more elaborate, and our detective's confidence remains blissfully undisturbed.",
		"zh": "又从外围翼室寻回一张蓝图铜版。谜题越发繁复，而我们大侦探的自信依旧稳如磐石。",
	},
	&"l2_04_tar_damp_warning": {
		"filename": "vo_l2_04_tar_damp_warning.ogg",
		"priority": PRIORITY_P2,
		"en": "Notice the damp creeping along the outer baseboards? The black tar cycle is well past ten minutes. Fortunately, this central hall is a fixed-point shelter—for now.",
		"zh": "注意到外围房间墙脚渗出的潮气了吗？黑焦油循环早已过半。好在中心测绘厅是不动点庇护所——至少眼下还是。",
	},
	&"l2_05_light_bridge": {
		"filename": "vo_l2_05_light_bridge.ogg",
		"priority": PRIORITY_P1,
		"en": "A beam of light strikes the anchor, and thin air remembers how to be a bridge. Physics really is terribly polite when properly illuminated.",
		"zh": "光束落上锚点，稀薄的空气立刻想起了该如何充当桥梁。只要光线足够周到，物理学其实相当讲礼貌。",
	},
	&"l2_06_exit_descent": {
		"filename": "vo_l2_06_exit_descent.ogg",
		"priority": PRIORITY_P1,
		"en": "Power routed, light bridge solidified, and the Survey Tower unlocked. Downward we go, Detective—let us see what the commissary below has been hiding in the dark.",
		"zh": "电力贯通，光桥固化，终局测绘塔已然开启。继续下行吧，侦探——去瞧瞧下层配给室在黑暗里藏了些什么。",
	},
}

var _level: Node = null
var _dialogue_presenter: Node = null
var _audio_ctrl: Node = null
var _voice_bus: String = DEFAULT_VOICE_BUS

var _beats: Dictionary = {} # StringName -> Dictionary {filename, priority, en, zh}
var _stream_cache: Dictionary = {} # StringName -> AudioStream (or null if absent)
var _played_beats: Dictionary = {} # StringName -> bool

var _elapsed_time: float = 0.0
var _last_vo_end_time: float = -MIN_VO_GAP
var _sfx_silence_until: float = 0.0

var _is_vo_playing: bool = false
var _current_beat_id: StringName = &""
var _current_priority: int = 0
var _vo_fallback_timer: float = 0.0
var _presenter_signals_active: bool = false

# Delayed beat queue: Array of { "beat_id": StringName, "remaining": float }
var _pending_delayed: Array[Dictionary] = []
# Deferred P1 queue when blocked by SFX silence window (latest P1 supersedes stale entries).
var _deferred_p1_queue: Array[StringName] = []
# Soft-buffered P2 queue with 3.5s TTL so critical reactive lines (e.g. tar damp warning) are not swallowed by active P1.
var _deferred_p2_queue: Array[Dictionary] = []


func set_speaker_label(lbl: String) -> void:
	if not lbl.is_empty():
		speaker_label = lbl


func setup(level: Node, dialogue_presenter: Node, audio_ctrl: Node = null) -> void:
	_disconnect_presenter_signals()
	_level = level
	_dialogue_presenter = dialogue_presenter
	_audio_ctrl = audio_ctrl
	_connect_presenter_signals()
	_load_manifest()
	reset()


func has_played(beat_id: StringName) -> bool:
	return _played_beats.has(beat_id)


func is_vo_playing() -> bool:
	return _is_vo_playing or not _deferred_p1_queue.is_empty()


func trigger_beat(beat_id: StringName, delay_s: float = 0.0) -> void:
	if beat_id == &"":
		return
	if _beats.is_empty():
		_load_manifest()
	if not _beats.has(beat_id):
		return
	if _played_beats.has(beat_id):
		return

	var prio := _get_beat_priority(beat_id)

	if delay_s > 0.0:
		for entry in _pending_delayed:
			if entry.get("beat_id", &"") == beat_id:
				return
		_pending_delayed.append({
			"beat_id": beat_id,
			"remaining": delay_s,
		})
		return

	_try_dispatch_beat(beat_id)


## Scene-state cleanup: cancel unstarted queued beats when stale, without ever cutting off
## an actively playing sentence mid-word unless force_interrupt is explicitly requested.
func cancel_or_skip_beats(beat_ids: Array[StringName], mark_played: bool = true, fade_s: float = 0.15, force_interrupt: bool = false) -> void:
	if beat_ids.is_empty():
		return
	var target_set: Dictionary = {}
	for bid in beat_ids:
		target_set[bid] = true
		if mark_played:
			_played_beats[bid] = true
	if not _pending_delayed.is_empty():
		var kept_d: Array[Dictionary] = []
		for entry in _pending_delayed:
			if not target_set.has(entry.get("beat_id", &"") as StringName):
				kept_d.append(entry)
		_pending_delayed = kept_d
	if not _deferred_p1_queue.is_empty():
		var kept_p1: Array[StringName] = []
		for bid in _deferred_p1_queue:
			if not target_set.has(bid):
				kept_p1.append(bid)
		_deferred_p1_queue = kept_p1
	if not _deferred_p2_queue.is_empty():
		var kept_p2: Array[Dictionary] = []
		for entry in _deferred_p2_queue:
			if not target_set.has(entry.get("beat_id", &"") as StringName):
				kept_p2.append(entry)
		_deferred_p2_queue = kept_p2
	if force_interrupt and _is_vo_playing and target_set.has(_current_beat_id):
		_stop_active_vo(fade_s, true)


func notify_sfx_silence_window(duration_s: float) -> void:
	if duration_s <= 0.0:
		return
	_sfx_silence_until = maxf(_sfx_silence_until, _elapsed_time + duration_s)


func reset() -> void:
	_played_beats.clear()
	_pending_delayed.clear()
	_deferred_p1_queue.clear()
	_deferred_p2_queue.clear()

	_elapsed_time = 0.0
	_last_vo_end_time = -MIN_VO_GAP
	_sfx_silence_until = 0.0

	if _is_vo_playing:
		_stop_active_vo(0.0, true)
	else:
		_is_vo_playing = false
		_current_beat_id = &""
		_current_priority = 0
		_vo_fallback_timer = 0.0
		_set_audio_ducking(false)


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	_elapsed_time += delta

	# Fallback playback completion timer for presenters without VO signals or subtitle-only mode.
	if _is_vo_playing and _vo_fallback_timer > 0.0:
		_vo_fallback_timer -= delta
		if _vo_fallback_timer <= 0.0:
			_vo_fallback_timer = 0.0
			_finish_vo_state()

	# Tick delayed beats.
	if not _pending_delayed.is_empty():
		var ready_beats: Array[StringName] = []
		var remaining_list: Array[Dictionary] = []
		for entry in _pending_delayed:
			var rem: float = float(entry.get("remaining", 0.0)) - delta
			if rem <= 0.0:
				ready_beats.append(entry.get("beat_id", &"") as StringName)
			else:
				entry["remaining"] = rem
				remaining_list.append(entry)
		_pending_delayed = remaining_list
		for bid in ready_beats:
			_try_dispatch_beat(bid)

	# Tick P2 soft-buffer TTLs (3.5s window prevents critical reactive lines from being swallowed).
	if not _deferred_p2_queue.is_empty():
		var kept_p2: Array[Dictionary] = []
		for entry in _deferred_p2_queue:
			var bid: StringName = entry.get("beat_id", &"") as StringName
			var ttl: float = float(entry.get("ttl", 0.0)) - delta
			if ttl > 0.0 and not _played_beats.has(bid):
				entry["ttl"] = ttl
				kept_p2.append(entry)
		_deferred_p2_queue = kept_p2

	# Flush deferred P1 beats as soon as SFX silence window clears.
	if not _deferred_p1_queue.is_empty():
		var next_p1: StringName = _deferred_p1_queue[0]
		if _played_beats.has(next_p1):
			_deferred_p1_queue.remove_at(0)
		elif _can_play_p1_now():
			_deferred_p1_queue.remove_at(0)
			_dispatch_now(next_p1)
	elif not _deferred_p2_queue.is_empty() and _can_play_p2_now():
		var next_p2_entry: Dictionary = _deferred_p2_queue[0]
		_deferred_p2_queue.remove_at(0)
		var next_p2: StringName = next_p2_entry.get("beat_id", &"") as StringName
		if not _played_beats.has(next_p2):
			_dispatch_now(next_p2)


func _try_dispatch_beat(beat_id: StringName) -> void:
	if beat_id == &"" or not _beats.has(beat_id) or _played_beats.has(beat_id):
		return

	var prio := _get_beat_priority(beat_id)

	if prio == PRIORITY_P1:
		# Never hard-cut an already playing P1 narration mid-sentence; queue sequentially instead.
		_preempt_stale_for_p1(beat_id)
		if _can_play_p1_now():
			_dispatch_now(beat_id)
		elif not _deferred_p1_queue.has(beat_id):
			_deferred_p1_queue.append(beat_id)
		return

	# P2 reactive commentary: never interrupts P1 or active VO, respects SFX silence and MIN_VO_GAP;
	# if momentarily blocked, soft-buffer with 3.5s TTL instead of dropping immediately.
	if not _can_play_p2_now():
		_enqueue_deferred_p2(beat_id)
		return

	_dispatch_now(beat_id)


func _can_play_p2_now() -> bool:
	if _elapsed_time < _sfx_silence_until:
		return false
	if _is_vo_playing:
		return false
	if not _deferred_p1_queue.is_empty():
		return false
	if (_elapsed_time - _last_vo_end_time) < MIN_VO_GAP:
		return false
	return true


func _enqueue_deferred_p2(beat_id: StringName) -> void:
	if beat_id == &"" or _played_beats.has(beat_id):
		return
	for entry in _deferred_p2_queue:
		if entry.get("beat_id", &"") == beat_id:
			entry["ttl"] = maxf(float(entry.get("ttl", 0.0)), P2_BUFFER_TTL_S)
			return
	_deferred_p2_queue.append({
		"beat_id": beat_id,
		"ttl": P2_BUFFER_TTL_S,
	})


func _can_play_p1_now() -> bool:
	if _elapsed_time < _sfx_silence_until:
		return false
	# Never interrupt any actively playing VO sentence mid-word; wait for completion.
	if _is_vo_playing:
		return false
	if (_elapsed_time - _last_vo_end_time) < MIN_VO_GAP:
		return false
	return true


func _preempt_stale_for_p1(incoming_beat_id: StringName) -> void:
	# Drop lower-priority unstarted P2 delayed beats, but NEVER cut an actively speaking sentence.
	if not _pending_delayed.is_empty():
		var kept: Array[Dictionary] = []
		for entry in _pending_delayed:
			var bid: StringName = entry.get("beat_id", &"") as StringName
			if bid == incoming_beat_id or _get_beat_priority(bid) == PRIORITY_P1:
				kept.append(entry)
		_pending_delayed = kept


func _resolve_voice_bus() -> String:
	if AudioServer.get_bus_index(_voice_bus) >= 0:
		return _voice_bus
	if AudioServer.get_bus_index("L1Voice") >= 0:
		return "L1Voice"
	return "Master"


func _dispatch_now(beat_id: StringName) -> void:
	if not _beats.has(beat_id) or _played_beats.has(beat_id):
		return

	var data: Dictionary = _beats[beat_id]
	var prio: int = _get_beat_priority(beat_id)
	var presenter_prio: int = PRESENTER_PRIORITY_P1 if prio == PRIORITY_P1 else PRESENTER_PRIORITY_P2
	var caption_zh: String = String(data.get("zh", data.get("en", "")))
	var filename: String = String(data.get("filename", ""))

	var stream: AudioStream = _load_vo_stream(beat_id, filename)
	_played_beats[beat_id] = true
	_is_vo_playing = true
	_current_beat_id = beat_id
	_current_priority = prio
	_vo_fallback_timer = _estimate_vo_duration(stream, caption_zh)

	if is_instance_valid(_dialogue_presenter):
		if _dialogue_presenter.has_method("say_voiced"):
			var accepted: Variant = _dialogue_presenter.call(
				"say_voiced",
				beat_id,
				speaker_label,
				caption_zh,
				stream,
				_resolve_voice_bus(),
				presenter_prio
			)
			if accepted is bool and not accepted:
				_vo_fallback_timer = 0.0
				_finish_vo_state()
				return
		elif _dialogue_presenter.has_method("say"):
			_dialogue_presenter.call("say", String(beat_id), speaker_label, caption_zh, "narrator")
		if stream != null and not _presenter_signals_active:
			_set_audio_ducking(true)
	else:
		_vo_fallback_timer = 0.0
		_finish_vo_state()


func _load_vo_stream(beat_id: StringName, filename: String) -> AudioStream:
	if _stream_cache.has(beat_id):
		return _stream_cache[beat_id] as AudioStream

	var stem := filename.strip_edges()
	if stem.is_empty():
		_stream_cache[beat_id] = null
		return null
	if stem.ends_with(".ogg") or stem.ends_with(".wav"):
		stem = stem.get_basename()

	var stream: AudioStream = _try_load_audio_file(VO_DIR + stem + ".ogg", true)
	if stream == null:
		stream = _try_load_audio_file(VO_DIR + stem + ".wav", false)

	_stream_cache[beat_id] = stream
	return stream


func _try_load_audio_file(res_path: String, is_ogg: bool) -> AudioStream:
	if ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is AudioStream:
			if res is AudioStreamOggVorbis:
				(res as AudioStreamOggVorbis).loop = false
			return res as AudioStream

	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null

	if is_ogg:
		var ogg := AudioStreamOggVorbis.load_from_file(abs_path)
		if ogg != null:
			ogg.loop = false
			return ogg
	else:
		var wav := AudioStreamWAV.load_from_file(abs_path)
		if wav != null:
			return wav
	return null


func _estimate_vo_duration(stream: AudioStream, caption_zh: String) -> float:
	if stream != null:
		var length_s := stream.get_length()
		if length_s > 0.1:
			return length_s + (1.2 if _presenter_signals_active else 0.15)
	return clampf(2.2 + float(caption_zh.length()) * 0.14, 3.0, 6.5)


func _stop_active_vo(fade_s: float = 0.0, clear_captions: bool = false) -> void:
	_is_vo_playing = false
	_current_beat_id = &""
	_current_priority = 0
	_vo_fallback_timer = 0.0
	_last_vo_end_time = _elapsed_time
	if is_instance_valid(_dialogue_presenter):
		if clear_captions and fade_s <= 0.0 and _dialogue_presenter.has_method("clear"):
			_dialogue_presenter.call("clear")
		elif _dialogue_presenter.has_method("stop_vo"):
			_dialogue_presenter.call("stop_vo", fade_s)
		elif _dialogue_presenter.has_method("stop_voice"):
			_dialogue_presenter.call("stop_voice")
		elif _dialogue_presenter.has_method("clear"):
			_dialogue_presenter.call("clear")
	_set_audio_ducking(false)


func _finish_vo_state() -> void:
	if not _is_vo_playing:
		return
	_is_vo_playing = false
	_current_beat_id = &""
	_current_priority = 0
	_vo_fallback_timer = 0.0
	_last_vo_end_time = _elapsed_time
	_set_audio_ducking(false)


func _get_beat_priority(beat_id: StringName) -> int:
	if not _beats.has(beat_id):
		return PRIORITY_P2
	var raw: Variant = (_beats[beat_id] as Dictionary).get("priority", PRIORITY_P2)
	if raw is int:
		return PRIORITY_P1 if raw <= PRIORITY_P1 else PRIORITY_P2
	if raw is float:
		return PRIORITY_P1 if int(raw) <= PRIORITY_P1 else PRIORITY_P2
	if raw is String:
		var up := (raw as String).strip_edges().to_upper()
		if up == "P1" or up == "1":
			return PRIORITY_P1
	return PRIORITY_P2


func _load_manifest() -> void:
	_beats.clear()
	_stream_cache.clear()
	_voice_bus = DEFAULT_VOICE_BUS

	for k in FALLBACK_BEATS.keys():
		_beats[k] = (FALLBACK_BEATS[k] as Dictionary).duplicate(true)

	var abs_path := ProjectSettings.globalize_path(MANIFEST_PATH)
	if not FileAccess.file_exists(abs_path):
		return
	var text := FileAccess.get_file_as_string(abs_path)
	if text.is_empty():
		return

	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return
	var manifest_dict := parsed as Dictionary
	var bus_name := String(manifest_dict.get("voice_bus", "")).strip_edges()
	if not bus_name.is_empty():
		_voice_bus = bus_name

	var lines: Variant = manifest_dict.get("lines", [])
	if not (lines is Array):
		return

	for item in lines:
		if not (item is Dictionary):
			continue
		var d := item as Dictionary
		var id_str := String(d.get("id", "")).strip_edges()
		if id_str.is_empty():
			continue
		_beats[StringName(id_str)] = d.duplicate(true)


func _connect_presenter_signals() -> void:
	_presenter_signals_active = false
	if not is_instance_valid(_dialogue_presenter):
		return
	var has_started := _dialogue_presenter.has_signal("vo_playback_started")
	var has_finished := _dialogue_presenter.has_signal("vo_playback_finished")
	if has_started and not _dialogue_presenter.is_connected("vo_playback_started", _on_vo_playback_started):
		_dialogue_presenter.connect("vo_playback_started", _on_vo_playback_started)
	if has_finished and not _dialogue_presenter.is_connected("vo_playback_finished", _on_vo_playback_finished):
		_dialogue_presenter.connect("vo_playback_finished", _on_vo_playback_finished)
	_presenter_signals_active = has_started and has_finished


func _disconnect_presenter_signals() -> void:
	if not is_instance_valid(_dialogue_presenter):
		return
	if _dialogue_presenter.has_signal("vo_playback_started") and _dialogue_presenter.is_connected("vo_playback_started", _on_vo_playback_started):
		_dialogue_presenter.disconnect("vo_playback_started", _on_vo_playback_started)
	if _dialogue_presenter.has_signal("vo_playback_finished") and _dialogue_presenter.is_connected("vo_playback_finished", _on_vo_playback_finished):
		_dialogue_presenter.disconnect("vo_playback_finished", _on_vo_playback_finished)
	_presenter_signals_active = false


func _on_vo_playback_started(_arg1: Variant = null, _arg2: Variant = null) -> void:
	_is_vo_playing = true
	_set_audio_ducking(true)


func _on_vo_playback_finished(arg1: Variant = null, _arg2: Variant = null) -> void:
	if arg1 != null and _current_beat_id != &"":
		var finished_id := StringName(String(arg1))
		if finished_id != &"" and finished_id != _current_beat_id:
			return
	_finish_vo_state()


func _set_audio_ducking(enabled: bool) -> void:
	if is_instance_valid(_audio_ctrl) and _audio_ctrl.has_method("set_vo_ducking"):
		_audio_ctrl.call("set_vo_ducking", enabled)
