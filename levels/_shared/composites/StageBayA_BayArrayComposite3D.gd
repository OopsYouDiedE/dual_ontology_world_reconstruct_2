@tool
class_name StageBayABayArrayComposite3D
extends Node3D
## Parametric @tool composite entity for Stage Bay A repeating structural assemblies:
## manages regular bay rib frames, overhead linear light strip arrays, and stage-specific
## equipment/conduit modules aligned to the 3-bay fixture pitch (0.814m default)
## while leaving all front +Z labels, plates, and Approach0..2 zones completely clear.

const GENERATED_ROOT_NAME := "StageBayABayArrayGenerated"

enum ModuleStyle {
	AIRLOCK_SEAL_FRAME = 0,
	DARKROOM_HOOD_RAIL = 1,
	SWITCHBOARD_CONDUIT_RACK = 2,
	HALL_ARCH_PILASTER = 3,
	INTAKE_CHUTE_FRAME = 4,
	LIFT_COUNTERWEIGHT_GUIDE = 5,
}

@export var preview_in_editor := true:
	set(value):
		preview_in_editor = value
		if is_inside_tree():
			rebuild()

@export_range(1, 8, 1) var bay_count := 3:
	set(value):
		bay_count = clampi(value, 1, 8)
		if is_inside_tree():
			rebuild()

@export_range(0.4, 2.0, 0.002) var bay_spacing := 0.814:
	set(value):
		bay_spacing = clampf(value, 0.4, 2.0)
		if is_inside_tree():
			rebuild()

@export_range(1.2, 4.0, 0.02) var bay_height := 1.94:
	set(value):
		bay_height = clampf(value, 1.2, 4.0)
		if is_inside_tree():
			rebuild()

@export_range(0.4, 2.0, 0.02) var bay_depth := 0.72:
	set(value):
		bay_depth = clampf(value, 0.4, 2.0)
		if is_inside_tree():
			rebuild()

@export_range(-0.5, 0.5, 0.01) var array_center_z := -0.06:
	set(value):
		array_center_z = clampf(value, -0.5, 0.5)
		if is_inside_tree():
			rebuild()

@export_enum(
	"Airlock Seal Frame",
	"Darkroom Hood Rail",
	"Switchboard Conduit Rack",
	"Hall Arch Pilaster",
	"Intake Chute Frame",
	"Lift Counterweight Guide"
) var module_style: int = ModuleStyle.AIRLOCK_SEAL_FRAME:
	set(value):
		module_style = clampi(value, 0, 5)
		if is_inside_tree():
			rebuild()

@export var include_rib_frames := true:
	set(value):
		include_rib_frames = value
		if is_inside_tree():
			rebuild()

@export var include_light_array := true:
	set(value):
		include_light_array = value
		if is_inside_tree():
			rebuild()

@export var include_module_sequence := true:
	set(value):
		include_module_sequence = value
		if is_inside_tree():
			rebuild()

@export var metal_color := Color(0.24, 0.28, 0.31, 1.0):
	set(value):
		metal_color = value
		if is_inside_tree():
			rebuild()

@export var trim_color := Color(0.66, 0.55, 0.37, 1.0):
	set(value):
		trim_color = value
		if is_inside_tree():
			rebuild()

@export var light_tint := Color(0.95, 0.87, 0.68, 1.0):
	set(value):
		light_tint = value
		if is_inside_tree():
			rebuild()

