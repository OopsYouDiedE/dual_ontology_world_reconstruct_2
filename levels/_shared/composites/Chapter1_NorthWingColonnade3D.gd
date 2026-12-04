@tool
class_name Chapter1NorthWingColonnade3D
extends Node3D
## Parameterized @tool composite for North Wing corridors:
## generates repeating wall pilasters/columns, wrought-iron & brass sconce brackets,
## and recessed mullion window/blind-tracery bays along a corridor axis.

const GENERATED_NAME := "_GeneratedColonnade"

@export var auto_rebuild: bool = true:
	set(v):
		auto_rebuild = v
		if auto_rebuild:
			_schedule_rebuild()

@export_group("Bay Layout")
@export_range(1, 24, 1) var bay_count: int = 4:
	set(v):
		bay_count = maxi(1, v)
		_schedule_rebuild()

@export_range(1.5, 8.0, 0.1) var bay_spacing: float = 3.0:
	set(v):
		bay_spacing = maxf(1.5, v)
		_schedule_rebuild()

@export_range(1.6, 14.0, 0.1) var corridor_width: float = 6.6:
	set(v):
		corridor_width = maxf(1.6, v)
		_schedule_rebuild()

@export_enum("X_AXIS", "Z_AXIS") var layout_axis: int = 0:
	set(v):
		layout_axis = v
		_schedule_rebuild()

@export var bilateral: bool = true:
	set(v):
		bilateral = v
		_schedule_rebuild()

@export_range(-1, 1, 2) var single_side_sign: int = -1:
	set(v):
		single_side_sign = -1 if v < 0 else 1
		_schedule_rebuild()

@export_group("Columns & Pilasters")
@export_range(2.0, 7.0, 0.05) var column_height: float = 3.2:
	set(v):
		column_height = maxf(2.0, v)
		_schedule_rebuild()

@export_range(0.08, 0.45, 0.01) var column_radius: float = 0.15:
	set(v):
		column_radius = maxf(0.08, v)
		_schedule_rebuild()

@export var include_overhead_ribs: bool = true:
	set(v):
		include_overhead_ribs = v
		_schedule_rebuild()

@export_group("Wall Sconces")
@export var include_sconces: bool = true:
	set(v):
		include_sconces = v
		_schedule_rebuild()

@export_range(1.5, 4.0, 0.05) var sconce_height: float = 2.35:
	set(v):
		sconce_height = maxf(1.5, v)
		_schedule_rebuild()

@export_range(1, 4, 1) var sconce_every_n_bays: int = 1:
	set(v):
		sconce_every_n_bays = maxi(1, v)
		_schedule_rebuild()

@export_range(0.0, 4.0, 0.1) var sconce_emission_energy: float = 1.6:
	set(v):
		sconce_emission_energy = maxf(0.0, v)
		_schedule_rebuild()

@export_group("Window / Blind-Tracery Bays")
@export var include_window_bays: bool = true:
	set(v):
		include_window_bays = v
		_schedule_rebuild()

@export_range(0.6, 2.0, 0.05) var window_sill_height: float = 1.1:
	set(v):
		window_sill_height = maxf(0.6, v)
		_schedule_rebuild()

@export_range(0.8, 2.4, 0.05) var window_height: float = 1.55:
	set(v):
		window_height = maxf(0.8, v)
		_schedule_rebuild()

@export_range(0.6, 2.6, 0.05) var window_width: float = 1.35:
	set(v):
		window_width = maxf(0.6, v)
		_schedule_rebuild()

@export_range(1, 4, 1) var mullion_count: int = 2:
	set(v):
		mullion_count = maxi(1, v)
		_schedule_rebuild()

@export_group("Materials")
@export var stone_color: Color = Color(0.32, 0.34, 0.38, 1.0):
	set(v):
		stone_color = v
		_schedule_rebuild()

@export var trim_color: Color = Color(0.42, 0.40, 0.37, 1.0):
	set(v):
		trim_color = v
		_schedule_rebuild()

@export var iron_color: Color = Color(0.14, 0.15, 0.18, 1.0):
	set(v):
		iron_color = v
		_schedule_rebuild()

