class_name Level3NarratorController
extends Node
## Level 3 Narrator Controller ("Commissary Blackout / 补给站停电潮旁白").
## Modeled cleanly on WakeNarratorController.gd:
## - Reads `res://levels/whitebox/1-3/audio/vo/vo_manifest.json` when available, with built-in
##   fallback beat definitions and graceful subtitle-only fallback when `.ogg` files are absent.
## - Manages beat-once playback, P1/P2 priority arbitration with P1 scene-sync preemption,
##   global MIN_VO_GAP pacing, SFX silence windows, dark-shift muting, and audio ducking hooks.

const VO_DIR := "res://levels/whitebox/1-3/audio/vo/"
const MANIFEST_PATH := VO_DIR + "vo_manifest.json"
const SPEAKER_LABEL := "旁白"
const VOICE_BUS := "L3Voice"

const PRIORITY_P1 := 1
const PRIORITY_P2 := 2

const PRESENTER_PRIORITY_P1 := 2
const PRESENTER_PRIORITY_P2 := 1

const MIN_VO_GAP := 0.8

const BEAT_ARRIVAL_BLACKOUT: StringName = &"l3_01_arrival_blackout"
const BEAT_TAR_RISING: StringName = &"l3_02_tar_rising"
const BEAT_FIRST_RATION: StringName = &"l3_03_first_ration"
const BEAT_DEEP_DARK_FLICKER: StringName = &"l3_04_deep_dark_flicker"
const BEAT_SHELTER_DASH: StringName = &"l3_05_shelter_dash"
const BEAT_LATCH_SEALED: StringName = &"l3_06_latch_sealed"

const FALLBACK_BEATS := {
	&"l3_01_arrival_blackout": {
		"filename": "vo_l3_01_arrival_blackout.ogg",
		"priority": PRIORITY_P1,
		"en": "Welcome to the commissary: four rations required, one shelter door waiting to the west, and a power grid clearly drafted by an optimist. Do try to shop briskly, Detective.",
		"zh": "欢迎来到配给库：四份配给缺一不可，西侧一扇庇护所大门静候光临，外加一套显然由乐天派设计的电网。采购的时候手脚麻利点吧，侦探。",
	},
	&"l3_02_tar_rising": {
		"filename": "vo_l3_02_tar_rising.ogg",
		"priority": PRIORITY_P2,
		"en": "Black tar is welling up through the floor seams now, thick as ink and twice as persistent. Whatever the building is digesting down here, I doubt it has dietary restrictions.",
		"zh": "黑焦油正从地板缝里咕嘟往上涌，浓得像墨汁，还比墨汁缠人一倍。不管这栋楼在底下消化什么，我猜它都不挑食。",
	},
	&"l3_03_first_ration": {
		"filename": "vo_l3_03_first_ration.ogg",
		"priority": PRIORITY_P1,
		"en": "One ration secured, three more scattered through the aisles. Nothing says distinguished nineteenth-century sleuthing quite like scavenging tinned supplies before the lights give out.",
		"zh": "一份配给到手，还有三份散在货架过道里。没有什么比赶在停电前抢收罐头更能彰显体面的世纪末侦探风范了。",
	},
	&"l3_04_deep_dark_flicker": {
		"filename": "vo_l3_04_deep_dark_flicker.ogg",
		"priority": PRIORITY_P1,
		"en": "There go the overhead circuits, snapping off zone by zone like impatient ushers. If you linger in the dark now, Detective, the floor itself may decide to withdraw its support.",
		"zh": "顶灯回路开始逐区啪嗒熄灭，活像不耐烦的剧场引座员。这会儿要是还赖在暗处，侦探，连脚下的地板都可能撤回对你的支持。",
	},
	&"l3_05_shelter_dash": {
		"filename": "vo_l3_05_shelter_dash.ogg",
		"priority": PRIORITY_P1,
		"en": "Pockets full, lights dying at your heels, and the shelter beacon glowing green to the west. Run, Detective—graceful dignity can wait until morning.",
		"zh": "兜里塞满，灯光紧追在脚后跟后面熄灭，西侧庇护所的信标已经亮绿。跑吧，侦探——从容体面可以留到明天早上再说。",
	},
	&"l3_06_latch_sealed": {
		"filename": "vo_l3_06_latch_sealed.ogg",
		"priority": PRIORITY_P1,
		"en": "The north-wall latch slammed home, locking the blackness and the rising tar outside. Four rations, one stubborn lamp, and a whole night left to survive. Well played—for now.",
		"zh": "北墙门闩哐当落位，把漆黑与上涨的焦油一并挡在门外。四份配给，一盏倔强的灯，还有一整夜要熬过去。干得漂亮——至少眼下如此。",
	},
}

