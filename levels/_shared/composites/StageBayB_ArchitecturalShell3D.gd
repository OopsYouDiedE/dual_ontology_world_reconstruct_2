@tool
class_name StageBayBArchitecturalShell3D
extends Node3D
## Configurable @tool architectural shell composite for standard crossing stage bays (group B:
## meridian, relay, returns, shutter, wash). Generates a complete 360-degree outer masonry shell
## (thick back & side walls, solid roof cap & cornice, bottom plinth, and front portal casing)
## while strictly keeping the +Z StageSocket3D doorway, Approach0..2, Arrival, and Label3D clear.

const GENERATED_CONTAINER_NAME := "_GeneratedStageBayBShell"
const HallFinish := preload("res://framework/rendering/surfaces/HallFinish.gdshader")

enum ShellStyle {
	OBSERVATORY,
	EXCHANGE,
	ARCHIVE,
	BARRIER,
	PUMP_VAULT,
}

@export var preview_in_editor: bool = true:
	set(v):
		if preview_in_editor == v:
			return
		preview_in_editor = v
		_schedule_rebuild()

@export var shell_style: ShellStyle = ShellStyle.OBSERVATORY:
	set(v):
		if shell_style == v:
			return
		shell_style = v
		_schedule_rebuild()

@export_group("Shell Dimensions")
@export_range(2.6, 5.2, 0.05) var bay_width: float = 3.10:
	set(v):
		var clamped := clampf(v, 2.6, 5.2)
		if is_equal_approx(bay_width, clamped):
			return
		bay_width = clamped
		_schedule_rebuild()

@export_range(0.75, 2.20, 0.02) var bay_depth: float = 1.06:
	set(v):
		var clamped := clampf(v, 0.75, 2.20)
		if is_equal_approx(bay_depth, clamped):
			return
		bay_depth = clamped
		_schedule_rebuild()

@export_range(2.00, 2.60, 0.02) var bay_height: float = 2.24:
	set(v):
		var clamped := clampf(v, 2.00, 2.60)
		if is_equal_approx(bay_height, clamped):
			return
		bay_height = clamped
		_schedule_rebuild()

@export_range(0.14, 0.40, 0.02) var wall_thickness: float = 0.22:
	set(v):
		var clamped := clampf(v, 0.14, 0.40)
		if is_equal_approx(wall_thickness, clamped):
			return
		wall_thickness = clamped
		_schedule_rebuild()

@export_range(0.03, 0.12, 0.01) var plinth_height: float = 0.06:
	set(v):
		var clamped := clampf(v, 0.03, 0.12)
		if is_equal_approx(plinth_height, clamped):
			return
		plinth_height = clamped
		_schedule_rebuild()

@export_range(-0.40, 0.36, 0.01) var front_plane_z: float = 0.30:
	set(v):
		var clamped := clampf(v, -0.40, 0.36)
		if is_equal_approx(front_plane_z, clamped):
			return
		front_plane_z = clamped
		_schedule_rebuild()

@export_group("Portal Surround")
@export_range(0.10, 0.30, 0.01) var portal_jamb_width: float = 0.16:
	set(v):
		var clamped := clampf(v, 0.10, 0.30)
		if is_equal_approx(portal_jamb_width, clamped):
			return
		portal_jamb_width = clamped
		_schedule_rebuild()

@export_range(0.12, 0.30, 0.01) var portal_lintel_height: float = 0.18:
	set(v):
		var clamped := clampf(v, 0.12, 0.30)
		if is_equal_approx(portal_lintel_height, clamped):
			return
		portal_lintel_height = clamped
		_schedule_rebuild()

@export var include_collision: bool = true:
	set(v):
		if include_collision == v:
			return
		include_collision = v
		_schedule_rebuild()

@export_group("Appearance")
@export var use_hall_finish: bool = true:
	set(v):
		if use_hall_finish == v:
			return
		use_hall_finish = v
		_schedule_rebuild()

@export var primary_color: Color = Color(0.24, 0.28, 0.32, 1.0):
	set(v):
		if primary_color.is_equal_approx(v):
			return
		primary_color = v
		_schedule_rebuild()

@export var trim_color: Color = Color(0.35, 0.32, 0.28, 1.0):
	set(v):
		if trim_color.is_equal_approx(v):
			return
		trim_color = v
		_schedule_rebuild()

