@tool
class_name GalleryBayArray3D
extends Node3D
## Parameterized composite entity for the Structure Gallery: generates a regular
## array of exhibit bay plinth curbs, corner stanchions, overhead track rails,
## and display light fixtures across configurable halls, rows, and bays.

const RenderProfile := preload("res://framework/rendering/AcademyRenderProfile.gd")
const GENERATED_CONTAINER := "_GeneratedGalleryBays"

@export var preview_in_editor: bool = true:
	set(v):
		if preview_in_editor == v:
			return
		preview_in_editor = v
		_schedule_rebuild()

@export_group("Array Layout")
@export_range(1, 32, 1) var bay_count: int = 6:
	set(v):
		var clamped := maxi(1, v)
		if bay_count == clamped:
			return
		bay_count = clamped
		_schedule_rebuild()

@export_range(2.0, 32.0, 0.1) var bay_spacing: float = 11.0:
	set(v):
		var clamped := maxf(2.0, v)
		if is_equal_approx(bay_spacing, clamped):
			return
		bay_spacing = clamped
		_schedule_rebuild()

@export_range(1, 8, 1) var row_count: int = 2:
	set(v):
		var clamped := maxi(1, v)
		if row_count == clamped:
			return
		row_count = clamped
		_schedule_rebuild()

@export_range(2.0, 40.0, 0.1) var row_spacing: float = 14.0:
	set(v):
		var clamped := maxf(2.0, v)
		if is_equal_approx(row_spacing, clamped):
			return
		row_spacing = clamped
		_schedule_rebuild()

@export_range(1, 8, 1) var hall_count: int = 4:
	set(v):
		var clamped := maxi(1, v)
		if hall_count == clamped:
			return
		hall_count = clamped
		_schedule_rebuild()

@export_range(6.0, 64.0, 0.5) var hall_pitch: float = 26.0:
	set(v):
		var clamped := maxf(6.0, v)
		if is_equal_approx(hall_pitch, clamped):
			return
		hall_pitch = clamped
		_schedule_rebuild()

## Optional per-hall bay counts (when non-empty, overrides bay_count per hall).
@export var bays_per_hall: PackedInt32Array = PackedInt32Array([6, 5, 3, 3]):
	set(v):
		bays_per_hall = v
		_schedule_rebuild()

@export_group("Plinth & Surround Frame")
@export_range(1.0, 20.0, 0.1) var bay_width: float = 9.4:
	set(v):
		var clamped := maxf(1.0, v)
		if is_equal_approx(bay_width, clamped):
			return
		bay_width = clamped
		_schedule_rebuild()

@export_range(1.0, 20.0, 0.1) var bay_depth: float = 7.4:
	set(v):
		var clamped := maxf(1.0, v)
		if is_equal_approx(bay_depth, clamped):
			return
		bay_depth = clamped
		_schedule_rebuild()

@export_range(0.02, 1.0, 0.01) var plinth_height: float = 0.06:
	set(v):
		var clamped := maxf(0.02, v)
		if is_equal_approx(plinth_height, clamped):
			return
		plinth_height = clamped
		_schedule_rebuild()

@export_range(0.04, 1.0, 0.01) var frame_thickness: float = 0.14:
	set(v):
		var clamped := maxf(0.04, v)
		if is_equal_approx(frame_thickness, clamped):
			return
		frame_thickness = clamped
		_schedule_rebuild()

@export_range(0.1, 4.0, 0.02) var corner_post_height: float = 0.42:
	set(v):
		var clamped := maxf(0.1, v)
		if is_equal_approx(corner_post_height, clamped):
			return
		corner_post_height = clamped
		_schedule_rebuild()

@export var enable_overhead_rail: bool = true:
	set(v):
		if enable_overhead_rail == v:
			return
		enable_overhead_rail = v
		_schedule_rebuild()

