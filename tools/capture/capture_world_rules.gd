extends SceneTree
## Real-window screenshots of the resident world rules (docs/design/world-rules-quantum-spin.md):
## the S-02 quantum testbed, the S-06 spin testbed and the room 302 morning on both leaves.
## Needs a renderer (not --headless):
##   Godot --path . -s res://tools/capture/capture_world_rules.gd
## Writes .runtime/world_rules/NN_*.jpg. The rules are stepped by hand here (host physics off, an
## eye nobody has), so every still shows exactly the state it names.

const QUANTUM := "res://levels/sandbox/test_quantum_rule/test_quantum_rule.tscn"
const SPIN := "res://levels/sandbox/test_spin_rule/test_spin_rule.tscn"
const OPENING := "res://levels/sandbox/test_room302_opening/test_room302_opening.tscn"
const OUT := "res://.runtime/world_rules/"
const NOBODY := Transform3D(Basis.IDENTITY, Vector3(0, -100, 0))

var s: Node3D
var lv   # the level script (AcademyLevelBase); untyped: each level adds its own members
var host: WorldRuleHost
var cam: Camera3D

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

func open(path: String, hold := 2.0) -> void:
	if s != null:
		s.queue_free()
		await process_frame
	s = (load(path) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await wait(hold)
	lv = s.get_node("Level")

## Take the rules off the clock and freeze the player; the player's camera becomes a free eye.
func hold_still() -> void:
	host = lv.world_rules
	host.set_physics_process(false)
	host.eye_provider = func(): return NOBODY
	var p: ShoulderPlayer3D = lv.get_level_player()
	p.controls = false
	p.set_process(false)
	p.set_physics_process(false)
	cam = p.camera
	cam.top_level = true

func frame(from: Vector3, at: Vector3, fov := 66.0) -> void:
	cam.global_transform = Transform3D(Basis.looking_at(at - from, Vector3.UP), from)
	cam.fov = fov
	cam.current = true

## Let the rules publish (three steps) and the frame catch up. The quantum shots skip the steps:
## nobody is looking, so stepping would let the director drift the pieces they set up.
func settle(step := true) -> void:
	if step:
		for i in 3:
			host.step(0.1)
	await wait(0.5)

func blueprint(on: bool) -> void:
	lv.set_blueprint_inspector_visible(on)

func run() -> void:
	root.size = Vector2i(1600, 900)
	await quantum_shots()
	await spin_shots()
	await opening_shots()
	quit()

# ── S-02 quantum testbed ─────────────────────────────────────────────────────

func quantum_shots() -> void:
	await open(QUANTUM)
	hold_still()
	var d: ObservationDirector = host.system("S-02").director
	d.sounds = false
	frame(Vector3(8.5, 2.3, 7.7), Vector3(2.0, 0.9, 1.0), 74.0)
	await settle(false)
	await shot("01_quantum_foyer.jpg")
	d.switch_lamp("vault_circuit")
	frame(Vector3(4.5, 1.6, 4.4), Vector3(4.5, 1.3, 0.0), 64.0)
	await settle(false)
	await shot("02_quantum_vault_wall_circuit_on.jpg")
	d.switch_lamp("vault_circuit")
	d.sector("vault_door").flip()
	await settle(false)
	await shot("03_quantum_vault_now_a_door.jpg")
	d.sector("side_door").flip()
	frame(Vector3(5.2, 1.6, 3.5), Vector3(9.0, 1.1, 3.5), 64.0)
	await settle(false)
	await shot("04_quantum_side_door_wall_to_door.jpg")
	d.sector("side_door").flip()
	await settle(false)
	await shot("05_quantum_side_door_door_to_grate.jpg")
	frame(Vector3(1.8, 1.6, 3.4), Vector3(0.12, 1.25, 3.4), 58.0)
	await settle(false)
	await shot("06_quantum_mirror_holds_side_door.jpg")
	d.sector("chalkboard").flip()
	d.sector("chalkboard").flip()
	lv._route_level_action("obs_anchor:board_photo", {})
	frame(Vector3(2.7, 1.6, 6.5), Vector3(0.2, 1.3, 6.3), 62.0)
	await settle(false)
	await shot("07_quantum_board_code_photo_pinned.jpg")
	blueprint(true)
	frame(Vector3(8.5, 3.0, 7.7), Vector3(2.5, 0.6, 1.5), 74.0)
	await wait(0.6)
	await shot("08_quantum_blueprint_F2.jpg")
	blueprint(false)

# ── S-06 spin testbed ────────────────────────────────────────────────────────

func spin_shots() -> void:
	await open(SPIN)
	hold_still()
	var spin = host.system("S-06")
	spin.sounds = false
	# ½ spin: the same view on both leaves.
	frame(Vector3(6.4, 1.7, -2.4), Vector3(0.5, 1.3, -8.5), 76.0)
	await settle()
	await shot("10_spin_half_leaf0.jpg")
	spin.cut("atrium").phase = 1
	await settle()
	await shot("11_spin_half_leaf1.jpg")
	spin.cut("atrium").phase = 0
	# ⅓ spin: the three globes, white / red / blue.
	# The hall forgets its laps once you leave it: stand inside it, behind the camera.
	lv.get_level_player().global_position = Vector3(8.6, 0, 6.6)
	frame(Vector3(9.0, 1.7, 6.4), Vector3(14.5, 1.3, 0.0), 76.0)
	for k in 3:
		spin.cut("atrium3").phase = k
		await settle()
		await shot("%d_spin_third_leaf%d.jpg" % [12 + k, k])
	spin.cut("atrium3").phase = 0
	# Winding: both boards lit, the vault open.
	var a = spin.cut("a")
	var b = spin.cut("b")
	a.winding = 3
	b.winding = -2
	frame(Vector3(3.0, 1.9, 8.7), Vector3(3.0, 1.1, 15.8), 78.0)
	await settle()
	await shot("15_spin_winding_boards_vault_open.jpg")
	a.winding = 0
	b.winding = 0
	# Ring: down the west leg, through the seam.
	frame(Vector3(-10.75, 1.6, -0.9), Vector3(-10.75, 1.3, 5.0), 70.0)
	await settle()
	await shot("16_spin_ring_west_leg_seam.jpg")
	blueprint(true)
	frame(Vector3(3.0, 7.5, 1.5), Vector3(3.0, 0.0, -6.5), 70.0)
	await wait(0.6)
	await shot("17_spin_blueprint_F2_atrium.jpg")
	frame(Vector3(-7.0, 9.0, 9.5), Vector3(-7.0, 0.0, 3.0), 70.0)
	await wait(0.4)
	await shot("18_spin_blueprint_F2_ring.jpg")
	blueprint(false)

# ── room 302 morning ─────────────────────────────────────────────────────────

func opening_shots() -> void:
	await open(OPENING, 0.5)
	lv.pace = 0.05
	lv.director.sounds = false
	var t := 0.0
	while not lv.beats.has("awake") and t < 60.0:
		await wait(0.2)
		t += 0.2
	await wait(0.4)
	lv.phase = "capture"   # keep the vent from cueing its scene while we look
	hold_still()
	var spin = host.system("S-06")
	spin.sounds = false
	# Out of the shot (a jump: the rule loses track, no crossing is judged).
	lv.get_level_player().global_position = Vector3(3.9, 0, 6.4)
	frame(Vector3(3.7, 1.6, 3.4), Vector3(1.2, 2.1, 1.0), 72.0)
	await settle()
	await shot("20_r302_leaf0_plaster.jpg")
	spin.cut("room302").phase = 1
	await settle()
	await shot("21_r302_leaf1_vent.jpg")
	frame(Vector3(2.0, 1.7, 3.9), Vector3(4.3, 1.9, 2.8), 62.0)
	await settle()
	await shot("22_r302_leaf1_clock_cold_light.jpg")
	spin.cut("room302").phase = 0
	frame(Vector3(2.0, 1.7, 3.9), Vector3(4.3, 1.9, 2.8), 62.0)
	await settle()
	await shot("23_r302_leaf0_clock_warm_light.jpg")
	blueprint(true)
	frame(Vector3(3.9, 3.2, 1.6), Vector3(2.2, 0.0, 6.0), 76.0)
	await wait(0.6)
	await shot("24_r302_blueprint_F2_column_cut.jpg")
	blueprint(false)
