@tool
class_name Level94TownFacadeRow3D
extends Node3D
## Editor-live & runtime parametric 1930s stop-motion town facade row composite entity.
## Commercial-grade stylized miniature houses: 0.22m stone foundation plinth, 2-step entry porch
## with knee-braced awning, 0.35m overhanging dual-slope roof with fascia/bargeboards/ridge cap,
## stepped brick chimney with crown, recessed 4-pane mullioned windows with louvered shutters,
## recessed double-panel wood door with brass hardware, corner pilasters & belly band, plus
## ornate cast-iron street lamps and atomic `siren_pole.tscn` instances along the local Z axis.

const GENERATED_META: StringName = &"_l94_town_facade_row_generated"
const DEFAULT_SIREN_POLE_PATH := "res://levels/backrooms/level_94/parts/siren_pole.tscn"
const MATERIALS_SCRIPT_PATH := "res://levels/backrooms/level_94/parts/level94_materials.gd"

const STUCCO_PALETTE: Array[Color] = [
	Color(0.945, 0.895, 0.785, 1.0), # Warm cream
	Color(0.84, 0.90, 0.86, 1.0),    # Pastel mint
	Color(0.93, 0.84, 0.80, 1.0),    # Dusty blush
	Color(0.86, 0.89, 0.94, 1.0),    # Powder blue
	Color(0.94, 0.90, 0.72, 1.0),    # Butter yellow
]

const ROOF_PALETTE: Array[Color] = [
	Color(0.64, 0.34, 0.25, 1.0), # Terracotta clay
	Color(0.42, 0.45, 0.49, 1.0), # Vintage slate
	Color(0.55, 0.36, 0.24, 1.0), # Cedar shingle
	Color(0.36, 0.46, 0.40, 1.0), # Moss tin
]

const SHUTTER_PALETTE: Array[Color] = [
	Color(0.28, 0.44, 0.36, 1.0),
	Color(0.32, 0.42, 0.56, 1.0),
	Color(0.58, 0.28, 0.25, 1.0),
	Color(0.46, 0.38, 0.28, 1.0),
]

@export var preview_in_editor := true:
	set(value):
		if preview_in_editor == value:
			return
		preview_in_editor = value
		_schedule_rebuild()

@export_range(1, 12, 1) var house_count := 3:
	set(value):
		var clamped := clampi(value, 1, 12)
		if house_count == clamped:
			return
		house_count = clamped
		_schedule_rebuild()

@export_range(4.5, 20.0, 0.25) var spacing := 7.2:
	set(value):
		var clamped := clampf(value, 4.5, 20.0)
		if is_equal_approx(spacing, clamped):
			return
		spacing = clamped
		_schedule_rebuild()

@export var seed := 941931:
	set(value):
		if seed == value:
			return
		seed = value
		_schedule_rebuild()

@export var siren_pole_scene: PackedScene = preload("res://levels/backrooms/level_94/parts/siren_pole.tscn"):
	set(value):
		if siren_pole_scene == value:
			return
		siren_pole_scene = value
		_schedule_rebuild()

@export var include_street_lamps := true:
	set(value):
		if include_street_lamps == value:
			return
		include_street_lamps = value
		_schedule_rebuild()

@export_range(1, 6, 1) var siren_interval := 2:
	set(value):
		var clamped := clampi(value, 1, 6)
		if siren_interval == clamped:
			return
		siren_interval = clamped
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_action := rebuild

var _rebuild_queued := false
var _materials_script: GDScript = null
var _mat_cache: Dictionary = {}
var _last_summary: Dictionary = {}


func _ready() -> void:
	if preview_in_editor or not Engine.is_editor_hint():
		rebuild()
	else:
		clear_generated()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		clear_generated()
		return
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_run_queued_rebuild.call_deferred()


func _run_queued_rebuild() -> void:
	_rebuild_queued = false
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		clear_generated()
		return
	rebuild()


func clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META):
			remove_child(child)
			if is_inside_tree() and not Engine.is_editor_hint():
				child.queue_free()
			else:
				child.free()
	_last_summary = {
		"house_count": 0,
		"siren_poles": 0,
		"street_lamps": 0,
		"spacing": spacing,
		"seed": seed,
	}


