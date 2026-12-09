extends SceneTree
## Real-window screenshots of the observation-hold whiteboxes: the testbed and the room 302
## opening (docs/design/observation-hold.md). Needs a renderer (not --headless):
##   Godot --path . -s res://tools/capture/capture_observation_hold.gd
## Writes .runtime/observation_hold/NN_*.jpg.

const TESTBED := "res://levels/sandbox/test_observation/test_observation.tscn"
const OPENING := "res://levels/sandbox/test_room302_opening/test_room302_opening.tscn"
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
	# The flat film: one still per beat worth seeing.
	for b in [["hotel_door", 0.5, "10_film_blizzard_hotel_door.jpg"], ["register", 0.8, "11_film_register.jpg"],
			["slip_given", 0.4, "12_film_slip_given.jpg"], ["slip_torn", 0.3, "13_film_slip_torn.jpg"],
			["slip_burning", 0.5, "14_film_half_burning.jpg"], ["cigarette_lit", 0.6, "15_film_cigarette_lit.jpg"]]:
		while not lv.beats.has(b[0]):
			await process_frame
		await wait(b[1])
		await shot(b[2])
	while not lv.beats.has("door_open"):
		await process_frame
	await shot("16_door_of_302_open.jpg")
	while not lv.beats.has("on_bed"):
		await process_frame
	await shot("17_on_the_bed_lamp_on.jpg")
	while not lv.beats.has("lamp_off"):
		await process_frame
	await wait(0.8)
	await shot("18_lamp_off.jpg")
	while not lv.beats.has("door_gone"):
		await process_frame
	await wait(0.2)
	await shot("19_morning_where_the_door_was.jpg")
	while not lv.beats.has("awake"):
		await process_frame
	await wait(0.6)
	p.controls = false
	p.set_process(false)
	p.set_physics_process(false)
	frame(p.camera, Vector3(4.8, 1.6, 6.2), Vector3(0.6, 1.2, 1.6), 70.0)
	await wait(0.6)
	await shot("20_morning_room_new_shape.jpg")
	frame(p.camera, Vector3(1.8, 1.6, 4.6), Vector3(4.6, 1.0, 1.4), 70.0)
	await wait(0.4)
	await shot("21_morning_bed_and_alcove.jpg")
	lv.notice_vent()
	await wait(0.6)
	await shot("22_vent_noticed.jpg")
	quit()
