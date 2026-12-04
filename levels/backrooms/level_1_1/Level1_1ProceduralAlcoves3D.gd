@tool
class_name Level1_1ProceduralAlcoves3D
extends Node3D
## Editor-visible procedural alcove & glitch-debris wing assembler for Backrooms Level 1.1 (500m).
## Generates non-overlapping side alcoves and corruption-stage debris wings along the outer flanks
## of the 500m corridor (z = 0m to -500m) without obstructing the main walkway.

const _Mats := preload("res://levels/backrooms/level_1_1/parts/level1_1_materials.gd")
const CORRIDOR_START_Z := -16.0
const CORRIDOR_END_Z := -484.0
const MIN_MAIN_CORRIDOR_CLEARANCE_X := 3.6

@export var preview_in_editor := true:
	set(value):
		preview_in_editor = value
		if is_inside_tree():
			rebuild()

@export var seed := 110500:
	set(value):
		seed = value
		if is_inside_tree():
			rebuild()

@export_range(2, 12) var alcove_count := 6:
	set(value):
		alcove_count = clampi(value, 2, 12)
		if is_inside_tree():
			rebuild()

@export_tool_button("Rebuild Procedural Alcoves") var rebuild_action := rebuild

var _generated_root: Node3D = null
var _alcove_descriptors: Array[Dictionary] = []
var _mat_cache: Dictionary = {}


func _ready() -> void:
	rebuild()


func get_alcove_descriptors() -> Array[Dictionary]:
	return _alcove_descriptors.duplicate(true)


func rebuild() -> void:
	_clear_generated()
	_alcove_descriptors.clear()

	if Engine.is_editor_hint() and not preview_in_editor:
		return

	_ensure_materials()

	_generated_root = Node3D.new()
	_generated_root.name = "ProceduralAlcovesGenerated"
	_generated_root.set_meta(&"_structure_generated", true)
	add_child(_generated_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed)

	var count := clampi(alcove_count, 2, 12)
	var span := absf(CORRIDOR_END_Z - CORRIDOR_START_Z)
	var slot_len := span / float(count)

	for i in count:
		var slot_z_max := CORRIDOR_START_Z - float(i) * slot_len
		var slot_z_min := slot_z_max - slot_len

		var alcove_len := rng.randf_range(5.5, minf(9.2, slot_len * 0.48))
		var half_len := alcove_len * 0.5
		var safe_margin := maxf(2.0, half_len + 1.5)
		var z_low := slot_z_min + safe_margin
		var z_high := slot_z_max - safe_margin
		var z_center := (slot_z_max + slot_z_min) * 0.5
		if z_low < z_high:
			z_center = rng.randf_range(z_low, z_high)

		# Alternate sides with deterministic variation, while avoiding known Sector 1/2 fixed side alcoves.
		var side := -1.0 if (i % 2 == 0) else 1.0
		if rng.randf() < 0.25:
			side = -side
		side = _avoid_fixed_outpost_side(z_center, side)

		var stage := _sector_stage_for_z(z_center)
		var inner_x := _corridor_outer_clearance_x(z_center)
		var depth := rng.randf_range(3.2, 4.8)
		var height := _alcove_height_for_stage(stage, rng)

		var alcove_node := _build_alcove_unit(i, stage, side, z_center, inner_x, depth, alcove_len, height, rng)
		_generated_root.add_child(alcove_node)

		_alcove_descriptors.append({
			"index": i,
			"stage": stage,
			"side": int(side),
			"z_center": z_center,
			"z_min": z_center - half_len,
			"z_max": z_center + half_len,
			"inner_x": inner_x,
			"outer_x": inner_x + depth,
			"depth": depth,
			"length": alcove_len,
			"height": height,
		})


func _clear_generated() -> void:
	if _generated_root != null and is_instance_valid(_generated_root):
		remove_child(_generated_root)
		_generated_root.free()
		_generated_root = null
	for child in get_children():
		if child.has_meta(&"_structure_generated") or child.name == "ProceduralAlcovesGenerated":
			remove_child(child)
			child.free()


