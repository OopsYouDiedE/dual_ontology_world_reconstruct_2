extends SceneTree
## Captures the four storyboard shots of the desk calibration room at the reference framing, HUD
## hidden, for tools/capture/desk_look_score.py (docs/design/desk-calibration-level.md §7):
##   Godot --path . --resolution 1376x768 -s res://tools/capture/score_desk_look.gd
## Writes .runtime/desk_look/shot_1..4.png (1376 × 768, the size of the reference paint-overs in
## docs/production/media/desk_calibration/reference/).

const SCENE := "res://levels/sandbox/test_desk_calibration/test_desk_calibration.tscn"
const OUT := "res://.runtime/desk_look/"
const SIZE := Vector2i(1376, 768)

var s: Node3D
var lv: Node
var p: ShoulderPlayer3D

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

## The references are paintings: no HUD, prompts or subtitles in the frame.
func shot(file: String) -> void:
	var hidden: Array[CanvasLayer] = []
	for c in root.find_children("*", "CanvasLayer", true, false):
		if (c as CanvasLayer).visible:
			(c as CanvasLayer).visible = false
			hidden.append(c)
	await process_frame
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	for c in hidden:
		c.visible = true
	if img == null:
		print("no frame (headless renderer): ", file)
		return
	if img.get_size() != SIZE:
		img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	img.save_png(ProjectSettings.globalize_path(OUT + file))
	print("saved ", file, " ", img.get_size())

func run() -> void:
	root.size = SIZE
	s = (load(SCENE) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await wait(2.0)
	lv = s.get_node("Level")
	p = s.get_node("Player") as ShoulderPlayer3D
	p.controls = false
	# 1. Explore_OTS: behind the right shoulder, window left, the lit desk right of the hero.
	p.shoulder_x_override = 0.45
	p.arm_length_override = 1.45
	p.spawn_at(Vector3(1.10, 0, 2.35), 0.25)
	p.pitch = deg_to_rad(-9.0)
	await wait(1.4)
	await shot("shot_1.png")
	p.shoulder_x_override = -1.0
	p.arm_length_override = -1.0
	# 2. Table_Focus_1P.
	lv._on_level_action("desk_focus", {})
	await wait(1.4)
	await shot("shot_2.png")
	# 3. Item_Examine_1P: the sheet held up to read.
	lv._on_level_action("note_pick", {})
	await wait(1.8)
	await shot("shot_3.png")
	lv._handle_key(KEY_ESCAPE)
	await wait(1.0)
	# Collect the kit: letter into the pocket, lantern to the left hand, watch to the right.
	lv._on_level_action("letter_pick", {})
	await wait(0.6)
	lv._handle_key(KEY_E)
	await wait(0.6)
	lv._on_level_action("lantern_take", {})
	await wait(0.8)
	lv._on_level_action("watch_pick", {})
	await wait(0.6)
	lv._handle_key(KEY_E)
	await wait(0.6)
	lv._handle_key(KEY_ESCAPE)
	await wait(0.8)
	# 4. Explore_Carry: left shoulder, three beats in one frame — the empty desk under the cold
	# window (left), the hero with the lantern (centre right), the east arch onward (right).
	p.swap_shoulder()
	p.ots_fov_override = 72.0
	p.spawn_at(Vector3(3.35, 0, 3.85), -0.22)
	p.pitch = deg_to_rad(-9.0)
	await wait(1.4)
	await shot("shot_4.png")
	quit()
