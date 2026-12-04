@tool
class_name StageBayBEquipmentArray3D
extends Node3D
## Configurable @tool composite entity managing repeating regular structural/mechanical arrays
## inside group-B crossing stage bays (meridian, relay, returns, shutter, wash):
## - MERIDIAN_COLONNADE: observatory brass-capped fluted column row & meridian ceiling arcs
## - RELAY_RACK_ARRAY: insulated dispatch relay rack frames, busbars & ceramic insulator spools
## - RETURNS_PIGEONHOLE_ARRAY: dead-letter pigeonhole stanchion grid & parcel divider rails
## - SHUTTER_LOUVER_FRAME: heavy shutter mullion frames, angled louver banks & counterweight rails
## - WASH_TROUGH_MANIFOLD: wash-trough sump bays, vertical condenser standpipes & flange manifolds
## Plus a configurable overhead ceiling lamp array mounted cleanly beneath the bay canopy.

const GENERATED_CONTAINER_NAME := "_GeneratedStageBayBEquipment"
const HallFinish := preload("res://framework/rendering/surfaces/HallFinish.gdshader")

enum EquipmentMode {
	MERIDIAN_COLONNADE,
	RELAY_RACK_ARRAY,
	RETURNS_PIGEONHOLE_ARRAY,
	SHUTTER_LOUVER_FRAME,
	WASH_TROUGH_MANIFOLD,
}

@export var preview_in_editor: bool = true:
	set(v):
		if preview_in_editor == v:
			return
		preview_in_editor = v
		_schedule_rebuild()

@export var equipment_mode: EquipmentMode = EquipmentMode.MERIDIAN_COLONNADE:
	set(v):
		if equipment_mode == v:
			return
		equipment_mode = v
		_schedule_rebuild()

@export_group("Array Layout")
@export_range(2, 10, 1) var unit_count: int = 4:
	set(v):
		var clamped := clampi(v, 2, 10)
		if unit_count == clamped:
			return
		unit_count = clamped
		_schedule_rebuild()

@export_range(2.2, 4.6, 0.05) var span_width: float = 2.86:
	set(v):
		var clamped := clampf(v, 2.2, 4.6)
		if is_equal_approx(span_width, clamped):
			return
		span_width = clamped
		_schedule_rebuild()

@export_range(1.90, 2.55, 0.02) var bay_height: float = 2.18:
	set(v):
		var clamped := clampf(v, 1.90, 2.55)
		if is_equal_approx(bay_height, clamped):
			return
		bay_height = clamped
		_schedule_rebuild()

@export_range(-0.75, 0.05, 0.01) var array_z: float = -0.50:
	set(v):
		var clamped := clampf(v, -0.75, 0.05)
		if is_equal_approx(array_z, clamped):
			return
		array_z = clamped
		_schedule_rebuild()

@export_range(0.04, 0.20, 0.01) var base_y: float = 0.06:
	set(v):
		var clamped := clampf(v, 0.04, 0.20)
		if is_equal_approx(base_y, clamped):
			return
		base_y = clamped
		_schedule_rebuild()

@export_group("Overhead Lamp Array")
@export var include_ceiling_lamp_array: bool = true:
	set(v):
		if include_ceiling_lamp_array == v:
			return
		include_ceiling_lamp_array = v
		_schedule_rebuild()

@export_range(2, 8, 1) var lamp_count: int = 4:
	set(v):
		var clamped := clampi(v, 2, 8)
		if lamp_count == clamped:
			return
		lamp_count = clamped
		_schedule_rebuild()

@export_range(-0.35, 0.26, 0.01) var lamp_row_z: float = 0.04:
	set(v):
		var clamped := clampf(v, -0.35, 0.26)
		if is_equal_approx(lamp_row_z, clamped):
			return
		lamp_row_z = clamped
		_schedule_rebuild()

@export_group("Materials")
@export var use_hall_finish: bool = true:
	set(v):
		if use_hall_finish == v:
			return
		use_hall_finish = v
		_schedule_rebuild()

@export var frame_color: Color = Color(0.24, 0.27, 0.31, 1.0):
	set(v):
		if frame_color.is_equal_approx(v):
			return
		frame_color = v
		_schedule_rebuild()

