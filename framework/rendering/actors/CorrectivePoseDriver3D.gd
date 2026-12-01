extends SkeletonModifier3D
## Pose-space-deformation (PSD) corrective driver.
##
## Reads a driving bone's local rotation relative to its rest (or identity), decomposes it into
## swing / twist about a bone-local twist axis, maps the chosen angle through a smooth ramp and
## writes the result to every MeshInstance3D blend shape of the same name. Data driven: entries
## whose bone or shape does not exist on this character are skipped silently.
##
## Data format (from `<hero>.correctives.json` or glTF extras key "correctives"):
## {
##   "version": 1,
##   "correctives": [
##     { "shape": "corr_elbow_l", "bone": "mixamorig:LeftForeArm",
##       "measure": "swing",          # swing | twist | swing_signed
##       "twist_axis": [0, 1, 0],     # bone-local; default +Y (Blender / Mixamo bone direction)
##       "swing_axis": [1, 0, 0],     # only for swing_signed: bone-local hinge axis
##       "start_deg": 0, "end_deg": 125,
##       "curve": "smoothstep",       # smoothstep | linear | smootherstep
##       "reference": "rest",         # rest | identity
##       "max_weight": 1.0,
##       "mesh": "" }                 # optional MeshInstance3D name filter
##   ]
## }
## A bare array of entries, or a Dictionary keyed by shape name, is accepted too.

## Parsed entries: {shape, bone, measure, axis, hinge, start, end, curve, reference, max, mesh, targets}
var entries: Array[Dictionary] = []
## Last written weight per shape (inspection / tests).
var weights := {}

## Parse `data` and bind it to `skel` and the meshes below `mesh_root`. Returns the number of
## entries that drive at least one existing blend shape.
func configure(data: Variant, skel: Skeleton3D, mesh_root: Node) -> int:
	entries.clear()
	weights.clear()
	if skel == null or mesh_root == null:
		return 0
	var meshes: Array[MeshInstance3D] = []
	for m in mesh_root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_blend_shape_count() > 0:
			meshes.append(mi)
	for raw in normalize(data):
		var e := raw as Dictionary
		var shape := str(e.get("shape", e.get("shape_key", e.get("name", ""))))
		var bone := find_bone(skel, str(e.get("bone", e.get("driver_bone", e.get("driver", "")))))
		if shape == "" or bone < 0:
			continue
		var mesh_filter := str(e.get("mesh", ""))
		var targets: Array = []
		for mi in meshes:
			if mesh_filter != "" and mi.name != mesh_filter:
				continue
			var idx := mi.find_blend_shape_by_name(StringName(shape))
			if idx >= 0:
				targets.append([mi, idx])
		if targets.is_empty():
			continue
		var start := float(e.get("start_deg", e.get("angle_start", e.get("start", 0.0))))
		var end := float(e.get("end_deg", e.get("angle_end", e.get("end", 90.0))))
		entries.append({
			"shape": shape, "bone": bone,
			"measure": str(e.get("measure", e.get("decomposition", e.get("mode", "swing")))).to_lower(),
			"axis": _vec(e.get("twist_axis", e.get("axis", null)), Vector3.UP),
			"hinge": _vec(e.get("swing_axis", e.get("hinge_axis", null)), Vector3.RIGHT),
			"start": start, "end": end,
			"curve": str(e.get("curve", "smoothstep")).to_lower(),
			"reference": str(e.get("reference", "rest")).to_lower(),
			"max": float(e.get("max_weight", 1.0)),
			"targets": targets,
		})
		weights[shape] = 0.0
	return entries.size()

## Zero every driven blend shape (used when the feature is switched off).
func clear_weights() -> void:
	for e in entries:
		_write(e, 0.0)

func _process_modification_with_delta(_delta: float) -> void:
	var skel := get_skeleton()
	if skel == null:
		return
	for e in entries:
		var w := evaluate(skel, e) * influence
		_write(e, w)

func _write(e: Dictionary, w: float) -> void:
	weights[e.shape] = w
	for t in e.targets:
		var mi := t[0] as MeshInstance3D
		if is_instance_valid(mi):
			mi.set_blend_shape_value(t[1], w)

