extends RefCounted
class_name BoxCarver
## Boolean "box minus volume" for generated level geometry: opens real doorways / shafts in walls that were
## authored as plain BoxMesh + BoxShape3D pieces. Boxes whose frame is aligned with the cut volume are split
## into the remaining slabs (mesh and collider alike); anything else that sits inside the volume is hidden
## and its collision disabled. Works on world-space volumes so the zone transform does not matter.
##
## var stats := BoxCarver.carve(zone_root, volume_xform, Vector3(2.0, 2.7, 1.6))
##   volume_xform  centre + orientation of the cut (world space), size = full extents.

const MIN_PIECE: float = 0.03
const ALIGN_EPS: float = 0.0005


static func carve(scope: Node, volume: Transform3D, size: Vector3, remove_unsplittable: bool = true) -> Dictionary:
	var stats := {"split_meshes": 0, "split_shapes": 0, "removed": 0, "pieces": 0}
	var half := size * 0.5
	var radius := half.length()
	var targets: Array[Node] = []
	_gather(scope, volume.origin, radius + 6.0, targets)
	for n in targets:
		if not is_instance_valid(n):
			continue
		if n is MeshInstance3D:
			_carve_mesh(n as MeshInstance3D, volume, half, remove_unsplittable, stats)
		elif n is CollisionShape3D:
			_carve_shape(n as CollisionShape3D, volume, half, remove_unsplittable, stats)
	return stats


static func _gather(n: Node, centre: Vector3, reach: float, out: Array[Node]) -> void:
	if n is MeshInstance3D or n is CollisionShape3D:
		var n3 := n as Node3D
		if n3.global_position.distance_to(centre) <= reach + _rough_extent(n):
			out.append(n)
	for c in n.get_children():
		_gather(c, centre, reach, out)


static func _rough_extent(n: Node) -> float:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		return (n as MeshInstance3D).mesh.get_aabb().size.length() * 0.5
	if n is CollisionShape3D and (n as CollisionShape3D).shape is BoxShape3D:
		return ((n as CollisionShape3D).shape as BoxShape3D).size.length() * 0.5
	return 4.0


# --- mesh -------------------------------------------------------------------------------------------------

static func _carve_mesh(mi: MeshInstance3D, volume: Transform3D, half: Vector3, remove_other: bool, stats: Dictionary) -> void:
	if mi.mesh == null or not mi.visible:
		return
	var gx := mi.global_transform
	if mi.mesh is BoxMesh:
		var size: Vector3 = (mi.mesh as BoxMesh).size
		var res := _split(gx, size, volume, half)
		if res["mode"] == "none":
			return
		var pieces: Array = res["pieces"]
		var parent := mi.get_parent()
		for i in range(pieces.size()):
			var pc: Dictionary = pieces[i]
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = pc["size"]
			bm.material = (mi.mesh as BoxMesh).material
			m.mesh = bm
			m.material_override = mi.material_override
			m.cast_shadow = mi.cast_shadow
			m.layers = mi.layers
			m.name = "%s_c%d" % [mi.name, i]
			parent.add_child(m)
			m.transform = mi.transform * Transform3D(Basis.IDENTITY, pc["offset"])
			stats["pieces"] += 1
		mi.visible = false
		mi.queue_free()
		stats["split_meshes"] += 1
	elif remove_other:
		var bb := gx * mi.mesh.get_aabb()
		if _touches(volume, half, bb):
			mi.visible = false
			stats["removed"] += 1


# --- collider ---------------------------------------------------------------------------------------------

static func _carve_shape(cs: CollisionShape3D, volume: Transform3D, half: Vector3, remove_other: bool, stats: Dictionary) -> void:
	if cs.shape == null or cs.disabled:
		return
	var gx := cs.global_transform
	if cs.shape is BoxShape3D:
		var size: Vector3 = (cs.shape as BoxShape3D).size
		var res := _split(gx, size, volume, half)
		if res["mode"] == "none":
			return
		var pieces: Array = res["pieces"]
		var parent := cs.get_parent()
		for i in range(pieces.size()):
			var pc: Dictionary = pieces[i]
			var c := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = pc["size"]
			c.shape = bs
			c.name = "%s_c%d" % [cs.name, i]
			parent.add_child(c)
			c.transform = cs.transform * Transform3D(Basis.IDENTITY, pc["offset"])
			stats["pieces"] += 1
		cs.disabled = true
		cs.queue_free()
		stats["split_shapes"] += 1
	elif remove_other:
		var sb := cs.shape.get_debug_mesh()
		var bb := AABB(gx.origin, Vector3.ZERO)
		if sb != null:
			bb = gx * sb.get_aabb()
		if _touches(volume, half, bb):
			cs.disabled = true
			stats["removed"] += 1