@export var metal_color: Color = Color(0.73, 0.59, 0.36, 1.0):
	set(v):
		if metal_color.is_equal_approx(v):
			return
		metal_color = v
		_schedule_rebuild()

@export var lamp_glow_color: Color = Color(1.0, 0.89, 0.70, 1.0):
	set(v):
		if lamp_glow_color.is_equal_approx(v):
			return
		lamp_glow_color = v
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_button := rebuild

var _rebuild_queued: bool = false


func _ready() -> void:
	rebuild()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if _rebuild_queued:
		return
	_rebuild_queued = true
	call_deferred(&"_flush_rebuild")


func _flush_rebuild() -> void:
	_rebuild_queued = false
	if is_inside_tree():
		rebuild()


func rebuild() -> void:
	_clear_generated()
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	var container := Node3D.new()
	container.name = GENERATED_CONTAINER_NAME
	container.set_meta(&"_structure_generated", true)
	add_child(container)

	var mat_frame := _make_surface_material(frame_color, 0.76, 0.05)
	var mat_metal := _make_surface_material(metal_color, 0.38, 0.04)
	var mat_dark := _make_surface_material(frame_color.darkened(0.30), 0.85, 0.06)
	var mat_glow := _make_emissive_material(lamp_glow_color)

	match equipment_mode:
		EquipmentMode.MERIDIAN_COLONNADE:
			_build_meridian_colonnade(container, mat_frame, mat_metal, mat_dark)
		EquipmentMode.RELAY_RACK_ARRAY:
			_build_relay_rack_array(container, mat_frame, mat_metal, mat_dark)
		EquipmentMode.RETURNS_PIGEONHOLE_ARRAY:
			_build_returns_pigeonhole_array(container, mat_frame, mat_metal, mat_dark)
		EquipmentMode.SHUTTER_LOUVER_FRAME:
			_build_shutter_louver_frame(container, mat_frame, mat_metal, mat_dark)
		EquipmentMode.WASH_TROUGH_MANIFOLD:
			_build_wash_trough_manifold(container, mat_frame, mat_metal, mat_dark)

	if include_ceiling_lamp_array:
		_build_ceiling_lamp_array(container, mat_dark, mat_metal, mat_glow)


func _build_meridian_colonnade(parent: Node3D, mat_frame: Material, mat_metal: Material, mat_dark: Material) -> void:
	var h := bay_height - base_y
	var half_span := span_width * 0.5
	var step := span_width / float(maxi(1, unit_count - 1))

	for i in unit_count:
		var x := -half_span + step * float(i)
		var col_node := Node3D.new()
		col_node.name = "MeridianColumn_%02d" % i
		col_node.position = Vector3(x, base_y, array_z)
		parent.add_child(col_node)

		# Pedestal, fluted shaft, brass capital collar, and ceiling rib
		_add_box(col_node, "Pedestal", Vector3(0.14, 0.16, 0.14), Vector3(0.0, 0.08, 0.0), mat_dark)
		_add_cylinder(col_node, "Shaft", 0.048, h - 0.28, Vector3(0.0, 0.16 + (h - 0.28) * 0.5, 0.0), mat_frame)
		_add_cylinder(col_node, "BrassCollar", 0.062, 0.05, Vector3(0.0, h - 0.12, 0.0), mat_metal)
		_add_box(col_node, "Capital", Vector3(0.15, 0.08, 0.15), Vector3(0.0, h - 0.04, 0.0), mat_dark)
		# Overhead meridian rib extending forward under roof cap
		_add_box(col_node, "CeilingRib", Vector3(0.06, 0.05, 0.62), Vector3(0.0, h - 0.025, 0.30), mat_metal)

	# Upper meridian index rail
	_add_box(parent, "MeridianIndexBar", Vector3(span_width + 0.14, 0.045, 0.06),
		Vector3(0.0, bay_height - 0.16, array_z + 0.03), mat_metal)


