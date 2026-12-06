extends RefCounted
class_name StreamingPassage
## Box-built connectors that join two streamed zones across open air: a walkway / stair flight between two
## surface points, and a door frame for an opening carved in a wall. Everything is plain StaticBody3D boxes so
## it behaves like the rest of the generated geometry (and BoxCarver can cut it).

const MAX_RAMP_SLOPE: float = 0.30      # rise / run above which the walkway becomes a stair flight
const STEP_RISE: float = 0.18
const STEP_MIN_RUN: float = 0.28
const RAIL_H: float = 1.05
const RAIL_END_TRIM: float = 0.7


## Walkway from surface point `a` to surface point `b` (the player's feet touch the line a-b).
static func build_walkway(parent: Node3D, a: Vector3, b: Vector3, width: float, floor_mat: Material, rail_mat: Material, with_rails: bool = true, node_name: String = "Walkway") -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	parent.add_child(root)
	var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var run := flat.length()
	var dy := b.y - a.y
	if run < 0.05:
		return root
	var fwd_h := flat / run
	var right := Vector3.UP.cross(fwd_h).normalized()
	if absf(dy) / run <= MAX_RAMP_SLOPE:
		var length := Vector3(run, dy, 0.0).length() + 0.02
		var dir3 := (b - a).normalized()
		var up := dir3.cross(right).normalized()
		var thick := 0.3
		var centre := (a + b) * 0.5 - up * (thick * 0.5)
		_body(root, Transform3D(Basis(right, up, dir3), centre), Vector3(width, thick, length), floor_mat, "Slab")
	else:
		var n := maxi(2, int(ceil(absf(dy) / STEP_RISE)))
		while run / float(n) < STEP_MIN_RUN and n > 2:
			n -= 1
		var step_run := run / float(n)
		var step_dy := dy / float(n)
		for i in range(n):
			var top := a.y + step_dy * float(i + 1)
			var base := a + Vector3(flat.x, 0.0, flat.z) * ((float(i) + 0.5) / float(n))
			var thick2 := 0.34
			var c := Vector3(base.x, top - thick2 * 0.5, base.z)
			_body(root, Transform3D(Basis(right, Vector3.UP, fwd_h), c), Vector3(width, thick2, step_run + 0.02), floor_mat, "Step_%d" % i)
	if with_rails:
		var dir_r := (b - a).normalized()
		var up_r := dir_r.cross(right).normalized()
		# rails stop short of both ends: the tilted end face of a slanted rail would otherwise poke into the
		# landing and clip a player who turns off the last step
		var len_r := maxf(0.5, (b - a).length() - 2.0 * RAIL_END_TRIM)
		for side in [-1.0, 1.0]:
			var c2: Vector3 = (a + b) * 0.5 + right * (side * (width * 0.5 - 0.04)) + up_r * (RAIL_H * 0.5)
			_body(root, Transform3D(Basis(right, up_r, dir_r), c2), Vector3(0.08, RAIL_H, len_r), rail_mat, "Rail")
	return root


## Door frame around an opening whose floor centre is at `xf.origin`, facing `xf.basis.z` (the opening axis).
static func build_door_frame(parent: Node3D, xf: Transform3D, width: float, height: float, depth: float, mat: Material, node_name: String = "DoorFrame") -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	parent.add_child(root)
	root.global_transform = xf
	var jamb := 0.22
	_body(root, Transform3D(Basis.IDENTITY, Vector3(-(width + jamb) * 0.5, height * 0.5, 0)), Vector3(jamb, height, depth), mat, "JambL")
	_body(root, Transform3D(Basis.IDENTITY, Vector3((width + jamb) * 0.5, height * 0.5, 0)), Vector3(jamb, height, depth), mat, "JambR")
	_body(root, Transform3D(Basis.IDENTITY, Vector3(0, height + jamb * 0.5, 0)), Vector3(width + 2.0 * jamb, jamb, depth), mat, "Lintel")
	return root


static func _body(parent: Node3D, local_xf: Transform3D, size: Vector3, mat: Material, node_name: String) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 1
	parent.add_child(body)
	body.transform = local_xf
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