@export var accent_color: Color = Color(0.75, 0.62, 0.39, 1.0):
	set(v):
		if accent_color.is_equal_approx(v):
			return
		accent_color = v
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

	var mat_wall := _make_material(primary_color, 0.86, 0.06, 0.0)
	var mat_trim := _make_material(trim_color, 0.72, 0.05, 0.35)
	var mat_accent := _make_material(accent_color, 0.42, 0.04, 0.0)
	var mat_plinth := _make_material(primary_color.darkened(0.24), 0.90, 0.07, 0.0)

	var half_w := bay_width * 0.5
	var outer_w := bay_width + wall_thickness * 2.0
	var roof_thick := 0.20
	var total_h := bay_height + roof_thick
	var back_inner_z := front_plane_z - bay_depth
	var back_outer_z := back_inner_z - wall_thickness
	var total_d := front_plane_z - back_outer_z
	var mid_z := (back_outer_z + front_plane_z) * 0.5

	# 1. Bottom solid plinth / architectural base (stays behind front_plane_z + 0.04)
	_add_box(container, "BasePlinth", Vector3(outer_w + 0.08, plinth_height, total_d + 0.06),
		Vector3(0.0, plinth_height * 0.5, mid_z + 0.02), mat_plinth)
	for side: float in [-1.0, 1.0]:
		_add_box(container, "SideCurb_%s" % ("L" if side < 0.0 else "R"),
			Vector3(wall_thickness + 0.10, plinth_height + 0.05, total_d + 0.04),
			Vector3(side * (half_w + wall_thickness * 0.5), (plinth_height + 0.05) * 0.5, mid_z + 0.01), mat_trim)

	# 2. Outer thick rear wall shell + exterior vertical buttresses
	_add_box(container, "BackWallShell", Vector3(outer_w, total_h, wall_thickness),
		Vector3(0.0, total_h * 0.5, back_inner_z - wall_thickness * 0.5), mat_wall)
	for bx: float in [-half_w * 0.72, 0.0, half_w * 0.72]:
		_add_box(container, "RearButtress_%d" % int(round((bx + 2.0) * 10.0)),
			Vector3(0.16, total_h - 0.08, 0.09),
			Vector3(bx, (total_h - 0.08) * 0.5, back_outer_z - 0.045), mat_trim)

	# 3. Left & right outer thick side wall shells + dado trim
	for side: float in [-1.0, 1.0]:
		var side_tag := "Left" if side < 0.0 else "Right"
		var wx := side * (half_w + wall_thickness * 0.5)
		_add_box(container, "%sWallShell" % side_tag,
			Vector3(wall_thickness, total_h, total_d),
			Vector3(wx, total_h * 0.5, mid_z), mat_wall)
		# Interior dado band
		_add_box(container, "%sDadoBand" % side_tag,
			Vector3(0.04, 0.08, bay_depth),
			Vector3(side * (half_w - 0.02), 0.96, (back_inner_z + front_plane_z) * 0.5), mat_trim)
		# Exterior vertical pilaster rib
		_add_box(container, "%sExteriorPilaster" % side_tag,
			Vector3(0.07, total_h - 0.12, 0.18),
			Vector3(side * (half_w + wall_thickness + 0.035), (total_h - 0.12) * 0.5, mid_z), mat_trim)

	# 4. Top solid roof cap & stepped cornice entablature
	_add_box(container, "RoofCapShell",
		Vector3(outer_w + 0.10, roof_thick, total_d + 0.10),
		Vector3(0.0, bay_height + roof_thick * 0.5, mid_z + 0.03), mat_wall)
	_add_box(container, "CorniceCrown",
		Vector3(outer_w + 0.18, 0.07, total_d + 0.16),
		Vector3(0.0, total_h + 0.035, mid_z + 0.04), mat_trim)

	# 5. Front portal surround (open doorway casing on +Z — strictly unobstructed!)
	var jamb_h := bay_height - plinth_height
	var jamb_z := front_plane_z + 0.03
	for side: float in [-1.0, 1.0]:
		var side_tag := "Left" if side < 0.0 else "Right"
		var jx := side * (half_w + portal_jamb_width * 0.42)
		_add_box(container, "Portal%sJamb" % side_tag,
			Vector3(portal_jamb_width, jamb_h, 0.12),
			Vector3(jx, plinth_height + jamb_h * 0.5, jamb_z), mat_trim)
		_add_box(container, "Portal%sCapital" % side_tag,
			Vector3(portal_jamb_width + 0.06, 0.09, 0.16),
			Vector3(jx, bay_height - portal_lintel_height + 0.02, jamb_z + 0.01), mat_accent)

	var lintel_y := bay_height - portal_lintel_height * 0.5
	_add_box(container, "PortalLintel",
		Vector3(outer_w + 0.08, portal_lintel_height, 0.14),
		Vector3(0.0, lintel_y, jamb_z), mat_trim)
	_add_box(container, "PortalAccentFillet",
		Vector3(bay_width + 0.10, 0.035, 0.16),
		Vector3(0.0, bay_height - portal_lintel_height + 0.018, jamb_z + 0.01), mat_accent)

	# 6. Style-specific architectural crown / transom keystone
	_build_style_crown(container, half_w, bay_height, jamb_z, mat_trim, mat_accent)

	# 7. Shell collision (back, left, right, roof ONLY — front +Z portal stays 100% open)
	if include_collision:
		var body := StaticBody3D.new()
		body.name = "ShellCollision"
		container.add_child(body)
		_add_collider(body, "BackWallCol", Vector3(outer_w, total_h, wall_thickness),
			Vector3(0.0, total_h * 0.5, back_inner_z - wall_thickness * 0.5))
		for side: float in [-1.0, 1.0]:
			_add_collider(body, "SideWallCol_%s" % ("L" if side < 0.0 else "R"),
				Vector3(wall_thickness, total_h, total_d),
				Vector3(side * (half_w + wall_thickness * 0.5), total_h * 0.5, mid_z))
		_add_collider(body, "RoofCapCol", Vector3(outer_w + 0.10, roof_thick, total_d + 0.10),
			Vector3(0.0, bay_height + roof_thick * 0.5, mid_z + 0.03))