func _build_relay_rack_array(parent: Node3D, mat_frame: Material, mat_metal: Material, mat_dark: Material) -> void:
	var h := bay_height - base_y
	var half_span := span_width * 0.5
	var step := span_width / float(maxi(1, unit_count - 1))

	for i in unit_count:
		var x := -half_span + step * float(i)
		var rack := Node3D.new()
		rack.name = "RelayRack_%02d" % i
		rack.position = Vector3(x, base_y, array_z)
		parent.add_child(rack)

		# Vertical insulated rack upright + base shoe
		_add_box(rack, "Upright", Vector3(0.07, h, 0.11), Vector3(0.0, h * 0.5, 0.0), mat_dark)
		_add_box(rack, "BaseShoe", Vector3(0.13, 0.06, 0.16), Vector3(0.0, 0.03, 0.02), mat_frame)
		# Three stacked ceramic insulator spools per upright
		for j in 3:
			var sy := 0.55 + float(j) * 0.52
			if sy < h - 0.18:
				_add_cylinder(rack, "Insulator_%d" % j, 0.036, 0.065, Vector3(0.0, sy, 0.065), mat_metal)

	# Horizontal copper busbars linking the relay rack array
	for rail_y: float in [0.55, 1.07, 1.59, bay_height - 0.16]:
		if rail_y < bay_height - 0.06:
			_add_box(parent, "RelayBusbar_%d" % int(round(rail_y * 100.0)),
				Vector3(span_width + 0.10, 0.032, 0.032),
				Vector3(0.0, rail_y, array_z + 0.065), mat_metal)


func _build_returns_pigeonhole_array(parent: Node3D, mat_frame: Material, mat_metal: Material, mat_dark: Material) -> void:
	var h := bay_height - base_y
	var half_span := span_width * 0.5
	var step := span_width / float(maxi(1, unit_count - 1))

	for i in unit_count:
		var x := -half_span + step * float(i)
		var st := Node3D.new()
		st.name = "FilingStanchion_%02d" % i
		st.position = Vector3(x, base_y, array_z)
		parent.add_child(st)

		_add_box(st, "Divider", Vector3(0.055, h, 0.14), Vector3(0.0, h * 0.5, 0.02), mat_frame)
		_add_box(st, "BrassTagClip", Vector3(0.07, 0.04, 0.03), Vector3(0.0, h - 0.22, 0.095), mat_metal)

	# Horizontal pigeonhole shelf ledges
	for shelf_y: float in [0.46, 0.94, 1.42, 1.88]:
		if shelf_y < bay_height - 0.08:
			_add_box(parent, "PigeonholeShelf_%d" % int(round(shelf_y * 100.0)),
				Vector3(span_width + 0.08, 0.035, 0.15),
				Vector3(0.0, shelf_y, array_z + 0.02), mat_dark)
			_add_box(parent, "ShelfBrassTrim_%d" % int(round(shelf_y * 100.0)),
				Vector3(span_width + 0.08, 0.018, 0.02),
				Vector3(0.0, shelf_y, array_z + 0.095), mat_metal)


func _build_shutter_louver_frame(parent: Node3D, mat_frame: Material, mat_metal: Material, mat_dark: Material) -> void:
	var h := bay_height - base_y
	var half_span := span_width * 0.5
	var step := span_width / float(maxi(1, unit_count - 1))

	for i in unit_count:
		var x := -half_span + step * float(i)
		var frame := Node3D.new()
		frame.name = "ShutterMullion_%02d" % i
		frame.position = Vector3(x, base_y, array_z)
		parent.add_child(frame)

		# Heavy iron shutter guide rail + twin bolt plates
		_add_box(frame, "GuideRail", Vector3(0.085, h, 0.13), Vector3(0.0, h * 0.5, 0.01), mat_dark)
		_add_box(frame, "GuideTrack", Vector3(0.035, h - 0.10, 0.04), Vector3(0.0, h * 0.5, 0.075), mat_metal)

	# Angled louver blade bank across upper transom & back bay
	var blade_count := clampi(unit_count + 2, 4, 10)
	var start_y := 0.34
	var end_y := bay_height - 0.14
	for b in blade_count:
		var t := float(b) / float(maxi(1, blade_count - 1))
		var by := lerpf(start_y, end_y, t)
		var blade := _add_box(parent, "LouverBlade_%02d" % b,
			Vector3(span_width - 0.06, 0.028, 0.11),
			Vector3(0.0, by, array_z + 0.02), mat_frame)
		blade.rotation_degrees.x = -26.0