var speaker_label: String = SPEAKER_LABEL

var _level: Node = null
var _dialogue_presenter: Node = null
var _audio_ctrl: Node = null

var _beats: Dictionary = {}
var _stream_cache: Dictionary = {}
var _played_beats: Dictionary = {}

var _elapsed_time: float = 0.0
var _last_vo_end_time: float = -MIN_VO_GAP
var _sfx_silence_until: float = 0.0
var _dark_shift_muted: bool = false

var _is_vo_playing: bool = false
var _current_beat_id: StringName = &""
var _current_priority: int = 0
var _vo_fallback_timer: float = 0.0
var _presenter_signals_active: bool = false

var _pending_delayed: Array[Dictionary] = []
var _deferred_p1_queue: Array[StringName] = []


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


func is_vo_playing() -> bool:
	return _is_vo_playing


func get_known_beats() -> Array[StringName]:
	if _beats.is_empty():
		_load_manifest()
	var out: Array[StringName] = []
	for k in _beats.keys():
		out.append(k as StringName)
	return out


func has_played_beat(beat_id: StringName) -> bool:
	return bool(_played_beats.get(beat_id, false))


func get_played_beats() -> Array[StringName]:
	var out: Array[StringName] = []
	for k in _played_beats.keys():
		if bool(_played_beats[k]):
			out.append(k as StringName)
	return out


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
	if _dark_shift_muted and prio >= PRIORITY_P2:
		return

	if delay_s > 0.0:
		for entry in _pending_delayed:
			if entry.get("beat_id", &"") == beat_id:
				return
		if prio == PRIORITY_P1:
			_preempt_stale_for_p1(beat_id)
		_pending_delayed.append({
			"beat_id": beat_id,
			"remaining": delay_s,
		})
		return

	_try_dispatch_beat(beat_id)


func notify_sfx_silence_window(duration_s: float) -> void:
	if duration_s <= 0.0:
		return
	_sfx_silence_until = maxf(_sfx_silence_until, _elapsed_time + duration_s)


func set_dark_shift_muted(muted: bool) -> void:
	_dark_shift_muted = muted
	if muted:
		_cancel_pending_p2_beats()
		if _is_vo_playing:
			_stop_active_vo(0.12)


func reset() -> void:
	_played_beats.clear()
	_pending_delayed.clear()
	_deferred_p1_queue.clear()

	_elapsed_time = 0.0
	_last_vo_end_time = -MIN_VO_GAP
	_sfx_silence_until = 0.0
	_dark_shift_muted = false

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

	if _is_vo_playing and _vo_fallback_timer > 0.0:
		_vo_fallback_timer -= delta
		if _vo_fallback_timer <= 0.0:
			_vo_fallback_timer = 0.0
			_finish_vo_state()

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

	if not _deferred_p1_queue.is_empty() and not _dark_shift_muted:
		var next_p1: StringName = _deferred_p1_queue[0]
		if _played_beats.has(next_p1):
			_deferred_p1_queue.remove_at(0)
		elif _can_play_p1_now():
			_deferred_p1_queue.remove_at(0)
			_dispatch_now(next_p1)


func _try_dispatch_beat(beat_id: StringName) -> void:
	if beat_id == &"" or not _beats.has(beat_id) or _played_beats.has(beat_id):
		return

	var prio := _get_beat_priority(beat_id)

	if prio == PRIORITY_P1:
		_preempt_stale_for_p1(beat_id)
		if _can_play_p1_now():
			_dispatch_now(beat_id)
		else:
			_deferred_p1_queue.clear()
			_deferred_p1_queue.append(beat_id)
		return

	# P2 reactive banter: never interrupts active VO, respects silence window and MIN_VO_GAP.
	if _dark_shift_muted:
		return
	if _elapsed_time < _sfx_silence_until:
		return
	if _is_vo_playing:
		return
	if not _deferred_p1_queue.is_empty():
		return
	if (_elapsed_time - _last_vo_end_time) < MIN_VO_GAP:
		return

	_dispatch_now(beat_id)