@export_range(2.0, 12.0, 0.1) var rail_height: float = 4.1:
	set(v):
		var clamped := maxf(2.0, v)
		if is_equal_approx(rail_height, clamped):
			return
		rail_height = clamped
		_schedule_rebuild()

@export var enable_collision: bool = false:
	set(v):
		if enable_collision == v:
			return
		enable_collision = v
		_schedule_rebuild()

@export_group("Display Lights")
@export var enable_display_lights: bool = true:
	set(v):
		if enable_display_lights == v:
			return
		enable_display_lights = v
		_schedule_rebuild()

@export_range(1.5, 10.0, 0.1) var light_height: float = 3.85:
	set(v):
		var clamped := maxf(1.5, v)
		if is_equal_approx(light_height, clamped):
			return
		light_height = clamped
		_schedule_rebuild()

@export_range(0.0, 8.0, 0.05) var light_energy: float = 0.65:
	set(v):
		var clamped := maxf(0.0, v)
		if is_equal_approx(light_energy, clamped):
			return
		light_energy = clamped
		_schedule_rebuild()

@export_range(1.0, 30.0, 0.5) var light_range: float = 9.5:
	set(v):
		var clamped := maxf(1.0, v)
		if is_equal_approx(light_range, clamped):
			return
		light_range = clamped
		_schedule_rebuild()

@export var light_color: Color = Color(1.0, 0.94, 0.84, 1.0):
	set(v):
		if light_color == v:
			return
		light_color = v
		_schedule_rebuild()

@export_group("Materials")
@export var plinth_color: Color = Color(0.68, 0.65, 0.59, 1.0):
	set(v):
		if plinth_color == v:
			return
		plinth_color = v
		_schedule_rebuild()

@export var frame_color: Color = Color(0.24, 0.26, 0.30, 1.0):
	set(v):
		if frame_color == v:
			return
		frame_color = v
		_schedule_rebuild()

@export var fixture_color: Color = Color(0.73, 0.57, 0.31, 1.0):
	set(v):
		if fixture_color == v:
			return
		fixture_color = v
		_schedule_rebuild()

@export_tool_button("Rebuild", "Reload") var rebuild_button := rebuild

var _rebuild_queued: bool = false


func _ready() -> void:
	if Engine.is_editor_hint() and not preview_in_editor:
		_clear_generated()
		return
	rebuild()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		_clear_generated()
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
		_clear_generated()
		return
	rebuild()


func _clear_generated() -> void:
	var existing := get_node_or_null(GENERATED_CONTAINER)
	if existing != null:
		remove_child(existing)
		existing.queue_free()


