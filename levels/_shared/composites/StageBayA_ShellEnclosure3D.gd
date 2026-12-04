@tool
class_name StageBayAShellEnclosure3D
extends Node3D
## Parametric @tool architectural shell enclosure for Stage Bay A fixtures
## (airlock, darkroom, exchange, hall, intake, lift).
## Builds complete outer thick side/back walls, top roof cap slab with stepped cornice,
## bottom thick foundation slab, and front +Z portal frame collar while keeping the
## entire +Z interactive opening, Approach0..2 markers, and Arrival marker unobstructed.

const GENERATED_ROOT_NAME := "StageBayAShellGenerated"

enum ShellPalette {
	SLATE_BRASS = 0,
	DARKROOM_OXIDE = 1,
	SWITCHBOARD_WALNUT = 2,
	ARCHIVE_STONE = 3,
	DISPATCH_IRON = 4,
	COUNTERWEIGHT_STEEL = 5,
}

@export var preview_in_editor := true:
	set(value):
		preview_in_editor = value
		if is_inside_tree():
			rebuild()

@export_enum(
	"Slate Brass",
	"Darkroom Oxide",
	"Switchboard Walnut",
	"Archive Stone",
	"Dispatch Iron",
	"Counterweight Steel"
) var shell_palette: int = ShellPalette.SLATE_BRASS:
	set(value):
		shell_palette = clampi(value, 0, 5)
		if is_inside_tree():
			rebuild()

@export_range(1.6, 5.0, 0.02) var shell_width := 2.52:
	set(value):
		shell_width = clampf(value, 1.6, 5.0)
		if is_inside_tree():
			rebuild()

@export_range(1.4, 4.0, 0.02) var shell_height := 1.96:
	set(value):
		shell_height = clampf(value, 1.4, 4.0)
		if is_inside_tree():
			rebuild()

@export_range(0.45, 2.0, 0.02) var shell_depth := 0.72:
	set(value):
		shell_depth = clampf(value, 0.45, 2.0)
		if is_inside_tree():
			rebuild()

@export_range(-0.5, 0.5, 0.01) var shell_center_z := -0.06:
	set(value):
		shell_center_z = clampf(value, -0.5, 0.5)
		if is_inside_tree():
			rebuild()

@export_range(0.06, 0.35, 0.01) var wall_thickness := 0.12:
	set(value):
		wall_thickness = clampf(value, 0.06, 0.35)
		if is_inside_tree():
			rebuild()

@export_range(0.06, 0.35, 0.01) var roof_thickness := 0.14:
	set(value):
		roof_thickness = clampf(value, 0.06, 0.35)
		if is_inside_tree():
			rebuild()

@export_range(0.06, 0.35, 0.01) var foundation_thickness := 0.16:
	set(value):
		foundation_thickness = clampf(value, 0.06, 0.35)
		if is_inside_tree():
			rebuild()

@export_range(0.04, 0.22, 0.01) var portal_collar_width := 0.10:
	set(value):
		portal_collar_width = clampf(value, 0.04, 0.22)
		if is_inside_tree():
			rebuild()

@export_range(0.03, 0.16, 0.01) var portal_collar_depth := 0.06:
	set(value):
		portal_collar_depth = clampf(value, 0.03, 0.16)
		if is_inside_tree():
			rebuild()

@export var include_back_bulkhead := true:
	set(value):
		include_back_bulkhead = value
		if is_inside_tree():
			rebuild()

@export var include_top_cap := true:
	set(value):
		include_top_cap = value
		if is_inside_tree():
			rebuild()

@export var include_foundation_slab := true:
	set(value):
		include_foundation_slab = value
		if is_inside_tree():
			rebuild()

@export var include_portal_collar := true:
	set(value):
		include_portal_collar = value
		if is_inside_tree():
			rebuild()

@export_tool_button("Rebuild") var rebuild_button := rebuild