func _can_play_p1_now() -> bool:
	if _dark_shift_muted:
		return false
	if _elapsed_time < _sfx_silence_until:
		return false
	return true


func _preempt_stale_for_p1(incoming_beat_id: StringName) -> void:
	_deferred_p1_queue.clear()
	if not _pending_delayed.is_empty():
		var kept: Array[Dictionary] = []
		for entry in _pending_delayed:
			if entry.get("beat_id", &"") == incoming_beat_id:
				kept.append(entry)
		_pending_delayed = kept
	if _is_vo_playing and _current_beat_id != incoming_beat_id:
		_stop_active_vo(0.0, true)


func _dispatch_now(beat_id: StringName) -> void:
	if not _beats.has(beat_id) or _played_beats.has(beat_id):
		return

	var data: Dictionary = _beats[beat_id]
	var prio: int = _get_beat_priority(beat_id)
	var presenter_prio: int = PRESENTER_PRIORITY_P1 if prio == PRIORITY_P1 else PRESENTER_PRIORITY_P2
	var caption_zh: String = String(data.get("zh", data.get("en", "")))
	var filename: String = String(data.get("filename", ""))

	if _is_vo_playing and prio == PRIORITY_P1:
		_stop_active_vo(0.0, true)

	var stream: AudioStream = _load_vo_stream(beat_id, filename)
	_played_beats[beat_id] = true
	_is_vo_playing = true
	_current_beat_id = beat_id
	_current_priority = prio
	_vo_fallback_timer = _estimate_vo_duration(stream, caption_zh)

	if is_instance_valid(_dialogue_presenter):
		if _dialogue_presenter.has_method("say_voiced"):
			var accepted = _dialogue_presenter.call(
				"say_voiced",
				beat_id,
				speaker_label,
				caption_zh,
				stream,
				VOICE_BUS,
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

	var candidates: Array[String] = []
	var stem := filename.strip_edges()
	if not stem.is_empty():
		if stem.ends_with(".ogg") or stem.ends_with(".wav"):
			stem = stem.get_basename()
		candidates.append(stem)
	var id_stem := String(beat_id).strip_edges()
	if not id_stem.is_empty() and not candidates.has(id_stem):
		candidates.append(id_stem)

	var stream: AudioStream = null
	for cand in candidates:
		stream = _try_load_audio_file(VO_DIR + cand + ".ogg", true)
		if stream != null:
			break
		stream = _try_load_audio_file(VO_DIR + cand + ".wav", false)
		if stream != null:
			break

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
	return clampf(2.2 + float(caption_zh.length()) * 0.12, 2.8, 5.5)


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


func _cancel_pending_p2_beats() -> void:
	if _pending_delayed.is_empty():
		return
	var kept: Array[Dictionary] = []
	for entry in _pending_delayed:
		var bid: StringName = entry.get("beat_id", &"") as StringName
		if _get_beat_priority(bid) == PRIORITY_P1:
			kept.append(entry)
	_pending_delayed = kept


func _get_beat_priority(beat_id: StringName) -> int:
	if not _beats.has(beat_id):
		return PRIORITY_P2
	var raw = (_beats[beat_id] as Dictionary).get("priority", PRIORITY_P2)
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

	for k in FALLBACK_BEATS.keys():
		_beats[k] = (FALLBACK_BEATS[k] as Dictionary).duplicate(true)

	var text := ""
	if FileAccess.file_exists(MANIFEST_PATH):
		text = FileAccess.get_file_as_string(MANIFEST_PATH)
	else:
		var abs_path := ProjectSettings.globalize_path(MANIFEST_PATH)
		if FileAccess.file_exists(abs_path):
			text = FileAccess.get_file_as_string(abs_path)
	if text.is_empty():
		return

	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return
	var root_dict := json.data as Dictionary
	var spk := String(root_dict.get("speaker_zh", root_dict.get("speaker", ""))).strip_edges()
	if not spk.is_empty():
		speaker_label = spk

	var lines = root_dict.get("lines", [])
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
