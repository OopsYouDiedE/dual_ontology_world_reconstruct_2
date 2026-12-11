class_name WakeNarratorController
extends Node
## Level 1 English TTS Narrator Controller ("Dry Sarcastic Narrator / 复盘嘲讽旁白").
## Manages beat-once playback, P1/P2 priority arbitration with P1 scene-sync preemption,
## global MIN_VO_GAP pacing, SFX silence windows, dark-shift absolute muting, switch-spam
## banter, anti-stuck corridor soft guardrail, graceful caption-only fallback, and ducking signals.

const VO_DIR := "res://levels/whitebox/1-1/audio/vo/"
const MANIFEST_PATH := VO_DIR + "vo_manifest.json"
const SPEAKER_LABEL := "旁白"
var speaker_label: String = SPEAKER_LABEL
const VOICE_BUS := "L1Voice"

# Internal semantic tiers (P1 mainline > P2 reactive banter).
const PRIORITY_P1 := 1
const PRIORITY_P2 := 2

# UnifiedDialoguePresenter.say_voiced treats higher numeric priority as higher precedence.
const PRESENTER_PRIORITY_P1 := 2
const PRESENTER_PRIORITY_P2 := 1

const MIN_VO_GAP := 0.8
const MIN_P1_QUEUE_GAP := 0.15
const SWITCH_SPAM_WINDOW_S := 8.0
const SWITCH_SPAM_THRESHOLD := 3
const CORRIDOR_HINT_DELAY_S := 25.0

const BEAT_SWITCH_SPAM: StringName = &"switch_spam"
const BEAT_CORRIDOR_HINT: StringName = &"corridor_hint"

# Built-in fallback table mirroring vo_manifest.json in case the JSON cannot be read.
const FALLBACK_BEATS := {
	&"sleep_intro": {
		"filename": "vo_l1_01_sleep_intro.ogg",
		"priority": PRIORITY_P1,
		"en": "Last night, our celebrated detective arrived exhausted, turned off the ceiling light, and trusted a single bedside lamp to hold the room together. Truly, a masterclass in optimism.",
		"zh": "昨晚，我们这位大名鼎鼎的侦探疲惫归来，关了顶灯，指望一盏床头灯撑住整间屋子。真是盲目乐观的典范。",
	},
	&"wake_reveal": {
		"filename": "vo_l1_02_wake_reveal.ogg",
		"priority": PRIORITY_P1,
		"en": "By morning, the door, the window, and half the furniture had quietly resigned from reality. Still, our detective seemed genuinely surprised. Remarkable.",
		"zh": "到了今早，门、窗和半屋子家具都悄然辞职了。可咱们的侦探居然还一脸惊讶，真是难得。",
	},
	&"bedroom_dark_probe": {
		"filename": "vo_l1_03_bedroom_dark_probe.ogg",
		"priority": PRIORITY_P2,
		"en": "Ah, switching the light off again. Because trusting the dark worked out so splendidly last night.",
		"zh": "哦，又把灯关了。毕竟昨晚信任黑暗的结果可真是太辉煌了。",
	},
	&"vent_exit": {
		"filename": "vo_l1_04_vent_exit.ogg",
		"priority": PRIORITY_P1,
		"en": "Crawling through a dusty air duct like a common burglar. Dignity was never part of the detective's toolkit anyway.",
		"zh": "像个寻常窃贼一样钻过积灰的通风管。反正体面从来也不在侦探的工具箱里。",
	},
	&"look_back_seal": {
		"filename": "vo_l1_05_look_back_seal.ogg",
		"priority": PRIORITY_P2,
		"en": "Looking back won't bring the bedroom back, Detective. That case is already closed.",
		"zh": "回头看也变不回那间卧室的，侦探。那桩案子已经结案了。",
	},
	&"abyss_fall": {
		"filename": "vo_l1_06_abyss_fall.ogg",
		"priority": PRIORITY_P2,
		"en": "A bold investigative leap into nothingness. Sadly, gravity still refuses to cooperate with genius.",
		"zh": "纵身跃入虚无，好一番大胆勘察。可惜重力依然拒绝配合天才。",
	},
	&"switch_spam": {
		"filename": "vo_l1_07_switch_spam.ogg",
		"priority": PRIORITY_P2,
		"en": "Yes, keep flicking the switch, Detective. Surely the laws of reality will yield to impatience.",
		"zh": "对，接着狂按开关吧，侦探。现实法则肯定会向急性子屈服的。",
	},
	&"corridor_hint": {
		"filename": "vo_l1_08_corridor_hint.ogg",
		"priority": PRIORITY_P2,
		"en": "Staring at a brightly lit wall and expecting it to move. Truly, the finest investigative mind of the century.",
		"zh": "盯着一堵亮堂堂的墙指望它自己挪开。不愧是本世纪最顶尖的侦探头脑。",
	},
	&"bridge_aha": {
		"filename": "vo_l1_09_bridge_aha.ogg",
		"priority": PRIORITY_P1,
		"en": "Well, look at that. The detective finally noticed the furniture from last night was moonlighting as a bridge. Better late than never.",
		"zh": "哟，瞧瞧。侦探总算发现昨晚消失的家具正兼职当桥呢。晚悟总比不悟强。",
	},
	&"exit_cliffhanger": {
		"filename": "vo_l1_10_exit_cliffhanger.ogg",
		"priority": PRIORITY_P1,
		"en": "And so, with misplaced confidence, our detective opened the exit—only to discover the whole building was still waiting to be pieced together.",
		"zh": "于是，咱们的侦探带着莫名的自信推开了出口——却发现整栋楼都还等着重新拼装。",
	},
}

