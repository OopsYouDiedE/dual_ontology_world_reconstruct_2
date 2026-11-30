extends SceneTree
## Walkability map around the wake cot, probed with the player's own collision shape: prints an
## ASCII plan (10 cm cells) of the dormitory end, marks the stand point `@`, and reports whether
## the stand point is connected to the nave (flood fill). Run headless:
##   Godot_console --headless --path . -s res://tools/playtest/probe_wake_pocket.gd -- --run-seed=1

const RunScene := preload("res://app/Run.tscn")
const CELL := 0.1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game: Node = RunScene.instantiate()
	root.add_child(game)
	for i in 10:
		await physics_frame
	var player: CharacterBody3D = game.room_view._player
	var shape: Shape3D = null
	var shape_xf := Transform3D.IDENTITY
	for c in player.get_children():
		if c is CollisionShape3D and not (c as CollisionShape3D).disabled:
			shape = (c as CollisionShape3D).shape
			shape_xf = (c as CollisionShape3D).transform
			break
	print("player shape: ", shape, " ", shape.get("radius"), " h=", shape.get("height"), " at ", shape_xf.origin)
	var cot: Vector3 = game.room_view.hall_opening_anchors().cot
	var Opening := load("res://gameplay/crossing/HallOpeningSequence.gd")
	var stand: Vector3 = cot + Vector3(Opening.STAND_EYE.x, 0, Opening.STAND_EYE.z)
	print("cot ", cot, " stand ", stand)
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = player.collision_mask
	q.exclude = [player.get_rid()]
	var lo := Vector2(cot.x - 2.0, cot.z - 3.0)
	var nx := int(6.5 / CELL)
	var nz := int(6.0 / CELL)
	var free := {}
	for x in nx:
		for z in nz:
			var w := Vector3(lo.x + (x + 0.5) * CELL, 0.0, lo.y + (z + 0.5) * CELL)
			q.transform = Transform3D(Basis.IDENTITY, w + shape_xf.origin + Vector3.UP * 0.03)
			if space.intersect_shape(q, 1).is_empty():
				free[Vector2i(x, z)] = true
	var start := Vector2i(int((stand.x - lo.x) / CELL), int((stand.z - lo.y) / CELL))
	var seen := {start: true}
	var todo := [start]
	var edge := false
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if c.x <= 0 or c.y <= 0 or c.x >= nx - 1 or c.y >= nz - 1:
			edge = true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if free.has(n) and not seen.has(n):
				seen[n] = true
				todo.append(n)
	for z in nz:
		var line := ""
		for x in nx:
			var c := Vector2i(x, z)
			line += "@" if c == start else ("o" if seen.has(c) else ("." if free.has(c) else "#"))
		print("%6.2f %s" % [lo.y + (z + 0.5) * CELL, line])
	print("x from %.2f, start free: %s, reachable cells %d, escapes window: %s" % [lo.x, free.has(start), seen.size(), edge])
	print("PROBE_DONE")
	quit(0)
