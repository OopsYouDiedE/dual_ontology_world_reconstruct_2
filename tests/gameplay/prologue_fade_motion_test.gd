extends SceneTree
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Stage := preload("res://levels/prologue_imperial_tower/PrologueImperialTower.tscn")
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var off_out := await trial(false, false)
	var on_out := await trial(true, false)
	var off_in := await trial(false, true)
	var on_in := await trial(true, true)
	print("FADE MOTION outward off/on=", off_out, "/", on_out, " inward off/on=", off_in, "/", on_in)
	quit(0 if off_out > 0 and on_out >= off_out * 1.15 and off_in > 0 and absi(on_in - off_in) <= 1 else 1)

func trial(active: bool, inward: bool) -> int:
	var level := Stage.instantiate()
	root.add_child(level)
	var zone := level.get_node("MemoryFadeBoundaryZones/MemoryFadeBoundaryZone_NW") as Area3D
	zone.monitoring = active
	var p := Player.new()
	p.hero_id = "quer"
	p.position = Vector3(92.0, 18.05, -41.6 if inward else -39.0)
	level.add_child(p)
	for _index in range(30):
		await physics_frame
	p.set_ai_input(Vector3.BACK if inward else Vector3.FORWARD, PI if inward else 0.0)
	var result := -1
	for tick in range(760):
		await physics_frame
		if (p.global_position.z > -39.0 if inward else p.global_position.z < -41.6):
			if p.is_on_floor():
				result = tick + 1
			break
	level.queue_free()
	await process_frame
	return result
