extends SceneTree
## Real-window screenshots of the rule / environment testbed and of the gallery's teammate
## group (docs/production/tools-guide.md §7). Needs a renderer (not --headless):
##   Godot --path . -s res://tools/capture/capture_rule_env_testbed.gd
## Writes docs/production/media/tools/32–35_*.jpg.
## With `-- --stages` it instead plays every consequence staging of the testbed and saves one frame
## of each in mid-play (and Hale's collapse) to .runtime/rule_env_stages/NN_<rule>_<kind>.jpg:
##   Godot --path . -s res://tools/capture/capture_rule_env_testbed.gd -- --stages

const TESTBED := "res://levels/sandbox/test_rule_env/test_rule_env.tscn"
const GALLERY := "res://world/building/gallery/StructureGallery.tscn"
const OUT := "res://docs/production/media/tools/"
const STAGE_OUT := "res://.runtime/rule_env_stages/"

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

func shot(file: String, dir := OUT) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	if img == null:
		print("no frame (headless renderer): ", file)
		return
	img.save_jpg(ProjectSettings.globalize_path(dir + file), 0.86)
	print("saved ", file, " ", img.get_size())

func run() -> void:
	root.size = Vector2i(1600, 900)
	if "--stages" in OS.get_cmdline_user_args():
		await run_stages()
		quit()
		return
	var s: Node3D = (load(TESTBED) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await wait(1.5)
	var lv := s.get_node("Level")
	var v := s.get_node("Visitor")
	var hale := s.get_node("Hale")
	hale.process_mode = Node.PROCESS_MODE_DISABLED
	# Archive: the pocket pales and tilts the table lantern in still air.
	v.look_from(Vector3(12.2, 0, 18.4), Vector3(13.6, 0.95, 20.2))
	await wait(1.2)
	await shot("32_testbed_archive_lantern.jpg")
	# Wet corridor: the floor tide condenses into mist and rises.
	s.get_node("Environment/WetTide").begin_rise(0.05)
	lv.sys.elapsed += 12.0
	v.look_from(Vector3(5, 0, 8.6), Vector3(5, 0.6, 15.5))
	await wait(1.0)
	await shot("33_testbed_wet_tide.jpg")
	s.get_node("Environment/WetTide").begin_rise(0.0)
	lv.reset_episode()
	await wait(1.0)
	# Hale walks into 08 (blind): the urgent "Stop!" is his group's only hotspot.
	hale.process_mode = Node.PROCESS_MODE_INHERIT
	hale.global_position = Vector3(25, 0, 4)
	await wait(0.8)
	hale.global_position = Vector3(25, 0, 12)
	hale.state = hale.State.HOLD
	v.look_from(Vector3(23.0, 0, 9.6), Vector3(25, 1.4, 12))
	await wait(2.0)
	await shot("34_testbed_hale_stop.jpg")
	hale.on_teammate_order("stop", {})
	s.queue_free()
	await wait(0.5)
	# Gallery hall 4: Q calls Hale; his orders are the group's hotspots.
	var g: Node3D = (load(GALLERY) as PackedScene).instantiate()
	root.add_child(g)
	current_scene = g
	await wait(2.0)
	var visitor := g.get_node("Visitor")
	var level := g.get_node("Level")
	var h: Node3D = level.hale
	visitor.look_from(h.global_position + Vector3(0.6, 0, 3.4), h.global_position + Vector3(0, 1.3, 0))
	var q := InputEventKey.new()
	q.physical_keycode = KEY_Q
	q.pressed = true
	level.runtime.handle_input(q)
	await wait(1.2)
	await shot("35_gallery_hale_orders.jpg")
	quit()

## One frame of a consequence staging, in mid-play (60 % of its length), then let it finish.
func stage_shot(lv: Node, file: String) -> void:
	var t := 0.0
	while lv.stage_phase != "playing" and t < 3.0:
		await wait(0.05)
		t += 0.05
	await wait(float(lv.stage_seconds) * 0.6)
	await shot(file, STAGE_OUT)
	t = 0.0
	while lv.fainting and t < 12.0:
		await wait(0.1)
		t += 0.1
	await wait(0.3)

func run_stages() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(STAGE_OUT))
	var s: Node3D = (load(TESTBED) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await wait(1.5)
	var lv := s.get_node("Level")
	var v := s.get_node("Visitor")
	var hale := s.get_node("Hale")
	hale.process_mode = Node.PROCESS_MODE_DISABLED
	hale.global_position = Vector3(33, 0, 4)
	# 01 inhalation: the floor layer closes over the head.
	v.look_from(Vector3(5, 0, 12), Vector3(5, 1.2, 15))
	s.get_node("Environment/WetTide").begin_rise(0.05)
	lv.sys.elapsed += 42.0
	await stage_shot(lv, "01_01_inhalation.jpg")
	# 04 layer_stirred: the wick turned up in the archive.
	v.look_from(Vector3(13.2, 0, 19.6), Vector3(13.6, 1.0, 20.2))
	await wait(0.8)
	lv._on_level_action("wick_up", {})
	await stage_shot(lv, "02_04_layer_stirred.jpg")
	# 05 cognitive_overload: the custodian walks up to you in the wet corridor.
	var cw := s.get_node("Environment/CustodianWet")
	var cp: Vector3 = cw.position_at(lv.sys.elapsed + 0.6)
	v.look_from(cp + Vector3(1.0, 0, 1.2), cp + Vector3(0, 1.2, 0))
	await wait(0.4)
	lv._consequence("faint_reset", "05")
	await stage_shot(lv, "03_05_custodian.jpg")
	# 06: the figure in the glass catches up.
	v.look_from(Vector3(5, 0, 21.5), Vector3(5, 1.5, 23.9))
	await wait(0.6)
	lv._consequence("faint_reset", "06")
	await stage_shot(lv, "04_06_glass.jpg")
	# 07: the door slams, the bolt goes home, the custodian on the far side.
	s.get_node("Movers/ArchiveDoor").open()
	v.look_from(Vector3(15, 0, 17.4), Vector3(15, 1.4, 14.5))
	await wait(1.2)
	lv._consequence("faint_reset", "07")
	await stage_shot(lv, "05_07_door.jpg")
	# 03 topology_lost: the loop corridor's lamps go out.
	s.get_node("Environment/LoopCorridor").active = true
	v.look_from(Vector3(32, 0, 21.0), Vector3(32, 1.6, 26))
	await wait(0.5)
	lv._consequence("faint_reset", "03")
	await stage_shot(lv, "06_03_lamps_out.jpg")
	s.get_node("Environment/LoopCorridor").active = false
	# 08 memory_lock: the clocks whirl and lock.
	v.look_from(Vector3(25, 0, 12), Vector3(25, 1.8, 16))
	await wait(0.6)
	lv._consequence("faint_reset", "08")
	await stage_shot(lv, "07_08_clocks.jpg")
	# H2 boundary_merge: the far side's light through the sea window.
	v.look_from(Vector3(2.0, 0, 20), Vector3(-2, 1.6, 20))
	await wait(0.5)
	lv._consequence("boundary_merge", "H2")
	await stage_shot(lv, "08_H2_sea_light.jpg")
	# H3 clue_corruption: ink over the readings.
	v.look_from(Vector3(23.0, 0, 19.5), Vector3(21.6, 0.9, 17.0))
	await wait(0.5)
	lv._consequence("clue_corruption", "H3")
	await stage_shot(lv, "09_H3_ink.jpg")
	# H4 cavity_collapse: the zone is drawn into the empty slot.
	var slot: Vector3 = s.get_node("Props/Slot_Chest").global_position
	v.look_from(Vector3(25, 0, 18.4), slot + Vector3(0, 0.6, 0))
	await wait(0.5)
	lv._consequence("cavity_collapse", "H4", slot)
	await stage_shot(lv, "10_H4_cavity.jpg")
	# H6 rearranged: carried to another partition's place.
	v.look_from(Vector3(25, 0, 20), Vector3(25, 1.2, 23))
	await wait(0.5)
	lv._consequence("rearranged", "H6")
	await stage_shot(lv, "11_H6_rearranged.jpg")
	# Hale (04, not stopped): his lantern fights and dies where he stands, then he collapses.
	hale.process_mode = Node.PROCESS_MODE_INHERIT
	hale.global_position = Vector3(13.4, 0, 18.6)
	hale.reset_staging()
	v.look_from(Vector3(11.4, 0, 18.0), Vector3(13.4, 1.0, 18.6))
	await wait(0.6)
	lv.on_actor_mistake(hale, "04")
	await wait(1.2)
	await shot("12_hale_04_lantern.jpg", STAGE_OUT)
	await wait(2.0)
	await shot("13_hale_04_down.jpg", STAGE_OUT)
	await wait(0.3)
	print("rule_env stage frames in ", ProjectSettings.globalize_path(STAGE_OUT))