var _level: Node = null
var _dialogue_presenter: Node = null
var _audio_ctrl: Node = null

var _beats: Dictionary = {} # StringName -> Dictionary {filename, priority, en, zh, notes}
var _stream_cache: Dictionary = {} # StringName -> AudioStream (or null if absent)
var _played_beats: Dictionary = {} # StringName -> bool

var _elapsed_time: float = 0.0
var _last_vo_end_time: float = -MIN_VO_GAP
var _sfx_silence_until: float = 0.0
var _dark_shift_muted: bool = false

var _is_vo_playing: bool = false
var _current_beat_id: StringName = &""
var _current_priority: int = 0
var _vo_fallback_timer: float = 0.0
var _presenter_signals_active: bool = false

# Delayed beat queue: Array of { "beat_id": StringName, "remaining": float }
var _pending_delayed: Array[Dictionary] = []
# Deferred P1 queue when blocked by dark shift mute or SFX silence window (latest P1 supersedes stale entries).
var _deferred_p1_queue: Array[StringName] = []

# Switch-spam tracker (3 flips within 8.0s)
var _switch_flip_times: Array[float] = []

# Corridor anti-stuck soft guardrail (25.0s after clutter cleared if corridor never shifted)
var _corridor_shifted: bool = false
var _corridor_hint_armed: bool = false
var _corridor_hint_timer: float = 0.0


func is_vo_playing() -> bool:
	return _is_vo_playing


func set_speaker_label(lbl: String) -> void:
	if not lbl.is_empty():
		speaker_label = lbl


func setup(level: Node, dialogue_presenter: Node, audio_ctrl: Node) -> void:
	_disconnect_presenter_signals()
	_level = level
	_dialogue_presenter = dialogue_presenter
	_audio_ctrl = audio_ctrl
	_connect_presenter_signals()
	_load_manifest()
	reset()


func trigger_beat(beat_id: StringName, delay_s: float = 0.0) -> void:
	if beat_id == &"":
		return
	if _beats.is_empty():
		_load_manifest()
	if not _beats.has(beat_id):
		return
	if _played_beats.has(beat_id):
		return
	if _deferred_p1_queue.has(beat_id):
		return

	var prio := _get_beat_priority(beat_id)
	# During dark shift muting, P2 banter is discarded immediately.
	if _dark_shift_muted and prio >= PRIORITY_P2:
		return

	if delay_s > 0.0:
		for entry in _pending_delayed:
			if entry.get("beat_id", &"") == beat_id:
				return
		# Queue delayed beats without hard-cutting any currently playing VO.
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
		# Gently fade out P2 banter during dark shift, but never hard-cut an already-playing P1 mainline line
		# (e.g. vent_exit "Crawling through a dusty air duct..." when player flips corridor switch quickly).
		if _is_vo_playing and _current_priority >= PRIORITY_P2:
			_stop_active_vo(0.25)


func notify_switch_flipped() -> void:
	if _played_beats.has(BEAT_SWITCH_SPAM):
		return
	var cutoff := _elapsed_time - SWITCH_SPAM_WINDOW_S
	var kept: Array[float] = []
	for t in _switch_flip_times:
		if t >= cutoff:
			kept.append(t)
	kept.append(_elapsed_time)
	_switch_flip_times = kept
	if _switch_flip_times.size() >= SWITCH_SPAM_THRESHOLD:
		_switch_flip_times.clear()
		trigger_beat(BEAT_SWITCH_SPAM, 0.0)


func notify_clutter_cleared() -> void:
	if _corridor_shifted or _played_beats.has(BEAT_CORRIDOR_HINT):
		return
	_corridor_hint_armed = true
	_corridor_hint_timer = CORRIDOR_HINT_DELAY_S


func notify_main_light_changed(on: bool) -> void:
	if on:
		_remove_pending_delayed(&"bedroom_dark_probe")
		if _is_vo_playing and _current_beat_id == &"bedroom_dark_probe":
			_stop_active_vo(0.12)