var _generated_root: Node3D = null


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	_clear_generated()
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	var mats := _build_palette_materials(shell_palette)
	_generated_root = Node3D.new()
	_generated_root.name = GENERATED_ROOT_NAME
	_generated_root.set_meta(&"_structure_generated", true)
	add_child(_generated_root)

	var half_w := shell_width * 0.5
	var half_d := shell_depth * 0.5
	var front_z := shell_center_z + half_d
	var back_z := shell_center_z - half_d
	var outer_w := shell_width + wall_thickness * 2.0
	var outer_d := shell_depth + wall_thickness

	# 1. Outer thick side walls (left & right) enclosing -Z..+front_z without entering +Z approach zone
	var side_center_z := shell_center_z - wall_thickness * 0.5
	var side_x := half_w + wall_thickness * 0.5
	var side_h := shell_height
	var side_y := side_h * 0.5
	_add_box(
		_generated_root,
		"OuterWallLeft",
		Vector3(wall_thickness, side_h, outer_d),
		Vector3(-side_x, side_y, side_center_z),
		mats["shell"]
	)
	_add_box(
		_generated_root,
		"OuterWallRight",
		Vector3(wall_thickness, side_h, outer_d),
		Vector3(side_x, side_y, side_center_z),
		mats["shell"]
	)

	# Side wall exterior pilaster buttresses for solid architectural silhouette
	for sx: float in [-1.0, 1.0]:
		var buttress_x: float = sx * (half_w + wall_thickness + 0.025)
		_add_box(
			_generated_root,
			"SideButtressFront_%s" % ("L" if sx < 0.0 else "R"),
			Vector3(0.05, side_h * 0.96, 0.10),
			Vector3(buttress_x, side_y, front_z - 0.08),
			mats["trim"]
		)
		_add_box(
			_generated_root,
			"SideButtressRear_%s" % ("L" if sx < 0.0 else "R"),
			Vector3(0.05, side_h * 0.96, 0.10),
			Vector3(buttress_x, side_y, back_z - wall_thickness + 0.08),
			mats["trim"]
		)

	# 2. Rear structural bulkhead wall (-Z) sealing the back face completely
	if include_back_bulkhead:
		var rear_z := back_z - wall_thickness * 0.5
		_add_box(
			_generated_root,
			"BackBulkhead",
			Vector3(outer_w, side_h, wall_thickness),
			Vector3(0.0, side_y, rear_z),
			mats["shell"]
		)
		# Horizontal rear stiffener bands
		for idx in 3:
			var band_y := 0.28 + float(idx) * ((side_h - 0.56) * 0.5)
			_add_box(
				_generated_root,
				"RearStiffener_%02d" % idx,
				Vector3(outer_w - 0.04, 0.07, 0.045),
				Vector3(0.0, band_y, back_z - wall_thickness - 0.022),
				mats["accent"]
			)

	# 3. Top roof cap slab (+Y) + stepped cornice cap sealing the top completely
	if include_top_cap:
		var roof_z := shell_center_z - wall_thickness * 0.5 + portal_collar_depth * 0.35
		var roof_d := outer_d + portal_collar_depth * 0.7
		var roof_y := shell_height + roof_thickness * 0.5
		_add_box(
			_generated_root,
			"TopCapSlab",
			Vector3(outer_w + 0.06, roof_thickness, roof_d),
			Vector3(0.0, roof_y, roof_z),
			mats["shell"]
		)
		_add_box(
			_generated_root,
			"TopCorniceTrim",
			Vector3(outer_w + 0.12, 0.045, roof_d + 0.05),
			Vector3(0.0, shell_height + roof_thickness + 0.022, roof_z),
			mats["trim"]
		)

	# 4. Bottom thick foundation slab sealing the underside cleanly (extends downward from Y=0.02)
	if include_foundation_slab:
		var base_top_y := 0.02
		var base_y := base_top_y - foundation_thickness * 0.5
		var base_z := shell_center_z - wall_thickness * 0.5 + portal_collar_depth * 0.25
		var base_d := outer_d + portal_collar_depth * 0.5
		_add_box(
			_generated_root,
			"FoundationSlab",
			Vector3(outer_w + 0.08, foundation_thickness, base_d),
			Vector3(0.0, base_y, base_z),
			mats["foundation"]
		)
		_add_box(
			_generated_root,
			"FoundationPlinthBand",
			Vector3(outer_w + 0.12, 0.045, base_d + 0.04),
			Vector3(0.0, base_top_y - foundation_thickness + 0.022, base_z),
			mats["trim"]
		)

	# 5. Front +Z portal frame collar (perimeter jambs + header lintel + recessed threshold bar)
	# Strictly keeps the entire interior opening [-half_w, +half_w] x [0.02, shell_height] clear!
	if include_portal_collar:
		var collar_z := front_z + portal_collar_depth * 0.5
		var jamb_x := half_w + portal_collar_width * 0.5
		_add_box(
			_generated_root,
			"PortalJambLeft",
			Vector3(portal_collar_width, shell_height, portal_collar_depth),
			Vector3(-jamb_x, shell_height * 0.5, collar_z),
			mats["trim"]
		)
		_add_box(
			_generated_root,
			"PortalJambRight",
			Vector3(portal_collar_width, shell_height, portal_collar_depth),
			Vector3(jamb_x, shell_height * 0.5, collar_z),
			mats["trim"]
		)
		_add_box(
			_generated_root,
			"PortalHeaderLintel",
			Vector3(shell_width + portal_collar_width * 2.0, portal_collar_width, portal_collar_depth + 0.015),
			Vector3(0.0, shell_height + portal_collar_width * 0.45, collar_z + 0.005),
			mats["accent"]
		)
		# Low flush threshold strip at Y = 0.01 so floor opening stays completely walkable
		_add_box(
			_generated_root,
			"PortalThresholdSill",
			Vector3(shell_width + portal_collar_width * 2.0, 0.02, portal_collar_depth),
			Vector3(0.0, 0.01, collar_z),
			mats["foundation"]
		)