func _sector_stage_for_z(z_pos: float) -> int:
	if z_pos > -120.0:
		return 1
	if z_pos > -240.0:
		return 2
	if z_pos > -350.0:
		return 3
	if z_pos > -440.0:
		return 4
	return 5


func _avoid_fixed_outpost_side(z_pos: float, preferred_side: float) -> float:
	# Sector 1 Outpost 1 trading alcove sits on +X around z = -30m..-46m.
	if z_pos <= -24.0 and z_pos >= -52.0 and preferred_side > 0.0:
		return -1.0
	# Sector 2 refuge alcove sits on -X around z = -194m..-210m.
	if z_pos <= -190.0 and z_pos >= -214.0 and preferred_side < 0.0:
		return 1.0
	return preferred_side


func _corridor_outer_clearance_x(z_pos: float) -> float:
	# Keep all procedural alcoves strictly outside the walkable main corridor walls.
	if z_pos > -120.0:
		return 3.8
	if z_pos > -240.0:
		return 3.9
	if z_pos > -350.0:
		# Sector 3 widens up to 6.0m total (±3.0m), so stay well outside ±3.6m.
		return 4.2
	if z_pos > -440.0:
		return 4.1
	return 4.4


func _alcove_height_for_stage(stage: int, rng: RandomNumberGenerator) -> float:
	match stage:
		1:
			return rng.randf_range(2.8, 3.3)
		2:
			return rng.randf_range(2.9, 3.6)
		3:
			return rng.randf_range(4.4, 5.6)
		4:
			return rng.randf_range(3.8, 4.8)
		_:
			return rng.randf_range(4.0, 5.2)


func _ensure_materials() -> void:
	if not _mat_cache.is_empty():
		return
	_mat_cache["cinder_white"] = _Mats.cinder_block_white()
	_mat_cache["tile_blue"] = _Mats.tile_blue_floor()
	_mat_cache["ceiling_acoustic"] = _Mats.ceiling_acoustic()
	_mat_cache["duct_metal"] = _Mats.duct_metal_exposed()
	_mat_cache["pipe_steel"] = _Mats.pipe_dark_steel()
	_mat_cache["glitched_wall"] = _Mats.glitched_wall_tinted()
	_mat_cache["hazard_stripe"] = _Mats.hazard_stripe()
	_mat_cache["dark_concrete"] = _Mats.dark_corridor_concrete()
	_mat_cache["red_beacon"] = _Mats.red_beacon_emissive()
	_mat_cache["fluor_tube"] = _Mats.fluor_tube_emissive()
	_mat_cache["bw_white"] = _Mats.bw_void_white()
	_mat_cache["bw_black"] = _Mats.bw_void_black()
	_mat_cache["seam_wireframe"] = _Mats.seam_wireframe_holo()
	_mat_cache["white_tile"] = _Mats.tile_white_outpost()

	var mirror := StandardMaterial3D.new()
	mirror.albedo_color = Color(0.76, 0.90, 1.0, 0.34)
	mirror.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mirror.metallic = 0.88
	mirror.roughness = 0.08
	mirror.clearcoat_enabled = true
	mirror.clearcoat = 0.9
	mirror.emission_enabled = true
	mirror.emission = Color(0.55, 0.82, 0.98)
	mirror.emission_energy_multiplier = 0.32
	mirror.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_cache["mirror_slab"] = mirror


