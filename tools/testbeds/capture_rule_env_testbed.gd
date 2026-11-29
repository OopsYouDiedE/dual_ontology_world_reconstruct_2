extends SceneTree
## Real-window screenshots of the rule / environment testbed and of the gallery's teammate
## group (docs/production/tools-guide.md §7). Needs a renderer (not --headless):
##   Godot --path . -s res://tools/testbeds/capture_rule_env_testbed.gd
## Writes docs/production/media/tools/32–35_*.jpg.

const TESTBED := "res://levels/testbeds/rule_env_testbed.tscn"
const GALLERY := "res://world/building/gallery/StructureGallery.tscn"
const OUT := "res://docs/production/media/tools/"

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

func shot(file: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_jpg(ProjectSettings.globalize_path(OUT + file), 0.86)
	print("saved ", file, " ", img.get_size())

func run() -> void:
	root.size = Vector2i(1600, 900)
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