func get_layout_summary() -> Dictionary:
	return _last_summary.duplicate(true)


func rebuild() -> void:
	clear_generated()
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	var pole_scene := siren_pole_scene
	if pole_scene == null and ResourceLoader.exists(DEFAULT_SIREN_POLE_PATH):
		var loaded := ResourceLoader.load(DEFAULT_SIREN_POLE_PATH)
		if loaded is PackedScene:
			pole_scene = loaded as PackedScene

	var count := clampi(house_count, 1, 12)
	var half_span := float(count - 1) * spacing * 0.5
	var placed_houses := 0
	var placed_sirens := 0
	var placed_lamps := 0

	var foundation_mat := _make_matte_mat("foundation", Color(0.54, 0.52, 0.48, 1.0), 0.94)
	var foundation_cap_mat := _make_matte_mat("foundation_cap", Color(0.66, 0.64, 0.59, 1.0), 0.91)
	var trim_mat := _make_matte_mat("trim", Color(0.93, 0.90, 0.84, 1.0), 0.88)
	var fascia_mat := _make_matte_mat("fascia", Color(0.88, 0.84, 0.77, 1.0), 0.88)
	var wood_mat := _get_shared_material("wood_miniature_studio", Color(0.50, 0.35, 0.22, 1.0), 0.86)
	var wood_dark_mat := _make_matte_mat("wood_dark", Color(0.36, 0.24, 0.15, 1.0), 0.88)
	var brick_mat := _make_matte_mat("brick", Color(0.58, 0.31, 0.25, 1.0), 0.92)
	var brick_cap_mat := _make_matte_mat("brick_cap", Color(0.68, 0.64, 0.59, 1.0), 0.90)
	var ridge_mat := _make_matte_mat("ridge", Color(0.34, 0.24, 0.20, 1.0), 0.89)
	var recess_mat := _make_matte_mat("recess_dark", Color(0.14, 0.16, 0.20, 1.0), 0.92)
	var glass_mat := _make_glass_mat()
	var iron_mat := _make_metal_mat("iron", Color(0.18, 0.19, 0.21, 1.0), 0.45, 0.55)
	var brass_mat := _make_metal_mat("brass", Color(0.82, 0.66, 0.28, 1.0), 0.30, 0.82)
	var bulb_mat := _make_bulb_mat()

	for i in count:
		var z_center := -half_span + float(i) * spacing
		var width_x := rng.randf_range(3.6, 4.4)
		var depth_z := clampf(spacing * rng.randf_range(0.68, 0.80), 4.0, spacing - 0.9)
		var wall_h := rng.randf_range(3.7, 4.5)
		var roof_h := rng.randf_range(1.75, 2.20)
		var plinth_top_y := 0.22

		var stucco_col: Color = STUCCO_PALETTE[(i + rng.randi_range(0, STUCCO_PALETTE.size() - 1)) % STUCCO_PALETTE.size()]
		var roof_col: Color = ROOF_PALETTE[(i + rng.randi_range(0, ROOF_PALETTE.size() - 1)) % ROOF_PALETTE.size()]
		var shutter_col: Color = SHUTTER_PALETTE[(i + rng.randi_range(0, SHUTTER_PALETTE.size() - 1)) % SHUTTER_PALETTE.size()]

		var stucco_mat := _get_shared_material("stucco_1930s_pastel", stucco_col, 0.93, stucco_col)
		var roof_mat := _make_matte_mat("roof_%d" % i, roof_col, 0.90)
		var shutter_mat := _make_matte_mat("shutter_%d" % i, shutter_col, 0.88)

		var house_root := Node3D.new()
		house_root.name = "VintageHouse_%02d" % i
		house_root.position = Vector3(0.0, 0.0, z_center)
		house_root.set_meta(GENERATED_META, true)

		# 1. Protruding 0.22m Stone Foundation Plinth + Water-Table Cap (360-deg grounded)
		var plinth_h := 0.62
		_add_box_with_col(
			house_root,
			"FoundationPlinth",
			Vector3(width_x + 0.44, plinth_h, depth_z + 0.44),
			Vector3(0.0, plinth_top_y - plinth_h * 0.5, 0.0),
			foundation_mat
		)
		_add_mesh_box(
			house_root,
			"FoundationWaterTable",
			Vector3(width_x + 0.48, 0.07, depth_z + 0.48),
			Vector3(0.0, plinth_top_y + 0.02, 0.0),
			foundation_cap_mat
		)

		# 2. Complete 4-Sided Solid Architectural Wall Shell + Corner Pilasters + Belly Band
		_add_box_with_col(
			house_root,
			"SolidWallShell",
			Vector3(width_x, wall_h, depth_z),
			Vector3(0.0, plinth_top_y + wall_h * 0.5, 0.0),
			stucco_mat
		)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var cx: float = sx * (width_x * 0.5 - 0.02)
				var cz: float = sz * (depth_z * 0.5 - 0.02)
				_add_mesh_box(
					house_root,
					"CornerTrim_%d_%d" % [int(sx), int(sz)],
					Vector3(0.24, wall_h + 0.04, 0.24),
					Vector3(cx, plinth_top_y + wall_h * 0.5, cz),
					trim_mat
				)
				_add_mesh_box(
					house_root,
					"CornerCap_%d_%d" % [int(sx), int(sz)],
					Vector3(0.30, 0.12, 0.30),
					Vector3(cx, plinth_top_y + wall_h - 0.06, cz),
					trim_mat
				)
		# Horizontal Belly Band wrapping all 4 walls
		var belly_y := plinth_top_y + wall_h * 0.58
		_add_mesh_box(
			house_root,
			"BellyBand",
			Vector3(width_x + 0.14, 0.14, depth_z + 0.14),
			Vector3(0.0, belly_y, 0.0),
			trim_mat
		)

		# 3. Eave Soffit Seal + Stucco Gable End-Walls + Gable Louvre Vents
		var eave_y := plinth_top_y + wall_h
		_add_mesh_box(
			house_root,
			"EaveSoffitSeal",
			Vector3(width_x + 0.68, 0.14, depth_z + 0.68),
			Vector3(0.0, eave_y + 0.04, 0.0),
			trim_mat
		)
		var gable_prism := PrismMesh.new()
		gable_prism.size = Vector3(width_x + 0.04, roof_h - 0.06, 0.26)
		for sz_idx in [-1, 1]:
			var gable_mi := MeshInstance3D.new()
			gable_mi.name = "GableEndWall_%s" % ("North" if sz_idx < 0 else "South")
			gable_mi.mesh = gable_prism
			gable_mi.material_override = stucco_mat
			gable_mi.position = Vector3(
				0.0,
				eave_y + (roof_h - 0.06) * 0.5,
				float(sz_idx) * (depth_z * 0.5 - 0.08)
			)
			house_root.add_child(gable_mi)
			# Small attic vent louver on gable triangle
			_add_mesh_box(
				house_root,
				"GableVent_%s" % ("N" if sz_idx < 0 else "S"),
				Vector3(0.54, 0.44, 0.12),
				Vector3(0.0, eave_y + roof_h * 0.44, float(sz_idx) * (depth_z * 0.5 + 0.04)),
				trim_mat
			)
			_add_mesh_box(
				house_root,
				"GableVentSlats_%s" % ("N" if sz_idx < 0 else "S"),
				Vector3(0.40, 0.30, 0.14),
				Vector3(0.0, eave_y + roof_h * 0.44, float(sz_idx) * (depth_z * 0.5 + 0.05)),
				shutter_mat
			)

		# 4. Overhanging Dual-Slope Gable Roof (0.35m eave overhang) + Fascia + Bargeboards + Ridge Cap
		var eave_overhang := 0.35
		var half_run := width_x * 0.5 + eave_overhang
		var roof_rise := roof_h
		var slope_len := sqrt(half_run * half_run + roof_rise * roof_rise) + 0.14
		var slope_angle := atan2(roof_rise, half_run)
		var roof_depth := depth_z + eave_overhang * 2.0
		var peak_y := eave_y + roof_h + 0.06

		for sx in [-1.0, 1.0]:
			var slope_mi := _add_mesh_box(
				house_root,
				"RoofSlope_%s" % ("E" if sx > 0.0 else "W"),
				Vector3(slope_len, 0.16, roof_depth),
				Vector3(sx * half_run * 0.5, eave_y + roof_rise * 0.5 + 0.04, 0.0),
				roof_mat
			)
			slope_mi.rotation.z = -sx * slope_angle
			# Horizontal Eave Fascia Board along outer eave edge
			_add_mesh_box(
				house_root,
				"EaveFascia_%s" % ("E" if sx > 0.0 else "W"),
				Vector3(0.10, 0.18, roof_depth + 0.06),
				Vector3(sx * (width_x * 0.5 + eave_overhang), eave_y - 0.02, 0.0),
				fascia_mat
			)
			# Angled Bargeboards along North & South gable edges
			for sz in [-1.0, 1.0]:
				var barge := _add_mesh_box(
					house_root,
					"Bargeboard_%d_%d" % [int(sx), int(sz)],
					Vector3(slope_len + 0.08, 0.20, 0.10),
					Vector3(sx * half_run * 0.5, eave_y + roof_rise * 0.5 + 0.02, sz * (roof_depth * 0.5 + 0.01)),
					fascia_mat
				)
				barge.rotation.z = -sx * slope_angle

		# Ridge Cap Beam along roof peak
		_add_mesh_box(
			house_root,
			"RidgeCap",
			Vector3(0.24, 0.18, roof_depth + 0.16),
			Vector3(0.0, peak_y + 0.04, 0.0),
			ridge_mat
		)

		# 5. Stepped Brick Chimney with Base, Neck, Corbel Crown & Clay Flue Pot
		var chim_x := -width_x * 0.22
		var chim_z := -depth_z * 0.22
		var chim_base_y := eave_y + roof_h * 0.46
		_add_mesh_box(house_root, "ChimneyBase", Vector3(0.84, 0.65, 0.84), Vector3(chim_x, chim_base_y, chim_z), brick_mat)
		_add_mesh_box(house_root, "ChimneyShaft", Vector3(0.64, 1.25, 0.64), Vector3(chim_x, chim_base_y + 0.82, chim_z), brick_mat)
		_add_mesh_box(house_root, "ChimneyCorbel", Vector3(0.76, 0.14, 0.76), Vector3(chim_x, chim_base_y + 1.46, chim_z), brick_mat)
		_add_mesh_box(house_root, "ChimneyCrown", Vector3(0.84, 0.12, 0.84), Vector3(chim_x, chim_base_y + 1.58, chim_z), brick_cap_mat)
		var flue_mi := MeshInstance3D.new()
		flue_mi.name = "ChimneyFluePot"
		var flue_cyl := CylinderMesh.new()
		flue_cyl.top_radius = 0.13
		flue_cyl.bottom_radius = 0.16
		flue_cyl.height = 0.34
		flue_cyl.radial_segments = 10
		flue_mi.mesh = flue_cyl
		flue_mi.material_override = brick_mat
		flue_mi.position = Vector3(chim_x, chim_base_y + 1.78, chim_z)
		house_root.add_child(flue_mi)

		# 6. Front (+X) Facade: 2-Step Stone Entry + Knee-Braced Porch Awning + Recessed Paneled Door
		var front_x := width_x * 0.5
		_add_recessed_door_unit(
			house_root,
			"FrontDoorUnit",
			Vector3(front_x, plinth_top_y, 0.0),
			1.0,
			wood_mat,
			wood_dark_mat,
			trim_mat,
			brass_mat
		)
		# 2-Step Entry Stone Porch
		_add_box_with_col(
			house_root,
			"PorchLandingUpper",
			Vector3(0.95, 0.22, 1.85),
			Vector3(front_x + 0.47, 0.11, 0.0),
			foundation_mat
		)
		_add_box_with_col(
			house_root,
			"PorchStepLower",
			Vector3(0.42, 0.11, 1.55),
			Vector3(front_x + 1.12, 0.055, 0.0),
			foundation_cap_mat
		)
		# Porch Awning Roof + Fascia + Support Timber Posts + Diagonal Knee-Braces
		var porch_top_y := plinth_top_y + 2.46
		var awning_roof := _add_mesh_box(
			house_root,
			"PorchAwningRoof",
			Vector3(1.18, 0.11, 2.08),
			Vector3(front_x + 0.54, porch_top_y + 0.08, 0.0),
			roof_mat
		)
		awning_roof.rotation.z = -0.26
		_add_mesh_box(
			house_root,
			"PorchAwningBeam",
			Vector3(0.14, 0.16, 2.04),
			Vector3(front_x + 0.96, porch_top_y - 0.12, 0.0),
			trim_mat
		)
		for sz in [-1.0, 1.0]:
			var pz: float = float(sz) * 0.84
			_add_mesh_box(
				house_root,
				"PorchPostBase_%s" % ("N" if sz < 0.0 else "S"),
				Vector3(0.20, 0.18, 0.20),
				Vector3(front_x + 0.92, plinth_top_y + 0.09, pz),
				foundation_cap_mat
			)
			_add_mesh_box(
				house_root,
				"PorchPost_%s" % ("N" if sz < 0.0 else "S"),
				Vector3(0.12, porch_top_y - plinth_top_y - 0.18, 0.12),
				Vector3(front_x + 0.92, plinth_top_y + (porch_top_y - plinth_top_y) * 0.5, pz),
				trim_mat
			)
			# 45-deg diagonal knee-brace connecting post to porch beam
			var brace := _add_mesh_box(
				house_root,
				"PorchKneeBrace_%s" % ("N" if sz < 0.0 else "S"),
				Vector3(0.08, 0.54, 0.08),
				Vector3(front_x + 0.72, porch_top_y - 0.28, pz),
				wood_dark_mat
			)
			brace.rotation.z = 0.78

		var win_z_off := minf(depth_z * 0.32, 1.72)
		for sz in [-1.0, 1.0]:
			_add_window_unit(
				house_root,
				"FrontWin_%s" % ("N" if sz < 0.0 else "S"),
				Vector3(front_x, plinth_top_y + 1.56, sz * win_z_off),
				1.0,
				1.10,
				1.26,
				glass_mat,
				recess_mat,
				trim_mat,
				shutter_mat
			)

		# 7. Rear (-X) Facade Windows so the back side is architecturally complete
		var back_x := -width_x * 0.5
		for sz in [-1.0, 1.0]:
			_add_window_unit(
				house_root,
				"RearWin_%s" % ("N" if sz < 0.0 else "S"),
				Vector3(back_x, plinth_top_y + 1.62, sz * win_z_off),
				-1.0,
				0.96,
				1.12,
				glass_mat,
				recess_mat,
				trim_mat,
				shutter_mat
			)

		add_child(house_root)
		placed_houses += 1

		# 8. Street-side Ornate Cast-Iron Street Lamp or Atomic Siren Pole along the front sidewalk (+X)
		var curb_x := width_x * 0.5 + 1.85
		if i % siren_interval == 0 and pole_scene != null:
			var pole_inst := pole_scene.instantiate() as Node3D
			if pole_inst != null:
				pole_inst.name = "SirenPole_%02d" % i
				pole_inst.position = Vector3(curb_x + 0.35, 0.0, z_center + spacing * 0.42)
				pole_inst.rotation.y = rng.randf_range(-0.35, 0.35)
				pole_inst.set_meta(GENERATED_META, true)
				add_child(pole_inst)
				placed_sirens += 1
		elif include_street_lamps:
			var lamp := _build_street_lamp(
				"StreetLamp_%02d" % i,
				Vector3(curb_x, 0.0, z_center + spacing * 0.40),
				iron_mat,
				bulb_mat
			)
			lamp.set_meta(GENERATED_META, true)
			add_child(lamp)
			placed_lamps += 1

	_last_summary = {
		"house_count": placed_houses,
		"siren_poles": placed_sirens,
		"street_lamps": placed_lamps,
		"spacing": spacing,
		"seed": seed,
	}


