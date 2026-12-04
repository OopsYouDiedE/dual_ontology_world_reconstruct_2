@tool
class_name SandboxCalibrationRig3D
extends Node3D
## Parameterized @tool composite for Sandbox calibration & testbed rooms:
## generates repeating test-rig overhead light gantries and metric calibration pillar rows
## with 1m/2m brass scale rings.

const GENERATED_NAME := "_GeneratedCalibrationRig"

@export var auto_rebuild: bool = true:
	set(v):
		auto_rebuild = v
		if auto_rebuild:
			_schedule_rebuild()

@export_group("Array Layout")
@export_range(1, 20, 1) var station_count: int = 3:
	set(v):
		station_count = maxi(1, v)
		_schedule_rebuild()

@export_range(1.0, 8.0, 0.1) var station_spacing: float = 2.0:
	set(v):
		station_spacing = maxf(1.0, v)
		_schedule_rebuild()

@export_range(1.0, 10.0, 0.05) var span_width: float = 3.4:
	set(v):
		span_width = maxf(1.0, v)
		_schedule_rebuild()

@export_enum("Z_AXIS", "X_AXIS") var layout_axis: int = 0:
	set(v):
		layout_axis = v
		_schedule_rebuild()

@export_group("Calibration Pillars")
@export var include_pillars: bool = true:
	set(v):
		include_pillars = v
		_schedule_rebuild()

@export_range(1.8, 6.2, 0.05) var pillar_height: float = 2.9:
	set(v):
		pillar_height = maxf(1.8, v)
		_schedule_rebuild()

@export_range(0.04, 0.25, 0.01) var pillar_radius: float = 0.07:
	set(v):
		pillar_radius = maxf(0.04, v)
		_schedule_rebuild()

@export var include_scale_rings: bool = true:
	set(v):
		include_scale_rings = v
		_schedule_rebuild()

@export_group("Overhead Light Gantries")
@export var include_light_gantries: bool = true:
	set(v):
		include_light_gantries = v
		_schedule_rebuild()

@export_range(1.8, 6.0, 0.05) var gantry_height: float = 2.72:
	set(v):
		gantry_height = maxf(1.8, v)
		_schedule_rebuild()

@export_range(1, 3, 1) var lamps_per_gantry: int = 1:
	set(v):
		lamps_per_gantry = clampi(v, 1, 3)
		_schedule_rebuild()

@export var lamp_emission_color: Color = Color(1.0, 0.86, 0.64, 1.0):
	set(v):
		lamp_emission_color = v
		_schedule_rebuild()

@export_range(0.0, 4.0, 0.1) var lamp_emission_energy: float = 1.4:
	set(v):
		lamp_emission_energy = maxf(0.0, v)
		_schedule_rebuild()

@export_group("Materials")
@export var frame_color: Color = Color(0.18, 0.20, 0.23, 1.0):
	set(v):
		frame_color = v
		_schedule_rebuild()

@export var brass_color: Color = Color(0.76, 0.58, 0.28, 1.0):
	set(v):
		brass_color = v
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

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = frame_color
	frame_mat.metallic = 0.65
	frame_mat.roughness = 0.48

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = brass_color
	brass_mat.metallic = 0.82
	brass_mat.roughness = 0.30

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = lamp_emission_color
	glow_mat.emission_enabled = true
	glow_mat.emission = lamp_emission_color
	glow_mat.emission_energy_multiplier = lamp_emission_energy

	var half_span := span_width * 0.5

	for i in range(station_count):
		var along := float(i) * station_spacing
		if include_pillars:
			for side in [-1, 1]:
				var pos := _rig_pos(along, float(side) * half_span, 0.0)
				_add_calibration_pillar(container, "CalPillar_%d_%s" % [i, "R" if side > 0 else "L"], pos, frame_mat, brass_mat)

		if include_light_gantries:
			var bar_pos := _rig_pos(along, 0.0, gantry_height)
			var bar_size := Vector3(span_width, 0.06, 0.06) if layout_axis == 0 else Vector3(0.06, 0.06, span_width)
			_add_box(container, "GantryBar_%d" % i, bar_pos, bar_size, frame_mat)

			for li in range(lamps_per_gantry):
				var frac := 0.5 if lamps_per_gantry == 1 else float(li + 1) / float(lamps_per_gantry + 1)
				var across := lerpf(-half_span * 0.72, half_span * 0.72, frac)
				var hpos := _rig_pos(along, across, gantry_height - 0.10)
				_add_box(container, "LampHood_%d_%d" % [i, li], hpos, Vector3(0.22, 0.09, 0.22), frame_mat)
				_add_box(container, "LampLens_%d_%d" % [i, li], hpos + Vector3(0, -0.055, 0), Vector3(0.16, 0.03, 0.16), glow_mat)


func _rig_pos(along: float, across: float, y: float) -> Vector3:
	if layout_axis == 0:
		return Vector3(across, y, along)
	return Vector3(along, y, across)


func _add_box(parent: Node3D, label: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = label
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _add_calibration_pillar(parent: Node3D, label: String, base_pos: Vector3, frame_mat: Material, brass_mat: Material) -> void:
	var g := Node3D.new()
	g.name = label
	g.position = base_pos
	parent.add_child(g)

	var base_w := pillar_radius * 3.2
	_add_box(g, "Foot", Vector3(0, 0.06, 0), Vector3(base_w, 0.12, base_w), frame_mat)

	var shaft := MeshInstance3D.new()
	shaft.name = "Post"
	var cm := CylinderMesh.new()
	cm.top_radius = pillar_radius
	cm.bottom_radius = pillar_radius
	cm.height = pillar_height
	cm.radial_segments = 12
	shaft.mesh = cm
	shaft.material_override = frame_mat
	shaft.position = Vector3(0, pillar_height * 0.5, 0)
	g.add_child(shaft)

	if include_scale_rings:
		for meter_y in [1.0, 2.0]:
			if meter_y < pillar_height - 0.15:
				var ring := MeshInstance3D.new()
				ring.name = "ScaleRing_%dm" % int(meter_y)
				var rm := CylinderMesh.new()
				rm.top_radius = pillar_radius * 1.28
				rm.bottom_radius = pillar_radius * 1.28
				rm.height = 0.045
				rm.radial_segments = 12
				ring.mesh = rm
				ring.material_override = brass_mat
				ring.position = Vector3(0, meter_y, 0)
				g.add_child(ring)

	_add_box(g, "Cap", Vector3(0, pillar_height + 0.03, 0), Vector3(base_w * 0.85, 0.06, base_w * 0.85), brass_mat)
