@tool
class_name ValveGalleryManifoldComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## Parametric composite entity for the Valve Gallery:
## repeating industrial steam pipes, handwheel valves, pressure gauges, pipe brackets,
## and bulkhead sconces arranged regularly along the gallery walls.

@export_group("Array Layout")
@export_range(1, 24) var count: int = 5:
	set(v):
		count = maxi(1, v)
		shape_changed()
@export_range(0.5, 4.0, 0.05) var spacing: float = 1.45:
	set(v):
		spacing = maxf(0.5, v)
		shape_changed()
@export var seed: int = 7:
	set(v):
		seed = v
		mesh_changed()
@export var part_scene: PackedScene:
	set(v):
		part_scene = v
		mesh_changed()

@export_group("Gallery Manifold Geometry")
@export var start_x: float = 13.0:
	set(v):
		start_x = v
		shape_changed()
@export var wall_z: float = 14.22:
	set(v):
		wall_z = v
		shape_changed()
@export var south_wall_z: float = 18.78:
	set(v):
		south_wall_z = v
		shape_changed()
@export var pipe_heights: PackedFloat32Array = PackedFloat32Array([1.12, 1.62, 2.12]):
	set(v):
		pipe_heights = v
		mesh_changed()
@export var include_overhead_pipes: bool = true:
	set(v):
		include_overhead_pipes = v
		mesh_changed()
@export var include_sconces: bool = true:
	set(v):
		include_sconces = v
		mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [count, spacing, start_x, wall_z, south_wall_z]

func plan_outline() -> PackedVector2Array:
	var run_len := maxf(1.0, float(count - 1) * spacing + 1.2)
	return PackedVector2Array([
		to_plan(Vector3(start_x - 0.6, 0.0, wall_z - 0.2)),
		to_plan(Vector3(start_x + run_len, 0.0, wall_z - 0.2)),
		to_plan(Vector3(start_x + run_len, 0.0, south_wall_z + 0.2)),
		to_plan(Vector3(start_x - 0.6, 0.0, south_wall_z + 0.2)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	var m_iron := _make_metal(Color(0.24, 0.26, 0.29, 1.0), 0.55, 0.72)
	var m_brass := _make_metal(Color(0.72, 0.56, 0.26, 1.0), 0.35, 0.85)
	var m_valve := _make_metal(Color(0.58, 0.16, 0.14, 1.0), 0.45, 0.35)
	var m_lamp := StandardMaterial3D.new()
	m_lamp.albedo_color = Color(1.0, 0.92, 0.76, 1.0)
	m_lamp.emission_enabled = true
	m_lamp.emission = Color(1.0, 0.84, 0.55, 1.0)
	m_lamp.emission_energy_multiplier = 2.4

	var run_len := maxf(1.2, float(count - 1) * spacing + 1.1)
	var mid_x := start_x + float(count - 1) * spacing * 0.5

	# Continuous horizontal manifold pipes along the north service wall
	var pipes_group := _make_group("ManifoldPipes")
	for idx in pipe_heights.size():
		var h := pipe_heights[idx]
		var r := 0.065 if idx == 1 else 0.048
		_add_cyl(pipes_group, "NorthPipe_%d" % idx, Vector3(mid_x, h, wall_z), r, run_len, Vector3(0.0, 0.0, PI * 0.5), m_iron)

	if include_overhead_pipes:
		_add_cyl(pipes_group, "OverheadMainPipeN", Vector3(mid_x, 2.52, wall_z + 0.65), 0.075, run_len, Vector3(0.0, 0.0, PI * 0.5), m_iron)
		_add_cyl(pipes_group, "OverheadMainPipeS", Vector3(mid_x, 2.52, south_wall_z - 0.65), 0.065, run_len, Vector3(0.0, 0.0, PI * 0.5), m_iron)

	# Repeating valve assemblies, vertical risers, brackets, and bulkhead sconces
	var stations_group := _make_group("ValveStations")
	for i in count:
		var x := start_x + float(i) * spacing
		var station := Node3D.new()
		station.name = "ValveStation_%d" % i
		station.position = Vector3(x, 0.0, wall_z)
		stations_group.add_child(station)

		if part_scene != null:
			var custom := part_scene.instantiate()
			if custom is Node3D:
				station.add_child(custom)
				continue
			elif custom != null:
				custom.free()

		# Vertical riser + wall mounting brackets
		_add_cyl(station, "RiserPipe", Vector3(0.0, 1.35, 0.0), 0.036, 2.55, Vector3.ZERO, m_iron)
		for h in pipe_heights:
			_add_box(station, "WallBracket_%d" % int(round(h * 100.0)), Vector3(0.0, h, -0.09), Vector3(0.14, 0.08, 0.22), m_iron)
			_add_cyl(station, "Flange_%d" % int(round(h * 100.0)), Vector3(0.0, h, 0.0), 0.095, 0.06, Vector3(0.0, 0.0, PI * 0.5), m_brass)

		# Handwheel valve on primary manifold line
		var valve_y := pipe_heights[1] if pipe_heights.size() > 1 else 1.5
		_add_cyl(station, "ValveStem", Vector3(0.0, valve_y, 0.12), 0.024, 0.20, Vector3(PI * 0.5, 0.0, 0.0), m_brass)
		var wheel := MeshInstance3D.new()
		wheel.name = "ValveWheel"
		var torus := TorusMesh.new()
		torus.inner_radius = 0.11
		torus.outer_radius = 0.15
		wheel.mesh = torus
		wheel.position = Vector3(0.0, valve_y, 0.22)
		wheel.rotation = Vector3(PI * 0.5, 0.0, rng.randf_range(0.0, TAU))
		wheel.material_override = m_valve
		station.add_child(wheel)

		# Pressure gauge dial above valve
		_add_cyl(station, "PressureGauge", Vector3(0.18, valve_y + 0.22, 0.06), 0.065, 0.04, Vector3(PI * 0.5, 0.0, 0.0), m_brass)

		# Overhead hanger & bulkhead sconce on alternating stations
		if include_overhead_pipes:
			_add_box(station, "CeilingHangerN", Vector3(0.0, 2.62, 0.65), Vector3(0.06, 0.26, 0.20), m_iron)
		if include_sconces and i % 2 == 0:
			var sconce_z := south_wall_z - wall_z
			_add_box(station, "SconceHousing", Vector3(0.0, 2.22, sconce_z), Vector3(0.22, 0.30, 0.12), m_iron)
			_add_box(station, "SconceLens", Vector3(0.0, 2.22, sconce_z - 0.07), Vector3(0.14, 0.20, 0.05), m_lamp)

func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.set_meta(GENERATED_META, true)
	g.name = group_name
	add_child(g)
	return g

func _add_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat_res: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, rot: Vector3, mat_res: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 12
	mi.mesh = c
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi

func _make_metal(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m
