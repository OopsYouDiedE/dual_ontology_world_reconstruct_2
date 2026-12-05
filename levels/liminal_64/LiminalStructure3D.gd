@tool
class_name LiminalStructure3D
extends "res://world/structure/LevelStructure3D.gd"
## Base class for F01-F64 1900 Liminal World architectural structures.
## Pure architecture (ArchBuilder SmartFloorZone3D / SmartWall3D / SmartStair3D /
## StructureColumn3D / StructureArch3D / LevelMover3D / RoomLight3D) + 4-bus splice ports.

const SmartFloorScript := preload("res://world/building/recipes/Floors/SmartFloorZone3D.gd")
const SmartWallScript := preload("res://world/building/recipes/Walls/SmartWall3D.gd")
const SmartStairScript := preload("res://world/building/recipes/Stairs/SmartStair3D.gd")
const ColumnScript := preload("res://world/structure/StructureColumn3D.gd")
const ArchScript := preload("res://world/structure/StructureArch3D.gd")
const MoverScript := preload("res://world/structure/LevelMover3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const LightScript := preload("res://world/structure/RoomLight3D.gd")
const SocketScript := preload("res://world/structure/StageSocket3D.gd")
const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")

@export var structure_id: String = ""
@export var source_code: String = ""
@export var envelope_size: Vector3 = Vector3(24.0, 16.0, 24.0)
@export var base_elevation: float = 0.0
@export var connected_buses: PackedStringArray = PackedStringArray()
@export var reverb_tier: String = "REV_2"
@export var rt60_seconds: float = 2.5

signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal mechanical_state_changed(mover_id: String, phase: String, tier_index: int)
signal port_conductance_changed(port_id: String, conductance: PackedFloat32Array)
signal safety_pocket_triggered(pocket_id: String, body: Node3D)

func apply_pressure_bus(_tier: int) -> void:
	pass

func apply_water_bus(_tier: int) -> void:
	pass

func apply_clock_pulse(_pulse: String) -> void:
	pass

func apply_optic_pulse(_pulse: String) -> void:
	pass


func build_structure() -> void:
	_clear_structure_children()
	_populate_architecture()
	refresh_summary()

## Override in F01Structure3D .. F64Structure3D subclasses.
func _populate_architecture() -> void:
	pass

func _clear_structure_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _ensure_group(group_name: String) -> Node3D:
	var g := get_node_or_null(group_name)
	if g == null:
		g = Node3D.new()
		g.name = group_name
		add_child(g)
	return g as Node3D

func add_floor_rect(node_name: String, x0: float, y: float, z0: float, w: float, d: float, thickness: float = 0.5, pattern: int = 10, room_id: String = "") -> Node3D:
	var parent := _ensure_group("Floors")
	var f: Node3D = SmartFloorScript.new()
	f.name = node_name
	f.position = Vector3(0.0, y, 0.0)
	f.polygon = PackedVector2Array([
		Vector2(x0, z0),
		Vector2(x0 + w, z0),
		Vector2(x0 + w, z0 + d),
		Vector2(x0, z0 + d),
	])
	f.floor_thickness = maxf(0.5, thickness)
	f.pattern = pattern
	f.show_grid = false
	if room_id != "":
		f.room_id = room_id
	parent.add_child(f)
	return f

func add_floor_poly(node_name: String, y: float, poly: PackedVector2Array, thickness: float = 0.5, pattern: int = 10, room_id: String = "") -> Node3D:
	var parent := _ensure_group("Floors")
	var f: Node3D = SmartFloorScript.new()
	f.name = node_name
	f.position = Vector3(0.0, y, 0.0)
	f.polygon = poly
	f.floor_thickness = maxf(0.5, thickness)
	f.pattern = pattern
	f.show_grid = false
	if room_id != "":
		f.room_id = room_id
	parent.add_child(f)
	return f

func add_wall_seg(node_name: String, start_pos: Vector3, end_pos: Vector3, height: float, thickness: float = 0.6, openings: Array[Dictionary] = []) -> Node3D:
	var parent := _ensure_group("Walls")
	var w: Node3D = SmartWallScript.new()
	w.name = node_name
	w.position = start_pos
	w.start_point = Vector3.ZERO
	w.end_point = end_pos - start_pos
	w.wall_height = maxf(0.5, height)
	w.wall_thickness = maxf(0.5, thickness)
	w.grid_snap = 0.0
	w.skirting_enabled = false
	if not openings.is_empty():
		w.openings = openings
	parent.add_child(w)
	return w

func add_stair_run(node_name: String, start_pos: Vector3, end_pos: Vector3, width: float = 2.0, left_rail: bool = true, right_rail: bool = true) -> Node3D:
	var parent := _ensure_group("Stairs")
	var st: Node3D = SmartStairScript.new()
	st.name = node_name
	st.position = start_pos
	st.start_point = Vector3.ZERO
	st.end_point = end_pos - start_pos
	st.stair_width = maxf(1.2, width)
	st.has_left_railing = left_rail
	st.has_right_railing = right_rail
	parent.add_child(st)
	return st

func add_column(node_name: String, pos: Vector3, height: float, radius: float = 0.45, material_key: String = "rib") -> Node3D:
	var parent := _ensure_group("Columns")
	var c: Node3D = ColumnScript.new()
	c.name = node_name
	c.position = pos
	c.height = maxf(0.5, height)
	c.radius = clampf(radius, 0.1, 3.0)
	c.material_key = material_key
	c.collision = true
	parent.add_child(c)
	return c

func add_arch(node_name: String, start_pos: Vector3, end_pos: Vector3, spring_height: float, rise: float, band: float = 0.45, depth: float = 0.6, material_key: String = "rib") -> Node3D:
	var parent := _ensure_group("Arches")
	var a: Node3D = ArchScript.new()
	a.name = node_name
	a.position = start_pos
	a.start_point = Vector3.ZERO
	a.end_point = end_pos - start_pos
	a.spring_height = maxf(0.0, spring_height)
	a.rise = maxf(0.2, rise)
	a.band = clampf(band, 0.1, 3.0)
	a.depth = clampf(depth, 0.2, 5.0)
	a.material_key = material_key
	a.collision = true
	parent.add_child(a)
	return a

## Deterministic mechanical body (AnimatableBody3D sync_to_physics=true inside LevelMover3D).
func add_mover_slab(node_name: String, pos: Vector3, size: Vector3, open_offset: Vector3, duration: float = 2.0, bus: String = "PressureBus", open_rot_deg: Vector3 = Vector3.ZERO) -> Node3D:
	var parent := _ensure_group("Movers")
	var mv: Node3D = MoverScript.new()
	mv.name = node_name
	mv.position = pos
	mv.open_offset = open_offset
	mv.open_rotation_degrees = open_rot_deg
	mv.duration = maxf(1.15, duration)
	mv.plan_size = Vector2(maxf(1.2, size.x), maxf(1.2, size.z))
	mv.set_meta(&"bus", bus)
	mv.set_meta(&"step_module_m", 4.0)
	mv.set_meta(&"telegraph_s", 0.5)
	mv.set_meta(&"dwell_lock_s", 1.8)

	var body := AnimatableBody3D.new()
	body.name = "Body"
	body.sync_to_physics = true
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "Mesh"
	var box := BoxMesh.new()
	box.size = Vector3(maxf(0.5, size.x), maxf(0.5, size.y), maxf(0.5, size.z))
	mesh_inst.mesh = box
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	col.name = "Collision"
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(1.0, size.x), maxf(0.5, size.y), maxf(1.0, size.z))
	col.shape = shape
	body.add_child(col)

	mv.add_child(body)
	parent.add_child(mv)
	return mv