func rebuild() -> void:
	_clear_generated()
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	var container := Node3D.new()
	container.name = GENERATED_CONTAINER
	add_child(container)

	var plinth_mat := _make_material(plinth_color, 0.86, 0.0)
	var frame_mat := _make_material(frame_color, 0.58, 0.25)
	var fixture_mat := _make_material(fixture_color, 0.42, 0.55)
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = light_color
	bulb_mat.emission_enabled = true
	bulb_mat.emission = light_color
	bulb_mat.emission_energy_multiplier = 2.2
	bulb_mat.roughness = 0.2

	var shared_box := BoxMesh.new()
	var shared_cyl := CylinderMesh.new()
	shared_cyl.radial_segments = 12
	shared_cyl.rings = 1
	shared_cyl.top_radius = 0.5
	shared_cyl.bottom_radius = 0.5
	shared_cyl.height = 1.0

	var half_w := bay_width * 0.5
	var half_d := bay_depth * 0.5
	var ft := frame_thickness
	var ph := plinth_height

	for h in range(hall_count):
		var count_in_hall := bay_count
		if h < bays_per_hall.size() and bays_per_hall[h] > 0:
			count_in_hall = bays_per_hall[h]

		for r in range(row_count):
			var z_center := float(h) * hall_pitch + float(r) * row_spacing
			for b in range(count_in_hall):
				var x_center := float(b) * bay_spacing
				var bay_root := Node3D.new()
				bay_root.name = "Hall%d_Row%d_Bay%d" % [h + 1, r + 1, b + 1]
				bay_root.position = Vector3(x_center, 0.0, z_center)
				container.add_child(bay_root)

				# Plinth perimeter curb frame (4 border strips around the exhibit bay).
				_add_box(bay_root, "CurbNorth", shared_box, plinth_mat,
					Vector3(0.0, ph * 0.5, -half_d), Vector3(bay_width + ft, ph, ft))
				_add_box(bay_root, "CurbSouth", shared_box, plinth_mat,
					Vector3(0.0, ph * 0.5, half_d), Vector3(bay_width + ft, ph, ft))
				_add_box(bay_root, "CurbWest", shared_box, plinth_mat,
					Vector3(-half_w, ph * 0.5, 0.0), Vector3(ft, ph, maxf(0.1, bay_depth - ft)))
				_add_box(bay_root, "CurbEast", shared_box, plinth_mat,
					Vector3(half_w, ph * 0.5, 0.0), Vector3(ft, ph, maxf(0.1, bay_depth - ft)))

				# Four corner stanchion posts with brass caps.
				for sx: float in [-1.0, 1.0]:
					for sz: float in [-1.0, 1.0]:
						var px := sx * half_w
						var pz := sz * half_d
						_add_box(bay_root, "CornerPost", shared_box, frame_mat,
							Vector3(px, corner_post_height * 0.5, pz),
							Vector3(ft * 1.15, corner_post_height, ft * 1.15))
						_add_box(bay_root, "CornerCap", shared_box, fixture_mat,
							Vector3(px, corner_post_height + 0.03, pz),
							Vector3(ft * 1.35, 0.06, ft * 1.35))

				# Overhead lighting track rail & pendant display fixture.
				if enable_overhead_rail:
					_add_box(bay_root, "OverheadRailX", shared_box, frame_mat,
						Vector3(0.0, rail_height, 0.0), Vector3(bay_width * 0.82, 0.09, 0.11))
					for sx: float in [-0.32, 0.32]:
						var rod_h := maxf(0.1, rail_height - light_height)
						_add_cyl(bay_root, "DropRod", shared_cyl, frame_mat,
							Vector3(sx * bay_width, light_height + rod_h * 0.5, 0.0),
							Vector3(0.04, rod_h, 0.04))
						_add_cyl(bay_root, "LampShade", shared_cyl, fixture_mat,
							Vector3(sx * bay_width, light_height + 0.06, 0.0),
							Vector3(0.32, 0.16, 0.32))
						_add_cyl(bay_root, "LampBulb", shared_cyl, bulb_mat,
							Vector3(sx * bay_width, light_height - 0.02, 0.0),
							Vector3(0.18, 0.06, 0.18))

				if enable_display_lights and light_energy > 0.001:
					var lamp := OmniLight3D.new()
					lamp.name = "BayDisplayLight"
					lamp.position = Vector3(0.0, light_height - 0.12, 0.0)
					lamp.light_color = light_color
					lamp.light_energy = light_energy
					lamp.omni_range = light_range
					lamp.omni_attenuation = 1.6
					lamp.shadow_enabled = false
					bay_root.add_child(lamp)


func _make_material(color: Color, roughness: float, metallic: float) -> Material:
	return RenderProfile.make_hall_finish(color, roughness, 0.05 if metallic > 0.2 else 0.07)


func _add_box(parent: Node3D, node_name: String, mesh: BoxMesh, mat: Material, pos: Vector3, size: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = size
	parent.add_child(mi)
	if enable_collision:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		col.shape = BoxShape3D.new()
		body.add_child(col)
		mi.add_child(body)


func _add_cyl(parent: Node3D, node_name: String, mesh: CylinderMesh, mat: Material, pos: Vector3, scale_vec: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_vec
	parent.add_child(mi)
