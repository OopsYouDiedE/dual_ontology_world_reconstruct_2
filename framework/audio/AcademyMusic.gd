extends Node
## Global background music (autoload `AcademyMusic`).
## Source score: Music/宿命时钟_主线剧情BGM_循环版.mscz, rendered with MuseScore 4 and
## cut at the last barline (36 bars, 96 BPM = 76.875 s) with the reverb tail folded
## back onto bar 1, so the Ogg loops without a seam.

const MAIN_THEME := preload("res://assets/audio/music/main_theme_loop.ogg")
const DEFAULT_DB := -12.0
const SILENT_DB := -60.0

var player := AudioStreamPlayer.new()
var _fade: Tween
var _suppressed := false


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var stream := MAIN_THEME.duplicate() as AudioStreamOggVorbis
	stream.loop = true
	player.name = "MainTheme"
	player.stream = stream
	player.volume_db = SILENT_DB
	add_child(player)
	if not _suppressed:
		play_main_theme()


## Fade the main theme in (restarts only when stopped).
func play_main_theme(fade_seconds := 2.5, volume_db := DEFAULT_DB) -> void:
	if _suppressed:
		return
	if not player.is_inside_tree():
		return
	if not player.playing:
		player.volume_db = SILENT_DB
		player.play()
	_fade_to(volume_db, fade_seconds)


## Duck or restore the music level without stopping it (e.g. under a cutscene).
func set_level(volume_db: float, fade_seconds := 1.0) -> void:
	if _suppressed:
		return
	if not player.is_inside_tree():
		return
	_fade_to(volume_db, fade_seconds)


func stop(fade_seconds := 1.5) -> void:
	if not player.is_inside_tree():
		return
	_fade_to(SILENT_DB, fade_seconds)
	if _fade:
		_fade.tween_callback(player.stop)


## Immediately cut global music and suppress accidental restarts (e.g. when a level owns its own BGM).
func force_stop_immediately() -> void:
	_suppressed = true
	if _fade:
		_fade.kill()
		_fade = null
	player.volume_db = SILENT_DB
	player.stop()


## Release suppression so global music can be started again later.
func release_suppression() -> void:
	_suppressed = false


func _fade_to(volume_db: float, seconds: float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(player, "volume_db", volume_db, maxf(seconds, 0.01))