@export_range(0.0, 4.0, 0.1) var light_emission_energy := 1.4:
	set(value):
		light_emission_energy = clampf(value, 0.0, 4.0)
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

	var metal_mat := _make_mat(metal_color, 0.58, 0.38)
	var trim_mat := _make_mat(trim_color, 0.42, 0.62)
	var lens_mat := _make_emissive_mat(light_tint, light_emission_energy)

	_generated_root = Node3D.new()
	_generated_root.name = GENERATED_ROOT_NAME
	_generated_root.set_meta(&"_structure_generated", true)
	add_child(_generated_root)

	var total_span := float(bay_count) * bay_spacing
	var start_x := -total_span * 0.5
	var front_z := array_center_z + bay_depth * 0.5
	var back_z := array_center_z - bay_depth * 0.5

	# 1. Repeating structural rib frames separating each bay (bay_count + 1 ribs)
	if include_rib_frames:
		var ribs_root := Node3D.new()
		ribs_root.name = "RibFrames"
		_generated_root.add_child(ribs_root)

		var rib_w := 0.045
		var rib_top_y := bay_height - 0.03
		for i in (bay_count + 1):
			var rx := start_x + float(i) * bay_spacing
			var rib := Node3D.new()
			rib.name = "Rib_%02d" % i
			rib.position = Vector3(rx, 0.0, 0.0)
			ribs_root.add_child(rib)

			# Rear vertical rib post + overhead tie beam + front bracket corbel (keeps Plate/Folio clear)
			_add_box(rib, "RearPost", Vector3(rib_w, bay_height, 0.06), Vector3(0.0, bay_height * 0.5, back_z + 0.03), metal_mat)
			_add_box(rib, "TopTie", Vector3(rib_w, 0.06, bay_depth), Vector3(0.0, rib_top_y, array_center_z), metal_mat)
			_add_box(rib, "FrontCorbel", Vector3(rib_w + 0.012, 0.16, 0.055), Vector3(0.0, bay_height - 0.11, front_z - 0.025), trim_mat)
			_add_box(rib, "BaseAnchor", Vector3(rib_w + 0.02, 0.08, 0.08), Vector3(0.0, 0.04, front_z - 0.04), trim_mat)

	# 2. Overhead linear light strip array centered over each bay
	if include_light_array:
		var lights_root := Node3D.new()
		lights_root.name = "OverheadLightArray"
		_generated_root.add_child(lights_root)

		var bar_len := maxf(0.24, bay_spacing - 0.22)
		var bar_y := bay_height - 0.055
		var bar_z := front_z - 0.06
		for i in bay_count:
			var bx := start_x + (float(i) + 0.5) * bay_spacing
			var unit := Node3D.new()
			unit.name = "LightBar_%02d" % i
			unit.position = Vector3(bx, bar_y, bar_z)
			lights_root.add_child(unit)

			_add_box(unit, "Hood", Vector3(bar_len, 0.04, 0.09), Vector3.ZERO, metal_mat)
			_add_box(unit, "Lens", Vector3(bar_len - 0.06, 0.018, 0.048), Vector3(0.0, -0.024, 0.005), lens_mat)
			_add_box(unit, "EndCapL", Vector3(0.025, 0.05, 0.10), Vector3(-bar_len * 0.5, 0.0, 0.0), trim_mat)
			_add_box(unit, "EndCapR", Vector3(0.025, 0.05, 0.10), Vector3(bar_len * 0.5, 0.0, 0.0), trim_mat)

	# 3. Stage-specific repeating equipment/architectural module sequence per bay
	if include_module_sequence:
		var mods_root := Node3D.new()
		mods_root.name = "BayModules"
		_generated_root.add_child(mods_root)

		for i in bay_count:
			var bx := start_x + (float(i) + 0.5) * bay_spacing
			var mod := Node3D.new()
			mod.name = "BayModule_%02d" % i
			mod.position = Vector3(bx, 0.0, 0.0)
			mods_root.add_child(mod)
			_build_style_module(mod, bay_spacing, bay_height, back_z, front_z, metal_mat, trim_mat)


