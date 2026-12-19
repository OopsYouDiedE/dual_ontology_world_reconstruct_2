extends Node
class_name UnifiedDialoguePresenter
## Unified bottom subtitle + independent system status toast + formant speech presenter
## shared across all levels.
## - Dedicated high-layer CanvasLayer (layer = 60) so subtitles stay bright above black fade curtains
## - Strictly decouples bottom-center Narrator Main Subtitle slot from top-center System Status Toast slot
##   so transient interaction/status toasts NEVER clear or overwrite active narrator Chinese subtitles
## - Automatically hides subtitles while full-screen modal panels (e.g. 1-2 2D Survey Board) are open,
##   while keeping subtitles visible when lightweight translucent overlays (e.g. InventoryHud) are open
## - Filters punctuation-only / whitespace-only lines (eliminating empty "旁白: 。" captions)

const CaptionsScene := preload("res://framework/ui/AcademyCaptions.gd")
const VoiceSynthScript := preload("res://framework/ui/VoiceSynth.gd")
const Palette := preload("res://framework/ui/WhiteboxHudTheme.tres")
const UiStyle := preload("res://framework/ui/UiTheme.gd")

const VO_CAPTION_TAIL_S := 0.45
const VO_NULL_STREAM_LIFETIME_S := 0.25
const CAPTION_CANVAS_LAYER := 60
const TOAST_DEFAULT_DURATION := 3.2
const TOAST_FADE_OUT_S := 0.40

const _PUNCT_ONLY_CHARS := " \t\r\n。，、？！；：…—·「」『』（）《》〈〉“”‘’.,?!;:-_~()[]\"'`|"
const _LIGHTWEIGHT_MODAL_IDS: Array[StringName] = [&"inventory_hud"]
const _TOAST_SPEAKER_ALIASES := ["系统", "提示", "system", "toast"]

signal line_posted(speaker: String, text: String)
signal toast_posted(toast_id: String, text: String)
signal vo_playback_started(id: StringName)
signal vo_playback_finished(id: StringName)

var captions: VBoxContainer
## False when the host level advances captions itself (e.g. pauses them with its own clock).
var auto_advance := true
var voice: Node
## Optional explicit override to hide subtitles during custom fullscreen modals.
var force_hide_captions := false

var _caption_layer: CanvasLayer
var _toast_anchor: Control
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_remaining := 0.0
var _toast_duration := TOAST_DEFAULT_DURATION
var _vo_player: AudioStreamPlayer
var _vo_active := false
var _vo_active_id: StringName = &""
var _vo_priority := -1
var _vo_fade_tween: Tween
var _vo_playing_null := false
var _vo_null_remaining := 0.0


class _DecoupledCaptionContainer extends CaptionsScene:
	var presenter_ref: UnifiedDialoguePresenter = null
	var _allow_clear_narrator := false

	func post(id: String, speaker: String, text: String, speaker_key: String = "", duration_override: float = -1.0) -> void:
		if not UnifiedDialoguePresenter._is_meaningful_caption(text):
			return
		var sp := speaker.strip_edges()
		var is_system_toast := sp.is_empty() or _TOAST_SPEAKER_ALIASES.has(sp.to_lower())
		if is_system_toast and is_instance_valid(presenter_ref):
			var dur := duration_override if duration_override > 0.0 else TOAST_DEFAULT_DURATION
			presenter_ref.show_toast(text, dur, id)
			return
		super.post(id, speaker, text, speaker_key, duration_override)

	func post_narrator(id: String, speaker: String, text: String, speaker_key: String = "", duration_override: float = -1.0) -> void:
		if not UnifiedDialoguePresenter._is_meaningful_caption(text):
			return
		super.post(id, speaker, text, speaker_key, duration_override)

	func clear() -> void:
		if _allow_clear_narrator or not is_instance_valid(presenter_ref) or not presenter_ref.is_narrator_subtitle_protected():
			super.clear()

	func clear_all() -> void:
		_allow_clear_narrator = true
		super.clear()
		_allow_clear_narrator = false