@export var glow_color: Color = Color(1.0, 0.80, 0.52, 1.0):
	set(v):
		glow_color = v
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_btn := rebuild

var _rebuild_queued: bool = false


func _ready() -> void:
	if auto_rebuild:
		rebuild()


func _schedule_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	call_deferred("_do_queued_rebuild")


func _do_queued_rebuild() -> void:
	_rebuild_queued = false
	if is_inside_tree():
		rebuild()


func rebuild() -> void:
	var old := get_node_or_null(GENERATED_NAME)
	if old != null:
		remove_child(old)
		old.queue_free()

	var container := Node3D.new()
	container.name = GENERATED_NAME
	add_child(container)

	var stone_mat := _mat(stone_color, 0.88, 0.04)
	var trim_mat := _mat(trim_color, 0.84, 0.06)
	var iron_mat := _mat(iron_color, 0.45, 0.72)
	var glass_mat := _mat(Color(0.18, 0.24, 0.32, 1.0), 0.25, 0.15)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = glow_color
	glow_mat.emission_enabled = true
	glow_mat.emission = glow_color
	glow_mat.emission_energy_multiplier = sconce_emission_energy

	var sides: Array[int] = []
	if bilateral:
		sides.append(-1)
		sides.append(1)
	else:
		sides.append(single_side_sign)
	var half_w := corridor_width * 0.5

	# Pilaster / column stations (bay_count + 1)
	for i in range(bay_count + 1):
		var along := float(i) * bay_spacing
		for side in sides:
			var p := _corridor_pos(along, float(side) * half_w, 0.0)
			_add_pilaster(container, "Pilaster_%d_%s" % [i, "P" if side > 0 else "N"], p, stone_mat, trim_mat)
		if include_overhead_ribs and bilateral:
			var rib_pos := _corridor_pos(along, 0.0, column_height - 0.14)
			var rib_size := Vector3(column_radius * 1.4, 0.22, corridor_width) if layout_axis == 0 else Vector3(corridor_width, 0.22, column_radius * 1.4)
			_add_box(container, "OverheadRib_%d" % i, rib_pos, rib_size, trim_mat)

	# Mid-bay sconces and window/blind-tracery frames
	for b in range(bay_count):
		var mid_along := (float(b) + 0.5) * bay_spacing
		for side in sides:
			var wall_offset := float(side) * half_w
			var inward := -float(side)
			if include_window_bays:
				_add_window_bay(container, "WindowBay_%d_%s" % [b, "P" if side > 0 else "N"], mid_along, wall_offset, inward, trim_mat, glass_mat)
			if include_sconces and (b % sconce_every_n_bays == 0):
				_add_sconce(container, "Sconce_%d_%s" % [b, "P" if side > 0 else "N"], mid_along, wall_offset, inward, iron_mat, glow_mat)


func _corridor_pos(along: float, across: float, y: float) -> Vector3:
	if layout_axis == 0:
		return Vector3(along, y, across)
	return Vector3(across, y, along)


