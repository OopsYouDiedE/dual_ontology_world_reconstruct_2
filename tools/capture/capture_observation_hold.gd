extends SceneTree
## Real-window screenshots of the observation-hold whiteboxes: the testbed and the room 302
## opening (docs/design/observation-hold.md). Needs a renderer (not --headless):
##   Godot --path . -s res://tools/capture/capture_observation_hold.gd
## Writes .runtime/observation_hold/NN_*.jpg.

const TESTBED := "res://levels/sandbox/observation_testbed.tscn"
const OPENING := "res://levels/sandbox/room302_opening.tscn"
const OUT := "res://.runtime/observation_hold/"

var s: Node3D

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
	print("saved ", file, " ", img.get_size())

func open(path: String) -> Node:
	if s != null:
		s.queue_free()
		await process_frame
	s = (load(path) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await wait(2.0)
	return s.get_node("Level")

## A fixed eye for a still: the player's own camera, taken off its arm.
func frame(cam: Camera3D, from: Vector3, at: Vector3, fov := 62.0) -> void:
	cam.top_level = true
	cam.global_transform = Transform3D(Basis.looking_at(at - from, Vector3.UP), from)
	cam.fov = fov

func run() -> void:
	root.size = Vector2i(1600, 900)
	# ── testbed ──
	var tb = await open(TESTBED)
	var p: ShoulderPlayer3D = tb.player
	var d: ObservationDirector = tb.director
	p.controls = false
	p.spawn_at(Vector3(5, 0, 6.5), 0.0)
	await wait(1.0)
	await shot("01_testbed_door_lamp_on.jpg")
	d.switch_lamp("desk_lamp")
	d.sector("testbed_door").flip()
	await wait(0.6)
	await shot("02_testbed_door_now_wall.jpg")
	d.restore()
	d.switch_lamp("desk_lamp")
	d.switch_lamp("beam_lamp")
	p.set_process(false)
	p.set_physics_process(false)
	frame(p.camera, Vector3(5, 1.6, 4), Vector3(9.88, 1.35, 2.0), 58.0)
	await wait(0.8)
	await shot("03_testbed_mirror_shows_door_behind.jpg")
	frame(p.camera, Vector3(6.5, 1.7, 3.5), Vector3(9.2, 0.5, 7.0), 62.0)
	await wait(0.4)
	await shot("04_testbed_dark_chair.jpg")
	d.force_eyes(true)
	await wait(0.6)
	await shot("05_eyes_shut_veil.jpg")
	d.force_eyes(false)

	# ── room 302 opening ──
	var lv = await open(OPENING)
	lv.director.sounds = false
	p = lv.player
	await wait(0.6)
	await shot("10_lobby_counter.jpg")
	lv.pace = 0.6
	lv._on_level_action("check_in", {})
	while not lv.beats.has("slip_torn"):
		await process_frame
	await wait(0.2)
	await shot("11_counter_slip_torn.jpg")
	while not lv.beats.has("cigarette_lit"):
		await process_frame
	await wait(0.15)
	await shot("12_cigarette_lit.jpg")
	while not lv.beats.has("room302"):
		await process_frame
	await wait(0.9)
	await shot("13_on_the_bed_lamp_on.jpg")
	while not lv.beats.has("lamp_off"):
		await process_frame
	await wait(1.6)
	await shot("14_dark_shot_on_the_lamp.jpg")
	while not lv.beats.has("door_gone"):
		await process_frame
	await shot("15_eyes_shut_door_going.jpg")
	while not lv.beats.has("awake"):
		await process_frame
	await wait(1.2)
	p.controls = false
	var door_c := Vector3(0.9, 1.05, 0.11)
	p.set_process(false)
	p.set_physics_process(false)
	frame(p.camera, Vector3(2.6, 1.6, 2.4), door_c + Vector3(0, -0.2, 0), 64.0)
	await wait(0.6)
	await shot("16_awake_dark_wall.jpg")
	lv.director.switch_lamp("bedside_lamp")
	await wait(0.5)
	await shot("17_lamp_on_wall_with_hook_mat_chain.jpg")
	lv.director.switch_lamp("bedside_lamp")
	lv.director.sector("room302_door").flip()
	await wait(0.5)
	var spot: Vector3 = lv.root.get_node("Room302/MirrorSpot").global_position
	frame(p.camera, spot + Vector3(0, 1.6, 0), Vector3(1.4, 1.45, 5.47), 50.0)
	await wait(0.6)
	await shot("18_mirror_over_washstand_door_behind.jpg")
	lv.show_slip(true)
	await wait(0.3)
	await shot("19_half_slip.jpg")
	lv.show_slip(false)
	frame(p.camera, Vector3(1.5, 1.5, 1.6), Vector3(0.9, 0.2, 0.15), 60.0)
	lv.director.use_socket("window_wedge")
	lv.director.use_socket("room302_door_sill")
	lv.director.switch_lamp("bedside_lamp")
	await wait(0.5)
	await shot("20_wedge_under_the_door.jpg")
	quit()