static func _is_meaningful_caption(text: String) -> bool:
	var trimmed := text.strip_edges()
	if trimmed.is_empty():
		return false
	for i in range(trimmed.length()):
		var ch := trimmed.substr(i, 1)
		if not _PUNCT_ONLY_CHARS.contains(ch):
			return true
	return false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(ui_parent: Node, bottom_offset := -92.0) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not is_instance_valid(_caption_layer):
		_caption_layer = CanvasLayer.new()
		_caption_layer.name = "UnifiedCaptionLayer"
		_caption_layer.layer = CAPTION_CANVAS_LAYER
		_caption_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_caption_layer)

	if not is_instance_valid(captions):
		var decoupled := _DecoupledCaptionContainer.new()
		decoupled.presenter_ref = self
		captions = decoupled
		captions.process_mode = Node.PROCESS_MODE_ALWAYS
		_caption_layer.add_child(captions)
		captions.setup(UiStyle.make_font())
		captions.offset_bottom = bottom_offset
		captions.offset_top = bottom_offset - 260.0
		captions.posted.connect(func(sp: String, tx: String):
			_boost_caption_contrast()
			line_posted.emit(sp, tx)
		)
	_ensure_toast_slot()
	if not is_instance_valid(voice):
		voice = VoiceSynthScript.new()
		voice.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(voice)
	_ensure_vo_player()


func _ensure_toast_slot() -> void:
	if is_instance_valid(_toast_panel) or not is_instance_valid(_caption_layer):
		return
	var font := UiStyle.make_font()
	_toast_anchor = CenterContainer.new()
	_toast_anchor.name = "SystemStatusToastSlot"
	_toast_anchor.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_toast_anchor.offset_top = 72.0
	_toast_anchor.offset_bottom = 122.0
	_toast_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_layer.add_child(_toast_anchor)

	_toast_panel = PanelContainer.new()
	_toast_panel.name = "SystemToastPill"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	var sb := Palette.box(Palette.background, Vector2(16, 9), 8, Palette.line)
	_toast_panel.add_theme_stylebox_override("panel", sb)
	_toast_anchor.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.name = "SystemToastLabel"
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.add_theme_font_override("font", font)
	_toast_label.add_theme_font_size_override("font_size", 16)
	_toast_label.add_theme_color_override("font_color", Palette.text)
	_toast_label.add_theme_color_override("font_outline_color", Color(0.02, 0.025, 0.04, 0.92))
	_toast_label.add_theme_constant_override("outline_size", 3)
	_toast_panel.add_child(_toast_label)


func _boost_caption_contrast() -> void:
	if not is_instance_valid(captions):
		return
	for entry_raw in captions.entries.values():
		if not (entry_raw is Dictionary):
			continue
		var lbl := (entry_raw as Dictionary).get("label", null) as Label
		if not is_instance_valid(lbl):
			continue
		lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
		var sb := lbl.get_theme_stylebox("normal")
		if sb is StyleBoxFlat:
			var flat := sb as StyleBoxFlat
			flat.bg_color = Palette.background


func set_fullscreen_modal_override(active: bool) -> void:
	force_hide_captions = active


func _is_fullscreen_modal_active() -> bool:
	if force_hide_captions:
		return true
	if not is_inside_tree():
		return false
	var guard := get_tree().root.get_node_or_null("WindowFocusMouseGuard")
	if guard == null:
		return false
	var stack_v: Variant = guard.get("_modal_stack")
	if stack_v is Array:
		for entry_raw in (stack_v as Array):
			if not (entry_raw is Dictionary):
				return true
			var entry := entry_raw as Dictionary
			var mid := StringName(entry.get("id", &""))
			var opts_v: Variant = entry.get("opts", {})
			var opts: Dictionary = opts_v if opts_v is Dictionary else {}
			if _LIGHTWEIGHT_MODAL_IDS.has(mid):
				continue
			if bool(opts.get("keep_captions_visible", false)):
				continue
			if opts.has("fullscreen") and not bool(opts.get("fullscreen", true)):
				continue
			return true
		return false
	return bool(guard.call("has_modal"))


func is_narrator_subtitle_protected() -> bool:
	return is_vo_playing()