func _add_recessed_door_unit(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	normal_x: float,
	wood_mat: Material,
	wood_dark_mat: Material,
	trim_mat: Material,
	brass_mat: Material
) -> void:
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	parent.add_child(root)

	var door_w := 1.04
	var door_h := 2.14
	# Outer door casing (left/right/top + lintel cap)
	_add_mesh_box(root, "DoorCasingL", Vector3(0.14, door_h + 0.10, 0.12), Vector3(normal_x * 0.05, door_h * 0.5 + 0.05, -(door_w * 0.5 + 0.06)), trim_mat)
	_add_mesh_box(root, "DoorCasingR", Vector3(0.14, door_h + 0.10, 0.12), Vector3(normal_x * 0.05, door_h * 0.5 + 0.05, door_w * 0.5 + 0.06), trim_mat)
	_add_mesh_box(root, "DoorCasingTop", Vector3(0.16, 0.14, door_w + 0.28), Vector3(normal_x * 0.06, door_h + 0.07, 0.0), trim_mat)
	_add_mesh_box(root, "DoorHeaderCrown", Vector3(0.22, 0.08, door_w + 0.36), Vector3(normal_x * 0.09, door_h + 0.16, 0.0), trim_mat)
	# Recessed door slab
	_add_mesh_box(root, "DoorSlab", Vector3(0.08, door_h, door_w), Vector3(normal_x * 0.02, door_h * 0.5, 0.0), wood_mat)
	# Double recessed wood panels (upper & lower inset + raised molding)
	_add_mesh_box(root, "DoorUpperPanelFrame", Vector3(0.06, 0.78, 0.68), Vector3(normal_x * 0.055, 1.56, 0.0), wood_dark_mat)
	_add_mesh_box(root, "DoorUpperPanelIn", Vector3(0.07, 0.66, 0.56), Vector3(normal_x * 0.062, 1.56, 0.0), wood_mat)
	_add_mesh_box(root, "DoorLowerPanelFrame", Vector3(0.06, 0.74, 0.68), Vector3(normal_x * 0.055, 0.62, 0.0), wood_dark_mat)
	_add_mesh_box(root, "DoorLowerPanelIn", Vector3(0.07, 0.62, 0.56), Vector3(normal_x * 0.062, 0.62, 0.0), wood_mat)
	# Brass escutcheon plate + spherical brass doorknob
	_add_mesh_box(root, "BrassPlate", Vector3(0.03, 0.16, 0.06), Vector3(normal_x * 0.07, 1.04, 0.36), brass_mat)
	var knob_mi := MeshInstance3D.new()
	knob_mi.name = "BrassKnob"
	var knob_sp := SphereMesh.new()
	knob_sp.radius = 0.042
	knob_sp.height = 0.084
	knob_sp.radial_segments = 10
	knob_sp.rings = 6
	knob_mi.mesh = knob_sp
	knob_mi.material_override = brass_mat
	knob_mi.position = Vector3(normal_x * 0.11, 1.04, 0.36)
	root.add_child(knob_mi)