func _mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _add_box(parent: Node3D, label: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = label
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _add_pilaster(parent: Node3D, label: String, base_pos: Vector3, stone_mat: Material, trim_mat: Material) -> void:
	var g := Node3D.new()
	g.name = label
	g.position = base_pos
	parent.add_child(g)

	var d := column_radius * 2.0
	var plinth_h := 0.28
	var cap_h := 0.24
	var shaft_h := maxf(0.5, column_height - plinth_h - cap_h)

	_add_box(g, "Plinth", Vector3(0, plinth_h * 0.5, 0), Vector3(d * 1.35, plinth_h, d * 1.35), trim_mat)

	var shaft := MeshInstance3D.new()
	shaft.name = "Shaft"
	var cm := CylinderMesh.new()
	cm.top_radius = column_radius * 0.92
	cm.bottom_radius = column_radius
	cm.height = shaft_h
	cm.radial_segments = 12
	shaft.mesh = cm
	shaft.material_override = stone_mat
	shaft.position = Vector3(0, plinth_h + shaft_h * 0.5, 0)
	g.add_child(shaft)

	_add_box(g, "Capital", Vector3(0, plinth_h + shaft_h + cap_h * 0.5, 0), Vector3(d * 1.4, cap_h, d * 1.4), trim_mat)


func _add_sconce(parent: Node3D, label: String, along: float, across: float, inward: float, iron_mat: Material, glow_mat: Material) -> void:
	var g := Node3D.new()
	g.name = label
	g.position = _corridor_pos(along, across + inward * 0.08, sconce_height)
	parent.add_child(g)

	var back_size := Vector3(0.14, 0.28, 0.04) if layout_axis == 0 else Vector3(0.04, 0.28, 0.14)
	_add_box(g, "Backplate", Vector3.ZERO, back_size, iron_mat)

	var arm_off := Vector3(0, 0.0, inward * 0.14) if layout_axis == 0 else Vector3(inward * 0.14, 0.0, 0)
	var arm_size := Vector3(0.04, 0.04, 0.26) if layout_axis == 0 else Vector3(0.26, 0.04, 0.04)
	_add_box(g, "Arm", arm_off, arm_size, iron_mat)

	var globe := MeshInstance3D.new()
	globe.name = "Globe"
	var sm := SphereMesh.new()
	sm.radius = 0.075
	sm.height = 0.16
	sm.radial_segments = 10
	sm.rings = 6
	globe.mesh = sm
	globe.material_override = glow_mat
	globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	globe.position = arm_off * 1.6 + Vector3(0, 0.09, 0)
	g.add_child(globe)


func _add_window_bay(parent: Node3D, label: String, along: float, across: float, inward: float, trim_mat: Material, glass_mat: Material) -> void:
	var g := Node3D.new()
	g.name = label
	g.position = _corridor_pos(along, across + inward * 0.05, window_sill_height)
	parent.add_child(g)

	var frame_t := 0.08
	var depth := 0.10
	var w := window_width
	var h := window_height

	# Sill & lintel
	var hbar_size := Vector3(w + frame_t * 2.0, frame_t, depth) if layout_axis == 0 else Vector3(depth, frame_t, w + frame_t * 2.0)
	_add_box(g, "Sill", Vector3(0, 0, 0), hbar_size, trim_mat)
	_add_box(g, "Lintel", Vector3(0, h, 0), hbar_size, trim_mat)

	# Jambs
	var vbar_size := Vector3(frame_t, h, depth) if layout_axis == 0 else Vector3(depth, h, frame_t)
	var half_span := w * 0.5
	var jamb_l := Vector3(-half_span, h * 0.5, 0) if layout_axis == 0 else Vector3(0, h * 0.5, -half_span)
	var jamb_r := Vector3(half_span, h * 0.5, 0) if layout_axis == 0 else Vector3(0, h * 0.5, half_span)
	_add_box(g, "JambL", jamb_l, vbar_size, trim_mat)
	_add_box(g, "JambR", jamb_r, vbar_size, trim_mat)

	# Mullions
	var mul_size := Vector3(0.045, h, depth * 0.8) if layout_axis == 0 else Vector3(depth * 0.8, h, 0.045)
	for m in range(1, mullion_count + 1):
		var frac := float(m) / float(mullion_count + 1)
		var off := lerpf(-half_span, half_span, frac)
		var mpos := Vector3(off, h * 0.5, 0) if layout_axis == 0 else Vector3(0, h * 0.5, off)
		_add_box(g, "Mullion_%d" % m, mpos, mul_size, trim_mat)

	# Transom bar
	var trans_size := Vector3(w, 0.045, depth * 0.8) if layout_axis == 0 else Vector3(depth * 0.8, 0.045, w)
	_add_box(g, "Transom", Vector3(0, h * 0.62, 0), trans_size, trim_mat)

	# Dark recessed backing pane
	var pane_size := Vector3(w - 0.04, h - 0.04, 0.025) if layout_axis == 0 else Vector3(0.025, h - 0.04, w - 0.04)
	_add_box(g, "Pane", Vector3(0, h * 0.5, -inward * 0.02 if layout_axis == 0 else 0.0) + (Vector3(-inward * 0.02, 0, 0) if layout_axis == 1 else Vector3.ZERO), pane_size, glass_mat)
