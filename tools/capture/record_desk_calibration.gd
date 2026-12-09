extends SceneTree
## Records the desk calibration room as one continuous take of the storyboard (spec v2, four
## shots of one camera): Explore_OTS walk to the desk → Table_Focus_1P → Item_Examine_1P (read the
## sheet, F plain text, put back) → take the sealed letter, the lantern and the watch →
## Explore_Carry, turning away from the desk with the lantern in the left hand.
## Needs a renderer and Godot's movie writer:
##   Godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie .runtime/desk_calibration.avi -s res://tools/capture/record_desk_calibration.gd
## (docs/design/desk-calibration-level.md §6).

const SCENE := "res://levels/sandbox/test_desk_calibration/test_desk_calibration.tscn"
const Stage := preload("res://framework/rendering/AcademyStage.gd")

var s: Node3D
var lv: DeskCalibrationLevel
var p: ShoulderPlayer3D

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

## Walk with the real controls (the body accelerates, turns and animates as in play).
func walk(action: String, seconds: float) -> void:
	Input.action_press(action)
	await wait(seconds)
	Input.action_release(action)

## Turn the look smoothly by `yaw_deg` / `pitch_deg` over `seconds`, as a mouse would.
func turn(yaw_deg: float, pitch_deg: float, seconds: float) -> void:
	var steps := maxi(int(seconds * 30.0), 1)
	var per := Vector2(-deg_to_rad(yaw_deg), -deg_to_rad(pitch_deg)) / float(steps) / Stage.LOOK_SENSITIVITY
	for i in steps:
		p.look(per)
		await process_frame

## Drag the held prop like the mouse does, spread over `seconds`.
func drag(total: Vector2, seconds: float) -> void:
	var steps := maxi(int(seconds * 30.0), 1)
	for i in steps:
		lv._on_examine_turn(total / float(steps))
		await process_frame

func run() -> void:
	s = (load(SCENE) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await wait(1.0)
	lv = s.get_node("Level") as DeskCalibrationLevel
	p = s.get_node("Player") as ShoulderPlayer3D
	# Shot 1 — Explore_OTS: down the corridor, through the door, toward the desk.
	p.spawn_at(Vector3(2.4, 0, 7.6), 0.0)
	p.pitch = deg_to_rad(-10.0)
	await wait(0.8)
	await walk("move_up", 2.6)
	await turn(24.0, -6.0, 0.8)
	await walk("move_up", 1.3)
	await wait(0.9)
	# Shot 2 — Table_Focus_1P (E at the desk).
	lv._on_level_action("desk_focus", {})
	await wait(2.6)
	# Shot 3 — Item_Examine_1P: lift and read the sheet, tilt it to the light, plain text, put back.
	lv._on_level_action("note_pick", {})
	await wait(2.6)
	await drag(Vector2(90, 60), 0.8)
	await drag(Vector2(-90, -60), 0.8)
	await wait(0.6)
	lv._handle_key(KEY_F)
	await wait(1.8)
	lv._handle_key(KEY_F)
	await wait(0.4)
	lv._handle_key(KEY_ESCAPE)
	await wait(2.4)
	# The sealed letter: front, turned over to the seal, into the pocket.
	lv._on_level_action("letter_pick", {})
	await wait(1.4)
	await drag(Vector2(0, 523.6), 1.0)
	await wait(1.0)
	lv._handle_key(KEY_E)
	await wait(1.6)
	# The lantern goes to the left hand.
	lv._on_level_action("lantern_take", {})
	await wait(1.4)
	# The watch: read the time, keep it in the right hand.
	lv._on_level_action("watch_pick", {})
	await wait(2.0)
	lv._handle_key(KEY_E)
	await wait(2.4)
	# Shot 4 — Explore_Carry: stand up, turn from the desk, walk away with the lamp.
	lv._handle_key(KEY_ESCAPE)
	await wait(1.0)
	await turn(-150.0, 4.0, 1.4)
	await walk("move_up", 2.2)
	await turn(-20.0, 0.0, 0.5)
	await walk("move_up", 1.4)
	await wait(1.2)
	quit()
