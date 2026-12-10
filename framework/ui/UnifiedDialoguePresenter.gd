extends Node
class_name UnifiedDialoguePresenter
## Unified bottom subtitle + formant speech presenter shared across Public Hall,
## Campaign Rooms, Expedition-01, StoryDirector cutscenes, and all future levels.

const CaptionsScene := preload("res://framework/ui/AcademyCaptions.gd")
const VoiceSynthScript := preload("res://framework/ui/VoiceSynth.gd")
const UiStyle := preload("res://framework/ui/UiTheme.gd")

const VO_CAPTION_TAIL_S := 0.45
const VO_NULL_STREAM_LIFETIME_S := 0.25

signal line_posted(speaker: String, text: String)
signal vo_playback_started(id: StringName)
signal vo_playback_finished(id: StringName)

var captions: VBoxContainer
## False when the host level advances captions itself (e.g. pauses them with its own clock).
var auto_advance := true
var voice: Node

var _vo_player: AudioStreamPlayer
var _vo_active := false
var _vo_active_id: StringName = &""
var _vo_priority := -1
var _vo_fade_tween: Tween
var _vo_playing_null := false
var _vo_null_remaining := 0.0

func setup(ui_parent: Node, bottom_offset := -92.0) -> void:
	if not is_instance_valid(captions):
		captions = CaptionsScene.new()
		ui_parent.add_child(captions)
		captions.setup(UiStyle.make_font())
		captions.offset_bottom = bottom_offset
		captions.offset_top = bottom_offset - 260.0
		captions.posted.connect(func(sp: String, tx: String): line_posted.emit(sp, tx))
	if not is_instance_valid(voice):
		voice = VoiceSynthScript.new()
		add_child(voice)
	_ensure_vo_player()

func say(id: String, speaker: String, text: String, voice_profile := "resident") -> void:
	if is_instance_valid(captions):
		captions.post(id, speaker, text)
	if is_instance_valid(voice) and not text.is_empty():
		voice.speak_line(text, voice_profile)

func say_voiced(id: StringName, speaker: String, caption_text: String, stream: AudioStream, bus: String = "L1Voice", priority: int = 1) -> bool:
	if is_vo_playing() and _vo_priority > priority:
		return false
	if _vo_fade_tween != null and _vo_fade_tween.is_valid():
		_vo_fade_tween.kill()
		_vo_fade_tween = null
	var player := _ensure_vo_player()
	if player.playing:
		player.stop()
	player.volume_db = 0.0
	_finish_active_vo()
	if stream == null:
		if is_instance_valid(captions) and not caption_text.is_empty():
			captions.post(String(id), speaker, caption_text)
		_vo_active = true
		_vo_active_id = id
		_vo_priority = priority
		_vo_playing_null = true
		_vo_null_remaining = VO_NULL_STREAM_LIFETIME_S
		vo_playback_started.emit(id)
		return true
	var target_bus := bus if AudioServer.get_bus_index(bus) != -1 else "Master"
	player.bus = target_bus
	player.stream = stream
	player.volume_db = 0.0
	var dur_override := stream.get_length() + VO_CAPTION_TAIL_S
	if is_instance_valid(captions) and not caption_text.is_empty():
		captions.post(String(id), speaker, caption_text, "", dur_override)
	_vo_active = true
	_vo_active_id = id
	_vo_priority = priority
	_vo_playing_null = false
	_vo_null_remaining = 0.0
	if is_inside_tree():
		player.play()
	vo_playback_started.emit(id)
	return true

func is_vo_playing() -> bool:
	if not _vo_active:
		return false
	if _vo_playing_null:
		return true
	return is_instance_valid(_vo_player) and _vo_player.playing

func stop_vo(fade_s: float = 0.2) -> void:
	if _vo_fade_tween != null and _vo_fade_tween.is_valid():
		_vo_fade_tween.kill()
		_vo_fade_tween = null
	if _vo_playing_null:
		_finish_active_vo()
		return
	if is_instance_valid(_vo_player) and _vo_player.playing:
		if fade_s > 0.0 and is_inside_tree():
			_vo_fade_tween = create_tween()
			_vo_fade_tween.tween_property(_vo_player, "volume_db", -80.0, fade_s)
			_vo_fade_tween.tween_callback(func() -> void:
				if is_instance_valid(_vo_player):
					_vo_player.stop()
					_vo_player.volume_db = 0.0
				_vo_fade_tween = null
			)
		else:
			_vo_player.stop()
			_vo_player.volume_db = 0.0
	elif is_instance_valid(_vo_player):
		_vo_player.volume_db = 0.0
	_finish_active_vo()

func thought(id: String, text: String) -> void:
	if is_instance_valid(captions):
		captions.post(id, "", text)

## Clears the caption bar and silences every voice (a scene cut leaves nothing half-said).
func clear() -> void:
	if is_instance_valid(captions):
		captions.clear()
	if is_instance_valid(voice) and voice.has_method("stop_voice"):
		voice.stop_voice()
	stop_vo(0.0)

func has_active_caption() -> bool:
	return is_instance_valid(captions) and not captions.entries.is_empty()

func get_active_speakers() -> Array:
	return captions.entries.keys() if is_instance_valid(captions) else []

func _process(dt: float) -> void:
	if auto_advance and is_instance_valid(captions):
		captions.advance(dt)
	if _vo_playing_null and _vo_active:
		_vo_null_remaining -= dt
		if _vo_null_remaining <= 0.0:
			_finish_active_vo()

func _ensure_vo_player() -> AudioStreamPlayer:
	if not is_instance_valid(_vo_player):
		_vo_player = AudioStreamPlayer.new()
		_vo_player.name = "VoAudioPlayer"
		add_child(_vo_player)
		_vo_player.finished.connect(_on_vo_player_finished)
	return _vo_player

func _on_vo_player_finished() -> void:
	if _vo_active and not _vo_playing_null:
		_finish_active_vo()

func _finish_active_vo() -> void:
	if not _vo_active:
		return
	var finished_id := _vo_active_id
	_vo_active = false
	_vo_playing_null = false
	_vo_null_remaining = 0.0
	_vo_active_id = &""
	_vo_priority = -1
	vo_playback_finished.emit(finished_id)
