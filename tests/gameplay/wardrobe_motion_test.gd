extends SceneTree

const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Driver := preload("res://gameplay/crossing/GarmentMotion.gd")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)


func run() -> void:
	for name in ["detective", "hale", "quer", "lucian"]:
		var player := Player.new()
		player.hero_id = name
		root.add_child(player)
		var parent: Node3D = player.visual
		var motion := parent.find_child("GarmentMotion", true, false) as Driver
		var animation: AnimationPlayer = parent.get_meta("animation_player")
		check(motion != null, "Missing driver " + name)
		if motion == null:
			player.free()
			continue
		check(motion.hip >= 0 and motion.knees.size() == 2, "Unbound rig " + name)
		var materials := {}
		for m in motion.parts:
			for j in m.mesh.get_surface_count():
				var uv: PackedVector2Array = m.mesh.surface_get_arrays(j)[Mesh.ARRAY_TEX_UV2]
				for p in uv:
					if p.y > 0.001:
						materials[roundi(p.x * 8)] = true
		check(materials.has(5) and materials.has(3), "Missing knit or cotton")
		if name != "quer":
			check(materials.has(2), "Missing workwear or trouser response")
		if name == "quer":
			check(materials.has(6) and materials.has(4), "Skirt or scarf missing")
		if name in ["detective", "lucian"]:
			check(materials.has(7), "Tail panels missing")
		for layer in range(3):
			player.outfit = layer
			for clip in ["idle","walk","run","crouch_idle","interact"]:
				animation.play(clip,0.0)
				for frame in 30:
					animation.seek(animation.current_animation_length * frame / 30.0, true)
					motion._process(1.0 / 60.0)
					for i in motion.offset.size():
						check(motion.offset[i].is_finite() and motion.offset[i].length() <= Driver.MODES[i].w + 0.0001, "Unbounded motion")
		parent.position.x += 2.0
		motion._process(1.0 / 60.0)
		check(motion.offset[0].is_zero_approx(),"Teleport did not reset cloth")
		for i in 12:
			motion.advance(1.0 / 120.0, Vector3(7.0,0,0))
		check(motion.offset[3].x > motion.offset[1].x, "Silk should deflect more than canvas")
		print(name," modes=",materials.keys()," displacement mm=",[motion.offset[0].x * 1000,motion.offset[1].x * 1000,motion.offset[2].x * 1000,motion.offset[3].x * 1000,motion.offset[4].x * 1000])
		for i in 360:
			motion.advance(1.0 / 120.0,Vector3.ZERO)
		for d in motion.offset:
			check(d.length() < 0.0001,"Failure to settle")
		player.free()
	print("Wardrobe motion 1800 pose samples, failures=",failures)
	quit(int(failures != 0))