func _add_window_unit(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	normal_x: float,
	win_w: float,
	win_h: float,
	glass_mat: Material,
	recess_mat: Material,
	trim_mat: Material,
	shutter_mat: Material
) -> void:
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	parent.add_child(root)

	# Recessed shadow backing + glass pane
	_add_mesh_box(root, "RecessBack", Vector3(0.04, win_h + 0.02, win_w + 0.02), Vector3(normal_x * 0.01, 0.0, 0.0), recess_mat)
	_add_mesh_box(root, "Glass", Vector3(0.05, win_h - 0.06, win_w - 0.06), Vector3(normal_x * 0.035, 0.0, 0.0), glass_mat)
	# Full 4-sided outer casing (proud of glass for recessed look)
	_add_mesh_box(root, "CasingTop", Vector3(0.14, 0.10, win_w + 0.22), Vector3(normal_x * 0.06, win_h * 0.5 + 0.05, 0.0), trim_mat)
	_add_mesh_box(root, "HeaderCrown", Vector3(0.18, 0.06, win_w + 0.30), Vector3(normal_x * 0.08, win_h * 0.5 + 0.12, 0.0), trim_mat)
	_add_mesh_box(root, "CasingL", Vector3(0.13, win_h, 0.10), Vector3(normal_x * 0.055, 0.0, -(win_w * 0.5 + 0.05)), trim_mat)
	_add_mesh_box(root, "CasingR", Vector3(0.13, win_h, 0.10), Vector3(normal_x * 0.055, 0.0, win_w * 0.5 + 0.05), trim_mat)
	# Protruding window sill + lower apron
	_add_mesh_box(root, "Sill", Vector3(0.24, 0.10, win_w + 0.30), Vector3(normal_x * 0.09, -win_h * 0.5 - 0.05, 0.0), trim_mat)
	_add_mesh_box(root, "SillApron", Vector3(0.14, 0.07, win_w + 0.18), Vector3(normal_x * 0.05, -win_h * 0.5 - 0.12, 0.0), trim_mat)
	# 4-pane cross mullions
	_add_mesh_box(root, "MullionV", Vector3(0.08, win_h - 0.04, 0.055), Vector3(normal_x * 0.055, 0.0, 0.0), trim_mat)
	_add_mesh_box(root, "MullionH", Vector3(0.08, 0.055, win_w - 0.04), Vector3(normal_x * 0.055, 0.0, 0.0), trim_mat)
	# Paired wooden decorative shutters with louver rail bars
	for sz in [-1.0, 1.0]:
		var sh_z: float = float(sz) * (win_w * 0.5 + 0.24)
		var side := "L" if sz < 0.0 else "R"
		_add_mesh_box(root, "Shutter_%s" % side, Vector3(0.07, win_h, 0.30), Vector3(normal_x * 0.06, 0.0, sh_z), shutter_mat)
		_add_mesh_box(root, "ShutterRailTop_%s" % side, Vector3(0.09, 0.08, 0.32), Vector3(normal_x * 0.07, win_h * 0.42, sh_z), shutter_mat)
		_add_mesh_box(root, "ShutterRailMid_%s" % side, Vector3(0.09, 0.07, 0.32), Vector3(normal_x * 0.07, 0.0, sh_z), shutter_mat)
		_add_mesh_box(root, "ShutterRailBot_%s" % side, Vector3(0.09, 0.08, 0.32), Vector3(normal_x * 0.07, -win_h * 0.42, sh_z), shutter_mat)


