@tool
class_name ExpeditionRibArray3D
extends Node3D
## Parameterized composite entity for Expedition corridors: generates a regular
## array of masonry arch ribs, wall pilasters, and iron/brass pipe conduit
## brackets spanning along the local +X axis.

const RenderProfile := preload("res://framework/rendering/AcademyRenderProfile.gd")
const GENERATED_CONTAINER := "_GeneratedExpeditionRibs"

@export var preview_in_editor: bool = true:
	set(v):
		if preview_in_editor == v:
			return
		preview_in_editor = v
		_schedule_rebuild()

@export_group("Rib Array")
@export_range(1, 64, 1) var rib_count: int = 7:
	set(v):
		var clamped := maxi(1, v)
		if rib_count == clamped:
			return
		rib_count = clamped
		_schedule_rebuild()

@export_range(1.0, 24.0, 0.1) var rib_spacing: float = 6.0:
	set(v):
		var clamped := maxf(1.0, v)
		if is_equal_approx(rib_spacing, clamped):
			return
		rib_spacing = clamped
		_schedule_rebuild()

@export_range(1.5, 16.0, 0.1) var corridor_width: float = 4.4:
	set(v):
		var clamped := maxf(1.5, v)
		if is_equal_approx(corridor_width, clamped):
			return
		corridor_width = clamped
		_schedule_rebuild()

@export_range(1.2, 12.0, 0.1) var spring_height: float = 3.1:
	set(v):
		var clamped := maxf(1.2, v)
		if is_equal_approx(spring_height, clamped):
			return
		spring_height = clamped
		_schedule_rebuild()

@export_range(0.3, 6.0, 0.05) var arch_rise: float = 1.75:
	set(v):
		var clamped := maxf(0.3, v)
		if is_equal_approx(arch_rise, clamped):
			return
		arch_rise = clamped
		_schedule_rebuild()

@export_range(0.1, 2.0, 0.02) var rib_depth: float = 0.42:
	set(v):
		var clamped := maxf(0.1, v)
		if is_equal_approx(rib_depth, clamped):
			return
		rib_depth = clamped
		_schedule_rebuild()

@export_range(0.08, 1.0, 0.02) var rib_thickness: float = 0.24:
	set(v):
		var clamped := maxf(0.08, v)
		if is_equal_approx(rib_thickness, clamped):
			return
		rib_thickness = clamped
		_schedule_rebuild()

@export_range(0.1, 2.0, 0.02) var pier_width: float = 0.44:
	set(v):
		var clamped := maxf(0.1, v)
		if is_equal_approx(pier_width, clamped):
			return
		pier_width = clamped
		_schedule_rebuild()

@export_range(4, 32, 1) var arch_segments: int = 16:
	set(v):
		var clamped := clampi(v, 4, 32)
		if arch_segments == clamped:
			return
		arch_segments = clamped
		_schedule_rebuild()

@export var enable_collision: bool = false:
	set(v):
		if enable_collision == v:
			return
		enable_collision = v
		_schedule_rebuild()

@export_group("Pipe & Conduit Brackets")
@export var enable_pipe_racks: bool = true:
	set(v):
		if enable_pipe_racks == v:
			return
		enable_pipe_racks = v
		_schedule_rebuild()

@export_range(0.5, 10.0, 0.05) var pipe_height: float = 2.75:
	set(v):
		var clamped := maxf(0.5, v)
		if is_equal_approx(pipe_height, clamped):
			return
		pipe_height = clamped
		_schedule_rebuild()

@export_range(0.015, 0.25, 0.005) var pipe_radius: float = 0.055:
	set(v):
		var clamped := maxf(0.015, v)
		if is_equal_approx(pipe_radius, clamped):
			return
		pipe_radius = clamped
		_schedule_rebuild()

@export_range(1, 4, 1) var pipe_count: int = 2:
	set(v):
		var clamped := clampi(v, 1, 4)
		if pipe_count == clamped:
			return
		pipe_count = clamped
		_schedule_rebuild()

@export var bracket_both_sides: bool = true:
	set(v):
		if bracket_both_sides == v:
			return
		bracket_both_sides = v
		_schedule_rebuild()

@export_group("Materials")
@export var masonry_color: Color = Color(0.78, 0.76, 0.71, 1.0):
	set(v):
		if masonry_color == v:
			return
		masonry_color = v
		_schedule_rebuild()

@export var trim_color: Color = Color(0.87, 0.85, 0.80, 1.0):
	set(v):
		if trim_color == v:
			return
		trim_color = v
		_schedule_rebuild()

@export var iron_color: Color = Color(0.25, 0.28, 0.29, 1.0):
	set(v):
		if iron_color == v:
			return
		iron_color = v
		_schedule_rebuild()