func show_toast(text: String, duration := TOAST_DEFAULT_DURATION, toast_id := "") -> void:
	if not _is_meaningful_caption(text):
		return
	_ensure_toast_slot()
	if not is_instance_valid(_toast_panel) or not is_instance_valid(_toast_label):
		return
	_toast_label.text = text.strip_edges()
	_toast_duration = maxf(duration, 1.2)
	_toast_remaining = _toast_duration
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_toast_panel.visible = true
	toast_posted.emit(toast_id, _toast_label.text)


func clear_toast() -> void:
	_toast_remaining = 0.0
	if is_instance_valid(_toast_panel):
		_toast_panel.visible = false
		_toast_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)


func has_active_toast() -> bool:
	return _toast_remaining > 0.0 and is_instance_valid(_toast_panel) and _toast_panel.visible


func say(id: String, speaker: String, text: String, voice_profile := "resident") -> void:
	if not _is_meaningful_caption(text):
		return
	if is_instance_valid(captions):
		if captions.has_method("post_narrator") and not speaker.strip_edges().is_empty() and not _TOAST_SPEAKER_ALIASES.has(speaker.strip_edges().to_lower()):
			captions.call("post_narrator", id, speaker, text)
		else:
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
	var valid_caption := _is_meaningful_caption(caption_text)
	if stream == null:
		if is_instance_valid(captions) and valid_caption:
			if captions.has_method("post_narrator"):
				captions.call("post_narrator", String(id), speaker, caption_text)
			else:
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
	if is_instance_valid(captions) and valid_caption:
		if captions.has_method("post_narrator"):
			captions.call("post_narrator", String(id), speaker, caption_text, "", dur_override)
		else:
			captions.post(String(id), speaker, caption_text, "", dur_override)
	if not is_inside_tree() or not player.is_inside_tree():
		return false
	_vo_active = true
	_vo_active_id = id
	_vo_priority = priority
	_vo_playing_null = false
	_vo_null_remaining = 0.0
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
	if not _is_meaningful_caption(text):
		return
	show_toast(text, TOAST_DEFAULT_DURATION, id)


## Clears the caption bar, toast slot, and silences every voice (a scene cut leaves nothing half-said).
func clear() -> void:
	if is_instance_valid(captions):
		if captions.has_method("clear_all"):
			captions.call("clear_all")
		else:
			captions.clear()
	clear_toast()
	if is_instance_valid(voice) and voice.has_method("stop_voice"):
		voice.stop_voice()
	stop_vo(0.0)


func has_active_caption() -> bool:
	return is_instance_valid(captions) and not captions.entries.is_empty()


func get_active_speakers() -> Array:
	return captions.entries.keys() if is_instance_valid(captions) else []


func _process(dt: float) -> void:
	if is_instance_valid(_caption_layer):
		_caption_layer.visible = not _is_fullscreen_modal_active()
	if auto_advance and is_instance_valid(captions):
		captions.advance(dt)
	if _toast_remaining > 0.0 and is_instance_valid(_toast_panel):
		_toast_remaining = maxf(0.0, _toast_remaining - dt)
		if _toast_remaining <= 0.0:
			_toast_panel.visible = false
			_toast_panel.modulate.a = 1.0
		elif _toast_remaining < TOAST_FADE_OUT_S:
			_toast_panel.modulate.a = clampf(_toast_remaining / TOAST_FADE_OUT_S, 0.0, 1.0)
	if _vo_playing_null and _vo_active:
		_vo_null_remaining -= dt
		if _vo_null_remaining <= 0.0:
			_finish_active_vo()


func _ensure_vo_player() -> AudioStreamPlayer:
	if not is_instance_valid(_vo_player):
		_vo_player = AudioStreamPlayer.new()
		_vo_player.name = "VoAudioPlayer"
		_vo_player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_vo_player)
		_vo_player.finished.connect(_on_vo_player_finished)
	return _vo_player


func _exit_tree() -> void:
	if is_instance_valid(_vo_fade_tween):
		_vo_fade_tween.kill()
		_vo_fade_tween = null
	if is_instance_valid(_vo_player) and _vo_player.finished.is_connected(_on_vo_player_finished):
		_vo_player.finished.disconnect(_on_vo_player_finished)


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