func _build_street_lamp(node_name: String, pos: Vector3, iron_mat: Material, bulb_mat: Material) -> Node3D:
	var lamp := Node3D.new()
	lamp.name = node_name
	lamp.position = pos

	# 1. Stepped octagonal cast-iron plinth
	_add_cyl(lamp, "PlinthStep1", 0.28, 0.32, 0.16, 8, Vector3(0.0, 0.08, 0.0), iron_mat)
	_add_cyl(lamp, "PlinthStep2", 0.18, 0.25, 0.38, 8, Vector3(0.0, 0.35, 0.0), iron_mat)
	_add_cyl(lamp, "BaseCollar", 0.13, 0.17, 0.16, 8, Vector3(0.0, 0.62, 0.0), iron_mat)

	# 2. Tapered fluted column with mid & top collar moldings
	_add_cyl(lamp, "PoleLower", 0.085, 0.11, 1.35, 8, Vector3(0.0, 1.37, 0.0), iron_mat)
	_add_cyl(lamp, "MidRing", 0.12, 0.12, 0.09, 8, Vector3(0.0, 2.06, 0.0), iron_mat)
	_add_cyl(lamp, "PoleUpper", 0.06, 0.082, 1.48, 8, Vector3(0.0, 2.84, 0.0), iron_mat)
	_add_cyl(lamp, "TopCapital", 0.12, 0.075, 0.14, 8, Vector3(0.0, 3.62, 0.0), iron_mat)

	# 3. Scrollwork cantilever bracket arm (+X toward street)
	var arm_len := 0.56
	_add_mesh_box(lamp, "CantileverArm", Vector3(arm_len, 0.06, 0.06), Vector3(arm_len * 0.5, 3.66, 0.0), iron_mat)
	var scroll_diag := _add_mesh_box(lamp, "BracketScrollBrace", Vector3(0.46, 0.045, 0.045), Vector3(0.24, 3.44, 0.0), iron_mat)
	scroll_diag.rotation.z = 0.72
	_add_cyl(lamp, "BracketScrollRing", 0.09, 0.09, 0.04, 10, Vector3(0.22, 3.55, 0.0), iron_mat).rotation.x = PI * 0.5

	# 4. Hexagonal lantern cage with glowing core & top spire finial
	var lx := arm_len
	_add_cyl(lamp, "LanternBase", 0.16, 0.08, 0.10, 6, Vector3(lx, 3.24, 0.0), iron_mat)
	_add_cyl(lamp, "LanternGlass", 0.19, 0.14, 0.38, 6, Vector3(lx, 3.48, 0.0), bulb_mat)
	for k in 6:
		var ang := float(k) * TAU / 6.0
		var rx := lx + cos(ang) * 0.18
		var rz := sin(ang) * 0.18
		_add_mesh_box(lamp, "LanternRib_%d" % k, Vector3(0.025, 0.40, 0.025), Vector3(rx, 3.48, rz), iron_mat)
	_add_cyl(lamp, "LanternHood", 0.04, 0.26, 0.20, 6, Vector3(lx, 3.77, 0.0), iron_mat)
	_add_cyl(lamp, "LanternFinial", 0.012, 0.035, 0.18, 6, Vector3(lx, 3.94, 0.0), iron_mat)

	var col_body := StaticBody3D.new()
	col_body.name = "Collision"
	col_body.collision_layer = 1
	col_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.24
	shape.height = 3.9
	cs.shape = shape
	cs.position = Vector3(0.0, 1.95, 0.0)
	col_body.add_child(cs)
	lamp.add_child(col_body)

	return lamp