func _build_wash_trough_manifold(parent: Node3D, mat_frame: Material, mat_metal: Material, mat_dark: Material) -> void:
	var h := bay_height - base_y
	var half_span := span_width * 0.5
	var step := span_width / float(maxi(1, unit_count - 1))

	# Overhead condenser header pipe
	var header_y := bay_height - 0.18
	var header := _add_cylinder(parent, "CondenserHeaderPipe", 0.042, span_width + 0.18,
		Vector3(0.0, header_y, array_z + 0.05), mat_metal)
	header.rotation_degrees.z = 90.0

	# Repeating vertical standpipes + valve flanges + sump trough ribs
	for i in unit_count:
		var x := -half_span + step * float(i)
		var unit := Node3D.new()
		unit.name = "WashManifoldUnit_%02d" % i
		unit.position = Vector3(x, base_y, array_z)
		parent.add_child(unit)

		_add_cylinder(unit, "Standpipe", 0.028, h - 0.18, Vector3(0.0, (h - 0.18) * 0.5, 0.05), mat_metal)
		_add_cylinder(unit, "UpperFlange", 0.052, 0.032, Vector3(0.0, header_y - base_y - 0.06, 0.05), mat_dark)
		_add_cylinder(unit, "MidValveCollar", 0.048, 0.042, Vector3(0.0, 1.15, 0.05), mat_dark)
		_add_box(unit, "TroughRib", Vector3(0.11, 0.24, 0.18), Vector3(0.0, 0.12, 0.05), mat_frame)

	# Continuous wash-trough curb along rear base
	_add_box(parent, "WashTroughApron", Vector3(span_width + 0.16, 0.20, 0.14),
		Vector3(0.0, base_y + 0.10, array_z + 0.04), mat_dark)


func _build_ceiling_lamp_array(parent: Node3D, mat_dark: Material, mat_metal: Material, mat_glow: Material) -> void:
	var lamp_root := Node3D.new()
	lamp_root.name = "CeilingLampArray"
	parent.add_child(lamp_root)

	var rail_width := span_width * 0.86
	var half_rail := rail_width * 0.5
	var step := rail_width / float(maxi(1, lamp_count - 1))
	var mount_y := bay_height - 0.03

	# Overhead conduit bar connecting all lamps
	_add_box(lamp_root, "LampConduitBar", Vector3(rail_width + 0.12, 0.03, 0.045),
		Vector3(0.0, mount_y, lamp_row_z), mat_dark)

	for i in lamp_count:
		var lx := -half_rail + step * float(i)
		var fixture := Node3D.new()
		fixture.name = "CeilingLamp_%02d" % i
		fixture.position = Vector3(lx, mount_y, lamp_row_z)
		lamp_root.add_child(fixture)

		_add_cylinder(fixture, "SocketCup", 0.052, 0.045, Vector3(0.0, -0.025, 0.0), mat_metal)
		_add_cylinder(fixture, "Diffuser", 0.042, 0.055, Vector3(0.0, -0.065, 0.0), mat_glow)


func _make_surface_material(color: Color, roughness: float, grain: float) -> Material:
	if use_hall_finish and HallFinish != null:
		var mat := ShaderMaterial.new()
		mat.shader = HallFinish
		mat.set_shader_parameter("pigment", color)
		mat.set_shader_parameter("surface_roughness", roughness)
		mat.set_shader_parameter("grain", grain)
		mat.set_shader_parameter("wood", 0.0)
		mat.set_shader_parameter("pale_wash", 0.0)
		mat.set_shader_parameter("toon_on", true)
		mat.set_shader_parameter("toon_strength", 0.86)
		return mat
	var std := StandardMaterial3D.new()
	std.albedo_color = color
	std.roughness = roughness
	return std


func _make_emissive_material(color: Color) -> StandardMaterial3D:
	var std := StandardMaterial3D.new()
	std.albedo_color = color
	std.emission_enabled = true
	std.emission = color
	std.emission_energy_multiplier = 1.6
	std.roughness = 0.25
	return std


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_cylinder(parent: Node3D, node_name: String, radius: float, height: float,
		pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _clear_generated() -> void:
	var old := get_node_or_null(GENERATED_CONTAINER_NAME)
	if old != null:
		remove_child(old)
		old.queue_free()