func add_landmark_mass(node_name: String, kind: String, pos: Vector3, size: Vector3, cast_shadow: bool = true) -> Node3D:
	var parent := _ensure_group("Landmarks")
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == "cylinder":
		var cyl := CylinderMesh.new()
		cyl.top_radius = maxf(0.25, size.x * 0.5)
		cyl.bottom_radius = maxf(0.25, size.x * 0.5)
		cyl.height = maxf(0.5, size.y)
		mi.mesh = cyl
	elif kind == "dome":
		var sph := SphereMesh.new()
		sph.radius = maxf(0.5, size.x * 0.5)
		sph.height = maxf(0.5, size.y)
		sph.is_hemisphere = true
		mi.mesh = sph
	else:
		var bx := BoxMesh.new()
		bx.size = Vector3(maxf(0.25, size.x), maxf(0.25, size.y), maxf(0.25, size.z))
		mi.mesh = bx
	parent.add_child(mi)
	return mi

func add_port(port_id: String, face: String, elevation_tag: String, pos: Vector3, aperture_family: String, aperture_size: Vector2, conductance: Array, buses: Array = [], dynamic_note: String = "") -> Node3D:
	var parent := _ensure_group("Ports")
	var p: Node3D = PortScript.new()
	p.name = port_id
	p.port_id = port_id
	p.face = face
	p.elevation_tag = elevation_tag
	p.position = pos
	p.aperture_family = aperture_family
	p.aperture_size = aperture_size
	var c_arr := PackedFloat32Array()
	for v in conductance:
		c_arr.append(float(v))
	p.conductance = c_arr
	var b_arr := PackedStringArray()
	for b in buses:
		b_arr.append(String(b))
	p.buses = b_arr
	p.dynamic_note = dynamic_note
	parent.add_child(p)
	return p

func add_room_light(node_name: String, pos: Vector3, kind: String = "lamp", energy: float = 1.6, light_range: float = 12.0, shadow: bool = false, color: Color = Color(1.0, 0.86, 0.68)) -> Node3D:
	var parent := _ensure_group("Lights")
	var lt: OmniLight3D = LightScript.new()
	lt.name = node_name
	lt.position = pos
	lt.kind = kind
	lt.light_energy = energy
	lt.omni_range = light_range
	lt.shadow_enabled = shadow
	lt.light_color = color
	parent.add_child(lt)
	return lt

func add_anchor(anchor_id: String, pos: Vector3, role: String = "", label: String = "") -> Node3D:
	var parent := _ensure_group("Anchors")
	var a: Node3D = AnchorScript.new()
	a.name = "Anchor_" + anchor_id
	a.anchor_id = anchor_id
	a.position = pos
	a.role = role
	a.label = label
	parent.add_child(a)
	return a

func add_stage_socket(pos: Vector3) -> Node3D:
	var sk: Node3D = SocketScript.new()
	sk.name = "StageSocket"
	sk.position = pos
	add_child(sk)
	return sk

func liminal_ports() -> Array:
	return _collect(func(n): return n.get_script() == PortScript)

func get_bus_ports() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in liminal_ports():
		out.append(p.to_port_dict())
	return out

func shadow_light_count() -> int:
	var cnt := 0
	for lt in room_lights():
		if lt.shadow_enabled:
			cnt += 1
	return cnt