func _build_style_module(
	parent: Node3D,
	pitch: float,
	height: float,
	back_z: float,
	front_z: float,
	metal_mat: Material,
	trim_mat: Material
) -> void:
	var span := pitch - 0.12
	var top_y := height + 0.14
	match module_style:
		ModuleStyle.AIRLOCK_SEAL_FRAME:
			# Top pressure-seal manifold canisters & rear bulkhead clamp rails
			_add_box(parent, "SealManifold", Vector3(span * 0.72, 0.09, 0.14), Vector3(0.0, top_y + 0.045, back_z + 0.18), metal_mat)
			_add_box(parent, "SealGaugeCollar", Vector3(0.11, 0.11, 0.05), Vector3(0.0, top_y + 0.055, front_z - 0.10), trim_mat)
			_add_box(parent, "SealClampBar", Vector3(span, 0.035, 0.035), Vector3(0.0, 0.06, front_z - 0.03), trim_mat)
		ModuleStyle.DARKROOM_HOOD_RAIL:
			# Overhead light-trap baffle hood & exhaust louvre stack per bay
			_add_box(parent, "LightTrapBaffle", Vector3(span * 0.88, 0.08, 0.22), Vector3(0.0, top_y + 0.04, back_z + 0.22), metal_mat)
			_add_box(parent, "ExhaustLouvre", Vector3(span * 0.52, 0.06, 0.09), Vector3(0.0, top_y + 0.11, back_z + 0.14), trim_mat)
		ModuleStyle.SWITCHBOARD_CONDUIT_RACK:
			# Overhead telegraph conduit risers & brass busbar per bay
			_add_box(parent, "ConduitBus", Vector3(span * 0.86, 0.055, 0.07), Vector3(0.0, top_y + 0.03, back_z + 0.14), trim_mat)
			for sub: float in [-1.0, 1.0]:
				_add_box(parent, "Riser_%s" % ("L" if sub < 0.0 else "R"), Vector3(0.045, 0.18, 0.045), Vector3(sub * span * 0.26, top_y + 0.09, back_z + 0.14), metal_mat)
		ModuleStyle.HALL_ARCH_PILASTER:
			# Classical cornice dentil block & crest medallion over each bay
			_add_box(parent, "CrestPlinth", Vector3(span * 0.74, 0.075, 0.12), Vector3(0.0, top_y + 0.038, front_z - 0.12), metal_mat)
			_add_box(parent, "CrestMedallion", Vector3(0.16, 0.095, 0.05), Vector3(0.0, top_y + 0.048, front_z - 0.05), trim_mat)
		ModuleStyle.INTAKE_CHUTE_FRAME:
			# Dispatch pneumatic header box & index bracket per bay
			_add_box(parent, "ChuteHeader", Vector3(span * 0.78, 0.10, 0.16), Vector3(0.0, top_y + 0.05, back_z + 0.20), metal_mat)
			_add_box(parent, "IndexBracket", Vector3(span * 0.42, 0.045, 0.06), Vector3(0.0, top_y + 0.025, front_z - 0.08), trim_mat)
		ModuleStyle.LIFT_COUNTERWEIGHT_GUIDE:
			# Twin vertical counterweight rail stubs & pulley yoke on top cap
			_add_box(parent, "PulleyYoke", Vector3(span * 0.68, 0.11, 0.15), Vector3(0.0, top_y + 0.055, back_z + 0.18), metal_mat)
			_add_box(parent, "SheaveWheel", Vector3(0.05, 0.16, 0.16), Vector3(0.0, top_y + 0.09, back_z + 0.18), trim_mat)


func get_generated_bay_count() -> int:
	if not is_instance_valid(_generated_root):
		return 0
	var lights := _generated_root.get_node_or_null("OverheadLightArray")
	if lights != null:
		return lights.get_child_count()
	var mods := _generated_root.get_node_or_null("BayModules")
	if mods != null:
		return mods.get_child_count()
	return 0


func _clear_generated() -> void:
	if _generated_root != null and is_instance_valid(_generated_root):
		remove_child(_generated_root)
		_generated_root.free()
		_generated_root = null
	for child in get_children():
		if child.has_meta(&"_structure_generated") or child.name == GENERATED_ROOT_NAME:
			remove_child(child)
			child.free()


func _make_mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _make_emissive_mat(color: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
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