func _build_alcove_unit(
	idx: int,
	stage: int,
	side: float,
	z_center: float,
	inner_x: float,
	depth: float,
	length: float,
	height: float,
	rng: RandomNumberGenerator
) -> Node3D:
	var unit := Node3D.new()
	unit.name = "Alcove_%02d_S%d_%s" % [idx, stage, "R" if side > 0.0 else "L"]
	unit.position = Vector3(side * (inner_x + depth * 0.5), 0.0, z_center)

	var wall_mat: StandardMaterial3D
	var floor_mat: StandardMaterial3D
	var ceil_mat: StandardMaterial3D
	var accent_mat: StandardMaterial3D

	match stage:
		1:
			wall_mat = _mat_cache["cinder_white"]
			floor_mat = _mat_cache["tile_blue"]
			ceil_mat = _mat_cache["ceiling_acoustic"]
			accent_mat = _mat_cache["duct_metal"]
		2:
			wall_mat = _mat_cache["glitched_wall"]
			floor_mat = _mat_cache["tile_blue"]
			ceil_mat = _mat_cache["ceiling_acoustic"]
			accent_mat = _mat_cache["hazard_stripe"]
		3:
			wall_mat = _mat_cache["dark_concrete"]
			floor_mat = _mat_cache["dark_concrete"]
			ceil_mat = _mat_cache["dark_concrete"]
			accent_mat = _mat_cache["red_beacon"]
		4:
			wall_mat = _mat_cache["bw_white"]
			floor_mat = _mat_cache["bw_black"]
			ceil_mat = _mat_cache["bw_white"]
			accent_mat = _mat_cache["bw_black"]
		_:
			wall_mat = _mat_cache["seam_wireframe"]
			floor_mat = _mat_cache["white_tile"]
			ceil_mat = _mat_cache["mirror_slab"]
			accent_mat = _mat_cache["tile_blue"]

	var wall_t := 0.24
	var floor_tilt_z := 0.0
	if stage == 2:
		floor_tilt_z = side * rng.randf_range(0.02, 0.05)
	elif stage == 4:
		floor_tilt_z = side * rng.randf_range(-0.07, 0.07)

	# 1. Floor slab (with static collision)
	_add_box_part(
		unit,
		"FloorSlab",
		Vector3(depth, 0.22, length),
		Vector3(0.0, -0.11, 0.0),
		Vector3(0.0, 0.0, floor_tilt_z),
		floor_mat,
		true
	)

	# 2. Outer back wall + north/south cheek walls (open side faces the main corridor)
	var back_x := side * (depth * 0.5 - wall_t * 0.5)
	_add_box_part(
		unit,
		"BackWall",
		Vector3(wall_t, height, length),
		Vector3(back_x, height * 0.5, 0.0),
		Vector3.ZERO,
		wall_mat,
		stage != 5
	)

	for end_sign: float in [-1.0, 1.0]:
		var cheek_name := "NorthCheekWall" if end_sign < 0.0 else "SouthCheekWall"
		var cheek_rot := Vector3.ZERO
		if stage == 4:
			cheek_rot = Vector3(end_sign * 0.08, 0.0, side * 0.06)
		elif stage == 5:
			cheek_rot = Vector3(0.0, side * end_sign * 0.12, 0.0)
		_add_box_part(
			unit,
			cheek_name,
			Vector3(depth, height, wall_t),
			Vector3(0.0, height * 0.5, end_sign * (length * 0.5 - wall_t * 0.5)),
			cheek_rot,
			wall_mat if (stage != 4 or end_sign < 0.0) else _mat_cache["bw_black"],
			stage != 5
		)

	# 3. Ceiling canopy (or inverted echo ceiling in Stage 5)
	var ceil_rot := Vector3(0.0, 0.0, PI) if stage == 5 else Vector3.ZERO
	_add_box_part(
		unit,
		"CeilingSlab",
		Vector3(depth, 0.18, length),
		Vector3(0.0, height + 0.09, 0.0),
		ceil_rot,
		ceil_mat,
		false
	)

	# 4. Stage-specific interior fixture + outer glitch-debris wing
	_add_stage_details_and_wing(unit, stage, side, depth, length, height, accent_mat, rng)
	return unit


