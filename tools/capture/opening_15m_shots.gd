extends SceneTree
## Still review shots of the multi-storey opening level (opening_15m_structure.tscn) in a real
## Forward+ window: the player is dropped onto 12 fixed points and ONE PNG is taken per point.
## Never records video; every PNG is capped at 1280x720 (checked after saving, exit 1 otherwise).
## Run (windowed, not headless):
##   Godot_console --path . --rendering-method forward_plus --resolution 1280x720 \
##     -s res://tools/capture/opening_15m_shots.gd -- --seed=1001 [--out=res://.runtime/opening_15m_shots]

const ScenePath := "res://levels/opening_15m/opening_15m_structure.tscn"
const Layout := preload("res://levels/opening_15m/Opening15mLayout.gd")
const MAX_W := 1280
const MAX_H := 720

## name, player feet (world), facing direction on the ground plane. Feet y is re-snapped to the
## floor with a short downward ray (from y+0.9) so stair treads and galleries land cleanly.
var SHOTS := [
	["01_room302", Vector3(0.0, 0.05, -166.0), Vector3(0.3, 0.0, -1.0)],
	["02_spiral_foot", Vector3(3.4, 0.05, -166.0), Vector3(1.0, 0.0, 0.0)],
	["03_spiral_mid", Vector3(4.5, 2.9, -165.0), Vector3(1.0, 0.0, 0.0)],
	["04_atrium_ground", Vector3(0.0, 0.05, 6.0), Vector3(0.0, 0.0, 1.0)],
	["05_gallery", Vector3(-18.5, Layout.Y_UP + 0.05, 16.0), Vector3(1.0, 0.0, 0.0)],
	["06_catwalk", Vector3(0.0, Layout.Y_UP + 0.05, 45.0), Vector3(0.0, 0.0, 1.0)],
	["07_concourse", Vector3(-30.0, 0.05, 46.0), Vector3(0.0, 0.0, 1.0)],
	["08_lift_closet", Vector3(0.0, 0.05, 33.4), Vector3(0.0, 0.0, 1.0)],
	["09_tunnel", Vector3(0.0, Layout.Y_DN + 0.05, 60.0), Vector3(0.0, 0.0, 1.0)],
	["10_clock_hall", Vector3(0.0, 0.05, 104.0), Vector3(0.0, 0.0, 1.0)],
	["11_dining_cellar", Vector3(-118.0, Layout.Y_DN + 0.05, 16.0), Vector3(-1.0, 0.0, 0.0)],
	["12_platform", Vector3(0.0, 0.05, 130.0), Vector3(0.0, 0.0, 1.0)],
]

var run_seed := 1001
var out_dir := "res://.runtime/opening_15m_shots"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			run_seed = int(a.substr(7))
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	if out_dir.begins_with("res://") or out_dir.begins_with("user://"):
		out_dir = ProjectSettings.globalize_path(out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(Vector2i(MAX_W, MAX_H))
	root.size = Vector2i(MAX_W, MAX_H)
	_run.call_deferred()

## Player yaw so the third-person camera looks along `facing` (yaw 0 looks toward -Z).
func _yaw_for(facing: Vector3) -> float:
	return atan2(-facing.x, -facing.z)

func _floor_y(lvl: Node, feet: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = lvl.player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.9, feet + Vector3.DOWN * 3.0)
	q.exclude = [lvl.player.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		print("NOFLOOR ", feet)
		return feet.y
	return float(hit.position.y) + 0.05

func _run() -> void:
	var structure := (load(ScenePath) as PackedScene).instantiate()
	var lvl = structure.get_node("Level")
	lvl.run_seed = run_seed
	root.add_child(structure)
	await physics_frame
	await physics_frame
	for s in SHOTS:
		var shot_name: String = s[0]
		var feet: Vector3 = s[1]
		await physics_frame
		feet.y = _floor_y(lvl, feet)
		lvl.player.spawn_at(feet, _yaw_for(s[2]))
		lvl.player.velocity = Vector3.ZERO
		for i in 10:
			await physics_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_viewport().get_texture().get_image()
		if img.get_width() > MAX_W or img.get_height() > MAX_H:
			var k := minf(float(MAX_W) / img.get_width(), float(MAX_H) / img.get_height())
			img.resize(mini(MAX_W, int(img.get_width() * k)), mini(MAX_H, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
		var path := out_dir.path_join(shot_name + ".png")
		var err := img.save_png(path)
		if err != OK:
			printerr("SAVE_FAIL ", path, " err=", err)
			quit(1)
			return
		var check := Image.load_from_file(path)
		if check == null or check.get_width() > MAX_W or check.get_height() > MAX_H:
			printerr("SIZE_FAIL ", path)
			quit(1)
			return
		print("SHOT %s %dx%d feet=%s" % [path, check.get_width(), check.get_height(), lvl.player.global_position])
	structure.queue_free()
	await process_frame
	quit(0)