# --- geometry ---------------------------------------------------------------------------------------------

## True when the world AABB of a non-box object penetrates the cut volume (circumscribed box) by more than 0.1 m
## on every axis -- such objects cannot be split, so they are removed whole.
static func _touches(volume: Transform3D, half: Vector3, bb: AABB) -> bool:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var pt := volume * Vector3(half.x * sx, half.y * sy, half.z * sz)
				lo = Vector3(minf(lo.x, pt.x), minf(lo.y, pt.y), minf(lo.z, pt.z))
				hi = Vector3(maxf(hi.x, pt.x), maxf(hi.y, pt.y), maxf(hi.z, pt.z))
	var inter := AABB(lo, hi - lo).intersection(bb)
	return inter.size.x > 0.1 and inter.size.y > 0.1 and inter.size.z > 0.1


static func _inside(volume: Transform3D, half: Vector3, p: Vector3) -> bool:
	var l := volume.affine_inverse() * p
	return absf(l.x) <= half.x and absf(l.y) <= half.y and absf(l.z) <= half.z


## Result {"mode": "none"|"drop"|"pieces", "pieces": [{"size","offset"}...]} in the box's local frame.
## "none": the box does not touch the volume (or touches it but is not frame-aligned and its centre is outside);
## "drop": the box is swallowed by the volume (or unsplittable with its centre inside); "pieces": remaining slabs.
static func _split(box_xf: Transform3D, size: Vector3, volume: Transform3D, half: Vector3) -> Dictionary:
	var rel := box_xf.affine_inverse() * volume   # volume expressed in the box frame
	var c := rel.origin
	var vhalf := Vector3.ZERO
	var aligned := true
	var perm := [-1, -1, -1]
	for vi in range(3):
		var col: Vector3 = rel.basis[vi]
		var len := col.length()
		if len < 0.0001:
			return _NONE
		var d: Vector3 = col / len
		var found := -1
		for bi in range(3):
			if absf(absf(d[bi]) - 1.0) < ALIGN_EPS:
				found = bi
		if found < 0 or perm[found] >= 0:
			aligned = false
			break
		perm[found] = vi
		vhalf[found] = half[vi] * len
	if not aligned:
		# Box and cut are rotated against each other: cut the circumscribed box of the volume (slightly generous,
		# but keeps every remaining piece an ordinary box).
		var lo_c := Vector3(INF, INF, INF)
		var hi_c := Vector3(-INF, -INF, -INF)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var pt := rel * Vector3(half.x * sx, half.y * sy, half.z * sz)
					lo_c = Vector3(minf(lo_c.x, pt.x), minf(lo_c.y, pt.y), minf(lo_c.z, pt.z))
					hi_c = Vector3(maxf(hi_c.x, pt.x), maxf(hi_c.y, pt.y), maxf(hi_c.z, pt.z))
		c = (lo_c + hi_c) * 0.5
		vhalf = (hi_c - lo_c) * 0.5
	var lo := Vector3.ZERO
	var hi := Vector3.ZERO
	var b_half := size * 0.5
	for i in range(3):
		lo[i] = maxf(-b_half[i], c[i] - vhalf[i])
		hi[i] = minf(b_half[i], c[i] + vhalf[i])
		if hi[i] - lo[i] <= 0.001:
			return _NONE
	var region_lo := -b_half
	var region_hi := b_half
	var out: Array = []
	for i in range(3):
		if lo[i] - region_lo[i] > MIN_PIECE:
			out.append(_slab(region_lo, region_hi, i, region_lo[i], lo[i]))
		if region_hi[i] - hi[i] > MIN_PIECE:
			out.append(_slab(region_lo, region_hi, i, hi[i], region_hi[i]))
		region_lo[i] = lo[i]
		region_hi[i] = hi[i]
	return {"mode": "pieces", "pieces": out}


const _NONE := {"mode": "none", "pieces": []}


static func _slab(rlo: Vector3, rhi: Vector3, axis: int, a: float, b: float) -> Dictionary:
	var lo := rlo
	var hi := rhi
	lo[axis] = a
	hi[axis] = b
	return {"size": hi - lo, "offset": (hi + lo) * 0.5}