func _add_cyl(
	parent: Node3D,
	node_name: String,
	top_r: float,
	bot_r: float,
	h: float,
	segs: int,
	pos: Vector3,
	mat: Material
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.height = h
	cyl.radial_segments = segs
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_mesh_box(parent: Node3D, node_name: String, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_box_with_col(parent: Node3D, node_name: String, sz: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	return body


func _get_shared_material(method_name: String, fallback_color: Color, roughness: float, arg = null) -> Material:
	if _materials_script == null and ResourceLoader.exists(MATERIALS_SCRIPT_PATH):
		var loaded := ResourceLoader.load(MATERIALS_SCRIPT_PATH)
		if loaded is GDScript:
			_materials_script = loaded as GDScript
	if _materials_script != null:
		var mat_res = _materials_script.call(method_name, arg) if arg != null else _materials_script.call(method_name)
		if mat_res is Material:
			return mat_res as Material
	return _make_matte_mat("%s_%s" % [method_name, fallback_color.to_html(false)], fallback_color, roughness)


func _make_matte_mat(key: String, col: Color, roughness: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	mat.metallic = 0.0
	mat.metallic_specular = 0.12
	_mat_cache[key] = mat
	return mat


func _make_metal_mat(key: String, col: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	mat.metallic = metallic
	_mat_cache[key] = mat
	return mat


func _make_glass_mat() -> StandardMaterial3D:
	if _mat_cache.has("glass"):
		return _mat_cache["glass"]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.34, 0.42, 1.0)
	mat.roughness = 0.18
	mat.metallic = 0.15
	_mat_cache["glass"] = mat
	return mat


func _make_bulb_mat() -> StandardMaterial3D:
	if _mat_cache.has("bulb"):
		return _mat_cache["bulb"]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.96, 0.84, 1.0)
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.93, 0.72, 1.0)
	mat.emission_energy_multiplier = 1.25
	_mat_cache["bulb"] = mat
	return mat