func _build_style_crown(parent: Node3D, half_w: float, ceiling_y: float, jamb_z: float,
		mat_trim: Material, mat_accent: Material) -> void:
	match shell_style:
		ShellStyle.OBSERVATORY:
			# Brass meridian crest & twin finial bosses
			_add_box(parent, "MeridianKeystone", Vector3(0.46, 0.11, 0.17),
				Vector3(0.0, ceiling_y + 0.06, jamb_z + 0.02), mat_accent)
			for side: float in [-1.0, 1.0]:
				_add_cylinder(parent, "ObservatoryFinial_%s" % ("L" if side < 0.0 else "R"),
					0.045, 0.14, Vector3(side * (half_w + 0.08), ceiling_y + 0.15, jamb_z), mat_accent)
		ShellStyle.EXCHANGE:
			# Twin brass relay header brackets
			for side: float in [-1.0, 1.0]:
				_add_box(parent, "ExchangeBracket_%s" % ("L" if side < 0.0 else "R"),
					Vector3(0.18, 0.14, 0.18),
					Vector3(side * (half_w * 0.62), ceiling_y + 0.05, jamb_z + 0.02), mat_accent)
		ShellStyle.ARCHIVE:
			# Stepped archival pediment block
			_add_box(parent, "ArchivePediment", Vector3(1.10, 0.08, 0.16),
				Vector3(0.0, ceiling_y + 0.08, jamb_z + 0.01), mat_trim)
			_add_box(parent, "ArchiveCrest", Vector3(0.54, 0.07, 0.17),
				Vector3(0.0, ceiling_y + 0.14, jamb_z + 0.02), mat_accent)
		ShellStyle.BARRIER:
			# Riveted iron header beam with flanking bolt plates
			_add_box(parent, "BarrierHeaderBar", Vector3(half_w * 2.0 + 0.24, 0.08, 0.18),
				Vector3(0.0, ceiling_y + 0.04, jamb_z + 0.02), mat_accent)
		ShellStyle.PUMP_VAULT:
			# Vault keystone & twin pipe-collar escutcheons
			_add_box(parent, "VaultKeystone", Vector3(0.32, 0.14, 0.18),
				Vector3(0.0, ceiling_y + 0.05, jamb_z + 0.02), mat_trim)
			for side: float in [-1.0, 1.0]:
				_add_cylinder(parent, "VaultEscutcheon_%s" % ("L" if side < 0.0 else "R"),
					0.055, 0.06, Vector3(side * (half_w * 0.78), ceiling_y - 0.08, jamb_z + 0.05), mat_accent)


func _make_material(color: Color, roughness: float, grain: float, wood_amt: float) -> Material:
	if use_hall_finish and HallFinish != null:
		var mat := ShaderMaterial.new()
		mat.shader = HallFinish
		mat.set_shader_parameter("pigment", color)
		mat.set_shader_parameter("surface_roughness", roughness)
		mat.set_shader_parameter("grain", grain)
		mat.set_shader_parameter("wood", wood_amt)
		mat.set_shader_parameter("pale_wash", 0.0)
		mat.set_shader_parameter("toon_on", true)
		mat.set_shader_parameter("toon_strength", 0.86)
		return mat
	var std := StandardMaterial3D.new()
	std.albedo_color = color
	std.roughness = roughness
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


func _add_collider(body: StaticBody3D, col_name: String, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = pos
	body.add_child(cs)


func _clear_generated() -> void:
	var old := get_node_or_null(GENERATED_CONTAINER_NAME)
	if old != null:
		remove_child(old)
		old.queue_free()
