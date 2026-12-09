extends SceneTree
## Real-window screenshots of the desk calibration room (docs/design/desk-calibration-level.md
## §6). Needs a renderer (not --headless):
##   Godot --path . -s res://tools/capture/capture_desk_calibration.gd
## Writes .runtime/desk_calibration/NN_*.jpg (pass `-- --docs` to also copy the set into
## docs/production/media/desk_calibration/).

const SCENE := "res://levels/sandbox/test_desk_calibration/test_desk_calibration.tscn"
const OUT := "res://.runtime/desk_calibration/"
const DOCS := "res://docs/production/media/desk_calibration/"

var s: Node3D
var lv: Node
var p: Node3D

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

func shot(file: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	if img == null:
		print("no frame (headless renderer): ", file)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	img.save_jpg(ProjectSettings.globalize_path(OUT + file), 0.9)
	if "--docs" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DOCS))
		img.save_jpg(ProjectSettings.globalize_path(DOCS + file), 0.86)
	print("saved ", file, " ", img.get_size())

func turn(rel: Vector2) -> void:
	p.look(rel)

func rmb(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = down
	Input.parse_input_event(e)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	s = (load(SCENE) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await wait(2.0)
	lv = s.get_node("Level")
	p = s.get_node("Player")
	p.controls = false
	# 1. The study from its door, behind the shoulder.
	p.spawn_at(Vector3(2.4, 0, 5.2), 0.0)
	await wait(1.2)
	await shot("01_study_from_door_ots.jpg")
	# 2. Tight corridor (1.2 m): arm 1.35, shoulder 0.34.
	p.spawn_at(Vector3(2.4, 0, 7.6), PI)
	await wait(1.0)
	await shot("02_corridor_tight_ots.jpg")
	# 3. Approaching the desk: one prompt, the desk itself.
	p.spawn_at(Vector3(1.75, 0, 2.35), 0.12)
	p.pitch = deg_to_rad(-16.0)
	await wait(1.0)
	await shot("03_desk_approach_ots.jpg")
	# 4. First person compare at the same spot.
	p.toggle_view()
	await wait(0.6)
	await shot("04_desk_approach_1p_compare.jpg")
	p.toggle_view()
	await wait(0.5)
	# 5. Desk focus.
	lv._on_level_action("desk_focus", {})
	await wait(1.4)
	await shot("05_desk_focus.jpg")
	# 6–7. The sheet held up, then as plain text.
	lv._on_level_action("note_pick", {})
	await wait(1.6)
	await shot("06_note_examine.jpg")
	lv._handle_key(KEY_F)
	await wait(0.3)
	await shot("07_note_plain_text.jpg")
	lv._handle_key(KEY_F)
	lv._handle_key(KEY_ESCAPE)
	await wait(1.2)
	# 8. Letter front, 9. back (seal).
	lv._on_level_action("letter_pick", {})
	await wait(0.8)
	await shot("08_letter_front.jpg")
	lv._on_examine_turn(Vector2(0, 523.6))
	await wait(0.4)
	await shot("09_letter_back_seal.jpg")
	lv._handle_key(KEY_E)
	await wait(0.6)
	# 10. Watch dial.
	lv._on_level_action("watch_pick", {})
	await wait(0.8)
	await shot("10_watch_dial.jpg")
	lv._handle_key(KEY_E)
	await wait(0.5)
	lv._on_level_action("lantern_take", {})
	await wait(1.4)
	await shot("11_desk_after_taking.jpg")
	lv._handle_key(KEY_ESCAPE)
	await wait(0.8)
	# 12. Walking with the lantern; 13. raised to read the flame; 14. pale flame (rule 04).
	p.spawn_at(Vector3(3.2, 0, 2.6), 0.5)
	p.pitch = deg_to_rad(-10.0)
	await wait(1.0)
	await shot("12_lantern_in_hand_ots.jpg")
	p.controls = true
	rmb(true)
	await wait(0.6)
	await shot("13_lantern_raise_read.jpg")
	lv._handle_key(KEY_F6)
	await wait(0.6)
	await shot("14_lantern_pale_rule04.jpg")
	rmb(false)
	lv._handle_key(KEY_F6)
	p.controls = false
	await wait(0.5)
	# 15. Deco look, 16. Riso pulse at its peak (same framing as 3).
	p.spawn_at(Vector3(1.75, 0, 2.35), 0.12)
	p.pitch = deg_to_rad(-16.0)
	lv._handle_key(KEY_F5)
	await wait(1.0)
	await shot("15_look_deco.jpg")
	lv._handle_key(KEY_F5)
	await wait(0.8)
	lv._handle_key(KEY_F7)
	await wait(0.3)
	await shot("16_look_riso_pulse.jpg")
	await wait(1.6)
	quit()