func _add_stage_details_and_wing(
	unit: Node3D,
	stage: int,
	side: float,
	depth: float,
	length: float,
	height: float,
	accent_mat: StandardMaterial3D,
	rng: RandomNumberGenerator
) -> void:
	match stage:
		1:
			# Institutional fluorescent ceiling bar + overhead galvanized HVAC duct
			_add_box_part(
				unit,
				"FluorFixture",
				Vector3(0.24, 0.08, length * 0.55),
				Vector3(0.0, height - 0.06, 0.0),
				Vector3.ZERO,
				_mat_cache["fluor_tube"],
				false
			)
			_add_box_part(
				unit,
				"ServiceDuctWing",
				Vector3(0.45, 0.36, length * 0.85),
				Vector3(side * (depth * 0.5 + 0.35), height - 0.55, 0.0),
				Vector3.ZERO,
				accent_mat,
				false
			)
		2:
			# Glitched warning trim + extruded pipe/duct debris wing on the outer flank
			_add_box_part(
				unit,
				"HazardTrim",
				Vector3(0.12, 0.28, length * 0.72),
				Vector3(side * (depth * 0.5 - 0.26), 0.95, 0.0),
				Vector3(0.0, 0.0, 0.05),
				accent_mat,
				false
			)
			for p in 3:
				var pz := lerpf(-length * 0.32, length * 0.32, float(p) / 2.0)
				_add_box_part(
					unit,
					"GlitchPipeWing_%d" % p,
					Vector3(1.4 + rng.randf_range(0.2, 0.8), 0.22, 0.22),
					Vector3(side * (depth * 0.5 + 0.65), 1.1 + float(p) * 0.65, pz),
					Vector3(0.0, rng.randf_range(-0.22, 0.22), side * rng.randf_range(-0.18, 0.18)),
					_mat_cache["pipe_steel"] if (p % 2 == 0) else _mat_cache["duct_metal"],
					false
				)
		3:
			# Oppressive concrete buttress ribs + dim red warning beacon
			for r in 2:
				var rz := -length * 0.28 if r == 0 else length * 0.28
				_add_box_part(
					unit,
					"ButtressWing_%d" % r,
					Vector3(1.3, height * 0.92, 0.42),
					Vector3(side * (depth * 0.5 + 0.65), height * 0.46, rz),
					Vector3.ZERO,
					_mat_cache["dark_concrete"],
					false
				)
			_add_box_part(
				unit,
				"RedBeacon",
				Vector3(0.16, 0.16, 0.16),
				Vector3(side * (depth * 0.5 - 0.32), height - 0.65, 0.0),
				Vector3.ZERO,
				accent_mat,
				false
			)
		4:
			# Monochrome undulating void shards cantilevered from the outer wall
			for s in 4:
				var t := float(s) / 3.0
				var sz := lerpf(-length * 0.38, length * 0.38, t)
				var shard_mat: StandardMaterial3D = _mat_cache["bw_white"] if (s % 2 == 0) else _mat_cache["bw_black"]
				_add_box_part(
					unit,
					"VoidShardWing_%d" % s,
					Vector3(rng.randf_range(0.9, 1.8), rng.randf_range(0.5, 1.3), rng.randf_range(0.7, 1.4)),
					Vector3(side * (depth * 0.5 + 0.8 + sin(t * PI) * 0.6), 0.9 + float(s) * 0.72, sz),
					Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.35, 0.35), side * rng.randf_range(-0.25, 0.25)),
					shard_mat,
					false
				)
		_:
			# Sector 5 Uncompiled Seam: floating wireframe fault blocks + mirror refraction fin + Sector 1 tile echo
			for w in 3:
				var wz := lerpf(-length * 0.32, length * 0.32, float(w) / 2.0)
				_add_box_part(
					unit,
					"WireframeWingBlock_%d" % w,
					Vector3(0.95, 0.95, 0.95),
					Vector3(side * (depth * 0.5 + 0.9 + float(w) * 0.25), 1.4 + float(w) * 0.95, wz),
					Vector3(0.28 * float(w + 1), 0.42 * float(w + 1), 0.18),
					_mat_cache["seam_wireframe"],
					false
				)
			_add_box_part(
				unit,
				"MirrorRefractionFin",
				Vector3(0.14, height * 0.88, length * 0.75),
				Vector3(side * (depth * 0.5 + 0.55), height * 0.5, 0.0),
				Vector3(0.0, side * 0.14, side * -0.06),
				_mat_cache["mirror_slab"],
				false
			)
			_add_box_part(
				unit,
				"InvertedBlueTileEcho",
				Vector3(depth * 0.75, 0.12, length * 0.65),
				Vector3(0.0, height + 0.65, 0.0),
				Vector3(0.0, 0.0, PI),
				accent_mat,
				false
			)


func _add_box_part(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	rot_rad: Vector3,
	mat: Material,
	with_collision: bool
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot_rad
	parent.add_child(mi)

	if with_collision:
		var body := StaticBody3D.new()
		body.name = "StaticBody3D"
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		mi.add_child(body)

	return mi
