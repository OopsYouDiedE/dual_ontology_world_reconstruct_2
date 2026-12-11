class_name AcademyUiAudioTheme
extends RefCounted
## Godot 4.8 native Control UI Theme Sounds manager.
## Binds Academy mechanical brass/switch SFX directly to Theme sound slots via Theme.set_sound()
## so Buttons, DualModeInteractionHud, and Room Puzzle Board tiles play audio via native
## Control.play_theme_sound() with zero manual AudioStreamPlayer boilerplate.

const SFX_CLICK := "res://levels/whitebox/1-1/audio/sfx_switch_on.ogg"
const SFX_HOVER := "res://levels/whitebox/1-1/audio/sfx_switch_off.ogg"
const SFX_LATCH := "res://levels/whitebox/1-1/audio/sfx_exit_latch.ogg"

static var _cached_theme: Theme = null
static var _stream_cache: Dictionary = {}


static func _load_sfx(path: String) -> AudioStream:
	if _stream_cache.has(path):
		return _stream_cache[path] as AudioStream
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
	_stream_cache[path] = s
	return s


static func _inject_sounds_into_theme(t: Theme) -> void:
	var s_click := _load_sfx(SFX_CLICK)
	var s_hover := _load_sfx(SFX_HOVER)
	var s_latch := _load_sfx(SFX_LATCH)

	if s_click != null:
		if not t.has_sound(&"pressed", &"Button"):
			t.set_sound(&"pressed", &"Button", s_click)
		if not t.has_sound(&"confirm", &"DualModeInteractionHud"):
			t.set_sound(&"confirm", &"DualModeInteractionHud", s_click)
		if not t.has_sound(&"pressed", &"PuzzleTileButton"):
			t.set_sound(&"pressed", &"PuzzleTileButton", s_click)
	if s_hover != null:
		if not t.has_sound(&"hover", &"Button"):
			t.set_sound(&"hover", &"Button", s_hover)
		if not t.has_sound(&"focus", &"Button"):
			t.set_sound(&"focus", &"Button", s_hover)
		if not t.has_sound(&"focus_tick", &"DualModeInteractionHud"):
			t.set_sound(&"focus_tick", &"DualModeInteractionHud", s_hover)
		if not t.has_sound(&"mode_toggle", &"DualModeInteractionHud"):
			t.set_sound(&"mode_toggle", &"DualModeInteractionHud", s_hover)
		if not t.has_sound(&"hover", &"PuzzleTileButton"):
			t.set_sound(&"hover", &"PuzzleTileButton", s_hover)
	if s_latch != null:
		if not t.has_sound(&"blocked", &"DualModeInteractionHud"):
			t.set_sound(&"blocked", &"DualModeInteractionHud", s_latch)
		if not t.has_sound(&"locked", &"PuzzleTileButton"):
			t.set_sound(&"locked", &"PuzzleTileButton", s_latch)
	t.set_meta(&"academy_ui_audio_injected", true)


static func get_shared_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()
	_inject_sounds_into_theme(t)
	_cached_theme = t
	return _cached_theme


static func apply_to_control(ctrl: Control) -> void:
	if ctrl == null:
		return
	if ctrl.theme == null:
		ctrl.theme = get_shared_theme()
		return
	if ctrl.theme == _cached_theme or bool(ctrl.theme.get_meta(&"academy_ui_audio_injected", false)):
		return
	var merged := ctrl.theme.duplicate() as Theme
	if merged != null:
		_inject_sounds_into_theme(merged)
		ctrl.theme = merged


static func apply_button_sounds(button: BaseButton) -> void:
	if button == null:
		return
	var s_click := _load_sfx(SFX_CLICK)
	var s_hover := _load_sfx(SFX_HOVER)
	if s_click != null:
		button.add_theme_sound_override(&"pressed", s_click)
	if s_hover != null:
		button.add_theme_sound_override(&"hover", s_hover)
		button.add_theme_sound_override(&"focus", s_hover)


static func play_ui_sound(ctrl: Control, sound_name: StringName, theme_type: StringName = &"DualModeInteractionHud") -> void:
	if ctrl == null or not ctrl.is_inside_tree():
		return
	apply_to_control(ctrl)
	var stream := ctrl.get_theme_sound(sound_name, theme_type)
	if stream != null:
		ctrl.play_theme_sound(stream)