## Weight for one parsed entry from the skeleton's current local pose.
static func evaluate(skel: Skeleton3D, e: Dictionary) -> float:
	var q := skel.get_bone_pose_rotation(e.bone)
	if e.reference == "rest":
		q = skel.get_bone_rest(e.bone).basis.get_rotation_quaternion().inverse() * q
	var deg := measure_angle(q.normalized(), e.measure, e.axis, e.hinge)
	return ramp(deg, e.start, e.end, e.curve) * float(e.max)

## Angle (degrees) of `q` for the given decomposition.
static func measure_angle(q: Quaternion, measure: String, twist_axis: Vector3, hinge: Vector3) -> float:
	var parts := swing_twist(q, twist_axis)
	var swing: Quaternion = parts[0]
	var twist_deg: float = parts[1]
	match measure:
		"twist":
			return twist_deg
		"swing_signed", "signed_swing", "hinge":
			var ang := swing.get_angle()
			if ang < 0.00001:
				return 0.0
			var ax := swing.get_axis().normalized()
			if ang > PI:
				ang = TAU - ang
				ax = -ax
			return rad_to_deg(ang) * ax.dot(hinge.normalized())
		_:
			var a := swing.get_angle()
			if a > PI:
				a = TAU - a
			return rad_to_deg(a)

## Returns [swing: Quaternion, twist_degrees: float] with q = swing * twist.
static func swing_twist(q: Quaternion, axis: Vector3) -> Array:
	var ax := axis.normalized()
	var v := Vector3(q.x, q.y, q.z)
	var p := ax * v.dot(ax)
	var twist := Quaternion(p.x, p.y, p.z, q.w)
	if twist.length_squared() < 1e-12:
		twist = Quaternion.IDENTITY
	else:
		twist = twist.normalized()
	var swing := q * twist.inverse()
	var deg := rad_to_deg(2.0 * atan2(Vector3(twist.x, twist.y, twist.z).dot(ax), twist.w))
	deg = wrapf(deg, -180.0, 180.0)
	return [swing.normalized(), deg]

static func ramp(deg: float, start: float, end: float, curve: String) -> float:
	if is_equal_approx(start, end):
		return 1.0 if deg >= end else 0.0
	var t := clampf((deg - start) / (end - start), 0.0, 1.0)
	match curve:
		"linear":
			return t
		"smootherstep":
			return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
		_:
			return t * t * (3.0 - 2.0 * t)

static func normalize(data: Variant) -> Array:
	if data is Array:
		return data
	if data is Dictionary:
		var d := data as Dictionary
		for k in ["correctives", "entries", "shapes"]:
			if d.get(k) is Array:
				return d[k]
			if d.get(k) is Dictionary:
				return _keyed(d[k])
		if d.has("bone") or d.has("driver_bone"):
			return [d]
		return _keyed(d)
	return []

static func _keyed(d: Dictionary) -> Array:
	var out: Array = []
	for k in d:
		if d[k] is Dictionary:
			var e := (d[k] as Dictionary).duplicate()
			if not e.has("shape"):
				e["shape"] = str(k)
			out.append(e)
	return out

## Bone lookup tolerant of glTF name sanitizing ("mixamorig:X" <-> "mixamorig_X") and bare names.
static func find_bone(skel: Skeleton3D, bone_name: String) -> int:
	if bone_name == "":
		return -1
	var idx := skel.find_bone(bone_name)
	if idx >= 0:
		return idx
	for alt in [bone_name.replace(":", "_"), bone_name.replace("_", ":"), "mixamorig_" + bone_name, "mixamorig:" + bone_name]:
		idx = skel.find_bone(alt)
		if idx >= 0:
			return idx
	if bone_name.contains(":"):
		return skel.find_bone(bone_name.get_slice(":", 1))
	return -1

static func _vec(v: Variant, fallback: Vector3) -> Vector3:
	if v is Vector3:
		return v
	if v is Array and (v as Array).size() >= 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	if v is String:
		match (v as String).to_lower():
			"x", "+x": return Vector3.RIGHT
			"-x": return Vector3.LEFT
			"y", "+y": return Vector3.UP
			"-y": return Vector3.DOWN
			"z", "+z": return Vector3.BACK
			"-z": return Vector3.FORWARD
	return fallback