func get_shell_part_count() -> int:
	return _generated_root.get_child_count() if is_instance_valid(_generated_root) else 0


func _clear_generated() -> void:
	if _generated_root != null and is_instance_valid(_generated_root):
		remove_child(_generated_root)
		_generated_root.free()
		_generated_root = null
	for child in get_children():
		if child.has_meta(&"_structure_generated") or child.name == GENERATED_ROOT_NAME:
			remove_child(child)
			child.free()


func _build_palette_materials(palette_id: int) -> Dictionary:
	var shell_col := Color(0.24, 0.28, 0.31)
	var trim_col := Color(0.42, 0.37, 0.29)
	var accent_col := Color(0.62, 0.51, 0.34)
	var base_col := Color(0.17, 0.19, 0.21)

	match palette_id:
		ShellPalette.DARKROOM_OXIDE:
			shell_col = Color(0.22, 0.19, 0.21)
			trim_col = Color(0.36, 0.27, 0.25)
			accent_col = Color(0.58, 0.38, 0.28)
			base_col = Color(0.15, 0.14, 0.15)
		ShellPalette.SWITCHBOARD_WALNUT:
			shell_col = Color(0.28, 0.24, 0.21)
			trim_col = Color(0.45, 0.36, 0.26)
			accent_col = Color(0.68, 0.56, 0.36)
			base_col = Color(0.18, 0.16, 0.15)
		ShellPalette.ARCHIVE_STONE:
			shell_col = Color(0.32, 0.33, 0.31)
			trim_col = Color(0.48, 0.44, 0.36)
			accent_col = Color(0.66, 0.57, 0.40)
			base_col = Color(0.20, 0.21, 0.20)
		ShellPalette.DISPATCH_IRON:
			shell_col = Color(0.25, 0.28, 0.30)
			trim_col = Color(0.41, 0.38, 0.32)
			accent_col = Color(0.66, 0.55, 0.37)
			base_col = Color(0.16, 0.18, 0.20)
		ShellPalette.COUNTERWEIGHT_STEEL:
			shell_col = Color(0.22, 0.26, 0.29)
			trim_col = Color(0.34, 0.38, 0.40)
			accent_col = Color(0.58, 0.52, 0.38)
			base_col = Color(0.14, 0.16, 0.18)

	return {
		"shell": _make_mat(shell_col, 0.82, 0.12),
		"trim": _make_mat(trim_col, 0.62, 0.35),
		"accent": _make_mat(accent_col, 0.46, 0.55),
		"foundation": _make_mat(base_col, 0.90, 0.08),
	}


func _make_mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