@export var brass_color: Color = Color(0.73, 0.57, 0.31, 1.0):
	set(v):
		if brass_color == v:
			return
		brass_color = v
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

	var masonry_mat := _make_material(masonry_color, 0.88, 0.0)
	var trim_mat := _make_material(trim_color, 0.84, 0.0)
	var iron_mat := _make_material(iron_color, 0.48, 0.65)
	var brass_mat := _make_material(brass_color, 0.38, 0.72)

	var shared_box := BoxMesh.new()
	var inner_half_z := maxf(0.4, corridor_width * 0.5 - pier_width * 0.5)
	var arch_mesh := _build_arch_mesh(inner_half_z, arch_rise, rib_thickness, rib_depth, arch_segments)
	var trim_mesh := _build_arch_mesh(inner_half_z - 0.03, arch_rise - 0.03, 0.07, rib_depth + 0.06, arch_segments)

	var bracket_sides: PackedFloat32Array = PackedFloat32Array([-1.0, 1.0]) if bracket_both_sides else PackedFloat32Array([-1.0])

	for i in range(rib_count):
		var x := float(i) * rib_spacing
		var rib_root := Node3D.new()
		rib_root.name = "Rib_%02d" % i
		rib_root.position = Vector3(x, 0.0, 0.0)
		container.add_child(rib_root)

		# Continuous masonry arch rib + trim molding.
		var arch_mi := MeshInstance3D.new()
		arch_mi.name = "MasonryArch"
		arch_mi.mesh = arch_mesh
		arch_mi.material_override = masonry_mat
		arch_mi.position = Vector3(0.0, spring_height, 0.0)
		rib_root.add_child(arch_mi)

		var trim_mi := MeshInstance3D.new()
		trim_mi.name = "ArchTrim"
		trim_mi.mesh = trim_mesh
		trim_mi.material_override = trim_mat
		trim_mi.position = Vector3(0.0, spring_height, 0.0)
		rib_root.add_child(trim_mi)

		# Left and right pilasters with plinth and capital.
		for side: float in [-1.0, 1.0]:
			var pz := side * (corridor_width * 0.5 - pier_width * 0.5)
			var tag := "North" if side < 0.0 else "South"
			_add_box(rib_root, "Pier" + tag, shared_box, masonry_mat,
				Vector3(0.0, spring_height * 0.5, pz),
				Vector3(rib_depth, spring_height, pier_width))
			_add_box(rib_root, "Plinth" + tag, shared_box, trim_mat,
				Vector3(0.0, 0.14, pz),
				Vector3(rib_depth + 0.1, 0.28, pier_width + 0.08))
			_add_box(rib_root, "Capital" + tag, shared_box, trim_mat,
				Vector3(0.0, spring_height - 0.08, pz),
				Vector3(rib_depth + 0.12, 0.16, pier_width + 0.1))

		# Pipe conduit brackets anchored to the corridor ribs.
		if enable_pipe_racks:
			for side: float in bracket_sides:
				var wall_z := side * (corridor_width * 0.5 - 0.06)
				var inward := -side
				var tag := "North" if side < 0.0 else "South"
				var arm_len := 0.22 + float(pipe_count) * (pipe_radius * 2.4)
				_add_box(rib_root, "PipeBackplate" + tag, shared_box, iron_mat,
					Vector3(0.0, pipe_height, wall_z),
					Vector3(0.14, 0.34, 0.04))
				_add_box(rib_root, "PipeBracketArm" + tag, shared_box, iron_mat,
					Vector3(0.0, pipe_height - 0.06, wall_z + inward * arm_len * 0.5),
					Vector3(0.08, 0.06, arm_len))
				for p_idx in range(pipe_count):
					var p_z := wall_z + inward * (0.14 + float(p_idx) * (pipe_radius * 2.5))
					_add_box(rib_root, "PipeClamp_%s_%d" % [tag, p_idx], shared_box, brass_mat,
						Vector3(0.0, pipe_height + pipe_radius * 0.4, p_z),
						Vector3(0.10, pipe_radius * 2.3, pipe_radius * 2.3))

	# Longitudinal conduit pipes running continuously across all ribs.
	if enable_pipe_racks and rib_count > 1:
		var total_len := float(rib_count - 1) * rib_spacing + rib_depth
		var mid_x := float(rib_count - 1) * rib_spacing * 0.5
		var pipe_mesh := CylinderMesh.new()
		pipe_mesh.radial_segments = 12
		pipe_mesh.rings = 1
		pipe_mesh.top_radius = pipe_radius
		pipe_mesh.bottom_radius = pipe_radius
		pipe_mesh.height = total_len

		for side: float in bracket_sides:
			var wall_z := side * (corridor_width * 0.5 - 0.06)
			var inward := -side
			var tag := "North" if side < 0.0 else "South"
			for p_idx in range(pipe_count):
				var p_z := wall_z + inward * (0.14 + float(p_idx) * (pipe_radius * 2.5))
				var pipe_mi := MeshInstance3D.new()
				pipe_mi.name = "ConduitPipe_%s_%d" % [tag, p_idx]
				pipe_mi.mesh = pipe_mesh
				pipe_mi.material_override = iron_mat if (p_idx % 2 == 0) else brass_mat
				pipe_mi.position = Vector3(mid_x, pipe_height + pipe_radius * 0.4, p_z)
				pipe_mi.rotation = Vector3(0.0, 0.0, PI * 0.5)
				container.add_child(pipe_mi)


func _build_arch_mesh(half_span: float, rise: float, thickness: float, depth: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var half_d := depth * 0.5
	var faces := [
		[0, 4, 5, 1], [2, 3, 7, 6],
		[0, 2, 6, 4], [1, 5, 7, 3],
		[0, 1, 3, 2], [4, 6, 7, 5],
	]
	for i in range(segs):
		var a0 := lerpf(0.0, PI, float(i) / float(segs))
		var a1 := lerpf(0.0, PI, float(i + 1) / float(segs))
		var pts := PackedVector3Array()
		for j in range(8):
			var ang := a1 if ((j >> 2) & 1) == 1 else a0
			var outer := float((j >> 1) & 1)
			var x := half_d if (j & 1) == 1 else -half_d
			var z := cos(ang) * (half_span + thickness * outer)
			var y := sin(ang) * (rise + thickness * outer)
			pts.append(Vector3(x, y, z))
		for f in faces:
			for idx in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(pts[f[idx]])
	st.generate_normals()
	return st.commit()


func _make_material(color: Color, roughness: float, metallic: float) -> Material:
	return RenderProfile.make_hall_finish(color, roughness, 0.045 if metallic > 0.3 else 0.075)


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