func notify_corridor_shifted() -> void:
	_corridor_shifted = true
	_corridor_hint_armed = false
	_corridor_hint_timer = 0.0
	_remove_pending_delayed(BEAT_CORRIDOR_HINT)


func reset() -> void:
	_played_beats.clear()
	_pending_delayed.clear()
	_deferred_p1_queue.clear()
	_switch_flip_times.clear()

	_elapsed_time = 0.0
	_last_vo_end_time = -MIN_VO_GAP
	_sfx_silence_until = 0.0
	_dark_shift_muted = false

	_corridor_shifted = false
	_corridor_hint_armed = false
	_corridor_hint_timer = 0.0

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

	# Fallback playback completion timer for presenters without VO signals or stalled audio.
	if _is_vo_playing and _vo_fallback_timer > 0.0:
		_vo_fallback_timer -= delta
		if _vo_fallback_timer <= 0.0:
			_vo_fallback_timer = 0.0
			_finish_vo_state()

	# Tick anti-stuck soft guardrail for corridor light puzzle.
	if _corridor_hint_armed:
		if _corridor_shifted or _played_beats.has(BEAT_CORRIDOR_HINT):
			_corridor_hint_armed = false
			_corridor_hint_timer = 0.0
		else:
			_corridor_hint_timer -= delta
			if _corridor_hint_timer <= 0.0:
				_corridor_hint_armed = false
				_corridor_hint_timer = 0.0
				if _is_corridor_hint_still_valid():
					trigger_beat(BEAT_CORRIDOR_HINT, 0.0)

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

	# Flush deferred P1 beats as soon as dark-shift muting / SFX silence window clears.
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
		# Queue P1 mainline beats gently behind any currently playing VO instead of hard-cutting mid-sentence.
		if _can_play_p1_now():
			_dispatch_now(beat_id)
		else:
			if not _deferred_p1_queue.has(beat_id):
				_deferred_p1_queue.append(beat_id)
		return

	# P2 dynamic banter: never interrupts P1 (or active VO), respects dark-shift mute,
	# SFX silence window, and MIN_VO_GAP; dropped immediately on any conflict.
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
	if _is_vo_playing:
		return false
	if (_elapsed_time - _last_vo_end_time) < MIN_P1_QUEUE_GAP:
		return false
	return true


func _dispatch_now(beat_id: StringName) -> void:
	if not _beats.has(beat_id) or _played_beats.has(beat_id):
		return
	# Physical state guard: never fire dark-bedroom probe line when main light is ON.
	if beat_id == &"bedroom_dark_probe" and is_instance_valid(_level) and bool(_level.get("_main_light_on")):
		return

	var data: Dictionary = _beats[beat_id]
	var prio: int = _get_beat_priority(beat_id)
	var presenter_prio: int = PRESENTER_PRIORITY_P1 if prio == PRIORITY_P1 else PRESENTER_PRIORITY_P2
	var caption_zh: String = String(data.get("zh", ""))
	var filename: String = String(data.get("filename", ""))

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
			# Safety buffer over real stream length when presenter signals are connected.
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


func _cancel_pending_p2_beats() -> void:
	if _pending_delayed.is_empty():
		return
	var kept: Array[Dictionary] = []
	for entry in _pending_delayed:
		var bid: StringName = entry.get("beat_id", &"") as StringName
		if _get_beat_priority(bid) == PRIORITY_P1:
			kept.append(entry)
	_pending_delayed = kept


func _remove_pending_delayed(beat_id: StringName) -> void:
	if _pending_delayed.is_empty():
		return
	var kept: Array[Dictionary] = []
	for entry in _pending_delayed:
		if entry.get("beat_id", &"") != beat_id:
			kept.append(entry)
	_pending_delayed = kept


func _is_corridor_hint_still_valid() -> bool:
	if _corridor_shifted or _played_beats.has(BEAT_CORRIDOR_HINT):
		return false
	if not is_instance_valid(_level):
		return true
	var shifted_prop = _level.get("_corridor_shifted")
	if shifted_prop is bool and shifted_prop:
		return false
	var light_on_prop = _level.get("_corridor_light_on")
	if light_on_prop is bool and not light_on_prop:
		return false
	# WakeLightAnchorTestbedLevel.Phase.ESCAPED == 5
	var phase_prop = _level.get("_phase")
	if phase_prop is int and phase_prop >= 5:
		return false
	return true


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

	var abs_path := ProjectSettings.globalize_path(MANIFEST_PATH)
	if not FileAccess.file_exists(abs_path):
		return
	var text := FileAccess.get_file_as_string(abs_path)
	if text.is_empty():
		return

	var parsed = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return
	var lines = (parsed as Dictionary).get("lines", [])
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
